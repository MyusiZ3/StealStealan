--!strict
-- SoundConfig.luau
-- SoundGroups, Creator Store APM BGM loops, and gameplay SFX IDs

local SoundConfig = {
	GROUPS = {
		BGM = "BGMGroup",
		SFX = "SFXGroup",
	},

	BGM = {
		Hub = "rbxassetid://1840007874",  -- Happy Daze (a 60) - Bright & breezy acoustic hub loop (APM Official)
		Wild = "rbxassetid://9043601821", -- Fun Adventures (a 60) - Playful sneaky adventure loop (APM Official)
		Boss = "rbxassetid://1835323368", -- Villain's Lair 60A - Tense orchestral pursuit loop (APM Official)
	},

	SFX = {
		LassoThrow = "rbxassetid://9126229255",       -- Whoosh By Fast Airy Swooshing Whipping Thuds (ProSoundEffects)
		LassoPullTick = "rbxassetid://12221967",
		LassoExtract = "rbxassetid://9118717475",     -- Rope Impacts 4 (ProSoundEffects crisp rope grab impact)
		LassoCatchChime = "rbxassetid://9126076030",  -- Synth Sparkle Tone High Pitch Tone Burst Ping 4 (ProSoundEffects)
		CrateDelivered = "rbxassetid://9126072453",   -- Synth Sparkle Tone High Pitch Bell Tone Burst 7 (ProSoundEffects)
		CrateDeliveredChime = "rbxassetid://9114302479", -- Elevator Bell Synth Chimes 11 (ProSoundEffects safe zone fanfare)
		RebirthAscend = "rbxassetid://9116426727",    -- Magic Transformation Oscillating Flutter 2 (ProSoundEffects)
		RebirthShimmer = "rbxassetid://9126073011",   -- Synth Sparkle Tone High Pitch Bell Tone Ding 3 (ProSoundEffects)
		CratePop = "rbxassetid://9113263649",         -- Balloon Pop 3 (ProSoundEffects Cartoon crisp hatch pop)
		HatchCharge = "rbxassetid://9125407239",      -- Bow Stretches Wood Creaking (ProSoundEffects)
		HatchOpen = "rbxassetid://9126242477",        -- Wood Crate Smash Crunching Cracking Splinter (ProSoundEffects)
		HatchReveal = "rbxassetid://9116395085",      -- Magic Glows Soft Clusters Of Chiming Hits 5 (ProSoundEffects)
		HatchSparkle = "rbxassetid://9126073001",     -- Synth Sparkle Tone High Pitch Bell Tone Ding (ProSoundEffects)
		PurchaseSuccess = "rbxassetid://9113728049",  -- Cash Register 2 (ProSoundEffects crisp buy chime)
		CoinCollect = "rbxassetid://9126076030",     -- Crisp ProSoundEffects arcade coin/bell chime
		CoinCollectSparkle = "rbxassetid://9126073001", -- Bright high coin cascade chime
		PoacherAlarm = "rbxassetid://9119162409",     -- Siren Blat 2 (ProSoundEffects urgent enemy alert)
		PoacherChaseLoop = "rbxassetid://9045931290", -- Race to the End sting 1 (APMOfficial intense pursuit loop)
		DangerPulse = "rbxassetid://9113535176",      -- Body Slam Low End Thump 1 (ProSoundEffects)
		MergeSuccess = "rbxassetid://12222253",
		ButtonClick = "rbxassetid://6895079853",
		PoacherCatch = "rbxassetid://9114036494",     -- Deep Impacts 6 (ProSoundEffects Cartoon hit impact)
	},

	-- Authorized Roblox ProSoundEffects audio suite for Primordial Void Dragon (Idle, Drive, Cosmic Hum, NOS Boost, Brake, Summon/Despawn)
	VEHICLE_PRIMORDIAL = {
		EngineIdle = "rbxassetid://9119412790",   -- Spaceship Hover Hollow Air Rush Drone (9.0s loop)
		EngineDrive = "rbxassetid://9125767459",  -- Pod Cruising Fast Speed Constant Tone (27.0s loop)
		EnergyHum = "rbxassetid://9114330786",    -- Energy Field Constant Rotating Swooshes (18.0s loop)
		Boost = "rbxassetid://9125973984",        -- Spaceship Blast High Pitch Energy Charge Up (1.43s NOS ignition punch)
		BoostBurn = "rbxassetid://9125975400",    -- Spaceship Blast Off Big Low End Blast & Roar (NOS speed afterburner)
		Brake = "rbxassetid://9125975673",        -- Spaceship Doors Air Release Hiss (pneumatic air-brake)
		Summon = "rbxassetid://9125981170",       -- Spaceship Pre Blast Electric Charge Up Glassy (1.83s summon)
		Despawn = "rbxassetid://9125981410",      -- Spaceship Sonar Low & High Pitch Tonal Throb (2.40s despawn)
	},
}

return SoundConfig
