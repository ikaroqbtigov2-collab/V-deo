--!strict
-- The admin's test menu, client side. Asks the server once (Debug "Sync"); only an admin gets an answer
-- (DebugState), and only then the menu (ReplicatedStorage.AdminMenu, builders/adminmenu.luau) is put on the
-- screen. It only shows what the server says and sends requests; DebugService decides.
-- Opens with the "Teste" button or F2.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local MovementController = require(script.Parent:WaitForChild("MovementController"))

local player = Players.LocalPlayer
local C = Theme.color
local KEY = Enum.KeyCode.F2
local HOME = UDim2.new(1, -12, 0, 12)

local DebugController = {}

export type State = {
	phase: string,
	playing: boolean,
	endless: boolean,
	team: string?,
	id: string?,
	bots: { Hero: number, Variant: number },
	botMode: string,
	immortal: boolean,
	free: boolean,
	time: string?,
}

local gui: ScreenGui? = nil
local parts: { [string]: any } = {}
local buttons: { TextButton } = {}
local state: State? = nil
local picked = { team = "Hero", id = "" } -- who to be in the next match
local answerToken = 0

local function ask(action: string, a: any?, b: any?)
	Net.get("Debug"):FireServer(action, a, b)
end

local function plural(n: number, one: string, many: string): string
	return `{n} {if n == 1 then one else many}`
end

-- What the menu says, from a state (pure; tested).
function DebugController.lines(s: State): (string, string, string)
	local status = if s.playing
		then (if s.endless then "Na partida de teste, sem fim" else "Na partida, com as regras valendo")
		elseif s.phase == "Intermission" then "No lobby"
		elseif s.phase == "Result" then "Partida terminando"
		else "Partida em andamento sem você"
	local start = if s.phase == "Intermission" then "Entrar sozinho na partida" else "Encerrar a partida"
	local total = s.bots.Hero + s.bots.Variant
	local count = if total == 0
		then "Nenhum bot na partida"
		else `{plural(total, "bot", "bots")}: {plural(s.bots.Hero, "herói", "heróis")} e {plural(s.bots.Variant, "variante", "variantes")}`
	return status, start, count
end

-- Is this button the current choice?
local function chosen(b: TextButton): boolean
	local s = state
	if s == nil then
		return false
	end
	if b:GetAttribute("Role") == "Me" then
		local id = if s.playing then s.id else picked.id
		return b:GetAttribute("Id") == id
	end
	local group, value = string.match(b.Name, "^(%a+)_(%a+)$")
	if group == "Mode" then
		return value == s.botMode
	elseif group == "Time" then
		return value == s.time
	end
	return b.Name == "Start" and s.phase == "Intermission"
end

local function colorsOf(b: TextButton): Motion.Colors
	if chosen(b) then
		return { idle = C.amber, hover = C.amberHi }
	end
	return { idle = if b.Name == "Open" then C.enamel else C.well, hover = C.enamelHi }
end

local function render()
	local s = state
	if s == nil or gui == nil then
		return
	end
	local status, start, count = DebugController.lines(s)
	parts.Status.Text = status
	parts.Start.Label.Text = start
	parts.BotCount.Text = count
	for name, on in { Immortal = s.immortal, Free = s.free, Endless = s.endless } do
		parts[name].Value.Text = if on then "Ligado" else "Desligado"
		parts[name].Value.TextColor3 = if on then C.amber else C.muted
	end
	for _, b in buttons do
		b.BackgroundColor3 = colorsOf(b).idle
		local label = b:FindFirstChild("Label") :: TextLabel?
		if label then
			label.TextColor3 = if chosen(b) then C.ink else C.cream
		end
	end
end

local function answer(text: string, ok: boolean)
	if text == "" then
		return
	end
	answerToken += 1
	local token = answerToken
	parts.Answer.Text = text
	parts.Answer.TextColor3 = if ok then C.cream else C.variantText
	task.delay(5, function()
		if token == answerToken then
			parts.Answer.Text = ""
		end
	end)
end

