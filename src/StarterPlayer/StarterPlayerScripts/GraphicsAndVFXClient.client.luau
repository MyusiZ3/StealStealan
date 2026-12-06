--!strict
-- GraphicsAndVFXClient.client.luau
-- Lightweight Graphics Enhancer (ColorCorrection, Bloom, SunRays, & Ambient Biome Particles)
-- Controlled by Profile.settings.graphicsQuality ("Low" | "Medium" | "High")

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local localPlayer = Players.LocalPlayer
local currentQuality: Types.GraphicsQuality = "Medium"
local lowVFXEnabled = false
local dofUserEnabled = true

local streamingEnabled = Workspace.StreamingEnabled

-- Cached decor folders only when StreamingEnabled is OFF; when StreamingEnabled is ON, let Roblox native streaming manage RAM
local decorCacheRoot: Folder? = nil
if not streamingEnabled then
	decorCacheRoot = Instance.new("Folder")
	decorCacheRoot.Name = "ClientCulledBiomeDecor"
	decorCacheRoot.Parent = ReplicatedStorage
end

local biomeCache: { [string]: { model: Folder, decor: Folder?, zStart: number, zEnd: number, centerZ: number, visible: boolean } } = {}
local worldShadowOptimized = false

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

-- Crisp sunlit voxel daylight palette with warm-cool split lighting & tactile stud highlights
pcall(function()
	Lighting.Brightness = 2.15
	Lighting.ExposureCompensation = 0.04
	Lighting.Ambient = Color3.fromRGB(86, 106, 148)
	Lighting.OutdoorAmbient = Color3.fromRGB(118, 146, 192)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 232, 192)
	Lighting.ColorShift_Bottom = Color3.fromRGB(48, 62, 98)
	Lighting.EnvironmentDiffuseScale = 0.62
	Lighting.EnvironmentSpecularScale = 0.35
	Lighting.ClockTime = 15.6
	Lighting.GeographicLatitude = 24
	Lighting.ShadowSoftness = 0.12
end)

local atmosphere: Atmosphere = ensureEffect("Atmosphere", "GameAtmosphere")
atmosphere.Density = 0.15
atmosphere.Offset = 0.26
atmosphere.Color = Color3.fromRGB(186, 226, 255)
atmosphere.Decay = Color3.fromRGB(142, 196, 248)
atmosphere.Glare = 0.14
atmosphere.Haze = 0.15

local terrainClouds = Workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
terrainClouds.Cover = 0.46
terrainClouds.Density = 0.44
terrainClouds.Color = Color3.fromRGB(246, 250, 255)
terrainClouds.Parent = Workspace.Terrain

local colorCorr: ColorCorrectionEffect = ensureEffect("ColorCorrectionEffect", "GameColorCorrection")
colorCorr.Saturation = 0.24
colorCorr.Contrast = 0.12
colorCorr.Brightness = 0

local bloom: BloomEffect = ensureEffect("BloomEffect", "GameBloom")
bloom.Intensity = 0.20
bloom.Size = 18
bloom.Threshold = 1.85

local sunRays: SunRaysEffect = ensureEffect("SunRaysEffect", "GameSunRays")
sunRays.Intensity = 0.02
sunRays.Spread = 0.20

local depthOfField: DepthOfFieldEffect = ensureEffect("DepthOfFieldEffect", "GameDepthOfField")
depthOfField.FocusDistance = 58
depthOfField.InFocusRadius = 96
depthOfField.NearIntensity = 0
depthOfField.FarIntensity = 0.16

local skyIslandCache: { { inst: Model, z: number, visible: boolean } } = {}
local brushedDecorCache: { { inst: Instance, z: number, visible: boolean } } = {}

type StreamPropEntry = {
	inst: Instance,
	anchorPart: BasePart?,
	staticPos: Vector3,
	isSmallClutter: boolean,
	hidden: boolean,
	conn: RBXScriptConnection?,
}

local LOW_DECOR_RENDER_DIST = 165
local LOW_CLUTTER_RENDER_DIST = 105
local MEDIUM_DECOR_RENDER_DIST = 230
local MEDIUM_CLUTTER_RENDER_DIST = 155
local HIGH_CLUTTER_RENDER_DIST = 205
local MEDIUM_SKY_RENDER_DIST = 300
local RENDER_HYSTERESIS = 32

local streamedSkyProps: { [Instance]: StreamPropEntry } = {}
local streamedDecorProps: { [Instance]: StreamPropEntry } = {}
local trackedWorldLights: { [Light]: { host: BasePart, isSky: boolean } } = {}
local trackedWorldEmitters: { [ParticleEmitter]: { host: BasePart, isStandZone: boolean, isSky: boolean } } = {}
local forceRefreshCull = true

-- Ambient particle anchor following player on High graphics
local ambientAnchor = Instance.new("Part")
ambientAnchor.Name = "ClientAmbientBiomeVFX"
ambientAnchor.Size = Vector3.new(40, 1, 40)
ambientAnchor.Transparency = 1
ambientAnchor.Anchored = true
ambientAnchor.CanCollide = false
ambientAnchor.CanQuery = false
ambientAnchor.CanTouch = false
ambientAnchor.Parent = Workspace

