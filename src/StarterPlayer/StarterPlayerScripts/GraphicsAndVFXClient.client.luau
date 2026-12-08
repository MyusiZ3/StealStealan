--!strict
-- GraphicsAndVFXClient.client.luau
-- Lightweight Graphics Enhancer (ColorCorrection, Bloom, SunRays, & Ambient Biome Particles)
-- Controlled by Profile.settings.graphicsQuality ("Low" | "Medium" | "High")

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local EnvironmentController = require(ReplicatedStorage.Modules.WorldEvents.EnvironmentController)
local WorldEventController = require(ReplicatedStorage.Modules.WorldEvents.WorldEventController)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local localPlayer = Players.LocalPlayer
local currentQuality: Types.GraphicsQuality = "Medium"
local lowVFXEnabled = false
local disableShadowsEnabled = (localPlayer:GetAttribute("Setting_disableShadows") == true)
local dofUserEnabled = true
local reducedMotionEnabled = (localPlayer:GetAttribute("Setting_reducedMotion") == true)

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

local disableVFXEnabled = false

EnvironmentController.Init()
WorldEventController.Start()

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

local LOW_DECOR_RENDER_DIST = 210
local LOW_CLUTTER_RENDER_DIST = 130
local MEDIUM_DECOR_RENDER_DIST = 260
local MEDIUM_CLUTTER_RENDER_DIST = 175
local HIGH_CLUTTER_RENDER_DIST = 220
local MEDIUM_SKY_RENDER_DIST = 340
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

local function resolveInitialSkyMode(): Types.SkyMode
	local sm = tostring(localPlayer:GetAttribute("Setting_skyMode") or "")
	if sm == "Day" or sm == "Sunset" or sm == "Night" then
		return sm :: Types.SkyMode
	end
	if localPlayer:GetAttribute("Setting_nightMode") == true then
		return "Night"
	end
	return "Sunset"
end

local currentSkyMode: Types.SkyMode = resolveInitialSkyMode()

local lowCullDecorSeeded = false
local decorFoldersToWatch: { Instance } = {}
local registerStreamProp: (bucket: { [Instance]: StreamPropEntry }, inst: Instance, stripBigParts: boolean) -> ()

local function syncEnvironmentAndEvents()
	WorldEventController.SetUserSettings({
		skyMode = currentSkyMode,
		graphicsQuality = currentQuality,
		disableVFX = disableVFXEnabled,
		lowVFX = lowVFXEnabled,
		disableShadows = disableShadowsEnabled,
		depthOfFieldEnabled = dofUserEnabled,
		reducedMotion = reducedMotionEnabled,
	})
end

local function applyGraphicsQuality(quality: Types.GraphicsQuality)
	currentQuality = quality
	forceRefreshCull = true
	if quality == "Low" then
		ambientEmitter.Enabled = false
		if streamingEnabled and not lowCullDecorSeeded then
			lowCullDecorSeeded = true
			task.spawn(function()
				local n = 0
				for _, f in ipairs(decorFoldersToWatch) do
					if f.Parent then
						for _, ch in ipairs(f:GetChildren()) do
							if currentQuality ~= "Low" then
								lowCullDecorSeeded = false
								return
							end
							registerStreamProp(streamedDecorProps, ch, false)
							n += 1
							if n >= 80 then
								n = 0
								task.wait()
							end
						end
					end
				end
				forceRefreshCull = true
			end)
		end
	elseif quality == "Medium" then
		ambientEmitter.Enabled = false
	else
		ambientEmitter.Enabled = not disableVFXEnabled
	end
	syncEnvironmentAndEvents()
end

applyGraphicsQuality("Medium")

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

local function applyPotatoVFXSweep(disabled: boolean)
	if disabled then
		ambientEmitter.Enabled = false
	else
		ambientEmitter.Enabled = (currentQuality == "High")
	end

	local gw = Workspace:FindFirstChild("GameWorld")
	if gw then
		for _, d in ipairs(gw:GetDescendants()) do
			if
				d:IsA("ParticleEmitter")
				or d:IsA("Trail")
				or d:IsA("Beam")
				or d:IsA("Fire")
				or d:IsA("Smoke")
				or d:IsA("Sparkles")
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

	syncEnvironmentAndEvents()
