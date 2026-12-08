--!strict
-- GameConfig.luau
-- Core tuning constants for Open-Pen Zoo (8->20), Size Ratios, Mutations, & Economy

local GameConfig = {
	MAX_PLAYERS_PER_SERVER = 6,
	PLOT_COUNT = 6,

	-- Open-Pen Capacity (8 initial -> 20 full upgrade, +5 with Extra Capacity Pass)
	PEN = {
		STARTING_CAPACITY = 8,
		MAX_CAPACITY_FREE = 20,
		MAX_CAPACITY_PASS_BONUS = 5,
		MAX_PLACED_CRATES = 30,
		CAPACITY_COSTS = {
			600, -- Capacity 9
			3_000, -- Capacity 10
			18_000, -- Capacity 11
			140_000, -- Capacity 12
			1_500_000, -- Capacity 13
			35_000_000, -- Capacity 14
			1.5e9, -- Capacity 15 ($1.5B)
			1.2e11, -- Capacity 16 ($120B)
			2.5e14, -- Capacity 17 ($250T)
			8.5e17, -- Capacity 18 ($850Qa)
			4.5e22, -- Capacity 19 ($45Sx)
			3.5e27, -- Capacity 20 ($3.5Oc)
		},
		INCOME_BONUS_PER_LEVEL = 0.10, -- +10% pen income per upgrade level
		MAX_INVENTORY_FREE = 80,
		MAX_INVENTORY_PASS_BONUS = 50,
	},

	-- Treadmill Upgrades (12 Levels: Lv.1 +2/Step -> Lv.12 +320K/Step)
	TREADMILL = {
		MAX_LEVEL = 12,
		BASE_SPEED_PER_PULSE = 2,
		GROWTH_PER_LEVEL = 2.95,
		UPGRADE_BASE_COST = 400,
		UPGRADE_GROWTH = 6.2,
		LEVEL_SPEED_PER_STEP = {
			2,       -- Lv. 1 (Basic)
			6,       -- Lv. 2 (Standard)
			16,      -- Lv. 3 (Uncommon)
			45,      -- Lv. 4 (Rare)
			125,     -- Lv. 5 (Epic)
			360,     -- Lv. 6 (Legendary)
			1050,    -- Lv. 7 (Mythic)
			3200,    -- Lv. 8 (Cosmic)
			10000,   -- Lv. 9 (Divine)
			32000,   -- Lv. 10 (Infinity)
			100000,  -- Lv. 11 (Singularity)
			320000,  -- Lv. 12 (Primordial MAX)
		},
		LEVEL_COSTS = {
			0, -- Level 1
			400, -- Level 2
			3_000, -- Level 3
			25_000, -- Level 4
			280_000, -- Level 5
			5_500_000, -- Level 6 ($5.5M)
			250_000_000, -- Level 7 ($250M)
			1.8e10, -- Level 8 ($18B)
			2.5e13, -- Level 9 ($25T)
			6.5e16, -- Level 10 ($65Qa)
			3.5e21, -- Level 11 ($3.5Sx)
			8.5e26, -- Level 12 ($850Sp)
		},
	},

	-- World layout coordinates
	WORLD = {
		SAFE_ZONE_Z_MAX = 150,
		MAX_Z = 3750,
	},

	-- Movement & Anti-Cheat (Anti-Glitch 215 WS Cap, Stronger Biome Drag, & High-Rarity Crate Tow Weight)
	SPEED = {
		BASE_WALK_SPEED = 18,
		SLOW_MODE_MULTIPLIER = 0.40,
		-- Balanced log10 curve across 10^1 .. 10^24 (Sp) within an anti-glitch 215 WS ceiling
		STAT_TO_WALKSPEED_LOG_SCALE = 5.4,
		MAX_EFFECTIVE_WALKSPEED = 215,
		FOOT_CAP_RATIO = 0.52, -- On-foot ceiling (~112 WS, prevents wall-clipping & keeps Vehicles/Mounts meaningful)
		PET_CAP_MIN_RATIO = 0.56, -- Common Pet ceiling (~120 WS)
		PET_CAP_MAX_RATIO = 0.80, -- Primordial Pet ceiling (~172 WS)
		VEHICLE_TIER_CAP_RATIOS = { 0.54, 0.58, 0.62, 0.66, 0.70, 0.73, 0.77, 0.80, 0.84, 0.88, 0.91, 0.94, 0.97, 1.00 }, -- Tier 1..14 (116..215 WS)
		BIOME_DRAG_STRENGTH = 0.58, -- Stronger zone drag per log10 decade below biome recommendedSpeed
		BIOME_DRAG_MIN_MULT = 0.24, -- Minimum drag floor when far below recommendedSpeed
		BIOME_OVERDRIVE_PER_DECADE = 0.04, -- Smooth speed bonus per decade above recommendedSpeed
		BIOME_OVERDRIVE_MAX = 0.14, -- Max +14% overdrive in mastered biomes
		-- Crate tow weight penalty (physical crate sizeScale + pet weightKg + high-rarity heaviness)
		MAX_TOW_WEIGHT_PENALTY = 0.62, -- Max -62% carry slow so Cosmic-Primordial crates stay dangerous until Safe Zone
		VEHICLE_TOW_RELIEF_PER_TIER = 0.06, -- Higher vehicle tiers relieve up to 48% of carried crate weight
		USE_CHASE_RATIO_CAP = false,
		GUARD_CHASE_RATIO = 0.72,
		BOSS_CHASE_RATIO = 0.80,
		PATROL_SPEED_RATIO = 0.65,
		RETURN_BASE_RATIO = 1.55,
		ANTI_TELEPORT_TOLERANCE = 1.45,
	},

	-- Economy & Rebirth
	ECONOMY = {
		STARTING_COINS = 150,
		INCOME_TICK_SECONDS = 2,
		REBIRTH_BASE_SPEED = 350,
		REBIRTH_BASE_COINS = 25000,
		REBIRTH_GROWTH = 5.8,
		REBIRTH_INCOME_BONUS = 0.50, -- Base tier (Rebirth 1-15): +50% per rebirth
		REBIRTH_INCOME_BONUS_TIER2 = 0.30, -- Rebirth 16-30: +30% per rebirth
		REBIRTH_INCOME_BONUS_TIER3 = 0.15, -- Rebirth 31+: +15% per rebirth
		FRIEND_BOOST_PER_FRIEND = 0.10,
		MAX_FRIEND_BOOST = 0.50,
	},

	-- Live Economy Balance Multipliers (tuned at runtime via OwnerBalanceService)
	ECONOMY_TUNING = {
		PET_INCOME_MULT = 1.0,
		TREADMILL_COST_MULT = 1.0,
		PEN_COST_MULT = 1.0,
	},

	-- Random Animal Size Ratios (Micro 0.65x -> Colossal 4.80x KG/Size Variety; Normal keeps pets readable)
	SIZE_BRACKETS = {
		{ name = "Micro", minRatio = 0.65, maxRatio = 0.85, weight = 18.0 },
		{ name = "Normal", minRatio = 0.95, maxRatio = 1.25, weight = 52.0 },
		{ name = "Big", minRatio = 1.30, maxRatio = 1.95, weight = 19.0 },
		{ name = "Giant", minRatio = 2.00, maxRatio = 3.10, weight = 8.5 },
		{ name = "Colossal", minRatio = 3.15, maxRatio = 4.80, weight = 2.5 },
	},

	-- 15-Tier Crate & Pet Rarity Progression + Steal-an-Egg Mutations
	COSMIC_TIER_THRESHOLD = 7,
	HATCH_CINEMATIC_MIN_TIER = 6, -- Mythic and above play the full-screen sanctuary reveal

	RARITY_ORDER = {
		"Common",
		"Uncommon",
		"Rare",
		"Epic",
		"Legendary",
		"Mythic",
		"Cosmic",
		"Secret",
		"Eternal",
		"Divine",
		"Infinity",
		"Astral",
		"Omega",
		"Singularity",
		"Primordial",
	},

	RARITY_TIER_INDEX = {
		Common = 1,
		Uncommon = 2,
		Rare = 3,
		Epic = 4,
		Legendary = 5,
		Mythic = 6,
		Cosmic = 7,
		Secret = 8,
		Eternal = 9,
		Divine = 10,
		Infinity = 11,
		Astral = 12,
		Omega = 13,
		Singularity = 14,
		Primordial = 15,
	},

	RARITY_WEIGHTS = {
		Common = 50.0,
		Uncommon = 26.0,
		Rare = 13.0,
		Epic = 6.0,
		Legendary = 2.8,
		Mythic = 1.2,
		Cosmic = 0.50,
		Secret = 0.22,
		Eternal = 0.12,
		Divine = 0.075,
		Infinity = 0.045,
		Astral = 0.022,
		Omega = 0.011,
		Singularity = 0.005,
		Primordial = 0.002,
	},

	RARITY_RESISTANCE_MULT = {
		Common = 1.0,
		Uncommon = 1.35,
		Rare = 1.85,
		Epic = 2.6,
		Legendary = 3.7,
		Mythic = 5.2,
		Cosmic = 7.2,
		Secret = 9.5,
		Eternal = 12.2,
		Divine = 15.5,
		Infinity = 19.2,
		Astral = 23.5,
		Omega = 28.0,
		Singularity = 32.5,
		Primordial = 38.0,
	},

	RARITY_WAVE_POINTS = {
		Common = 1,
		Uncommon = 1.4,
		Rare = 1.8,
		Epic = 2.5,
		Legendary = 3.4,
		Mythic = 4.6,
		Cosmic = 5.8,
		Secret = 6.8,
		Eternal = 7.6,
		Divine = 8.4,
		Infinity = 9.2,
		Astral = 10.0,
		Omega = 10.8,
		Singularity = 11.4,
		Primordial = 12.0,
	},

	-- Mutations & Income Multipliers (Steal an Egg inspired + Celestial)
	MUTATIONS = {
		None = { id = "None", label = "Normal", weight = 64.0, multiplier = 1.0, color = Color3.fromRGB(220, 226, 232) },
		Albino = { id = "Albino", label = "Albino", weight = 10.0, multiplier = 1.5, color = Color3.fromRGB(248, 250, 255) },
		Silver = { id = "Silver", label = "Silver", weight = 7.5, multiplier = 1.8, color = Color3.fromRGB(205, 222, 240) },
		Bloom = { id = "Bloom", label = "Bloom", weight = 5.5, multiplier = 2.4, color = Color3.fromRGB(255, 138, 206) },
		Golden = { id = "Golden", label = "Golden", weight = 4.2, multiplier = 3.8, color = Color3.fromRGB(255, 206, 56) },
		Fractured = { id = "Fractured", label = "Fractured", weight = 2.8, multiplier = 6.0, color = Color3.fromRGB(168, 92, 255) },
		Diamond = { id = "Diamond", label = "Diamond", weight = 2.0, multiplier = 9.5, color = Color3.fromRGB(92, 224, 255) },
		SpiritBloom = { id = "SpiritBloom", label = "Spirit Bloom", weight = 1.4, multiplier = 14.0, color = Color3.fromRGB(118, 248, 228) },
		Parasite = { id = "Parasite", label = "Parasite", weight = 1.0, multiplier = 20.0, color = Color3.fromRGB(142, 255, 62) },
		Neon = { id = "Neon", label = "Neon", weight = 0.7, multiplier = 28.0, color = Color3.fromRGB(68, 255, 162) },
		Scrambled = { id = "Scrambled", label = "Scrambled", weight = 0.45, multiplier = 42.0, color = Color3.fromRGB(255, 236, 98) },
		Monstrous = { id = "Monstrous", label = "Monstrous", weight = 0.25, multiplier = 60.0, color = Color3.fromRGB(255, 58, 72) },
		Rainbow = { id = "Rainbow", label = "Rainbow", weight = 0.14, multiplier = 90.0, color = Color3.fromRGB(255, 108, 236) },
		Celestial = { id = "Celestial", label = "Celestial", weight = 0.06, multiplier = 150.0, color = Color3.fromRGB(164, 96, 255) },
	},

	MUTATION_ORDER = {
		"None",
		"Albino",
		"Silver",
		"Bloom",
		"Golden",
		"Fractured",
		"Diamond",
		"SpiritBloom",
		"Parasite",
		"Neon",
		"Scrambled",
		"Monstrous",
		"Rainbow",
		"Celestial",
	},

	UNBOX_SECONDS = {
		Common = 4,
		Uncommon = 8,
		Rare = 15,
		Epic = 25,
		Legendary = 45,
		Mythic = 75,
		Cosmic = 95,
		Secret = 115,
		Eternal = 140,
		Divine = 165,
		Infinity = 195,
		Astral = 225,
		Omega = 255,
		Singularity = 290,
		Primordial = 320,
	},

	BIOME_HATCH_MULTIPLIER = {
		PineWoods = 1.0,
		MangroveSwamp = 1.35,
		SavannaCamp = 1.75,
		AlpinePeaks = 2.25,
		VolcanicJungle = 3.0,
	},

	CRATE_SIZE_BY_RARITY = {
		Common = 0.78,
		Uncommon = 0.90,
		Rare = 1.05,
		Epic = 1.22,
		Legendary = 1.42,
		Mythic = 1.65,
		Cosmic = 1.80,
		Secret = 1.92,
		Eternal = 2.04,
		Divine = 2.15,
		Infinity = 2.26,
		Astral = 2.38,
		Omega = 2.50,
		Singularity = 2.62,
		Primordial = 2.75,
	},

	RARITY_COLORS = {
		Common = Color3.fromRGB(168, 182, 172),
		Uncommon = Color3.fromRGB(78, 212, 114),
		Rare = Color3.fromRGB(64, 165, 255),
		Epic = Color3.fromRGB(178, 86, 255),
		Legendary = Color3.fromRGB(255, 196, 46),
		Mythic = Color3.fromRGB(255, 68, 128),
		Cosmic = Color3.fromRGB(118, 92, 255),
		Secret = Color3.fromRGB(32, 232, 198),
		Eternal = Color3.fromRGB(255, 224, 118),
		Divine = Color3.fromRGB(255, 248, 206),
		Infinity = Color3.fromRGB(56, 188, 255),
		Astral = Color3.fromRGB(186, 128, 255),
		Omega = Color3.fromRGB(255, 58, 92),
		Singularity = Color3.fromRGB(142, 62, 255),
		Primordial = Color3.fromRGB(255, 152, 44),
	},

	RARITY_SECONDARY_COLORS = {
		Cosmic = Color3.fromRGB(64, 218, 255),
		Secret = Color3.fromRGB(22, 118, 154),
		Eternal = Color3.fromRGB(255, 134, 46),
		Divine = Color3.fromRGB(255, 204, 86),
		Infinity = Color3.fromRGB(158, 92, 255),
		Astral = Color3.fromRGB(82, 165, 255),
		Omega = Color3.fromRGB(255, 162, 56),
		Singularity = Color3.fromRGB(24, 218, 255),
		Primordial = Color3.fromRGB(255, 56, 198),
	},

	DEFAULT_SETTINGS = {
		musicEnabled = true,
		musicVolume = 0.45,
		sfxEnabled = true,
		sfxVolume = 0.75,
		hideOtherAnimals = false,
		hideOwnAnimals = false,
		hideOwnCrates = false,
		lowVFX = false,
		compactPetSize = false,
		disableVFX = false,
		disableShadows = false,
		showPetNames = true,
		petOutline = true,
		nightMode = false,
		skyMode = "Sunset",
		graphicsQuality = "Medium",
		hatchCutsceneEnabled = true,
		depthOfFieldEnabled = true,
		reducedMotion = false,
		autoUnboxEnabled = true,
		autoCollectEnabled = true,
	},
}

