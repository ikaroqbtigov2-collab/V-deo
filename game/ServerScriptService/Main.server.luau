--!strict
-- Server entry point. Start order:
--   1. Net.setup        (remotes + MatchState exist before anyone waits for them)
--   2. data validation  (bad data is reported loudly at boot)
--   3. ProfileService   (profiles load as players join)
--   4. LobbyService     (telão, podiums, scoreboard), ShopService (loja / inventário)
--   5. DummyService     (training dummies), CombatService (fights), CharacterService (R6 bodies)
--   6. City services    (lighting, traffic, news, destruction, rescue, pedestrians: hook MatchService phases)
--   7. BotService, MatchService (round loop; spawns players once their profile is ready)
--   8. DriveService     (cars someone is driving), LiftService (a passenger on a flying hero's car), EmoteService, WarCamService + DebugService (the test menu)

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

-- Replicated city state: news, alerts, time of day, taken vehicles (Taken_<id>).
if ReplicatedStorage:FindFirstChild("CityState") == nil then
	local city = Instance.new("Folder")
	city.Name = "CityState"
	city:SetAttribute("TimeOfDay", "Day")
	city:SetAttribute("NewsText", "")
	city:SetAttribute("NewsAt", 0)
	city:SetAttribute("AlertRegion", "")
	city:SetAttribute("AlertUntil", 0)
	city.Parent = ReplicatedStorage
end

local DataValidator = require(Util:WaitForChild("DataValidator"))
local report = DataValidator.validate(
	require(Config:WaitForChild("HeroData")),
	require(Config:WaitForChild("VariantData")),
	require(Config:WaitForChild("SkinData")),
	require(Config:WaitForChild("AssetIds")),
	require(Config:WaitForChild("EmoteData"))
)
for _, message in report.errors do
	warn(`[DataValidator] {message}`)
end
if not report.ok then
	warn(`[DataValidator] {#report.errors} data error(s); fix the Config modules`)
end

local order = {
	"ProfileService",
	"LobbyService",
	"ShopService",
	"RobuxService", -- off: RobuxConfig.Enabled
	"DummyService",
	"CombatService",
	"CharacterService",
	"LightingService",
	"TrafficService",
	"NewsService",
	"DestructionService",
	"RescueService",
	"PedestrianService",
	"BotService",
	"MatchService",
	"DriveService",
	"LiftService",
	"EmoteService",
	"WarCamService",
	"DebugService",
}
for _, name in order do
	local service = require(Services:WaitForChild(name)) :: any
	local ok, err = pcall(service.start)
	if not ok then
		warn(`[Main] {name} failed to start: {err}`)
	end
end

-- Combat talks to the match, the city and the news through hooks (no require cycle).
local MatchService = require(Services:WaitForChild("MatchService")) :: any
local DestructionService = require(Services:WaitForChild("DestructionService")) :: any
local NewsService = require(Services:WaitForChild("NewsService")) :: any
local TrafficService = require(Services:WaitForChild("TrafficService")) :: any
require(Services:WaitForChild("CombatService")).setHooks({
	phase = MatchService.getPhase,
	truce = MatchService.truce,
	reportHit = MatchService.reportHit,
	impact = DestructionService.impact,
	sweep = DestructionService.sweep,
	pickBuildings = DestructionService.pickBuildings,
	uproot = DestructionService.uproot,
	demolish = DestructionService.demolish,
	heap = DestructionService.heap,
	grabCar = TrafficService.grab,
	keepCar = TrafficService.keep,
	news = function(pos: Vector3)
		NewsService.report("Fight", pos)
	end,
})
require(Services:WaitForChild("BotService")).connect({
	nearestCar = function(pos: Vector3, range: number): Vector3?
		local _, at = TrafficService.nearestVehicle(pos, range)
		return at
	end,
	buildings = DestructionService.pickBuildings,
	building = DestructionService.building,
})
