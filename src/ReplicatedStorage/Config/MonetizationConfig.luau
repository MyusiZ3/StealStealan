--!strict
-- MonetizationConfig.luau
-- Centralized Game Pass, Shared Price-Tier Developer Products, Progressive Treadmill Speed Ladder, & % Boost Packs

local GameConfig = require(script.Parent.GameConfig)

export type DropEntry = {
	rarity: string,
	weight: number,
}

export type SpeedLadderTierDef = {
	tier: number,
	key: string,
	multiplier: number,
	name: string,
	priceRobux: number,
	priceTier: string,
	subtitle: string,
	topColor: Color3,
	botColor: Color3,
}

local MonetizationConfig = {
	-- =========================================================================
	-- SHARED PRICE-TIER DEVELOPER PRODUCTS (Create ONLY these 8 Dev Products!)
	-- Any item below with id = 0 automatically routes through its matching priceTier.
	-- =========================================================================
	PRICE_TIER_PRODUCTS = {
		Tier_2 = { id = 3735186853, priceRobux = 2, fallbackKey = "SpeedTier1" },
		Tier_6 = { id = 3735187661, priceRobux = 6, fallbackKey = "SpeedTier2" },
		Tier_9 = { id = 3735187700, priceRobux = 9, fallbackKey = "SpeedTier3" },
		Tier_22 = { id = 3735187770, priceRobux = 22, fallbackKey = "CashPotion15m" },
		Tier_45 = { id = 3735187813, priceRobux = 45, fallbackKey = "CashPct20" },
		Tier_79 = { id = 3735187862, priceRobux = 79, fallbackKey = "CashPct40" },
		Tier_149 = { id = 3735187912, priceRobux = 149, fallbackKey = "CashPct100" },
		Tier_299 = { id = 3735187970, priceRobux = 299, fallbackKey = "CashPct225" },
	},

	-- =========================================================================
	-- PROGRESSIVE TREADMILL SPEED MULTIPLIER LADDER (Auto-escalates 2x -> 32x)
	-- Saved permanently in profile.speedLadderTier (replace-style, max 32x!)
	-- =========================================================================
	SPEED_LADDER = {
		{
			tier = 1,
			key = "SpeedTier1",
			multiplier = 2,
			name = "2x Speed",
			priceRobux = 2,
			priceTier = "Tier_2",
			subtitle = "+ Speed Aura",
			topColor = Color3.fromRGB(78, 244, 255),
			botColor = Color3.fromRGB(14, 162, 232),
		},
		{
			tier = 2,
			key = "SpeedTier2",
			multiplier = 4,
			name = "4x Speed",
			priceRobux = 6,
			priceTier = "Tier_6",
			subtitle = "+ Surge Aura",
			topColor = Color3.fromRGB(92, 214, 255),
			botColor = Color3.fromRGB(36, 114, 238),
		},
		{
			tier = 3,
			key = "SpeedTier3",
			multiplier = 6,
			name = "6x Speed",
			priceRobux = 9,
			priceTier = "Tier_9",
			subtitle = "+ Volt Aura",
			topColor = Color3.fromRGB(168, 122, 255),
			botColor = Color3.fromRGB(88, 48, 218),
		},
		{
			tier = 4,
			key = "SpeedTier4",
			multiplier = 12,
			name = "12x Speed",
			priceRobux = 22,
			priceTier = "Tier_22",
			subtitle = "+ Plasma Aura",
			topColor = Color3.fromRGB(238, 86, 255),
			botColor = Color3.fromRGB(132, 32, 214),
		},
		{
			tier = 5,
			key = "SpeedTier5",
			multiplier = 20,
			name = "20x Speed",
			priceRobux = 45,
			priceTier = "Tier_45",
			subtitle = "+ Solar Aura",
			topColor = Color3.fromRGB(255, 188, 48),
			botColor = Color3.fromRGB(228, 86, 24),
		},
		{
			tier = 6,
			key = "SpeedTier6",
			multiplier = 32,
			name = "32x Speed",
			priceRobux = 79,
			priceTier = "Tier_79",
			subtitle = "+ Blazing MAX Aura!",
			topColor = Color3.fromRGB(255, 76, 128),
			botColor = Color3.fromRGB(178, 24, 68),
		},
	} :: { SpeedLadderTierDef },

	-- =========================================================================
	-- CORE PERMANENT GAME PASSES (Displayed in Roblox Store tab & Shop Passes)
	-- =========================================================================
	GAME_PASSES = {
		VIP = {
			id = 2096935138,
			name = "VIP Ranger Pass",
			priceRobux = 299,
			description = "+50% Cash, 1.5x Speed, Golden VIP Tag, Golden Rescue Jeep, & +1 Daily Lucky Cage!",
			perks = {
				"+50% Permanent Cash Income (stacks w/ Rebirth)",
				"1.5x Permanent Treadmill Training Speed",
				"Golden [👑 VIP RANGER] Animated Title & Chat Tag",
				"Armored Golden Jeep Unlocked in Garage",
				"+1 Free Lucky Cage every Daily Reward claim",
			},
		},
		DoubleCash = {
			id = 2092579352,
			name = "2x Cash Income",
			priceRobux = 249,
			description = "Permanently doubles all Cash earned from your Zoo Pen animals!",
		},
		DoublePull = {
			id = 2093887165,
			name = "2x Lasso Pull Power",
			priceRobux = 249,
			description = "Doubles your Lasso Pull Power to extract buried crates twice as fast.",
		},
		DualTowHook = {
			id = 2092369148,
			name = "Dual Tow Hook (+1 Crate)",
			priceRobux = 349,
			description = "Carry up to 2 animal crates at the same time from any biome!",
		},
		PersonalLuck = {
			id = 2094175246,
			name = "2x Personal Luck & Mutation",
			priceRobux = 299,
			description = "Permanently 2x Mutation & Rare Pet Luck on every crate you hatch!",
		},
		AutoUnboxCollect = {
			id = 2094103221,
			name = "Auto-Unbox & Collect",
			priceRobux = 149,
			description = "Automatically collects zoo pen coins and opens finished crates.",
		},
		ExtraZooCapacity = {
			id = 2092975215,
			name = "Extra Pen Capacity (+5 Pets)",
			priceRobux = 199,
			description = "Increases max roaming pen capacity from 20 to 25 and +50 backpack slots.",
		},
		StealthCloak = {
			id = 2092741240,
			name = "Ranger Stealth Cloak",
			priceRobux = 249,
			description = "Cuts Poacher tackle stun & knockback in half with extra escape immunity!",
		},
		-- Legacy pass IDs kept for backwards compatibility if previously purchased
		DoubleSpeed = {
			id = 0,
			name = "2x Speed Training (Legacy)",
			priceRobux = 199,
			description = "Legacy permanent 2x Treadmill Speed pass.",
		},
		QuadSpeed = {
			id = 0,
			name = "4x Speed + Speed Aura (Legacy)",
			priceRobux = 349,
			description = "Legacy permanent 4x Treadmill Speed pass.",
		},
		HyperSpeed = {
			id = 0,
			name = "16x Speed + Blazing Aura (Legacy)",
			priceRobux = 599,
			description = "Legacy permanent 16x Treadmill Speed pass.",
		},
	},

	-- =========================================================================
	-- DEVELOPER PRODUCTS (All aligned to the 8 Shared Price Tiers above!)
	-- Leave id = 0 to share PRICE_TIER_PRODUCTS[priceTier].id automatically!
	-- =========================================================================
	DEVELOPER_PRODUCTS = {
		-- Treadmill Speed Multiplier Ladder (2x -> 4x -> 6x -> 12x -> 20x -> 32x)
		SpeedTier1 = { id = 0, name = "2x Speed Training", priceRobux = 2, priceTier = "Tier_2", speedLadderTier = 1, description = "Permanently upgrade Treadmill Speed Multiplier to 2x!" },
		SpeedTier2 = { id = 0, name = "4x Speed Training", priceRobux = 6, priceTier = "Tier_6", speedLadderTier = 2, description = "Permanently upgrade Treadmill Speed Multiplier to 4x!" },
		SpeedTier3 = { id = 0, name = "6x Speed Training", priceRobux = 9, priceTier = "Tier_9", speedLadderTier = 3, description = "Permanently upgrade Treadmill Speed Multiplier to 6x!" },
		SpeedTier4 = { id = 0, name = "12x Speed Training", priceRobux = 22, priceTier = "Tier_22", speedLadderTier = 4, description = "Permanently upgrade Treadmill Speed Multiplier to 12x!" },
		SpeedTier5 = { id = 0, name = "20x Speed Training", priceRobux = 45, priceTier = "Tier_45", speedLadderTier = 5, description = "Permanently upgrade Treadmill Speed Multiplier to 20x!" },
		SpeedTier6 = { id = 0, name = "32x MAX Speed Training", priceRobux = 79, priceTier = "Tier_79", speedLadderTier = 6, description = "Permanently max out Treadmill Speed Multiplier at 32x!" },

		-- Instant % Total Cash Now (Balanced curve: +20% 45R$, +40% 79R$, +100% 149R$, +225% 299R$)
		CashPct20 = {
			id = 0,
			name = "+20% Total Cash",
			priceRobux = 45,
			priceTier = "Tier_45",
			cashPercent = 0.20,
			minBaseCoins = 50000,
			bonusTag = "+20% CASH NOW",
			description = "Instantly adds +20% of your current Cash (with generous starter minimum)!",
		},
		CashPct40 = {
			id = 0,
			name = "+40% Total Cash",
			priceRobux = 79,
			priceTier = "Tier_79",
			cashPercent = 0.40,
			minBaseCoins = 200000,
			bonusTag = "+40% CASH NOW",
			description = "Instantly adds +40% of your current Cash!",
		},
		CashPct100 = {
			id = 0,
			name = "+100% Total Cash",
			priceRobux = 149,
			priceTier = "Tier_149",
			cashPercent = 1.00,
			minBaseCoins = 800000,
			bonusTag = "DOUBLE YOUR CASH!",
			description = "Instantly DOUBLES (+100%) your current Total Cash!",
		},
		CashPct225 = {
			id = 0,
			name = "+225% Total Cash",
			priceRobux = 299,
			priceTier = "Tier_299",
			cashPercent = 2.25,
			minBaseCoins = 3000000,
			bonusTag = "BEST VALUE • +225%",
			description = "Instantly adds +225% of your current Total Cash!",
		},

		-- Instant % Total Speed Now (Balanced curve: +20% 45R$, +40% 79R$, +100% 149R$, +225% 299R$)
		SpeedPct20 = {
			id = 0,
			name = "+20% Total Speed",
			priceRobux = 45,
			priceTier = "Tier_45",
			speedPercent = 0.20,
			minBaseSpeed = 1500,
			bonusTag = "+20% SPEED NOW",
			description = "Instantly adds +20% of your current Speed stat!",
		},
		SpeedPct40 = {
			id = 0,
			name = "+40% Total Speed",
			priceRobux = 79,
			priceTier = "Tier_79",
			speedPercent = 0.40,
			minBaseSpeed = 8000,
			bonusTag = "+40% SPEED NOW",
			description = "Instantly adds +40% of your current Speed stat!",
		},
		SpeedPct100 = {
			id = 0,
			name = "+100% Total Speed",
			priceRobux = 149,
			priceTier = "Tier_149",
			speedPercent = 1.00,
			minBaseSpeed = 35000,
			bonusTag = "DOUBLE YOUR SPEED!",
			description = "Instantly DOUBLES (+100%) your current Total Speed!",
		},
		SpeedPct225 = {
			id = 0,
			name = "+225% Total Speed",
			priceRobux = 299,
			priceTier = "Tier_299",
			speedPercent = 2.25,
			minBaseSpeed = 150000,
			bonusTag = "BEST VALUE • +225%",
			description = "Instantly adds +225% of your current Total Speed!",
		},

		-- Featured Bundles
		StarterPack = {
			id = 0,
			name = "Starter Ranger Pack",
			priceRobux = 79,
			priceTier = "Tier_79",
			oneTime = true,
			description = "Taser Tether + Mud Buggy + Spark Trail + $100K Cash + 1x Legendary Cage!",
		},
		FantasyPack = {
			id = 0,
			name = "Fantasy Rescue Pack",
			priceRobux = 299,
			priceTier = "Tier_299",
			description = "3x Mythic+ Fantasy Cages + Starlight Trail + $2.5M Scaled Cash!",
			crateCount = 3,
			biomeId = "VolcanicJungle",
			mutationMult = 3.0,
			baseCoins = 2500000,
			trailId = "StarlightTrail",
			oddsText = "60% Mythic • 25% Cosmic • 10% Secret • 5% Primordial",
			dropTable = {
				{ rarity = "Mythic", weight = 60 },
				{ rarity = "Cosmic", weight = 25 },
				{ rarity = "Secret", weight = 10 },
				{ rarity = "Primordial", weight = 5 },
			},
		},

		-- Exclusive Buyable Cages (Transparent Odds)
		LuckyCage1x = {
			id = 0,
			name = "Lucky Cage (1x)",
			priceRobux = 45,
			priceTier = "Tier_45",
			crateCount = 1,
			previewRarity = "Legendary",
			biomeId = "SavannaCamp",
			mutationMult = 1.5,
			oddsText = "65% Epic • 30% Legendary • 5% Mythic",
			description = "Instant Lucky Cage delivered straight to your Backpack!",
			dropTable = {
				{ rarity = "Epic", weight = 65 },
				{ rarity = "Legendary", weight = 30 },
				{ rarity = "Mythic", weight = 5 },
			},
		},
		LuckyCage3x = {
			id = 0,
			name = "Lucky Cage (3x Bundle)",
			priceRobux = 79,
			priceTier = "Tier_79",
			crateCount = 3,
			previewRarity = "Legendary",
			biomeId = "SavannaCamp",
			mutationMult = 1.5,
			oddsText = "65% Epic • 30% Legendary • 5% Mythic",
			description = "3x Lucky Cages delivered straight to your Backpack (Save 40%)!",
			dropTable = {
				{ rarity = "Epic", weight = 65 },
				{ rarity = "Legendary", weight = 30 },
				{ rarity = "Mythic", weight = 5 },
			},
		},
		UltraLuckyCage1x = {
			id = 0,
			name = "Ultra Lucky Cage (1x)",
			priceRobux = 79,
			priceTier = "Tier_79",
			crateCount = 1,
			previewRarity = "Mythic",
			biomeId = "AlpinePeaks",
			mutationMult = 3.0,
			oddsText = "60% Legendary • 32% Mythic • 7% Cosmic • 1% Secret (3x Mut!)",
			description = "High-tier Ultra Lucky Cage with 3x Mutation chance!",
			dropTable = {
				{ rarity = "Legendary", weight = 60 },
				{ rarity = "Mythic", weight = 32 },
				{ rarity = "Cosmic", weight = 7 },
				{ rarity = "Secret", weight = 1 },
			},
		},
		UltraLuckyCage3x = {
			id = 0,
			name = "Ultra Lucky Cage (3x Bundle)",
			priceRobux = 149,
			priceTier = "Tier_149",
			crateCount = 3,
			previewRarity = "Mythic",
			biomeId = "AlpinePeaks",
			mutationMult = 3.0,
			oddsText = "60% Legendary • 32% Mythic • 7% Cosmic • 1% Secret (3x Mut!)",
			description = "3x Ultra Lucky Cages with 3x Mutation chance (Save 37%)!",
			dropTable = {
				{ rarity = "Legendary", weight = 60 },
				{ rarity = "Mythic", weight = 32 },
				{ rarity = "Cosmic", weight = 7 },
				{ rarity = "Secret", weight = 1 },
			},
		},
		MythicCage1x = {
			id = 0,
			name = "Mythic Sovereign Cage",
			priceRobux = 149,
			priceTier = "Tier_149",
			crateCount = 1,
			previewRarity = "Cosmic",
			biomeId = "VolcanicJungle",
			mutationMult = 4.0,
			oddsText = "70% Mythic • 22% Cosmic • 7% Secret • 1% Divine",
			description = "Guaranteed Mythic or higher Sovereign Cage!",
			dropTable = {
				{ rarity = "Mythic", weight = 70 },
				{ rarity = "Cosmic", weight = 22 },
				{ rarity = "Secret", weight = 7 },
				{ rarity = "Divine", weight = 1 },
			},
		},
		PrimordialCage1x = {
			id = 0,
			name = "Primordial Singularity Cage (1x)",
			priceRobux = 299,
			priceTier = "Tier_299",
			crateCount = 1,
			previewRarity = "Primordial",
			biomeId = "VolcanicJungle",
			guaranteedMutation = true,
			oddsText = "55% Cosmic/Secret • 35% Eternal/Divine/Inf • 10% Sing/Primordial (100% Mut!)",
			description = "100% Guaranteed Mutation + Apex Cosmic-to-Primordial odds!",
			dropTable = {
				{ rarity = "Cosmic", weight = 30 },
				{ rarity = "Secret", weight = 25 },
				{ rarity = "Eternal", weight = 14 },
				{ rarity = "Divine", weight = 12 },
				{ rarity = "Infinity", weight = 9 },
				{ rarity = "Singularity", weight = 6 },
				{ rarity = "Primordial", weight = 4 },
			},
		},

		-- Instant Unbox
		InstantUnbox = {
			id = 0,
			name = "Instant Unbox (1 Crate)",
			priceRobux = 22,
			priceTier = "Tier_22",
			unboxCount = 1,
			description = "Immediately open 1 pending crate in your sanctuary pen.",
		},
		InstantUnboxAll = {
			id = 0,
			name = "Instant Unbox ALL Crates",
			priceRobux = 79,
			priceTier = "Tier_79",
			unboxCount = 99,
			description = "Immediately open ALL pending crates currently placed in your pen!",
		},

		-- Timed Personal Potions (15m) & Server Events
		CashPotion15m = {
			id = 0,
			name = "2x Cash Potion (15m)",
			priceRobux = 22,
			priceTier = "Tier_22",
			cashCostBase = 75000,
			boostKey = "Cash2x",
			durationSeconds = 900,
			description = "Doubles your Zoo Pen Cash income for 15 minutes (stackable)!",
		},
		SpeedPotion15m = {
			id = 0,
			name = "2x Speed Potion (15m)",
			priceRobux = 22,
			priceTier = "Tier_22",
			cashCostBase = 75000,
			boostKey = "Speed2x",
			durationSeconds = 900,
			description = "Doubles your Treadmill Speed training gain for 15 minutes (stackable)!",
		},
		RainbowPotion15m = {
			id = 0,
			name = "3x Rainbow Mutation Potion (15m)",
			priceRobux = 45,
			priceTier = "Tier_45",
			boostKey = "RainbowMut",
			durationSeconds = 900,
			description = "Triples rare Mutation chances (Diamond, Void, Rainbow) for 15 minutes!",
		},
		ServerLuckBoost = {
			id = 0,
			name = "10x Server Mutation Luck (15m)",
			priceRobux = 79,
			priceTier = "Tier_79",
			durationSeconds = 900,
			description = "Boosts Rare/Mythic & Mutation chances by 10x for EVERYONE in the server!",
		},
		CosmicCrateRain = {
			id = 0,
			name = "Summon Cosmic Crate Rain",
			priceRobux = 149,
			priceTier = "Tier_149",
			description = "Triggers an immediate High-Rarity Crate Rain across all 5 Biomes for the server!",
		},

		-- Legacy fixed-base Cash packs (still supported if dedicated IDs are configured)
		CoinsSmall = { id = 0, name = "Pocket of Cash", priceRobux = 45, priceTier = "Tier_45", baseCoins = 50000 },
		CoinsMedium = { id = 0, name = "Ranger Crate of Cash", priceRobux = 149, priceTier = "Tier_149", baseCoins = 500000 },
		CoinsLarge = { id = 0, name = "Sanctuary Vault of Cash", priceRobux = 299, priceTier = "Tier_299", baseCoins = 5000000 },

		SkipRebirth = {
			id = 0,
			name = "Skip Rebirth (Bypass Req!)",
			priceRobux = 22,
			priceTier = "Tier_22",
			description = "Instantly Rebirth bypassing Speed & Cash requirements (still resets Cash & Treadmill Lv.1)!",
		},
		DoubleOfflineCash = {
			id = 3735458917,
			name = "2x Offline AFK Cash",
			priceRobux = 12,
			description = "Doubles your accumulated Offline AFK Cash (up to 24h max cap)!",
		},
	},

	-- Plug in your published Developer Product / GamePass IDs for direct Robux Trail purchases!
	-- Or leave id = 0 to reuse the matching Shared Price Tier automatically!
	TRAIL_PRODUCTS = {
		LeafTrail = { id = 0, priceRobux = 22, priceTier = "Tier_22", trailId = "LeafTrail" },
		SparkTrail = { id = 0, priceRobux = 45, priceTier = "Tier_45", trailId = "SparkTrail" },
		HydroTrail = { id = 0, priceRobux = 45, priceTier = "Tier_45", trailId = "HydroTrail" },
		VoltTrail = { id = 0, priceRobux = 79, priceTier = "Tier_79", trailId = "VoltTrail" },
		PlasmaTrail = { id = 0, priceRobux = 149, priceTier = "Tier_149", trailId = "PlasmaTrail" },
		CrimsonTrail = { id = 0, priceRobux = 149, priceTier = "Tier_149", trailId = "CrimsonTrail" },
		FrostTrail = { id = 0, priceRobux = 299, priceTier = "Tier_299", trailId = "FrostTrail" },
		StarlightTrail = { id = 0, priceRobux = 299, priceTier = "Tier_299", trailId = "StarlightTrail" },
		RainbowTrail = { id = 0, priceRobux = 299, priceTier = "Tier_299", trailId = "RainbowTrail" },
	},
}