end

Remotes.Get("ProfileSync").OnClientEvent:Connect(function(profile)
	if type(profile) == "table" and type(profile.settings) == "table" then
		local prevLow = lowVFXEnabled
		local prevDisable = disableVFXEnabled
		local serverDisable = ((profile.settings :: any).disableVFX == true)
		disableVFXEnabled = reconcileOverride("LocalOverride_disableVFX", serverDisable) == true
		lowVFXEnabled = (profile.settings.lowVFX == true) or disableVFXEnabled
		local prevDisableShadows = disableShadowsEnabled
		local serverDisableShadows = ((profile.settings :: any).disableShadows == true)
		disableShadowsEnabled = reconcileOverride("LocalOverride_disableShadows", serverDisableShadows) == true
		local serverReducedMotion = ((profile.settings :: any).reducedMotion == true)
		reducedMotionEnabled = reconcileOverride("LocalOverride_reducedMotion", serverReducedMotion) == true
		local serverQ = profile.settings.graphicsQuality
		local serverDof = ((profile.settings :: any).depthOfFieldEnabled ~= false)
		local nextQ = reconcileOverride("LocalOverride_graphicsQuality", serverQ)
		local nextDof = reconcileOverride("LocalOverride_depthOfFieldEnabled", serverDof) == true
		local q: Types.GraphicsQuality = if nextQ == "Low" or nextQ == "Medium" or nextQ == "High" then nextQ else currentQuality
		if q ~= currentQuality or nextDof ~= dofUserEnabled or disableShadowsEnabled ~= prevDisableShadows then
			dofUserEnabled = nextDof
			applyGraphicsQuality(q)
		elseif lowVFXEnabled ~= prevLow then
			forceRefreshCull = true
		end
		if disableVFXEnabled ~= prevDisable then
			applyPotatoVFXSweep(disableVFXEnabled)
			forceRefreshCull = true
		end
		local serverSkyRaw = (profile.settings :: any).skyMode
		local serverSky: Types.SkyMode = if serverSkyRaw == "Day" or serverSkyRaw == "Sunset" or serverSkyRaw == "Night"
			then serverSkyRaw
			elseif (profile.settings :: any).nightMode == true then "Night"
			else "Sunset"
		local nextSky = reconcileOverride("LocalOverride_skyMode", serverSky)
		local resolvedSky: Types.SkyMode = if nextSky == "Day" or nextSky == "Sunset" or nextSky == "Night" then nextSky else serverSky
		currentSkyMode = resolvedSky
		syncEnvironmentAndEvents()
	end
end)

localPlayer:GetAttributeChangedSignal("LocalOverride_skyMode"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_skyMode")
	if (ov == "Day" or ov == "Sunset" or ov == "Night") and ov ~= currentSkyMode then
		currentSkyMode = ov
		syncEnvironmentAndEvents()
	end
end)

localPlayer:GetAttributeChangedSignal("Setting_skyMode"):Connect(function()
	if localPlayer:GetAttribute("LocalOverride_skyMode") ~= nil then
		return
	end
	local val = localPlayer:GetAttribute("Setting_skyMode")
	if (val == "Day" or val == "Sunset" or val == "Night") and val ~= currentSkyMode then
		currentSkyMode = val
		syncEnvironmentAndEvents()
	end
end)

localPlayer:GetAttributeChangedSignal("LocalOverride_disableVFX"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_disableVFX")
	if type(ov) == "boolean" and ov ~= disableVFXEnabled then
		disableVFXEnabled = ov
		lowVFXEnabled = ov
		applyPotatoVFXSweep(disableVFXEnabled)
		forceRefreshCull = true
	end
end)

