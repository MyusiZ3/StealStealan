--!strict
-- BloodMoonEffects.luau
-- Organic, atmospheric Blood Moon transformation powered by PetLab BlackHole, Portal & Fire VFX:
--   - Skyline Voxel Moon + Eclipse Shadow Disc + Animated PetLab BlackHole Plasma Swirl (Grid8x8) & Core Rings
--   - Pulsing Crimson Aura (Grid4x4) + Expanding Eclipse Shockwave Ring
--   - Drifting Voxel Cloud Clusters A/B/C & Curved Crimson Sky Ribbon Beam
--   - Periodic PetLab Raging Crimson Energy Pillars (flame column + rising spikes + ground wave, zero stiff cylinders!)
--   - Camera-relative floating Crimson Embers & soft Glow Motes

local Workspace = game:GetService("Workspace")
local CleanupManager = require(script.Parent.Parent.CleanupManager)
local SkyLayout = require(script.Parent.Parent.SkyLayout)

-- Verified PetLab & Wild Rescue VFX textures
local TEX_VOID_SWIRL = "rbxassetid://11446801985"  -- PetLab BlackHole VOID (Grid8x8 Loop)
local TEX_CORE_RING = "rbxassetid://5726444189"    -- PetLab BlackHole CORE RING
local TEX_PORTAL_AURA = "rbxassetid://11163755167" -- PetLab Portal AURA (Grid4x4 OneShot)
local TEX_PORTAL_CORE = "rbxassetid://6700009498"  -- PetLab Portal CORE
local TEX_FLAME_STREAK = "rbxassetid://4509687978" -- PetLab Fire Raging Pillar / Specks
local TEX_FIRE_SPIKES = "rbxassetid://7451697448"  -- PetLab Fire SPIKES (VelocityParallel)
local TEX_WAVE = "rbxassetid://8047796070"         -- PetLab Wave2 expanding ring
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"
-- PetLab Blood.HitEff3 textures
local TEX_BLOOD_RING = "rbxassetid://838367768"
local TEX_BLOOD_SHOCK = "rbxassetid://1266209505"
local TEX_BLOOD_FLARE = "rbxassetid://5102994750"
local TEX_BLOOD_SPARK = "rbxassetid://272050333"
local TEX_BLOOD_DROP_A = "rbxassetid://243664729"
local TEX_BLOOD_DROP_B = "rbxassetid://5688488020"

export type EffectInstance = {
	SetAlpha: (alpha: number, eclipse01: number, transform01: number, ending01: number) -> (),
	TriggerTransformWave: () -> (),
	Update: (dt: number, totalClock: number, camPos: Vector3, refPos: Vector3, lookDir: Vector3) -> (),
	Destroy: () -> (),
}

local BloodMoonEffects = {}

local POOL_PARK_CF = CFrame.new(0, -900, 0)

