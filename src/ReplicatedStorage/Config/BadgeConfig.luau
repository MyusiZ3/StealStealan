--!strict
-- BadgeConfig.luau
-- Registry of all 12 Wild Rescue achievement badges.
-- Paste your real Roblox Badge IDs from Creator Hub (Creations -> Engagement -> Badges) into `badgeId`.
-- While `badgeId == 0`, progress & unlocks are still saved in player DataStore and auto-awarded once IDs are filled in.

export type BadgeDefinition = {
	key: string,
	name: string,
	description: string,
	badgeId: number,
	target: number?,
}

local BadgeConfig = {}

BadgeConfig.LIST = {
	{
		key = "WelcomeToTheWild",
		name = "Welcome to the Wild!",
		description = "Pertama kali bermain Wild Rescue.",
		badgeId = 3798927424341353,
		target = 1,
	},
	{
		key = "FirstRescue",
		name = "First Rescue",
		description = "Berhasil menyelamatkan pet pertama ke Safe Zone.",
		badgeId = 4106798885075156,
		target = 1,
	},
	{
		key = "EscapeArtist",
		name = "Escape Artist",
		description = "Berhasil kabur dari kejaran penjaga ke Safe Zone.",
		badgeId = 1711205453134395,
		target = 1,
	},
	{
		key = "LuckyDiscovery",
		name = "Lucky Discovery",
		description = "Membuka crate pet pertama di kandang.",
		badgeId = 3176679438252547,
		target = 1,
	},
	{
		key = "MythicHunter",
		name = "Mythic Hunter",
		description = "Mendapatkan pet rarity Mythic.",
		badgeId = 1551994702113087,
		target = 1,
	},
	{
		key = "PrimordialLegend",
		name = "Primordial Legend",
		description = "Mendapatkan pet rarity Primordial.",
		badgeId = 0,
		target = 1,
	},
	{
		key = "SanctuaryBuilder",
		name = "Sanctuary Builder",
		description = "Melakukan upgrade cage/pen pertama.",
		badgeId = 0,
		target = 1,
	},
	{
		key = "PowerTrainer",
		name = "Power Trainer",
		description = "Melakukan upgrade treadmill pertama.",
		badgeId = 0,
		target = 1,
	},
	{
		key = "WildRider",
		name = "Wild Rider",
		description = "Mengendarai pet untuk pertama kalinya.",
		badgeId = 0,
		target = 1,
	},
	{
		key = "BornAgain",
		name = "Born Again",
		description = "Menyelesaikan Rebirth pertama.",
		badgeId = 0,
		target = 1,
	},
	{
		key = "BloodMoonSurvivor",
		name = "Blood Moon Survivor",
		description = "Bertahan hingga event Blood Moon selesai.",
		badgeId = 0,
		target = 1,
	},
	{
		key = "MasterRescuer",
		name = "Master Rescuer",
		description = "Menyelamatkan 100 pet ke Safe Zone.",
		badgeId = 0,
		target = 100,
	},
} :: { BadgeDefinition }

BadgeConfig.BY_KEY = {} :: { [string]: BadgeDefinition }
for _, def in ipairs(BadgeConfig.LIST) do
	BadgeConfig.BY_KEY[def.key] = def
end

return BadgeConfig