localPlayer:GetAttributeChangedSignal("LocalOverride_lowVFX"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_lowVFX")
	if type(ov) == "boolean" and ov ~= lowVFXEnabled then
		lowVFXEnabled = ov
		forceRefreshCull = true
		syncEnvironmentAndEvents()
	end
end)

localPlayer:GetAttributeChangedSignal("LocalOverride_reducedMotion"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_reducedMotion")
	if type(ov) == "boolean" and ov ~= reducedMotionEnabled then
		reducedMotionEnabled = ov
		syncEnvironmentAndEvents()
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

local function syncDisableShadowsState(val: boolean)
	if disableShadowsEnabled ~= val then
		disableShadowsEnabled = val
		syncEnvironmentAndEvents()
	end
end

localPlayer:GetAttributeChangedSignal("LocalOverride_disableShadows"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_disableShadows")
	if type(ov) == "boolean" then
		syncDisableShadowsState(ov)
	end
end)

localPlayer:GetAttributeChangedSignal("Setting_disableShadows"):Connect(function()
	if localPlayer:GetAttribute("LocalOverride_disableShadows") ~= nil then
		return
	end
	syncDisableShadowsState(localPlayer:GetAttribute("Setting_disableShadows") == true)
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

registerStreamProp = function(bucket: { [Instance]: StreamPropEntry }, inst: Instance, stripBigParts: boolean)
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
		-- Avoid synchronous GetBoundingBox() stalls during biome StreamingEnabled bursts
		anchorPart = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
		if anchorPart then
			staticPos = anchorPart.Position
			local okSz, worldSize = pcall(function() return inst:GetExtentsSize() end)
			if okSz and typeof(worldSize) == "Vector3" then
				isSmallClutter = math.max(worldSize.X, worldSize.Y, worldSize.Z) <= 12.0
			else
				isSmallClutter = math.max(anchorPart.Size.X, anchorPart.Size.Y, anchorPart.Size.Z) <= 12.0
			end
		end
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") then
				stripDecorPartCost(d, keepLargeShadow)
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
	if bucket == streamedDecorProps then
		table.insert(decorFoldersToWatch, folder)
	end

	local keepLargeShadow = not stripBigParts
	local function needsCullBucket(): boolean
		if bucket == streamedSkyProps then
			return (not streamingEnabled) or (currentQuality ~= "High")
		end
		return (not streamingEnabled) or (currentQuality == "Low")
	end

	-- Fast container-level BasePart stripping (avoids 100s of per-model DescendantAdded connections on biome stream-in)
	folder.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			stripDecorPartCost(d, keepLargeShadow)
		end
	end)

	task.spawn(function()
		local n = 0
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("BasePart") then
				stripDecorPartCost(d, keepLargeShadow)
			end
			n += 1
			if n >= 300 then
				n = 0
				task.wait()
			end
		end
	end)

	if needsCullBucket() then
		for _, ch in ipairs(folder:GetChildren()) do
			registerStreamProp(bucket, ch, stripBigParts)
		end
	end
	folder.ChildAdded:Connect(function(ch)
		if needsCullBucket() then
			registerStreamProp(bucket, ch, stripBigParts)
		end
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

	-- Velocity-predicted lookahead anchor so sprinting at 150-215 WS unhides props & lights BEFORE arrival!
	local predRefPos: Vector3? = refPos
	if refPos and root and root:IsA("BasePart") then
		local v = root.AssemblyLinearVelocity
		local flatV = Vector3.new(v.X, 0, v.Z)
		local spd = flatV.Magnitude
		if spd > 28 then
			predRefPos = refPos + (flatV / spd) * math.clamp(spd * 1.25, 40, 260)
		end
	end

	-- Streaming-Safe Render Distance Visual Culling via LocalTransparencyModifier (preserves Roblox stream-out!)
	-- When StreamingEnabled is ON, let Roblox native Streaming manage decor on Medium/High to avoid GPU static render-cluster rebuild spikes!
	if refPos and (forceRefreshCull or visualCullAccum >= 0.15) then
		visualCullAccum = 0
		local applyAllNow = forceRefreshCull
		local budget = if applyAllNow then 60 else 36
		local processedAll = true
		local lookPos = predRefPos or refPos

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
					local dist = math.min((pPos - refPos).Magnitude, (pPos - lookPos).Magnitude)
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
							local dist = math.min((pPos - refPos).Magnitude, (pPos - lookPos).Magnitude)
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
			visualCullAccum = 0.15
		end
	end

	if not forceRefreshCull and accum < 0.25 then return end
	accum = 0
	forceRefreshCull = false

	if refPos then
		local lookPos = predRefPos or refPos
		-- Global distance culling for PointLights & ParticleEmitters across Hub, Biomes & SkyIslands
		for light, info in pairs(trackedWorldLights) do
			if not light.Parent or not info.host.Parent then
				trackedWorldLights[light] = nil
			elseif currentQuality == "Low" or info.isSky then
				light.Enabled = false
			else
				local maxLightDist = if currentQuality == "High" then 150 else 100
				local d = math.min((info.host.Position - refPos).Magnitude, (info.host.Position - lookPos).Magnitude)
				light.Enabled = (d <= maxLightDist)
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
				local d = math.min((info.host.Position - refPos).Magnitude, (info.host.Position - lookPos).Magnitude)
				emitter.Enabled = (d <= maxEmitDist)
			end
		end

		if currentQuality ~= "High" or lowVFXEnabled then
			ambientEmitter.Enabled = false
			return
		end

		ambientAnchor.CFrame = CFrame.new(refPos + Vector3.new(0, 16, 0))
		local z = refPos.Z
		local biomeId = "PineWoods"
		for _, b in ipairs(BiomeConfig) do
			if z >= b.zStart and z <= b.zEnd then
				biomeId = b.id
				break
			end
		end
		ambientEmitter.Color = ColorSequence.new(BIOME_VFX_COLORS[biomeId] or Color3.new(1, 1, 1))
		ambientEmitter.Enabled = (z > GameConfig.WORLD.SAFE_ZONE_Z_MAX - 20)
	end
end)

-- ============================================================================
-- CRATE REFRESH METEOR RAIN VFX (Plays across Biomes while Cooldown Gate is CLOSED)
-- ============================================================================
do
	local METEOR_POOL_SIZE = 14
	local IMPACT_POOL_SIZE = 14
	local METEOR_COLORS = {
		Color3.fromRGB(255, 212, 68),  -- Legendary Gold
		Color3.fromRGB(72, 224, 255),  -- Starlight Cyan
		Color3.fromRGB(194, 108, 255), -- Cosmic Violet
		Color3.fromRGB(92, 255, 148),  -- Emerald Jade
		Color3.fromRGB(255, 118, 52),  -- Magma Amber
	}

	local meteorFolder: Folder? = nil
	local function ensureMeteorFolder(): Folder
		if meteorFolder and meteorFolder.Parent then
			return meteorFolder
		end
		local f = Instance.new("Folder")
		f.Name = "ClientGateMeteorVFX"
		f.Parent = Workspace
		meteorFolder = f
		return f
	end

	type MeteorSlot = {
		part: Part,
		trail: Trail,
		active: boolean,
		pos: Vector3,
		vel: Vector3,
		endY: number,
		color: Color3,
		spin: number,
	}
	type ImpactSlot = {
		ring: Part,
		active: boolean,
		pos: Vector3,
		age: number,
		dur: number,
		maxDiam: number,
	}

	local meteorPool: { MeteorSlot } = {}
	local impactPool: { ImpactSlot } = {}
	local meteorPoolsBuilt = false

	local function ensureMeteorPools()
		if meteorPoolsBuilt then
			return
		end
		meteorPoolsBuilt = true
		local folder = ensureMeteorFolder()
		for i = 1, METEOR_POOL_SIZE do
			local p = Instance.new("Part")
			p.Name = "RefreshMeteor_" .. i
			p.Size = Vector3.new(2.2, 2.2, 2.2)
			p.Material = Enum.Material.Neon
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.CFrame = CFrame.new(0, -500, 0)

			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, 0.9, 0)
			a0.Parent = p
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, -0.9, 0)
			a1.Parent = p

			local tr = Instance.new("Trail")
			tr.Attachment0 = a0
			tr.Attachment1 = a1
			tr.Lifetime = 0.52
			tr.MinLength = 0.25
			tr.LightEmission = 1
			tr.FaceCamera = true
			tr.WidthScale = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.0),
				NumberSequenceKeypoint.new(0.6, 0.45),
				NumberSequenceKeypoint.new(1, 0),
			})
			tr.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(1, 1),
			})
			tr.Enabled = false
			tr.Parent = p
			p.Parent = folder

			meteorPool[i] = {
				part = p,
				trail = tr,
				active = false,
				pos = Vector3.zero,
				vel = Vector3.zero,
				endY = 1,
				color = METEOR_COLORS[1],
				spin = 0,
			}
		end

		for i = 1, IMPACT_POOL_SIZE do
			local ring = Instance.new("Part")
			ring.Name = "MeteorImpactRing_" .. i
			ring.Shape = Enum.PartType.Cylinder
			ring.Size = Vector3.new(0.28, 3, 3)
			ring.Material = Enum.Material.Neon
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanQuery = false
			ring.CanTouch = false
			ring.CastShadow = false
			ring.Transparency = 1
			ring.CFrame = CFrame.new(0, -500, 0) * CFrame.Angles(0, 0, math.rad(90))
			ring.Parent = folder

			impactPool[i] = {
				ring = ring,
				active = false,
				pos = Vector3.zero,
				age = 0,
				dur = 0.48,
				maxDiam = 14,
			}
		end
	end

	local meteorRainActive = false
	local activeMeteorCount = 0
	local activeImpactCount = 0
	local spawnAccum = 0
	local meteorBulkParts: { BasePart } = {}
	local meteorBulkCFs: { CFrame } = {}

	local function triggerImpactBurst(hitPos: Vector3, col: Color3)
		for _, imp in ipairs(impactPool) do
			if not imp.active then
				imp.active = true
				imp.pos = hitPos
				imp.age = 0
				imp.dur = 0.45 + math.random() * 0.22
				imp.maxDiam = 11 + math.random() * 9
				imp.ring.Color = col
				imp.ring.Size = Vector3.new(0.28, 2.2, 2.2)
				imp.ring.Transparency = 0.12
				imp.ring.CFrame = CFrame.new(hitPos) * CFrame.Angles(0, 0, math.rad(90))
				activeImpactCount += 1
				return
			end
		end
	end

	local function spawnOneMeteor()
		ensureMeteorPools()
		local cap = if (currentQuality == "Low" or lowVFXEnabled) then 7 else METEOR_POOL_SIZE
		if activeMeteorCount >= cap then
			return
		end
		local slot: MeteorSlot? = nil
		for _, m in ipairs(meteorPool) do
			if not m.active then
				slot = m
				break
			end
		end
		if not slot then
			return
		end

		-- Target visible biome ground beyond the gate (focused on PineWoods & MangroveSwamp vista + deeper biomes)
		local targetZ = if math.random() < 0.72
			then math.random(168, 520)
			else math.random(521, 1180)
		local targetX = math.random(-92, 92)
		local startY = math.random(175, 245)
		local startX = targetX + math.random(-55, -22)
		local startZ = targetZ - math.random(45, 95)
		local fallDur = 0.85 + math.random() * 0.48
		local startPos = Vector3.new(startX, startY, startZ)
		local endPos = Vector3.new(targetX, 0.8, targetZ)
		local vel = (endPos - startPos) / fallDur
		local col = METEOR_COLORS[math.random(1, #METEOR_COLORS)]
		local sc = 1.6 + math.random() * 1.4

		slot.active = true
		slot.pos = startPos
		slot.vel = vel
		slot.endY = endPos.Y
		slot.color = col
		slot.spin = math.random() * 6.28
		slot.part.Size = Vector3.new(sc, sc, sc * 1.45)
		slot.part.Color = col
		slot.trail.Color = ColorSequence.new(Color3.new(1, 1, 1), col)
		slot.trail.Enabled = false
		slot.part.CFrame = CFrame.lookAt(startPos, endPos)
		slot.trail:Clear()
		slot.trail.Enabled = true
		activeMeteorCount += 1
	end

	local function setMeteorRainActive(isActive: boolean)
		meteorRainActive = isActive
		if isActive then
			ensureMeteorPools()
			-- Initial burst of 4 meteors so the sky comes alive right as the gate slams shut
			if not disableVFXEnabled then
				for _ = 1, 4 do
					spawnOneMeteor()
				end
			end
		end
	end

	Remotes.Get("BiomeWaveSync").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		setMeteorRainActive(payload.phase == "RESETTING")
	end)

	task.spawn(function()
		local gw = Workspace:FindFirstChild("GameWorld") or Workspace:WaitForChild("GameWorld", 10)
		local hub = if gw then (gw:FindFirstChild("SanctuaryHub") or gw:WaitForChild("SanctuaryHub", 10)) else nil
		local gate = if hub then hub:FindFirstChild("SanctuaryResetGate3D") else nil
		if gate and gate:GetAttribute("IsClosed") == true then
			setMeteorRainActive(true)
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		if not meteorRainActive and activeMeteorCount == 0 and activeImpactCount == 0 then
			return
		end

		if meteorRainActive and not disableVFXEnabled then
			spawnAccum += dt
			local interval = if (currentQuality == "Low" or lowVFXEnabled) then 0.30 else 0.14
			if spawnAccum >= interval then
				spawnAccum = 0
				spawnOneMeteor()
			end
		else
			spawnAccum = 0
		end

		local bulkN = 0
		if activeMeteorCount > 0 then
			table.clear(meteorBulkParts)
			table.clear(meteorBulkCFs)
			for _, m in ipairs(meteorPool) do
				if m.active then
					m.pos += m.vel * dt
					m.spin += dt * 7.5
					if m.pos.Y <= m.endY then
						m.active = false
						activeMeteorCount = math.max(0, activeMeteorCount - 1)
						m.trail.Enabled = false
						m.trail:Clear()
						bulkN += 1
						meteorBulkParts[bulkN] = m.part
						meteorBulkCFs[bulkN] = CFrame.new(0, -500, 0)
						if not disableVFXEnabled then
							triggerImpactBurst(Vector3.new(m.pos.X, m.endY + 0.15, m.pos.Z), m.color)
						end
					else
						bulkN += 1
						meteorBulkParts[bulkN] = m.part
						meteorBulkCFs[bulkN] = CFrame.lookAt(m.pos, m.pos + m.vel) * CFrame.Angles(0, 0, m.spin)
					end
				end
			end
			if bulkN > 0 then
				Workspace:BulkMoveTo(meteorBulkParts, meteorBulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end

		if activeImpactCount > 0 then
			for _, imp in ipairs(impactPool) do
				if imp.active then
					imp.age += dt
					local alpha = math.clamp(imp.age / imp.dur, 0, 1)
					if alpha >= 1 then
						imp.active = false
						activeImpactCount = math.max(0, activeImpactCount - 1)
						imp.ring.Transparency = 1
						imp.ring.CFrame = CFrame.new(0, -500, 0) * CFrame.Angles(0, 0, math.rad(90))
					else
						local easeOut = 1 - math.pow(1 - alpha, 2.2)
						local d = 2.2 + (imp.maxDiam - 2.2) * easeOut
						imp.ring.Size = Vector3.new(0.24, d, d)
						imp.ring.Transparency = 0.14 + alpha * 0.86
					end
				end
			end
		end
	end)
end

-- World Event storm/aurora/blood moon visuals are handled centrally by WorldEvents.WorldEventController & Effects/*.luau.
