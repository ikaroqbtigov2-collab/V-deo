--!strict
-- Shared type definitions. Data modules and services import these.

export type Team = "Hero" | "Variant"
export type Phase = "Intermission" | "Draft" | "Match" | "Result"
export type Slot = "Q" | "E" | "R" | "G"
export type Rarity = "Common" | "Rare" | "Special" | "Legendary"

export type AbilityDef = {
	id: string,
	name: string, -- player-facing (pt-BR)
	kind: string, -- building block that runs it (AbilityKit.KINDS)
	text: string?, -- shop line, when the one of its kind does not fit
}

export type Palette = {
	primary: Color3,
	secondary: Color3,
	accent: Color3,
	effect: Color3,
}

export type HeroDef = {
	id: string,
	name: string,
	flies: boolean, -- double jump starts a free flight
	travel: string?, -- player-facing (pt-BR): how it moves when `flies` is not the whole story
	price: number,
	health: number,
	order: number,
	description: string,
	webs: boolean?, -- swings on webs (WebLine, WebController)
	car: string?, -- "drive" gets into cars; otherwise it picks them up
	abilities: { [Slot]: AbilityDef },
	palette: Palette,
	rig: string?, -- model in ReplicatedStorage.HeroRigs
	passive: { id: string, name: string, text: string }?, -- Passives; player-facing (pt-BR)
}

export type VariantDef = {
	id: string,
	name: string,
	health: number,
	style: string, -- player-facing (pt-BR)
	order: number,
	description: string,
	car: string?, -- "drive" gets into cars; otherwise it picks them up
	passive: { id: string, name: string, text: string }?, -- Shared/Combat/Passives
	abilities: { [Slot]: AbilityDef },
	palette: Palette,
	rig: string?, -- model in ReplicatedStorage.VariantRigs
}

export type SkinDef = {
	id: string,
	owner: string, -- HeroDef.id or VariantDef.id
	ownerKind: Team,
	name: string,
	theme: string,
	rarity: Rarity,
	price: number,
	palette: Palette,
	look: { string }?, -- extra costume pieces (CharacterBuilder.PIECES)
	rig: string?, -- a whole body of its own
	avatar: boolean?, -- the player's own Roblox avatar (CharacterBuilder.keepAvatar)
	film: { rate: number, ink: Color3, arm: { Color3 }, leg: { Color3 } }?, -- drawn at `rate` frames a second, with smears in these colours (FilmFrames)
	admin: boolean?, -- not for sale: only whoever is in AdminRules has it (ShopService, ProfileService)
}

export type Settings = {
	musicVolume: number,
	sfxVolume: number,
	quality: string,
	cameraShake: number,
	sensitivity: number,
	reduceFlashes: boolean,
	touchControls: string,
	carDetail: string,
	carDistance: number,
	capeQuality: string,
	drawDistance: number,
	shadows: boolean,
	particles: string,
}

export type Stats = {
	matches: number,
	wins: number,
	eliminations: number,
	assists: number,
	timesVariant: number,
	lastWasVariant: boolean,
	creditsEarned: number,
}

export type Profile = {
	version: number,
	credits: number,
	ownedHeroes: { [string]: boolean },
	ownedSkins: { [string]: boolean },
	equippedHero: string,
	equippedSkins: { [string]: string }, -- character id -> skin id ("Default" = base look)
	ownedEmotes: { [string]: boolean },
	emoteWheel: { string }, -- EmoteData.SLOTS places, "" = empty
	stats: Stats,
	settings: Settings,
	tutorialDone: boolean,
}

return {}
