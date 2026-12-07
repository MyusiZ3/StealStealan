--!strict
-- RewardConfig.luau
-- Shared Daily Login (7-Day) & AFK/Playtime (1m -> 2h) Reward Definitions, Dynamic Scaling, & Glossy Icon Assets

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Types = require(ReplicatedStorage.Shared.Types)

export type RewardIconKey = "Cash" | "Speed" | "Crate" | "Gift" | "OpChest" | "Rebirth" | "Shop" | "Index" | "Daily" | "Invite" | "Pets" | "Quests" | "Codes"
export type CardThemeKey = "Blue" | "Purple" | "Gold" | "Rainbow"

export type RewardScaleContext = {
	incomePerSec: number,
	speedStat: number,
	effectiveSpeed: number,
	stepGainPerPulse: number,
	rebirths: number,
}

export type DailyRewardDef = {
	day: number,
	title: string,
	shortLabel: string,
	baseCoins: number,
	speed: number,
	incomeHours: number?,
	speedPct: number?,
	trainingHours: number?,
	hasCrate: boolean?,
	minRarityTier: number?,
	preferHighestBiome: boolean?,
	crateLabel: string?,
	biomeId: string?,
	rarity: Types.AnimalRarity?,
	speciesId: string?,
	iconKey: RewardIconKey,
	theme: CardThemeKey,
	isOP: boolean?,
}

export type AfkGiftDef = {
	tier: number,
	timeLabel: string,
	requiredSeconds: number,
	shortLabel: string,
	baseCoins: number,
	speed: number,
	incomeHours: number?,
	speedPct: number?,
	trainingHours: number?,
	hasCrate: boolean?,
	minRarityTier: number?,
	preferHighestBiome: boolean?,
	crateLabel: string?,
	biomeId: string?,
	rarity: Types.AnimalRarity?,
	speciesId: string?,
	iconKey: RewardIconKey,
	theme: CardThemeKey,
	isOP: boolean?,
}

local RewardConfig = {}

RewardConfig.ICONS = {
	Rebirth = "rbxassetid://113907603744147",
	Shop = "rbxassetid://135643714924208",
	Index = "rbxassetid://71782050791492",
	Daily = "rbxassetid://98594086448266",
	Cash = "rbxassetid://107554748670077",
	Speed = "rbxassetid://128497466170204",
	Crate = "rbxassetid://99169106570041",
	Gift = "rbxassetid://135594516786940",
	OpChest = "rbxassetid://70939742912427",
	Invite = "rbxassetid://138556563514908",
	Pets = "rbxassetid://105637248758271",
	Quests = "rbxassetid://127923399803599",
	Codes = "rbxassetid://93445977737395",
	Base = "rbxassetid://105641625558759",
}

RewardConfig.DAILY = {
	{
		day = 1,
		title = "2H Pet Cash",
		shortLabel = "+$%s",
		baseCoins = 1500,
		speed = 0,
		incomeHours = 2,
		iconKey = "Cash",
		theme = "Blue",
	},
	{
		day = 2,
		title = "7% Speed Boost",
		shortLabel = "+%s Spd",
		baseCoins = 0,
		speed = 75,
		speedPct = 0.07,
		iconKey = "Speed",
		theme = "Blue",
	},
	{
		day = 3,
		title = "Biome Crate",
		shortLabel = "Biome Crate",
		baseCoins = 0,
		speed = 0,
		hasCrate = true,
		minRarityTier = 2,
		preferHighestBiome = false,
		crateLabel = "Biome Crate (≤Omega)",
		iconKey = "Crate",
		theme = "Blue",
	},
	{
		day = 4,
		title = "3H Cash + Train",
		shortLabel = "+$%s & %s",
		baseCoins = 50000,
		speed = 250,
		incomeHours = 3,
		trainingHours = 3,
		iconKey = "Cash",
		theme = "Purple",
	},
	{
		day = 5,
		title = "High Biome Crate",
		shortLabel = "High Crate",
		baseCoins = 0,
		speed = 0,
		hasCrate = true,
		minRarityTier = 4,
		preferHighestBiome = true,
		crateLabel = "Top Biome (≤Omega)",
		iconKey = "Crate",
		theme = "Purple",
	},
	{
		day = 6,
		title = "5H Mega Boost",
		shortLabel = "+$%s & %s",
		baseCoins = 2500000,
		speed = 1200,
		incomeHours = 5,
		trainingHours = 5,
		speedPct = 0.12,
		iconKey = "Speed",
		theme = "Gold",
	},
	{
		day = 7,
		title = "OP Bundle!",
		shortLabel = "OP Bundle!",
		baseCoins = 25000000,
		speed = 3000,
		incomeHours = 8,
		trainingHours = 8,
		speedPct = 0.20,
		hasCrate = true,
		minRarityTier = 6,
		preferHighestBiome = true,
		crateLabel = "OP Bundle (≤Omega)",
		iconKey = "OpChest",
		theme = "Rainbow",
		isOP = true,
	},
} :: { DailyRewardDef }

