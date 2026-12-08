--!strict
-- EnvironmentController.luau
-- Centralized Lighting, Sky, Fog, ColorCorrection, Bloom, SunRays, and DepthOfField controller.
-- Single authority so biome/day-night settings and global world events never fight each other.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local SharedTypes = require(script.Parent.Parent.Parent.Shared.Types)

export type SkyTextureSet = {
	Bk: string,
	Dn: string,
	Ft: string,
	Lf: string,
	Rt: string,
	Up: string,
}

export type EnvironmentPreset = {
	ClockTime: number,
	Brightness: number,
	ExposureCompensation: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	ColorShift_Top: Color3,
	ColorShift_Bottom: Color3,
	FogColor: Color3,
	FogStart: number,
	FogEnd: number,
	CCSaturation: number,
	CCContrast: number,
	CCBrightness: number,
	CCTint: Color3,
	BloomIntensity: number,
	BloomSize: number,
	BloomThreshold: number,
	SunRaysIntensity: number,
}

local DAY_SKY_IDS: SkyTextureSet = {
	Bk = "rbxassetid://105645283097230",
	Dn = "rbxassetid://85834820437289",
	Ft = "rbxassetid://103453566216829",
	Lf = "rbxassetid://119874321230192",
	Rt = "rbxassetid://116158413768918",
	Up = "rbxassetid://117701866330100",
}

local SUNSET_SKY_IDS: SkyTextureSet = {
	Bk = "rbxassetid://116125630991600",
	Dn = "rbxassetid://129095827049856",
	Ft = "rbxassetid://102861865671030",
	Lf = "rbxassetid://101856865035667",
	Rt = "rbxassetid://91813273790778",
	Up = "rbxassetid://72828282060364",
}

local NIGHT_SKY_IDS: SkyTextureSet = {
	Bk = "rbxassetid://117555169239179",
	Dn = "rbxassetid://93346559880962",
	Ft = "rbxassetid://90260720763759",
	Lf = "rbxassetid://98466498862037",
	Rt = "rbxassetid://98857512139769",
	Up = "rbxassetid://109174212748367",
}

type SkyBase = {
	clockTime: number,
	brightness: number,
	exposure: number,
	ambient: Color3,
	outdoorAmbient: Color3,
	shiftTop: Color3,
	shiftBottom: Color3,
	fogColor: Color3,
	ccBrightness: number,
	ccTint: Color3,
	skyIds: SkyTextureSet,
	stars: number,
}

local BASE_SKY_PRESETS: { [SharedTypes.SkyMode]: SkyBase } = {
	Day = {
		clockTime = 14.2,
		brightness = 1.56,
		exposure = -0.06,
		ambient = Color3.fromRGB(116, 130, 150),
		outdoorAmbient = Color3.fromRGB(142, 160, 184),
		shiftTop = Color3.new(0, 0, 0),
		shiftBottom = Color3.new(0, 0, 0),
		fogColor = Color3.fromRGB(196, 230, 255),
		ccBrightness = -0.01,
		ccTint = Color3.new(1, 1, 1),
		skyIds = DAY_SKY_IDS,
		stars = 0,
	},
	Sunset = {
		clockTime = 16.95,
		brightness = 1.62,
		exposure = -0.04,
		ambient = Color3.fromRGB(128, 116, 124),
		outdoorAmbient = Color3.fromRGB(168, 146, 134),
		shiftTop = Color3.fromRGB(255, 224, 178),
		shiftBottom = Color3.fromRGB(132, 118, 136),
		fogColor = Color3.fromRGB(255, 206, 162),
		ccBrightness = 0.0,
		ccTint = Color3.fromRGB(255, 248, 240),
		skyIds = SUNSET_SKY_IDS,
		stars = 1200,
	},
	Night = {
		clockTime = 22.8,
		brightness = 0.88,
		exposure = 0.04,
		ambient = Color3.fromRGB(58, 72, 108),
		outdoorAmbient = Color3.fromRGB(74, 94, 138),
		shiftTop = Color3.new(0, 0, 0),
		shiftBottom = Color3.new(0, 0, 0),
		fogColor = Color3.fromRGB(30, 32, 68),
		ccBrightness = -0.04,
		ccTint = Color3.new(1, 1, 1),
		skyIds = NIGHT_SKY_IDS,
		stars = 3000,
	},
}

local EnvironmentController = {}

local localPlayer = Players.LocalPlayer
local initialized = false

