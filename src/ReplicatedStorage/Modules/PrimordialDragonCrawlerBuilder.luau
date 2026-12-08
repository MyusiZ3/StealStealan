--!strict
-- PrimordialDragonCrawlerBuilder.luau
-- Builds the Tier 14 Primordial Armored Dragon Crawler ("Primordial Dragon Crawler")
-- exported from Draghon_Car.blend with Crimson-Obsidian-Violet sculpted dragon prow,
-- 10 synchronized rotating gear roadwheels inside heavy armored tank treads, animated shocks,
-- levitating & spinning Astrolabe Amethyst Crystal, rich Crimson-Violet Primordial VFX suite,
-- dual rear energy beams/trails, and 8-track VEHICLE_PRIMORDIAL SoundGroup SFX.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Decoder = require(script.Parent.DragonBlender.BlenderDragonBuilder)
local geometry = script.Parent:WaitForChild("PrimordialDragonCrawlerGeometry") :: ModuleScript

local Builder = {}

export type BuildOptions = {
	forViewport: boolean?,
	lowVFX: boolean?,
}

local TEMPLATE_NAME = "PrimordialDragonCrawlerTemplate"
local READY_ATTR = "PrimordialDragonCrawlerReady"

local TEX_SIGIL_OUTER = "rbxassetid://16618677089"
local TEX_SIGIL_INNER = "rbxassetid://93858335764593"
local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_LIGHTNING_BEAM = "rbxassetid://136218893343214"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"
local TEX_NOS_FLAME_FLIP = "rbxassetid://12782553831"
local TEX_NOS_SMOKE = "rbxassetid://17087884204"

local C_CRIMSON = Color3.fromRGB(255, 42, 68)
local C_VIOLET = Color3.fromRGB(168, 52, 255)
local C_MAGENTA = Color3.fromRGB(238, 108, 255)
local C_GOLD = Color3.fromRGB(248, 192, 54)
local C_CORE_WHITE = Color3.fromRGB(255, 238, 255)

local localCachedTemplate: Model? = nil
local localBuildFailed = false
local isBuildingLocal = false

local CRAWLER_SIZE_MULTIPLIER = 1.10

local function applyCrawlerMaterials(model: Model)
	for _, mesh in model:GetDescendants() do
		if not mesh:IsA("MeshPart") then continue end
		local isBrake = mesh:FindFirstAncestor("BrakeLights") ~= nil
		local luminous = isBrake or mesh.Material == Enum.Material.Neon
			or mesh.Name == "Neon" or mesh.Name:sub(-5) == "_Neon"
			or mesh:FindFirstAncestor("FloatCrystal_Crown") ~= nil
		local painted = mesh.Name == "Body_Paint"
		local trim = mesh.Name == "Body_Trim"
		mesh.Material = if luminous then Enum.Material.Neon
			elseif trim then Enum.Material.Metal
			elseif painted then Enum.Material.SmoothPlastic
			else Enum.Material.Plastic
		mesh.Reflectance = if trim then 0.11 elseif painted then 0.025 else 0
		-- EditableMesh vertex colors already contain the palette. White avoids dimming the amethyst a second time.
		mesh.Color = Color3.new(1, 1, 1)
		if luminous then
			mesh.Transparency = 0
			mesh.CastShadow = false
		end
		if not isBrake then
			mesh:SetAttribute("MeshPulse", nil)
			mesh:SetAttribute("VisorNeon", nil)
			mesh:SetAttribute("CoilNeon", nil)
		end
	end
end

