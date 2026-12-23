--!strict
-- The draw, for whoever became a variant: a strip of the four variants runs past a frame, slows down by itself and
-- stops on theirs; then who they are. The server has already decided (MatchEvent "Roulette"); this only shows it.
-- It is over before the train's boarding shot begins.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EntranceController = require(script.Parent:WaitForChild("EntranceController"))
local ClipPlayer = require(Shared:WaitForChild("Combat"):WaitForChild("ClipPlayer"))
local Cover = require(Shared:WaitForChild("Ui"):WaitForChild("Cover"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Kit = require(Shared:WaitForChild("Ui"):WaitForChild("Kit"))
local Motion = require(Shared:WaitForChild("Ui"):WaitForChild("Motion"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local RigPreview = require(Shared:WaitForChild("Lobby"):WaitForChild("RigPreview"))
local SoundKit = require(Shared:WaitForChild("Audio"):WaitForChild("SoundKit"))
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local VariantData = require(Shared:WaitForChild("Config"):WaitForChild("VariantData")) :: any

local player = Players.LocalPlayer
local C = Theme.color

local DrawController = {}

DrawController.SPIN = 3.4 -- seconds
DrawController.STAY = 8 -- all of it; the camera boards the train at 9 (TrainTimeline.CAM0)
local START, STOP = 1.5, 15 -- where the strip begins and stops, in cards
local COPIES = 2 -- of each variant: enough for the widest screen

local ids: { string } = {}
for id in VariantData do
	table.insert(ids, id)
end
table.sort(ids)

local current: (() -> ())? = nil

-- Which card is in the frame at `t` (pure; tested): fast, then slower and slower, no jerk.
function DrawController.at(t: number): number
	local u = math.clamp(t / DrawController.SPIN, 0, 1)
	return START + (STOP - START) * (1 - (1 - u) ^ 3.2)
end

-- Who is on card `i` of the strip that stops on `win` (pure; tested).
function DrawController.card(i: number, win: string): string
	local place = table.find(ids, win) or 1
	return ids[(i - STOP + place - 1) % #ids + 1]
end

function DrawController.stop()
	if current then
		current()
	end
end

-- The screen under `gui`. `set(t)` puts everything where it is at `t`; `stopped()` once, when the strip stops.
function DrawController.build(gui: Instance, view: Kit.View, id: string, skinOf: (string) -> string?): { set: (t: number) -> (), stopped: (quiet: boolean) -> () }
	local def = VariantData[id]
	local root = Kit.root(gui, view, "Stage")
	local cw, ch = Kit.by(view, 220, 132, 220), Kit.by(view, 300, 176, 300)
	local midY = view.h / 2 - Kit.by(view, 46, 40, 90)

	local band = Kit.box(root, "Reel", -Kit.BLEED, midY - ch / 2, view.w + Kit.BLEED * 2, ch, C.well)
	band.ClipsDescendants = true
	Kit.box(root, "Top", -Kit.BLEED, midY - ch / 2 - 3, view.w + Kit.BLEED * 2, 3, C.lip)
	Kit.box(root, "Bottom", -Kit.BLEED, midY + ch / 2, view.w + Kit.BLEED * 2, 3, C.lip)
	local count = #ids * COPIES
	local cards: { { frame: Frame, shade: Frame, pose: RigPreview.Posed } } = {}
	local nameH = Kit.by(view, 38, 26, 38)
	for k = 1, count do
		local who = VariantData[DrawController.card(k, id)]
		local look = EntranceController.look(who, skinOf(who.id), if player then player.UserId else nil)
		local f = Kit.box(band, `Card{k}`, 0, 0, cw - 3, ch, C.enamel)
		local window = Kit.window(f, "Figure", 0, 0, cw - 3, ch - nameH, C.enamel)
		local posed = RigPreview.showPosed(window, look.palette, look.rig, true)
		posed.set(ClipPlayer.sample("parado", k * 40))
		Kit.text(f, "CardName", who.name, 0, ch - nameH, cw - 3, nameH - 2, { px = Kit.by(view, 19, 16, 19), bold = true, align = Enum.TextXAlignment.Center })
		local shade = Kit.box(f, "Shade", 0, 0, cw - 3, ch, C.well)
		shade.BackgroundTransparency = 1
		shade.ZIndex = 4
		table.insert(cards, { frame = f, shade = shade, pose = posed })
	end

	local gate = Kit.box(root, "Gate", view.w / 2 - cw / 2 - 3, midY - ch / 2 - 7, cw + 3, ch + 14)
	gate.ZIndex = 5
	local line = Instance.new("UIStroke")
	line.Thickness = Kit.by(view, 5, 4, 5) * view.scale
	line.Color = C.cream
	line.LineJoinMode = Enum.LineJoinMode.Miter
	line.Parent = gate

	local hw, hh = Kit.by(view, 280, 210, 260), Kit.by(view, 48, 34, 46)
	local head = Kit.plate(root, "Head", (view.w - hw) / 2, midY - ch / 2 - hh - Kit.by(view, 22, 14, 22), hw, hh)
	Kit.text(head, "HeadText", "Você é uma variante", 0, 0, hw, hh - 3, { px = Kit.by(view, 25, 18, 24), bold = true, align = Enum.TextXAlignment.Center })

	-- who it is: under the strip
	local iw, ih = Kit.by(view, 760, 690, view.w - 24), Kit.by(view, 128, 88, 262)
	local info = Kit.plate(root, "Info", (view.w - iw) / 2, midY + ch / 2 + Kit.by(view, 22, 14, 20), iw, ih)
	local lw = Kit.by(view, 270, 230, iw - 32)
	Kit.text(info, "Name", def.name, Kit.by(view, 20, 14, 16), Kit.by(view, 22, 12, 10), lw, Kit.by(view, 42, 32, 38), { px = Kit.by(view, 38, 28, 34), bold = true })
	Kit.text(info, "Style", `{def.style}, {Format.number(def.health)} de vida`, Kit.by(view, 20, 14, 16), Kit.by(view, 68, 46, 50), lw, 22, { px = Kit.by(view, 17, 15, 16), color = C.muted })
	local mx, my = Kit.by(view, 300, 250, 12), Kit.by(view, 14, 8, 82)
	local mw, mh = Kit.by(view, 218, 210, iw - 24), Kit.by(view, 46, 34, 38)
	for i, key in { "Q", "E", "R", "G" } do
		local col, row = (i - 1) % 2, (i - 1) // 2
		if view.device == "port" then
			col, row = 0, i - 1
		end
		Kit.move(info, `Move{key}`, key, def.abilities[key].name, mx + col * (mw + 6), my + row * (mh + 6), mw, mh, Kit.by(view, 16, 15, 16))
	end
	info.Visible = false

	local done = false
	return {
		set = function(t)
			local at = DrawController.at(t)
			for k, c in cards do
				local i = k + math.round((at - k) / count) * count -- the copy of this card nearest to the frame
				c.frame.Position = UDim2.fromOffset(Kit.BLEED + view.w / 2 + (i - at - 0.5) * cw, 0)
				if done and i == STOP then
					c.pose.set(RigPreview.idle(t))
				end
			end
		end,
		stopped = function(quiet)
			done = true
			line.Color = C.variant
			for k, c in cards do
				if (k - STOP) % count ~= 0 then
					Motion.to(c.shade, if quiet then 0 else 0.25, { BackgroundTransparency = 0.18 })
				end
			end
			if quiet then
				info.Visible = true
			else
				Kit.arrive(info, 0, 0, 12)
			end
		end,
	}
end

function DrawController.play(id: string)
	if VariantData[id] == nil then
		return
	end
	DrawController.stop()
	local gui = Kit.screen("Draw", 40)
	Cover.set("draw", true)
	local screen = DrawController.build(gui, Kit.now(gui), id, function(who)
		local skin = player:GetAttribute(`Skin_{who}`)
		return if type(skin) == "string" then skin else nil
	end)
	local began, still = os.clock(), Motion.reduced()
	local done, last = false, math.floor(START + 0.5)
	local conn: RBXScriptConnection
	local function close()
		current = nil
		conn:Disconnect()
		Cover.set("draw", false)
		gui:Destroy()
	end
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - began
		if still then
			t += DrawController.SPIN
		end
		screen.set(t)
		local now = math.floor(DrawController.at(t) + 0.5)
		if now ~= last and not still then
			last = now
			SoundKit.play("Tick")
		end
		if not done and t >= DrawController.SPIN then
			done = true
			SoundKit.play("VariantDrawn")
			screen.stopped(false)
		end
		if t >= DrawController.STAY then
			close()
		end
	end)
	current = close
end

function DrawController.start()
	Net.get("MatchEvent").OnClientEvent:Connect(function(kind: string, payload: any)
		if kind == "Roulette" and type(payload) == "table" and type(payload.id) == "string" then
			DrawController.play(payload.id)
		elseif kind == "Phase" and type(payload) == "table" and payload.phase ~= "Draft" then
			DrawController.stop()
		end
	end)
end

return DrawController