local ambientEmitter = Instance.new("ParticleEmitter")
ambientEmitter.Name = "BiomeAmbientEmitter"
ambientEmitter.Rate = 10
ambientEmitter.Lifetime = NumberRange.new(2.5, 4.5)
ambientEmitter.Speed = NumberRange.new(1.5, 4.0)
ambientEmitter.Size = NumberSequence.new(0.45, 0.1)
ambientEmitter.EmissionDirection = Enum.NormalId.Bottom
ambientEmitter.Enabled = false
ambientEmitter.Parent = ambientAnchor

local BIOME_VFX_COLORS: { [string]: Color3 } = {
	PineWoods = Color3.fromRGB(142, 238, 128),
	MangroveSwamp = Color3.fromRGB(178, 255, 112),
	SavannaCamp = Color3.fromRGB(255, 218, 128),
	AlpinePeaks = Color3.fromRGB(240, 248, 255),
	VolcanicJungle = Color3.fromRGB(255, 118, 42),
}

type BiomeMood = {
	atmoColor: Color3,
	atmoDecay: Color3,
	tint: Color3,
}

local BIOME_MOODS: { [string]: BiomeMood } = {
	Hub = {
		atmoColor = Color3.fromRGB(186, 226, 255),
		atmoDecay = Color3.fromRGB(142, 196, 248),
		tint = Color3.fromRGB(255, 255, 255),
	},
	PineWoods = {
		atmoColor = Color3.fromRGB(178, 228, 242),
		atmoDecay = Color3.fromRGB(128, 194, 218),
		tint = Color3.fromRGB(252, 255, 248),
	},
	MangroveSwamp = {
		atmoColor = Color3.fromRGB(152, 222, 206),
		atmoDecay = Color3.fromRGB(88, 158, 134),
		tint = Color3.fromRGB(240, 255, 248),
	},
	SavannaCamp = {
		atmoColor = Color3.fromRGB(255, 218, 164),
		atmoDecay = Color3.fromRGB(232, 168, 96),
		tint = Color3.fromRGB(255, 246, 230),
	},
	AlpinePeaks = {
		atmoColor = Color3.fromRGB(194, 232, 255),
		atmoDecay = Color3.fromRGB(148, 204, 248),
		tint = Color3.fromRGB(242, 250, 255),
	},
	VolcanicJungle = {
		atmoColor = Color3.fromRGB(238, 146, 128),
		atmoDecay = Color3.fromRGB(132, 58, 86),
		tint = Color3.fromRGB(255, 236, 230),
	},
}

local settledMoodId = ""
local moodConverged = false

local nightModeEnabled = (localPlayer:GetAttribute("Setting_nightMode") == true)
local activeWorldWeather: string = tostring(Workspace:GetAttribute("WorldWeather") or "Clear")

local function applyDayNightLighting(isNight: boolean)
	nightModeEnabled = isNight
	settledMoodId = ""
	moodConverged = false
	local w = activeWorldWeather
	if w == "BloodMoon" then
		pcall(function()
			Lighting.ClockTime = 23.2
			Lighting.Brightness = 0.95
			Lighting.ExposureCompensation = 0.06
			Lighting.Ambient = Color3.fromRGB(120, 42, 48)
			Lighting.OutdoorAmbient = Color3.fromRGB(148, 52, 58)
			Lighting.ColorShift_Top = Color3.fromRGB(255, 130, 130)
			Lighting.ColorShift_Bottom = Color3.fromRGB(48, 16, 24)
		end)
		atmosphere.Color = Color3.fromRGB(112, 24, 34)
		atmosphere.Decay = Color3.fromRGB(62, 14, 24)
		terrainClouds.Color = Color3.fromRGB(142, 44, 52)
		colorCorr.Brightness = -0.02
		colorCorr.TintColor = Color3.fromRGB(255, 214, 214)
		return
	elseif w == "Aurora" then
		pcall(function()
			Lighting.ClockTime = 21.6
			Lighting.Brightness = 1.05
			Lighting.ExposureCompensation = 0.08
			Lighting.Ambient = Color3.fromRGB(52, 118, 128)
			Lighting.OutdoorAmbient = Color3.fromRGB(68, 146, 158)
			Lighting.ColorShift_Top = Color3.fromRGB(140, 255, 232)
			Lighting.ColorShift_Bottom = Color3.fromRGB(24, 52, 74)
		end)
		atmosphere.Color = Color3.fromRGB(48, 186, 178)
		atmosphere.Decay = Color3.fromRGB(24, 62, 98)
		terrainClouds.Color = Color3.fromRGB(110, 225, 215)
		colorCorr.Brightness = -0.01
		colorCorr.TintColor = Color3.fromRGB(224, 255, 248)
		return
	elseif w == "VoidStorm" then
		pcall(function()
			Lighting.ClockTime = 0.4
			Lighting.Brightness = 0.92
			Lighting.ExposureCompensation = 0.06
			Lighting.Ambient = Color3.fromRGB(84, 52, 132)
			Lighting.OutdoorAmbient = Color3.fromRGB(104, 64, 162)
			Lighting.ColorShift_Top = Color3.fromRGB(190, 142, 255)
			Lighting.ColorShift_Bottom = Color3.fromRGB(32, 18, 58)
		end)
		atmosphere.Color = Color3.fromRGB(74, 38, 136)
		atmosphere.Decay = Color3.fromRGB(36, 18, 72)
		terrainClouds.Color = Color3.fromRGB(108, 68, 164)
		colorCorr.Brightness = -0.03
		colorCorr.TintColor = Color3.fromRGB(236, 218, 255)
		return
	end

	colorCorr.TintColor = Color3.new(1, 1, 1)
	pcall(function()
		Lighting.GeographicLatitude = 24
		Lighting.ShadowSoftness = 0.12
		if isNight then
			Lighting.ClockTime = 22.8
			Lighting.Brightness = 0.95
			Lighting.ExposureCompensation = 0.10
			Lighting.Ambient = Color3.fromRGB(58, 76, 124)
			Lighting.OutdoorAmbient = Color3.fromRGB(76, 98, 154)
			Lighting.ColorShift_Top = Color3.fromRGB(110, 142, 220)
			Lighting.ColorShift_Bottom = Color3.fromRGB(20, 28, 52)
		else
			Lighting.ClockTime = 15.6
			Lighting.Brightness = 2.15
			Lighting.ExposureCompensation = 0.04
			Lighting.Ambient = Color3.fromRGB(86, 106, 148)
			Lighting.OutdoorAmbient = Color3.fromRGB(118, 146, 192)
			Lighting.ColorShift_Top = Color3.fromRGB(255, 232, 192)
			Lighting.ColorShift_Bottom = Color3.fromRGB(48, 62, 98)
		end
	end)
	if isNight then
		atmosphere.Color = Color3.fromRGB(36, 48, 86)
		atmosphere.Decay = Color3.fromRGB(22, 30, 58)
		terrainClouds.Color = Color3.fromRGB(78, 92, 128)
		colorCorr.Brightness = -0.02
	else
		atmosphere.Color = Color3.fromRGB(186, 226, 255)
		atmosphere.Decay = Color3.fromRGB(142, 196, 248)
		terrainClouds.Color = Color3.fromRGB(246, 250, 255)
		colorCorr.Brightness = 0
	end
