--!strict
-- MissionConfig.luau
-- Daily Ranger Missions (UTC 24h reset) & Permanent Milestone Missions

export type MissionDef = {
	id: string,
	kind: "Daily" | "Milestone",
	statKey: "rescue" | "treadmill" | "hatch" | "fuse",
	title: string,
	description: string,
	goal: number,
	rewardType: "LuckyCage" | "UltraLuckyCage" | "MythicCage" | "CashPotion15m" | "SpeedPotion15m" | "RainbowPotion15m",
	rewardCount: number,
	bonusBaseCoins: number?,
	bonusBaseSpeed: number?,
	rewardLabel: string,
	icon: string,
}

local MissionConfig = {
	AUTO_SELL_ALLOWED_RARITIES = {
		"Common",
		"Uncommon",
		"Rare",
		"Epic",
		"Legendary",
	},

	ALL = {
		-- DAILY MISSIONS (Reset automatically every UTC day)
		{
			id = "daily_rescue_5",
			kind = "Daily",
			statKey = "rescue",
			title = "Wild Crate Runner",
			description = "Rescue 5 wild animal crates from any biome.",
			goal = 5,
			rewardType = "LuckyCage",
			rewardCount = 1,
			bonusBaseCoins = 30000,
			rewardLabel = "1x Lucky Cage + Scaled Cash",
			icon = "rbxassetid://99169106570041",
		},
		{
			id = "daily_treadmill_120",
			kind = "Daily",
			statKey = "treadmill",
			title = "Cardio Sprinter",
			description = "Complete 120 training steps on your Treadmill.",
			goal = 120,
			rewardType = "SpeedPotion15m",
			rewardCount = 1,
			bonusBaseSpeed = 400,
			rewardLabel = "2x Speed Potion (15m) + Speed",
			icon = "rbxassetid://128497466170204",
		},
		{
			id = "daily_hatch_4",
			kind = "Daily",
			statKey = "hatch",
			title = "Sanctuary Hatcher",
			description = "Open 4 crates inside your Sanctuary Pen.",
			goal = 4,
			rewardType = "CashPotion15m",
			rewardCount = 1,
			bonusBaseCoins = 45000,
			rewardLabel = "2x Cash Potion (15m) + Cash",
			icon = "rbxassetid://105637248758271",
		},
		{
			id = "daily_fuse_1",
			kind = "Daily",
			statKey = "fuse",
			title = "Fusion Scientist",
			description = "Fuse or Cross-Fuse pets 1 time at the Fuse Machine.",
			goal = 1,
			rewardType = "UltraLuckyCage",
			rewardCount = 1,
			rewardLabel = "1x Ultra Lucky Cage (3x Mut!)",
			icon = "rbxassetid://70939742912427",
		},

		-- MILESTONE MISSIONS (Permanent one-time progression rewards)
		{
			id = "mile_rescue_25",
			kind = "Milestone",
			statKey = "rescue",
			title = "Veteran Rescuer",
			description = "Rescue 25 wild animal crates across all biomes.",
			goal = 25,
			rewardType = "LuckyCage",
			rewardCount = 3,
			bonusBaseCoins = 180000,
			rewardLabel = "3x Lucky Cages + Scaled Cash",
			icon = "rbxassetid://139625974528133",
		},
		{
			id = "mile_hatch_20",
			kind = "Milestone",
			statKey = "hatch",
			title = "Zoo Master",
			description = "Hatch 20 total animals in your Sanctuary Pen.",
			goal = 20,
			rewardType = "RainbowPotion15m",
			rewardCount = 1,
			bonusBaseCoins = 250000,
			rewardLabel = "3x Rainbow Potion (15m) + Cash",
			icon = "rbxassetid://105582749718875",
		},
		{
			id = "mile_treadmill_600",
			kind = "Milestone",
			statKey = "treadmill",
			title = "Marathon Ranger",
			description = "Complete 600 training steps on your Treadmill.",
			goal = 600,
			rewardType = "UltraLuckyCage",
			rewardCount = 2,
			bonusBaseSpeed = 3000,
			rewardLabel = "2x Ultra Lucky Cages + Speed",
			icon = "rbxassetid://128497466170204",
		},
		{
			id = "mile_fuse_5",
			kind = "Milestone",
			statKey = "fuse",
			title = "Apex Synthesizer",
			description = "Complete 5 pet fusions at the Fuse Machine.",
			goal = 5,
			rewardType = "MythicCage",
			rewardCount = 1,
			rewardLabel = "1x Mythic Sovereign Cage!",
			icon = "rbxassetid://72434114594400",
		},
	} :: { MissionDef },
}

local byId: { [string]: MissionDef } = {}
for _, def in ipairs(MissionConfig.ALL) do
	byId[def.id] = def
end

function MissionConfig.GetById(id: string): MissionDef?
	return byId[id]
end

function MissionConfig.GetCurrentDayKey(unixNow: number?): number
	return math.floor((unixNow or os.time()) / 86400)
end

function MissionConfig.IsAutoSellAllowedRarity(rarity: string): boolean
	for _, r in ipairs(MissionConfig.AUTO_SELL_ALLOWED_RARITIES) do
		if r == rarity then
			return true
		end
	end
	return false
end

return MissionConfig
