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
local trackedHubLights: { [PointLight]: BasePart } = {}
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

-- Crisp sunlit voxel daylight palette with soft sky-blue aerial perspective matching biome references
pcall(function()
	Lighting.Brightness = 1.85
	Lighting.ExposureCompensation = -0.06
	Lighting.Ambient = Color3.fromRGB(108, 124, 146)
	Lighting.OutdoorAmbient = Color3.fromRGB(128, 148, 174)
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.28
	Lighting.ClockTime = 14.8
end)

local atmosphere: Atmosphere = ensureEffect("Atmosphere", "GameAtmosphere")
atmosphere.Density = 0.17
atmosphere.Offset = 0.22
atmosphere.Color = Color3.fromRGB(196, 230, 255)
atmosphere.Decay = Color3.fromRGB(164, 206, 246)
atmosphere.Glare = 0.12
atmosphere.Haze = 0.45

local terrainClouds = Workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
terrainClouds.Cover = 0.52
terrainClouds.Density = 0.48
terrainClouds.Color = Color3.fromRGB(244, 249, 255)
terrainClouds.Parent = Workspace.Terrain

local colorCorr: ColorCorrectionEffect = ensureEffect("ColorCorrectionEffect", "GameColorCorrection")
colorCorr.Saturation = 0.14
colorCorr.Contrast = 0.06
colorCorr.Brightness = -0.02

local bloom: BloomEffect = ensureEffect("BloomEffect", "GameBloom")
bloom.Intensity = 0.10
bloom.Size = 14
bloom.Threshold = 2.40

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

local function applyGraphicsQuality(quality: Types.GraphicsQuality)
	currentQuality = quality
	if quality == "Low" then
		pcall(function() Lighting.GlobalShadows = false end)
		atmosphere.Glare = 0
		colorCorr.Enabled = true
		colorCorr.Brightness = -0.02
		colorCorr.Contrast = 0.06
		colorCorr.Saturation = 0.08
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
		atmosphere.Glare = 0.12
		colorCorr.Enabled = true
		colorCorr.Brightness = -0.02
		colorCorr.Contrast = 0.06
		colorCorr.Saturation = 0.14
		bloom.Enabled = true
		bloom.Intensity = 0.10
		bloom.Size = 14
		bloom.Threshold = 2.40
		sunRays.Enabled = false
		depthOfField.Enabled = dofUserEnabled
		depthOfField.FocusDistance = 58
		depthOfField.InFocusRadius = 96
		depthOfField.NearIntensity = 0
		depthOfField.FarIntensity = 0.16
		ambientEmitter.Enabled = false
	else -- High
		pcall(function() Lighting.GlobalShadows = true end)
		atmosphere.Glare = 0.12
		colorCorr.Enabled = true
		colorCorr.Brightness = -0.02
		colorCorr.Contrast = 0.06
		colorCorr.Saturation = 0.18
		bloom.Enabled = true
		bloom.Intensity = 0.16
		bloom.Size = 14
		bloom.Threshold = 2.40
		sunRays.Enabled = true
		sunRays.Intensity = 0.02
		sunRays.Spread = 0.20
		depthOfField.Enabled = dofUserEnabled
		depthOfField.FocusDistance = 68
		depthOfField.InFocusRadius = 115
		depthOfField.NearIntensity = 0
		depthOfField.FarIntensity = 0.24
		ambientEmitter.Enabled = true
	end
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

