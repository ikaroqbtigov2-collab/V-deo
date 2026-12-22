--!strict
-- Shared type definitions. Data modules and services import these.

export type Team = "Hero" | "Variant"
export type Phase = "Intermission" | "Draft" | "Match" | "Result"
export type Slot = "Q" | "E" | "R" | "G"
export type Rarity = "Common" | "Rare" | "Legendary"

export type AbilityDef = {
	id: string,
	name: string, -- player-facing (pt-BR)
	kind: string, -- building block used in Slice 3 (dash, projectile, area, pull, shield, status, ...)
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
	flies: boolean,
	price: number,
	health: number,
	order: number,
	description: string,
	abilities: { [Slot]: AbilityDef },
	palette: Palette,
}

export type VariantDef = {
	id: string,
	name: string,
	health: number,
	style: string, -- player-facing (pt-BR)
	order: number,
	description: string,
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
}

export type Settings = {
	musicVolume: number,
	sfxVolume: number,
	quality: string,
	cameraShake: number,
	sensitivity: number,
	reduceFlashes: boolean,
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
	stats: Stats,
	settings: Settings,
	tutorialDone: boolean,
}

return {}