function GameConfig.GetTreadmillBaseStep(level: number): number
	local lv = math.clamp(math.floor(tonumber(level) or 1), 1, GameConfig.TREADMILL.MAX_LEVEL)
	return GameConfig.TREADMILL.LEVEL_SPEED_PER_STEP[lv] or GameConfig.TREADMILL.BASE_SPEED_PER_PULSE
end

function GameConfig.GetTreadmillUpgradeCost(currentLevel: number): number?
	local lv = math.max(1, math.floor(tonumber(currentLevel) or 1))
	if lv >= GameConfig.TREADMILL.MAX_LEVEL then
		return nil
	end
	local baseCost = GameConfig.TREADMILL.LEVEL_COSTS[math.clamp(lv + 1, 2, GameConfig.TREADMILL.MAX_LEVEL)]
	if baseCost == nil then
		return nil
	end
	local mult = if GameConfig.ECONOMY_TUNING and type(GameConfig.ECONOMY_TUNING.TREADMILL_COST_MULT) == "number"
		then GameConfig.ECONOMY_TUNING.TREADMILL_COST_MULT
		else 1.0
	local scaled = baseCost * mult
	return if scaled >= 4503599627370496 then scaled else math.max(1, math.round(scaled))
end

function GameConfig.GetPenUpgradeCost(penUpgradeLevel: number): number
	local costs = GameConfig.PEN.CAPACITY_COSTS
	local index = math.clamp(math.floor(tonumber(penUpgradeLevel) or 1), 1, #costs)
	local baseCost = costs[index]
	local mult = if GameConfig.ECONOMY_TUNING and type(GameConfig.ECONOMY_TUNING.PEN_COST_MULT) == "number"
		then GameConfig.ECONOMY_TUNING.PEN_COST_MULT
		else 1.0
	local scaled = baseCost * mult
	return if scaled >= 4503599627370496 then scaled else math.max(1, math.round(scaled))
end

function GameConfig.GetRarityTier(rarity: string): number
	return (GameConfig.RARITY_TIER_INDEX :: any)[rarity] or 1
end

function GameConfig.IsCosmicOrAbove(rarity: string): boolean
	return GameConfig.GetRarityTier(rarity) >= GameConfig.COSMIC_TIER_THRESHOLD
end

function GameConfig.ComputePullOddsDenominator(rarity: string, mutation: string?): number
	local rarWeight = (GameConfig.RARITY_WEIGHTS :: any)[rarity] or 50.0
	local denom = 100.0 / math.max(0.0001, rarWeight)
	if mutation and mutation ~= "None" then
		local mutEntry = (GameConfig.MUTATIONS :: any)[mutation]
		if mutEntry and type(mutEntry.weight) == "number" and mutEntry.weight > 0 then
			denom = denom * (100.0 / mutEntry.weight)
		end
	end
	return math.max(1, math.floor(denom + 0.5))
end

function GameConfig.ComputeHatchSeconds(rarity: string, biomeId: string): number
	local base = (GameConfig.UNBOX_SECONDS :: any)[rarity] or 5
	local mult = (GameConfig.BIOME_HATCH_MULTIPLIER :: any)[biomeId] or 1.0
	return math.max(2, math.round(base * mult))
end

function GameConfig.ComputeCrateScale(rarity: string, petSizeRatio: number?): number
	local baseScale = (GameConfig.CRATE_SIZE_BY_RARITY :: any)[rarity] or 1.0
	if petSizeRatio ~= nil then
		-- Scale crate visibly by contained pet size/KG without becoming excessively oversized
		local sizeBoost = math.clamp((petSizeRatio - 1.0) * 0.16, -0.14, 0.55)
		return math.floor(math.clamp(baseScale * (1.0 + sizeBoost), 0.68, 3.05) * 100 + 0.5) / 100
	end
	return baseScale
end

local function nextMutationTier(mut: string): string?
	for i, m in ipairs(GameConfig.MUTATION_ORDER) do
		if m == mut and i < #GameConfig.MUTATION_ORDER then
			return GameConfig.MUTATION_ORDER[i + 1]
		end
	end
	return nil
end

function GameConfig.ComputeMergeForecast(
	inputs: { { sizeRatio: number, mutation: string, weightKg: number? } },
	baseWeightKg: number?,
	rarity: string?,
	maxFuseSizeOverride: number?
): (number, number, { { mutation: string, chance: number } }, { sizeGainPct: number, maxInputSize: number, inputTotalKg: number, expectedKg: number })
	if #inputs == 0 then
		return 1.0, 0.9, { { mutation = "None", chance = 100 } }, { sizeGainPct = 0, maxInputSize = 1.0, inputTotalKg = 0, expectedKg = baseWeightKg or 10 }
	end
	local sumSize, maxSize, sumKg = 0, 0, 0
	local mutCounts: { [string]: number } = {}
	for _, inp in ipairs(inputs) do
		local sz = inp.sizeRatio or 1.0
		sumSize += sz
		if sz > maxSize then maxSize = sz end
		sumKg += (inp.weightKg or 0)
		local m = inp.mutation or "None"
		if m ~= "None" then
			mutCounts[m] = (mutCounts[m] or 0) + 1
		end
	end
	local avgSize = sumSize / #inputs
	-- Compounds pet size upward reliably on every merge based on max & average input KG/size, capped by server-side Max Fuse Size (default 6.0x)
	local gainBonus = if #inputs >= 3 then 0.22 else 0.10
	local maxFuseCap = math.clamp(tonumber(maxFuseSizeOverride) or tonumber(workspace:GetAttribute("ServerMaxFuseSize")) or 6.0, 1.0, 50.0)
	local boostedSize = math.floor(math.clamp(maxSize * 1.18 + avgSize * gainBonus, 0.72, maxFuseCap) * 100 + 0.5) / 100
	local crateScale = GameConfig.ComputeCrateScale(rarity or "Rare", boostedSize)
	local sizeGainPct = math.max(0, math.round(((boostedSize - maxSize) / math.max(0.1, maxSize)) * 100))
	local refKg = baseWeightKg or 10
	local expectedKg = math.floor(refKg * math.pow(boostedSize, 2.2) * 10 + 0.5) / 10
	local meta = {
		sizeGainPct = sizeGainPct,
		maxInputSize = maxSize,
		inputTotalKg = math.floor(sumKg * 10 + 0.5) / 10,
		expectedKg = expectedKg,
	}

	local weights: { [string]: number } = {}
	for mut, cnt in pairs(mutCounts) do
		local nxt = nextMutationTier(mut)
		if cnt >= #inputs then
			if nxt then
				weights[nxt] = (weights[nxt] or 0) + 70
				weights[mut] = (weights[mut] or 0) + 30
			else
				weights[mut] = (weights[mut] or 0) + 100
			end
		elseif cnt >= 2 then
			weights[mut] = (weights[mut] or 0) + 50
			if nxt then
				weights[nxt] = (weights[nxt] or 0) + 15
			else
				weights[mut] += 15
			end
		else
			weights[mut] = (weights[mut] or 0) + 22
			if nxt then
				weights[nxt] = (weights[nxt] or 0) + 6
			else
				weights[mut] += 6
			end
		end
	end

	local nonNoneSum = 0
	for _, v in pairs(weights) do
		nonNoneSum += v
	end
	if nonNoneSum == 0 then
		weights["Albino"] = 14
		weights["Golden"] = 4
		nonNoneSum = 18
	elseif nonNoneSum > 100 then
		for k, v in pairs(weights) do
			weights[k] = math.round((v / nonNoneSum) * 100)
		end
		nonNoneSum = 100
	end

	local list: { { mutation: string, chance: number } } = {}
	for _, mutKey in ipairs(GameConfig.MUTATION_ORDER) do
		if mutKey ~= "None" and weights[mutKey] and weights[mutKey] > 0 then
			table.insert(list, { mutation = mutKey, chance = weights[mutKey] })
		end
	end
	local normalPct = math.max(0, 100 - nonNoneSum)
	if normalPct > 0 then
		table.insert(list, { mutation = "None", chance = normalPct })
	end
	table.sort(list, function(a, b)
		return a.chance > b.chance
	end)
	return boostedSize, crateScale, list, meta
end

-- Biome Speed Ratio multiplier (Steal-an-Egg style power-vs-biome resistance):
-- Under-leveled players feel real Zone Drag (motivating Speed/Trail/Vehicle upgrades),
-- while matching/exceeding recommendedSpeed unlocks full speed + smooth Overdrive!
function GameConfig.ComputeBiomeSpeedFactor(effectiveSpeedStat: number, recommendedSpeed: number): number
	local rec = math.max(1, recommendedSpeed)
	local eff = math.max(0, effectiveSpeedStat)
	if eff <= 0 then
		return GameConfig.SPEED.BIOME_DRAG_MIN_MULT or 0.36
	end
	local ratio = eff / rec
	if ratio < 1.0 then
		local decadesBelow = -math.log10(math.max(1e-6, ratio))
		local strength = GameConfig.SPEED.BIOME_DRAG_STRENGTH or 0.42
		local minMult = GameConfig.SPEED.BIOME_DRAG_MIN_MULT or 0.36
		return math.clamp(1.0 / (1.0 + decadesBelow * strength), minMult, 1.0)
	elseif ratio > 1.0 then
		local decadesAbove = math.log10(ratio)
		local perDec = GameConfig.SPEED.BIOME_OVERDRIVE_PER_DECADE or 0.045
		local maxBonus = GameConfig.SPEED.BIOME_OVERDRIVE_MAX or 0.18
		return 1.0 + math.min(maxBonus, decadesAbove * perDec)
	end
	return 1.0
end

-- Tiered WalkSpeed ceiling so higher Vehicles & Pet Mounts genuinely unlock faster top speeds
function GameConfig.ComputeTierWalkSpeedCap(mode: "Foot" | "Pet" | "Vehicle", tierOrRarityIdx: number?): number
	local masterCap = GameConfig.SPEED.MAX_EFFECTIVE_WALKSPEED
	if mode == "Vehicle" then
		local ratios = GameConfig.SPEED.VEHICLE_TIER_CAP_RATIOS
		local idx = math.clamp(math.floor(tierOrRarityIdx or 1), 1, #ratios)
		return math.max(40, math.floor(masterCap * ratios[idx] + 0.5))
	elseif mode == "Pet" then
		local rarityIdx = math.clamp(math.floor(tierOrRarityIdx or 1), 1, #GameConfig.RARITY_ORDER)
		local minR = GameConfig.SPEED.PET_CAP_MIN_RATIO or 0.55
		local maxR = GameConfig.SPEED.PET_CAP_MAX_RATIO or 0.90
		local frac = (rarityIdx - 1) / math.max(1, #GameConfig.RARITY_ORDER - 1)
		return math.max(40, math.floor(masterCap * (minR + (maxR - minR) * frac) + 0.5))
	end
	local footR = GameConfig.SPEED.FOOT_CAP_RATIO or 0.52
	return math.max(36, math.floor(masterCap * footR + 0.5))
end

local RARITY_TOW_WEIGHT_BONUS: { [string]: number } = {
	Common = 0.00,
	Uncommon = 0.01,
	Rare = 0.02,
	Epic = 0.03,
	Legendary = 0.05,
	Mythic = 0.08,
	Cosmic = 0.14,
	Secret = 0.18,
	Divine = 0.22,
	Eternal = 0.26,
	Omega = 0.30,
	Infinity = 0.34,
	Singularity = 0.38,
	Primordial = 0.44,
}

-- Per-crate carry slowdown driven by physical crate sizeScale (0.68..3.05), pet weightKg, and rarity.
-- High-rarity crates (Cosmic..Primordial) remain noticeably heavy all the way back through Biome C-A unless using high-tier Vehicles.
function GameConfig.ComputeCrateTowWeightPenalty(sizeScale: number, petWeightKg: number, rarity: string?): number
	local sc = math.max(0.5, tonumber(sizeScale) or 1.0)
	local kg = math.max(0, tonumber(petWeightKg) or 10)
	local sizeTerm = math.clamp((sc - 0.65) * 0.085, 0.02, 0.20)
	local kgTerm = math.clamp(math.log10(1 + kg) * 0.032, 0.01, 0.13)
	local rarityBonus = if rarity then (RARITY_TOW_WEIGHT_BONUS[rarity] or 0) else 0
	return math.clamp(sizeTerm + kgTerm + rarityBonus, 0.04, 0.58)
end

-- Tiered Rebirth Cash Multiplier:
-- Rebirth 1-15:  +0.50x (+50%) per rebirth
-- Rebirth 16-30: +0.30x (+30%) per rebirth
-- Rebirth 31+:   +0.15x (+15%) per rebirth
-- Scales proportionally if REBIRTH_INCOME_BONUS is live-tuned in OwnerBalanceService.
function GameConfig.ComputeRebirthCashMultiplier(rebirths: number?): number
	local r = math.max(0, math.floor(tonumber(rebirths) or 0))
	if r <= 0 then
		return 1.0
	end
	local baseT1 = tonumber(GameConfig.ECONOMY.REBIRTH_INCOME_BONUS) or 0.50
	local scale = baseT1 / 0.50
	local t1 = math.min(r, 15) * 0.50
	local t2 = math.clamp(r - 15, 0, 15) * (GameConfig.ECONOMY.REBIRTH_INCOME_BONUS_TIER2 or 0.30)
	local t3 = math.max(0, r - 30) * (GameConfig.ECONOMY.REBIRTH_INCOME_BONUS_TIER3 or 0.15)
	return 1.0 + (t1 + t2 + t3) * scale
end

function GameConfig.ComputeRebirthCashBonusPct(rebirths: number?): number
	return math.round((GameConfig.ComputeRebirthCashMultiplier(rebirths) - 1.0) * 100)
end

-- Canonical WalkSpeed curve shared by TrainingSystem (Player) & PoacherAISystem (Biome Guards/Bosses)
function GameConfig.ComputeStatWalkSpeed(effectiveSpeedStat: number, speedPenalty: number?): number
	local statBonus = if effectiveSpeedStat > 0
		then math.log10(1 + effectiveSpeedStat) * GameConfig.SPEED.STAT_TO_WALKSPEED_LOG_SCALE
		else 0
	local raw = GameConfig.SPEED.BASE_WALK_SPEED + statBonus
	local pen = math.clamp(speedPenalty or 0, 0, 0.8)
	local footCap = GameConfig.ComputeTierWalkSpeedCap("Foot", 1)
	return math.clamp(raw * (1 - pen), 6, math.max(footCap, GameConfig.SPEED.MAX_EFFECTIVE_WALKSPEED * 0.75))
end

return GameConfig
