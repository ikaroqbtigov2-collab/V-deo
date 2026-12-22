--!strict
-- Roblox asset ids. Empty string = no confirmed id yet; code must treat "" as "not available".
-- Never invent ids. Fill these only with ids the owner has confirmed are allowed for this game.

local AssetIds = {
	Sounds = {
		LobbyMusic = "",
		FightMusic = "",
		LastMinuteMusic = "",
		CityAmbience = "",
		Traffic = "",
		Footstep = "",
		FlightWind = "",
		HitLight = "",
		HitHeavy = "",
		NewsAlert = "",
		ButtonClick = "",
		Victory = "",
		Defeat = "",
		EmoteDanca = "", -- audio/emote_danca.mp3, waiting for the owner to upload it
	},
	Animations = {
		-- Slice 3 animates joints from pose data, so these stay empty unless published ids exist.
	},
	Images = {
		Logo = "",
	},
	Products = {
		-- Robux structure ships disabled (Slice 4).
	},
}

function AssetIds.has(id: string): boolean
	return id ~= nil and id ~= "" and id:match("^rbxassetid://%d+$") ~= nil
end

return AssetIds
