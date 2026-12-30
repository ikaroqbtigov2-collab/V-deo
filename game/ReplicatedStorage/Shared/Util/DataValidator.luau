--!strict
-- Pure validator for the game data modules. Receives the tables, returns a report.
-- Checks: duplicate ids, missing/typed fields, 4 abilities per character, ability id uniqueness,
-- skins without a valid owner, skin price vs rarity, skins per character, asset id format.

export type Report = { ok: boolean, errors: { string }, warnings: { string } }

local SLOTS = { "Q", "E", "R", "G" }
local VALID_KINDS = {
	dash = true, projectile = true, area = true, pull = true, shield = true, status = true,
	bolts = true, beam = true, thrust = true, -- LaserKit
	metalThrow = true, metalBall = true, metalRide = true, skyfall = true, -- MagnetKit
	hammer = true, horn = true, antennae = true, surprise = true, -- ColoradoKit
	flurry = true, riposte = true, skybreak = true, supremacy = true, wreck = true, debris = true, meteorfall = true, ruin = true, -- VariantKit
	maul = true, breaker = true, stalk = true, execution = true, -- SinisterKit
	orbit = true, pursuit = true, express = true, relentless = true, -- UnbreakableKit
	webdance = true, webwhip = true, ambush = true, webstorm = true, -- WebManKit
	swoop = true, zigzag = true, snatch = true, hunt = true, feint = true, quake = true, intercept = true, dominion = true,
}

local DataValidator = {}

local function isColor(v: any): boolean
	return typeof(v) == "Color3"
end

local function checkPalette(where: string, palette: any, errors: { string })
	if type(palette) ~= "table" then
		table.insert(errors, `{where}: palette ausente`)
		return
	end
	for _, key in { "primary", "secondary", "accent", "effect" } do
		if not isColor(palette[key]) then
			table.insert(errors, `{where}: palette.{key} não é Color3`)
		end
	end
end

local function checkString(where: string, field: string, v: any, errors: { string })
	if type(v) ~= "string" or v == "" then
		table.insert(errors, `{where}: campo '{field}' faltando ou vazio`)
	end
end

local function checkNumber(where: string, field: string, v: any, min: number, errors: { string })
	if type(v) ~= "number" or v ~= v or v < min then
		table.insert(errors, `{where}: campo '{field}' inválido`)
	end
end

local function checkCharacter(
	kind: string,
	key: string,
	def: any,
	seenIds: { [string]: string },
	abilityIds: { [string]: string },
	errors: { string }
)
	local where = `{kind}.{key}`
	if type(def) ~= "table" then
		table.insert(errors, `{where}: não é tabela`)
		return
	end
	if def.id ~= key then
		table.insert(errors, `{where}: id '{tostring(def.id)}' diferente da chave`)
	end
	if type(def.id) == "string" then
		if seenIds[def.id] then
			table.insert(errors, `{where}: id repetido (também em {seenIds[def.id]})`)
		end
		seenIds[def.id] = where
	end
	checkString(where, "name", def.name, errors)
	checkString(where, "description", def.description, errors)
	checkNumber(where, "health", def.health, 1, errors)
	checkNumber(where, "order", def.order, 1, errors)
	checkPalette(where, def.palette, errors)
	if type(def.abilities) ~= "table" then
		table.insert(errors, `{where}: abilities ausente`)
		return
	end
	for _, slot in SLOTS do
		local ability = def.abilities[slot]
		local aw = `{where}.abilities.{slot}`
		if type(ability) ~= "table" then
			table.insert(errors, `{aw}: golpe faltando`)
		else
			checkString(aw, "id", ability.id, errors)
			checkString(aw, "name", ability.name, errors)
			if not VALID_KINDS[ability.kind] then
				table.insert(errors, `{aw}: kind '{tostring(ability.kind)}' desconhecido`)
			end
			if type(ability.id) == "string" then
				if abilityIds[ability.id] then
					table.insert(errors, `{aw}: id de golpe repetido (também em {abilityIds[ability.id]})`)
				end
				abilityIds[ability.id] = aw
			end
		end
	end
	local count = 0
	for _ in def.abilities do
		count += 1
	end
	if count ~= #SLOTS then
		table.insert(errors, `{where}: deve ter exatamente 4 golpes (tem {count})`)
	end
end