local function makeVfxPart(parent: Instance, size: Vector3, col: Color3, mat: Enum.Material, shape: Enum.PartType?, transp: number?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = mat
	p.Color = col
	p.Transparency = transp or 0
	p.Size = size
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local CLOUD_RECIPES: { { { x: number, y: number, z: number, sx: number, sy: number, sz: number } } } = {
	{
		{ x = 0, y = 0, z = 0, sx = 30, sy = 7, sz = 16 },
		{ x = -9, y = 4, z = 2, sx = 15, sy = 6, sz = 12 },
		{ x = 9, y = 3, z = -2, sx = 13, sy = 5, sz = 10 },
	},
	{
		{ x = 0, y = 0, z = 0, sx = 44, sy = 8, sz = 20 },
		{ x = -12, y = 5, z = 2, sx = 18, sy = 7, sz = 14 },
		{ x = 11, y = 6, z = -2, sx = 16, sy = 8, sz = 13 },
		{ x = 2, y = 9, z = 0, sx = 12, sy = 5, sz = 10 },
	},
	{
		{ x = 0, y = 0, z = 0, sx = 58, sy = 9, sz = 24 },
		{ x = -16, y = 6, z = 3, sx = 22, sy = 8, sz = 16 },
		{ x = 14, y = 7, z = -3, sx = 20, sy = 9, sz = 15 },
		{ x = -2, y = 11, z = 1, sx = 16, sy = 6, sz = 12 },
	},
}

local CRATER_OFFSETS = {
	{ x = -0.34, y = 0.28, sx = 9.4, sy = 8.2 },
	{ x = 0.28, y = 0.32, sx = 7.8, sy = 7.0 },
	{ x = 0.14, y = -0.26, sx = 10.2, sy = 8.6 },
	{ x = -0.26, y = -0.30, sx = 7.2, sy = 6.6 },
	{ x = 0.42, y = 0.04, sx = 6.2, sy = 7.8 },
	{ x = -0.05, y = 0.44, sx = 8.0, sy = 5.6 },
}

function BloodMoonEffects.Create(cfg: any, quality: string, lowVFX: boolean, disableVFX: boolean): EffectInstance
	local cleanup = CleanupManager.new()
	local budget = cfg.qualityBudgets[quality] or cfg.qualityBudgets.Medium
	if lowVFX then
		budget = cfg.qualityBudgets.Low
	end

	local rootFolder = Instance.new("Folder")
	rootFolder.Name = "ClientWorldEventVFX"
	local old = Workspace:FindFirstChild("ClientWorldEventVFX")
	if old then
		old:Destroy()
	end
	rootFolder.Parent = Workspace
	cleanup:GiveInstance(rootFolder)

	-- 1. Voxel Moon + Eclipse Shadow Disc + PetLab BlackHole Plasma Corona
	local moonRadius = 24
	local moonCore = makeVfxPart(rootFolder, Vector3.one * (moonRadius * 2), cfg.colors.silverMoon, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0)
	local moonInnerGlow = makeVfxPart(rootFolder, Vector3.one * (moonRadius * 2 + 2.4), cfg.colors.crimsonMoon, Enum.Material.Neon, Enum.PartType.Ball, 1)

	local craterParts: { { part: Part, ox: number, oy: number, sx: number, sy: number } } = {}
	for _, cDef in ipairs(CRATER_OFFSETS) do
		local cp = makeVfxPart(rootFolder, Vector3.new(cDef.sx, cDef.sy, 3.2), cfg.colors.silverCrater, Enum.Material.Plastic, nil, 0)
		table.insert(craterParts, { part = cp, ox = cDef.x, oy = cDef.y, sx = cDef.sx, sy = cDef.sy })
	end

	local shadowDisc = makeVfxPart(rootFolder, Vector3.new(moonRadius * 2.12, moonRadius * 2.12, 3.6), cfg.colors.shadowDisc, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 1)

	-- PetLab BlackHole & Portal Emitters orbiting the Moon for rich organic plasma corona
	local moonSwirlPe: ParticleEmitter? = nil
	local moonRingPe: ParticleEmitter? = nil
	local moonAuraPe: ParticleEmitter? = nil
	local moonWavePe: ParticleEmitter? = nil
	-- PetLab Blood.HitEff3 emitters attached to the Blood Moon
	local moonBloodRingPe: ParticleEmitter? = nil
	local moonBloodShockPe: ParticleEmitter? = nil
	local moonBloodFlarePe: ParticleEmitter? = nil
	local moonBloodSparkPe: ParticleEmitter? = nil
	local moonBloodDropAPe: ParticleEmitter? = nil
	local moonBloodDropBPe: ParticleEmitter? = nil
	if not disableVFX then
		local sw = Instance.new("ParticleEmitter")
		sw.Name = "BloodMoonPlasmaSwirl"
		sw.Texture = TEX_VOID_SWIRL
		sw.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
		sw.FlipbookMode = Enum.ParticleFlipbookMode.Loop
		sw.FlipbookFramerate = NumberRange.new(22, 26)
		sw.Color = ColorSequence.new(cfg.colors.crimsonMoon, cfg.colors.emberBright)
		sw.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 36), NumberSequenceKeypoint.new(0.5, 48), NumberSequenceKeypoint.new(1, 42) })
		sw.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 1) })
		sw.Lifetime = NumberRange.new(0.9, 1.3)
		sw.Speed = NumberRange.new(0, 0)
		sw.RotSpeed = NumberRange.new(-35, 35)
		sw.LightEmission = 1
		sw.ZOffset = -4
		sw.Rate = 0
		sw.Parent = moonCore
		moonSwirlPe = sw

		local rg = Instance.new("ParticleEmitter")
		rg.Name = "BloodMoonCoronaRing"
		rg.Texture = TEX_CORE_RING
		rg.Color = ColorSequence.new(cfg.colors.corona, cfg.colors.crimsonMoon)
		rg.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 32), NumberSequenceKeypoint.new(0.5, 42), NumberSequenceKeypoint.new(1, 52) })
		rg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.22), NumberSequenceKeypoint.new(1, 1) })
		rg.Lifetime = NumberRange.new(1.1, 1.6)
		rg.Speed = NumberRange.new(0, 0)
		rg.RotSpeed = NumberRange.new(25, 55)
		rg.LightEmission = 1
		rg.ZOffset = -2
		rg.Rate = 0
		rg.Parent = moonCore
		moonRingPe = rg

		local au = Instance.new("ParticleEmitter")
		au.Name = "BloodMoonEclipsePulse"
		au.Texture = TEX_PORTAL_AURA
		au.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		au.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		au.Color = ColorSequence.new(cfg.colors.emberBright, cfg.colors.crimsonMoon)
		au.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 30), NumberSequenceKeypoint.new(1, 66) })
		au.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		au.Lifetime = NumberRange.new(0.7, 1.0)
		au.Speed = NumberRange.new(0, 0)
		au.LightEmission = 1
		au.ZOffset = -3
		au.Rate = 0
		au.Parent = moonCore
		moonAuraPe = au

		local wv = Instance.new("ParticleEmitter")
		wv.Name = "BloodMoonShockWave"
		wv.Texture = TEX_WAVE
		wv.Color = ColorSequence.new(cfg.colors.emberBright, cfg.colors.crimsonMoon)
		wv.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 18), NumberSequenceKeypoint.new(1, 108) })
		wv.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 1) })
		wv.Lifetime = NumberRange.new(0.85, 1.15)
		wv.Speed = NumberRange.new(0, 0)
		wv.LightEmission = 1
		wv.Rate = 0
		wv.Parent = moonCore
		moonWavePe = wv

		-- PetLab Blood.HitEff3 (scaled for sky Blood Moon)
		local bRing = Instance.new("ParticleEmitter")
		bRing.Name = "HitEff3_BloodRing"
		bRing.Texture = TEX_BLOOD_RING
		bRing.Color = ColorSequence.new(Color3.fromRGB(255, 3, 3))
		bRing.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 6),
			NumberSequenceKeypoint.new(0.25, 14),
			NumberSequenceKeypoint.new(1, 58),
		})
		bRing.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.11, 0.15),
			NumberSequenceKeypoint.new(0.61, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		bRing.Lifetime = NumberRange.new(0.95, 1.15)
		bRing.Speed = NumberRange.new(0, 0)
		bRing.LightEmission = 0.35
		bRing.ZOffset = 3
		bRing.Rate = 0
		bRing.Parent = moonCore
		moonBloodRingPe = bRing

		local bShock = Instance.new("ParticleEmitter")
		bShock.Name = "HitEff3_Shockwave"
		bShock.Texture = TEX_BLOOD_SHOCK
		bShock.Color = ColorSequence.new(Color3.fromRGB(255, 0, 0))
		bShock.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 8),
			NumberSequenceKeypoint.new(0.57, 36, 12),
			NumberSequenceKeypoint.new(1, 62),
		})
		bShock.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
		bShock.Lifetime = NumberRange.new(0.42, 0.52)
		bShock.Speed = NumberRange.new(0, 0)
		bShock.Rotation = NumberRange.new(-360, 360)
		bShock.RotSpeed = NumberRange.new(-360, 360)
		bShock.LightEmission = 1
		bShock.ZOffset = 1
		bShock.Rate = 0
		bShock.Parent = moonCore
		moonBloodShockPe = bShock

		local bFlare = Instance.new("ParticleEmitter")
		bFlare.Name = "HitEff3_CoreFlare"
		bFlare.Texture = TEX_BLOOD_FLARE
		bFlare.Color = ColorSequence.new(Color3.fromRGB(255, 0, 0))
		bFlare.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 14),
			NumberSequenceKeypoint.new(0.54, 42),
			NumberSequenceKeypoint.new(1, 58),
		})
		bFlare.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.9) })
		bFlare.Lifetime = NumberRange.new(0.9, 1.1)
		bFlare.Speed = NumberRange.new(0, 0)
		bFlare.Drag = 5
		bFlare.LockedToPart = true
		bFlare.LightEmission = 1
		bFlare.ZOffset = 1
		bFlare.Rate = 0
		bFlare.Parent = moonCore
		moonBloodFlarePe = bFlare

		local bSpark = Instance.new("ParticleEmitter")
		bSpark.Name = "HitEff3_BloodSparks"
		bSpark.Texture = TEX_BLOOD_SPARK
		bSpark.Color = ColorSequence.new(Color3.fromRGB(255, 62, 37), Color3.fromRGB(255, 0, 0))
		bSpark.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 10),
			NumberSequenceKeypoint.new(0.2, 3.2),
			NumberSequenceKeypoint.new(0.6, 1.4),
			NumberSequenceKeypoint.new(1, 0),
		})
		bSpark.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.75, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		bSpark.Lifetime = NumberRange.new(0.45, 1.6)
		bSpark.Speed = NumberRange.new(48, 86)
		bSpark.SpreadAngle = Vector2.new(360, 360)
		bSpark.Drag = 3.5
		bSpark.RotSpeed = NumberRange.new(100, 100)
		bSpark.LightEmission = 1
		bSpark.ZOffset = 1
		bSpark.Rate = 0
		bSpark.Parent = moonCore
		moonBloodSparkPe = bSpark

		local bDropA = Instance.new("ParticleEmitter")
		bDropA.Name = "HitEff3_BloodDropA"
		bDropA.Texture = TEX_BLOOD_DROP_A
		bDropA.Color = ColorSequence.new(Color3.fromRGB(110, 6, 10))
		bDropA.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 11, 5), NumberSequenceKeypoint.new(1, 0) })
		bDropA.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.08, 0.18),
			NumberSequenceKeypoint.new(0.8, 0.28),
			NumberSequenceKeypoint.new(1, 1),
		})
		bDropA.Lifetime = NumberRange.new(0.35, 0.65)
		bDropA.Speed = NumberRange.new(42, 72)
		bDropA.SpreadAngle = Vector2.new(360, 360)
		bDropA.Acceleration = Vector3.new(0, -45, 0)
		bDropA.Rotation = NumberRange.new(-360, 360)
		bDropA.LightEmission = 0.2
		bDropA.ZOffset = 1.4
		bDropA.Rate = 0
		bDropA.Parent = moonCore
		moonBloodDropAPe = bDropA

		local bDropB = Instance.new("ParticleEmitter")
		bDropB.Name = "HitEff3_BloodDropB"
		bDropB.Texture = TEX_BLOOD_DROP_B
		bDropB.Color = ColorSequence.new(Color3.fromRGB(96, 4, 8))
		bDropB.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8, 4), NumberSequenceKeypoint.new(1, 0) })
		bDropB.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.08, 0.2),
			NumberSequenceKeypoint.new(0.8, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		bDropB.Lifetime = NumberRange.new(0.35, 0.65)
		bDropB.Speed = NumberRange.new(38, 68)
		bDropB.SpreadAngle = Vector2.new(360, 360)
		bDropB.Acceleration = Vector3.new(0, -45, 0)
		bDropB.Rotation = NumberRange.new(-360, 360)
		bDropB.LightEmission = 0.2
		bDropB.ZOffset = 1.4
		bDropB.Rate = 0
		bDropB.Parent = moonCore
		moonBloodDropBPe = bDropB
	end

	-- 2. Voxel Cloud Clusters A/B/C
	type CloudCluster = {
		parts: { { part: Part, offset: Vector3 } },
		baseX: number,
		baseY: number,
		baseZ: number,
		driftSpeed: number,
		seed: number,
	}
	local clouds: { CloudCluster } = {}
	local cloudTotal = if disableVFX then 0 else budget.cloudCount
	for i = 1, cloudTotal do
		local recipe = CLOUD_RECIPES[((i - 1) % #CLOUD_RECIPES) + 1]
		local clusterParts: { { part: Part, offset: Vector3 } } = {}
		local cCol = if i % 3 == 0 then cfg.colors.cloudRim else cfg.colors.cloudDark
		for _, blk in ipairs(recipe) do
			local p = makeVfxPart(rootFolder, Vector3.new(blk.sx, blk.sy, blk.sz), cCol, Enum.Material.SmoothPlastic, nil, 1)
			table.insert(clusterParts, { part = p, offset = Vector3.new(blk.x, blk.y, blk.z) })
		end
		local lane = ((i - 1) % 4) - 1.5
		table.insert(clouds, {
			parts = clusterParts,
			baseX = lane * 86 + (math.random() - 0.5) * 34,
			baseY = 64 + (i % 3) * 14,
			baseZ = 140 + (i % 4) * 44,
			driftSpeed = 4.8 + (i % 3) * 2.2,
			seed = i * 1.31,
		})
	end

	-- 3. Flowing Crimson Sky Ribbon Beam
	local ribbonA: Part? = nil
	local ribbonB: Part? = nil
	local ribbonBeam: Beam? = nil
	if budget.showRibbon and not disableVFX then
		ribbonA = makeVfxPart(rootFolder, Vector3.one, cfg.colors.ribbon, Enum.Material.SmoothPlastic, nil, 1)
		ribbonB = makeVfxPart(rootFolder, Vector3.one, cfg.colors.ribbon, Enum.Material.SmoothPlastic, nil, 1)
		local att0 = Instance.new("Attachment", ribbonA)
		local att1 = Instance.new("Attachment", ribbonB)
		local bm = Instance.new("Beam")
		bm.Attachment0 = att0
		bm.Attachment1 = att1
		bm.Texture = TEX_ENERGY_TRAIL
		bm.TextureSpeed = 0.45
		bm.TextureLength = 2.6
		bm.Width0 = 26
		bm.Width1 = 26
		bm.CurveSize0 = 42
		bm.CurveSize1 = -42
		bm.Segments = 18
		bm.FaceCamera = true
		bm.LightEmission = 1
		bm.Color = ColorSequence.new(cfg.colors.crimsonMoon, cfg.colors.emberBright)
		bm.Transparency = NumberSequence.new(1)
		bm.Parent = ribbonA
		ribbonBeam = bm
	end

	-- 4. Camera-Relative Embers, Spikes & Luminous Aura Motes
	local emberBox = makeVfxPart(rootFolder, Vector3.new(96, 26, 96), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, nil, 1)
	local emberEmitter: ParticleEmitter? = nil
	local auraMoteEmitter: ParticleEmitter? = nil
	local spikeEmitter: ParticleEmitter? = nil
	if not disableVFX then
		local em = Instance.new("ParticleEmitter")
		em.Name = "BloodMoonEmbers"
		em.Texture = TEX_SPARK_STAR
		em.Color = ColorSequence.new(cfg.colors.emberBright, cfg.colors.crimsonMoon)
		em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.5, 0.72), NumberSequenceKeypoint.new(1, 0) })
		em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.1), NumberSequenceKeypoint.new(1, 1) })
		em.Lifetime = NumberRange.new(2.8, 4.6)
		em.Speed = NumberRange.new(5.5, 11.0)
		em.EmissionDirection = Enum.NormalId.Top
		em.SpreadAngle = Vector2.new(30, 30)
		em.LightEmission = 1
		em.Rate = 0
		em.Parent = emberBox
		emberEmitter = em

		local am = Instance.new("ParticleEmitter")
		am.Name = "BloodMoonGlowMotes"
		am.Texture = TEX_CORE_GLOW
		am.Color = ColorSequence.new(cfg.colors.crimsonMoon, cfg.colors.emberDeep)
		am.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(0.5, 2.0), NumberSequenceKeypoint.new(1, 0.4) })
		am.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.68), NumberSequenceKeypoint.new(1, 1) })
		am.Lifetime = NumberRange.new(3.0, 4.8)
		am.Speed = NumberRange.new(1.8, 4.5)
		am.SpreadAngle = Vector2.new(180, 22)
		am.LightEmission = 1
		am.Rate = 0
		am.Parent = emberBox
		auraMoteEmitter = am

		if budget.mistRate > 0 then
			local sp = Instance.new("ParticleEmitter")
			sp.Name = "BloodMoonCrimsonSpikes"
			sp.Texture = TEX_FIRE_SPIKES
			sp.Orientation = Enum.ParticleOrientation.VelocityParallel
			sp.Color = ColorSequence.new(cfg.colors.emberBright, cfg.colors.crimsonMoon)
			sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
			sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			sp.Lifetime = NumberRange.new(0.8, 1.5)
			sp.Speed = NumberRange.new(14, 26)
			sp.EmissionDirection = Enum.NormalId.Top
			sp.SpreadAngle = Vector2.new(14, 14)
			sp.LightEmission = 1
			sp.Rate = 0
			sp.Parent = emberBox
			spikeEmitter = sp
		end
	end

	-- 5. Pooled PetLab Raging Crimson Pillar (Organic flame column + spikes + portal aura + ground wave; zero rigid cylinders!)
	local surgeAnchor = makeVfxPart(rootFolder, Vector3.new(2, 2, 2), cfg.colors.crimsonMoon, Enum.Material.SmoothPlastic, nil, 1)
	surgeAnchor.CFrame = POOL_PARK_CF
	local surgeLight = Instance.new("PointLight")
	surgeLight.Color = cfg.colors.crimsonMoon
	surgeLight.Range = 50
	surgeLight.Brightness = 0
	surgeLight.Enabled = false
	surgeLight.Parent = surgeAnchor

	local surgeFlamePe: ParticleEmitter? = nil
	local surgeSpikesPe: ParticleEmitter? = nil
	local surgeAuraPe: ParticleEmitter? = nil
	local surgeWavePe: ParticleEmitter? = nil
	local surgeCorePe: ParticleEmitter? = nil
	if not disableVFX then
		local fl = Instance.new("ParticleEmitter")
		fl.Name = "CrimsonFlamePillar"
		fl.Texture = TEX_FLAME_STREAK
		fl.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
		fl.Color = ColorSequence.new(cfg.colors.emberBright, cfg.colors.crimsonMoon)
		fl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4.5), NumberSequenceKeypoint.new(0.5, 9), NumberSequenceKeypoint.new(1, 2) })
		fl.Squash = NumberSequence.new(2.2)
		fl.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
		fl.Lifetime = NumberRange.new(0.65, 1.05)
		fl.Speed = NumberRange.new(26, 46)
		fl.EmissionDirection = Enum.NormalId.Top
		fl.SpreadAngle = Vector2.new(8, 8)
		fl.LightEmission = 1
		fl.Rate = 0
		fl.Parent = surgeAnchor
		surgeFlamePe = fl

		local sk = Instance.new("ParticleEmitter")
		sk.Name = "CrimsonPillarSpikes"
		sk.Texture = TEX_FIRE_SPIKES
		sk.Orientation = Enum.ParticleOrientation.VelocityParallel
		sk.Color = ColorSequence.new(Color3.fromRGB(255, 168, 120), cfg.colors.crimsonMoon)
		sk.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0) })
		sk.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
		sk.Lifetime = NumberRange.new(0.45, 0.85)
		sk.Speed = NumberRange.new(22, 42)
		sk.EmissionDirection = Enum.NormalId.Top
		sk.SpreadAngle = Vector2.new(22, 22)
		sk.LightEmission = 1
		sk.Rate = 0
		sk.Parent = surgeAnchor
		surgeSpikesPe = sk

		local sa = Instance.new("ParticleEmitter")
		sa.Name = "CrimsonPillarAura"
		sa.Texture = TEX_PORTAL_AURA
		sa.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		sa.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		sa.Color = ColorSequence.new(cfg.colors.crimsonMoon, cfg.colors.emberBright)
		sa.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 24) })
		sa.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		sa.Lifetime = NumberRange.new(0.55, 0.85)
		sa.Speed = NumberRange.new(0, 0)
		sa.LightEmission = 1
		sa.Rate = 0
		sa.Parent = surgeAnchor
		surgeAuraPe = sa

		local sw = Instance.new("ParticleEmitter")
		sw.Name = "CrimsonGroundWave"
		sw.Texture = TEX_WAVE
		sw.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		sw.EmissionDirection = Enum.NormalId.Top
		sw.Color = ColorSequence.new(cfg.colors.emberBright, cfg.colors.crimsonMoon)
		sw.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 32) })
		sw.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		sw.Lifetime = NumberRange.new(0.65, 0.95)
		sw.Speed = NumberRange.new(0.1, 0.2)
		sw.LightEmission = 1
		sw.Rate = 0
		sw.Parent = surgeAnchor
		surgeWavePe = sw

		local sc = Instance.new("ParticleEmitter")
		sc.Name = "CrimsonCoreFlash"
		sc.Texture = TEX_PORTAL_CORE
		sc.Color = ColorSequence.new(cfg.colors.emberBright, cfg.colors.crimsonMoon)
		sc.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 12), NumberSequenceKeypoint.new(1, 3) })
		sc.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		sc.Lifetime = NumberRange.new(0.5, 0.8)
		sc.Speed = NumberRange.new(0, 0)
		sc.LightEmission = 1
		sc.Rate = 0
		sc.Parent = surgeAnchor
		surgeCorePe = sc
	end

	local surgeActive = false
	local surgeAge = 0.0
	local surgeDur = 1.15
	local nextSurgeAt = 3.0

	local curAlpha = 0.0
	local curEclipse = 0.0
	local curTransform = 0.0
	local curEnding = 0.0

	local bulkParts: { BasePart } = {}
	local bulkCFs: { CFrame } = {}

	return {
		SetAlpha = function(alpha: number, eclipse01: number, transform01: number, ending01: number)
			curAlpha = math.clamp(alpha, 0, 1)
			curEclipse = math.clamp(eclipse01, 0, 1)
			curTransform = math.clamp(transform01, 0, 1)
			curEnding = math.clamp(ending01, 0, 1)
		end,

		TriggerTransformWave = function()
			if not disableVFX then
				if moonWavePe then moonWavePe:Emit(5) end
				if moonAuraPe then moonAuraPe:Emit(4) end
				if moonRingPe then moonRingPe:Emit(3) end
				if moonBloodRingPe then moonBloodRingPe:Emit(3) end
				if moonBloodShockPe then moonBloodShockPe:Emit(14) end
				if moonBloodFlarePe then moonBloodFlarePe:Emit(2) end
				if moonBloodSparkPe then moonBloodSparkPe:Emit(48) end
				if moonBloodDropAPe then moonBloodDropAPe:Emit(22) end
				if moonBloodDropBPe then moonBloodDropBPe:Emit(12) end
			end
		end,

		Update = function(dt: number, totalClock: number, camPos: Vector3, refPos: Vector3, lookDir: Vector3)
			local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
			if flatLook.Magnitude < 0.05 then
				flatLook = Vector3.new(0, 0, 1)
			else
				flatLook = flatLook.Unit
			end
			local skyCenter = SkyLayout.Subject("BloodMoon", refPos, flatLook)
			local skyFacing = CFrame.lookAt(skyCenter, camPos)

			local visScale = curAlpha * (1 - curEnding)
			local sizeMult = 1 + curTransform * 0.24 - curEnding * 0.22
			local moonDiam = moonRadius * 2 * sizeMult

			local moonCol = cfg.colors.silverMoon:Lerp(cfg.colors.crimsonMoon, curTransform)
			local craterCol = cfg.colors.silverCrater:Lerp(cfg.colors.crimsonCrater, curTransform)
			local hiddenTransp = 1 - visScale

			moonCore.Size = Vector3.one * moonDiam
			moonCore.Color = moonCol
			moonCore.Transparency = hiddenTransp
			moonCore.Material = if curTransform > 0.72 then Enum.Material.Neon else Enum.Material.SmoothPlastic

			moonInnerGlow.Size = Vector3.one * (moonDiam + 2.8)
			moonInnerGlow.Transparency = 1 - (visScale * curTransform * 0.62)

			local eclipseVis = if curEclipse > 0.01 and curEclipse < 0.99
				then math.sin(curEclipse * math.pi) * (1 - curEnding)
				else 0
			local shadowOffsetX = (-1.15 + curEclipse * 2.30) * moonRadius
			shadowDisc.Size = Vector3.new(moonDiam * 0.98, moonDiam * 0.98, 4)
			shadowDisc.Transparency = 1 - eclipseVis * 0.96

			local coronaIntensity = visScale * math.max(curTransform, eclipseVis * 0.85)
			if moonSwirlPe then moonSwirlPe.Rate = math.round(8 * coronaIntensity) end
			if moonRingPe then moonRingPe.Rate = math.round(4 * coronaIntensity) end
			if moonAuraPe then moonAuraPe.Rate = math.round(2.5 * coronaIntensity) end
			local hit3Scale = visScale * curTransform * (if quality == "Low" then 0.45 elseif quality == "Medium" then 0.75 else 1.0)
			if moonBloodRingPe then moonBloodRingPe.Rate = if hit3Scale > 0.1 then math.max(1, math.round(1.5 * hit3Scale)) else 0 end
			if moonBloodShockPe then moonBloodShockPe.Rate = math.round(10 * hit3Scale) end
			if moonBloodFlarePe then moonBloodFlarePe.Rate = if hit3Scale > 0.1 then math.max(1, math.round(1.5 * hit3Scale)) else 0 end
			if moonBloodSparkPe then moonBloodSparkPe.Rate = math.round(32 * hit3Scale) end
			if moonBloodDropAPe then moonBloodDropAPe.Rate = math.round(14 * hit3Scale) end
			if moonBloodDropBPe then moonBloodDropBPe.Rate = math.round(7 * hit3Scale) end

			table.clear(bulkParts)
			table.clear(bulkCFs)

			table.insert(bulkParts, moonCore)
			table.insert(bulkCFs, skyFacing)
			table.insert(bulkParts, moonInnerGlow)
			table.insert(bulkCFs, skyFacing)
			table.insert(bulkParts, shadowDisc)
			table.insert(bulkCFs, skyFacing * CFrame.new(shadowOffsetX, 0, moonRadius * 0.96))

			local faceDepth = moonRadius * sizeMult * 0.94
			for _, cr in ipairs(craterParts) do
				cr.part.Size = Vector3.new(cr.sx * sizeMult, cr.sy * sizeMult, 3.2)
				cr.part.Color = craterCol
				cr.part.Transparency = hiddenTransp
				table.insert(bulkParts, cr.part)
				table.insert(bulkCFs, skyFacing * CFrame.new(cr.ox * moonRadius * sizeMult, cr.oy * moonRadius * sizeMult, faceDepth))
			end

			local cloudVis = visScale * (1 - curEnding)
			for _, cl in ipairs(clouds) do
				local dx = ((cl.baseX + totalClock * cl.driftSpeed + 260) % 520) - 260
				local cy = cl.baseY + math.sin(totalClock * 0.4 + cl.seed) * 2.5
				local cz = refPos.Z + cl.baseZ
				local basePos = Vector3.new(refPos.X * 0.5 + dx, cy, cz)
				for _, b in ipairs(cl.parts) do
					b.part.Transparency = 1 - cloudVis * 0.88
					table.insert(bulkParts, b.part)
					table.insert(bulkCFs, CFrame.new(basePos + b.offset))
				end
			end

			if ribbonA and ribbonB and ribbonBeam then
				local rVis = visScale * curTransform
				ribbonBeam.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.22, 1 - rVis * 0.55),
					NumberSequenceKeypoint.new(0.78, 1 - rVis * 0.55),
					NumberSequenceKeypoint.new(1, 1),
				})
				local sway = math.sin(totalClock * 0.72) * 14
				table.insert(bulkParts, ribbonA)
				table.insert(bulkCFs, CFrame.new(skyCenter.X - 180, skyCenter.Y - 12 + sway * 0.45, skyCenter.Z - 24))
				table.insert(bulkParts, ribbonB)
				table.insert(bulkCFs, CFrame.new(skyCenter.X + 180, skyCenter.Y - 6 - sway * 0.45, skyCenter.Z - 24))
			end

			-- Periodic PetLab Raging Crimson Pillar eruptions across wilderness
			if not disableVFX and visScale > 0.65 and curTransform > 0.75 and curEnding < 0.05 then
				if not surgeActive and totalClock >= nextSurgeAt then
					nextSurgeAt = totalClock + (if quality == "Low" then 7.0 else 3.8) + math.random() * 2.4
					surgeActive = true
					surgeAge = 0
					local lat = (math.random() - 0.5) * 125
					local fwd = 64 + math.random() * 86
					local surgePos = Vector3.new(refPos.X + lat, math.max(1.5, refPos.Y - 2), refPos.Z) + flatLook * fwd
					surgeAnchor.CFrame = CFrame.new(surgePos)
					if surgeFlamePe then surgeFlamePe:Emit(14) end
					if surgeSpikesPe then surgeSpikesPe:Emit(16) end
					if surgeAuraPe then surgeAuraPe:Emit(3) end
					if surgeWavePe then surgeWavePe:Emit(2) end
					if surgeCorePe then surgeCorePe:Emit(2) end
					surgeLight.Enabled = true
					surgeLight.Brightness = 5.5
				end
			end

			if surgeActive then
				surgeAge += dt
				local sa = math.clamp(surgeAge / surgeDur, 0, 1)
				if sa >= 1 then
					surgeActive = false
					surgeLight.Enabled = false
					surgeLight.Brightness = 0
				else
					surgeLight.Brightness = 5.5 * (1 - sa)
				end
			end

			if #bulkParts > 0 then
				Workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
			end

			emberBox.CFrame = CFrame.new(refPos + Vector3.new(0, 10, 0) + flatLook * 14)
			local fxIntensity = visScale * math.max(0.25, curTransform)
			if emberEmitter then
				emberEmitter.Rate = math.round(budget.emberRate * 1.35 * fxIntensity)
			end
			if auraMoteEmitter then
				auraMoteEmitter.Rate = math.round(math.max(4, budget.emberRate * 0.55) * fxIntensity)
			end
			if spikeEmitter then
				spikeEmitter.Rate = math.round(math.max(3, budget.mistRate * 0.75) * visScale * curTransform)
			end
		end,

		Destroy = function()
			cleanup:Destroy()
		end,
	}
end

return BloodMoonEffects
