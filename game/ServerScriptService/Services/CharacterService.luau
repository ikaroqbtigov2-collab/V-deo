--!strict
-- Forces R6 and dresses every character.
--   * Lobby: the player is themself (their Roblox avatar's clothes, accessories and colours on the
--     R6 body), cannot fly and has no abilities; the training dummies still take punches.
--   * Match: the hero / variant (with the equipped skin) replaces the avatar.
--   * At start it makes sure StarterPlayer.StarterCharacter exists (an R6 rig from
--     CharacterBuilder), so every LoadCharacter gives an R6 body whatever the avatar settings say.
--   * prepare(player, character) runs after each spawn (MatchService calls it): if the body is not
--     R6 it is replaced by an R6 rig in the same place; then the default Animate script is removed
--     (RigAnimator poses the joints), the costume of the hero / variant is put on, speed and jump
--     are set and the character is handed to CombatService.
-- Touch movement is Scriptable: TouchController draws its own stick and buttons.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local CharacterBuilder = require(Shared:WaitForChild("Character"):WaitForChild("CharacterBuilder"))
local CombatConfig = require(Shared:WaitForChild("Combat"):WaitForChild("CombatConfig"))
local Teams = require(Shared:WaitForChild("Combat"):WaitForChild("Teams"))
local EconomyConfig = require(Config:WaitForChild("EconomyConfig"))
local HeroData = require(Config:WaitForChild("HeroData"))
local SkinData = require(Config:WaitForChild("SkinData"))
local VariantData = require(Config:WaitForChild("VariantData"))
local CityLayout = require(Shared:WaitForChild("City"):WaitForChild("CityLayout"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local LobbyService = require(script.Parent:WaitForChild("LobbyService"))

local CharacterService = {}

-- What a character is: team ("Hero" | "Variant" | "Neutral" | "Lobby"), kind ("Hero" | "Variant"), data id.
export type Info = { team: string, kind: string, id: string }

local function infoFor(player: any, character: Model): Info
	if character:GetAttribute("Team") == "Lobby" then
		local equipped = player:GetAttribute("EquippedHero")
		return { team = "Lobby", kind = "Hero", id = if type(equipped) == "string" and HeroData[equipped] then equipped else EconomyConfig.DefaultHero }
	end
	local team = character:GetAttribute("Team") or player:GetAttribute("Team")
	local id = character:GetAttribute("CharacterId") or player:GetAttribute("CharacterId")
	local kind = Teams.role(team, player:GetAttribute("Kind"))
	if player:GetAttribute("InMatch") and (kind == "Hero" or kind == "Variant") and type(id) == "string" then
		return { team = team, kind = kind :: string, id = id }
	end
	local equipped = player:GetAttribute("EquippedHero")
	return { team = "Lobby", kind = "Hero", id = if type(equipped) == "string" and HeroData[equipped] then equipped else EconomyConfig.DefaultHero }
end

local function defOf(info: Info): any
	if info.kind == "Variant" then
		return VariantData[info.id]
	end
	return HeroData[info.id] or HeroData[EconomyConfig.DefaultHero]
end

function CharacterService.ensureStarterCharacter(): Model
	local existing = StarterPlayer:FindFirstChild("StarterCharacter")
	if existing and existing:IsA("Model") and CharacterBuilder.isR6(existing) and existing:GetAttribute("StarterVersion") == CharacterBuilder.STARTER_VERSION then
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
local function forceR6(player: any, character: Model): Model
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

local APPEARANCE = { "Accessory", "Shirt", "Pants", "ShirtGraphic", "BodyColors", "CharacterMesh", "Clothing", "HumanoidDescription" }

-- Takes the Roblox avatar's look off a body (a match body is the hero, nothing else).
local function stripAvatar(character: Model)
	for _, child in character:GetDescendants() do
		for _, class in APPEARANCE do
			if child:IsA(class) then
				child:Destroy()
				break
			end
		end
	end
	local head = character:FindFirstChild("Head")
	local face = head and head:FindFirstChild("face")
	if face and face:IsA("Decal") then
		face:Destroy()
	end
end

-- Puts the player's own avatar look on a lobby body (async: the description is fetched).
local function wearAvatar(player: Player, character: Model)
	if player.UserId <= 0 then
		return -- test players have no avatar
	end
	task.spawn(function()
		local ok, desc = pcall(function()
			return Players:GetHumanoidDescriptionFromUserId(player.UserId)
		end)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not ok or desc == nil or humanoid == nil or player.Character ~= character or character:GetAttribute("Team") ~= "Lobby" then
			return
		end
		local applied = pcall(function()
			humanoid:ApplyDescription(desc)
		end)
		if applied then
			-- the avatar has its own face: the plain body's drawn eyes go
			for _, d in character:GetChildren() do
				if d:IsA("BasePart") and d:GetAttribute("Costume") then
					d:Destroy()
				end
			end
			CharacterBuilder.finishHead(character)
			CharacterBuilder.keepAvatar(character, player.UserId)
		end
	end)
end

-- A small body stands with its root as high as everybody's (3 studs). HipHeight already makes up for its legs; should an
-- engine count them another way, the difference shows the first time it stands still, and is put right once.
local STAND = 3
local function keepLevel(character: Model)
	if character:GetAttribute("BodyScale") == nil then
		return
	end
	task.spawn(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		for _ = 1, 40 do
			task.wait(0.5)
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if root == nil or humanoid == nil or not character:IsDescendantOf(workspace) or character:GetAttribute("BodyScale") == nil then
				return
			end
			if humanoid.FloorMaterial ~= Enum.Material.Air and root.AssemblyLinearVelocity.Magnitude < 0.5 and not root.Anchored then
				local hit = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), params)
				if hit then
					local off = STAND - hit.Distance
					if math.abs(off) > 0.12 and math.abs(off) < 1.5 then
						humanoid.HipHeight += off
					end
					return
				end
			end
		end
	end)