function DataValidator.validate(heroData: any, variantData: any, skinData: any, assetIds: any?, emoteData: any?): Report
	local errors: { string } = {}
	local warnings: { string } = {}
	local seenIds: { [string]: string } = {}
	local abilityIds: { [string]: string } = {}

	local heroCount, variantCount, flyingHeroes, freeHeroes = 0, 0, 0, 0
	for key, def in heroData do
		heroCount += 1
		checkCharacter("HeroData", key, def, seenIds, abilityIds, errors)
		if type(def.flies) ~= "boolean" then
			table.insert(errors, `HeroData.{key}: 'flies' deve ser boolean`)
		elseif def.flies then
			flyingHeroes += 1
		end
		checkNumber(`HeroData.{key}`, "price", def.price, 0, errors)
		if def.price == 0 then
			freeHeroes += 1
		end
	end
	for key, def in variantData do
		variantCount += 1
		checkCharacter("VariantData", key, def, seenIds, abilityIds, errors)
		checkString(`VariantData.{key}`, "style", def.style, errors)
	end
	if heroCount == 0 then
		table.insert(errors, "HeroData vazio")
	end
	if freeHeroes == 0 then
		table.insert(errors, "Nenhum herói grátis: jogador novo não teria herói")
	end
	if variantCount < 4 then
		table.insert(errors, `VariantData precisa de pelo menos 4 variantes (tem {variantCount})`)
	end

	-- Skins
	local skinIds: { [string]: boolean } = {}
	local perOwner: { [string]: number } = {}
	if type(skinData) ~= "table" or type(skinData.List) ~= "table" then
		table.insert(errors, "SkinData.List ausente")
	else
		for index, def in skinData.List do
			local where = `SkinData[{index}]({tostring(def.id)})`
			checkString(where, "id", def.id, errors)
			checkString(where, "name", def.name, errors)
			checkString(where, "theme", def.theme, errors)
			checkPalette(where, def.palette, errors)
			if type(def.id) == "string" then
				if skinIds[def.id] or seenIds[def.id] or def.id == skinData.DEFAULT_ID then
					table.insert(errors, `{where}: id repetido ou reservado`)
				end
				skinIds[def.id] = true
			end
			local ownerTable = if def.ownerKind == "Hero" then heroData elseif def.ownerKind == "Variant" then variantData else nil
			if ownerTable == nil then
				table.insert(errors, `{where}: ownerKind inválido '{tostring(def.ownerKind)}'`)
			elseif ownerTable[def.owner] == nil then
				table.insert(errors, `{where}: skin sem dono ('{tostring(def.owner)}' não existe em {def.ownerKind})`)
			else
				perOwner[def.owner] = (perOwner[def.owner] or 0) + 1
			end
			local expected = skinData.RarityPrice and skinData.RarityPrice[def.rarity]
			if expected == nil then
				table.insert(errors, `{where}: raridade inválida '{tostring(def.rarity)}'`)
			elseif def.admin then
				if def.price ~= 0 then
					table.insert(errors, `{where}: skin de ADM não tem preço`)
				end
			elseif def.price ~= expected then
				table.insert(errors, `{where}: preço {tostring(def.price)} não bate com a raridade ({expected})`)
			end
			if skinData.ById and skinData.ById[def.id] ~= def then
				table.insert(errors, `{where}: índice ById desatualizado`)
			end
		end
		for _, data in { heroData, variantData } do
			for key in data do
				if (perOwner[key] or 0) == 0 then
					table.insert(errors, `{key} não tem skin`)
				end
			end
		end
	end

	-- Emotes
	if type(emoteData) == "table" then
		local emoteIds: { [string]: boolean } = {}
		for index, def in emoteData.List do
			local where = `EmoteData[{index}]({tostring(def.id)})`
			checkString(where, "id", def.id, errors)
			checkString(where, "name", def.name, errors)
			checkString(where, "description", def.description, errors)
			checkString(where, "clip", def.clip, errors)
			checkNumber(where, "price", def.price, 0, errors)
			checkNumber(where, "seconds", def.seconds, 0.1, errors)
			if type(def.id) == "string" then
				if emoteIds[def.id] or string.find(def.id, ",", 1, true) then
					table.insert(errors, `{where}: id repetido ou com vírgula`)
				end
				emoteIds[def.id] = true
			end
			if def.sound ~= nil and type(assetIds) == "table" and (assetIds.Sounds or {})[def.sound] == nil then
				table.insert(errors, `{where}: som '{tostring(def.sound)}' não existe em AssetIds.Sounds`)
			end
		end
	end

	-- Asset ids: empty is allowed (warning), anything else must be rbxassetid://<digits>
	if type(assetIds) == "table" then
		local function walk(prefix: string, t: { [any]: any })
			for k, v in t do
				if type(v) == "table" then
					walk(`{prefix}.{tostring(k)}`, v)
				elseif type(v) == "string" then
					if v == "" then
						table.insert(warnings, `AssetIds{prefix}.{tostring(k)} vazio`)
					elseif not v:match("^rbxassetid://%d+$") then
						table.insert(errors, `AssetIds{prefix}.{tostring(k)} formato inválido`)
					end
				end
			end
		end
		walk("", assetIds)
	end

	if flyingHeroes == 0 then
		table.insert(warnings, "Nenhum herói voador")
	end

	table.sort(errors)
	table.sort(warnings)
	return { ok = #errors == 0, errors = errors, warnings = warnings }
end

return DataValidator
