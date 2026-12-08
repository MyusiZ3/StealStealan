--!strict
-- BlackHoleEffects.luau
-- Cosmic Black Hole Global World Event powered directly by PetLab's verified VFX:
--   - "03 - BLACK HOLE [A]" (Gargantua Gold-Orange Accretion + Horizontal Lensing Flare)
--   - "04 - BLACK HOLE [B]" (Cosmic Void Violet + Creeping Dark Grid8x8 Vortex + Abyss Suction)
--   - Orbiting tilted accretion voxel debris ring + Singularity Collapse Shockwave burst
--   - Ambient miniature Black Hole [B] void rifts hovering around the distant perimeter
--   - Camera-relative upward-drifting gravitational stardust motes (additive, zero dark squares)

local Workspace = game:GetService("Workspace")
local CleanupManager = require(script.Parent.Parent.CleanupManager)
local SkyLayout = require(script.Parent.Parent.SkyLayout)

-- Verified PetLab BlackHole [A] & [B] + Portal textures
local TEX_BH_CORE = "rbxassetid://4509687978"       -- PetLab BlackHole [A]/[B] CORE & EVENT HORIZON 01/02/03
local TEX_BH_RING = "rbxassetid://5726444189"       -- PetLab BlackHole [A]/[B] CORE RING, OUTER RING, ABYSS
local TEX_BH_VOID = "rbxassetid://11446801985"      -- PetLab BlackHole [B] VOID & CREEPING DARK (Grid8x8 Loop)
local TEX_PORTAL_AURA = "rbxassetid://11163755167"  -- PetLab Portal AURA (Grid4x4 OneShot)
local TEX_WAVE = "rbxassetid://8047796070"          -- PetLab Wave2 expanding ring
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_CORE_GLOW = "rbxassetid://1360388830"

export type EffectInstance = {
	SetAlpha: (alpha: number, collapse01: number, ending01: number) -> (),
	TriggerCollapseWave: () -> (),
	Update: (dt: number, totalClock: number, camPos: Vector3, refPos: Vector3, lookDir: Vector3, skyRefPos: Vector3?) -> (),
	Destroy: () -> (),
}

local BlackHoleEffects = {}

local function makePart(parent: Instance, size: Vector3, col: Color3, mat: Enum.Material, shape: Enum.PartType?, transp: number?): Part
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

local function createEmitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	for k, v in pairs(props) do
		(pe :: any)[k] = v
	end
	pe.Parent = parent
	return pe
end

