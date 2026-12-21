--!strict
-- Session-locked profile records over any store with UpdateAsync(key, transform).
-- The real store is a DataStore; tests inject a fake one. No yielding besides the store call.
--
-- Record layout: { data = <profile>, lock = { owner = string, time = number }?, savedAt = number }

export type Store = {
	UpdateAsync: (self: any, key: string, transform: (any) -> any) -> any,
}

export type LoadResult = "ok" | "locked" | "error"
export type SaveResult = "ok" | "lost" | "error"

local ProfileStore = {}

-- A lock older than this is considered abandoned (the owning server crashed).
ProfileStore.LOCK_TTL = 300

local function lockIsForeign(record: any, owner: string, now: number, ttl: number): boolean
	local lock = type(record) == "table" and record.lock or nil
	if type(lock) ~= "table" then
		return false
	end
	if lock.owner == owner then
		return false
	end
	local t = if type(lock.time) == "number" then lock.time else 0
	return now - t < ttl
end

-- migrate(raw) must return a valid profile table.
function ProfileStore.load(store: Store, key: string, owner: string, now: number, migrate: (any) -> any): (LoadResult, any)
	local outcome: LoadResult = "error"
	local loaded: any = nil
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(old: any)
			if lockIsForeign(old, owner, now, ProfileStore.LOCK_TTL) then
				outcome = "locked"
				loaded = nil
				return nil -- cancel: leave the other server's record alone
			end
			local record = if type(old) == "table" then old else {}
			record.data = migrate(record.data)
			record.lock = { owner = owner, time = now }
			record.savedAt = record.savedAt or now
			outcome = "ok"
			loaded = record.data
			return record
		end)
	end)
	if not ok then
		return "error", tostring(err)
	end
	return outcome, loaded
end

-- Writes `data` if this server still owns the lock. release = true clears the lock.
function ProfileStore.save(store: Store, key: string, owner: string, data: any, now: number, release: boolean): (SaveResult, string?)
	local outcome: SaveResult = "error"
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(old: any)
			if type(old) ~= "table" or type(old.lock) ~= "table" or old.lock.owner ~= owner then
				outcome = "lost"
				return nil -- another server took the profile: never overwrite it
			end
			old.data = data
			old.lock = if release then nil else { owner = owner, time = now }
			old.savedAt = now
			outcome = "ok"
			return old
		end)
	end)
	if not ok then
		return "error", tostring(err)
	end
	return outcome, nil
end

return ProfileStore
