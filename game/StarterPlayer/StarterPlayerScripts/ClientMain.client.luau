--!strict
-- Client entry point. Start order: HudController (owns the HUD), ShopController + SettingsController
-- (menus), QualityController (how much is drawn), EntranceController (the variants arrive), DrawController (who became
-- which variant), TrainController (lobby train + boarding shot), ResultController (end of a match), TipsController (first match), SpectateController, the fight
-- (TouchController = phone controls, MovementController = running + shift lock, GraphicsController = "Configurações gráficas avançadas", FlightController,
-- HeroFxController = hero ability effects, ChannelController = the own held abilities,
-- CarController = the cars on screen, DriveController = the own car, LiftController = riding along, WebController = the swing on webs and what webs look like,
-- CombatController = input + poses, CapeController + MaskController = cloth in the wind, after the poses, EmoteController = the wheel + its music, EditController = the emote with a camera and sets of its own), then the
-- city: CityHudController (news + minimap), NightController, TrafficController, StreetPropController (lamps, benches, trees up close),
-- PedestrianController, DebrisController, BuildingFxController (smoke, fire, collapse).
-- Then SoundController: everything that is heard, from the same events.
-- WarCamController: the live camera on the bots' fights (it opens only when the server says so).
-- Last, DebugController: the test menu (nothing happens for whoever the server does not let in).
-- Then tells the server the client is ready so it can send the profile snapshot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"):WaitForChild("Net"))
local Controllers = script.Parent:WaitForChild("Controllers")

for _, name in {
	"HudController",
	"ShopController",
	"SettingsController",
	"QualityController",
	"EntranceController",
	"DrawController",
	"TrainController",
	"ResultController",
	"TipsController",
	"SpectateController",
	"TouchController",
	"MovementController",
	"GraphicsController",
	"FlightController",
	"HeroFxController",
	"ChannelController",
	"ColoradoController",
	"VariantController",
	"TraceController",
	"PreyController",
	"CarController",
	"DriveController",
	"LiftController",
	"WebController",
	"CombatController",
	"CapeController",
	"MaskController",
	"EmoteController",
	"EditController",
	"CityHudController",
	"NightController",
	"TrafficController",
	"StreetPropController",
	"PedestrianController",
	"DebrisController",
	"BuildingFxController",
	"SoundController",
	"WarCamController",
	"DebugController",
} do
	local controller = require(Controllers:WaitForChild(name)) :: any
	local ok, err = pcall(controller.start)
	if not ok then
		warn(`[ClientMain] {name} failed to start: {err}`)
	end
end

Net.get("ClientReady"):FireServer()
