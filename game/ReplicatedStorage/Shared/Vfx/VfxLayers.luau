--!strict
-- The soft layers the blows are made of (particles with the game's own pictures, VfxKit.TEX): dust, a short star, a
-- glow, sparks stretched along their way, air pushed one way. Muted on purpose; no hoops.

local VfxKit = require(script.Parent.VfxKit)

local VfxLayers = {}

local TEX = VfxKit.TEX
local CREAM = Color3.fromRGB(255, 244, 214)
local GOLD = Color3.fromRGB(255, 190, 52)
local ORANGE = Color3.fromRGB(226, 104, 26)
local HAZE = Color3.fromRGB(226, 214, 192)
local PALE = Color3.fromRGB(128, 118, 106)

function VfxLayers.dust(count: number, from: number, to: number, reach: number, life: number, up: number?): VfxKit.Layer
	return {
		tex = TEX.smoke, color = { HAZE, PALE }, size = { { 0, from }, { 0.35, to * 0.8 }, { 1, to } }, alpha = { { 0, 0.45 }, { 0.35, 0.62 }, { 1, 1 } },
		life = { life * 0.7, life }, speed = { reach * 0.8, reach * 1.8 }, spread = 85, drag = 3.2, accel = Vector3.new(0, up or 2, 0),
		lit = 1, turned = true, spin = 35, count = count, z = -0.4,
	}
end
function VfxLayers.star(size: number): VfxKit.Layer
	return { tex = TEX.spark, color = { CREAM, GOLD }, size = { { 0, size }, { 1, size * 0.3 } }, alpha = { { 0, 0 }, { 1, 0.3 } }, life = { 0.1 }, light = 0.8, turned = true, flash = true, z = 1 }
end
function VfxLayers.glow(size: number, life: number): VfxKit.Layer
	return { tex = TEX.glow, color = { GOLD, ORANGE }, size = { { 0, size }, { 1, size * 0.5 } }, alpha = { { 0, 0.25 }, { 1, 1 } }, life = { life }, light = 0.7, flash = true, z = 0.5 }
end
-- thin streaks of light, stretched along the way they fly
function VfxLayers.sparks(count: number, size: number, speed: number, spread: number, life: number): VfxKit.Layer
	return {
		tex = TEX.glow, color = { CREAM, ORANGE }, size = { { 0, size }, { 1, 0 } }, alpha = { { 0, 0 }, { 0.6, 0.2 }, { 1, 1 } }, life = { life * 0.5, life },
		speed = { speed * 0.4, speed }, spread = spread, drag = 4, accel = Vector3.new(0, -30, 0), light = 0.6, along = true, squash = 2, count = count, z = 0.6,
	}
end
-- air pushed out of the horn: it goes where the horn points and dies at the end of its reach (36 studs)
function VfxLayers.air(count: number, to: number, slow: number, fast: number, spread: number, alpha: number): VfxKit.Layer
	return {
		tex = TEX.smoke, color = { HAZE, PALE }, size = { { 0, 0.7 }, { 1, to } }, alpha = { { 0, alpha }, { 0.5, alpha + 0.15 }, { 1, 1 } },
		life = { 0.32, 0.5 }, speed = { slow, fast }, spread = spread, drag = 3, lit = 1, turned = true, spin = 60, count = count, z = -0.2,
	}
end

return VfxLayers
