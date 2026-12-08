--!strict
-- BloodMoonConfig.luau
-- Configuration & palette for the Blood Moon Global World Event

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)

local BloodMoonConfig = {
	id = "BloodMoon",
	title = "BLOOD MOON HAS RISEN",
	subtitle = "The wilderness has awakened.",
	shortLabel = "Blood Moon",
	iconAssetId = "rbxassetid://118382571186181",
	endingMessage = "Blood Moon faded - Sanctuary skies restoring...",

	colors = {
		accent = Color3.fromRGB(255, 62, 76),
		secondary = Color3.fromRGB(190, 24, 42),
		titleTop = Color3.fromRGB(255, 118, 126),
		titleBot = Color3.fromRGB(218, 32, 48),
		silverMoon = Color3.fromRGB(228, 234, 248),
		silverCrater = Color3.fromRGB(162, 172, 194),
		crimsonMoon = Color3.fromRGB(224, 30, 44),
		crimsonCrater = Color3.fromRGB(132, 12, 24),
		corona = Color3.fromRGB(255, 68, 72),
		shadowDisc = Color3.fromRGB(14, 6, 12),
		cloudDark = Color3.fromRGB(58, 18, 28),
		cloudRim = Color3.fromRGB(128, 28, 42),
		emberBright = Color3.fromRGB(255, 92, 68),
		emberDeep = Color3.fromRGB(178, 18, 34),
		ribbon = Color3.fromRGB(228, 38, 56),
		pulseColor = Color3.fromRGB(255, 58, 72),
	},

	sky = {
		textures = {
			Bk = "rbxassetid://116125630991600",
			Dn = "rbxassetid://129095827049856",
			Ft = "rbxassetid://102861865671030",
			Lf = "rbxassetid://101856865035667",
			Rt = "rbxassetid://91813273790778",
			Up = "rbxassetid://72828282060364",
		},
		starCount = 1900,
		moonAngularSize = 18,
		sunAngularSize = 8,
	},

	-- Balanced readable crimson twilight (never dark enough to obscure pets/crates/poachers)
	lightingAnticipation = {
		ClockTime = 17.35,
		Brightness = 0.96,
		ExposureCompensation = -0.10,
		Ambient = Color3.fromRGB(98, 62, 74),
		OutdoorAmbient = Color3.fromRGB(124, 72, 82),
		ColorShift_Top = Color3.fromRGB(210, 96, 102),
		ColorShift_Bottom = Color3.fromRGB(72, 24, 34),
		FogColor = Color3.fromRGB(96, 36, 48),
		FogStart = 460,
		FogEnd = 1850,
		CCSaturation = 0.04,
		CCContrast = 0.08,
		CCBrightness = -0.05,
		CCTint = Color3.fromRGB(238, 198, 202),
		BloomIntensity = 0.08,
		BloomSize = 14,
		BloomThreshold = 2.45,
		SunRaysIntensity = 0.01,
	},

	lightingActive = {
		ClockTime = 17.68,
		Brightness = 1.08,
		ExposureCompensation = -0.02,
		Ambient = Color3.fromRGB(136, 52, 60),
		OutdoorAmbient = Color3.fromRGB(172, 68, 74),
		ColorShift_Top = Color3.fromRGB(255, 92, 98),
		ColorShift_Bottom = Color3.fromRGB(96, 26, 36),
		FogColor = Color3.fromRGB(136, 34, 46),
		FogStart = 410,
		FogEnd = 1720,
		CCSaturation = 0.14,
		CCContrast = 0.09,
		CCBrightness = -0.02,
		CCTint = Color3.fromRGB(255, 204, 204),
		BloomIntensity = 0.13,
		BloomSize = 16,
		BloomThreshold = 2.35,
		SunRaysIntensity = 0.02,
	},

	timings = {
		anticipationDuration = 1.30,
		introDuration = 5.40, -- total ~6.7s
		phase2FocusAt = 0.22, -- normalized inside intro [0..1]
		phase3TransformAt = 0.36,
		phase4RevealAt = 0.66,
		phase5ReturnAt = 0.84,
		endingDuration = 1.80,
		restorationDuration = 1.50,
	},

	qualityBudgets = {
		High = { cloudCount = 12, emberRate = 28, mistRate = 12, coronaSegments = 16, showRibbon = true, maxShake = 0.85 },
		Medium = { cloudCount = 8, emberRate = 16, mistRate = 6, coronaSegments = 12, showRibbon = true, maxShake = 0.65 },
		Low = { cloudCount = 4, emberRate = 6, mistRate = 0, coronaSegments = 8, showRibbon = false, maxShake = 0.30 },
	},

	audio = {
		windSoundId = SoundConfig.VEHICLE_PRIMORDIAL.EngineIdle,
		windSpeed = 0.54,
		windIntroVolume = 0.16,
		windActiveVolume = 0.08,
		heartbeatSoundId = SoundConfig.SFX.DangerPulse,
		heartbeatSpeed = 0.92,
		heartbeatVolume = 0.24,
		transformSoundId = SoundConfig.VEHICLE_PRIMORDIAL.BoostBurn,
		transformSpeed = 0.50,
		transformVolume = 0.34,
		shimmerSoundId = SoundConfig.SFX.RebirthAscend,
		shimmerSpeed = 0.64,
		shimmerVolume = 0.30,
		ambienceLoopId = SoundConfig.VEHICLE_PRIMORDIAL.EnergyHum,
		ambienceSpeed = 0.58,
		ambienceVolume = 0.075,
		bgmDuckIntro = 0.25,
		bgmDuckActive = 0.72,
	},
}

return BloodMoonConfig