RewardConfig.AFK_GIFTS = {
	{
		tier = 1,
		timeLabel = "1m",
		requiredSeconds = 60,
		shortLabel = "+$%s",
		baseCoins = 1000,
		speed = 0,
		incomeHours = 1 / 6, -- 10 min pet income
		iconKey = "Cash",
		theme = "Blue",
	},
	{
		tier = 2,
		timeLabel = "3m",
		requiredSeconds = 180,
		shortLabel = "+%s Spd",
		baseCoins = 0,
		speed = 80,
		speedPct = 0.02,
		trainingHours = 0.25,
		iconKey = "Speed",
		theme = "Blue",
	},
	{
		tier = 3,
		timeLabel = "8m",
		requiredSeconds = 480,
		shortLabel = "Biome Crate",
		baseCoins = 0,
		speed = 0,
		hasCrate = true,
		minRarityTier = 1,
		preferHighestBiome = false,
		crateLabel = "Biome Crate (≤Omega)",
		iconKey = "Crate",
		theme = "Blue",
	},
	{
		tier = 4,
		timeLabel = "15m",
		requiredSeconds = 900,
		shortLabel = "+$%s",
		baseCoins = 35000,
		speed = 0,
		incomeHours = 0.5, -- 30 min pet income
		iconKey = "Cash",
		theme = "Blue",
	},
	{
		tier = 5,
		timeLabel = "30m",
		requiredSeconds = 1800,
		shortLabel = "+$%s & %s",
		baseCoins = 120000,
		speed = 400,
		incomeHours = 0.75,
		speedPct = 0.03,
		trainingHours = 0.5,
		iconKey = "Gift",
		theme = "Purple",
	},
	{
		tier = 6,
		timeLabel = "45m",
		requiredSeconds = 2700,
		shortLabel = "Biome Crate",
		baseCoins = 0,
		speed = 0,
		hasCrate = true,
		minRarityTier = 3,
		preferHighestBiome = false,
		crateLabel = "Biome Crate (≤Omega)",
		iconKey = "Crate",
		theme = "Purple",
	},
	{
		tier = 7,
		timeLabel = "1h",
		requiredSeconds = 3600,
		shortLabel = "+$%s & %s",
		baseCoins = 3500000,
		speed = 1500,
		incomeHours = 1.5,
		speedPct = 0.05,
		trainingHours = 1.0,
		iconKey = "Cash",
		theme = "Gold",
	},
	{
		tier = 8,
		timeLabel = "1h 30m",
		requiredSeconds = 5400,
		shortLabel = "Top Crate",
		baseCoins = 0,
		speed = 0,
		hasCrate = true,
		minRarityTier = 4,
		preferHighestBiome = true,
		crateLabel = "Top Biome (≤Omega)",
		iconKey = "Gift",
		theme = "Gold",
	},
	{
		tier = 9,
		timeLabel = "2h",
		requiredSeconds = 7200,
		shortLabel = "2H OP Vault!",
		baseCoins = 50000000,
		speed = 5000,
		incomeHours = 3.0,
		speedPct = 0.08,
		trainingHours = 2.0,
		hasCrate = true,
		minRarityTier = 6,
		preferHighestBiome = true,
		crateLabel = "2H OP Vault!",
		iconKey = "OpChest",
		theme = "Rainbow",
		isOP = true,
	},
} :: { AfkGiftDef }

