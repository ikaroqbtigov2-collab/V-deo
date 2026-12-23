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

-- What stands on the sidewalk (StreetPropController), by the setting "Gráficos". Tired: on "Automático", a machine that
-- does not keep up. The map itself has the light version of every prop; a container is one block until it is close.
StreetConfig.Props = {
	near = { Low = 0, Tired = 34, Medium = 60, High = 80 } :: { [string]: number }, -- studs: every block
	mid = { Low = 90, Tired = 90, Medium = 150, High = 230 } :: { [string]: number }, -- studs: containers, the light version
	mostNear = { Low = 0, Tired = 3, Medium = 8, High = 16 } :: { [string]: number },
	mostMid = { Low = 10, Tired = 10, Medium = 24, High = 40 } :: { [string]: number },
	hold = 8, -- studs further before a model goes back to the lighter one
	every = 0.15, -- seconds between two looks at what is around
	changes = 6, -- models placed per look
	smallest = { phone = 0.05 } :: { [string]: number },
	perFrame = { phone = 12, other = 30 } :: { [string]: number },
}

return StreetConfig
