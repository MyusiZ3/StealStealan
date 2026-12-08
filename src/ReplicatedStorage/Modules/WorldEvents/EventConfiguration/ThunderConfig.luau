--!strict
-- ThunderConfig.luau
-- Configuration & palette for the Thunder / VoidStorm Global World Event

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)

local ThunderConfig = {
	id = "VoidStorm", -- authoritative server id; also aliased as "Thunder"
	displayAlias = "Thunder",
	title = "THUNDERSTORM UNLEASHED",
	subtitle = "The storm has taken over the wilderness.",
	shortLabel = "Thunderstorm",
	iconAssetId = "rbxassetid://71816228096738",
	endingMessage = "Storm clouds dispersed - Normal skies returning...",

	colors = {
		accent = Color3.fromRGB(96, 206, 255),
		gold = Color3.fromRGB(255, 214, 72),
		secondary = Color3.fromRGB(154, 118, 255),
		titleTop = Color3.fromRGB(132, 224, 255),
		titleBot = Color3.fromRGB(255, 212, 84),
		cloudDark = Color3.fromRGB(54, 62, 82),
		cloudMid = Color3.fromRGB(76, 86, 112),
		cloudTop = Color3.fromRGB(98, 112, 142),
		boltCore = Color3.fromRGB(226, 246, 255),
		boltGlow = Color3.fromRGB(92, 198, 255),
		boltBranch = Color3.fromRGB(158, 134, 255),
		rainColor = Color3.fromRGB(192, 226, 255),
		windColor = Color3.fromRGB(184, 214, 248),
		mistColor = Color3.fromRGB(142, 168, 208),
		pulseColor = Color3.fromRGB(194, 224, 255),
	},

	sky = {
		textures = {
			Bk = "rbxassetid://105645283097230",
			Dn = "rbxassetid://85834820437289",
			Ft = "rbxassetid://103453566216829",
			Lf = "rbxassetid://119874321230192",
			Rt = "rbxassetid://116158413768918",
			Up = "rbxassetid://117701866330100",
		},
		starCount = 350,
		moonAngularSize = 10,
		sunAngularSize = 11,
	},

	lightingAnticipation = {
		ClockTime = 15.6,
		Brightness = 0.96,
		ExposureCompensation = -0.14,
		Ambient = Color3.fromRGB(82, 92, 118),
		OutdoorAmbient = Color3.fromRGB(102, 114, 148),
		ColorShift_Top = Color3.fromRGB(136, 150, 186),
		ColorShift_Bottom = Color3.fromRGB(54, 62, 88),
		FogColor = Color3.fromRGB(92, 104, 134),
		FogStart = 360,
		FogEnd = 1520,
		CCSaturation = -0.22,
		CCContrast = 0.10,
		CCBrightness = -0.06,
		CCTint = Color3.fromRGB(198, 210, 238),
		BloomIntensity = 0.08,
		BloomSize = 12,
		BloomThreshold = 2.50,
		SunRaysIntensity = 0.0,
	},

	lightingActive = {
		ClockTime = 15.1,
		Brightness = 0.78,
		ExposureCompensation = -0.20,
		Ambient = Color3.fromRGB(68, 78, 108),
		OutdoorAmbient = Color3.fromRGB(88, 100, 138),
		ColorShift_Top = Color3.fromRGB(116, 132, 178),
		ColorShift_Bottom = Color3.fromRGB(44, 50, 74),
		FogColor = Color3.fromRGB(70, 80, 112),
		FogStart = 240,
		FogEnd = 1180,
		CCSaturation = -0.32,
		CCContrast = 0.13,
		CCBrightness = -0.08,
		CCTint = Color3.fromRGB(182, 196, 232),
		BloomIntensity = 0.11,
		BloomSize = 14,
		BloomThreshold = 2.45,
		SunRaysIntensity = 0.0,
	},

	timings = {
		anticipationDuration = 1.25,
		introDuration = 5.35, -- total ~6.6s
		phase2FocusAt = 0.22,
		phase3TransformAt = 0.44, -- Main Lightning Strike moment
		phase4RevealAt = 0.64,
		phase5ReturnAt = 0.84,
		endingDuration = 1.80,
		restorationDuration = 1.50,
	},

	qualityBudgets = {
		High = { cloudCount = 14, rainRate = 290, windRate = 18, mistRate = 24, boltSegments = 10, boltBranches = 4, boltIntervalMin = 4.6, boltIntervalMax = 7.8, maxShake = 1.15 },
		Medium = { cloudCount = 10, rainRate = 190, windRate = 10, mistRate = 14, boltSegments = 8, boltBranches = 2, boltIntervalMin = 5.4, boltIntervalMax = 9.0, maxShake = 0.85 },
		Low = { cloudCount = 5, rainRate = 85, windRate = 0, mistRate = 0, boltSegments = 6, boltBranches = 0, boltIntervalMin = 7.2, boltIntervalMax = 11.5, maxShake = 0.35 },
	},

	audio = {
		windSoundId = SoundConfig.VEHICLE_PRIMORDIAL.EngineIdle,
		windSpeed = 0.78,
		windIntroVolume = 0.18,
		windActiveVolume = 0.10,
		distantThunderId = SoundConfig.SFX.DangerPulse,
		distantThunderSpeed = 0.50,
		distantThunderVolume = 0.22,
		mainCrackId = SoundConfig.SFX.PoacherCatch,
		mainCrackSpeed = 0.74,
		mainCrackVolume = 0.56,
		mainBoomId = SoundConfig.VEHICLE_PRIMORDIAL.BoostBurn,
		mainBoomSpeed = 0.44,
		mainBoomVolume = 0.38,
		ambientBoltVolume = 0.17,
		bgmDuckIntro = 0.25,
		bgmDuckActive = 0.75,
	},
}

return ThunderConfig
