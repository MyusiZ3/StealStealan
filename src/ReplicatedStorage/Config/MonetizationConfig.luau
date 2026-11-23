--!strict
-- MonetizationConfig.luau
-- Centralized Game Pass & Developer Product Registry, Odds Tables, & Dynamic Cash Scaling

local GameConfig = require(script.Parent.GameConfig)

export type DropEntry = {
	rarity: string,
	weight: number,
}

local MonetizationConfig = {
	GAME_PASSES = {
		VIP = {
			id = 0,
			name = "VIP Ranger Pass",
			priceRobux = 299,
			description = "+50% Cash, 1.5x Speed, Golden VIP Tag, Golden Rescue Jeep, & +1 Daily Lucky Cage!",
			perks = {
				"+50% Permanent Cash Income (stacks w/ Rebirth)",
				"1.5x Permanent Treadmill Training Speed",
				"Golden [VIP] Overhead Badge",
				"Armored Golden Jeep Unlocked in Garage",
				"+1 Free Lucky Cage every Daily Reward claim",
			},
		},
		DoubleCash = {
			id = 0,
			name = "2x Cash Income",
			priceRobux = 249,
			description = "Permanently doubles all Cash earned from your Zoo Pen animals!",
		},
		DoubleSpeed = {
			id = 0,
			name = "2x Speed Training",
			priceRobux = 199,
			description = "Permanently doubles Speed gained from Treadmill training.",
		},
		QuadSpeed = {
			id = 0,
			name = "4x Speed + Speed Aura",
			priceRobux = 349,
			description = "Permanently 4x Speed gained from Treadmill training + Speed Aura!",
		},
		HyperSpeed = {
			id = 0,
			name = "16x Speed + Blazing Aura",
			priceRobux = 599,
			description = "Permanently 16x Speed gained from Treadmill training + Blazing Speed Aura!",
		},
		DoublePull = {
			id = 0,
			name = "2x Lasso Pull Power",
			priceRobux = 249,
			description = "Doubles your Lasso Pull Power to extract buried crates twice as fast.",
		},
		DualTowHook = {
			id = 0,
			name = "Dual Tow Hook (+1 Crate)",
			priceRobux = 349,
			description = "Carry up to 2 animal crates at the same time from any biome!",
		},
		PersonalLuck = {
			id = 0,
			name = "2x Personal Luck & Mutation",
			priceRobux = 299,
			description = "Permanently 2x Mutation & Rare Pet Luck on every crate you hatch!",
		},
		AutoUnboxCollect = {
			id = 0,
			name = "Auto-Unbox & Collect",
			priceRobux = 149,
			description = "Automatically collects zoo pen coins and opens finished crates.",
		},
		ExtraZooCapacity = {
			id = 0,
			name = "Extra Pen Capacity (+5 Pets)",
			priceRobux = 199,
			description = "Increases max roaming pen capacity from 20 to 25 and +50 backpack slots.",
		},
		StealthCloak = {
			id = 0,
			name = "Ranger Stealth Cloak",
			priceRobux = 249,
			description = "Cuts Poacher tackle stun & knockback in half with extra escape immunity!",
		},
	},

	DEVELOPER_PRODUCTS = {
		-- Featured Bundles
		StarterPack = {
			id = 0,
			name = "Starter Ranger Pack",
			priceRobux = 99,
			oneTime = true,
			description = "Taser Tether + Mud Buggy + Spark Trail + $100K Cash + 1x Legendary Cage!",
		},
		FantasyPack = {
			id = 0,
			name = "Fantasy Rescue Pack",
			priceRobux = 399,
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
			priceRobux = 39,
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
			priceRobux = 99,
			crateCount = 3,
			previewRarity = "Legendary",
			biomeId = "SavannaCamp",
			mutationMult = 1.5,
			oddsText = "65% Epic • 30% Legendary • 5% Mythic",
			description = "3x Lucky Cages delivered straight to your Backpack (Save 15%)!",
			dropTable = {
				{ rarity = "Epic", weight = 65 },
				{ rarity = "Legendary", weight = 30 },
				{ rarity = "Mythic", weight = 5 },
			},
		},
		UltraLuckyCage1x = {
			id = 0,
			name = "Ultra Lucky Cage (1x)",
			priceRobux = 99,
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
			priceRobux = 249,
			crateCount = 3,
			previewRarity = "Mythic",
			biomeId = "AlpinePeaks",
			mutationMult = 3.0,
			oddsText = "60% Legendary • 32% Mythic • 7% Cosmic • 1% Secret (3x Mut!)",
			description = "3x Ultra Lucky Cages with 3x Mutation chance (Save 16%)!",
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
			priceRobux = 179,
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
			priceRobux = 399,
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
		PrimordialCage3x = {
			id = 0,
			name = "Primordial Singularity Cage (3x)",
			priceRobux = 999,
			crateCount = 3,
			previewRarity = "Primordial",
			biomeId = "VolcanicJungle",
			guaranteedMutation = true,
			oddsText = "55% Cosmic/Secret • 35% Eternal/Divine/Inf • 10% Sing/Primordial (100% Mut!)",
			description = "3x Apex Cages with 100% Guaranteed Mutation (Best Value)!",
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
			priceRobux = 25,
			unboxCount = 1,
			description = "Immediately open 1 pending crate in your sanctuary pen.",
		},
		InstantUnboxAll = {
			id = 0,
			name = "Instant Unbox ALL Crates",
			priceRobux = 79,
			unboxCount = 99,
			description = "Immediately open ALL pending crates currently placed in your pen!",
		},

		-- Timed Personal Potions (15m) & Server Events
		CashPotion15m = {
			id = 0,
			name = "2x Cash Potion (15m)",
			priceRobux = 29,
			cashCostBase = 75000,
			boostKey = "Cash2x",
			durationSeconds = 900,
			description = "Doubles your Zoo Pen Cash income for 15 minutes (stackable)!",
		},
		SpeedPotion15m = {
			id = 0,
			name = "2x Speed Potion (15m)",
			priceRobux = 29,
			cashCostBase = 75000,
			boostKey = "Speed2x",
			durationSeconds = 900,
			description = "Doubles your Treadmill Speed training gain for 15 minutes (stackable)!",
		},
		RainbowPotion15m = {
			id = 0,
			name = "3x Rainbow Mutation Potion (15m)",
			priceRobux = 49,
			boostKey = "RainbowMut",
			durationSeconds = 900,
			description = "Triples rare Mutation chances (Diamond, Void, Rainbow) for 15 minutes!",
		},
		ServerLuckBoost = {
			id = 0,
			name = "10x Server Mutation Luck (15m)",
			priceRobux = 75,
			durationSeconds = 900,
			description = "Boosts Rare/Mythic & Mutation chances by 10x for EVERYONE in the server!",
		},
		CosmicCrateRain = {
			id = 0,
			name = "Summon Cosmic Crate Rain",
			priceRobux = 149,
			description = "Triggers an immediate High-Rarity Crate Rain across all 5 Biomes for the server!",
		},

		-- Dynamic Cash Packs (scale with Rebirth & Pen Level!)
		CoinsSmall = {
			id = 0,
			name = "Pocket of Cash",
			priceRobux = 49,
			baseCoins = 50000,
			bonusTag = "SCALES W/ REBIRTH",
			description = "Quick cash injection scaled to your Rebirth & Pen multiplier.",
		},
		CoinsMedium = {
			id = 0,
			name = "Ranger Crate of Cash",
			priceRobux = 149,
			baseCoins = 500000,
			bonusTag = "+15% BONUS",
			description = "Big cash crate scaled to your Rebirth & Pen multiplier.",
		},
		CoinsLarge = {
			id = 0,
			name = "Sanctuary Vault of Cash",
			priceRobux = 399,
			baseCoins = 5000000,
			bonusTag = "BEST VALUE +40%",
			description = "Massive cash vault scaled to your Rebirth & Pen multiplier!",
		},

		SkipRebirth = {
			id = 0,
			name = "Skip Rebirth (Keep Stats!)",
			priceRobux = 19,
			description = "Instantly Rebirth and keep your Cash, Treadmill & Stats!",
		},
	},

	-- Plug in your published Developer Product / GamePass IDs for direct Robux Trail purchases!
	TRAIL_PRODUCTS = {
		LeafTrail = { id = 0, priceRobux = 19, trailId = "LeafTrail" },
		SparkTrail = { id = 0, priceRobux = 39, trailId = "SparkTrail" },
		HydroTrail = { id = 0, priceRobux = 59, trailId = "HydroTrail" },
		VoltTrail = { id = 0, priceRobux = 89, trailId = "VoltTrail" },
		PlasmaTrail = { id = 0, priceRobux = 129, trailId = "PlasmaTrail" },
		CrimsonTrail = { id = 0, priceRobux = 179, trailId = "CrimsonTrail" },
		FrostTrail = { id = 0, priceRobux = 229, trailId = "FrostTrail" },
		StarlightTrail = { id = 0, priceRobux = 270, trailId = "StarlightTrail" },
		RainbowTrail = { id = 0, priceRobux = 399, trailId = "RainbowTrail" },
	},
}

function MonetizationConfig.ComputeCashPackAmount(baseCoins: number, rebirths: number?, penUpgradeLevel: number?): number
	local rebMult = 1 + math.max(0, tonumber(rebirths) or 0) * GameConfig.ECONOMY.REBIRTH_INCOME_BONUS
	local penMult = 1 + math.max(0, (tonumber(penUpgradeLevel) or 1) - 1) * GameConfig.PEN.INCOME_BONUS_PER_LEVEL
	return math.floor(baseCoins * rebMult * penMult)
end

function MonetizationConfig.ComputeCashPotionCost(baseCost: number, rebirths: number?): number
	local reb = math.max(0, tonumber(rebirths) or 0)
	local mult = 1 + reb * GameConfig.ECONOMY.REBIRTH_INCOME_BONUS
	return math.floor(baseCost * mult)
end

return MonetizationConfig