function MonetizationConfig.GetSpeedLadderMultiplier(tier: number?): number
	local t = math.clamp(math.floor(tonumber(tier) or 0), 0, #MonetizationConfig.SPEED_LADDER)
	if t <= 0 then
		return 1
	end
	return MonetizationConfig.SPEED_LADDER[t].multiplier
end

function MonetizationConfig.ResolveProductId(prodKey: string): number
	local def = (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[prodKey]
		or (MonetizationConfig.TRAIL_PRODUCTS :: any)[prodKey]
	if not def then
		return 0
	end
	if type(def.id) == "number" and def.id ~= 0 then
		return def.id
	end
	if type(def.priceTier) == "string" then
		local tierDef = (MonetizationConfig.PRICE_TIER_PRODUCTS :: any)[def.priceTier]
		if tierDef and type(tierDef.id) == "number" and tierDef.id ~= 0 then
			return tierDef.id
		end
	end
	return 0
end

function MonetizationConfig.ComputeCashPackAmount(baseCoins: number, rebirths: number?, penUpgradeLevel: number?): number
	local rebMult = GameConfig.ComputeRebirthCashMultiplier(rebirths)
	local penMult = 1 + math.max(0, (tonumber(penUpgradeLevel) or 1) - 1) * GameConfig.PEN.INCOME_BONUS_PER_LEVEL
	return math.floor(baseCoins * rebMult * penMult)
end

function MonetizationConfig.ComputePctCashGain(
	currentCoins: number?,
	pct: number,
	minBaseCoins: number,
	rebirths: number?,
	penUpgradeLevel: number?
): number
	local cur = math.max(0, tonumber(currentCoins) or 0)
	local pctGain = math.floor(cur * pct)
	local floorGain = MonetizationConfig.ComputeCashPackAmount(minBaseCoins, rebirths, penUpgradeLevel)
	return math.max(pctGain, floorGain)
end

function MonetizationConfig.ComputePctSpeedGain(
	currentSpeed: number?,
	pct: number,
	minBaseSpeed: number,
	rebirths: number?
): number
	local cur = math.max(0, tonumber(currentSpeed) or 0)
	local pctGain = math.floor(cur * pct)
	local rebMult = 1 + math.max(0, tonumber(rebirths) or 0) * 1.5
	local floorGain = math.floor(minBaseSpeed * rebMult)
	return math.max(pctGain, floorGain)
end

function MonetizationConfig.ComputeCashPotionCost(baseCost: number, rebirths: number?, incomePerSec: number?): number
	local inc = math.max(0, tonumber(incomePerSec) or 0)
	if inc > 0 then
		return math.max(1000, math.floor(inc * 7200))
	end
	local mult = GameConfig.ComputeRebirthCashMultiplier(rebirths)
	return math.floor(baseCost * mult)
end

return MonetizationConfig
