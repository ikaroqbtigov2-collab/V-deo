--!strict
-- The one list of remotes. The server creates them (Net.setup), clients wait for them (Net.get).
-- Direction: S2C = server to client only, C2S = client asks, server validates.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

Net.Remotes = {
	Notify = "S2C", -- (kind: string, text: string)
	MatchEvent = "S2C", -- (kind: string, payload: table)
	ClientReady = "C2S", -- ()
	SetSetting = "C2S", -- (key: string, value: any); key "tutorialDone" too
	Match = "C2S", -- ("Lobby"): back to the lobby from the result screen, before the others
	CityEvent = "S2C", -- (kind: "Breaks" | "Fire" | "Collapse" | "Reset"..., payload: table)
	PedEvent = "S2C", -- (kind: "All" | "State" | "Extra", ...) PedestrianService: who ran, who fell
	ShopAction = "C2S", -- (action: "Sync" | "Buy" | "Equip", kind: "Hero" | "Skin" | "SkinDefault" | "Emote" | "EmoteOff", id: string)
	ShopState = "S2C", -- (snapshot: table, result: { ok: boolean, text: string }?)
	Combat = "C2S", -- (action: "M1" | "Block" | "Dash" | "Ability" | "Fly", ...) CombatService validates
	Emote = "C2S", -- (action: "Play" | "Stop", id: string?) EmoteService validates
	Debug = "C2S", -- (action, ...) the test menu; DebugService drops whoever AdminRules does not let in
	DebugState = "S2C", -- (snapshot: table, text: string?) sent to whoever may use the menu
	CombatFx = "S2C", -- (kind: "Swing" | "Hit" | "Ability" | "Dash" | "Fly" | "Knock" | "Impact", payload)
}

local FOLDER_NAME = "Remotes"

function Net.setup(): Folder
	assert(RunService:IsServer(), "Net.setup is server-only")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	assert(folder and folder:IsA("Folder"))
	for name in Net.Remotes do
		if folder:FindFirstChild(name) == nil then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
	return folder
end

function Net.get(name: string): RemoteEvent
	assert(Net.Remotes[name] ~= nil, `unknown remote {name}`)
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Net