end

Workspace:GetAttributeChangedSignal("WorldWeather"):Connect(function()
	local nextW = tostring(Workspace:GetAttribute("WorldWeather") or "Clear")
	if nextW ~= activeWorldWeather then
		activeWorldWeather = nextW
		applyDayNightLighting(nightModeEnabled)
	end
end)

local function applyGraphicsQuality(quality: Types.GraphicsQuality)
	currentQuality = quality
	forceRefreshCull = true
	if quality == "Low" then
		pcall(function() Lighting.GlobalShadows = false end)
		pcall(function()
			Lighting.EnvironmentDiffuseScale = 0.45
			Lighting.EnvironmentSpecularScale = 0.10
		end)
		atmosphere.Density = 0.22
		atmosphere.Offset = 0.16
		atmosphere.Haze = 0.25
		atmosphere.Glare = 0
		terrainClouds.Enabled = false
		pcall(function()
			Workspace.Terrain.WaterWaveSize = 0
			Workspace.Terrain.WaterReflectance = 0
		end)
		colorCorr.Enabled = true
		colorCorr.Brightness = if nightModeEnabled then -0.02 else 0
		colorCorr.Contrast = 0.09
		colorCorr.Saturation = 0.18
		-- Keep BloomEffect enabled with Intensity=0 so Roblox doesn't fall back to strong default Neon bloom
		bloom.Enabled = true
		bloom.Intensity = 0
		bloom.Size = 0
		bloom.Threshold = 4
		sunRays.Enabled = false
		depthOfField.Enabled = false
		ambientEmitter.Enabled = false
	elseif quality == "Medium" then
		pcall(function() Lighting.GlobalShadows = true end)
		pcall(function()
			Lighting.EnvironmentDiffuseScale = 0.62
			Lighting.EnvironmentSpecularScale = 0.35
		end)
		atmosphere.Density = 0.15
		atmosphere.Offset = 0.26
		atmosphere.Haze = 0.15
		atmosphere.Glare = 0.14
		terrainClouds.Enabled = true
		terrainClouds.Cover = 0.46
		terrainClouds.Density = 0.44
		pcall(function()
			Workspace.Terrain.WaterWaveSize = 0.08
			Workspace.Terrain.WaterReflectance = 0.35
		end)
		colorCorr.Enabled = true
		colorCorr.Brightness = if nightModeEnabled then -0.02 else 0
		colorCorr.Contrast = 0.12
		colorCorr.Saturation = 0.24
		bloom.Enabled = true
		bloom.Intensity = 0.20
		bloom.Size = 18
		bloom.Threshold = 1.85
		sunRays.Enabled = false
		depthOfField.Enabled = false
		ambientEmitter.Enabled = false
	else -- High
		pcall(function() Lighting.GlobalShadows = true end)
		pcall(function()
			Lighting.EnvironmentDiffuseScale = 0.72
			Lighting.EnvironmentSpecularScale = 0.42
		end)
		atmosphere.Density = 0.12
		atmosphere.Offset = 0.30
		atmosphere.Haze = 0.12
		atmosphere.Glare = 0.16
		terrainClouds.Enabled = true
		terrainClouds.Cover = 0.52
		terrainClouds.Density = 0.48
		pcall(function()
			Workspace.Terrain.WaterWaveSize = 0.15
			Workspace.Terrain.WaterReflectance = 0.65
		end)
		colorCorr.Enabled = true
		colorCorr.Brightness = if nightModeEnabled then -0.02 else 0
		colorCorr.Contrast = 0.14
		colorCorr.Saturation = 0.28
		bloom.Enabled = true
		bloom.Intensity = 0.24
		bloom.Size = 20
		bloom.Threshold = 1.80
		sunRays.Enabled = true
		sunRays.Intensity = 0.03
		sunRays.Spread = 0.24
		depthOfField.Enabled = dofUserEnabled
		depthOfField.FocusDistance = 68
		depthOfField.InFocusRadius = 115
		depthOfField.NearIntensity = 0
		depthOfField.FarIntensity = 0.22
		ambientEmitter.Enabled = true
	end
