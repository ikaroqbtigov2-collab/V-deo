--!strict
-- Who may use the test menu. Server only: clients never see this list.
-- Roblox usernames are unique but can be changed, so add the UserId too (it never changes): with an id in
-- UserIds the name is no longer needed.

local AdminRules = {}

AdminRules.Names = { "igzfzlhdushccifxu" }
AdminRules.UserIds = {} :: { number }

-- `who` is a Player (or anything with Name and UserId in tests). DisplayName is never looked at:
-- anyone can pick any display name.
function AdminRules.isAdmin(who: any): boolean
	if who.UserId > 0 and table.find(AdminRules.UserIds, who.UserId) then
		return true
	end
	return table.find(AdminRules.Names, string.lower(who.Name)) ~= nil
end

return AdminRules
