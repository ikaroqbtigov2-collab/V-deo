--!strict
-- Receipts of the developer products in RobuxConfig. Off while RobuxConfig.Enabled is false: then nothing is
-- connected at all. When on: a receipt is paid out once (its id stays in the profile), and Roblox is told
-- "granted" only after the profile was saved; otherwise Roblox asks again later.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local RobuxConfig = require(Config:WaitForChild("RobuxConfig"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local RobuxService = {}

local PROFILE_WAIT = 20

-- Puts one receipt into a profile (pure but for the profile itself; tested).
function RobuxService.apply(profile: { [string]: any }, packs: { RobuxConfig.Pack }, productId: number, purchaseId: string): "granted" | "already" | "unknown"
	if table.find(profile.purchaseIds, purchaseId) then
		return "already"
	end
	for _, pack in packs do
		if pack.id > 0 and pack.id == productId then
			profile.credits += pack.credits
			table.insert(profile.purchaseIds, purchaseId)
			while #profile.purchaseIds > RobuxConfig.Remember do
				table.remove(profile.purchaseIds, 1)
			end
			return "granted"
		end
	end
	return "unknown"
end

local function process(receipt: any): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if player == nil then
		return later
	end
	local deadline = os.clock() + PROFILE_WAIT
	while ProfileService.get(player) == nil and player.Parent ~= nil and os.clock() < deadline do
		task.wait(0.5)
	end
	local profile = ProfileService.get(player)
	if profile == nil or ProfileService.isTemporary(player) then
		return later -- a temporary profile is not saved: the purchase would be lost
	end
	local result = RobuxService.apply(profile, RobuxConfig.Packs, receipt.ProductId, tostring(receipt.PurchaseId))
	if result == "unknown" then
		warn(`[RobuxService] no pack for product {receipt.ProductId}`)
		return later
	end
	ProfileService.refresh(player)
	return if ProfileService.saveNow(player) then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

function RobuxService.start()
	if not RobuxConfig.Enabled then
		return
	end
	MarketplaceService.ProcessReceipt = process
end

return RobuxService
