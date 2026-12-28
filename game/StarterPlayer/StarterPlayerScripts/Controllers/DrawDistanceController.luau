--!strict
-- "Distância de desenho": how far from the camera this client still draws the city. Client only. The city is cut in
-- squares the size of a block (250 studs, streets included); a square whose nearest edge is further than the setting
-- turns invisible here, a few pieces per frame, and comes back the same way. The ground and the roads always stay, so
-- nobody sees a hole; the air gets thicker with a short distance, so the edge does not show.
-- Works with streaming and with broken buildings: pieces that arrive or go are taken in or let go one by one.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))
local GraphicsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GraphicsConfig"))
local CityLayout = require(Shared:WaitForChild("City"):WaitForChild("CityLayout"))
local Cover = require(Shared:WaitForChild("Ui"):WaitForChild("Cover"))
local SettingsController = require(script.Parent:WaitForChild("SettingsController"))

local DrawDistanceController = {}

local BLOCK = CityLayout.BLOCK
local HOLD = 40 -- studs further before a square goes: no blinking on the line
local EVERY = 0.25
local PER_FRAME = 900 -- pieces switched in one frame
local ALWAYS = { Ground = true, Streets = true } :: { [string]: boolean }
local LONG = 260 -- a piece longer than this is a road or the ground, never a thing on it
local THICK = 0.42 -- the air at the shortest distance

type Cell = { x: number, z: number, items: { [Instance]: boolean }, hidden: boolean, turn: number }
type Job = { cell: Cell, turn: number, list: { Instance }, at: number }

local cells: { [string]: Cell } = {}
local home: { [Instance]: Cell } = {}
local jobs: { Job } = {}
local reach = GraphicsConfig.DEFAULT.drawDistance :: number

-- From a place to the nearest edge of a square, along the ground (pure; tested).
function DrawDistanceController.away(x: number, z: number, cx: number, cz: number): number
	local dx = math.max(math.abs(x - cx * BLOCK) - BLOCK / 2, 0)
	local dz = math.max(math.abs(z - cz * BLOCK) - BLOCK / 2, 0)
	return math.sqrt(dx * dx + dz * dz)
end

-- Whether a square that far is drawn; `was` = it was hidden until now (pure; tested).
function DrawDistanceController.hides(away: number, limit: number, was: boolean): boolean
	return limit < GraphicsConfig.NO_LIMIT and away > limit + (if was then 0 else HOLD)
end

-- The air for a distance, from the air of the hour (pure; tested).
function DrawDistanceController.air(density: number, limit: number): number
	local k = math.clamp((GraphicsConfig.DEFAULT.drawDistance - limit) / (GraphicsConfig.DEFAULT.drawDistance - 300), 0, 1)
	return density + math.max(THICK - density, 0) * k
end

local function put(item: Instance, hidden: boolean)
	if item:IsA("BasePart") then
		item.LocalTransparencyModifier = if hidden then 1 else 0
	elseif item:IsA("SurfaceGui") then
		item.Enabled = not hidden
	end
end

local function placeOf(item: Instance): Vector3?
	local part = if item:IsA("BasePart") then item elseif item:IsA("SurfaceGui") then item.Parent else nil
	if part == nil or not part:IsA("BasePart") or math.max(part.Size.X, part.Size.Z) > LONG then
		return nil
	end
	return part.Position
end

function DrawDistanceController.learn(item: Instance)
	local at = placeOf(item)
	if at == nil or home[item] then
		return
	end
	local x, z = math.floor(at.X / BLOCK + 0.5), math.floor(at.Z / BLOCK + 0.5)
	local key = `{x},{z}`
	local cell = cells[key]
	if cell == nil then
		cell = { x = x, z = z, items = {}, hidden = false, turn = 0 }
		cells[key] = cell
	end
	cell.items[item] = true
	home[item] = cell
	if cell.hidden then
		put(item, true)
	end
end

function DrawDistanceController.forget(item: Instance)
	local cell = home[item]
	if cell then
		home[item] = nil
		cell.items[item] = nil
	end
end

-- Which squares change; the pieces themselves wait in `jobs`.
function DrawDistanceController.look(at: Vector3, limit: number): number
	local n = 0
	for _, cell in cells do
		local hidden = DrawDistanceController.hides(DrawDistanceController.away(at.X, at.Z, cell.x, cell.z), limit, cell.hidden)
		if hidden ~= cell.hidden then
			n += 1
			cell.hidden = hidden
			cell.turn += 1
			local list = {}
			for item in cell.items do
				table.insert(list, item)
			end
			-- what comes back goes first: a missing building is worse than a late one
			table.insert(jobs, if hidden then #jobs + 1 else 1, { cell = cell, turn = cell.turn, list = list, at = 1 })
		end
	end
	return n
end

-- Switches up to `most` pieces; returns how many squares are still waiting.
function DrawDistanceController.work(most: number): number
	while most > 0 and jobs[1] do
		local job = jobs[1]
		if job.turn ~= job.cell.turn or job.at > #job.list then -- changed its mind meanwhile, or done
			table.remove(jobs, 1)
			continue
		end
		put(job.list[job.at], job.cell.hidden)
		job.at += 1
		most -= 1
	end
	return #jobs
end

function DrawDistanceController.clear()
	table.clear(jobs)
	for item, cell in home do
		if cell.hidden then
			put(item, false)
		end
	end
	table.clear(cells)
	table.clear(home)
end

function DrawDistanceController.start()
	reach = SettingsController.get("drawDistance")
	SettingsController.changed:Connect(function(key: string, value: any)
		if key == "drawDistance" then
			reach = value
		end
	end)
	local state = ReplicatedStorage:WaitForChild("CityState")
	local city = Workspace:WaitForChild("City")
	local function follow(folder: Instance)
		if ALWAYS[folder.Name] then
			return
		end
		folder.DescendantAdded:Connect(DrawDistanceController.learn)
		folder.DescendantRemoving:Connect(DrawDistanceController.forget)
		for i, d in folder:GetDescendants() do
			DrawDistanceController.learn(d)
			if i % 3000 == 0 then
				task.wait()
			end
		end
	end
	city.ChildAdded:Connect(follow)
	for _, folder in city:GetChildren() do
		task.spawn(follow, folder)
	end
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		if since >= EVERY then
			since = 0
			local camera = Workspace.CurrentCamera
			if camera and not Cover.on() then -- a scene that fills the screen has a camera and an air of its own
				DrawDistanceController.look(camera.CFrame.Position, reach)
				local preset = (CityConfig.Lighting.Presets :: any)[state:GetAttribute("TimeOfDay") or "Day"]
				local air = Lighting:FindFirstChildOfClass("Atmosphere")
				if preset and air then
					local density = DrawDistanceController.air(preset.AtmosphereDensity, reach)
					if math.abs(air.Density - density) > 0.001 then
						air.Density = density
					end
				end
			end
		end
		if jobs[1] then
			DrawDistanceController.work(PER_FRAME)
		end
	end)
end

return DrawDistanceController