-- Attach PetLab "04 - BLACK HOLE [B]" emitter set to a host part at a given visual scale
local function attachPetLabBlackHoleB(host: Instance, s: number, rateScale: number): { { pe: ParticleEmitter, baseRate: number } }
	local list: { { pe: ParticleEmitter, baseRate: number } } = {}
	local function add(baseRate: number, props: { [string]: any })
		props.Rate = 0
		table.insert(list, { pe = createEmitter(host, props), baseRate = math.max(1, baseRate * rateScale) })
	end

	-- CORE (black singularity disc)
	add(16, {
		Name = "BH_B_CORE",
		Texture = TEX_BH_CORE,
		Color = ColorSequence.new(Color3.new(0, 0, 0)),
		Size = NumberSequence.new(5 * s),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.1, 0),
			NumberSequenceKeypoint.new(0.9, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(0, 0),
		LightEmission = 0,
		LightInfluence = 1,
		LockedToPart = true,
		ZOffset = 0,
	})

	-- ABYSS (inward-sucking black spiral)
	add(22, {
		Name = "BH_B_ABYSS",
		Texture = TEX_BH_RING,
		Color = ColorSequence.new(Color3.new(0, 0, 0)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 9 * s, 1 * s),
			NumberSequenceKeypoint.new(1, 0, 0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.72),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(1, 2),
		Speed = NumberRange.new(0, 0),
		Rotation = NumberRange.new(-360, 360),
		RotSpeed = NumberRange.new(-360, -180),
		LightEmission = 0,
		LightInfluence = 0,
		ZOffset = 0.2 * s,
	})

	-- CORE RING (deep violet spinning plasma ring)
	add(22, {
		Name = "BH_B_CORE_RING",
		Texture = TEX_BH_RING,
		Color = ColorSequence.new(Color3.fromRGB(138, 20, 255)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 4 * s, 1 * s),
			NumberSequenceKeypoint.new(1, 8 * s, 1 * s),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(1, 2),
		Speed = NumberRange.new(0, 0),
		Rotation = NumberRange.new(-360, 360),
		RotSpeed = NumberRange.new(-180, -180),
		LightEmission = 1,
		LightInfluence = 0,
		ZOffset = -0.1 * s,
	})

	-- CREEPING DARK (Grid8x8 animated dark vortex)
	add(40, {
		Name = "BH_B_CREEPING_DARK",
		Texture = TEX_BH_VOID,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8,
		FlipbookMode = Enum.ParticleFlipbookMode.Loop,
		FlipbookFramerate = NumberRange.new(25, 25),
		Color = ColorSequence.new(Color3.new(0, 0, 0)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 10 * s),
			NumberSequenceKeypoint.new(0.5, 18.7 * s, 1 * s),
			NumberSequenceKeypoint.new(1, 20 * s, 1 * s),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.12),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(0.001, 0.001),
		Rotation = NumberRange.new(-360, 360),
		RotSpeed = NumberRange.new(-45, 45),
		LightEmission = 0,
		LightInfluence = 0,
		ZOffset = 0.1 * s,
	})

	-- VOID (Grid8x8 glowing neon purple outer swirl)
	add(48, {
		Name = "BH_B_VOID",
		Texture = TEX_BH_VOID,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8,
		FlipbookMode = Enum.ParticleFlipbookMode.Loop,
		FlipbookFramerate = NumberRange.new(25, 25),
		Color = ColorSequence.new(Color3.fromRGB(190, 24, 255)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 23 * s, 2.5 * s),
			NumberSequenceKeypoint.new(1, 25 * s, 2.5 * s),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(0.001, 0.001),
		Rotation = NumberRange.new(-360, 360),
		LightEmission = 1,
		LightInfluence = 0,
		ZOffset = -0.15 * s,
	})

	return list
end

-- Attach PetLab "03 - BLACK HOLE [A]" Gargantua accretion & lensing flare emitters
local function attachPetLabBlackHoleA(host: Instance, s: number, rateScale: number): { { pe: ParticleEmitter, baseRate: number } }
	local list: { { pe: ParticleEmitter, baseRate: number } } = {}
	local function add(baseRate: number, props: { [string]: any })
		props.Rate = 0
		table.insert(list, { pe = createEmitter(host, props), baseRate = math.max(1, baseRate * rateScale) })
	end

	-- CORE RING (fiery golden-orange inner accretion)
	add(22, {
		Name = "BH_A_CORE_RING",
		Texture = TEX_BH_RING,
		Color = ColorSequence.new(Color3.fromRGB(255, 118, 36), Color3.fromRGB(255, 76, 20)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 3.2 * s, 0.8 * s),
			NumberSequenceKeypoint.new(1, 7.2 * s, 0.8 * s),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(1, 2),
		Speed = NumberRange.new(0, 0),
		Rotation = NumberRange.new(-360, 360),
		RotSpeed = NumberRange.new(-180, -180),
		LightEmission = 1,
		LightInfluence = 0,
		ZOffset = -0.08 * s,
	})

	-- OUTER RING (wide glowing accretion halo)
	add(20, {
		Name = "BH_A_OUTER_RING",
		Texture = TEX_BH_RING,
		Color = ColorSequence.new(Color3.fromRGB(255, 96, 23)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 10 * s, 1 * s),
			NumberSequenceKeypoint.new(0.25, 12 * s, 1 * s),
			NumberSequenceKeypoint.new(1, 12.5 * s, 1 * s),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.84),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(1, 2),
		Speed = NumberRange.new(0, 0),
		Rotation = NumberRange.new(-360, 360),
		RotSpeed = NumberRange.new(-180, -180),
		LightEmission = 1,
		LightInfluence = 0,
		ZOffset = -0.12 * s,
	})

	-- EVENT HORIZON 01 (signature horizontal Gargantua lensing flare via Squash 0 -> -5!)
	add(18, {
		Name = "BH_A_HORIZON_01",
		Texture = TEX_BH_CORE,
		Color = ColorSequence.new(Color3.fromRGB(255, 108, 34)),
		Size = NumberSequence.new(10 * s),
		Squash = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0, 0.8),
			NumberSequenceKeypoint.new(1, -5, 0.8),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.45, 0.82),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(0, 0),
		LightEmission = 1,
		LightInfluence = 0,
		ZOffset = -0.1 * s,
	})

	-- EVENT HORIZON 02 (secondary flare Squash 1 -> -2)
	add(18, {
		Name = "BH_A_HORIZON_02",
		Texture = TEX_BH_CORE,
		Color = ColorSequence.new(Color3.fromRGB(255, 87, 20)),
		Size = NumberSequence.new(10 * s),
		Squash = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1, 0.8),
			NumberSequenceKeypoint.new(1, -2, 0.8),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.45, 0.84),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(0, 0),
		LightEmission = 1,
		LightInfluence = 0,
		ZOffset = -0.1 * s,
	})

	-- EVENT HORIZON 03 (radial corona bloom)
	add(16, {
		Name = "BH_A_HORIZON_03",
		Texture = TEX_BH_CORE,
		Color = ColorSequence.new(Color3.fromRGB(255, 92, 26), Color3.fromRGB(168, 42, 255)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 10 * s),
			NumberSequenceKeypoint.new(1, 20 * s, 4 * s),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.45, 0.86),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(0.001, 0.001),
		LightEmission = 1,
		LightInfluence = 0,
		ZOffset = -0.14 * s,
	})

	return list
