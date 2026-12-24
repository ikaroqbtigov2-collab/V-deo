--!strict
-- The administrators: they have the test menu and every skin marked `admin` in SkinData, present and future, without
-- anybody giving it to them. Server only: clients never see this list.
-- Roblox usernames are unique but can be changed, so add the UserId too (it never changes): with an id in
-- UserIds the name is no longer needed.

local AdminRules = {}

-- Beta: everyone who joins is a tester and has the menu. Set to false before the real launch: then only the
-- list below has it.
AdminRules.OpenToAll = true

AdminRules.Names = { "igzfzlhdushccifxu", "hcccfbiifb" } -- lower case
AdminRules.UserIds = {} :: { number }

-- `who` is a Player (or anything with Name and UserId in tests). DisplayName is never looked at:
-- anyone can pick any display name.
function AdminRules.isAdmin(who: any): boolean
	if who.UserId > 0 and table.find(AdminRules.UserIds, who.UserId) then
		return true
	end
	return table.find(AdminRules.Names, string.lower(who.Name)) ~= nil
end

function AdminRules.canUseMenu(who: any): boolean
	return AdminRules.OpenToAll == true or AdminRules.isAdmin(who)
end

return AdminRules
