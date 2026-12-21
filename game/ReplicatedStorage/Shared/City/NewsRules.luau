--!strict
-- Pure news logic: wording, the minimum interval between items, and the "stood still too long"
-- reveal tracker. No Instances, so it is tested in edit mode.

local NewsRules = {}

-- Region id -> how the news names the place ("no Centro", "na Zona comercial"...).
NewsRules.At = {
	Praca = "na Praça da Prefeitura",
	Centro = "no Centro",
	Comercial = "na Zona comercial",
	Hoteis = "na Avenida dos hotéis",
	Hospital = "perto do Hospital",
	Escola = "perto da Escola",
	Parque = "no Parque do Lago",
	Casas = "no Bairro Residencial",
	Industrial = "na Zona industrial",
	Porto = "no Porto",
	Cemiterio = "no Cemitério",
} :: { [string]: string }

-- Priority decides which queued item goes out first.
NewsRules.Priority = { Danger = 5, Reveal = 4, Fight = 3, Destruction = 2, Rescue = 1 } :: { [string]: number }

function NewsRules.message(kind: string, region: string, detail: string?): string
	local at = NewsRules.At[region] or "na cidade"
	if kind == "Destruction" then
		return `URGENTE: variante atacando {detail or "um prédio"} {at}!`
	elseif kind == "Fight" then
		return `URGENTE: luta entre heróis e variantes {at}!`
	elseif kind == "Danger" then
		return `URGENTE: civil em perigo {at}! Heróis, ajudem!`
	elseif kind == "Reveal" then
		return `ALERTA: uma variante foi vista {at}.`
	elseif kind == "Rescue" then
		return `{detail or "Um herói"} salvou um civil {at}!`
	end
	return `Notícia {at}.`
end

export type Item = { kind: string, region: string, text: string, at: number }
export type Feed = { lastAt: number, queue: { Item }, minInterval: number, maxAge: number }

function NewsRules.newFeed(minInterval: number, maxAge: number): Feed
	return { lastAt = -math.huge, queue = {}, minInterval = minInterval, maxAge = maxAge }
end

-- Adds an item. Returns it if it can go out now, else queues it (one per kind+region) and returns nil.
function NewsRules.offer(feed: Feed, item: Item, now: number): Item?
	if now - feed.lastAt >= feed.minInterval and #feed.queue == 0 then
		feed.lastAt = now
		return item
	end
	for i, q in feed.queue do
		if q.kind == item.kind and q.region == item.region then
			feed.queue[i] = item -- refresh, keep one
			return nil
		end
	end
	table.insert(feed.queue, item)
	return nil
end

-- Called on a timer. Returns the queued item to publish now, if any (highest priority, newest).
function NewsRules.flush(feed: Feed, now: number): Item?
	for i = #feed.queue, 1, -1 do
		if now - feed.queue[i].at > feed.maxAge then
			table.remove(feed.queue, i)
		end
	end
	if #feed.queue == 0 or now - feed.lastAt < feed.minInterval then
		return nil
	end
	local best = 1
	for i, q in feed.queue do
		local pq = NewsRules.Priority[q.kind] or 0
		local pb = NewsRules.Priority[feed.queue[best].kind] or 0
		if pq > pb or (pq == pb and q.at > feed.queue[best].at) then
			best = i
		end
	end
	feed.lastAt = now
	return table.remove(feed.queue, best)
end

-- Still tracker: one per variant. update() returns true once when the variant has stayed within
-- `threshold` studs of its anchor for `after` seconds; the anchor then resets.
export type Still = { anchor: Vector3?, since: number }

function NewsRules.newStill(): Still
	return { anchor = nil, since = 0 }
end

function NewsRules.updateStill(s: Still, pos: Vector3, now: number, threshold: number, after: number): boolean
	if s.anchor == nil or (pos - s.anchor).Magnitude > threshold then
		s.anchor = pos
		s.since = now
		return false
	end
	if now - s.since >= after then
		s.anchor = pos
		s.since = now
		return true
	end
	return false
end

return NewsRules