end

-- Runs after every spawn. Returns the (possibly replaced) character. `player` is a Player, or the
-- seat of a bot (a Folder with the same match attributes; BotService), which never uses the lobby branch.
function CharacterService.prepare(player: any, character: Model): Model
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
	local lobby = info.team == "Lobby"
	local flies = not lobby and (info.kind == "Variant" or (def and def.flies == true))
	if lobby then
		-- the lobby shows the player, not a hero: a plain body, then their own avatar on top
		stripAvatar(character)
		CharacterBuilder.plain(character)
		if player:IsA("Player") and player.UserId > 0 and CharacterBuilder.template(CharacterBuilder.avatarName(player.UserId)) == nil then
			CharacterBuilder.keepAvatar(character, player.UserId) -- until (or unless) the avatar arrives
		end
		wearAvatar(player, character)
		character:SetAttribute("Skin", nil)
	else
		stripAvatar(character)
		-- the player's equipped skin for this character: its colours and pieces
		local skinId = player:GetAttribute(`Skin_{info.id}`)
		local skin = if type(skinId) == "string" then SkinData.ById[skinId] else nil
		if skin and skin.owner ~= info.id then
			skin = nil
		end
		local template = CharacterBuilder.template(if def then CharacterBuilder.rigOf(def, skin, if player:IsA("Player") then player.UserId else player:GetAttribute("AvatarOf")) else nil)
		if template then
			CharacterBuilder.wear(character, template)
			keepLevel(character)
			-- a whole rig: the character's, the skin's or the player's avatar
		elseif def then
			CharacterBuilder.dress(character, if skin then skin.palette else def.palette, flies, if skin then skin.look else nil)
		end
		character:SetAttribute("Skin", if skin then skin.id else "Default")
	end
	character:SetAttribute("Team", info.team)
	character:SetAttribute("Kind", info.kind)
	character:SetAttribute("CharacterId", info.id)
	character:SetAttribute("CanFly", flies)
	character:SetAttribute("Flying", false)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if lobby then
			humanoid.MaxHealth = 100
			humanoid.Health = 100
		end
		humanoid.UseJumpPower = true
		humanoid.JumpPower = CombatConfig.JumpPower
		humanoid.WalkSpeed = (CombatConfig.Speed :: any)[if lobby then "Lobby" else info.kind] or CombatConfig.Speed.Lobby
		humanoid.BreakJointsOnDeath = false
	end
	player:SetAttribute("CharacterName", if lobby then player.DisplayName elseif def then def.name else "")
	CombatService.register(character, {
		player = if player:IsA("Player") then player else nil,
		seat = player,
		team = info.team,
		kind = info.kind,
		id = info.id,
		abilities = if lobby or def == nil then {} else def.abilities, -- the lobby has punches only
		car = if def then def.car else nil,
		color = if not lobby and def and def.rig then def.palette.effect else nil, -- a rig's torso is skin
	})
	return character
end

-- Safety net: whoever falls under the world is put back on the nearest street (match) or on a lobby
-- spawn, never left to the void.
local FALL_Y = -40
function CharacterService.rescuePoint(team: any, pos: Vector3): CFrame
	if team == "Lobby" or team == nil then
		return LobbyService.lobbySpawnCFrame()
	end
	local B, N = CityLayout.BLOCK, CityLayout.N
	local function street(v: number): number
		local k = math.clamp(math.floor(v / B), -N - 1, N)
		return CityLayout.streetCoord(k)
	end
	local x = math.clamp(pos.X, -CityLayout.EXTENT + 20, CityLayout.EXTENT - 20)
	local z = math.clamp(pos.Z, -CityLayout.EXTENT + 20, CityLayout.EXTENT - 20)
	-- the closer of the two streets (north-south through x, east-west through z)
	local sx, sz = street(x), street(z)
	if math.abs(sx - x) < math.abs(sz - z) then
		return CFrame.new(sx, 6, z)
	end
	return CFrame.new(x, 6, sz)
end

local lastFallCheck = 0
local function catchFalls(dt: number)
	lastFallCheck += dt
	if lastFallCheck < 0.5 then
		return
	end
	lastFallCheck = 0
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character and root and root.Position.Y < FALL_Y then
			character:PivotTo(CharacterService.rescuePoint(character:GetAttribute("Team"), root.Position))
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

function CharacterService.start()
	RunService.Heartbeat:Connect(catchFalls)
	CharacterService.ensureStarterCharacter()
	pcall(function()
		StarterPlayer.DevTouchMovementMode = Enum.DevTouchMovementMode.Scriptable
	end)
	local function watch(player: Player)
		pcall(function()
			(player :: any).DevTouchMovementMode = Enum.DevTouchMovementMode.Scriptable
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		CharacterBuilder.forgetAvatar(player.UserId)
	end)
end

return CharacterService