end

applyGraphicsQuality("Medium")
applyDayNightLighting(nightModeEnabled)

local function reconcileOverride(attrName: string, serverVal: any)
	local ov = localPlayer:GetAttribute(attrName)
	if ov ~= nil then
		if serverVal == ov then
			localPlayer:SetAttribute(attrName, nil)
		else
			return ov
		end
	end
	return serverVal
end

local disableVFXEnabled = false

local function applyPotatoVFXSweep(disabled: boolean)
	local gw = Workspace:FindFirstChild("GameWorld")
	local targets: { Instance } = { Lighting }
	if gw then
		table.insert(targets, gw)
	end
	for _, rootInst in ipairs(targets) do
		for _, d in ipairs(rootInst:GetDescendants()) do
			if
				d:IsA("ParticleEmitter")
				or d:IsA("Trail")
				or d:IsA("Beam")
				or d:IsA("Fire")
				or d:IsA("Smoke")
				or d:IsA("Sparkles")
				or d:IsA("BloomEffect")
				or d:IsA("SunRaysEffect")
			then
				local vfxInst: any = d
				if disabled then
					if d:GetAttribute("_OrigVfxEnabled") == nil then
						d:SetAttribute("_OrigVfxEnabled", vfxInst.Enabled == true)
					end
					vfxInst.Enabled = false
				else
					local orig = d:GetAttribute("_OrigVfxEnabled")
					if type(orig) == "boolean" then
						vfxInst.Enabled = orig
						d:SetAttribute("_OrigVfxEnabled", nil)
					end
				end
			end
		end
	end
end

Remotes.Get("ProfileSync").OnClientEvent:Connect(function(profile)
	if type(profile) == "table" and type(profile.settings) == "table" then
		local prevLow = lowVFXEnabled
		local prevDisable = disableVFXEnabled
		local serverDisable = ((profile.settings :: any).disableVFX == true)
		disableVFXEnabled = reconcileOverride("LocalOverride_disableVFX", serverDisable) == true
		lowVFXEnabled = (profile.settings.lowVFX == true) or disableVFXEnabled
		local serverQ = profile.settings.graphicsQuality
		local serverDof = ((profile.settings :: any).depthOfFieldEnabled ~= false)
		local nextQ = reconcileOverride("LocalOverride_graphicsQuality", serverQ)
		local nextDof = reconcileOverride("LocalOverride_depthOfFieldEnabled", serverDof) == true
		local q: Types.GraphicsQuality = if nextQ == "Low" or nextQ == "Medium" or nextQ == "High" then nextQ else currentQuality
		if q ~= currentQuality or nextDof ~= dofUserEnabled then
			dofUserEnabled = nextDof
			applyGraphicsQuality(q)
		elseif lowVFXEnabled ~= prevLow then
			forceRefreshCull = true
		end
		if disableVFXEnabled ~= prevDisable then
			applyPotatoVFXSweep(disableVFXEnabled)
			forceRefreshCull = true
		end
		local serverNight = ((profile.settings :: any).nightMode == true)
		local nextNight = reconcileOverride("LocalOverride_nightMode", serverNight) == true
		if nextNight ~= nightModeEnabled then
			applyDayNightLighting(nextNight)
		end
	end
end)

localPlayer:GetAttributeChangedSignal("LocalOverride_nightMode"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_nightMode")
	if type(ov) == "boolean" and ov ~= nightModeEnabled then
		applyDayNightLighting(ov)
	end
end)

localPlayer:GetAttributeChangedSignal("Setting_nightMode"):Connect(function()
	if localPlayer:GetAttribute("LocalOverride_nightMode") ~= nil then
		return
	end
	local val = (localPlayer:GetAttribute("Setting_nightMode") == true)
	if val ~= nightModeEnabled then
		applyDayNightLighting(val)
	end
end)

localPlayer:GetAttributeChangedSignal("LocalOverride_disableVFX"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_disableVFX")
	if type(ov) == "boolean" and ov ~= disableVFXEnabled then
		disableVFXEnabled = ov
		if ov then
			lowVFXEnabled = true
		end
		applyPotatoVFXSweep(disableVFXEnabled)
		forceRefreshCull = true
	end
end)

localPlayer:GetAttributeChangedSignal("LocalOverride_graphicsQuality"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_graphicsQuality")
	if ov == "Low" or ov == "Medium" or ov == "High" then
		applyGraphicsQuality(ov)
	end
end)