function RewardConfig.ComputeScaledBundle(entry: any, ctx: RewardScaleContext): (number, number, boolean)
	local rebirthMult = GameConfig.ComputeRebirthCashMultiplier(ctx.rebirths)
	local incomePerSec = math.max(0, tonumber(ctx.incomePerSec) or 0)
	local speedStat = math.max(0, tonumber(ctx.speedStat) or 0)
	local stepGain = math.max(1, tonumber(ctx.stepGainPerPulse) or 2)

	local coins = 0
	if entry.incomeHours and entry.incomeHours > 0 then
		local baseFloor = math.floor((entry.baseCoins or 0) * rebirthMult)
		local scaled = math.floor(incomePerSec * entry.incomeHours * 3600)
		coins = math.max(baseFloor, scaled)
	elseif (entry.baseCoins or 0) > 0 then
		coins = math.floor(entry.baseCoins * rebirthMult)
	end

	local spd = 0
	local hasSpdReward = (entry.speed or 0) > 0 or (entry.speedPct or 0) > 0 or (entry.trainingHours or 0) > 0
	if hasSpdReward then
		local pctGain = if entry.speedPct and entry.speedPct > 0 then math.floor(speedStat * entry.speedPct) else 0
		local trainGain = if entry.trainingHours and entry.trainingHours > 0 then math.floor(stepGain * 3600 * entry.trainingHours) else 0
		spd = math.max(entry.speed or 0, pctGain, trainGain)
	end

	local hasCrate = (entry.hasCrate == true) or (entry.biomeId ~= nil and entry.speciesId ~= nil)
	return coins, spd, hasCrate
end

function RewardConfig.FormatBundleText(entry: any, ctx: RewardScaleContext): string
	local coins, spd, hasCrate = RewardConfig.ComputeScaledBundle(entry, ctx)
	if entry.isOP then
		return entry.crateLabel or entry.shortLabel
	end
	if hasCrate and coins == 0 and spd == 0 then
		return entry.crateLabel or entry.shortLabel
	end
	if coins > 0 and spd > 0 then
		return string.format("+$%s & %s", FormatUtil.Number(coins), FormatUtil.Number(spd))
	elseif coins > 0 then
		return string.format("+$%s", FormatUtil.Number(coins))
	elseif spd > 0 then
		return string.format("+%s Spd", FormatUtil.Number(spd))
	end
	return entry.shortLabel
end

function RewardConfig.RollReachableCrate(effectiveSpeed: number, minRarityTier: number?, preferHighestBiome: boolean?): (string, Types.AnimalRarity, string)
	local maxOmegaTier = GameConfig.GetRarityTier("Omega")
	local reachable: { Types.BiomeDefinition } = {}
	for _, b in ipairs(BiomeConfig) do
		if b.id == "PineWoods" or effectiveSpeed >= b.recommendedSpeed then
			table.insert(reachable, b)
		end
	end
	if #reachable == 0 then
		table.insert(reachable, BiomeConfig[1])
	end

	local chosenBiome: Types.BiomeDefinition
	if preferHighestBiome then
		chosenBiome = reachable[#reachable]
	else
		chosenBiome = reachable[math.random(1, #reachable)]
	end

	local minTier = math.clamp(minRarityTier or 1, 1, maxOmegaTier)
	local eligible: { Types.AnimalSpecies } = {}
	local fallbackUnderOmega: { Types.AnimalSpecies } = {}
	for _, spec in ipairs(AnimalConfig.ALL) do
		if spec.biomeId == chosenBiome.id then
			local rTier = GameConfig.GetRarityTier(spec.rarity)
			if rTier <= maxOmegaTier then
				table.insert(fallbackUnderOmega, spec)
				if rTier >= minTier then
					table.insert(eligible, spec)
				end
			end
		end
	end

	local pool = if #eligible > 0 then eligible else fallbackUnderOmega
	if #pool > 0 then
		local picked = pool[math.random(1, #pool)]
		return chosenBiome.id, picked.rarity, picked.id
	end
	return chosenBiome.id, "Rare" :: Types.AnimalRarity, "TimberLynx"
end

return RewardConfig
