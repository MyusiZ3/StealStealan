--!strict
-- AuroraEffects.luau
-- Smooth, luminous Celestial Aurora Borealis powered by multi-layer curved silk Beams & PetLab Holiness/Shiny/Aura VFX:
--   - Flowing curved double-layer Aurora Ribbon Curtains (ZERO stiff rectangular neon boxes!)
--   - PetLab Holiness Singular Rays + Twinkling 4-point Star Shines + Celestial Aura Wisps
--   - Pooled Shooting Stars & Periodic Ground Celestial Shimmer Circles
--   - Night Voxel Cloud Clusters drifting below the ribbons

local Workspace = game:GetService("Workspace")
local CleanupManager = require(script.Parent.Parent.CleanupManager)
local SkyLayout = require(script.Parent.Parent.SkyLayout)

-- Verified PetLab & Wild Rescue VFX textures
local TEX_SHINE_STAR = "rbxassetid://1084970835"   -- PetLab C - SHINY / K - HOLINESS star gleam
local TEX_HOLY_RAYS = "rbxassetid://1053548563"    -- PetLab K - HOLINESS Singular Rays
local TEX_HOLY_CIRCLE = "rbxassetid://1084991215"  -- PetLab K - HOLINESS Shining Circle
local TEX_AURA_WISP = "rbxassetid://8133845150"    -- PetLab Other/Aura topAura VelocityParallel
local TEX_PORTAL_AURA = "rbxassetid://11163755167" -- PetLab Portal AURA (Grid4x4)
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_CORE_GLOW = "rbxassetid://1360388830"

export type EffectInstance = {
	SetAlpha: (alpha: number, ribbonProgress: number, ending01: number) -> (),
	Update: (dt: number, totalClock: number, camPos: Vector3, refPos: Vector3, lookDir: Vector3) -> (),
	Destroy: () -> (),
}

local AuroraEffects = {}

local POOL_PARK_CF = CFrame.new(0, -900, 0)

local function makePart(parent: Instance, size: Vector3, col: Color3, mat: Enum.Material, transp: number?): Part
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
	p.Parent = parent
	return p
end