localPlayer:GetAttributeChangedSignal("LocalOverride_depthOfFieldEnabled"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_depthOfFieldEnabled")
	if type(ov) == "boolean" and ov ~= dofUserEnabled then
		dofUserEnabled = ov
		applyGraphicsQuality(currentQuality)
	end
end)

-- One-time shadow/touch pass optimization + streaming-safe render distance & VFX registries
local function stripDecorPartCost(d: Instance, keepLargeShadow: boolean?)
	if d:IsA("BasePart") then
		local keepShadow = (keepLargeShadow == true)
			and d.Transparency == 0
			and d.Material ~= Enum.Material.Neon
			and math.max(d.Size.X, d.Size.Y, d.Size.Z) > 8.0
		if not keepShadow then
			d.CastShadow = false
		end
		d.CanQuery = false
		d.CanTouch = false
	end
end

local INTERACTIVE_NAME_PATTERNS = {
	"pad", "zone", "trigger", "anchor", "portal", "barrier", "hitbox",
	"door", "button", "prompt", "click", "treadmill", "cash", "collector",
	"paddock", "spawn", "stand", "shop", "fuse", "merge", "sell", "rebirth",
}

local function isLikelyInteractivePart(part: BasePart): boolean
	if part:FindFirstChildOfClass("ProximityPrompt") or part:FindFirstChildOfClass("ClickDetector") then
		return true
	end
	if part:GetAttribute("ZoneId") ~= nil or part:GetAttribute("Interactive") == true or part:GetAttribute("PlotIndex") ~= nil then
		return true
	end
	local lowerName = string.lower(part.Name)
	for _, pat in ipairs(INTERACTIVE_NAME_PATTERNS) do
		if string.find(lowerName, pat, 1, true) then
			return true
		end
	end
	return false
end

local function sanitizeStaticDecorTouch(container: Instance, allowDisableQuery: boolean)
	local processed = 0
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("BasePart") and d.Anchored and not isLikelyInteractivePart(d) then
			if d.CanTouch then
				d.CanTouch = false
			end
			if allowDisableQuery and d.CanQuery and not d.CanCollide then
				d.CanQuery = false
			end
		end
		processed += 1
		if processed >= 250 then
			processed = 0
			task.wait()
		end
	end
end

local function bindWorldFxInstance(d: Instance, isSky: boolean)
	local cls = d.ClassName
	if cls ~= "PointLight" and cls ~= "SpotLight" and cls ~= "SurfaceLight" and cls ~= "ParticleEmitter" then
		return
	end
	local parent = d.Parent
	if not parent or not parent:IsA("BasePart") then
		return
	end
	if cls == "ParticleEmitter" then
		trackedWorldEmitters[d :: ParticleEmitter] = {
			host = parent,
			isStandZone = (d.Name == "StandZoneVFX"),
			isSky = isSky,
		}
	else
		trackedWorldLights[d :: Light] = { host = parent, isSky = isSky }
	end
end

local function watchFxContainer(container: Instance, isSky: boolean)
	task.spawn(function()
		local n = 0
		for _, d in ipairs(container:GetDescendants()) do
			bindWorldFxInstance(d, isSky)
			n += 1
			if n >= 500 then
				n = 0
				task.wait()
			end
		end
	end)
	container.DescendantAdded:Connect(function(d)
		bindWorldFxInstance(d, isSky)
	end)
	container.DescendantRemoving:Connect(function(d)
		local cls = d.ClassName
		if cls == "ParticleEmitter" then
			trackedWorldEmitters[d :: ParticleEmitter] = nil
		elseif cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" then
			trackedWorldLights[d :: Light] = nil
		end
	end)
end

local function setEntryHidden(entry: StreamPropEntry, hidden: boolean)
	if entry.hidden == hidden then return end
	entry.hidden = hidden
	local mod = if hidden then 1 else 0
	local inst = entry.inst
	if not inst.Parent then return end
	if inst:IsA("BasePart") then
		inst.LocalTransparencyModifier = mod
	else
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = mod
			end
		end
	end
end

local function isAlwaysVisibleLandmark(inst: Instance): boolean
	local n = inst.Name
	return n == "ColossalHorizonVolcano"
		or n == "VolcanoCraterLandmark"
		or string.find(n, "HorizonVolcano", 1, true) ~= nil
end

