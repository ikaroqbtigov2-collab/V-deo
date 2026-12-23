--!strict
-- slop-ignore-file SL-09: this is the palette module.
-- UI tokens. The look is "station enamel signs": the lobby is an iron-and-stone railway hall, so the
-- interface is made of the same things a station uses to talk to people.
--   enamel  the hall's green-black ironwork (lobby steel 50,60,58), darker, as opaque sign plates
--   cream   the stone and sign lettering (lobby white 226,222,212)
--   amber   the departures board's lamps: only for live numbers (counts, clocks, credits, charge)
--   lines   hero blue and variant red, used like metro line colours: a solid square or band
-- Signature: every plate has a 3 px darker lip on its bottom edge (one gradient), and every
-- category mark is a solid square "line badge". No hairline strokes, no translucent glass, no
-- all-caps eyebrow labels: text is sentence case, like real wayfinding signs.
-- builders/hud.luau and builders/menus.luau require this module, so a change here restyles both.

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local Theme = {}

Theme.color = {
	enamel = rgb(35, 45, 42), -- sign plate
	enamelHi = rgb(47, 60, 56), -- hovered plate
	lip = rgb(19, 25, 23), -- the plate's bottom edge
	well = rgb(24, 31, 29), -- tracks and recessed boxes
	cream = rgb(230, 224, 210), -- text on enamel, inverted plates
	muted = rgb(158, 166, 156), -- secondary text on enamel
	ink = rgb(28, 34, 32), -- text on cream
	inkMuted = rgb(92, 98, 92), -- secondary text on cream
	amber = rgb(206, 170, 96), -- brass: live numbers and the one primary action per screen
	amberHi = rgb(222, 190, 122), -- hovered primary
	hero = rgb(52, 104, 170),
	heroText = rgb(150, 186, 226),
	variant = rgb(172, 44, 48),
	variantText = rgb(228, 142, 134),
	scrim = rgb(8, 11, 10),
}

-- Roboto Condensed: a narrow, plain grotesk like station signage. Not Builder Sans: its round,
-- heavy shapes read as a kids' game.
Theme.font = "rbxasset://fonts/families/RobotoCondensed.json"
Theme.weight = {
	body = Enum.FontWeight.Regular,
	label = Enum.FontWeight.Bold,
	number = Enum.FontWeight.Bold,
}
-- type scale (design px, 1280x720 layout): caption, body, title, number, display
Theme.size = { caption = 14, body = 16, title = 19, number = 26, display = 34 }
Theme.radius = 2 -- plates; badges, bars and bands are square
Theme.lip = 3

Theme.motion = {
	press = 0.07,
	release = 0.14,
	hover = 0.1,
	open = 0.22,
	close = 0.14,
	toastIn = 0.2,
	toastOut = 0.15,
	count = 0.45,
	ghostDelay = 0.35,
	ghost = 0.4,
}

-- A UIGradient (Rotation 90) that gives a plate of height `h` its darker bottom lip. It multiplies
-- the plate's BackgroundColor3, so hover tweens on the colour keep the lip in step. Used by builders/*.luau.
function Theme.lipSequence(h: number): ColorSequence
	local cut = math.clamp(1 - Theme.lip / math.max(h, Theme.lip * 2), 0.5, 0.995)
	local white, edge = Color3.new(1, 1, 1), Color3.new(0.55, 0.55, 0.55)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, white),
		ColorSequenceKeypoint.new(cut - 0.001, white),
		ColorSequenceKeypoint.new(cut, edge),
		ColorSequenceKeypoint.new(1, edge),
	})
end

return Theme