function AuroraEffects.Create(cfg: any, quality: string, lowVFX: boolean, disableVFX: boolean): EffectInstance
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

	-- 1. Flowing Double-Layer Silk Aurora Ribbons (Curved high-segment Beams + PetLab Celestial Rays)
	type RibbonLayer = {
		endA: Part,
		midP: Part,
		endB: Part,
		beamL: Beam,
		beamR: Beam,
		glowBeam: Beam,
		rayEmitter: ParticleEmitter?,
		baseY: number,
		baseZOff: number,
		spanX: number,
		curveAmp: number,
		phase: number,
		speed: number,
	}

	local layers: { RibbonLayer } = {}
	local palette = {
		{ a = cfg.colors.ribbonGreen, m = cfg.colors.ribbonCyan, b = cfg.colors.ribbonBlue, y = 0, z = 0, span = 370, curve = 58, spd = 0.68 },
		{ a = cfg.colors.ribbonCyan, m = cfg.colors.ribbonBlue, b = cfg.colors.ribbonPurple, y = 18, z = 36, span = 420, curve = -68, spd = 0.52 },
		{ a = cfg.colors.ribbonPurple, m = cfg.colors.ribbonCyan, b = cfg.colors.ribbonGreen, y = 32, z = 68, span = 450, curve = 74, spd = 0.42 },
		{ a = cfg.colors.ribbonBlue, m = cfg.colors.ribbonGreen, b = cfg.colors.ribbonPurple, y = 10, z = -30, span = 330, curve = -50, spd = 0.80 },
	}

	local layerCount = if disableVFX then 1 else math.clamp(budget.ribbonLayers, 1, #palette)

	for i = 1, layerCount do
		local pal = palette[i]
		local pA = makePart(rootFolder, Vector3.one, pal.a, Enum.Material.SmoothPlastic, 1)
		local pM = makePart(rootFolder, Vector3.one, pal.m, Enum.Material.SmoothPlastic, 1)
		local pB = makePart(rootFolder, Vector3.one, pal.b, Enum.Material.SmoothPlastic, 1)
		local attA = Instance.new("Attachment", pA)
		local attM = Instance.new("Attachment", pM)
		local attB = Instance.new("Attachment", pB)

		local function makeCurtainBeam(a0: Attachment, a1: Attachment, c0: Color3, c1: Color3, width: number, spd: number): Beam
			local bm = Instance.new("Beam")
			bm.Attachment0 = a0
			bm.Attachment1 = a1
			bm.Texture = TEX_ENERGY_TRAIL
			bm.TextureSpeed = spd
			bm.TextureLength = 2.8
			bm.Width0 = width
			bm.Width1 = width * 1.15
			bm.Segments = 22
			bm.FaceCamera = true
			bm.LightEmission = 1
			bm.Color = ColorSequence.new(c0, c1)
			bm.Transparency = NumberSequence.new(1)
			bm.Parent = pM
			return bm
		end

		local bmL = makeCurtainBeam(attA, attM, pal.a, pal.m, 44, 0.24 + i * 0.05)
		local bmR = makeCurtainBeam(attM, attB, pal.m, pal.b, 44, 0.24 + i * 0.05)
		local glowBm = makeCurtainBeam(attA, attB, pal.a, pal.b, 74, -(0.14 + i * 0.03))

		local rayPe: ParticleEmitter? = nil
		if not disableVFX and i <= 2 then
			local rp = Instance.new("ParticleEmitter")
			rp.Name = "AuroraCelestialRays"
			rp.Texture = TEX_HOLY_RAYS
			rp.Color = ColorSequence.new(pal.a, pal.b)
			rp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 16), NumberSequenceKeypoint.new(0.5, 32), NumberSequenceKeypoint.new(1, 24) })
			rp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.58), NumberSequenceKeypoint.new(1, 1) })
			rp.Lifetime = NumberRange.new(1.8, 2.8)
			rp.Speed = NumberRange.new(0, 1)
			rp.RotSpeed = NumberRange.new(-14, 14)
			rp.LightEmission = 1
			rp.Rate = 0
			rp.Parent = pM
			rayPe = rp
		end

		table.insert(layers, {
			endA = pA,
			midP = pM,
			endB = pB,
			beamL = bmL,
			beamR = bmR,
			glowBeam = glowBm,
			rayEmitter = rayPe,
			baseY = pal.y,
			baseZOff = pal.z,
			spanX = pal.span,
			curveAmp = pal.curve,
			phase = i * 1.45,
			speed = pal.spd,
		})
	end

	-- 2. Night Voxel Clouds underneath the Aurora
	type NightCloud = {
		parts: { { part: Part, off: Vector3 } },
		baseX: number,
		baseY: number,
		baseZ: number,
		speed: number,
		seed: number,
	}
	local clouds: { NightCloud } = {}
	local cTotal = if disableVFX then 0 else budget.cloudCount
	for i = 1, cTotal do
		local cParts: { { part: Part, off: Vector3 } } = {}
		local col = if i % 2 == 0 then cfg.colors.cloudNight else cfg.colors.cloudAccent
		local mainB = makePart(rootFolder, Vector3.new(38, 8, 18), col, Enum.Material.SmoothPlastic, 1)
		local topB = makePart(rootFolder, Vector3.new(20, 6, 12), col, Enum.Material.SmoothPlastic, 1)
		table.insert(cParts, { part = mainB, off = Vector3.zero })
		table.insert(cParts, { part = topB, off = Vector3.new(if i % 2 == 0 then 6 else -6, 6, 0) })
		table.insert(clouds, {
			parts = cParts,
			baseX = ((i - 1) - cTotal * 0.5) * 76,
			baseY = 62 + (i % 3) * 12,
			baseZ = 155 + (i % 3) * 44,
			speed = 3.2 + (i % 2) * 1.5,
			seed = i * 1.1,
		})
	end

	-- 3. PetLab Starfield Gleam Emitter (Soft 4-point twinkling stars instead of solid Neon squares!)
	local starSkyBox = makePart(rootFolder, Vector3.new(360, 60, 120), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	local starShinePe: ParticleEmitter? = nil
	if not disableVFX then
		local st = Instance.new("ParticleEmitter")
		st.Name = "AuroraSkyStars"
		st.Texture = TEX_SHINE_STAR
		st.Color = ColorSequence.new(cfg.colors.starCore, cfg.colors.ribbonCyan)
		st.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 6.5), NumberSequenceKeypoint.new(1, 0) })
		st.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.12), NumberSequenceKeypoint.new(1, 1) })
		st.Lifetime = NumberRange.new(2.0, 3.8)
		st.Speed = NumberRange.new(0, 0)
		st.RotSpeed = NumberRange.new(-20, 20)
		st.LightEmission = 1
		st.Rate = 0
		st.Parent = starSkyBox
		starShinePe = st
	end

	-- 4. Pooled Shooting Stars
	type ShootingStar = {
		part: Part,
		trail: Trail,
		active: boolean,
		pos: Vector3,
		vel: Vector3,
		age: number,
		dur: number,
		nextSpawnAt: number,
	}
	local shootingPool: { ShootingStar } = {}
	local shootCount = if disableVFX then 0 else budget.shootingStars
	for i = 1, shootCount do
		local sp = makePart(rootFolder, Vector3.new(2.0, 2.0, 2.8), cfg.colors.shootingStar, Enum.Material.Neon, 1)
		local a0 = Instance.new("Attachment", sp)
		a0.Position = Vector3.new(0, 0.75, 0)
		local a1 = Instance.new("Attachment", sp)
		a1.Position = Vector3.new(0, -0.75, 0)
		local tr = Instance.new("Trail", sp)
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Lifetime = 0.62
		tr.LightEmission = 1
		tr.Color = ColorSequence.new(Color3.new(1, 1, 1), cfg.colors.ribbonCyan)
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 1) })
		tr.Enabled = false
		table.insert(shootingPool, {
			part = sp,
			trail = tr,
			active = false,
			pos = POOL_PARK_CF.Position,
			vel = Vector3.zero,
			age = 0,
			dur = 0.9,
			nextSpawnAt = 1.4 + i * 2.5,
		})
	end

	-- 5. Camera-Relative Celestial Motes, Rising Aurora Wisps & Periodic Ground Shimmer Rings
	local dustBox = makePart(rootFolder, Vector3.new(90, 26, 90), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	local dustEmitter: ParticleEmitter? = nil
	local wispEmitter: ParticleEmitter? = nil
	local glowMoteEmitter: ParticleEmitter? = nil
	if not disableVFX then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "AuroraCelestialStars"
		pe.Texture = TEX_SPARK_STAR
		pe.Color = ColorSequence.new(cfg.colors.ribbonCyan, cfg.colors.ribbonPurple)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.5, 0.60), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.16), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(3.2, 5.2)
		pe.Speed = NumberRange.new(1.5, 4.5)
		pe.EmissionDirection = Enum.NormalId.Top
		pe.SpreadAngle = Vector2.new(45, 45)
		pe.LightEmission = 1
		pe.Rate = 0
		pe.Parent = dustBox
		dustEmitter = pe

		local wp = Instance.new("ParticleEmitter")
		wp.Name = "AuroraRisingWisps"
		wp.Texture = TEX_AURA_WISP
		wp.Orientation = Enum.ParticleOrientation.VelocityParallel
		wp.Color = ColorSequence.new(cfg.colors.ribbonGreen, cfg.colors.ribbonPurple)
		wp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 1.3), NumberSequenceKeypoint.new(1, 0) })
		wp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.38), NumberSequenceKeypoint.new(1, 1) })
		wp.Lifetime = NumberRange.new(1.4, 2.4)
		wp.Speed = NumberRange.new(8, 16)
		wp.EmissionDirection = Enum.NormalId.Top
		wp.SpreadAngle = Vector2.new(25, 25)
		wp.LightEmission = 1
		wp.Rate = 0
		wp.Parent = dustBox
		wispEmitter = wp

		local gm = Instance.new("ParticleEmitter")
		gm.Name = "AuroraSoftGlowMotes"
		gm.Texture = TEX_CORE_GLOW
		gm.Color = ColorSequence.new(cfg.colors.ribbonCyan, cfg.colors.ribbonGreen)
		gm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.0), NumberSequenceKeypoint.new(0.5, 1.8), NumberSequenceKeypoint.new(1, 0.3) })
		gm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.72), NumberSequenceKeypoint.new(1, 1) })
		gm.Lifetime = NumberRange.new(3.0, 4.8)
		gm.Speed = NumberRange.new(1.0, 3.0)
		gm.SpreadAngle = Vector2.new(180, 35)
		gm.LightEmission = 1
		gm.Rate = 0
		gm.Parent = dustBox
		glowMoteEmitter = gm
	end

	-- Periodic Ground Celestial Shimmer Bloom (PetLab Holiness Circle + Portal Aura)
	local bloomAnchor = makePart(rootFolder, Vector3.one, cfg.colors.ribbonCyan, Enum.Material.SmoothPlastic, 1)
	bloomAnchor.CFrame = POOL_PARK_CF
	local bloomCirclePe: ParticleEmitter? = nil
	local bloomAuraPe: ParticleEmitter? = nil
	if not disableVFX then
		local bc = Instance.new("ParticleEmitter")
		bc.Name = "AuroraGroundCircle"
		bc.Texture = TEX_HOLY_CIRCLE
		bc.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		bc.EmissionDirection = Enum.NormalId.Top
		bc.Color = ColorSequence.new(cfg.colors.ribbonCyan, cfg.colors.ribbonPurple)
		bc.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 24) })
		bc.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		bc.Lifetime = NumberRange.new(1.2, 1.8)
		bc.Speed = NumberRange.new(0.1, 0.2)
		bc.RotSpeed = NumberRange.new(25, 45)
		bc.LightEmission = 1
		bc.Rate = 0
		bc.Parent = bloomAnchor
		bloomCirclePe = bc

		local ba = Instance.new("ParticleEmitter")
		ba.Name = "AuroraBloomAura"
		ba.Texture = TEX_PORTAL_AURA
		ba.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		ba.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		ba.Color = ColorSequence.new(cfg.colors.ribbonGreen, cfg.colors.ribbonCyan)
		ba.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 22) })
		ba.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		ba.Lifetime = NumberRange.new(0.8, 1.2)
		ba.Speed = NumberRange.new(0, 0)
		ba.LightEmission = 1
		ba.Rate = 0
		ba.Parent = bloomAnchor
		bloomAuraPe = ba
	end

	local nextBloomAt = 3.5
	local curAlpha = 0.0
	local curRibbon = 0.0
	local curEnding = 0.0
	local bulkParts: { BasePart } = {}
	local bulkCFs: { CFrame } = {}

	return {
		SetAlpha = function(alpha: number, ribbonProgress: number, ending01: number)
			curAlpha = math.clamp(alpha, 0, 1)
			curRibbon = math.clamp(ribbonProgress, 0, 1)
			curEnding = math.clamp(ending01, 0, 1)
		end,

		Update = function(dt: number, totalClock: number, _camPos: Vector3, refPos: Vector3, lookDir: Vector3)
			local visScale = curAlpha * (1 - curEnding)
			local ribbonVis = visScale * curRibbon
			local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
			local dir = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, 1)
			local skyCenter = SkyLayout.Subject("Aurora", refPos, dir)

			table.clear(bulkParts)
			table.clear(bulkCFs)

			for _, lyr in ipairs(layers) do
				local expand = 0.25 + curRibbon * 0.75
				local halfSpan = lyr.spanX * 0.5 * expand
				local waveY = math.sin(totalClock * lyr.speed + lyr.phase) * 11
				local waveZ = math.cos(totalClock * lyr.speed * 0.75 + lyr.phase) * 18
				local midWaveY = math.cos(totalClock * lyr.speed * 0.9 + lyr.phase) * 14

				local posA = Vector3.new(skyCenter.X - halfSpan, skyCenter.Y + lyr.baseY + waveY, skyCenter.Z + lyr.baseZOff + waveZ)
				local posM = Vector3.new(skyCenter.X + math.sin(totalClock * 0.35 + lyr.phase) * 28, skyCenter.Y + lyr.baseY + midWaveY, skyCenter.Z + lyr.baseZOff - waveZ * 0.6)
				local posB = Vector3.new(skyCenter.X + halfSpan, skyCenter.Y + lyr.baseY - waveY * 0.65, skyCenter.Z + lyr.baseZOff - waveZ * 0.5)

				table.insert(bulkParts, lyr.endA)
				table.insert(bulkCFs, CFrame.new(posA))
				table.insert(bulkParts, lyr.midP)
				table.insert(bulkCFs, CFrame.new(posM))
				table.insert(bulkParts, lyr.endB)
				table.insert(bulkCFs, CFrame.new(posB))

				local c0 = lyr.curveAmp + math.sin(totalClock * lyr.speed + lyr.phase) * 26
				local c1 = -lyr.curveAmp + math.cos(totalClock * lyr.speed + lyr.phase) * 26
				lyr.beamL.CurveSize0 = c0 * 0.65
				lyr.beamL.CurveSize1 = c1 * 0.45
				lyr.beamR.CurveSize0 = -c1 * 0.45
				lyr.beamR.CurveSize1 = c1 * 0.65
				lyr.glowBeam.CurveSize0 = c0
				lyr.glowBeam.CurveSize1 = c1

				local trCore = 1 - ribbonVis * 0.66
				local trGlow = 1 - ribbonVis * 0.32
				local seqCore = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.15, trCore),
					NumberSequenceKeypoint.new(0.85, trCore),
					NumberSequenceKeypoint.new(1, 1),
				})
				lyr.beamL.Transparency = seqCore
				lyr.beamR.Transparency = seqCore
				lyr.glowBeam.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.22, trGlow),
					NumberSequenceKeypoint.new(0.78, trGlow),
					NumberSequenceKeypoint.new(1, 1),
				})
				if lyr.rayEmitter then
					lyr.rayEmitter.Rate = math.round(3.5 * ribbonVis)
				end
			end

			for _, cl in ipairs(clouds) do
				local dx = ((cl.baseX + totalClock * cl.speed + 260) % 520) - 260
				local cPos = Vector3.new(skyCenter.X + dx, cl.baseY + math.sin(totalClock * 0.35 + cl.seed) * 2, refPos.Z + cl.baseZ)
				for _, b in ipairs(cl.parts) do
					b.part.Transparency = 1 - visScale * 0.72
					table.insert(bulkParts, b.part)
					table.insert(bulkCFs, CFrame.new(cPos + b.off))
				end
			end

			starSkyBox.CFrame = CFrame.new(skyCenter + Vector3.new(0, 14, 15))
			if starShinePe then
				starShinePe.Rate = math.round(budget.starSprites * 0.85 * visScale)
			end

			for _, sh in ipairs(shootingPool) do
				if not sh.active then
					if visScale > 0.35 and totalClock >= sh.nextSpawnAt then
						sh.active = true
						sh.age = 0
						sh.dur = 0.75 + math.random() * 0.35
						local sx = skyCenter.X + math.random(-150, 150)
						sh.pos = Vector3.new(sx, skyCenter.Y + 34 + math.random(0, 28), skyCenter.Z + math.random(-25, 35))
						sh.vel = Vector3.new(math.random(-110, 110) + 95, -52, 22)
						sh.part.Transparency = 0.1
						sh.trail.Enabled = false
						sh.part.CFrame = CFrame.lookAt(sh.pos, sh.pos + sh.vel)
						sh.trail:Clear()
						sh.trail.Enabled = true
					end
				else
					sh.age += dt
					if sh.age >= sh.dur or visScale <= 0.1 then
						sh.active = false
						sh.trail.Enabled = false
						sh.trail:Clear()
						sh.part.Transparency = 1
						sh.pos = POOL_PARK_CF.Position
						sh.nextSpawnAt = totalClock + 2.8 + math.random() * 4.2
						table.insert(bulkParts, sh.part)
						table.insert(bulkCFs, POOL_PARK_CF)
					else
						sh.pos += sh.vel * dt
						sh.part.Transparency = 0.1 + (sh.age / sh.dur) * 0.85
						table.insert(bulkParts, sh.part)
						table.insert(bulkCFs, CFrame.lookAt(sh.pos, sh.pos + sh.vel))
					end
				end
			end

			if not disableVFX and ribbonVis > 0.65 and curEnding < 0.05 and totalClock >= nextBloomAt then
				nextBloomAt = totalClock + (if quality == "Low" then 8.0 else 4.5) + math.random() * 2.5
				local lat = (math.random() - 0.5) * 110
				local fwd = 45 + math.random() * 75
				local bPos = Vector3.new(refPos.X + lat, math.max(1.2, refPos.Y - 2), refPos.Z) + dir * fwd
				bloomAnchor.CFrame = CFrame.new(bPos)
				if bloomCirclePe then bloomCirclePe:Emit(2) end
				if bloomAuraPe then bloomAuraPe:Emit(2) end
			end

			if #bulkParts > 0 then
				Workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
			end

			dustBox.CFrame = CFrame.new(refPos + Vector3.new(0, 12, 0) + dir * 12)
			if dustEmitter then
				dustEmitter.Rate = math.round(budget.particleRate * 1.15 * ribbonVis)
			end
			if wispEmitter then
				wispEmitter.Rate = math.round(math.max(3, budget.particleRate * 0.45) * ribbonVis)
			end
			if glowMoteEmitter then
				glowMoteEmitter.Rate = math.round(math.max(3, budget.particleRate * 0.40) * ribbonVis)
			end
		end,

		Destroy = function()
			cleanup:Destroy()
		end,
	}
end

return AuroraEffects
