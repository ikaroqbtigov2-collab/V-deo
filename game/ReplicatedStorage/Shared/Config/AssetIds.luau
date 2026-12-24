--!strict
-- Roblox asset ids. Empty string = no confirmed id yet; code must treat "" as "not available".
-- Never invent ids. Fill these only with ids the owner has confirmed are allowed for this game.

local AssetIds = {
	Sounds = {
		-- Everything else that is heard is in SoundData. Here only audio that needs an upload.
		EmoteDanca = "", -- BirdBrain: audio/emote_danca.mp3, waiting for the owner to upload it
		EmoteKonton = "", -- Konton Boogie: audio/emote_konton.mp3, the same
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