local gameSky: Sky
local colorCorr: ColorCorrectionEffect
local bloom: BloomEffect
local sunRays: SunRaysEffect
local depthOfField: DepthOfFieldEffect
local terrainClouds: Clouds

local state = {
	skyMode = "Sunset" :: SharedTypes.SkyMode,
	graphicsQuality = "Medium" :: SharedTypes.GraphicsQuality,
	disableVFX = false,
	lowVFX = false,
	disableShadows = (localPlayer and localPlayer:GetAttribute("Setting_disableShadows") == true) or false,
	depthOfFieldEnabled = true,
	activeEventOverride = false,
}

local currentPreset: EnvironmentPreset
local startPreset: EnvironmentPreset
local targetPreset: EnvironmentPreset
local transElapsed = 1.0
local transDuration = 0.0
local currentSkyData: { textures: SkyTextureSet, starCount: number, moonAngularSize: number, sunAngularSize: number } = {
	textures = SUNSET_SKY_IDS,
	starCount = 1200,
	moonAngularSize = 10,
	sunAngularSize = 14,
}

local flashColor = Color3.new(1, 1, 1)
local flashAlpha = 0.0
local flashStrength = 0.0
local flashDecay = 4.2

local function ensureEffect<T>(className: string, name: string): T
	local kept: Instance? = nil
	for _, ch in ipairs(Lighting:GetChildren()) do
		if ch.ClassName == className then
			if ch.Name == name and not kept then
				kept = ch
			else
				ch:Destroy()
			end
		end
	end
	if kept then
		return kept :: any
	end
	local inst = Instance.new(className) :: any
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

local function clonePreset(p: EnvironmentPreset): EnvironmentPreset
	return {
		ClockTime = p.ClockTime,
		Brightness = p.Brightness,
		ExposureCompensation = p.ExposureCompensation,
		Ambient = p.Ambient,
		OutdoorAmbient = p.OutdoorAmbient,
		ColorShift_Top = p.ColorShift_Top,
		ColorShift_Bottom = p.ColorShift_Bottom,
		FogColor = p.FogColor,
		FogStart = p.FogStart,
		FogEnd = p.FogEnd,
		CCSaturation = p.CCSaturation,
		CCContrast = p.CCContrast,
		CCBrightness = p.CCBrightness,
		CCTint = p.CCTint,
		BloomIntensity = p.BloomIntensity,
		BloomSize = p.BloomSize,
		BloomThreshold = p.BloomThreshold,
		SunRaysIntensity = p.SunRaysIntensity,
	}
end

