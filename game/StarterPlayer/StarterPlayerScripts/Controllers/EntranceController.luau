--!strict
-- The arrival of the variants, on this client. The server says who and at what server time (MatchEvent "Entrance"), so
-- everybody in the match sees the same thing at the same moment; the scene itself is built and moved here, live
-- (VariantEntrance). TrainController hands over its black screen (play) and gets it back at the end.
-- Nobody can be hurt meanwhile (MatchService.truce); "Pular" only ends the picture for whoever pressed it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local Quality = require(Shared:WaitForChild("Util"):WaitForChild("Quality"))
local CharacterBuilder = require(Shared:WaitForChild("Character"):WaitForChild("CharacterBuilder"))
local SkinData = require(Shared:WaitForChild("Config"):WaitForChild("SkinData"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local VariantData = require(Shared:WaitForChild("Config"):WaitForChild("VariantData")) :: any
local VariantEntrance = require(Shared:WaitForChild("Lobby"):WaitForChild("VariantEntrance"))
local Cover = require(Shared:WaitForChild("Ui"):WaitForChild("Cover"))
local Kit = require(Shared:WaitForChild("Ui"):WaitForChild("Kit"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local player = Players.LocalPlayer
local C = Theme.color

local EntranceController = {}

export type Face = { uid: number, name: string, id: string, skin: string? }

local STEP = "HvVEntrance"
local LATEST = 2.4 -- who arrives after this much of it goes straight to the game
local FADE_IN = 0.3
local SITE = CFrame.new(60, 330, 520) -- over the roofs, looking across the centre
EntranceController.SITE = SITE
local CUES = { -- second, sound, loudness, pitch
	{ 0.12, "Overheat", 0.9, 0.8 }, { 0.5, "BeamStart", 0.7, 0.62 }, { 0.75, "Impulse", 0.8, 1 }, { 1.25, "TakeOff", 0.9, 0.9 },
	{ 1.7, "Impulse", 0.55, 1.15 }, { VariantEntrance.LEAVE_AT + 0.05, "Impulse", 1, 0.85 }, { VariantEntrance.LEAVE_AT + 0.35, "TakeOff", 1, 0.8 },
} :: { { any } }

local pending: { at: number, list: { Face } }? = nil
local running: { stop: () -> () }? = nil

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- Who the server named, as the scene wants them. Skips what this client does not know (pure; tested).
function EntranceController.faces(list: any): { Face }
	local out = {}
	if type(list) == "table" then
		for _, f in list do
			if type(f) == "table" and VariantData[f.id] ~= nil and #out < VariantEntrance.MAX then
				table.insert(out, { uid = tonumber(f.uid) or 0, name = tostring(f.name or ""), id = f.id, skin = if type(f.skin) == "string" then f.skin else nil })
			end
		end
	end
	return out
end

-- How somebody looks: their character with the skin they wear. `uid`: whose avatar it is, if the skin is that.
function EntranceController.look(data: any, skinId: string?, uid: number?): { palette: any, rig: string?, look: { string }? }
	local skin: any = if skinId then SkinData.ById[skinId] else nil
	if skin and skin.owner == data.id then
		return { palette = skin.palette or data.palette, rig = CharacterBuilder.rigOf(data, skin, uid), look = skin.look }
	end
	return { palette = data.palette, rig = data.rig }
end

-- Where the plates go: a column at the bottom right, or rows across the bottom of a standing phone (pure; tested).
function EntranceController.plate(view: Kit.View, i: number, n: number): (number, number, number, number)
	local w, h, gap, edge = Kit.by(view, 300, 216, view.w - 24), Kit.by(view, 68, 46, 50), Kit.by(view, 8, 5, 6), Kit.by(view, 32, 12, 12)
	return view.w - edge - w, view.h - edge - h - (n - i) * (h + gap), w, h
end

function EntranceController.plates(root: Instance, view: Kit.View, list: { Face }, me: number): { Frame }
	local out = {}
	for i, f in list do
		local def = VariantData[f.id]
		local x, y, w, h = EntranceController.plate(view, i, #list)
		local p = Kit.plate(root, `Plate{i}`, x, y, w, h)
		local bar = Kit.by(view, 12, 9, 10)
		Kit.box(p, "Line", 0, 0, bar, h - Theme.lip, C.variant)
		local left = bar + Kit.by(view, 16, 10, 12)
		local big = Kit.by(view, 28, 19, 22)
		local mine = f.uid == me
		local who = if mine then "Você" else f.name
		local top = Kit.by(view, 8, 3, 4)
		Kit.text(p, "PlateName", def.name, left, top, w - left - 90, big + 4, { px = big, bold = true })
		Kit.text(p, "PlateStyle", def.style or "", left, top + big + 3, w - left - 16, 18, { px = Kit.by(view, 16, 14, 14), color = C.muted })
		Kit.text(p, "PlateWho", who, w - 108, top, 96, big + 4, { px = Kit.by(view, 17, 15, 16), bold = mine, color = if mine then C.amber else C.cream, align = Enum.TextXAlignment.Right })
		p.Visible = false
		table.insert(out, p)
	end
	return out
end

-- The small ones behind them in the test menu: every variant, over and over.
local function everyone(): { VariantEntrance.Who }
	local out = {}
	for _, def in VariantData do
		table.insert(out, { palette = def.palette, rig = def.rig, id = def.id })
	end
	table.sort(out, function(a, b)
		return a.id < b.id
	end)
	return out :: any
end

-- Runs a scene that began at server time `at`. `onDone` is called once, with the screen black. A match shows only who is
-- in `list`, each of them once; `crowded` (the test menu) fills the sky behind them.
function EntranceController.run(list: { Face }, at: number, onDone: () -> (), crowded: boolean?)
	EntranceController.stop()
	local camera = Workspace.CurrentCamera
	if camera == nil or #list == 0 then
		onDone()
		return
	end
	local whos = {}
	for i, f in list do
		whos[i] = EntranceController.look(VariantData[f.id], f.skin, f.uid)
	end
	local scene = VariantEntrance.new(Workspace, SITE, whos, if crowded then everyone() else nil, Quality.pick(4, 7, VariantEntrance.EXTRAS))

	local gui = Kit.screen("Entrance", 60)
	local view = Kit.now(gui)
	local root = Kit.root(gui, view, "Stage")
	local shown = EntranceController.plates(root, view, list, player.UserId)
	local black = Instance.new("Frame")
	black.Name = "Black"
	Kit.bleed(black)
	black.BorderSizePixel = 0
	black.BackgroundColor3 = Color3.fromRGB(5, 7, 6)
	black.ZIndex = 5
	black.Parent = gui

	Cover.set("entrance", true)
	local oldFov = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	local calm = Motion.reduced() or SettingsController.get("cameraShake") <= 0 or SettingsController.get("reduceFlashes") == true
	local held: BasePart? = nil -- the own body stands still meanwhile
	local skipAt = math.huge
	local over = false
	local cue, named = 1, 0
	local function finish()
		if over then
			return
		end
		over = true
		running = nil
		RunService:UnbindFromRenderStep(STEP)
		scene.destroy()
		gui:Destroy()
		camera.FieldOfView = oldFov
		if held then
			held.Anchored = false
		end
		Cover.set("entrance", false)
		onDone()
	end
	running = { stop = finish }

	local _, right = Kit.topbar(camera.ViewportSize.X)
	local bw = Kit.by(view, 116, 96, 96)
	Kit.button(root, "Skip", "Pular", view.w - 16 - bw - right / view.scale, Kit.by(view, 16, 10, 56), bw, 44, "plain", function()
		skipAt = math.min(skipAt, now() - at)
	end)

	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 5, function() -- after whoever else moves the camera
		local t = now() - at
		if t >= VariantEntrance.SECONDS or t >= skipAt + 0.22 or t < -20 then
			finish()
			return
		end
		local cam = Workspace.CurrentCamera
		if cam == nil then
			return
		end
		local v = cam.ViewportSize
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable -- a new body gives it back
		end
		local cf, fov = scene.set(math.max(t, 0), v.X / math.max(v.Y, 1), calm)
		cam.CFrame, cam.FieldOfView = cf, fov
		local dark = math.max(1 - math.max(t, 0) / FADE_IN, (t - VariantEntrance.DARK_AT) / (VariantEntrance.SECONDS - VariantEntrance.DARK_AT), (t - skipAt) / 0.2)
		black.BackgroundTransparency = 1 - math.clamp(dark, 0, 1)
		while cue <= #CUES and t >= CUES[cue][1] do
			if t < CUES[cue][1] + 0.3 then
				SoundKit.play(CUES[cue][2], cf.Position, CUES[cue][3], CUES[cue][4])
			end
			cue += 1
		end
		while named < #shown and t >= VariantEntrance.NAME_AT + named * 0.12 do
			named += 1
			Kit.arrive(shown[named], 0, 26, 0)
		end
		local character = player.Character
		local body = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if body and body ~= held then
			held = body
			body.Anchored = true
		end
	end)
end

function EntranceController.stop()
	if running then
		running.stop()
	end
end

-- TrainController asks with its screen black: is there a scene to show? Then `onDone` gives the screen back.
function EntranceController.play(onDone: () -> ()): boolean
	local p = pending
	pending = nil
	if p == nil or #p.list == 0 or now() - p.at > LATEST then
		return false
	end
	EntranceController.run(p.list, p.at, onDone)
	return true
end

-- The test menu: the whole formation, with one of each variant in front, for this player only.
function EntranceController.preview()
	if running then
		return
	end
	local list: { Face } = {}
	for id in VariantData do
		table.insert(list, { uid = 0, name = "Exemplo", id = id })
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	list[1].uid = player.UserId
	EntranceController.run(list, now() + 0.2, Cover.giveBackCamera, true)
end

function EntranceController.start()
	Net.get("MatchEvent").OnClientEvent:Connect(function(kind: string, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "Entrance" and type(payload.at) == "number" then
			pending = { at = payload.at, list = EntranceController.faces(payload.list) }
		elseif kind == "Phase" and payload.phase ~= "Match" then
			pending = nil
			EntranceController.stop()
			if payload.phase == "Draft" then
				-- everyone is still far away in the lobby: have the city under the scene loaded before it starts
				task.spawn(pcall, function()
					(player :: any):RequestStreamAroundAsync(SITE.Position, 12)
				end)
			end
		end
	end)
end

return EntranceController
