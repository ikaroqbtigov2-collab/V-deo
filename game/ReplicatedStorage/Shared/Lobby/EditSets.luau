--!strict
-- The sets of the emote "Edit", built from matte blocks and soft light spots. Space of a set: x to the right of the
-- picture, y up, z toward the camera, the dancer at 0, floor at 0 (docs/animacoes/edit_cena.js is where they were drawn).
-- key = where the light comes from; sun, tone = how strong and of what colour; air = the light that is everywhere;
-- dark = how much the corners darken; behind = what a fast turn sees past the painted wall.
-- build(b) makes the still part; what it returns is called every frame with the time and the seconds of the shot.

local EditParts = require(script.Parent:WaitForChild("EditParts"))
local EditScript = require(script.Parent:WaitForChild("EditScript"))

type Piece = EditParts.Piece
export type Live = { piece: Piece, step: (t: number, s: number) -> { CFrame } } -- one offset for each part of the piece
export type Set = {
	key: Vector3, sun: number, tone: Color3, air: Color3, dark: number, behind: Color3,
	build: (b: Piece) -> Live?,
}

local hex = EditParts.color
local rnd = EditScript.rnd
local D = math.rad

local function at(x: number, y: number, z: number, turn: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, 0, D(turn or 0))
end

local function floor(b: Piece, color: string)
	b:box(90, 0.4, 60, hex(color), at(0, -0.18, 6))
end

-- Crumbs and grain on a wall whose front is at z.
local function speckled(b: Piece, n: number, color: string, wash: (number) -> Color3, wide: number, y0: number, y1: number, z: number)
	for i = 0, n - 1 do
		local y = y0 + rnd(i + 70) * (y1 - y0)
		local tone = wash(y):Lerp(hex(color), 0.45 + rnd(i + 5) * 0.35)
		b:drum(0.07 + rnd(i + 7) * 0.13, 0.05, tone, CFrame.new((rnd(i) - 0.5) * wide, y, z), true)
	end
end

-- A bank of clouds: shade below, light above.
local function cloud(b: Piece, seed: number, x: number, y: number, z: number, s: number)
	for i = 0, 4 do
		b:glow(x + (rnd(seed * 20 + i) - 0.5) * 9 * s, y - 0.7 * s + (rnd(seed * 20 + i + 9) - 0.5) * 1.2 * s, z, (6 + rnd(i + seed) * 5) * s, (2 + rnd(i + seed + 3)) * s, hex("#8fa9ad"), 0.7)
	end
	for i = 0, 7 do
		b:glow(x + (rnd(seed * 30 + i + 50) - 0.5) * 8.5 * s, y + (rnd(seed * 30 + i + 80) - 0.35) * 1.3 * s, z + 0.1 + i * 0.02, (4 + rnd(i + seed + 5) * 5) * s, (1.4 + rnd(i + seed + 7) * 1.6) * s, hex("#e9efec"), 0.8)
	end
end

local SETS: { [string]: Set } = {}

-- the opening: pale, pink and gold, with a pattern of hearts that is hardly there
SETS.sonho = {
	key = Vector3.new(2, 9, 12), sun = 1.7, tone = hex("#fff4f8"), air = hex("#fff2f8"), dark = 0.12, behind = hex("#efe0ee"),
	build = function(b)
		local wash = b:wash(48, -7, 17, -7, { { 17, hex("#efe0ee") }, { 6, hex("#fbf3f4") }, { -7, hex("#efdccb") } })
		for i = 0, 34 do
			local row = i // 5
			local y = -4 + row * 3
			b:heart(1.5, 0.05, wash(y):Lerp(hex("#b64c9c"), 0.16), at(-13 + (i % 5) * 6.2 + row % 2 * 3.1, y, -6.97))
		end
		for i, g in { { -13, 12, 22, 16, "#c77fc0" }, { 14, 13, 20, 15, "#8d74bd" }, { -15, 0, 20, 18, "#e0bd58" }, { 15, -1, 22, 16, "#d57bb0" }, { 7, 4, 12, 9, "#e7cf7e" }, { -5, 9, 14, 7, "#b58fd2" }, { 0, 4, 17, 15, "#ffffff" }, { 0, 5, 11, 11, "#ffffff" } } :: { { any } } do
			b:glow(g[1], g[2], -6.9 + i * 0.03, g[3] * 1.3, g[4] * 1.3, hex(g[5]), 0.62)
		end
		return nil
	end,
}