local function lerpNumber(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Wrap ClockTime across midnight along the shortest arc (avoids harsh daylight sweep at 23 -> 1)
local function lerpClockTime(a: number, b: number, t: number): number
	local diff = ((b - a + 12) % 24) - 12
	return (a + diff * t) % 24
end

local function lerpPreset(a: EnvironmentPreset, b: EnvironmentPreset, t: number): EnvironmentPreset
	return {
		ClockTime = lerpClockTime(a.ClockTime, b.ClockTime, t),
		Brightness = lerpNumber(a.Brightness, b.Brightness, t),
		ExposureCompensation = lerpNumber(a.ExposureCompensation, b.ExposureCompensation, t),
		Ambient = a.Ambient:Lerp(b.Ambient, t),
		OutdoorAmbient = a.OutdoorAmbient:Lerp(b.OutdoorAmbient, t),
		ColorShift_Top = a.ColorShift_Top:Lerp(b.ColorShift_Top, t),
		ColorShift_Bottom = a.ColorShift_Bottom:Lerp(b.ColorShift_Bottom, t),
		FogColor = a.FogColor:Lerp(b.FogColor, t),
		FogStart = lerpNumber(a.FogStart, b.FogStart, t),
		FogEnd = lerpNumber(a.FogEnd, b.FogEnd, t),
		CCSaturation = lerpNumber(a.CCSaturation, b.CCSaturation, t),
		CCContrast = lerpNumber(a.CCContrast, b.CCContrast, t),
		CCBrightness = lerpNumber(a.CCBrightness, b.CCBrightness, t),
		CCTint = a.CCTint:Lerp(b.CCTint, t),
		BloomIntensity = lerpNumber(a.BloomIntensity, b.BloomIntensity, t),
		BloomSize = lerpNumber(a.BloomSize, b.BloomSize, t),
		BloomThreshold = lerpNumber(a.BloomThreshold, b.BloomThreshold, t),
		SunRaysIntensity = lerpNumber(a.SunRaysIntensity, b.SunRaysIntensity, t),
	}
end

local function applySkyTextures(skyData: { textures: SkyTextureSet, starCount: number, moonAngularSize: number, sunAngularSize: number })
	currentSkyData = skyData
	-- Keep Skybox clean & remove Atmosphere (Atmosphere causes a hard Y=0 plane cut on floating island worlds)
	for _, ch in ipairs(Lighting:GetChildren()) do
		if (ch:IsA("Sky") and ch ~= gameSky) or ch:IsA("Atmosphere") then
			ch:Destroy()
		end
	end
	gameSky.SkyboxBk = skyData.textures.Bk
	gameSky.SkyboxDn = skyData.textures.Dn
	gameSky.SkyboxFt = skyData.textures.Ft
	gameSky.SkyboxLf = skyData.textures.Lf
	gameSky.SkyboxRt = skyData.textures.Rt
	gameSky.SkyboxUp = skyData.textures.Up
	gameSky.CelestialBodiesShown = true
	gameSky.StarCount = skyData.starCount
	gameSky.MoonAngularSize = skyData.moonAngularSize
	gameSky.SunAngularSize = skyData.sunAngularSize
end

local function computeBaselinePreset(): (EnvironmentPreset, { textures: SkyTextureSet, starCount: number, moonAngularSize: number, sunAngularSize: number })
	local base = BASE_SKY_PRESETS[state.skyMode] or BASE_SKY_PRESETS.Sunset
	local q = state.graphicsQuality

	local fogStart = if q == "Low" then 450 elseif q == "Medium" then 650 else 850
	local fogEnd = if q == "Low" then 1650 elseif q == "Medium" then 2400 else 3000
	local ccSat = if q == "Low" then 0.10 elseif q == "Medium" then 0.14 else 0.16
	local bloomIntensity = 0
	local bloomSize = 0
	local bloomThresh = 4.0
	if not state.disableVFX then
		if q == "Medium" then
			bloomIntensity = 0.07
			bloomSize = 12
			bloomThresh = 2.65
		elseif q == "High" then
			bloomIntensity = 0.10
			bloomSize = 12
			bloomThresh = 2.65
		end
	end
	local sunRaysInt = if (q == "High" and not state.disableVFX and state.skyMode ~= "Night") then 0.02 else 0

	local preset: EnvironmentPreset = {
		ClockTime = base.clockTime,
		Brightness = base.brightness,
		ExposureCompensation = base.exposure,
		Ambient = base.ambient,
		OutdoorAmbient = base.outdoorAmbient,
		ColorShift_Top = base.shiftTop,
		ColorShift_Bottom = base.shiftBottom,
		FogColor = base.fogColor,
		FogStart = fogStart,
		FogEnd = fogEnd,
		CCSaturation = ccSat,
		CCContrast = 0.06,
		CCBrightness = base.ccBrightness,
		CCTint = base.ccTint,
		BloomIntensity = bloomIntensity,
		BloomSize = bloomSize,
		BloomThreshold = bloomThresh,
		SunRaysIntensity = sunRaysInt,
	}

	local skyData = {
		textures = base.skyIds,
		starCount = base.stars,
		moonAngularSize = 10,
		sunAngularSize = 14,
	}
	return preset, skyData
end

local function applyPresetToInstances(p: EnvironmentPreset)
	local f = flashAlpha * flashStrength
	local brightOut = p.Brightness + f * 0.85
	local expOut = p.ExposureCompensation + f * 0.28
	local fogOut = if f > 0.005 then p.FogColor:Lerp(flashColor, math.min(0.45, f * 0.45)) else p.FogColor
	local ccBrightOut = p.CCBrightness + f * 0.14
	local ccTintOut = if f > 0.005 then p.CCTint:Lerp(flashColor, math.min(0.30, f * 0.30)) else p.CCTint

	pcall(function()
		Lighting.GeographicLatitude = 18
		Lighting.ShadowSoftness = 0.28
		Lighting.ClockTime = p.ClockTime
		Lighting.Brightness = brightOut
		Lighting.ExposureCompensation = expOut
		Lighting.Ambient = p.Ambient
		Lighting.OutdoorAmbient = p.OutdoorAmbient
		Lighting.ColorShift_Top = p.ColorShift_Top
		Lighting.ColorShift_Bottom = p.ColorShift_Bottom
		Lighting.FogColor = fogOut
		Lighting.FogStart = p.FogStart
		Lighting.FogEnd = p.FogEnd
	end)

	colorCorr.Enabled = true
	colorCorr.Saturation = p.CCSaturation
	colorCorr.Contrast = p.CCContrast
	colorCorr.Brightness = ccBrightOut
	colorCorr.TintColor = ccTintOut

	-- Always keep BloomEffect enabled (with Intensity=0, Threshold=4 when VFX disabled)
	-- so Roblox does not revert to strong default Neon bloom
	bloom.Enabled = true
	if state.disableVFX then
		bloom.Intensity = 0
		bloom.Size = 0
		bloom.Threshold = 4
	else
		bloom.Intensity = p.BloomIntensity
		bloom.Size = p.BloomSize
		bloom.Threshold = p.BloomThreshold
	end

	local wantSunRays = (not state.disableVFX) and (p.SunRaysIntensity > 0.002) and (state.graphicsQuality ~= "Low")
	sunRays.Enabled = wantSunRays
	sunRays.Intensity = if wantSunRays then p.SunRaysIntensity else 0
	sunRays.Spread = 0.35
end

local function applyQualityAndShadows()
	local q = state.graphicsQuality
	pcall(function()
		Lighting.GlobalShadows = (q ~= "Low") and (not state.disableShadows)
	end)
	pcall(function()
		if q == "Low" then
			Lighting.EnvironmentDiffuseScale = 0.35
			Lighting.EnvironmentSpecularScale = 0
		elseif q == "Medium" then
			Lighting.EnvironmentDiffuseScale = 0.52
			Lighting.EnvironmentSpecularScale = 0.16
		else
			Lighting.EnvironmentDiffuseScale = 0.56
			Lighting.EnvironmentSpecularScale = 0.18
		end
	end)
	terrainClouds.Enabled = false
	terrainClouds.Cover = 0
	terrainClouds.Density = 0
	pcall(function()
		if q == "Low" then
			Workspace.Terrain.WaterWaveSize = 0
			Workspace.Terrain.WaterReflectance = 0
		elseif q == "Medium" then
			Workspace.Terrain.WaterWaveSize = 0.08
			Workspace.Terrain.WaterReflectance = 0.30
		else
			Workspace.Terrain.WaterWaveSize = 0.15
			Workspace.Terrain.WaterReflectance = 0.50
		end
	end)

	if q == "High" and state.depthOfFieldEnabled then
		depthOfField.Enabled = true
		depthOfField.FocusDistance = 68
		depthOfField.InFocusRadius = 115
		depthOfField.NearIntensity = 0
		depthOfField.FarIntensity = 0.24
	else
		depthOfField.Enabled = false
	end
end

function EnvironmentController.Init()
	if initialized then
		return
	end
	initialized = true

	gameSky = ensureEffect("Sky", "GameSky")
	colorCorr = ensureEffect("ColorCorrectionEffect", "GameColorCorrection")
	bloom = ensureEffect("BloomEffect", "GameBloom")
	sunRays = ensureEffect("SunRaysEffect", "GameSunRays")
	depthOfField = ensureEffect("DepthOfFieldEffect", "GameDepthOfField")

	terrainClouds = Workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	terrainClouds.Enabled = false
	terrainClouds.Cover = 0
	terrainClouds.Density = 0
	terrainClouds.Parent = Workspace.Terrain

	local basePreset, baseSky = computeBaselinePreset()
	currentPreset = clonePreset(basePreset)
	startPreset = clonePreset(basePreset)
	targetPreset = clonePreset(basePreset)
	transElapsed = 1.0
	transDuration = 0.0
	applySkyTextures(baseSky)
	applyQualityAndShadows()
	applyPresetToInstances(currentPreset)
end

function EnvironmentController.GetEffects(): { sky: Sky, colorCorrection: ColorCorrectionEffect, bloom: BloomEffect, sunRays: SunRaysEffect, depthOfField: DepthOfFieldEffect }
	EnvironmentController.Init()
	return {
		sky = gameSky,
		colorCorrection = colorCorr,
		bloom = bloom,
		sunRays = sunRays,
		depthOfField = depthOfField,
	}
end

function EnvironmentController.SetUserSettings(opts: {
	skyMode: SharedTypes.SkyMode?,
	graphicsQuality: SharedTypes.GraphicsQuality?,
	disableVFX: boolean?,
	lowVFX: boolean?,
	disableShadows: boolean?,
	depthOfFieldEnabled: boolean?,
})
	EnvironmentController.Init()
	if opts.skyMode then
		state.skyMode = opts.skyMode
	end
	if opts.graphicsQuality then
		state.graphicsQuality = opts.graphicsQuality
	end
	if opts.disableVFX ~= nil then
		state.disableVFX = opts.disableVFX
	end
	if opts.lowVFX ~= nil then
		state.lowVFX = opts.lowVFX
	end
	if opts.disableShadows ~= nil then
		state.disableShadows = opts.disableShadows
	end
	if opts.depthOfFieldEnabled ~= nil then
		state.depthOfFieldEnabled = opts.depthOfFieldEnabled
	end

	applyQualityAndShadows()

	if not state.activeEventOverride then
		local basePreset, baseSky = computeBaselinePreset()
		applySkyTextures(baseSky)
		startPreset = clonePreset(currentPreset)
		targetPreset = clonePreset(basePreset)
		transDuration = 0.35
		transElapsed = 0.0
		if transDuration <= 0 then
			currentPreset = clonePreset(targetPreset)
			applyPresetToInstances(currentPreset)
		end
	else
		-- Re-apply current event preset with updated Bloom / DoF user caps
		applyPresetToInstances(currentPreset)
	end
end

function EnvironmentController.SetEventOverride(active: boolean)
	EnvironmentController.Init()
	state.activeEventOverride = active
end

function EnvironmentController.ApplyEventState(
	preset: EnvironmentPreset,
	skyData: { textures: SkyTextureSet, starCount: number, moonAngularSize: number, sunAngularSize: number }?,
	durationSec: number?
)
	EnvironmentController.Init()
	state.activeEventOverride = true
	if skyData then
		applySkyTextures(skyData)
	end
	local dur = math.max(0, tonumber(durationSec) or 0)
	if dur <= 0.02 then
		currentPreset = clonePreset(preset)
		startPreset = clonePreset(preset)
		targetPreset = clonePreset(preset)
		transDuration = 0
		transElapsed = 1
		applyPresetToInstances(currentPreset)
	else
		startPreset = clonePreset(currentPreset)
		targetPreset = clonePreset(preset)
		transDuration = dur
		transElapsed = 0
	end
end

function EnvironmentController.RestoreBaseline(durationSec: number?)
	EnvironmentController.Init()
	state.activeEventOverride = false
	flashAlpha = 0
	local basePreset, baseSky = computeBaselinePreset()
	applySkyTextures(baseSky)
	local dur = math.max(0, tonumber(durationSec) or 0)
	if dur <= 0.02 then
		currentPreset = clonePreset(basePreset)
		startPreset = clonePreset(basePreset)
		targetPreset = clonePreset(basePreset)
		transDuration = 0
		transElapsed = 1
		applyPresetToInstances(currentPreset)
	else
		startPreset = clonePreset(currentPreset)
		targetPreset = clonePreset(basePreset)
		transDuration = dur
		transElapsed = 0
	end
end

function EnvironmentController.PulseFlash(color: Color3, strength: number, decaySpeed: number?)
	EnvironmentController.Init()
	if state.disableVFX then
		return
	end
	flashColor = color
	flashStrength = math.clamp(strength, 0, 1.0)
	flashAlpha = 1.0
	flashDecay = math.max(1.5, decaySpeed or 4.2)
	applyPresetToInstances(currentPreset)
end

function EnvironmentController.Update(dt: number)
	if not initialized then
		return
	end
	local dirty = false

	if transDuration > 0 and transElapsed < transDuration then
		transElapsed = math.min(transDuration, transElapsed + dt)
		local rawAlpha = math.clamp(transElapsed / transDuration, 0, 1)
		local smoothAlpha = rawAlpha * rawAlpha * (3 - 2 * rawAlpha)
		currentPreset = lerpPreset(startPreset, targetPreset, smoothAlpha)
		dirty = true
	end

	if flashAlpha > 0 then
		flashAlpha = math.max(0, flashAlpha - dt * flashDecay)
		dirty = true
	end

	if dirty then
		applyPresetToInstances(currentPreset)
	end
end

function EnvironmentController.GetCurrentSkyTextures(): SkyTextureSet
	return currentSkyData.textures
end

return EnvironmentController
