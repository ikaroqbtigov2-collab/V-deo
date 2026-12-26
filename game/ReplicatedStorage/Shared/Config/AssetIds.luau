--!strict
-- Roblox asset ids. Empty string = no confirmed id yet; code must treat "" as "not available".
-- Never invent ids. Fill these only with ids the owner has confirmed are allowed for this game.

local AssetIds = {
	Sounds = {
		-- The music of the emotes. Everything else that is heard is in SoundData.
		EmoteDanca = "rbxassetid://107937163498313", -- BirdBrain: "RetroSaken - Birdbrain Emote", free in the Creator Store (Clippsly)
		EmoteKonton = "", -- Konton Boogie: not in the Creator Store; audio/emote_konton.mp3 waits for the owner
		EmoteEdit = "rbxassetid://81771642499583", -- Edit: "Anwave_724", the id of the owner's own video, public
	},
	Animations = {
		-- Slice 3 animates joints from pose data, so these stay empty unless published ids exist.
	},
	-- Drawn for this game (art/fx, made by tools/fx_textures.py) and uploaded with the owner's yes. Smoke, Blast and
	-- Fire are sheets of 4 x 4 frames; all are white, so an effect gives them their colour.
	Particles = {
		Smoke = "rbxassetid://140440159558483",
		Blast = "rbxassetid://87899792804763",
		Fire = "rbxassetid://126543112297253",
		Glow = "rbxassetid://77575805457668",
		Star = "rbxassetid://125715836371007",
		Glass = "rbxassetid://79300273680995",
	},
	Images = {
		ColoradoHood = "rbxassetid://113405895525222", -- on the rig itself (builders/colorado.luau)
		Logo = "",
	},
}

function AssetIds.has(id: string): boolean
	return id ~= nil and id ~= "" and id:match("^rbxassetid://%d+$") ~= nil
end

return AssetIds
