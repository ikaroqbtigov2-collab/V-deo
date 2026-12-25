--!strict
-- The end of a match, for whoever was in it: the side that won stands on the avenue (ResultSet, live), who did the most,
-- what this player earned line by line, and everybody's credits. The server sends all of it (MatchEvent "Result");
-- "Voltar ao lobby" asks the server to go before the others, otherwise everyone goes when the time is up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EntranceController = require(script.Parent:WaitForChild("EntranceController"))
local Cover = require(Shared:WaitForChild("Ui"):WaitForChild("Cover"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local HeroData = require(Shared:WaitForChild("Config"):WaitForChild("HeroData")) :: any
local Kit = require(Shared:WaitForChild("Ui"):WaitForChild("Kit"))
local MatchConfig = require(Shared:WaitForChild("Config"):WaitForChild("MatchConfig"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local ResultSet = require(Shared:WaitForChild("Lobby"):WaitForChild("ResultSet"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local VariantData = require(Shared:WaitForChild("Config"):WaitForChild("VariantData")) :: any

local player = Players.LocalPlayer
local C = Theme.color
local RIGHT = Enum.TextXAlignment.Right

local ResultController = {}

export type Row = {
	uid: number, name: string, team: string, id: string, skin: string?, avatar: number?, character: string, earned: number,
	eliminations: number, assists: number, saves: number, buildings: number, broken: number, left: boolean?,
	pay: { { key: string, count: number, paid: number } },
}
export type Best = { title: string, who: string, what: string }

local STEP = "HvVResult"
local STREAM = 1.4 -- seconds the black waits for the avenue
local PAY_AT, PAY_GAP = 1.1, 0.34

local current: (() -> ())? = nil

local function some(n: number, one: string, many: string): string
	return `{n} {if n == 1 then one else many}`
end

-- The lines of "Você ganhou" (pure; tested).
function ResultController.line(key: string, count: number): string
	if key == "Participation" then
		return "Participar"
	elseif key == "Win" then
		return "Vencer"
	elseif key == "Elimination" then
		return some(count, "eliminação", "eliminações")
	elseif key == "Assist" then
		return some(count, "assistência", "assistências")
	elseif key == "SavePedestrian" then
		return some(count, "civil salvo", "civis salvos")
	end
	return "Destruição"
end

-- Who did the most of each thing; nothing about what nobody did (pure; tested).
function ResultController.best(rows: { Row }, me: number): { Best }
	local out = {}
	local function add(title: string, value: (Row) -> number, what: (Row) -> string)
		local top: Row? = nil
		for _, r in rows do
			if value(r) > 0 and (top == nil or value(r) > value(top)) then
				top = r
			end
		end
		if top then
			table.insert(out, { title = title, who = if top.uid == me and me ~= 0 then "Você" else top.name, what = what(top) })
		end
	end
	add("Mais eliminações", function(r)
		return r.eliminations
	end, function(r)
		return `{r.eliminations}, com {r.character}`
	end)
	add("Mais civis salvos", function(r)
		return r.saves
	end, function(r)
		return some(r.saves, "civil", "civis")
	end)
	add("Mais estrago", function(r)
		return r.buildings * 1000 + r.broken
	end, function(r)
		return if r.buildings > 0 then some(r.buildings, "prédio no chão", "prédios no chão") else "Nenhum prédio inteiro caiu"
	end)
	return out
end

-- What came over the wire, with every field checked.
function ResultController.rows(list: any): { Row }
	local out = {}
	if type(list) ~= "table" then
		return out
	end
	for _, r in list do
		if type(r) ~= "table" then
			continue
		end
		local function num(key: string): number
			return tonumber(r[key]) or 0
		end
		local pay = {}
		if type(r.pay) == "table" then
			for _, p in r.pay do
				if type(p) == "table" and type(p.key) == "string" then
					table.insert(pay, { key = p.key, count = tonumber(p.count) or 0, paid = tonumber(p.paid) or 0 })
				end
			end
		end
		table.insert(out, {
			uid = num("uid"), name = tostring(r.name or ""), team = tostring(r.team or ""), id = tostring(r.id or ""),
			skin = if type(r.skin) == "string" then r.skin else nil, avatar = tonumber(r.avatar), character = tostring(r.character or ""),
			earned = num("earned"), eliminations = num("eliminations"), assists = num("assists"), saves = num("saves"),
			buildings = num("buildings"), broken = num("broken"), left = r.left == true, pay = pay,
		})
	end
	return out
end

local function reasonText(winner: string?, reason: string?): string
	if reason == "AllVariantsDown" then
		return "Todas as variantes caíram."
	elseif reason == "AllHeroesOut" then
		return "Os heróis ficaram sem vidas."
	elseif reason == "TimeUp" then
		return "O tempo acabou com variantes de pé."
	end
	return "A partida foi encerrada."
end

-- Everything on top of the scene, under `gui`; `late`: with no arrival (the phone was turned). Returns the button.
function ResultController.draw(gui: Instance, view: Kit.View, winner: string?, reason: string?, rows: { Row }, uid: number, late: boolean): TextButton
	local old = gui:FindFirstChild("Stage")
	if old then
		old:Destroy()
	end
	local root = Kit.root(gui, view, "Stage")
	local port = view.device == "port"
	local by = function(a: number, b: number, c: number): number
		return Kit.by(view, a, b, c)
	end
	local team = if winner == "Variant" then C.variant elseif winner == "Hero" then C.hero else C.muted
	local function enter(f: GuiObject, wait: number, dx: number, dy: number)
		if not late then
			Kit.arrive(f, wait, dx, dy)
		end
	end

	-- what happened
	local edge = by(32, 12, 12)
	local title = if winner == "Hero" then "Heróis venceram" elseif winner == "Variant" then "Variantes venceram" else "Fim de partida"
	local tw, th = by(500, 290, view.w - 24), by(116, 66, 78)
	local top = by(64, 52, 58) -- under Roblox's own buttons
	local plate = Kit.plate(root, "Title", edge, top, tw, th)
	local bar = by(14, 10, 12)
	Kit.box(plate, "Line", 0, 0, bar, th - Theme.lip, team)
	Kit.text(plate, "Who", title, bar + by(20, 12, 14), by(14, 8, 8), tw - bar - 30, by(56, 32, 38), { px = by(54, 29, 34), bold = true })
	Kit.text(plate, "Why", reasonText(winner, reason), bar + by(20, 12, 14), by(74, 40, 47), tw - bar - 30, 22, { px = by(18, 15, 16), color = C.muted })
	enter(plate, 0.15, -16, 0)

	-- who did the most
	local best = ResultController.best(rows, uid)
	local gap = by(10, 6, 6)
	local free = if port then view.w - 24 else view.w - by(432, 336, 0) - edge * 2
	local bw = math.min(by(236, 156, 999), (free - gap * 2) / 3)
	local bh = by(98, 70, 76)
	local by0 = if port then math.floor(view.h * 0.5) - bh - 10 else view.h - edge - bh
	for i, b in best do
		local p = Kit.plate(root, `Best{i}`, edge + (i - 1) * (bw + gap), by0, bw, bh)
		local pad = by(16, 10, 9)
		Kit.text(p, "What", b.title, pad, by(10, 5, 6), bw - pad * 2, 20, { px = by(16, 14, 14), color = C.muted })
		Kit.text(p, "Name", b.who, pad, by(32, 24, 26), bw - pad * 2, by(30, 22, 22), { px = by(25, 18, 18), bold = true })
		Kit.text(p, "How", b.what, pad, by(64, 46, 49), bw - pad * 2, 20, { px = by(16, 14, 14) })
		enter(p, 0.6 + i * 0.14, 0, 12)
	end

	-- what I earned
	local mine: Row? = nil
	for _, r in rows do
		if r.uid == uid then
			mine = r
		end
	end
	local pw = by(432, 336, view.w)
	local px0, py0 = view.w - pw, if port then math.floor(view.h * 0.5) else 0
	local ph = view.h - py0
	local panel = Kit.box(root, "Pay", px0, py0, pw, ph, C.enamel)
	panel.Active = true
	Kit.box(panel, "Edge", 0, 0, pw + Kit.BLEED, ph + Kit.BLEED, C.enamel).ZIndex = 0
	local pad = by(28, 14, 14)
	local inner = pw - pad * 2
	local y = by(30, 10, 10)
	Kit.text(panel, "Head", "Você ganhou", pad, y, inner, 22, { px = by(18, 15, 16), bold = true })
	y += by(22, 16, 18)
	local sum = Kit.text(panel, "Sum", "0", pad, y, inner, by(66, 40, 48), { px = by(62, 38, 46), bold = true, color = C.amber })
	y += by(74, 42, 52)
	local pay = if mine then mine.pay else {}
	local cols = by(1, 2, 2)
	local lh, cw = by(28, 19, 22), (inner - (cols - 1) * 18) / cols
	local total = 0
	for i, p in pay do
		local col, row = (i - 1) % cols, (i - 1) // cols
		local f = Kit.box(panel, `Line{i}`, pad + col * (cw + 18), y + row * lh, cw, lh)
		Kit.text(f, "What", ResultController.line(p.key, p.count), 0, 0, cw - 56, lh, { px = by(17, 14, 15) })
		Kit.text(f, "Paid", `+{Format.number(p.paid)}`, cw - 70, 0, 70, lh, { px = by(17, 14, 15), bold = true, align = RIGHT })
		local from = total
		total += p.paid
		local to = total
		if late then
			sum.Text = Format.number(to)
		else
			f.Visible = false
			task.delay(PAY_AT + (i - 1) * PAY_GAP, function()
				if f.Parent then
					f.Visible = true
					SoundKit.play("Tick")
					Motion.count(from, to, 0.28, function(v)
						sum.Text = Format.number(math.floor(v + 0.5))
					end)
				end
			end)
		end
	end
	if #pay == 0 then
		Kit.text(panel, "None", "Partida de teste, sem créditos.", pad, y, inner, 22, { px = by(17, 15, 16), color = C.muted })
	end
	y += math.max(1, math.ceil(#pay / cols)) * lh + by(16, 8, 10)

	-- everybody
	local bh2 = by(50, 44, 48)
	local bottom = ph - by(28, 12, 16) - bh2
	local back = Kit.button(panel, "Back", "Voltar ao lobby", pad, bottom, inner, bh2, "plain", nil, by(18, 16, 17))
	Kit.dress(back, "quiet")
	local rh, rg = by(34, 27, 31), by(4, 3, 4)
	local room = bottom - by(14, 8, 10) - y
	local need = #rows * (rh + rg) - rg
	local list = Instance.new("ScrollingFrame")
	list.Name = "Table"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = if need > room then 4 else 0
	list.ScrollBarImageColor3 = C.muted
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.CanvasSize = UDim2.fromOffset(0, need)
	local tall = math.min(need, math.max(room, rh))
	list.Position = UDim2.fromOffset(pad, bottom - by(14, 8, 10) - tall)
	list.Size = UDim2.fromOffset(inner, tall)
	list.Parent = panel
	local rw = inner - (if need > room then 8 else 0)
	local after = PAY_AT + #pay * PAY_GAP
	for i, r in rows do
		local me = r.uid == uid
		local f = Kit.box(list, `Row{i}`, 0, (i - 1) * (rh + rg), rw, rh, if me then C.cream else C.well)
		Kit.round(f)
		Kit.box(f, "Team", 8, rh / 2 - 9, 10, 18, if r.team == "Variant" then C.variant elseif r.team == "Hero" then C.hero else C.muted)
		local px = by(16, 14, 15)
		Kit.text(f, "Name", if me then "Você" else r.name, 28, 0, rw - 28 - 170, rh, { px = px, bold = true, color = if me then C.ink else C.cream })
		Kit.text(f, "Who", if r.left then `{r.character}, saiu` else r.character, rw - 180, 0, 110, rh, { px = px, color = if me then C.inkMuted else C.muted, align = RIGHT })
		Kit.text(f, "Earned", `+{Format.number(r.earned)}`, rw - 70, 0, 60, rh, { px = px, bold = true, color = if me then C.ink else C.amber, align = RIGHT })
		enter(f, after + i * 0.06, 0, 8)
	end
	return back
end

function ResultController.stop()
	if current then
		current()
	end
end

-- `preview`: from the test menu, where nobody is in a match.
function ResultController.show(payload: any, preview: boolean?)
	ResultController.stop()
	local rows = ResultController.rows(payload.players)
	local seen = preview == true
	for _, r in rows do
		seen = seen or r.uid == player.UserId
	end
	local camera = Workspace.CurrentCamera
	if not seen or camera == nil then
		return -- whoever was in the lobby keeps doing what they were doing
	end
	local winner: string? = if payload.winner == "Hero" or payload.winner == "Variant" then payload.winner else nil
	local whos = {}
	for _, r in rows do
		local data = if r.team == "Variant" then VariantData[r.id] else HeroData[r.id]
		if r.team == winner and not r.left and data then
			local who: any = EntranceController.look(data, r.skin, r.avatar or r.uid)
			who.id = r.id
			table.insert(whos, who)
		end
	end

	local gui = Kit.screen("Result", 45)
	local black = Instance.new("Frame")
	black.Name = "Black"
	Kit.bleed(black)
	black.BorderSizePixel = 0
	black.BackgroundColor3 = Color3.fromRGB(5, 7, 6)
	black.BackgroundTransparency = 1
	black.ZIndex = 9
	black.Parent = gui
	Motion.to(black, 0.22, { BackgroundTransparency = 0 })
	Cover.set("result", true)

	local over = false
	local scene: ResultSet.Scene? = nil
	local oldFov = camera.FieldOfView
	local conns: { RBXScriptConnection } = {}
	local endsAt = tonumber(payload.endsAt) or (Workspace:GetServerTimeNow() + MatchConfig.ResultSeconds)
	local function close()
		if over then
			return
		end
		over = true
		current = nil
		for _, c in conns do
			c:Disconnect()
		end
		RunService:UnbindFromRenderStep(STEP)
		if scene then
			scene.destroy()
			camera.FieldOfView = oldFov
			Cover.giveBackCamera()
		end
		Workspace:SetAttribute("ResultScene", nil)
		Cover.set("result", false)
		gui:Destroy()
	end
	current = close

	task.spawn(function()
		-- who was far away has no avenue yet: the black waits a moment for it
		local waited = os.clock()
		task.spawn(function()
			pcall(function()
				(player :: any):RequestStreamAroundAsync(ResultSet.SITE.Position, STREAM)
			end)
			waited = -math.huge
		end)
		task.wait(0.26)
		while not over and os.clock() - waited < STREAM and waited > 0 do
			task.wait()
		end
		if over then
			return
		end
		Workspace:SetAttribute("ResultScene", true) -- TrafficController leaves the avenue free
		local set = ResultSet.new(Workspace, whos)
		scene = set
		local view = Kit.now(gui)
		local began = os.clock()
		camera.CameraType = Enum.CameraType.Scriptable
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 5, function()
			local cam = Workspace.CurrentCamera
			if cam == nil then
				return
			end
			if cam.CameraType ~= Enum.CameraType.Scriptable then
				cam.CameraType = Enum.CameraType.Scriptable
			end
			local cf, fov = set.set(if Motion.reduced() then 9 + (os.clock() - began) else os.clock() - began, view)
			cam.CFrame, cam.FieldOfView = cf, fov
		end)
		local back: TextButton
		local function lay(late: boolean)
			back = ResultController.draw(gui, view, winner, payload.reason, rows, player.UserId, late)
			back.Activated:Connect(function()
				if not preview then
					Net.get("Match"):FireServer("Lobby")
				end
				close()
			end)
		end
		lay(false)
		table.insert(conns, camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.wait() -- the safe area follows
			if over then
				return
			end
			view = Kit.now(gui) -- the phone was turned
			lay(true)
		end))
		Motion.to(black, 0.35, { BackgroundTransparency = 1 })
		while not over do
			local left = math.max(0, math.ceil(endsAt - Workspace:GetServerTimeNow()))
			local label = back:FindFirstChild("Label") :: TextLabel?
			if label then
				label.Text = `Voltar ao lobby ({left})`
			end
			if left <= 0 and preview then
				close()
			end
			task.wait(0.2)
		end
	end)
end

-- The test menu: made-up numbers, this player among the winners.
function ResultController.preview()
	ResultController.show({
		winner = "Hero", reason = "AllVariantsDown", endsAt = Workspace:GetServerTimeNow() + MatchConfig.ResultSeconds,
		players = {
			{ uid = player.UserId, name = player.DisplayName, team = "Hero", id = "Flare", character = "Fulgor", earned = 370, eliminations = 2, assists = 1, saves = 2,
				pay = { { key = "Participation", count = 1, paid = 50 }, { key = "Win", count = 1, paid = 150 }, { key = "Elimination", count = 2, paid = 120 }, { key = "Assist", count = 1, paid = 30 }, { key = "SavePedestrian", count = 2, paid = 20 } } },
			{ uid = 0, name = "Exemplo 1", team = "Hero", id = "Colorado", character = "El Colorado", earned = 290, eliminations = 1 },
			{ uid = 0, name = "Exemplo 2", team = "Variant", id = "Butcher", character = "Prisioneiro", earned = 230, eliminations = 1, buildings = 4, broken = 90 },
			{ uid = 0, name = "Exemplo 3", team = "Variant", id = "Tyrant", character = "Calvo", earned = 170, broken = 60 },
		},
	}, true)
end

function ResultController.start()
	Net.get("MatchEvent").OnClientEvent:Connect(function(kind: string, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "Result" then
			ResultController.show(payload)
		elseif kind == "Phase" and payload.phase ~= "Result" then
			ResultController.stop()
		end
	end)
end

return ResultController
