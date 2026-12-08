--!strict
-- AuroraConfig.luau
-- Configuration & palette for the Aurora Borealis Global World Event

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)

local AuroraConfig = {
	id = "Aurora",
	title = "AURORA AWAKENING",
	subtitle = "The skies are alive with celestial energy.",
	shortLabel = "Aurora",
	iconAssetId = "rbxassetid://106206601904448",
	endingMessage = "Aurora ribbons faded - Sanctuary skies restoring...",

	colors = {
		accent = Color3.fromRGB(64, 248, 214),
		secondary = Color3.fromRGB(146, 98, 255),
		titleTop = Color3.fromRGB(118, 255, 224),
		titleBot = Color3.fromRGB(98, 168, 255),
		ribbonCyan = Color3.fromRGB(58, 245, 255),
		ribbonGreen = Color3.fromRGB(74, 255, 168),
		ribbonPurple = Color3.fromRGB(168, 92, 255),
		ribbonBlue = Color3.fromRGB(76, 178, 255),
		cloudNight = Color3.fromRGB(66, 78, 134),
		cloudAccent = Color3.fromRGB(98, 118, 186),
		starCore = Color3.fromRGB(228, 248, 255),
		shootingStar = Color3.fromRGB(162, 246, 255),
		pulseColor = Color3.fromRGB(92, 252, 224),
	},

	sky = {
		textures = {
			Bk = "rbxassetid://117555169239179",
			Dn = "rbxassetid://93346559880962",
			Ft = "rbxassetid://90260720763759",
			Lf = "rbxassetid://98466498862037",
			Rt = "rbxassetid://98857512139769",
			Up = "rbxassetid://109174212748367",
		},
		starCount = 3000,
		moonAngularSize = 11,
		sunAngularSize = 12,
	},

	lightingAnticipation = {
		ClockTime = 21.8,
		Brightness = 0.94,
		ExposureCompensation = 0.02,
		Ambient = Color3.fromRGB(48, 86, 118),
		OutdoorAmbient = Color3.fromRGB(62, 112, 148),
		ColorShift_Top = Color3.fromRGB(82, 188, 228),
		ColorShift_Bottom = Color3.fromRGB(38, 62, 116),
		FogColor = Color3.fromRGB(42, 112, 142),
		FogStart = 540,
		FogEnd = 2200,
		CCSaturation = 0.14,
		CCContrast = 0.05,
		CCBrightness = -0.02,
		CCTint = Color3.fromRGB(214, 242, 255),
		BloomIntensity = 0.10,
		BloomSize = 14,
		BloomThreshold = 2.40,
		SunRaysIntensity = 0.0,
	},

	lightingActive = {
		ClockTime = 22.5,
		Brightness = 1.08,
		ExposureCompensation = 0.08,
		Ambient = Color3.fromRGB(54, 124, 138),
		OutdoorAmbient = Color3.fromRGB(76, 158, 174),
		ColorShift_Top = Color3.fromRGB(92, 248, 218),
		ColorShift_Bottom = Color3.fromRGB(54, 82, 148),
		FogColor = Color3.fromRGB(52, 174, 178),
		FogStart = 520,
		FogEnd = 2100,
		CCSaturation = 0.18,
		CCContrast = 0.06,
		CCBrightness = 0.0,
		CCTint = Color3.fromRGB(222, 255, 248),
		BloomIntensity = 0.14,
		BloomSize = 18,
		BloomThreshold = 2.30,
		SunRaysIntensity = 0.0,
	},

	timings = {
		anticipationDuration = 1.25,
		introDuration = 5.35, -- total ~6.6s
		phase2FocusAt = 0.20,
		phase3TransformAt = 0.34,
		phase4RevealAt = 0.66,
		phase5ReturnAt = 0.84,
		endingDuration = 1.80,
		restorationDuration = 1.50,
	},

	qualityBudgets = {
		High = { ribbonLayers = 4, ribbonSlices = 8, cloudCount = 8, starSprites = 16, shootingStars = 2, particleRate = 24, maxShake = 0.22 },
		Medium = { ribbonLayers = 3, ribbonSlices = 6, cloudCount = 6, starSprites = 10, shootingStars = 1, particleRate = 14, maxShake = 0.16 },
		Low = { ribbonLayers = 2, ribbonSlices = 4, cloudCount = 3, starSprites = 4, shootingStars = 0, particleRate = 4, maxShake = 0.0 },
	},

	audio = {
		introChimeId = SoundConfig.VEHICLE_PRIMORDIAL.Summon,
		introChimeSpeed = 0.82,
		introChimeVolume = 0.22,
		revealChimeId = SoundConfig.SFX.HatchReveal,
		revealChimeSpeed = 0.92,
		revealChimeVolume = 0.34,
		sparkleId = SoundConfig.SFX.RebirthShimmer,
		sparkleSpeed = 1.12,
		sparkleVolume = 0.24,
		ambienceLoopId = SoundConfig.VEHICLE_PRIMORDIAL.EnergyHum,
		ambienceSpeed = 1.18,
		ambienceVolume = 0.085,
		bgmDuckIntro = 0.28,
		bgmDuckActive = 0.78,
	},
}

return AuroraConfig
