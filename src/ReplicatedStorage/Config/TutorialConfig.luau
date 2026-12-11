--!strict
-- TutorialConfig.luau
-- 6-step New Player Onboarding definitions for Wild Rescue: Rescue & Ride it !!
-- Uses real uploaded game icons (LassoConfig / RewardConfig) and verified GameConfig numbers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LassoConfig = require(ReplicatedStorage.Config.LassoConfig)
local RewardConfig = require(ReplicatedStorage.Config.RewardConfig)

export type TutorialStepDef = {
	step: number,
	key: string,
	title: string,
	subtitle: string,
	altSubtitle: string?,
	iconAsset: string,
	targetKind: "PineCrate" | "SafeZone" | "PenPaddock" | "CashPad" | "Treadmill" | "LassoShop",
}

local TutorialConfig = {}

TutorialConfig.TOTAL_STEPS = 6
TutorialConfig.FORCE_TEST_MODE = false
TutorialConfig.COMPLETION_BONUS_COINS = 500
TutorialConfig.TREADMILL_LV2_COST = 400
TutorialConfig.VINE_LASSO_ID = "IronRopeLasso"
TutorialConfig.VINE_LASSO_COST = 2500

-- Locked anti-slop palette: 2 core neutrals + 1 deliberate Ranger Gold accent (+ Emerald only on completion flash)
TutorialConfig.PALETTE = {
	strokeDark = Color3.fromRGB(12, 14, 22),
	chipBg = Color3.fromRGB(34, 42, 64),
	btnBg = Color3.fromRGB(43, 51, 72),
	btnHover = Color3.fromRGB(58, 68, 94),
	textMain = Color3.fromRGB(255, 255, 255),
	textSub = Color3.fromRGB(232, 244, 255),
	titleGradTop = Color3.fromRGB(255, 253, 245),
	titleGradBot = Color3.fromRGB(255, 224, 130),
	accentGold = Color3.fromRGB(255, 214, 72),
	accentDone = Color3.fromRGB(84, 245, 148),
	arrowCore = Color3.fromRGB(38, 226, 255),
	chevronFrame = Color3.fromRGB(16, 24, 42),
}

local ropeIcon = (LassoConfig[1] and LassoConfig[1].iconAsset) or RewardConfig.ICONS.Crate
local vineIcon = (LassoConfig[2] and LassoConfig[2].iconAsset) or ropeIcon

TutorialConfig.STEPS = {
	{
		step = 1,
		key = "RescueFirstCrate",
		title = "Rescue Your First Crate",
		subtitle = "Walk up to a crate in Pine Woods, press [E], and tap fast to pull it out.",
		altSubtitle = "Waiting for a new crate to spawn in Pine Woods...",
		iconAsset = ropeIcon,
		targetKind = "PineCrate",
	},
	{
		step = 2,
		key = "ReturnSafeZone",
		title = "Bring It Back to Safe Zone",
		subtitle = "Run back through the Sanctuary Gate before the poachers catch you.",
		altSubtitle = nil,
		iconAsset = RewardConfig.ICONS.Crate,
		targetKind = "SafeZone",
	},
	{
		step = 3,
		key = "PlaceAndHatch",
		title = "Place & Hatch in Your Pen",
		subtitle = "Select the crate on your hotbar, click your Pen floor, then press [E] to open.",
		altSubtitle = "Walk up to your placed crate in the Pen and press [E] to open it.",
		iconAsset = RewardConfig.ICONS.Pets,
		targetKind = "PenPaddock",
	},
	{
		step = 4,
		key = "ClaimFirstCash",
		title = "Collect Your First Cash",
		subtitle = "Step onto the Cash pad in front of your Pen to collect Cash from your pet.",
		altSubtitle = "Wait a few seconds for your pet to earn Cash, then step on the Cash pad.",
		iconAsset = RewardConfig.ICONS.Cash,
		targetKind = "CashPad",
	},
	{
		step = 5,
		key = "TrainAndUpgradeTreadmill",
		title = "Train Speed & Upgrade Treadmill",
		subtitle = "Run on your Treadmill to gain Speed, then upgrade to Lv. 2 ($400).",
		altSubtitle = "You have $400! Walk to the Treadmill Upgrade board on your plot for Lv. 2.",
		iconAsset = RewardConfig.ICONS.Speed,
		targetKind = "Treadmill",
	},
	{
		step = 6,
		key = "BuyVineLasso",
		title = "Buy the Uncommon Vine Lasso",
		subtitle = "Visit the Lasso Shop and buy the Uncommon Vine Lasso ($2,500) to pull rarer crates.",
		altSubtitle = nil,
		iconAsset = vineIcon,
		targetKind = "LassoShop",
	},
} :: { TutorialStepDef }

return TutorialConfig