local function registerStreamProp(bucket: { [Instance]: StreamPropEntry }, inst: Instance, stripBigParts: boolean)
	if bucket[inst] or isAlwaysVisibleLandmark(inst) then
		return
	end
	local anchorPart: BasePart? = nil
	local staticPos = Vector3.zero
	local isSmallClutter = false
	local keepLargeShadow = not stripBigParts

	if inst:IsA("BasePart") then
		anchorPart = inst
		staticPos = inst.Position
		isSmallClutter = math.max(inst.Size.X, inst.Size.Y, inst.Size.Z) <= 12.0
		stripDecorPartCost(inst, keepLargeShadow)
	elseif inst:IsA("Model") then
		anchorPart = inst.PrimaryPart
		local okBox, cf, sz = pcall(function() return inst:GetBoundingBox() end)
		if okBox and cf and sz then
			if not anchorPart then
				staticPos = cf.Position
			else
				staticPos = anchorPart.Position
			end
			isSmallClutter = math.max(sz.X, sz.Y, sz.Z) <= 12.0
		elseif anchorPart then
			staticPos = anchorPart.Position
		end
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") then
				stripDecorPartCost(d, keepLargeShadow)
				if not anchorPart then
					anchorPart = d
					staticPos = d.Position
				end
			end
		end
	else
		return
	end

	local entry: StreamPropEntry = {
		inst = inst,
		anchorPart = anchorPart,
		staticPos = staticPos,
		isSmallClutter = isSmallClutter,
		hidden = false,
		conn = nil,
	}

	-- StreamingEnabled-safe: strip cost on late-streamed BaseParts without retaining strong BasePart caches
	if inst:IsA("Model") then
		entry.conn = inst.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") then
				stripDecorPartCost(d, keepLargeShadow)
				if not entry.anchorPart or not entry.anchorPart.Parent then
					entry.anchorPart = d
					entry.staticPos = d.Position
				end
				if entry.hidden then
					d.LocalTransparencyModifier = 1
				end
			end
		end)
	end

	bucket[inst] = entry
end

local function unregisterStreamProp(bucket: { [Instance]: StreamPropEntry }, inst: Instance)
	local entry = bucket[inst]
	if entry then
		if entry.conn then
			entry.conn:Disconnect()
			entry.conn = nil
		end
		bucket[inst] = nil
	end
end

local watchedPropFolders: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function watchStreamPropFolder(folder: Instance, bucket: { [Instance]: StreamPropEntry }, stripBigParts: boolean)
	if watchedPropFolders[folder] then
		return
	end
	watchedPropFolders[folder] = true
	for _, ch in ipairs(folder:GetChildren()) do
		registerStreamProp(bucket, ch, stripBigParts)
	end
	folder.ChildAdded:Connect(function(ch)
		registerStreamProp(bucket, ch, stripBigParts)
	end)
	folder.ChildRemoved:Connect(function(ch)
		unregisterStreamProp(bucket, ch)
	end)
end

task.spawn(function()
	local gw = Workspace:WaitForChild("GameWorld", 15)
	if not gw then return end

	local hub = gw:FindFirstChild("SanctuaryHub") or gw:WaitForChild("SanctuaryHub", 10)
	if hub then
		watchFxContainer(hub, false)
		task.spawn(function()
			for _, subName in ipairs({ "HubPerimeterNature", "HubCliffEdges", "PlotTerritoryFences" }) do
				local sub = hub:FindFirstChild(subName)
				if sub then
					sanitizeStaticDecorTouch(sub, true)
				end
			end
			local plotsFolder = hub:FindFirstChild("Plots")
			if plotsFolder then
				sanitizeStaticDecorTouch(plotsFolder, false)
			end
		end)
	end

	local biomesFolder = gw:FindFirstChild("Biomes")
	if biomesFolder then
		watchFxContainer(biomesFolder, false)
		task.spawn(function()
			sanitizeStaticDecorTouch(biomesFolder, false)
		end)
		local biomeCfgById: { [string]: Types.BiomeDefinition } = {}
		for _, b in ipairs(BiomeConfig) do
			biomeCfgById[b.id] = b
		end
		local boundBiomeFolders: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
		local function bindBiomeModel(bModel: Instance)
			if boundBiomeFolders[bModel] or not (bModel:IsA("Folder") or bModel:IsA("Model")) then
				return
			end
			boundBiomeFolders[bModel] = true
			local bDef = biomeCfgById[bModel.Name]
			local function onDecorFound(decor: Instance)
				if not streamingEnabled and bDef and bModel:IsA("Folder") then
					biomeCache[bDef.id] = {
						model = bModel,
						decor = if decor:IsA("Folder") then decor else nil,
						zStart = bDef.zStart,
						zEnd = bDef.zEnd,
						centerZ = (bDef.zStart + bDef.zEnd) * 0.5,
						visible = true,
					}
				end
				-- Keep shadows on big trunks/canopies (>8 studs), strip all small clutter shadows/touch/query!
				watchStreamPropFolder(decor, streamedDecorProps, false)
			end
			local decor = bModel:FindFirstChild("CuratedDecor")
			if decor then
				onDecorFound(decor)
			end
			bModel.ChildAdded:Connect(function(ch)
				if ch.Name == "CuratedDecor" then
					onDecorFound(ch)
				end
			end)
		end
		for _, ch in ipairs(biomesFolder:GetChildren()) do
			bindBiomeModel(ch)
			task.wait()
		end
		biomesFolder.ChildAdded:Connect(bindBiomeModel)
	end

	local skyFolder = gw:FindFirstChild("SkyIslands")
	if skyFolder then
		watchFxContainer(skyFolder, true)
		watchStreamPropFolder(skyFolder, streamedSkyProps, true)
		if not streamingEnabled then
			for _, ch in ipairs(skyFolder:GetChildren()) do
				if ch:IsA("Model") and ch.PrimaryPart and not isAlwaysVisibleLandmark(ch) then
					table.insert(skyIslandCache, {
						inst = ch,
						z = ch.PrimaryPart.Position.Z,
						visible = true,
					})
				end
			end
		end
	end

	local brushedFolder = gw:FindFirstChild("BrushedDecor")
	if brushedFolder then
		watchStreamPropFolder(brushedFolder, streamedDecorProps, false)
		if not streamingEnabled then
			for _, prop in ipairs(brushedFolder:GetChildren()) do
				local zPos: number? = nil
				if prop:IsA("BasePart") then
					zPos = prop.Position.Z
				elseif prop:IsA("Model") then
					local okBox, cf = pcall(function() return prop:GetBoundingBox() end)
					if okBox and cf then
						zPos = cf.Position.Z
					end
				end
				if zPos then
					table.insert(brushedDecorCache, {
						inst = prop,
						z = zPos,
						visible = true,
					})
				end
			end
		end
	end
	worldShadowOptimized = true
	forceRefreshCull = true
end)

