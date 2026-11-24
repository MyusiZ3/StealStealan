--!strict
-- SoundConfig.luau
-- SoundGroups, Creator Store APM BGM loops, and gameplay SFX IDs

local SoundConfig = {
	GROUPS = {
		BGM = "BGMGroup",
		SFX = "SFXGroup",
	},

	BGM = {
		Hub = "rbxassetid://1838933509",  -- Little Friends OL (Playful hub loop)
		Wild = "rbxassetid://1844217603", -- Just Content (Upbeat adventure loop)
		Boss = "rbxassetid://9039901622", -- Cool & Collected (Tense pursuit pulse)
	},

	SFX = {
		LassoThrow = "rbxassetid://12222200",
		LassoPullTick = "rbxassetid://12221967",
		CratePop = "rbxassetid://12222216",
		CoinCollect = "rbxassetid://12221976",
		PoacherAlarm = "rbxassetid://138081500",
		MergeSuccess = "rbxassetid://12222253",
		ButtonClick = "rbxassetid://6895079853",
		PoacherCatch = "rbxassetid://12222058",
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
