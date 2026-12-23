--!strict
-- Night look on the client: when CityState.TimeOfDay is Night, a share of the windows
-- (tag WindowGlass) glows warm and street lamps (tag NightLight) switch on; at Sunset only the
-- lamps. Day restores the original look. Works with streaming: parts that stream in later are
-- handled by the tag-added signals.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared:WaitForChild("Config"):WaitForChild("CityConfig"))

local NightController = {}

local CFG = CityConfig.Lighting
local WINDOW = Color3.fromRGB(CFG.WindowColor[1], CFG.WindowColor[2], CFG.WindowColor[3])
-- lamps, an office's cold light, a dim room: a lit facade is never one flat yellow
local WINDOW_TONES = { WINDOW, WINDOW, Color3.fromRGB(146, 156, 166), Color3.fromRGB(122, 104, 82) }

type Original = { color: Color3, material: Enum.Material, transparency: number }
local originals: { [BasePart]: Original } = setmetatable({}, { __mode = "k" }) :: any
local mode = "Day"

-- Stable "is this window lit" from its position, so every client agrees.
local function lit(part: BasePart): boolean
	local p = part.Position
	local h = math.abs(math.floor(p.X * 0.37 + p.Y * 1.91 + p.Z * 0.73)) % 100
	return h < CFG.WindowLitShare * 100
end

local function applyWindow(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	if mode == "Night" and lit(part) then
		if originals[part] == nil then
			originals[part] = { color = part.Color, material = part.Material, transparency = part.Transparency }
		end
		local p = part.Position
		part.Color = WINDOW_TONES[math.abs(math.floor(p.X * 1.3 + p.Y * 0.71 + p.Z * 2.1)) % #WINDOW_TONES + 1]
		part.Material = Enum.Material.Neon
		part.Transparency = 0.15
	else
		local o = originals[part]
		if o then
			part.Color = o.color
			part.Material = o.material
			part.Transparency = o.transparency
			originals[part] = nil
		end
	end
end

local function applyLamp(light: Instance)
	if light:IsA("Light") then
		light.Enabled = mode ~= "Day"
	end
	if light:IsA("Light") or light:IsA("BasePart") then -- a part: a sign or a map that lights up without a light of its own
		local head = if light:IsA("Light") then light.Parent else light
		if head and head:IsA("BasePart") then
			head.Material = if mode ~= "Day" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

local function applyAll()
	for _, part in CollectionService:GetTagged("WindowGlass") do
		applyWindow(part)
	end
	for _, light in CollectionService:GetTagged("NightLight") do
		applyLamp(light)
	end
end

function NightController.start()
	local state = ReplicatedStorage:WaitForChild("CityState")
	local function refresh()
		local value = state:GetAttribute("TimeOfDay")
		local new = if type(value) == "string" then value else "Day"
		if new ~= mode then
			mode = new
			applyAll()
		end
	end
	state:GetAttributeChangedSignal("TimeOfDay"):Connect(refresh)
	CollectionService:GetInstanceAddedSignal("WindowGlass"):Connect(applyWindow)
	CollectionService:GetInstanceAddedSignal("NightLight"):Connect(applyLamp)
	refresh()
end

return NightController
