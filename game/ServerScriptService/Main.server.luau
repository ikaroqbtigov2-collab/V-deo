--!strict
-- Server entry point. Start order:
--   1. Net.setup        (remotes + MatchState exist before anyone waits for them)
--   2. data validation  (bad data is reported loudly at boot)
--   3. ProfileService   (profiles load as players join)
--   4. LobbyService     (telão, podiums, scoreboard)
--   5. DummyService     (training dummies)
--   6. MatchService     (round loop; spawns players once their profile is ready)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Util = Shared:WaitForChild("Util")
local Services = script.Parent:WaitForChild("Services")

local Net = require(Util:WaitForChild("Net"))
Net.setup()

-- Replicated match state. Created before any service starts: LobbyService and clients wait for it.
if ReplicatedStorage:FindFirstChild("MatchState") == nil then
	local state = Instance.new("Folder")
	state.Name = "MatchState"
	state:SetAttribute("Phase", "Intermission")
	state:SetAttribute("PhaseEndsAt", 0)
	state:SetAttribute("StatusText", "")
	state.Parent = ReplicatedStorage
end

local DataValidator = require(Util:WaitForChild("DataValidator"))
local report = DataValidator.validate(
	require(Config:WaitForChild("HeroData")),
	require(Config:WaitForChild("VariantData")),
	require(Config:WaitForChild("SkinData")),
	require(Config:WaitForChild("AssetIds"))
)
for _, message in report.errors do
	warn(`[DataValidator] {message}`)
end
if not report.ok then
	warn(`[DataValidator] {#report.errors} data error(s); fix the Config modules`)
end

local order = { "ProfileService", "LobbyService", "DummyService", "MatchService" }
for _, name in order do
	local service = require(Services:WaitForChild(name)) :: any
	local ok, err = pcall(service.start)
	if not ok then
		warn(`[Main] {name} failed to start: {err}`)
	end
end
