--!strict
-- Who may use the test menu. Server only: clients never see this list.
-- Roblox usernames are unique but can be changed, so add the UserId too (it never changes): with an id in
-- UserIds the name is no longer needed.

local AdminRules = {}

-- Beta: everyone who joins is a tester and has the menu. Set to false before the real launch: then only the
-- list below has it.
AdminRules.OpenToAll = true

AdminRules.Names = { "igzfzlhdushccifxu" }
AdminRules.UserIds = {} :: { number }

-- Guests who also have the skins marked `admin` (Mystic Bê), and nothing else of the administrator's. Lower case.
AdminRules.SkinNames = { "hcccfbiifb" }

-- `who` is a Player (or anything with Name and UserId in tests). DisplayName is never looked at:
-- anyone can pick any display name.
function AdminRules.isAdmin(who: any): boolean
	if who.UserId > 0 and table.find(AdminRules.UserIds, who.UserId) then
		return true
	end
	return table.find(AdminRules.Names, string.lower(who.Name)) ~= nil
end

-- The skins marked `admin`: the administrator's, and those of the guests above.
function AdminRules.hasSkins(who: any): boolean
	return AdminRules.isAdmin(who) or table.find(AdminRules.SkinNames, string.lower(who.Name)) ~= nil
end

function AdminRules.canUseMenu(who: any): boolean
	return AdminRules.OpenToAll == true or AdminRules.isAdmin(who)
end

return AdminRules
