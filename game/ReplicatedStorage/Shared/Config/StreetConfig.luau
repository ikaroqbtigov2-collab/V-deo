--!strict
-- How much of the detailed street each machine draws. Every pair or triple is { phone, other }.

local StreetConfig = {}

-- Vans, trucks and buses (HeavyController). Whether they get the detailed model at all, and from how far, follows the
-- car settings (Ajustes: carDetail, carDistance).
StreetConfig.Heavy = {
	reach = 1.35, -- times the distance of a car: they are bigger
	most = { phone = { van = 1, truck = 1, bus = 1 }, other = { van = 3, truck = 2, bus = 2 } } :: { [string]: { [string]: number } },
	smallest = { phone = 0.16 } :: { [string]: number }, -- faces under this many square studs are left out
	perFrame = { phone = 14, other = 30 } :: { [string]: number }, -- blocks built per frame, in the background
}

-- What stands on the sidewalk (StreetPropController), by the setting "Gráficos".
StreetConfig.Props = {
	near = { Low = 0, Medium = 46, High = 72 } :: { [string]: number }, -- studs: every block
	mid = { Low = 90, Medium = 150, High = 230 } :: { [string]: number }, -- studs: the light version; beyond it, the plain prop of the map
	mostNear = { Low = 0, Medium = 5, High = 14 } :: { [string]: number },
	mostMid = { Low = 24, Medium = 44, High = 90 } :: { [string]: number },
	hold = 8, -- studs further before a model goes back to the lighter one
	every = 0.15, -- seconds between two looks at what is around
	changes = 6, -- models placed per look
	smallest = { phone = 0.05 } :: { [string]: number },
	perFrame = { phone = 12, other = 30 } :: { [string]: number },
}

return StreetConfig
