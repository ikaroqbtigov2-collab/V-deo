--!strict
-- Forces R6 and dresses every character.
--   * At start it makes sure StarterPlayer.StarterCharacter exists (an R6 rig from
--     CharacterBuilder), so every LoadCharacter gives an R6 body whatever the avatar settings say.
--   * prepare(player, character) runs after each spawn (MatchService calls it): if the body is not
--     R6 it is replaced by an R6 rig in the same place; then the default Animate script is removed
--     (RigAnimator poses the joints), the costume of the hero / variant is put on, speed and jump
--     are set and the character is handed to CombatService.
-- Touch movement is Scriptable: TouchController draws its own stick and buttons.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local CharacterBuilder = require(Shared:WaitForChild("Character"):WaitForChild("CharacterBuilder"))
local CombatConfig = require(Shared:WaitForChild("Combat"):WaitForChild("CombatConfig"))
local HeroData = require(Config:WaitForChild("HeroData"))
local SkinData = require(Config:WaitForChild("SkinData"))
local VariantData = require(Config:WaitForChild("VariantData"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))

local CharacterService = {}

-- What a character is: team ("Hero" | "Variant" | "Lobby"), kind ("Hero" | "Variant"), data id.
export type Info = { team: string, kind: string, id: string }

local function infoFor(player: Player, character: Model): Info
	local team = character:GetAttribute("Team") or player:GetAttribute("Team")
	local id = character:GetAttribute("CharacterId") or player:GetAttribute("CharacterId")
	if player:GetAttribute("InMatch") and (team == "Hero" or team == "Variant") and type(id) == "string" then
		return { team = team, kind = team, id = id }
	end
	local equipped = player:GetAttribute("EquippedHero")
	return { team = "Lobby", kind = "Hero", id = if type(equipped) == "string" and HeroData[equipped] then equipped else "Rookie" }
end

local function defOf(info: Info): any
	if info.kind == "Variant" then
		return VariantData[info.id]
	end
	return HeroData[info.id] or HeroData.Rookie
end

function CharacterService.ensureStarterCharacter(): Model
	local existing = StarterPlayer:FindFirstChild("StarterCharacter")
	if existing and existing:IsA("Model") and CharacterBuilder.isR6(existing) then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local rig = CharacterBuilder.starter()
	rig.Name = "StarterCharacter"
	rig.Parent = StarterPlayer
	return rig
end

-- Replaces a non-R6 body with an R6 rig at the same spot. Returns the R6 character.
local function forceR6(player: Player, character: Model): Model
	if CharacterBuilder.isR6(character) then
		return character
	end
	warn(`[CharacterService] {player.Name} spawned with a non-R6 body; replacing it`)
	local pivot = character:GetPivot()
	local rig = CharacterBuilder.rig(player.Name, CFrame.new(pivot.Position - Vector3.new(0, 3, 0)) * pivot.Rotation)
	for _, attr in { "Team", "CharacterId" } do
		rig:SetAttribute(attr, character:GetAttribute(attr))
	end
	local oldHumanoid = character:FindFirstChildOfClass("Humanoid")
	local newHumanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	if oldHumanoid then
		newHumanoid.MaxHealth = oldHumanoid.MaxHealth
		newHumanoid.Health = oldHumanoid.Health
	end
	player.Character = rig
	rig.Parent = workspace
	character:Destroy()
	return rig
end

-- Runs after every spawn. Returns the (possibly replaced) character.
function CharacterService.prepare(player: Player, character: Model): Model
	character = forceR6(player, character)
	local animate = character:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	local info = infoFor(player, character)
	local def = defOf(info)
	if info.team ~= "Lobby" then
		local regen = character:FindFirstChild("Health")
		if regen and regen:IsA("Script") then
			regen:Destroy() -- no passive regeneration in a match
		end
	end
	local flies = info.kind == "Variant" or (def and def.flies == true)
	-- the player's equipped skin for this character (lobby and match alike): its colours and pieces
	local skinId = player:GetAttribute(`Skin_{info.id}`)
	local skin = if type(skinId) == "string" then SkinData.ById[skinId] else nil
	if skin and skin.owner ~= info.id then
		skin = nil
	end
	if def then
		CharacterBuilder.dress(character, if skin then skin.palette else def.palette, flies, if skin then skin.look else nil)
	end
	character:SetAttribute("Skin", if skin then skin.id else "Default")
	character:SetAttribute("Team", info.team)
	character:SetAttribute("Kind", info.kind)
	character:SetAttribute("CharacterId", info.id)
	character:SetAttribute("CanFly", flies)
	character:SetAttribute("Flying", false)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if info.team == "Lobby" and def then
			humanoid.MaxHealth = def.health
			humanoid.Health = def.health
		end
		humanoid.UseJumpPower = true
		humanoid.JumpPower = CombatConfig.JumpPower
		humanoid.WalkSpeed = (CombatConfig.Speed :: any)[info.team] or CombatConfig.Speed.Lobby
		humanoid.BreakJointsOnDeath = false
	end
	player:SetAttribute("CharacterName", if def then def.name else "")
	CombatService.register(character, {
		player = player,
		team = info.team,
		kind = info.kind,
		id = info.id,
		abilities = if def then def.abilities else {},
	})
	return character
end

-- In the lobby, a new equipped hero or skin is put on at once (no respawn).
local function onEquipChanged(player: Player, name: string)
	if name ~= "EquippedHero" and string.sub(name, 1, 5) ~= "Skin_" then
		return
	end
	if player:GetAttribute("InMatch") then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 and character:GetAttribute("Team") == "Lobby" then
		task.defer(function()
			if player.Character == character then
				CharacterService.prepare(player, character)
			end
		end)
	end
end

function CharacterService.start()
	CharacterService.ensureStarterCharacter()
	pcall(function()
		StarterPlayer.DevTouchMovementMode = Enum.DevTouchMovementMode.Scriptable
	end)
	local function watch(player: Player)
		pcall(function()
			(player :: any).DevTouchMovementMode = Enum.DevTouchMovementMode.Scriptable
		end)
		player.AttributeChanged:Connect(function(name)
			onEquipChanged(player, name)
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
end

return CharacterService
