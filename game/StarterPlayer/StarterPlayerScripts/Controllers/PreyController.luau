--!strict
-- Whom Sinister marked (SinisterKit "Prey", sent only to him): a small mark over the hero, through the walls, or on the
-- edge of the screen towards them, with the distance. In reach of the leap the mark lights up. It goes away by itself.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Ui"):WaitForChild("Theme"))
local Net = require(Shared:WaitForChild("Util"):WaitForChild("Net"))
local TraceController = require(script.Parent:WaitForChild("TraceController"))

local player = Players.LocalPlayer
local PreyController = {}

local GOLD = Color3.fromRGB(212, 176, 42)
local DIM = Color3.fromRGB(122, 106, 54)

type Hunt = { mark: TraceController.Mark, who: Model, untilT: number, reach: number, bornT: number }
local hunt: Hunt? = nil
local gui: ScreenGui? = nil

local function drop()
	local h = hunt
	if h then
		hunt = nil
		h.mark.root:Destroy()
	end
end

local function screen(): ScreenGui?
	if gui and gui.Parent then
		return gui
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return nil
	end
	local g = Instance.new("ScreenGui")
	g.Name = "Prey"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = -5 -- under the HUD and its buttons
	g.Parent = playerGui
	gui = g
	return g
end

-- What the plate says at this distance (pure; tested).
function PreyController.write(mark: TraceController.Mark, name: string, distance: number, reach: number)
	local near = distance <= reach
	mark.title.Text = name
	mark.detail.Text = if near then "Ao alcance do salto" else `{math.floor(distance + 0.5)} m`
	mark.detail.TextColor3 = if near then GOLD else Theme.color.muted
	mark.pin.BackgroundColor3 = if near then GOLD else DIM
end

function PreyController.onFx(kind: string, p: any)
	if kind ~= "Prey" or type(p) ~= "table" then
		return
	end
	drop()
	local g = screen()
	if p.gone or typeof(p.who) ~= "Instance" or not p.who:IsA("Model") or g == nil then
		return
	end
	hunt = { mark = TraceController.build(g), who = p.who, untilT = tonumber(p.untilT) or 0, reach = tonumber(p.reach) or 40, bornT = os.clock() }
end

function PreyController.step()
	local h, camera = hunt, Workspace.CurrentCamera
	if h == nil or camera == nil then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local prey = h.who:FindFirstChild("HumanoidRootPart")
	local humanoid = h.who:FindFirstChildOfClass("Humanoid")
	if now > h.untilT or h.who.Parent == nil or prey == nil or not prey:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		drop()
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = if root then root.Position else camera.CFrame.Position
	local size = camera.ViewportSize
	local at = camera:WorldToViewportPoint(prey.Position + Vector3.new(0, 4.4, 0))
	local where = TraceController.place(at, size, if math.min(size.X, size.Y) < 500 then Vector2.new(96, 62) else Vector2.new(110, 90))
	h.mark.root.Position = UDim2.fromOffset(where.X, where.Y)
	h.mark.plate.Position = UDim2.fromOffset(0, -52) -- over the head, out of the way of the fight
	PreyController.write(h.mark, humanoid.DisplayName, (prey.Position - from).Magnitude, h.reach)
	local shown = math.min((os.clock() - h.bornT) / 0.18, (h.untilT - now) / 0.5, 1)
	h.mark.pin.BackgroundTransparency = 1 - shown
	h.mark.plate.BackgroundTransparency = 1 - 0.88 * shown
	h.mark.title.TextTransparency, h.mark.detail.TextTransparency = 1 - shown, 1 - shown
end

function PreyController.start()
	Net.get("CombatFx").OnClientEvent:Connect(PreyController.onFx)
	RunService.RenderStepped:Connect(PreyController.step)
end

return PreyController
