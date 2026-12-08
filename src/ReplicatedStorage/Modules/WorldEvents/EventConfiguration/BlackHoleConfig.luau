--!strict
-- BlackHoleConfig.luau
-- Configuration & palette for the Black Hole Singularity Global World Event

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)

local BlackHoleConfig = {
	id = "BlackHole",
	title = "BLACK HOLE SINGULARITY",
	subtitle = "Gravity warps across the entire sanctuary.",
	shortLabel = "Black Hole",
	iconAssetId = "rbxassetid://113077612567998",
	endingMessage = "Singularity collapsed - Sanctuary skies restoring...",

	colors = {
		accent = Color3.fromRGB(190, 96, 255),
		secondary = Color3.fromRGB(255, 132, 38),
		titleTop = Color3.fromRGB(255, 198, 118),
		titleBot = Color3.fromRGB(168, 56, 255),
		singularityCore = Color3.fromRGB(4, 2, 8),
		voidViolet = Color3.fromRGB(172, 48, 255),
		accretionGold = Color3.fromRGB(255, 128, 36),
		pulseColor = Color3.fromRGB(196, 98, 255),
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
		moonAngularSize = 0,
		sunAngularSize = 0,
	},

	-- Readable cosmic violet-indigo twilight (bright enough so pets/crates/poachers stay crisp)
	lightingAnticipation = {
		ClockTime = 21.4,
		Brightness = 0.92,
		ExposureCompensation = -0.06,
		Ambient = Color3.fromRGB(76, 52, 116),
		OutdoorAmbient = Color3.fromRGB(98, 68, 146),
		ColorShift_Top = Color3.fromRGB(154, 92, 245),
		ColorShift_Bottom = Color3.fromRGB(48, 24, 78),
		FogColor = Color3.fromRGB(54, 28, 96),
		FogStart = 480,
		FogEnd = 1950,
		CCSaturation = 0.12,
		CCContrast = 0.08,
		CCBrightness = -0.04,
		CCTint = Color3.fromRGB(224, 206, 255),
		BloomIntensity = 0.10,
		BloomSize = 15,
		BloomThreshold = 2.35,
		SunRaysIntensity = 0.0,
	},

	lightingActive = {
		ClockTime = 22.2,
		Brightness = 1.02,
		ExposureCompensation = -0.02,
		Ambient = Color3.fromRGB(92, 56, 138),
		OutdoorAmbient = Color3.fromRGB(118, 78, 168),
		ColorShift_Top = Color3.fromRGB(186, 108, 255),
		ColorShift_Bottom = Color3.fromRGB(64, 28, 98),
		FogColor = Color3.fromRGB(66, 28, 114),
		FogStart = 430,
		FogEnd = 1780,
		CCSaturation = 0.18,
		CCContrast = 0.10,
		CCBrightness = -0.02,
		CCTint = Color3.fromRGB(234, 212, 255),
		BloomIntensity = 0.15,
		BloomSize = 18,
		BloomThreshold = 2.25,
		SunRaysIntensity = 0.0,
	},

	timings = {
		anticipationDuration = 1.30,
		introDuration = 5.40,
		phase2FocusAt = 0.20,
		phase3TransformAt = 0.36,
		phase4RevealAt = 0.66,
		phase5ReturnAt = 0.84,
		endingDuration = 1.80,
		restorationDuration = 1.50,
	},

	qualityBudgets = {
		High = { emitterScale = 1.0, debrisCount = 16, riftCount = 4, moteRate = 24, maxShake = 0.92 },
		Medium = { emitterScale = 0.72, debrisCount = 10, riftCount = 2, moteRate = 14, maxShake = 0.72 },
		Low = { emitterScale = 0.45, debrisCount = 6, riftCount = 1, moteRate = 6, maxShake = 0.32 },
	},

	audio = {
		windSoundId = SoundConfig.VEHICLE_PRIMORDIAL.EngineIdle,
		windSpeed = 0.36,
		windIntroVolume = 0.22,
		windActiveVolume = 0.11,
		pulseSoundId = SoundConfig.SFX.DangerPulse,
		pulseSpeed = 0.74,
		pulseVolume = 0.26,
		collapseSoundId = SoundConfig.VEHICLE_PRIMORDIAL.BoostBurn,
		collapseSpeed = 0.42,
		collapseVolume = 0.42,
		shimmerSoundId = SoundConfig.SFX.RebirthAscend,
		shimmerSpeed = 0.72,
		shimmerVolume = 0.28,
		ambienceLoopId = SoundConfig.VEHICLE_PRIMORDIAL.EnergyHum,
		ambienceSpeed = 0.62,
		ambienceVolume = 0.09,
		bgmDuckIntro = 0.26,
		bgmDuckActive = 0.72,
	},
}

return BlackHoleConfig
