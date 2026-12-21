--!strict
-- Collects connections, instances, threads and cleanup functions; clean() releases all of them.

export type Maid = {
	give: (self: Maid, item: any) -> any,
	clean: (self: Maid) -> (),
}

local Maid = {}
Maid.__index = Maid

function Maid.new(): Maid
	return (setmetatable({ _items = {} }, Maid) :: any) :: Maid
end

function Maid.give(self: any, item: any): any
	table.insert(self._items, item)
	return item
end

function Maid.clean(self: any)
	local items = self._items
	self._items = {}
	for i = #items, 1, -1 do
		local item = items[i]
		local kind = typeof(item)
		if kind == "RBXScriptConnection" then
			item:Disconnect()
		elseif kind == "Instance" then
			item:Destroy()
		elseif kind == "thread" then
			if coroutine.status(item) ~= "dead" then
				pcall(task.cancel, item)
			end
		elseif kind == "function" then
			item()
		elseif kind == "table" and type(item.clean) == "function" then
			item:clean()
		end
	end
end

return Maid
