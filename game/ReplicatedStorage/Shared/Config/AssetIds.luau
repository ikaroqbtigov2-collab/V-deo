--!strict
-- Roblox asset ids. Empty string = no confirmed id yet; code must treat "" as "not available".
-- Never invent ids. Fill these only with ids the owner has confirmed are allowed for this game.

local AssetIds = {
	Sounds = {
		-- The music of the emotes. Everything else that is heard is in SoundData.
		EmoteDanca = "rbxassetid://107937163498313", -- BirdBrain: "RetroSaken - Birdbrain Emote", free in the Creator Store (Clippsly)
		EmoteKonton = "", -- Konton Boogie: not in the Creator Store; audio/emote_konton.mp3 waits for the owner
	},
	Animations = {
		-- Slice 3 animates joints from pose data, so these stay empty unless published ids exist.
	},
	Images = {
		Logo = "",
	},
}

function AssetIds.has(id: string): boolean
	return id ~= nil and id ~= "" and id:match("^rbxassetid://%d+$") ~= nil
end

return AssetIds