local function buildRawCrawler(): Model
	local model = Decoder.BuildFromGeometry(geometry)
	model.Name = TEMPLATE_NAME
	model:SetAttribute("VehicleStyle", "PrimordialDragonCrawler")
	model:SetAttribute("VehicleRarity", "Primordial")
	model:SetAttribute("IsBlenderMesh", true)
	model:SetAttribute("IsTrackedCrawler", true)
	-- Broad plum tank tracks rest strictly at Y = 0.00; Cockpit bucket seat top is Y = 2.18, Z = +0.33
	model:SetAttribute("ExactMinWheelY", 0)
	model:SetAttribute("SeatHeightOffset", 2.18)
	model:SetAttribute("SeatOffsetZ", -0.33)
	model:SetAttribute("SeatHipBonusR15", 0.48)
	model:SetAttribute("SeatHipR6", 1.08)
	applyCrawlerMaterials(model)
	return model
end

function Builder.PrebuildServerTemplate(): Model?
	if not (RunService:IsRunning() and RunService:IsServer()) then
		return nil
	end
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	if not prefabs then
		prefabs = Instance.new("Folder")
		prefabs.Name = "Prefabs"
		prefabs.Parent = ReplicatedStorage
	end

	local existing = prefabs:FindFirstChild(TEMPLATE_NAME)
	if existing then
		if existing:IsA("Model") and existing:GetAttribute("BuiltInLiveSession") == true then
			ReplicatedStorage:SetAttribute(READY_ATTR, true)
			return existing
		end
		existing:Destroy()
	end

	local ok, result = pcall(buildRawCrawler)
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		result:SetAttribute("BuiltInLiveSession", true)
		result.Parent = prefabs
		localCachedTemplate = result
		ReplicatedStorage:SetAttribute(READY_ATTR, true)
		return result
	else
		warn("[PrimordialDragonCrawlerBuilder] PrebuildServerTemplate failed:", result)
		ReplicatedStorage:SetAttribute(READY_ATTR, false)
		return nil
	end
end

local function findLiveReplicatedTemplate(): Model?
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	local replicated = if prefabs then prefabs:FindFirstChild(TEMPLATE_NAME) else nil
	if replicated and replicated:IsA("Model") and replicated:GetAttribute("BuiltInLiveSession") == true then
		return replicated
	end
	return nil
end

function Builder.IsViewportReady(): boolean
	return findLiveReplicatedTemplate() ~= nil or localCachedTemplate ~= nil
end

local function getOrBuildTemplate(): Model
	local liveTpl = findLiveReplicatedTemplate()
	if liveTpl then
		return liveTpl
	end

	if RunService:IsRunning() and RunService:IsClient() then
		if ReplicatedStorage:GetAttribute(READY_ATTR) == nil then
			local deadline = os.clock() + 6.0
			while os.clock() < deadline do
				local r = findLiveReplicatedTemplate()
				if r then
					return r
				end
				if ReplicatedStorage:GetAttribute(READY_ATTR) ~= nil then
					break
				end
				task.wait(0.05)
			end
			local r2 = findLiveReplicatedTemplate()
			if r2 then
				return r2
			end
		end
	end

	if localCachedTemplate then
		return localCachedTemplate
	end
	while isBuildingLocal do
		task.wait(0.03)
		if localCachedTemplate then
			return localCachedTemplate
		end
		if localBuildFailed then
			error("[PrimordialDragonCrawlerBuilder] Local template build failed")
		end
	end

	isBuildingLocal = true
	local ok, result = pcall(buildRawCrawler)
	isBuildingLocal = false
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		localCachedTemplate = result
		return result
	else
		localBuildFailed = true
		error("[PrimordialDragonCrawlerBuilder] Build failed: " .. tostring(result))
	end
end