local function fit()
	local camera = Workspace.CurrentCamera
	if camera == nil or gui == nil then
		return
	end
	local size = camera.ViewportSize
	-- shorter screens get a shorter panel (it scrolls) before they get a smaller one
	local touch = player:GetAttribute("TouchControls") == true
	local scale = math.clamp(size.Y / 720, if touch then 1 else 0.85, 1.3) -- fingers need the full size
	parts.Panel.Fit.Scale = scale
	parts.Panel.Size = UDim2.fromOffset(400, math.min(690, (size.Y - 24) / scale))
	-- a phone has the stick in the bottom left corner: the button goes to the middle
	parts.Open.AnchorPoint = Vector2.new(if touch then 0.5 else 0, 1)
	parts.Open.Position = if touch then UDim2.new(0.5, 0, 1, -6) else UDim2.new(0, 20, 1, -20)
	parts.Open.Size = UDim2.fromOffset(if touch then 72 else 112, 44)
	parts.Open.Label.Text = if touch then "Teste" else "Teste (F2)"
end

local closing = 0
function DebugController.toggle()
	if gui == nil then
		return
	end
	closing += 1
	local panel = parts.Panel :: Frame
	if panel.Visible and not panel:GetAttribute("Closing") then
		local token = closing
		panel:SetAttribute("Closing", true)
		Motion.close(panel, HOME, function()
			if token == closing then
				panel.Visible = false
				panel:SetAttribute("Closing", nil)
			end
		end)
		return
	end
	panel:SetAttribute("Closing", nil)
	fit()
	render()
	panel.Visible = true
	MovementController.setLocked(false) -- the mouse is needed now
	Motion.open(panel, HOME)
	ask("Sync")
end

local function press(b: TextButton)
	local s = state
	if s == nil then
		return
	end
	local role, team, id = b:GetAttribute("Role"), b:GetAttribute("Team"), b:GetAttribute("Id")
	if role == "Me" then
		picked = { team = team :: any, id = id :: any }
		if s.playing then
			ask("Character", team, id)
		else
			render()
		end
		return
	elseif role == "Bot" then
		ask("AddBot", team, id)
		return
	end
	local group, value = string.match(b.Name, "^(%a+)_(%a+)$")
	if group == "Mode" then
		ask("BotMode", value)
	elseif group == "Time" then
		ask("Time", value)
	elseif b.Name == "Start" then
		if s.phase == "Intermission" then
			ask("Start", picked.team, picked.id)
		else
			ask("Stop")
		end
	elseif b.Name == "Gather" then
		ask("Gather")
	elseif b.Name == "RemoveOne" then
		ask("RemoveBots", 1)
	elseif b.Name == "RemoveAll" then
		ask("RemoveBots", 99)
	elseif b.Name == "Car" then
		ask("Car")
	elseif b.Name == "Immortal" then
		ask("Immortal", not s.immortal)
	elseif b.Name == "Free" then
		ask("Free", not s.free)
	elseif b.Name == "Endless" then
		ask("Endless", not s.endless)
	elseif b.Name == "Heal" then
		ask("Heal")
	elseif b.Name == "Repair" then
		ask("RepairCity")
	end
end

-- The server has answered: this player is an admin.
local function build()
	local made = ReplicatedStorage:WaitForChild("AdminMenu"):Clone() :: ScreenGui
	gui = made
	for _, d in made:GetDescendants() do
		if d:IsA("GuiObject") and parts[d.Name] == nil and d.Name ~= "Label" and d.Name ~= "Value" then
			parts[d.Name] = d
		end
		if d:IsA("TextButton") then
			table.insert(buttons, d)
			Motion.button(d, nil, function()
				return colorsOf(d)
			end)
			if d.Name == "Open" or d.Name == "Close" then
				d.Activated:Connect(DebugController.toggle)
			else
				d.Activated:Connect(function()
					press(d)
				end)
			end
			if picked.id == "" and d:GetAttribute("Role") == "Me" then
				picked = { team = d:GetAttribute("Team") :: any, id = d:GetAttribute("Id") :: any }
			end
		end
	end
	made.Parent = player:WaitForChild("PlayerGui")
	fit()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	player:GetAttributeChangedSignal("TouchControls"):Connect(fit)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.KeyCode == KEY and not processed then
			DebugController.toggle()
		end
	end)
end

-- An answer from the server (DebugState).
function DebugController.show(snapshot: any, text: any, ok: any)
	if type(snapshot) ~= "table" then
		return
	end
	state = snapshot
	if gui == nil then
		build()
	end
	render()
	answer(if type(text) == "string" then text else "", ok == true)
end

function DebugController.start()
	Net.get("DebugState").OnClientEvent:Connect(DebugController.show)
	ask("Sync")
end

return DebugController
