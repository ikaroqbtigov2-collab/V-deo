--!strict
-- Reads the short form in which tools/clip_pack.mjs writes the clips of a character (UnbreakableClips, WebManClips, SinisterClips)
-- back into the format of Clips: `still` = what does not change in the clip, `moves` = the names of the numbers of each row, after its frame.

local PARTS = { "T", "H", "RA", "LA", "RL", "LL" }

export type Entry = { [string]: number }
type Key = { f: number, p: { [string]: Entry } }

return function(own: { [string]: any })
	return function(id: string, len: number, loop: boolean, hit: number?, hold: number?, leads: Entry, still: { [string]: Entry }, moves: string, rows: { { number } })
		local names: { { string } } = {}
		for part, name in string.gmatch(moves, "(%a+)%.(%a+)") do
			table.insert(names, { part, name })
		end
		local keys: { Key } = table.create(#rows)
		for _, row in rows do
			local p: { [string]: Entry } = {}
			for _, part in PARTS do
				p[part] = table.clone(still[part] or {})
			end
			for i, n in names do
				p[n[1]][n[2]] = row[i + 1]
			end
			table.insert(keys, { f = row[1], p = p })
		end
		own[id] = { len = len, loop = loop, hit = hit, hold = hold, leads = leads, keys = keys }
	end
end