-- alone in the dark: a pool of light and paper stars on strings
SETS.noite = {
	key = Vector3.new(-1.5, 11, 8), sun = 2.6, tone = hex("#f4f1ea"), air = hex("#4d5a5c"), dark = 0.55, behind = hex("#07090a"),
	build = function(b)
		b:wash(60, 0, 24, -11, { { 24, hex("#050708") }, { 0, hex("#0b0f10") } }, 8)
		floor(b, "#15191a")
		b:glow(0, 4, -10.9, 30, 16, hex("#22302e"), 0.8)
		local pool = b:glow(0, 0.06, 0, 14, 14, hex("#c9d3cd"), 0.34)
		b.offsets[table.find(b.parts, pool) :: number] = CFrame.new(0, 0.06, 0) * CFrame.Angles(D(-90), 0, 0)
		local hung = EditParts.new("Stars", 1, false)
		local at0: { { any } } = {}
		for i = 0, 14 do
			local x, y, z = -10.5 + i * 1.5 + rnd(i) * 0.7, 6.2 + rnd(i + 8) * 3.4, -1.5 - rnd(i + 4) * 7.5
			local first = #hung.parts + 1
			hung:box(0.05, 14, 0.05, hex("#1f4f48"), CFrame.new(0, 7, 0))
			hung:star(0.44, 0.45, 0.12, hex(if i % 2 == 0 then "#2f8a7b" else "#63bfac"), CFrame.new(0, -0.35, 0))
			table.insert(at0, { first, #hung.parts, Vector3.new(x, y, z), i })
		end
		local base = table.clone(hung.offsets)
		return {
			piece = hung,
			step = function(t)
				for _, h in at0 do
					local place = CFrame.new(h[3]) * CFrame.Angles(0, t * (if h[4] % 2 == 1 then 0.8 else -0.6) + h[4], math.sin(t * 2 + h[4]) * 0.05)
					for i = h[1], h[2] do
						hung.offsets[i] = place * base[i]
					end
				end
				return hung.offsets
			end,
		}
	end,
}

-- green light, and streaks that run past while the camera backs away
SETS.aurora = {
	key = Vector3.new(-3, 9, 7), sun = 2.8, tone = hex("#d7efe8"), air = hex("#6fae9f"), dark = 0.5, behind = hex("#04100f"),
	build = function(b)
		b:wash(56, -8, 18, -13, { { 18, hex("#04100f") }, { 5, hex("#0f3a37") }, { -8, hex("#04100f") } })
		for i, g in { { -9, 8, 20, 10 }, { 10, 4, 22, 9 }, { 2, 10, 18, 7 }, { -4, 1, 20, 7 } } do
			b:glow(g[1], g[2], -12.9 + i * 0.03, g[3] * 1.4, g[4] * 1.4, hex("#1d6d64"), 0.8)
		end
		local rays = EditParts.new("Rays", 1, false)
		for i = 0, 69 do
			rays:box(0.07, 0.07, 2.6 + rnd(i) * 3, hex(if i % 7 == 0 then "#f2fffb" elseif i % 3 == 0 then "#a4e6d6" else "#4fb5a4"), CFrame.identity)
		end
		return {
			piece = rays,
			step = function(_, s)
				for i = 1, #rays.parts do
					local a, w, far = rnd(i + 30) * 6.283, (rnd(i + 60) + s * 1.5) % 1, 2.4 + rnd(i + 90) * 7
					rays.offsets[i] = CFrame.new(math.cos(a) * far, 4 + math.sin(a) * far, -12 + w * 20)
				end
				return rays.offsets
			end,
		}
	end,
}

-- a mustard wall close behind: the shadows of the group fall on it
SETS.mostarda = {
	key = Vector3.new(-5, 8.5, 9), sun = 3, tone = hex("#fff1d2"), air = hex("#8a7a5e"), dark = 0.3, behind = hex("#a5752a"),
	build = function(b)
		local wash = b:wash(50, 0, 18, -2.6, { { 18, hex("#a5752a") }, { 8, hex("#c08e45") }, { 0, hex("#b07f36") } })
		floor(b, "#a87a36")
		speckled(b, 80, "#8a651c", wash, 30, 0.5, 13, -2.59)
		b:glow(1, 5, -2.5, 26, 17, hex("#e6c878"), 0.4)
		b:box(50, 0.5, 0.3, hex("#d9b765"), at(0, 0.25, -2.45))
		return nil
	end,
}

-- up to the knees in foam
SETS.creme = {
	key = Vector3.new(4, 10, 8), sun = 2.1, tone = hex("#fff6de"), air = hex("#b0a684"), dark = 0.22, behind = hex("#a88b22"),
	build = function(b)
		local wash = b:wash(44, -2, 16, -4, { { 16, hex("#ac8528") }, { 6, hex("#cda146") }, { -2, hex("#dcb871") } })
		floor(b, "#e9dfc4")
		speckled(b, 50, "#94761a", wash, 28, 2, 13, -3.99)
		b:glow(0, 5, -3.9, 24, 14, hex("#e8d487"), 0.5)
		for i = 0, 29 do
			local a = -1 + i / 29 * 2
			local r = 0.75 + rnd(i) * 0.75
			b:ball(r * 1.1, r * 0.8, r, hex(if i % 3 == 0 then "#e6dbbd" else "#f3ecd9"), CFrame.new(a * 9 + rnd(i + 2) * 0.6, 0.1 + rnd(i + 5) * 0.35, if i % 2 == 1 then -2.6 + rnd(i) * 0.5 else 2.1 - math.abs(a) * 0.8))
		end
		local drops = EditParts.new("Drops", 1, false)
		for i = 0, 21 do
			local r = 0.09 + rnd(i) * 0.13
			drops:ball(r, r, r, hex("#f3ecd9"), CFrame.identity)
		end
		return {
			piece = drops,
			step = function(_, s)
				for i = 1, #drops.parts do
					local w = s * 2.1 + rnd(i) * 0.5
					local out = 2.2 + rnd(i + 3) * 4 + w * 2
					drops.offsets[i] = CFrame.new(if i % 2 == 1 then out else -out, math.max(0.2, 1 + w * (5 + rnd(i + 6) * 4) - 7 * w * w), -1.5 + rnd(i + 9) * 2.4)
				end
				return drops.offsets
			end,
		}
	end,
}

-- the white studio of the band, with a low stage for the drums and the organ
SETS.estudio = {
	key = Vector3.new(-5, 13, 10), sun = 2.2, tone = hex("#ffffff"), air = hex("#f0f0f0"), dark = 0.16, behind = hex("#dededb"),
	build = function(b)
		b:wash(64, 0, 24, -9, { { 24, hex("#d3d3d1") }, { 10, hex("#f1f1ef") }, { 0, hex("#dededb") } })
		floor(b, "#d9d8d4")
		for _, side in { -1, 1 } do
			b:heart(5.5, 0.1, hex("#c4868a"), at(side * 12, 7.5, -8.95, side * 8))
			b:heart(4.2, 0.1, hex("#d9a5a4"), at(side * 12, 7.4, -8.85, side * 8))
		end
		b:box(12.5, 1.7, 4.8, hex("#eceae5"), at(0, 0.85, -4.9))
		b:box(12.7, 0.14, 5, hex("#bdb8ae"), at(0, 1.66, -4.9))
		for i = 0, 8 do
			b:box(0.05, 1.5, 0.06, hex("#d3cec4"), at(-5.6 + i * 1.4, 0.85, -2.5))
		end
		return nil
	end,
}

-- a hill in the wind
SETS.ceu = {
	key = Vector3.new(6, 9, 4), sun = 2.1, tone = hex("#eef5ee"), air = hex("#8fb0b0"), dark = 0.34, behind = hex("#4a7f82"),
	build = function(b)
		b:wash(190, -8, 34, -34, { { 34, hex("#1a4a57") }, { 16, hex("#3c7a7e") }, { 2, hex("#7fb0a9") }, { -8, hex("#7fb0a9") } }, 40)
		for i = 0, 3 do -- the hill: long low rounds, one behind the other
			b:ball(50 - i * 6, 3.4 - i * 0.2, 14, hex(({ "#26351f", "#2b3c24", "#2f4227", "#344a2d" })[i + 1]), CFrame.new(({ 6, -18, 26, -40 })[i + 1], -3.3 + i * 0.15, -3 - i * 7))
		end
		b:box(60, 0.1, 1.6, hex("#c3bd93"), CFrame.new(14, 0.35, -19) * CFrame.Angles(0, D(6), D(1.5)))
		for i = 0, 44 do
			b:box(0.06, 0.35 + rnd(i) * 0.5, 0.06, hex(if i % 3 == 0 then "#55653a" else "#3a4d2a"), at((rnd(i + 1) - 0.5) * 22, 0.12, -5 + rnd(i + 2) * 8, -24 - rnd(i) * 20))
		end
		local sky = EditParts.new("Clouds", 1, false)
		for i, c in { { -34, 19, 2.6 }, { -8, 23, 2.8 }, { 20, 18, 2.6 }, { 44, 23, 2.8 }, { -20, 11, 1.7 }, { 6, 12.5, 1.9 }, { 32, 9.5, 1.6 }, { -46, 9, 1.6 }, { 18, 5.5, 1.1 }, { 68, 20, 2.6 }, { -62, 22, 2.8 } } do
			cloud(sky, i, c[1], c[2], -33.8 + i * 0.25, c[3])
		end
		local base = table.clone(sky.offsets)
		return {
			piece = sky,
			step = function(t)
				local go = CFrame.new((t * 1.6) % 12 - 6, 0, 0)
				for i, o in base do
					sky.offsets[i] = go * o
				end
				return sky.offsets
			end,
		}
	end,
}

-- the sea, close on the face
SETS.mar = {
	key = Vector3.new(5, 8, 4), sun = 1.9, tone = hex("#e6eff0"), air = hex("#8296a0"), dark = 0.42, behind = hex("#35566a"),
	build = function(b)
		b:wash(100, 6.4, 20, -14, { { 20, hex("#7f979e") }, { 9, hex("#c5d1d2") }, { 6.4, hex("#c5d1d2") } }, 16)
		b:wash(100, -4, 6.4, -14, { { 6.4, hex("#3b6272") }, { -4, hex("#122c38") } }, 14)
		for i, c in { { -12, 14, 1.3 }, { 12, 12, 1.5 }, { -34, 13, 1.6 }, { 34, 14, 1.4 } } do
			cloud(b, i, c[1], c[2], -13.8 + i * 0.1, c[3])
		end
		for i = 0, 39 do
			b:glow((rnd(i) - 0.5) * 60, 6 - rnd(i + 4) * 6, -13.7 + i * 0.005, 5 + rnd(i) * 4, 0.4, hex("#a8c6c9"), 0.6)
		end
		for i = 0, 17 do -- light on the lens
			local r = 0.6 + rnd(i)
			b:glow((rnd(i + 8) - 0.5) * 20, 1 + rnd(i + 12) * 4.6, -4 - rnd(i + 3) * 7, r, r, hex(if i % 3 == 0 then "#dfe9e4" else "#9fc0c5"), 0.3)
		end
		return nil
	end,
}

-- dusk
SETS.anil = {
	key = Vector3.new(7, 5, 7), sun = 2.3, tone = hex("#dbe7ec"), air = hex("#4d6a7a"), dark = 0.5, behind = hex("#173a4c"),
	build = function(b)
		b:wash(70, -8, 22, -18, { { 22, hex("#081826") }, { 9, hex("#123a50") }, { 2, hex("#2a5c66") }, { -8, hex("#0c1f28") } })
		for i, g in { { 16, 5, 12, 1.6 }, { 10, 3, 16, 1.4 }, { 20, 2, 10, 1 }, { -14, 3, 14, 1.1 } } do
			b:glow(g[1], g[2], -17.9 + i * 0.05, g[3] * 1.4, g[4] * 3, hex("#5d7d68"), 0.7)
			b:glow(g[1] + 1, g[2] + 0.2, -17.87 + i * 0.05, g[3] * 0.8, g[4] * 1.4, hex("#c6c98f"), 0.8)
		end
		for i = 0, 29 do
			b:box(0.1, 0.1, 0.05, hex("#93a9b2"), at((rnd(i) - 0.5) * 50, 9 + rnd(i + 40) * 11, -17.95, 45))
		end
		return nil
	end,
}

-- walking past a slice of cake: sponge, cream, cut strawberries
SETS.bolo = {
	key = Vector3.new(-5, 10, 10), sun = 2.3, tone = hex("#ffefd4"), air = hex("#a4937a"), dark = 0.3, behind = hex("#8d5f28"),
	build = function(b)
		local z = -3.4
		local function sponge(y: number, h: number, a: string, c: string, seed: number)
			for i = 0, 5 do
				b:box(46, h / 6 + 0.02, 2, hex(c):Lerp(hex(a), i / 5), at(0, y - h / 2 + (i + 0.5) * h / 6, z))
			end
			for i = 0, 44 do
				b:drum(0.06 + rnd(i + seed) * 0.13, 0.05, hex(if i % 3 == 0 then "#d3ab63" else "#94682a"), CFrame.new((rnd(i + seed + 1) - 0.5) * 34, y + (rnd(i + seed + 2) - 0.5) * h * 0.94, z + 1.005), true)
			end
		end
		sponge(1.2, 2.4, "#b98a3e", "#a8782f", 10)
		sponge(10.4, 6, "#8d5f28", "#a97a38", 60)
		local cream = hex("#f0e2c2")
		b:box(46, 5, 1.6, cream, at(0, 4.9, z))
		for i = 0, 15 do
			local r, q = 1.1 + rnd(i) * 0.5, 1.1 + rnd(i + 5) * 0.4
			b:ball(r * 1.5, r * 0.55, r * 0.5, cream, CFrame.new(-21 + i * 2.8, 7.4 - rnd(i + 3) * 0.35, z + 0.75))
			b:ball(q * 1.5, q * 0.45, q * 0.5, cream, CFrame.new(-20 + i * 2.8, 2.45 + rnd(i + 8) * 0.2, z + 0.75))
		end
		for i = 0, 8 do
			local m = at(-16.4 + i * 4.1, 4.75, z + 0.8, (rnd(i) - 0.5) * 16)
			b:ball(1.5, 1.68, 0.45, hex("#9c3b38"), m)
			b:ball(1.32, 1.48, 0.4, hex("#d79a8c"), m * CFrame.new(0, -0.02, 0.12))
			for k = 0, 11 do
				b:box(0.06, 0.5, 0.05, hex("#f0d6c8"), m * CFrame.Angles(0, 0, D(-30 * k)) * CFrame.new(0, 0.98, 0.4) * CFrame.Angles(D(-16), 0, 0))
			end
		end
		floor(b, "#a97c35")
		b:box(46, 0.3, 1.2, hex("#d8bb7a"), at(0, 0.15, z + 1.4))
		return nil
	end,
}

SETS.listras = {
	key = Vector3.new(-6, 7, 9), sun = 3.3, tone = hex("#fff6ee"), air = hex("#8a8291"), dark = 0.3, behind = hex("#8567a0"),
	build = function(b)
		-- every stripe is a board of its own, all flush: nothing stands out to show a dark side
		for i = 0, 24 do
			local x, tone = -19.2 + i * 1.6, hex(if i % 2 == 1 then "#8567a0" else "#9177aa")
			for _, s in { { -0.065, 0.65, tone }, { 0.3, 0.08, hex("#7b5f95") }, { 0.365, 0.05, tone }, { 0.8, 0.82, hex("#ded6df") } } do
				b:box(s[2], 16, 0.4, s[3], at(x + s[1], 8, -1.86))
			end
		end
		floor(b, "#a598b0")
		return nil
	end,
}

SETS.rosa = {
	key = Vector3.new(-6.5, 6.5, 8), sun = 3.3, tone = hex("#fff1ea"), air = hex("#957a77"), dark = 0.34, behind = hex("#b87a77"),
	build = function(b)
		b:wash(42, 0, 16, -1.5, { { 16, hex("#cf938f") }, { 0, hex("#c07d7a") } }, 14)
		b:glow(-3, 6, -1.45, 26, 19, hex("#efc3ba"), 0.6)
		for i = 0, 15 do
			b:glow((rnd(i) - 0.5) * 24, 1 + rnd(i + 5) * 9, -1.44 + i * 0.004, 5 + rnd(i) * 5, 4, hex(if i % 2 == 0 then "#a96664" else "#f3d2c8"), 0.16)
		end
		floor(b, "#a96b69")
		return nil
	end,
}

SETS.amarelo = {
	key = Vector3.new(-5.5, 7, 8), sun = 2.6, tone = hex("#fff3cf"), air = hex("#6b603e"), dark = 0.6, behind = hex("#6e5a1a"),
	build = function(b)
		b:wash(42, 0, 16, -1.7, { { 16, hex("#94732b") }, { 0, hex("#74581f") } }, 12)
		b:glow(0, 5, -1.65, 24, 18, hex("#e3cf6d"), 0.85)
		for i = 0, 11 do
			b:glow((rnd(i) - 0.5) * 22, 1 + rnd(i + 5) * 9, -1.64 + i * 0.004, 6, 4, hex("#4b3b0f"), 0.16)
		end
		floor(b, "#6e5a1a")
		return nil
	end,
}

return SETS
