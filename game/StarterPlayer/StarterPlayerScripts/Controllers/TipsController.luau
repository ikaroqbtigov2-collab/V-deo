--!strict
-- Three to five short tips in the first match, one at a time, with a ring around the real button they talk about. They never
-- stop the game; "Entendi" goes on, "Pular dicas" ends them. The profile remembers (SetSetting "tutorialDone"); the row
-- "Dicas do começo" in Ajustes shows them again, in the match or as soon as the next one starts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))
local TouchController = require(script.Parent:WaitForChild("TouchController"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData")) :: any
local Kit = require(Shared:WaitForChild("Ui"):WaitForChild("Kit"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))

local player = Players.LocalPlayer
local state: Instance
local C = Theme.color

local TipsController = {}

export type Tip = { title: string, text: string, on: { string } } -- `on`: names of the buttons the ring goes around

local wanted = false -- to be shown as soon as there is a match to show them in
local current: (() -> ())? = nil

-- What is said, for this kind of control and this character (pure; tested).
function TipsController.list(touch: boolean, drives: boolean, flies: boolean?, webs: boolean?): { Tip }
	local out: { Tip } = {
		if touch
			then { title = "Andar e olhar", text = "O dedo esquerdo anda. O direito, em qualquer lugar vazio, vira a câmera.", on = { "StickBase" } }
			else { title = "Andar e olhar", text = "W, A, S e D andam. O mouse vira a câmera. Shift trava a mira.", on = {} },
		if touch
			then { title = "Bater", text = "Toque em Golpe várias vezes para emendar os socos. Q, E e R são os seus golpes.", on = { "TouchM1" } }
			else { title = "Bater", text = "Clique várias vezes para emendar os socos. Q, E e R são os seus golpes.", on = { "Slot1", "Slot2", "Slot3" } },
		{ title = "Especial", text = "O G enche quando você acerta alguém. Use quando ele ficar todo dourado.", on = { if touch then "TouchG" else "Slot4" } },
	}
	if drives then
		table.insert(out, if touch
			then { title = "Carros", text = "Chegue na porta de um carro, van, caminhão ou ônibus. O botão de entrar aparece aqui.", on = { "DriveGroup" } }
			else { title = "Carros", text = "Chegue na porta de um carro, van, caminhão ou ônibus e aperte T para dirigir.", on = {} })
	end
	if webs then
		table.insert(out, if touch
			then { title = "Teias", text = "No ar, segure Pular para se pendurar e solte para ir embora no embalo. Mirando em quem voa, a teia prende nele.", on = { "TouchJump" } }
			else { title = "Teias", text = "No ar, segure Espaço para se pendurar e solte para ir embora no embalo. F recolhe, C alonga. Mirando em quem voa, prende nele.", on = {} })
		table.insert(out, if touch
			then { title = "Paredes", text = "Pule contra um prédio e empurre o direcional para ele: você gruda e escala. Saltar pula para fora, Soltar cai.", on = { "TouchJump" } }
			else { title = "Paredes", text = "Pule contra um prédio andando para ele: você gruda e escala. W, A, S e D andam na parede, Espaço salta para fora, C solta.", on = {} })
	end
	if flies then
		table.insert(out, if touch
			then { title = "Luta no ar", text = "No quarto golpe, olhe para cima ou para baixo. Esquivar logo depois persegue o alvo.", on = { "TouchM1" } }
			else { title = "Luta no ar", text = "No quarto golpe, segure Espaço (cima) ou C (baixo). Ctrl logo depois persegue o alvo.", on = {} })
	end
	return out
end

-- Where the card goes, in px: over the ring, or under it when the ring is at the top; always whole on the screen and
-- never on the thumbs of a phone lying down (pure; tested).
function TipsController.place(ring: Rect?, card: Vector2, size: Vector2): Vector2
	local m = 10
	local x, y = (size.X - card.X) / 2, size.Y * 0.56 - card.Y / 2
	if ring then
		x = (ring.Min.X + ring.Max.X - card.X) / 2
		y = if ring.Min.Y > card.Y + m * 2 then ring.Min.Y - card.Y - m - 4 else ring.Max.Y + m + 4
		if ring.Min.Y < card.Y + m * 2 and ring.Max.Y + card.Y + m * 2 > size.Y then
			-- no room over or under it: beside it, toward the middle
			x = if ring.Min.X + ring.Max.X > size.X then ring.Min.X - card.X - m - 4 else ring.Max.X + m + 4
			y = (ring.Min.Y + ring.Max.Y - card.Y) / 2
		end
	end
	return Vector2.new(math.clamp(x, m, math.max(m, size.X - card.X - m)), math.clamp(y, m, math.max(m, size.Y - card.Y - m)))
end

local function rectOf(tip: Tip): Rect?
	local guis = player:FindFirstChildOfClass("PlayerGui")
	if guis == nil or #tip.on == 0 then
		return nil
	end
	if tip.on[1] == "DriveGroup" then -- hidden until there is a car near: say where it will be
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return nil
		end
		local spots, s = TouchController.carSpots(camera.ViewportSize), TouchController.scaleFor(camera.ViewportSize)
		return Rect.new(spots.seat, spots.top, spots.seat + 120 * s, spots.top + 56 * s)
	end
	local a: Vector2?, b: Vector2? = nil, nil
	for _, name in tip.on do
		for _, gui in { guis:FindFirstChild("TouchControls"), guis:FindFirstChild("HUD") } do
			local f = gui and gui:FindFirstChild(name, true)
			if f and f:IsA("GuiObject") and f.AbsoluteSize.X > 0 then
				local at = f.AbsolutePosition
				local to = at + f.AbsoluteSize
				a = if a then a:Min(at) else at
				b = if b then b:Max(to) else to
				break
			end
		end
	end
	return if a and b then Rect.new(a, b) else nil
end

-- One card under `root`, at 0, 0. Returns it, its size in stage units and the two buttons.
function TipsController.card(root: Instance, view: Kit.View, tip: Tip, i: number, n: number): (Frame, Vector2, TextButton, TextButton)
	local w, h = Kit.by(view, 330, 290, 330), Kit.by(view, 158, 142, 158)
	local f = Kit.plate(root, "Tip", 0, 0, w, h)
	f.Active = true
	Kit.text(f, "TipTitle", tip.title, 16, 10, w - 90, 26, { px = 20, bold = true })
	Kit.text(f, "TipCount", `{i} de {n}`, w - 86, 10, 70, 26, { px = 15, color = C.muted, align = Enum.TextXAlignment.Right })
	Kit.text(f, "TipText", tip.text, 16, 40, w - 32, 60, { px = 16, wrap = true })
	local bw = (w - 32 - 8) / 2
	local skip = Kit.button(f, "Skip", "Pular dicas", 16, h - 56, bw, 44, "quiet")
	local go = Kit.button(f, "Next", if i == n then "Jogar" else "Entendi", 16 + bw + 8, h - 56, bw, 44, "primary")
	return f, Vector2.new(w, h), skip, go
end

local function finish()
	wanted = false
	Net.get("SetSetting"):FireServer("tutorialDone", true)
end

function TipsController.stop()
	if current then
		current()
	end
end

function TipsController.play()
	TipsController.stop()
	local touch = player:GetAttribute("TouchControls") == true
	local hero = HeroData[player:GetAttribute("CharacterId") or ""]
	local tips = TipsController.list(touch, if hero then hero.car ~= nil else Teams.of(player) ~= "Variant", if hero then hero.flies else Teams.of(player) == "Variant", hero ~= nil and hero.webs == true)
	local gui = Kit.screen("Tips", 12)
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.BackgroundTransparency = 1
	ring.Visible = false
	Kit.round(ring, Theme.radius + 4)
	local line = Instance.new("UIStroke")
	line.Thickness = 3
	line.Color = C.amber
	line.Parent = ring
	ring.Parent = gui

	local i = 0
	local card: Frame?, size = nil, Vector2.zero
	local view = Kit.now(gui)
	local root = Kit.root(gui, view, "Stage")
	local shown: Vector2? = nil
	local conn: RBXScriptConnection
	local function close()
		current = nil
		conn:Disconnect()
		gui:Destroy()
	end
	local function go()
		i += 1
		if card then
			card:Destroy()
			card = nil
		end
		if i > #tips then
			close()
			finish()
			return
		end
		local f, s, skip, next = TipsController.card(root, view, tips[i], i, #tips)
		card, size, shown = f, s, nil
		skip.Activated:Connect(function()
			close()
			finish()
		end)
		next.Activated:Connect(go)
	end
	conn = RunService.RenderStepped:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		local f = card
		if camera == nil or f == nil then
			return
		end
		gui.Enabled = player:GetAttribute("Covered") ~= true
		local fresh = Kit.now(gui)
		if fresh.device ~= view.device or fresh.scale ~= view.scale then -- the phone was turned
			view = fresh
			root:Destroy()
			root = Kit.root(gui, view, "Stage")
			card = nil
			i -= 1
			go()
			return
		end
		local r = rectOf(tips[i])
		local zero = gui.AbsolutePosition -- the same corner for the ring, the card and the buttons
		if r and tips[i].on[1] ~= "DriveGroup" then
			r = Rect.new(r.Min - zero, r.Max - zero)
		end
		ring.Visible = r ~= nil
		if r then
			local breath = if Motion.reduced() then 5 else 5 + 2 * math.sin(os.clock() * 3)
			ring.Position = UDim2.fromOffset(r.Min.X - breath, r.Min.Y - breath)
			ring.Size = UDim2.fromOffset(r.Width + breath * 2, r.Height + breath * 2)
		end
		local at = TipsController.place(r, size * view.scale, gui.AbsoluteSize)
		local from = shown
		local to = if from == nil or Motion.reduced() then at else from:Lerp(at, 1 - math.exp(-12 * dt))
		shown = to
		f.Position = UDim2.fromOffset(to.X / view.scale, to.Y / view.scale)
	end)
	current = close
	go()
end

-- Shows them if there is a match going on, and otherwise in the next one.
local function try()
	if not wanted or current then
		return
	end
	local starts = (tonumber(state:GetAttribute("TruceUntil")) or 0) - Workspace:GetServerTimeNow()
	if state:GetAttribute("Phase") ~= "Match" or player:GetAttribute("InMatch") ~= true or player:GetAttribute("Covered") == true then
		return
	elseif starts > 0 then
		task.delay(starts + 0.1, try) -- after the variants arrived
		return
	end
	TipsController.play()
end

-- "Rever" in Ajustes and in the test menu.
function TipsController.again(): string
	wanted = true
	if player:GetAttribute("InMatch") == true then
		TipsController.play()
		return "now"
	end
	return "next"
end

function TipsController.start()
	state = ReplicatedStorage:WaitForChild("MatchState")
	SettingsController.tips = TipsController.again
	Net.get("MatchEvent").OnClientEvent:Connect(function(kind: string, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "Profile" and payload.tutorialDone == false then
			wanted = true
			try()
		elseif kind == "Phase" then
			if payload.phase == "Match" then
				task.delay(1.5, try) -- the "Match" banner first
			else
				TipsController.stop()
			end
		end
	end)
	player:GetAttributeChangedSignal("Covered"):Connect(function()
		if player:GetAttribute("Covered") ~= true then
			task.delay(1.5, try)
		end
	end)
end

return TipsController