Remotes.Get("ProfileSync").OnClientEvent:Connect(function(profile)
	if type(profile) == "table" and type(profile.settings) == "table" then
		lowVFXEnabled = (profile.settings.lowVFX == true)
		local serverQ = profile.settings.graphicsQuality
		local serverDof = ((profile.settings :: any).depthOfFieldEnabled ~= false)
		local nextQ = reconcileOverride("LocalOverride_graphicsQuality", serverQ)
		local nextDof = reconcileOverride("LocalOverride_depthOfFieldEnabled", serverDof) == true
		local q: Types.GraphicsQuality = if nextQ == "Low" or nextQ == "Medium" or nextQ == "High" then nextQ else currentQuality
		if q ~= currentQuality or nextDof ~= dofUserEnabled then
			dofUserEnabled = nextDof
			applyGraphicsQuality(q)
		end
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

-- One-time shadow pass optimization + register biome decor buckets cleanly in staggered yields
local function stripDecorPartCost(d: Instance)
	if d:IsA("BasePart") then
		d.CastShadow = false
		d.CanQuery = false
		d.CanTouch = false
	end
end

local function bindHubLight(d: Instance)
	if d:IsA("PointLight") and d.Parent and d.Parent:IsA("BasePart") then
		trackedHubLights[d] = d.Parent
	end
end

task.spawn(function()
	local gw = Workspace:WaitForChild("GameWorld", 15)
	if not gw then return end

	local hub = gw:FindFirstChild("SanctuaryHub") or gw:WaitForChild("SanctuaryHub", 10)
	if hub then
		for _, d in ipairs(hub:GetDescendants()) do
			bindHubLight(d)
		end
		hub.DescendantAdded:Connect(bindHubLight)
		hub.DescendantRemoving:Connect(function(d)
			if d:IsA("PointLight") then
				trackedHubLights[d] = nil
			end
		end)
	end

	local biomesFolder = gw:FindFirstChild("Biomes")
	if not biomesFolder then return end

	for _, b in ipairs(BiomeConfig) do
		local bModel = biomesFolder:FindFirstChild(b.id)
		if bModel and bModel:IsA("Folder") then
			local decor = bModel:FindFirstChild("CuratedDecor")
			if not streamingEnabled then
				biomeCache[b.id] = {
					model = bModel,
					decor = if decor and decor:IsA("Folder") then decor else nil,
					zStart = b.zStart,
					zEnd = b.zEnd,
					centerZ = (b.zStart + b.zEnd) * 0.5,
					visible = true,
				}
			end
			-- Disable redundant shadows/query cost on small decorative leaves/rocks for smooth High Graphics FPS
			if decor then
				for _, d in ipairs(decor:GetDescendants()) do
					stripDecorPartCost(d)
				end
				decor.DescendantAdded:Connect(stripDecorPartCost)
			end
			task.wait()
		end
	end

	if not streamingEnabled then
		local skyFolder = gw:FindFirstChild("SkyIslands")
		if skyFolder then
			for _, ch in ipairs(skyFolder:GetChildren()) do
				if ch:IsA("Model") and ch.PrimaryPart then
					table.insert(skyIslandCache, {
						inst = ch,
						z = ch.PrimaryPart.Position.Z,
						visible = true,
					})
				end
			end
		end
	end

	-- Optimize & optionally register Brushtool 2.1 painted props in Workspace.GameWorld.BrushedDecor
	local brushedFolder = gw:FindFirstChild("BrushedDecor")
	if brushedFolder then
		local function optimizeBrushedProp(prop: Instance)
			local zPos: number? = nil
			if prop:IsA("BasePart") then
				zPos = prop.Position.Z
				if prop.Size.Magnitude < 28 then
					stripDecorPartCost(prop)
				end
			elseif prop:IsA("Model") then
				if not streamingEnabled then
					local okBox, cf = pcall(function() return prop:GetBoundingBox() end)
					if okBox and cf then
						zPos = cf.Position.Z
					end
				end
				for _, d in ipairs(prop:GetDescendants()) do
					if d:IsA("BasePart") and d.Size.Magnitude < 28 then
						stripDecorPartCost(d)
					end
				end
			end
			if zPos and not streamingEnabled then
				table.insert(brushedDecorCache, {
					inst = prop,
					z = zPos,
					visible = true,
				})
			end
		end
		for _, prop in ipairs(brushedFolder:GetChildren()) do
			optimizeBrushedProp(prop)
		end
		brushedFolder.ChildAdded:Connect(optimizeBrushedProp)
	end
	worldShadowOptimized = true
end)

local accum = 0
local cullAccum = 0
RunService.Heartbeat:Connect(function(dt: number)
	accum += dt
	cullAccum += dt

	-- Predictive Sliding-Window Area Render ONLY when StreamingEnabled is OFF
	if not streamingEnabled and decorCacheRoot and cullAccum >= 0.25 and worldShadowOptimized then
		cullAccum = 0
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local posZ = if root and root:IsA("BasePart") then root.Position.Z else 0
		local velZ = if root and root:IsA("BasePart") then root.AssemblyLinearVelocity.Z else 0
		local predZ = posZ + math.clamp(velZ * 1.6, -260, 260)

		local loadHalfSpan = if currentQuality == "High" then 560 elseif currentQuality == "Medium" then 440 else 300
		local unloadHalfSpan = loadHalfSpan + 95
		local skySpan = if currentQuality == "High" then 1150 elseif currentQuality == "Medium" then 900 else 650

		local gw = Workspace:FindFirstChild("GameWorld")
		local gwSky = if gw then gw:FindFirstChild("SkyIslands") else nil
		if gwSky then
			for _, sky in ipairs(skyIslandCache) do
				local dZ = math.abs(sky.z - predZ)
				if not sky.visible and dZ <= skySpan then
					sky.inst.Parent = gwSky
					sky.visible = true
				elseif sky.visible and dZ > (skySpan + 120) then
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

	if accum < 0.45 then return end
	accum = 0

	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		-- Toggle cached SanctuaryHub PointLights without per-tick GetDescendants() scans
		local camPos = root.Position
		for light, hostPart in pairs(trackedHubLights) do
			if not light.Parent or not hostPart.Parent then
				trackedHubLights[light] = nil
			else
				light.Enabled = (currentQuality ~= "Low") and ((hostPart.Position - camPos).Magnitude <= 220)
			end
		end

		if currentQuality ~= "High" or lowVFXEnabled then
			ambientEmitter.Enabled = false
			return
		end

		ambientAnchor.CFrame = CFrame.new(root.Position + Vector3.new(0, 16, 0))
		local z = root.Position.Z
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