local function makeAtt(parent: BasePart, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = parent
	return a
end

local function attachRuntimeVFXAndSounds(model: Model, def: any, sc: number, lowVFX: boolean)
	local base = model.PrimaryPart
	if not base then
		return
	end
	local chassis = model:FindFirstChild("Chassis") or model

	-- The vehicle controller drives these recognized lights and turns them off in Low VFX.
	local function addAmethystLight(parent: Instance, name: string, range: number, brightness: number)
		local light = Instance.new("PointLight")
		light.Name = name
		light.Color = Color3.fromRGB(190, 95, 255)
		light.Range = range * sc
		light.Brightness = if lowVFX then 0 else brightness
		light.Shadows = false
		light.Parent = parent
	end
	for _, side in { -1, 1 } do
		local eye = makeAtt(base, if side < 0 then "LeftAmethystEye" else "RightAmethystEye",
			Vector3.new(side * 0.92, 1.14, -4.72) * sc)
		addAmethystLight(eye, "DragonEyeLight", 2.7, 1.15)
	end
	local crown = model:FindFirstChild("FloatCrystal_Crown", true)
	if crown and crown:IsA("Model") and crown.PrimaryPart then
		addAmethystLight(crown.PrimaryPart, "HaloCosmicLight", 4.6, 1.35)
	end

	-- RootPart center is at (0, 1.32*sc, 0); attachments are local to RootPart.
	-- 1. Idle Primordial Arcane Ground Sigil (elevated cleanly above road surface so it never clips underneath!)
	local sigilAtt = makeAtt(base, "IdleSigilAttachment", Vector3.new(0, -1.00 * sc, 0))
	local sigilOuter = Instance.new("ParticleEmitter")
	sigilOuter.Name = "IdleMagicCircleOuter"
	sigilOuter.Texture = TEX_SIGIL_OUTER
	sigilOuter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	sigilOuter.EmissionDirection = Enum.NormalId.Top
	sigilOuter.Rate = 1.25
	sigilOuter.Lifetime = NumberRange.new(1.5, 1.5)
	sigilOuter.Speed = NumberRange.new(0.01, 0.01)
	sigilOuter.RotSpeed = NumberRange.new(28, 28)
	sigilOuter.LockedToPart = true
	sigilOuter.LightEmission = 0.92
	sigilOuter.LightInfluence = 0
	sigilOuter.Color = ColorSequence.new(C_VIOLET, C_CRIMSON)
	sigilOuter.Size = NumberSequence.new(10.8 * sc)
	sigilOuter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.35),
		NumberSequenceKeypoint.new(0.82, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	sigilOuter.Parent = sigilAtt

	local sigilInner = Instance.new("ParticleEmitter")
	sigilInner.Name = "IdleMagicCircleInner"
	sigilInner.Texture = TEX_SIGIL_INNER
	sigilInner.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	sigilInner.EmissionDirection = Enum.NormalId.Top
	sigilInner.Rate = 1.15
	sigilInner.Lifetime = NumberRange.new(1.6, 1.6)
	sigilInner.Speed = NumberRange.new(0.01, 0.01)
	sigilInner.RotSpeed = NumberRange.new(-42, -42)
	sigilInner.LockedToPart = true
	sigilInner.LightEmission = 0.95
	sigilInner.LightInfluence = 0
	sigilInner.Color = ColorSequence.new(C_MAGENTA, C_GOLD)
	sigilInner.Size = NumberSequence.new(7.4 * sc)
	sigilInner.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.42),
		NumberSequenceKeypoint.new(0.82, 0.42),
		NumberSequenceKeypoint.new(1, 1),
	})
	sigilInner.Parent = sigilAtt

	local idleMotes = Instance.new("ParticleEmitter")
	idleMotes.Name = "IdleCosmicMotes"
	idleMotes.Texture = TEX_SPARK_STAR
	idleMotes.EmissionDirection = Enum.NormalId.Top
	idleMotes.Rate = if lowVFX then 5 else 12
	idleMotes.Lifetime = NumberRange.new(1.0, 1.8)
	idleMotes.Speed = NumberRange.new(1.4 * sc, 3.2 * sc)
	idleMotes.SpreadAngle = Vector2.new(65, 65)
	idleMotes.LightEmission = 0.95
	idleMotes.Color = ColorSequence.new(C_MAGENTA, C_GOLD)
	idleMotes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24 * sc),
		NumberSequenceKeypoint.new(0.5, 0.38 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	idleMotes.Transparency = NumberSequence.new(0.25, 1)
	idleMotes.Parent = sigilAtt

	-- 2. Halo Astrolabe Crystal Orbiting Sparks + Lighting
	local haloAtt = makeAtt(base, "HaloCrystalLightAtt", Vector3.new(0, 3.98 * sc, 3.08 * sc))
	local haloOrbit = Instance.new("ParticleEmitter")
	haloOrbit.Name = "HaloOrbitParticles"
	haloOrbit.Texture = TEX_SPARK_STAR
	haloOrbit.Rate = if lowVFX then 5 else 11
	haloOrbit.Lifetime = NumberRange.new(0.65, 1.25)
	haloOrbit.Speed = NumberRange.new(1.1 * sc, 2.8 * sc)
	haloOrbit.SpreadAngle = Vector2.new(180, 180)
	haloOrbit.LightEmission = 0.60
	haloOrbit.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_MAGENTA),
		ColorSequenceKeypoint.new(0.5, C_VIOLET),
		ColorSequenceKeypoint.new(1, C_GOLD),
	})
	haloOrbit.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22 * sc),
		NumberSequenceKeypoint.new(0.4, 0.36 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	haloOrbit.Transparency = NumberSequence.new(0.32, 1)
	haloOrbit.Parent = haloAtt

	-- 3. Dragon Maw Energy Mist & Blazing Dragon Eye Sparks + Headlight
	local mouthAtt = makeAtt(base, "DragonMouthAtt", Vector3.new(0, 0.45 * sc, -4.75 * sc))
	local mouthVfx = Instance.new("ParticleEmitter")
	mouthVfx.Name = "DragonMouthEnergy"
	mouthVfx.Texture = TEX_CORE_GLOW
	mouthVfx.EmissionDirection = Enum.NormalId.Front
	mouthVfx.Rate = if lowVFX then 2 else 4
	mouthVfx.Lifetime = NumberRange.new(0.30, 0.55)
	mouthVfx.Speed = NumberRange.new(1.8 * sc, 4.2 * sc)
	mouthVfx.SpreadAngle = Vector2.new(20, 16)
	mouthVfx.LightEmission = 0.65
	mouthVfx.Color = ColorSequence.new(C_VIOLET, C_CRIMSON)
	mouthVfx.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.30 * sc),
		NumberSequenceKeypoint.new(0.5, 0.55 * sc),
		NumberSequenceKeypoint.new(1, 0.08 * sc),
	})
	mouthVfx.Transparency = NumberSequence.new(0.60, 1)
	mouthVfx.Parent = mouthAtt

	-- Dual Glowing Dragon Eyes (matching Tier 13 Primordial Void Dragon: EyeGlare Billboard + EyeLight + EyeEmberVFX!)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local eyeNode = Instance.new("Part")
		eyeNode.Name = "EyeGlow_" .. tag
		eyeNode.Size = Vector3.new(0.18 * sc, 0.14 * sc, 0.14 * sc)
		eyeNode.CFrame = base.CFrame * CFrame.new(side * 1.00 * sc, (2.48 - 1.32) * sc, -4.68 * sc)
		eyeNode.Transparency = 1
		eyeNode.Anchored = true
		eyeNode.CanCollide = false
		eyeNode.CanQuery = false
		eyeNode.CanTouch = false
		eyeNode.Massless = true
		eyeNode.CastShadow = false
		eyeNode:SetAttribute("BaseTransparency", 1)
		eyeNode.Parent = chassis

		local eyeEmber = Instance.new("ParticleEmitter")
		eyeEmber.Name = "EyeEmberVFX"
		eyeEmber.Texture = TEX_SPARK_STAR
		eyeEmber.EmissionDirection = Enum.NormalId.Back
		eyeEmber.Rate = if lowVFX then 0 else 7
		eyeEmber.Lifetime = NumberRange.new(0.24, 0.44)
		eyeEmber.Speed = NumberRange.new(1.2 * sc, 2.8 * sc)
		eyeEmber.SpreadAngle = Vector2.new(24, 18)
		eyeEmber.Acceleration = Vector3.new(0, 2.0 * sc, 0)
		eyeEmber.LightEmission = 1
		eyeEmber.LightInfluence = 0
		eyeEmber.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CORE_WHITE),
			ColorSequenceKeypoint.new(0.4, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		eyeEmber.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22 * sc),
			NumberSequenceKeypoint.new(0.6, 0.12 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
		eyeEmber.Transparency = NumberSequence.new(0.08, 1)
		eyeEmber.Enabled = not lowVFX
		eyeEmber.Parent = eyeNode
	end

	-- 4. Track Ground Kickup, Speed Streaks, Track Trails, Wing Trails & Plasma Arc Beams
	local wakeAtt = makeAtt(base, "RearWakeAttachment", Vector3.new(0, -1.05 * sc, 4.15 * sc))
	local driveSparks = Instance.new("ParticleEmitter")
	driveSparks.Name = "DriveGroundParticles"
	driveSparks.Texture = TEX_NOS_SMOKE
	driveSparks.EmissionDirection = Enum.NormalId.Back
	driveSparks.Orientation = Enum.ParticleOrientation.FacingCamera
	driveSparks.Rate = 0
	driveSparks.Lifetime = NumberRange.new(0.38, 0.72)
	driveSparks.Speed = NumberRange.new(6.0 * sc, 13.0 * sc)
	driveSparks.SpreadAngle = Vector2.new(42, 22)
	driveSparks.Drag = 2.2
	driveSparks.LightEmission = 0.55
	driveSparks.Color = ColorSequence.new(C_VIOLET, C_CRIMSON)
	driveSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.48 * sc),
		NumberSequenceKeypoint.new(1, 1.45 * sc),
	})
	driveSparks.Transparency = NumberSequence.new(0.45, 1)
	driveSparks.Enabled = false
	driveSparks.Parent = wakeAtt

	local speedStreaks = Instance.new("ParticleEmitter")
	speedStreaks.Name = "HighSpeedStreaks"
	speedStreaks.Texture = TEX_CORE_GLOW
	speedStreaks.EmissionDirection = Enum.NormalId.Back
	speedStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	speedStreaks.Rotation = NumberRange.new(-90, -90)
	speedStreaks.Rate = 0
	speedStreaks.Lifetime = NumberRange.new(0.18, 0.34)
	speedStreaks.Speed = NumberRange.new(16 * sc, 28 * sc)
	speedStreaks.SpreadAngle = Vector2.new(20, 14)
	speedStreaks.LightEmission = 0.95
	speedStreaks.Color = ColorSequence.new(C_CORE_WHITE, C_CRIMSON)
	speedStreaks.Size = NumberSequence.new(0.35 * sc, 0.08 * sc)
	speedStreaks.Transparency = NumberSequence.new(0.2, 1)
	speedStreaks.Enabled = false
	speedStreaks.Parent = wakeAtt

	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		-- Track rear ground trails
		local tPos = Vector3.new(side * 2.52 * sc, -1.16 * sc, 3.85 * sc)
		local tt0 = makeAtt(base, "WheelTrailA" .. tag, tPos)
		local tt1 = makeAtt(base, "WheelTrailB" .. tag, tPos + Vector3.new(0, 0.16 * sc, 0))
		local tTrail = Instance.new("Trail")
		tTrail.Name = "WheelTrail" .. tag
		tTrail.Attachment0 = tt0
		tTrail.Attachment1 = tt1
		tTrail.Texture = TEX_ENERGY_TRAIL
		tTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CRIMSON),
			ColorSequenceKeypoint.new(0.5, C_VIOLET),
			ColorSequenceKeypoint.new(1, C_GOLD),
		})
		tTrail.Lifetime = 0.45
		tTrail.LightEmission = 0.9
		tTrail.Transparency = NumberSequence.new(0.32, 1)
		tTrail.Enabled = false
		tTrail.Parent = base

		-- Upper rear dragon pauldron astral wing trails
		local wPos = Vector3.new(side * 2.25 * sc, 1.88 * sc, 4.45 * sc)
		local wt0 = makeAtt(base, "WingTrailA" .. tag, wPos)
		local wt1 = makeAtt(base, "WingTrailB" .. tag, wPos + Vector3.new(0, 0.18 * sc, 0))
		local wTrail = Instance.new("Trail")
		wTrail.Name = "WingTrail" .. tag
		wTrail.Attachment0 = wt0
		wTrail.Attachment1 = wt1
		wTrail.Texture = TEX_ENERGY_TRAIL
		wTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CORE_WHITE),
			ColorSequenceKeypoint.new(0.4, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_CRIMSON),
		})
		wTrail.Lifetime = 0.65
		wTrail.LightEmission = 0.95
		wTrail.Transparency = NumberSequence.new(0.22, 1)
		wTrail.Enabled = false
		wTrail.Parent = base

		-- Lightning plasma arc beam connecting rear halo to rear pauldron exhaust
		local arcA = makeAtt(base, "ArcFrom" .. tag, Vector3.new(side * 1.45 * sc, 3.85 * sc, 3.20 * sc))
		local arcB = makeAtt(base, "ArcTo" .. tag, Vector3.new(side * 2.15 * sc, 1.85 * sc, 4.35 * sc))
		local beam = Instance.new("Beam")
		beam.Name = "RearArc" .. tag
		beam.Attachment0 = arcA
		beam.Attachment1 = arcB
		beam.Texture = TEX_LIGHTNING_BEAM
		beam.TextureSpeed = 4.5
		beam.Width0 = 0.42 * sc
		beam.Width1 = 0.34 * sc
		beam.LightEmission = 1.0
		beam.Color = ColorSequence.new(C_MAGENTA, C_CRIMSON)
		beam.Enabled = false
		beam.Parent = base
	end

	-- 5. Reactor Exhaust NOS Overdrive Plumes & Shockwave Ring (triggered by Boost [Shift]!)
	local exPart = Instance.new("Part")
	exPart.Name = "BoostExhaustCenterVFX"
	exPart.Size = Vector3.new(1.5 * sc, 0.55 * sc, 0.35 * sc)
	exPart.CFrame = base.CFrame * CFrame.new(0, 0.55 * sc, 4.95 * sc)
	exPart.Transparency = 1
	exPart.Anchored = true
	exPart.CanCollide = false
	exPart.CanQuery = false
	exPart.CanTouch = false
	exPart.Massless = true
	exPart.CastShadow = false
	exPart:SetAttribute("BaseTransparency", 1)
	exPart.Parent = chassis

	local exAtt = makeAtt(exPart, "BoostExAtt", Vector3.new(0, 0, 0))
	local nosFlame = Instance.new("ParticleEmitter")
	nosFlame.Name = "NOSBoostFlame"
	nosFlame.Texture = TEX_NOS_FLAME_FLIP
	nosFlame.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	nosFlame.FlipbookFramerate = NumberRange.new(24, 32)
	nosFlame.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	nosFlame.EmissionDirection = Enum.NormalId.Back
	nosFlame.Orientation = Enum.ParticleOrientation.VelocityParallel
	nosFlame.Rotation = NumberRange.new(-90, -90)
	nosFlame.LockedToPart = true
	nosFlame.Rate = if lowVFX then 16 else 34
	nosFlame.Lifetime = NumberRange.new(0.26, 0.42)
	nosFlame.Speed = NumberRange.new(14 * sc, 24 * sc)
	nosFlame.SpreadAngle = Vector2.new(10, 10)
	nosFlame.LightEmission = 0.92
	nosFlame.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_CORE_WHITE),
		ColorSequenceKeypoint.new(0.3, C_MAGENTA),
		ColorSequenceKeypoint.new(0.7, C_CRIMSON),
		ColorSequenceKeypoint.new(1, C_VIOLET),
	})
	nosFlame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25 * sc),
		NumberSequenceKeypoint.new(1, 1.55 * sc),
	})
	nosFlame.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 2.2),
	})
	nosFlame.Transparency = NumberSequence.new(0.1, 1)
	nosFlame.Enabled = false
	nosFlame.Parent = exAtt

	local nosSmoke = Instance.new("ParticleEmitter")
	nosSmoke.Name = "NOSBoostSmoke"
	nosSmoke.Texture = TEX_NOS_SMOKE
	nosSmoke.EmissionDirection = Enum.NormalId.Back
	nosSmoke.Rate = 0
	nosSmoke.Lifetime = NumberRange.new(0.45, 0.85)
	nosSmoke.Speed = NumberRange.new(6 * sc, 12 * sc)
	nosSmoke.SpreadAngle = Vector2.new(26, 20)
	nosSmoke.Color = ColorSequence.new(C_VIOLET, Color3.fromRGB(42, 24, 58))
	nosSmoke.Size = NumberSequence.new(0.7 * sc, 2.2 * sc)
	nosSmoke.Transparency = NumberSequence.new(0.45, 1)
	nosSmoke.Enabled = false
	nosSmoke.Parent = exAtt

	local boostBurst = Instance.new("ParticleEmitter")
	boostBurst.Name = "BoostEnergyBurst"
	boostBurst.Texture = TEX_CORE_GLOW
	boostBurst.EmissionDirection = Enum.NormalId.Back
	boostBurst.Orientation = Enum.ParticleOrientation.VelocityParallel
	boostBurst.Rotation = NumberRange.new(-90, -90)
	boostBurst.Rate = 0
	boostBurst.Lifetime = NumberRange.new(0.28, 0.52)
	boostBurst.Speed = NumberRange.new(14 * sc, 28 * sc)
	boostBurst.SpreadAngle = Vector2.new(36, 26)
	boostBurst.Drag = 2.6
	boostBurst.LightEmission = 0.92
	boostBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_CORE_WHITE),
		ColorSequenceKeypoint.new(0.35, C_MAGENTA),
		ColorSequenceKeypoint.new(1, C_CRIMSON),
	})
	boostBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72 * sc),
		NumberSequenceKeypoint.new(0.5, 0.45 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	boostBurst.Transparency = NumberSequence.new(0.08, 1)
	boostBurst.Enabled = false
	boostBurst.Parent = exAtt

	local boostLight = Instance.new("PointLight")
	boostLight.Name = "BoostExhaustLight"
	boostLight.Color = C_CRIMSON
	boostLight.Range = 20 * sc
	boostLight.Brightness = 0
	boostLight.Shadows = false
	boostLight.Parent = exAtt

	-- 6. SoundGroup-routed Primordial Audio Suite
	local sfxGroup = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
	if not (sfxGroup and sfxGroup:IsA("SoundGroup")) then
		local sg = Instance.new("SoundGroup")
		sg.Name = SoundConfig.GROUPS.SFX
		sg.Volume = 0.75
		sg.Parent = SoundService
		sfxGroup = sg
	end
	local sndCfg = SoundConfig.VEHICLE_PRIMORDIAL

	local function makeSound(sName: string, assetId: string, looped: boolean, vol: number, speed: number, rollOffMax: number): Sound
		local s = Instance.new("Sound")
		s.Name = sName
		s.SoundId = assetId
		s.Looped = looped
		s.Volume = vol
		s.PlaybackSpeed = speed
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 14
		s.RollOffMaxDistance = rollOffMax * sc
		if sfxGroup and sfxGroup:IsA("SoundGroup") then
			s.SoundGroup = sfxGroup
		end
		s.Parent = base
		return s
	end

	-- Deeper tank rumble EQ on idle & drive!
	local idleSnd = makeSound("EngineIdle", sndCfg.EngineIdle, true, 0.0, 0.76, 78)
	local idleEq = Instance.new("EqualizerSoundEffect")
	idleEq.LowGain = 5
	idleEq.MidGain = 2
	idleEq.HighGain = -3
	idleEq.Parent = idleSnd

	local driveSnd = makeSound("EngineDrive", sndCfg.EngineDrive, true, 0.0, 0.82, 98)
	local driveEq = Instance.new("EqualizerSoundEffect")
	driveEq.LowGain = 6
	driveEq.MidGain = 3
	driveEq.HighGain = -2
	driveEq.Parent = driveSnd

	makeSound("EnergyHum", sndCfg.EnergyHum, true, 0.0, 0.94, 88)
	makeSound("BoostBurn", sndCfg.BoostBurn, true, 0.0, 0.96, 112)
	makeSound("Brake", sndCfg.Brake, false, 0.40, 0.95, 72)
	makeSound("Boost", sndCfg.Boost, false, 0.62, 0.98, 100)
	makeSound("Summon", sndCfg.Summon, false, 0.56, 0.96, 92)
	makeSound("Despawn", sndCfg.Despawn, false, 0.46, 0.92, 92)

	model:SetAttribute("BoostDuration", def.boostDuration or 1.8)
end

function Builder.Build(def: any, scaleFactor: number?, opts: BuildOptions?): Model
	local requestedScale = scaleFactor or 1.0
	local forViewport = (opts ~= nil and opts.forViewport == true) or (requestedScale < 0.6)
	local sc = requestedScale * CRAWLER_SIZE_MULTIPLIER
	local lowVFX = (opts ~= nil and opts.lowVFX == true)

	local model = getOrBuildTemplate():Clone()
	model.Name = def.id or "PrimordialDragonCrawler"

	if math.abs(sc - 1.0) > 0.001 then
		model:ScaleTo(sc)
	end

	local baseWheelR = tonumber(model:GetAttribute("BaseWheelRadius")) or 1.03
	model:SetAttribute("VehicleStyle", "PrimordialDragonCrawler")
	model:SetAttribute("VehicleRarity", "Primordial")
	model:SetAttribute("VehicleScale", sc)
	model:SetAttribute("IsTrackedCrawler", true)
	model:SetAttribute("WheelRadius", baseWheelR * sc)
	model:SetAttribute("ExactMinWheelY", 0)
	model:SetAttribute("SeatHeightOffset", 2.18 * sc)
	model:SetAttribute("SeatOffsetZ", -0.33 * sc)
	model:SetAttribute("SeatHipBonusR15", 0.48)
	model:SetAttribute("SeatHipR6", 1.08)

	local cfgFolder = Instance.new("Folder")
	cfgFolder.Name = "VehicleConfig"
	cfgFolder:SetAttribute("Id", def.id or "PrimordialDragonCrawler")
	cfgFolder:SetAttribute("Rarity", "Primordial")
	cfgFolder:SetAttribute("WheelRadius", baseWheelR * sc)
	cfgFolder:SetAttribute("HighSpeedThreshold", 48)
	cfgFolder:SetAttribute("MaxSteerDeg", 22)
	cfgFolder.Parent = model

	if not forViewport then
		attachRuntimeVFXAndSounds(model, def, sc, lowVFX)
	end

	local rp = model.PrimaryPart
	if rp then
		rp.PivotOffset = CFrame.new(0, -rp.Position.Y, 0)
	end

	applyCrawlerMaterials(model)
	return model
end

return Builder