end

function BlackHoleEffects.Create(cfg: any, quality: string, lowVFX: boolean, disableVFX: boolean): EffectInstance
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

	-- 1. Colossal Sky Singularity Core (solid pitch-black sphere + subtle neon accretion rim)
	local coreRadius = 19
	local corePart = makePart(rootFolder, Vector3.one * (coreRadius * 2), cfg.colors.singularityCore, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0)
	corePart.Name = "BlackHoleCore"
	local rimPart = makePart(rootFolder, Vector3.new(coreRadius * 3.8, 1.4, coreRadius * 3.8), cfg.colors.accretionGold, Enum.Material.Neon, Enum.PartType.Cylinder, 0.55)
	rimPart.Name = "AccretionDiscCore"

	-- Attach combined PetLab BlackHole [A] (Gargantua lensing) + [B] (Cosmic Violet Void) scaled for sky
	local skyEmittersA: { { pe: ParticleEmitter, baseRate: number } } = {}
	local skyEmittersB: { { pe: ParticleEmitter, baseRate: number } } = {}
	local shockAuraPe: ParticleEmitter? = nil
	local shockWavePe: ParticleEmitter? = nil

	if not disableVFX then
		local rateMult = budget.emitterScale or 0.75
		skyEmittersB = attachPetLabBlackHoleB(corePart, 4.4, rateMult)
		skyEmittersA = attachPetLabBlackHoleA(corePart, 4.8, rateMult)

		shockAuraPe = createEmitter(corePart, {
			Name = "SingularityCollapseAura",
			Texture = TEX_PORTAL_AURA,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = ColorSequence.new(cfg.colors.accretionGold, cfg.colors.voidViolet),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 32), NumberSequenceKeypoint.new(1, 140) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.85, 1.25),
			Speed = NumberRange.new(0, 0),
			LightEmission = 1,
			ZOffset = 6,
			Rate = 0,
		})
		shockWavePe = createEmitter(corePart, {
			Name = "SingularityCollapseWave",
			Texture = TEX_WAVE,
			Color = ColorSequence.new(cfg.colors.accent, cfg.colors.accretionGold),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 28), NumberSequenceKeypoint.new(1, 165) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.95, 1.35),
			Speed = NumberRange.new(0, 0),
			LightEmission = 1,
			ZOffset = 8,
			Rate = 0,
		})
	end

	-- 2. Orbiting Voxel Accretion Debris Ring (tilted orbital plane around the Black Hole)
	local debrisList: { { part: Part, radius: number, angle: number, speed: number, yOff: number, spin: Vector3 } } = {}
	local debrisCount = if disableVFX then 0 else (budget.debrisCount or 12)
	for i = 1, debrisCount do
		local isGlow = (i % 3 == 0)
		local sz = 2.4 + (i % 4) * 1.35
		local col = if isGlow
			then (if i % 6 == 0 then cfg.colors.accretionGold else cfg.colors.voidViolet)
			else Color3.fromRGB(28, 18, 44)
		local mat = if isGlow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		local dp = makePart(rootFolder, Vector3.new(sz, sz * 0.85, sz * 1.15), col, mat, nil, 0)
		dp.Name = "AccretionDebris_" .. tostring(i)
		table.insert(debrisList, {
			part = dp,
			radius = 44 + (i % 5) * 11,
			angle = (i / math.max(1, debrisCount)) * math.pi * 2,
			speed = 0.34 + (i % 3) * 0.14,
			yOff = ((i % 3) - 1) * 4.5,
			spin = Vector3.new(0.7 + (i % 2) * 0.5, 1.1, 0.5),
		})
	end

	-- 3. Distant Ambient Mini Void Rifts (PetLab BlackHole [B] at world scale hovering far on perimeter)
	local riftHosts: { { part: Part, angleOffset: number, dist: number, height: number, phase: number, emitters: { { pe: ParticleEmitter, baseRate: number } } } } = {}
	local riftCount = if disableVFX then 0 else (budget.riftCount or 2)
	local riftAngles = { -0.72, 0.72, -1.25, 1.25 }
	for i = 1, math.min(riftCount, #riftAngles) do
		local rp = makePart(rootFolder, Vector3.one * 2, Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, nil, 1)
		rp.Name = "MiniVoidRift_" .. tostring(i)
		local ems = attachPetLabBlackHoleB(rp, 1.25, 0.55)
		table.insert(riftHosts, {
			part = rp,
			angleOffset = riftAngles[i],
			dist = 155 + (i % 2) * 35,
			height = 28 + (i % 2) * 16,
			phase = i * 1.7,
			emitters = ems,
		})
	end

	-- 4. Camera-relative Gravity Pull Stardust Motes (upward-drifting additive glow, zero dark squares)
	local moteHost = makePart(rootFolder, Vector3.new(95, 10, 95), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, nil, 1)
	moteHost.Name = "BlackHoleGravityMotes"
	local motePe: ParticleEmitter? = nil
	local starPe: ParticleEmitter? = nil
	if not disableVFX and (budget.moteRate or 0) > 0 then
		motePe = createEmitter(moteHost, {
			Name = "GravityPullMotes",
			Texture = TEX_CORE_GLOW,
			Color = ColorSequence.new(cfg.colors.voidViolet, cfg.colors.accretionGold),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.25),
				NumberSequenceKeypoint.new(0.45, 0.72),
				NumberSequenceKeypoint.new(1, 0.05),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, 0.28),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Lifetime = NumberRange.new(2.4, 4.2),
			Speed = NumberRange.new(5.5, 11.5),
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(18, 18),
			Acceleration = Vector3.new(0, 4.5, 0),
			LightEmission = 1,
			Rate = 0,
		})
		starPe = createEmitter(moteHost, {
			Name = "CosmicSparkStars",
			Texture = TEX_SPARK_STAR,
			Color = ColorSequence.new(cfg.colors.titleTop, cfg.colors.voidViolet),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.15),
				NumberSequenceKeypoint.new(0.5, 0.55),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.22),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Lifetime = NumberRange.new(2.0, 3.6),
			Speed = NumberRange.new(3.0, 7.5),
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(25, 25),
			RotSpeed = NumberRange.new(-90, 90),
			LightEmission = 1,
			Rate = 0,
		})
	end

	local curAlpha = 0.0
	local curCollapse = 0.0
	local curEnding = 0.0
	local pendingWave = false

	local inst: EffectInstance = {
		SetAlpha = function(alpha: number, collapse01: number, ending01: number)
			curAlpha = math.clamp(alpha, 0, 1)
			curCollapse = math.clamp(collapse01, 0, 1)
			curEnding = math.clamp(ending01, 0, 1)
		end,

		TriggerCollapseWave = function()
			pendingWave = true
		end,

		Update = function(_dt: number, totalClock: number, camPos: Vector3, refPos: Vector3, lookDir: Vector3, skyRefPos: Vector3?)
			local vis = math.clamp(curAlpha * (1 - curEnding), 0, 1)
			local anchor = skyRefPos or refPos
			local skyCenter = SkyLayout.Subject("BlackHole", anchor, lookDir)
			local stage = SkyLayout.Frame(anchor, lookDir)

			-- Breathing scale pulse as singularity stabilizes
			local scaleFactor = math.max(0.08, (0.35 + curCollapse * 0.65) * (1 - curEnding * 0.72))
			local pulse = 1 + math.sin(totalClock * 2.2) * 0.035
			local curRad = coreRadius * scaleFactor * pulse

			corePart.Size = Vector3.one * (curRad * 2)
			corePart.CFrame = CFrame.new(skyCenter)
			corePart.Transparency = 1 - vis

			-- Tilted neon accretion disc core facing slightly toward the sanctuary
			local discTilt = CFrame.Angles(math.rad(16), totalClock * 0.35, math.rad(-14))
			rimPart.Size = Vector3.new(1.1 * scaleFactor, curRad * 3.9, curRad * 3.9)
			rimPart.CFrame = CFrame.new(skyCenter) * discTilt * CFrame.Angles(0, 0, math.rad(90))
			rimPart.Transparency = 1 - vis * (0.45 + curCollapse * 0.42)

			-- PetLab BlackHole [B] (always active as soon as anticipation starts)
			local bFactor = vis * (0.45 + curCollapse * 0.55)
			for _, entry in ipairs(skyEmittersB) do
				entry.pe.Rate = if bFactor > 0.05 then entry.baseRate * bFactor else 0
			end

			-- PetLab BlackHole [A] Gargantua golden lensing flare ramps up at climax/collapse
			local aFactor = vis * math.clamp(curCollapse * 1.15, 0, 1)
			for _, entry in ipairs(skyEmittersA) do
				entry.pe.Rate = if aFactor > 0.05 then entry.baseRate * aFactor else 0
			end

			if pendingWave then
				pendingWave = false
				if shockAuraPe then
					shockAuraPe:Emit(4)
				end
				if shockWavePe then
					shockWavePe:Emit(3)
				end
			end

			-- Orbiting voxel accretion debris
			local orbitPlane = CFrame.new(skyCenter) * CFrame.Angles(math.rad(16), 0, math.rad(-14))
			for _, d in ipairs(debrisList) do
				local a = d.angle + totalClock * d.speed * (0.6 + curCollapse * 0.6)
				local r = d.radius * scaleFactor
				local localPos = Vector3.new(math.cos(a) * r, d.yOff * scaleFactor + math.sin(a * 2 + totalClock) * 2.2, math.sin(a) * r)
				d.part.CFrame = orbitPlane * CFrame.new(localPos) * CFrame.Angles(totalClock * d.spin.X, totalClock * d.spin.Y, totalClock * d.spin.Z)
				d.part.Transparency = 1 - vis * curCollapse
			end

			-- Distant ambient mini Void Rifts
			local riftVis = vis * math.clamp((curCollapse - 0.15) / 0.85, 0, 1)
			for _, rift in ipairs(riftHosts) do
				local dirRot = CFrame.Angles(0, rift.angleOffset + math.sin(totalClock * 0.12 + rift.phase) * 0.08, 0)
				local worldOffset = (stage.Rotation * dirRot):VectorToWorldSpace(Vector3.new(0, rift.height + math.sin(totalClock * 0.9 + rift.phase) * 3.5, -rift.dist))
				rift.part.CFrame = CFrame.new(anchor + worldOffset)
				for _, entry in ipairs(rift.emitters) do
					entry.pe.Rate = if riftVis > 0.08 then entry.baseRate * riftVis else 0
				end
			end

			-- Camera-relative upward gravitational stardust motes
			moteHost.CFrame = CFrame.new(camPos.X, math.max(4, camPos.Y - 6), camPos.Z)
			if motePe then
				motePe.Rate = (budget.moteRate or 0) * vis * (0.4 + curCollapse * 0.6)
			end
			if starPe then
				starPe.Rate = math.floor((budget.moteRate or 0) * 0.45) * vis * (0.4 + curCollapse * 0.6)
			end
		end,

		Destroy = function()
			cleanup:Destroy()
		end,
	}

	return inst
end

return BlackHoleEffects