local hiddenPropCount = 0
local accum = 0
local cullAccum = 0
local visualCullAccum = 0
RunService.Heartbeat:Connect(function(dt: number)
	accum += dt
	cullAccum += dt
	visualCullAccum += dt

	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local refPos: Vector3? = nil
	if root and root:IsA("BasePart") then
		refPos = root.Position
	else
		local cam = Workspace.CurrentCamera
		if cam then
			refPos = cam.CFrame.Position
		end
	end

	-- Predictive Sliding-Window Area Render ONLY when StreamingEnabled is OFF
	if not streamingEnabled and decorCacheRoot and cullAccum >= 0.25 and worldShadowOptimized then
		cullAccum = 0
		local posZ = if refPos then refPos.Z else 0
		local velZ = if root and root:IsA("BasePart") then root.AssemblyLinearVelocity.Z else 0
		local predZ = posZ + math.clamp(velZ * 1.6, -260, 260)

		local loadHalfSpan = if currentQuality == "High" then 560 elseif currentQuality == "Medium" then 440 else 260
		local unloadHalfSpan = loadHalfSpan + 95
		local skySpan = if currentQuality == "High" then 1150 elseif currentQuality == "Medium" then 520 else 0

		local gw = Workspace:FindFirstChild("GameWorld")
		local gwSky = if gw then gw:FindFirstChild("SkyIslands") else nil
		if gwSky then
			for _, sky in ipairs(skyIslandCache) do
				local dZ = math.abs(sky.z - predZ)
				if not sky.visible and skySpan > 0 and dZ <= skySpan then
					sky.inst.Parent = gwSky
					sky.visible = true
				elseif sky.visible and (skySpan == 0 or dZ > (skySpan + 120)) then
					sky.inst.Parent = decorCacheRoot
					sky.visible = false
				end
			end
		end

		local gwBrushed = if gw then gw:FindFirstChild("BrushedDecor") else nil
		if gwBrushed then
			for _, bp in ipairs(brushedDecorCache) do
				local dZ = math.abs(bp.z - predZ)
				if not bp.visible and dZ <= loadHalfSpan then
					bp.inst.Parent = gwBrushed
					bp.visible = true
				elseif bp.visible and dZ > (loadHalfSpan + 160) then
					bp.inst.Parent = decorCacheRoot
					bp.visible = false
				end
			end
		end

		for _, entry in pairs(biomeCache) do
			if entry.decor then
				local distToSpan = 0
				if predZ < entry.zStart then
					distToSpan = entry.zStart - predZ
				elseif predZ > entry.zEnd then
					distToSpan = predZ - entry.zEnd
				end
				if not entry.visible and distToSpan <= loadHalfSpan then
					entry.decor.Parent = entry.model
					entry.visible = true
					break
				elseif entry.visible and distToSpan > unloadHalfSpan then
					entry.decor.Parent = decorCacheRoot
					entry.visible = false
					break
				end
			end
		end
	end

	-- Streaming-Safe Render Distance Visual Culling via LocalTransparencyModifier (preserves Roblox stream-out!)
	-- When StreamingEnabled is ON, let Roblox native Streaming manage decor on Medium/High to avoid GPU static render-cluster rebuild spikes!
	if refPos and (forceRefreshCull or visualCullAccum >= 0.45) then
		visualCullAccum = 0
		local applyAllNow = forceRefreshCull
		local budget = if applyAllNow then 40 else 10
		local processedAll = true

		for inst, entry in pairs(streamedSkyProps) do
			if not inst.Parent then
				if entry.hidden then hiddenPropCount = math.max(0, hiddenPropCount - 1) end
				unregisterStreamProp(streamedSkyProps, inst)
			else
				local wantHidden: boolean
				if currentQuality == "Low" then
					wantHidden = true
				elseif currentQuality == "High" or streamingEnabled then
					wantHidden = false
				else
					local pPos = if entry.anchorPart and entry.anchorPart.Parent then entry.anchorPart.Position else entry.staticPos
					local dist = (pPos - refPos).Magnitude
					local cutoff = if entry.hidden then MEDIUM_SKY_RENDER_DIST else (MEDIUM_SKY_RENDER_DIST + RENDER_HYSTERESIS)
					wantHidden = dist > cutoff
				end
				if wantHidden ~= entry.hidden then
					setEntryHidden(entry, wantHidden)
					hiddenPropCount = math.max(0, hiddenPropCount + (if wantHidden then 1 else -1))
					budget -= 1
					if budget <= 0 then
						processedAll = false
						break
					end
				end
			end
		end

		if budget > 0 then
			local cullDecorByDist = (currentQuality == "Low") or (not streamingEnabled)
			local largeDist = if currentQuality == "Low" then LOW_DECOR_RENDER_DIST elseif currentQuality == "Medium" then MEDIUM_DECOR_RENDER_DIST else nil
			local clutterDist = if currentQuality == "Low" then LOW_CLUTTER_RENDER_DIST elseif currentQuality == "Medium" then MEDIUM_CLUTTER_RENDER_DIST else HIGH_CLUTTER_RENDER_DIST
			for inst, entry in pairs(streamedDecorProps) do
				if not inst.Parent then
					if entry.hidden then hiddenPropCount = math.max(0, hiddenPropCount - 1) end
					unregisterStreamProp(streamedDecorProps, inst)
				else
					local wantHidden = false
					if cullDecorByDist then
						local baseDist = if entry.isSmallClutter then clutterDist else largeDist
						if baseDist ~= nil then
							local pPos = if entry.anchorPart and entry.anchorPart.Parent then entry.anchorPart.Position else entry.staticPos
							local dist = (pPos - refPos).Magnitude
							local cutoff = if entry.hidden then baseDist else (baseDist + RENDER_HYSTERESIS)
							wantHidden = dist > cutoff
						end
					end
					if wantHidden ~= entry.hidden then
						setEntryHidden(entry, wantHidden)
						hiddenPropCount = math.max(0, hiddenPropCount + (if wantHidden then 1 else -1))
						budget -= 1
						if budget <= 0 then
							processedAll = false
							break
						end
					end
				end
			end
		end
		if applyAllNow and not processedAll then
			-- Continue smoothly on next tick without blocking one frame!
			visualCullAccum = 0.45
		end
	end

	if not forceRefreshCull and accum < 0.40 then return end
	accum = 0
	forceRefreshCull = false

	if refPos then
		-- Global distance culling for PointLights & ParticleEmitters across Hub, Biomes & SkyIslands
		for light, info in pairs(trackedWorldLights) do
			if not light.Parent or not info.host.Parent then
				trackedWorldLights[light] = nil
			elseif currentQuality == "Low" or info.isSky then
				light.Enabled = false
			else
				local maxLightDist = if currentQuality == "High" then 150 else 100
				light.Enabled = ((info.host.Position - refPos).Magnitude <= maxLightDist)
			end
		end

		local lowParticleMode = (currentQuality == "Low") or lowVFXEnabled
		for emitter, info in pairs(trackedWorldEmitters) do
			if not emitter.Parent or not info.host.Parent then
				trackedWorldEmitters[emitter] = nil
			elseif lowParticleMode then
				emitter.Enabled = info.isStandZone and ((info.host.Position - refPos).Magnitude <= 85)
			else
				local maxEmitDist = if currentQuality == "High"
					then (if info.isSky then 220 else 175)
					else (if info.isSky then 155 else 125)
				emitter.Enabled = ((info.host.Position - refPos).Magnitude <= maxEmitDist)
			end
		end

		local z = refPos.Z
		local biomeId = "PineWoods"
		local moodId = "Hub"
		if z > GameConfig.WORLD.SAFE_ZONE_Z_MAX then
			for _, b in ipairs(BiomeConfig) do
				if z >= b.zStart and z <= b.zEnd then
					biomeId = b.id
					moodId = b.id
					break
				end
			end
			if moodId == "Hub" then
				moodId = "PineWoods"
			end
		end

		if activeWorldWeather == "Clear" and not nightModeEnabled then
			local targetMood = BIOME_MOODS[moodId] or BIOME_MOODS.Hub
			if moodId ~= settledMoodId or not moodConverged then
				settledMoodId = moodId
				atmosphere.Color = atmosphere.Color:Lerp(targetMood.atmoColor, 0.35)
				atmosphere.Decay = atmosphere.Decay:Lerp(targetMood.atmoDecay, 0.35)
				colorCorr.TintColor = colorCorr.TintColor:Lerp(targetMood.tint, 0.35)
				local d1 = math.abs(atmosphere.Color.R - targetMood.atmoColor.R)
					+ math.abs(atmosphere.Color.G - targetMood.atmoColor.G)
					+ math.abs(atmosphere.Color.B - targetMood.atmoColor.B)
				local d2 = math.abs(colorCorr.TintColor.R - targetMood.tint.R)
					+ math.abs(colorCorr.TintColor.G - targetMood.tint.G)
					+ math.abs(colorCorr.TintColor.B - targetMood.tint.B)
				if d1 < 0.015 and d2 < 0.015 then
					atmosphere.Color = targetMood.atmoColor
					atmosphere.Decay = targetMood.atmoDecay
					colorCorr.TintColor = targetMood.tint
					moodConverged = true
				else
					moodConverged = false
				end
			end
		end

		if currentQuality ~= "High" or lowVFXEnabled then
			ambientEmitter.Enabled = false
			return
		end

		ambientAnchor.CFrame = CFrame.new(refPos + Vector3.new(0, 16, 0))
		ambientEmitter.Color = ColorSequence.new(BIOME_VFX_COLORS[biomeId] or Color3.new(1, 1, 1))
		ambientEmitter.Enabled = (z > GameConfig.WORLD.SAFE_ZONE_Z_MAX - 20)
	end
end)
