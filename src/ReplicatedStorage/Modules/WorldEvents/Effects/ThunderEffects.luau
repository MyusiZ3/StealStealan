--!strict
-- ThunderEffects.luau
-- Fluid, organic Thunderstorm VFX powered by PetLab animated flipbook lightning & water emitters:
--   - Animated 8x8 Flipbook Branching Lightning Bolts (05/06 LIGHTNING STRIKE [A]/[B]) + 4x4 Electric Burst (I - ELECTRIC BURST)
--   - Multi-segment glowing Electric Beam sky bolts (reusable pooled Attachments & Beams — zero stiff box parts!)
--   - In-cloud electrical sheet flashes across modular storm cloud clusters
--   - PetLab Rain Pour + Ground Ripples + Water Splashes + Electric Wind Streaks (camera-relative, zero black boxes)

local Workspace = game:GetService("Workspace")
local CleanupManager = require(script.Parent.Parent.CleanupManager)
local SkyLayout = require(script.Parent.Parent.SkyLayout)

-- Verified PetLab & Wild Rescue VFX textures
local TEX_BOLT_A = "rbxassetid://10547286472"      -- PetLab 05 - LIGHTNING STRIKE [A] / G - LIGHTNING BOLT 01 (Grid8x8 OneShot)
local TEX_BOLT_B = "rbxassetid://10547263850"      -- PetLab 06 - LIGHTNING STRIKE [B] / H - LIGHTNING BOLT 02 (Grid8x8 OneShot)
local TEX_ELEC_01 = "rbxassetid://11515478646"     -- PetLab A - ELECTRICITY 01 (Grid4x4 OneShot)
local TEX_ELEC_02 = "rbxassetid://12390063093"     -- PetLab B/C - ELECTRICITY 02/03 (Grid8x8 OneShot)
local TEX_ELEC_04 = "rbxassetid://12390081661"     -- PetLab D - ELECTRICITY 04 (Grid8x8 OneShot)
local TEX_ELEC_05 = "rbxassetid://12390096354"     -- PetLab E - ELECTRICITY 05 (Grid8x8 OneShot)
local TEX_ELEC_06 = "rbxassetid://12390113643"     -- PetLab F - ELECTRICITY 06 (Grid8x8 OneShot, Squash -0.3)
local TEX_ELEC_BURST = "rbxassetid://12996830609"  -- PetLab I - ELECTRIC BURST (Grid4x4 OneShot)
local TEX_ELEC_ARC = "rbxassetid://8084911316"     -- PetLab G - CHARGE Primary Arcs
local TEX_RESIDUE = "rbxassetid://4509687978"      -- PetLab Lightning Residue / Rain Pour streak
local TEX_RAIN_SPLASH = "rbxassetid://241576804"   -- PetLab F - RAIN, SPLASH
local TEX_RAIN_RIPPLE = "rbxassetid://838367768"   -- PetLab F - RAIN, RIPPLE
local TEX_WAVE = "rbxassetid://8047796070"         -- PetLab Wave2 shock ring
local TEX_LIGHTNING_BEAM = "rbxassetid://136218893343214"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"

export type EffectInstance = {
	SetAlpha: (alpha: number, stormIntensity: number, ending01: number) -> (),
	TriggerMainStrike: (refPos: Vector3, lookDir: Vector3) -> (),
	TriggerDistantArc: (refPos: Vector3) -> (),
	Update: (dt: number, totalClock: number, camPos: Vector3, refPos: Vector3, lookDir: Vector3) -> (),
	Destroy: () -> (),
}

local ThunderEffects = {}

local POOL_PARK_CF = CFrame.new(0, -900, 0)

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

local STORM_CHUNK_RECIPES: { { { x: number, y: number, z: number, sx: number, sy: number, sz: number, colIdx: number } } } = {
	{
		{ x = 0, y = 0, z = 0, sx = 54, sy = 10, sz = 28, colIdx = 1 },
		{ x = -14, y = 7, z = 2, sx = 24, sy = 9, sz = 18, colIdx = 2 },
		{ x = 14, y = 8, z = -3, sx = 22, sy = 10, sz = 18, colIdx = 3 },
	},
	{
		{ x = 0, y = 0, z = 0, sx = 38, sy = 8, sz = 20, colIdx = 2 },
		{ x = 6, y = 6, z = 1, sx = 18, sy = 7, sz = 14, colIdx = 3 },
	},
	{
		{ x = 0, y = 0, z = 0, sx = 46, sy = 9, sz = 24, colIdx = 1 },
		{ x = -8, y = 7, z = -2, sx = 26, sy = 8, sz = 16, colIdx = 2 },
		{ x = 8, y = 13, z = 0, sx = 16, sy = 8, sz = 12, colIdx = 3 },
	},
}

function ThunderEffects.Create(cfg: any, quality: string, lowVFX: boolean, disableVFX: boolean, onAmbientBolt: (() -> ())?): EffectInstance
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

	-- 1. Modular Voxel Storm Cloud Chunks with embedded PetLab sheet-lightning emitters
	type CloudChunk = {
		parts: { { part: Part, off: Vector3 } },
		flashEmitter: ParticleEmitter?,
		elecEmitter: ParticleEmitter?,
		baseX: number,
		baseY: number,
		baseZ: number,
		speed: number,
		seed: number,
	}
	local clouds: { CloudChunk } = {}
	local cPalette = { cfg.colors.cloudDark, cfg.colors.cloudMid, cfg.colors.cloudTop }
	local cloudTotal = if disableVFX then 0 else budget.cloudCount
	for i = 1, cloudTotal do
		local recipe = STORM_CHUNK_RECIPES[((i - 1) % #STORM_CHUNK_RECIPES) + 1]
		local cParts: { { part: Part, off: Vector3 } } = {}
		for _, blk in ipairs(recipe) do
			local baseCol = cPalette[blk.colIdx] or cfg.colors.cloudMid
			local p = makePart(rootFolder, Vector3.new(blk.sx, blk.sy, blk.sz), baseCol, Enum.Material.SmoothPlastic, nil, 1)
			table.insert(cParts, { part = p, off = Vector3.new(blk.x, blk.y, blk.z) })
		end
		local flashPe: ParticleEmitter? = nil
		local cloudElecPe: ParticleEmitter? = nil
		if not disableVFX and i <= 5 and #cParts > 0 then
			local pe = Instance.new("ParticleEmitter")
			pe.Name = "CloudSheetLightning"
			pe.Texture = TEX_ELEC_BURST
			pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			pe.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
			pe.Color = ColorSequence.new(cfg.colors.boltCore, cfg.colors.boltGlow)
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 14), NumberSequenceKeypoint.new(0.4, 28), NumberSequenceKeypoint.new(1, 18) })
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(0.28, 0.45)
			pe.Speed = NumberRange.new(0, 0)
			pe.LightEmission = 1
			pe.Rate = 0
			pe.Parent = cParts[1].part
			flashPe = pe

			-- PetLab B/C - ELECTRICITY 02/03 (8x8 crackling cloud-to-cloud arcs)
			local ce = Instance.new("ParticleEmitter")
			ce.Name = "CloudElectricityArcs"
			ce.Texture = if i % 2 == 0 then TEX_ELEC_02 else TEX_ELEC_05
			ce.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
			ce.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
			ce.Color = ColorSequence.new(Color3.fromRGB(134, 199, 255), cfg.colors.boltCore)
			ce.Size = NumberSequence.new(26)
			ce.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.8, 0.25), NumberSequenceKeypoint.new(1, 1) })
			ce.Lifetime = NumberRange.new(0.55, 0.95)
			ce.Speed = NumberRange.new(0, 0)
			ce.Rotation = NumberRange.new(-360, 360)
			ce.LightEmission = 1
			ce.Rate = 0
			ce.Parent = cParts[1].part
			cloudElecPe = ce
		end
		local spreadRow = ((i - 1) % 5) - 2
		table.insert(clouds, {
			parts = cParts,
			flashEmitter = flashPe,
			elecEmitter = cloudElecPe,
			baseX = spreadRow * 84 + (math.random() - 0.5) * 32,
			baseY = 74 + (i % 3) * 12,
			baseZ = 45 + (i % 4) * 56,
			speed = 7.5 + (i % 3) * 2.5,
			seed = i * 0.91,
		})
	end

	-- 2. Camera-Relative PetLab Rain Pour, Electric Wind Streaks, Ground Ripples & Water Splashes
	local rainAnchor = makePart(rootFolder, Vector3.new(108, 2, 108), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, nil, 1)
	local splashAnchor = makePart(rootFolder, Vector3.new(72, 0.5, 72), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, nil, 1)
	local rainEmitter: ParticleEmitter? = nil
	local windEmitter: ParticleEmitter? = nil
	local rippleEmitter: ParticleEmitter? = nil
	local splashEmitter: ParticleEmitter? = nil
	if not disableVFX then
		local r = Instance.new("ParticleEmitter")
		r.Name = "ThunderRainPour"
		r.Texture = TEX_RESIDUE
		r.Orientation = Enum.ParticleOrientation.VelocityParallel
		r.EmissionDirection = Enum.NormalId.Bottom
		r.Speed = NumberRange.new(98, 128)
		r.Lifetime = NumberRange.new(0.55, 0.82)
		r.Size = NumberSequence.new(0.22)
		r.Squash = NumberSequence.new(2.8)
		r.Color = ColorSequence.new(cfg.colors.rainColor, Color3.fromRGB(220, 240, 255))
		r.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.30),
			NumberSequenceKeypoint.new(0.85, 0.48),
			NumberSequenceKeypoint.new(1, 1),
		})
		r.SpreadAngle = Vector2.new(8, 8)
		r.LightEmission = 0.72
		r.Rate = 0
		r.Parent = rainAnchor
		rainEmitter = r

		if budget.windRate > 0 then
			local w = Instance.new("ParticleEmitter")
			w.Name = "ThunderWindStreaks"
			w.Texture = TEX_ENERGY_TRAIL
			w.Orientation = Enum.ParticleOrientation.VelocityParallel
			w.EmissionDirection = Enum.NormalId.Right
			w.Speed = NumberRange.new(48, 76)
			w.Lifetime = NumberRange.new(0.65, 1.1)
			w.Size = NumberSequence.new(0.8, 0.16)
			w.Color = ColorSequence.new(cfg.colors.windColor, cfg.colors.boltGlow)
			w.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.42),
				NumberSequenceKeypoint.new(1, 1),
			})
			w.SpreadAngle = Vector2.new(8, 16)
			w.LightEmission = 0.92
			w.Rate = 0
			w.Parent = rainAnchor
			windEmitter = w
		end

		if budget.mistRate > 0 then
			local rp = Instance.new("ParticleEmitter")
			rp.Name = "RainGroundRipples"
			rp.Texture = TEX_RAIN_RIPPLE
			rp.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			rp.EmissionDirection = Enum.NormalId.Top
			rp.Speed = NumberRange.new(0.05, 0.15)
			rp.Lifetime = NumberRange.new(0.28, 0.45)
			rp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 2.4) })
			rp.Color = ColorSequence.new(cfg.colors.rainColor)
			rp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(1, 1) })
			rp.LightEmission = 0.75
			rp.Rate = 0
			rp.Parent = splashAnchor
			rippleEmitter = rp

			local sp = Instance.new("ParticleEmitter")
			sp.Name = "RainWaterSplashes"
			sp.Texture = TEX_RAIN_SPLASH
			sp.EmissionDirection = Enum.NormalId.Top
			sp.Speed = NumberRange.new(4, 9)
			sp.Lifetime = NumberRange.new(0.22, 0.36)
			sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1.1) })
			sp.Color = ColorSequence.new(Color3.fromRGB(214, 238, 255))
			sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
			sp.LightEmission = 0.85
			sp.Rate = 0
			sp.Parent = splashAnchor
			splashEmitter = sp
		end
	end

	-- 3. Pooled Organic Lightning Strikes (PetLab 8x8 Animated Flipbook Bolts + Glowing Curved Electric Beams + Impact Burst)
	type StrikeSlot = {
		midAnchor: Part,
		topAnchor: Part,
		botAnchor: Part,
		midAtt: Attachment,
		topAtt: Attachment,
		botAtt: Attachment,
		beamUpper: Beam,
		beamLower: Beam,
		boltFlipA: ParticleEmitter,
		boltFlipB: ParticleEmitter,
		boltElecMid: ParticleEmitter,
		topElecDischarge: ParticleEmitter,
		impactBurst: ParticleEmitter,
		impactElec01: ParticleEmitter,
		impactElec06: ParticleEmitter,
		impactArc: ParticleEmitter,
		impactResidue: ParticleEmitter,
		impactWave: ParticleEmitter,
		light: PointLight?,
		active: boolean,
		age: number,
		dur: number,
		isMain: boolean,
	}

	local STRIKE_POOL_SIZE = 3
	local strikePool: { StrikeSlot } = {}

	for idx = 1, STRIKE_POOL_SIZE do
		local topA = makePart(rootFolder, Vector3.one, cfg.colors.boltCore, Enum.Material.SmoothPlastic, nil, 1)
		local midA = makePart(rootFolder, Vector3.one, cfg.colors.boltCore, Enum.Material.SmoothPlastic, nil, 1)
		local botA = makePart(rootFolder, Vector3.one, cfg.colors.boltCore, Enum.Material.SmoothPlastic, nil, 1)
		topA.CFrame = POOL_PARK_CF
		midA.CFrame = POOL_PARK_CF
		botA.CFrame = POOL_PARK_CF

		local attTop = Instance.new("Attachment", topA)
		local attMid = Instance.new("Attachment", midA)
		local attBot = Instance.new("Attachment", botA)

		local function makeElectricBeam(a0: Attachment, a1: Attachment): Beam
			local bm = Instance.new("Beam")
			bm.Attachment0 = a0
			bm.Attachment1 = a1
			bm.Texture = TEX_LIGHTNING_BEAM
			bm.TextureSpeed = 4.5
			bm.TextureLength = 2.0
			bm.Width0 = 8
			bm.Width1 = 6
			bm.Segments = 14
			bm.FaceCamera = true
			bm.LightEmission = 1
			bm.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, cfg.colors.boltGlow),
				ColorSequenceKeypoint.new(0.5, cfg.colors.boltCore),
				ColorSequenceKeypoint.new(1, cfg.colors.boltBranch),
			})
			bm.Transparency = NumberSequence.new(1)
			bm.Enabled = false
			bm.Parent = midA
			return bm
		end

		local bmUp = makeElectricBeam(attTop, attMid)
		local bmDn = makeElectricBeam(attMid, attBot)

		-- PetLab 05/06 LIGHTNING STRIKE [A]/[B] 8x8 Animated Flipbook Lightning Column
		local flipA = Instance.new("ParticleEmitter")
		flipA.Name = "PetLabLightningBoltA"
		flipA.Texture = TEX_BOLT_A
		flipA.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
		flipA.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		flipA.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
		flipA.Color = ColorSequence.new(cfg.colors.boltCore, cfg.colors.boltGlow)
		flipA.Size = NumberSequence.new(58)
		flipA.Squash = NumberSequence.new(1.35)
		flipA.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0.15), NumberSequenceKeypoint.new(1, 1) })
		flipA.Lifetime = NumberRange.new(0.45, 0.65)
		flipA.Speed = NumberRange.new(0, 0)
		flipA.LightEmission = 1
		flipA.Rate = 0
		flipA.Parent = midA

		local flipB = Instance.new("ParticleEmitter")
		flipB.Name = "PetLabLightningBoltB"
		flipB.Texture = TEX_BOLT_B
		flipB.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
		flipB.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		flipB.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
		flipB.Color = ColorSequence.new(cfg.colors.boltCore, cfg.colors.boltBranch)
		flipB.Size = NumberSequence.new(52)
		flipB.Squash = NumberSequence.new(1.3)
		flipB.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.78, 0.25), NumberSequenceKeypoint.new(1, 1) })
		flipB.Lifetime = NumberRange.new(0.42, 0.62)
		flipB.Speed = NumberRange.new(0, 0)
		flipB.LightEmission = 1
		flipB.Rate = 0
		flipB.Parent = midA

		-- PetLab E - ELECTRICITY 05 (8x8 crackling plasma field along strike column)
		local boltElecMid = Instance.new("ParticleEmitter")
		boltElecMid.Name = "PetLabElectricity05_Mid"
		boltElecMid.Texture = TEX_ELEC_05
		boltElecMid.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
		boltElecMid.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		boltElecMid.Color = ColorSequence.new(Color3.fromRGB(134, 199, 255), cfg.colors.boltCore)
		boltElecMid.Size = NumberSequence.new(36)
		boltElecMid.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.8, 0.25), NumberSequenceKeypoint.new(1, 1) })
		boltElecMid.Lifetime = NumberRange.new(0.55, 0.95)
		boltElecMid.Speed = NumberRange.new(0, 0)
		boltElecMid.Rotation = NumberRange.new(-360, 360)
		boltElecMid.LightEmission = 1
		boltElecMid.Rate = 0
		boltElecMid.Parent = midA

		-- PetLab D - ELECTRICITY 04 (8x8 high-voltage discharge in storm cloud at bolt origin)
		local topElecDischarge = Instance.new("ParticleEmitter")
		topElecDischarge.Name = "PetLabElectricity04_Top"
		topElecDischarge.Texture = TEX_ELEC_04
		topElecDischarge.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
		topElecDischarge.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		topElecDischarge.Color = ColorSequence.new(Color3.fromRGB(134, 199, 255), cfg.colors.boltGlow)
		topElecDischarge.Size = NumberSequence.new(34)
		topElecDischarge.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0.2), NumberSequenceKeypoint.new(1, 1) })
		topElecDischarge.Lifetime = NumberRange.new(0.28, 0.50)
		topElecDischarge.Speed = NumberRange.new(0, 0)
		topElecDischarge.Rotation = NumberRange.new(-360, 360)
		topElecDischarge.LightEmission = 1
		topElecDischarge.Rate = 0
		topElecDischarge.Parent = topA

		-- PetLab I - ELECTRIC BURST (Grid4x4) at strike impact
		local impBurst = Instance.new("ParticleEmitter")
		impBurst.Name = "PetLabElectricBurst"
		impBurst.Texture = TEX_ELEC_BURST
		impBurst.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		impBurst.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		impBurst.Color = ColorSequence.new(cfg.colors.boltCore, cfg.colors.boltGlow)
		impBurst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(0.5, 22), NumberSequenceKeypoint.new(1, 28) })
		impBurst.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		impBurst.Lifetime = NumberRange.new(0.35, 0.50)
		impBurst.Speed = NumberRange.new(0, 0)
		impBurst.LightEmission = 1
		impBurst.Rate = 0
		impBurst.Parent = botA

		-- PetLab A - ELECTRICITY 01 (4x4 snappy electric static at impact)
		local impElec01 = Instance.new("ParticleEmitter")
		impElec01.Name = "PetLabElectricity01_Impact"
		impElec01.Texture = TEX_ELEC_01
		impElec01.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		impElec01.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		impElec01.Color = ColorSequence.new(Color3.fromRGB(111, 181, 255), Color3.new(1, 1, 1))
		impElec01.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 18) })
		impElec01.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		impElec01.Lifetime = NumberRange.new(0.25, 0.38)
		impElec01.Speed = NumberRange.new(0, 0)
		impElec01.Rotation = NumberRange.new(-360, 360)
		impElec01.LightEmission = 1
		impElec01.Rate = 0
		impElec01.Parent = botA

		-- PetLab F - ELECTRICITY 06 (8x8 wide squashed ground-crawling lightning arcs)
		local impElec06 = Instance.new("ParticleEmitter")
		impElec06.Name = "PetLabElectricity06_Ground"
		impElec06.Texture = TEX_ELEC_06
		impElec06.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
		impElec06.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		impElec06.Color = ColorSequence.new(Color3.fromRGB(134, 199, 255), cfg.colors.boltBranch)
		impElec06.Size = NumberSequence.new(24)
		impElec06.Squash = NumberSequence.new(-0.3)
		impElec06.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.8, 0.25), NumberSequenceKeypoint.new(1, 1) })
		impElec06.Lifetime = NumberRange.new(0.48, 0.85)
		impElec06.Speed = NumberRange.new(0, 0)
		impElec06.LightEmission = 1
		impElec06.Rate = 0
		impElec06.Parent = botA

		-- PetLab G - CHARGE spinning electric arcs
		local impArc = Instance.new("ParticleEmitter")
		impArc.Name = "PetLabElectricArcs"
		impArc.Texture = TEX_ELEC_ARC
		impArc.Color = ColorSequence.new(cfg.colors.boltCore, cfg.colors.boltBranch)
		impArc.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 16) })
		impArc.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
		impArc.Lifetime = NumberRange.new(0.28, 0.44)
		impArc.Speed = NumberRange.new(5, 16)
		impArc.SpreadAngle = Vector2.new(180, 90)
		impArc.RotSpeed = NumberRange.new(-220, 220)
		impArc.LightEmission = 1
		impArc.Rate = 0
		impArc.Parent = botA

		-- PetLab Lightning Strike RESIDUE VelocityParallel flying electric sparks
		local impRes = Instance.new("ParticleEmitter")
		impRes.Name = "PetLabElectricResidue"
		impRes.Texture = TEX_RESIDUE
		impRes.Orientation = Enum.ParticleOrientation.VelocityParallel
		impRes.Color = ColorSequence.new(Color3.new(1, 1, 1), cfg.colors.boltGlow)
		impRes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.65), NumberSequenceKeypoint.new(1, 0) })
		impRes.Squash = NumberSequence.new(2.2)
		impRes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		impRes.Lifetime = NumberRange.new(0.28, 0.52)
		impRes.Speed = NumberRange.new(26, 52)
		impRes.EmissionDirection = Enum.NormalId.Top
		impRes.SpreadAngle = Vector2.new(75, 75)
		impRes.Drag = 2.5
		impRes.LightEmission = 1
		impRes.Rate = 0
		impRes.Parent = botA

		-- Expanding electric ground shockwave ring
		local impWave = Instance.new("ParticleEmitter")
		impWave.Name = "PetLabElectricWave"
		impWave.Texture = TEX_WAVE
		impWave.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		impWave.EmissionDirection = Enum.NormalId.Top
		impWave.Color = ColorSequence.new(cfg.colors.boltGlow, cfg.colors.boltBranch)
		impWave.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 30) })
		impWave.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		impWave.Lifetime = NumberRange.new(0.35, 0.55)
		impWave.Speed = NumberRange.new(0.1, 0.2)
		impWave.LightEmission = 1
		impWave.Rate = 0
		impWave.Parent = botA

		-- Only 1 dynamic PointLight on slot 1 (performance friendly!)
		local light: PointLight? = nil
		if idx == 1 then
			local pl = Instance.new("PointLight")
			pl.Color = cfg.colors.boltGlow
			pl.Range = 60
			pl.Brightness = 0
			pl.Enabled = false
			pl.Parent = botA
			light = pl
		end

		table.insert(strikePool, {
			midAnchor = midA,
			topAnchor = topA,
			botAnchor = botA,
			midAtt = attMid,
			topAtt = attTop,
			botAtt = attBot,
			beamUpper = bmUp,
			beamLower = bmDn,
			boltFlipA = flipA,
			boltFlipB = flipB,
			boltElecMid = boltElecMid,
			topElecDischarge = topElecDischarge,
			impactBurst = impBurst,
			impactElec01 = impElec01,
			impactElec06 = impElec06,
			impactArc = impArc,
			impactResidue = impRes,
			impactWave = impWave,
			light = light,
			active = false,
			age = 0,
			dur = 0.52,
			isMain = false,
		})
	end

	local function acquireStrikeSlot(): StrikeSlot?
		for _, s in ipairs(strikePool) do
			if not s.active then
				return s
			end
		end
		return strikePool[1]
	end

	local function fireOrganicStrike(topPt: Vector3, botPt: Vector3, isMain: boolean)
		if disableVFX then
			return
		end
		local slot = acquireStrikeSlot()
		if not slot then
			return
		end
		local midPt = topPt:Lerp(botPt, 0.50) + Vector3.new((math.random() - 0.5) * 16, 0, (math.random() - 0.5) * 16)
		slot.topAnchor.CFrame = CFrame.new(topPt)
		slot.midAnchor.CFrame = CFrame.new(midPt)
		slot.botAnchor.CFrame = CFrame.new(botPt + Vector3.new(0, 0.6, 0))

		local wScale = if isMain then 1.55 else 1.0
		slot.beamUpper.Width0 = 9.5 * wScale
		slot.beamUpper.Width1 = 6.5 * wScale
		slot.beamUpper.CurveSize0 = (math.random() - 0.5) * 24
		slot.beamUpper.CurveSize1 = (math.random() - 0.5) * 24
		slot.beamUpper.Transparency = NumberSequence.new(0.05)
		slot.beamUpper.Enabled = true

		slot.beamLower.Width0 = 7.0 * wScale
		slot.beamLower.Width1 = 4.2 * wScale
		slot.beamLower.CurveSize0 = (math.random() - 0.5) * 20
		slot.beamLower.CurveSize1 = (math.random() - 0.5) * 20
		slot.beamLower.Transparency = NumberSequence.new(0.05)
		slot.beamLower.Enabled = true

		slot.boltFlipA.Size = NumberSequence.new(if isMain then 76 else 54)
		slot.boltFlipB.Size = NumberSequence.new(if isMain then 68 else 46)
		slot.boltFlipA:Emit(if isMain then 3 else 2)
		slot.boltFlipB:Emit(if isMain then 2 else 1)
		slot.boltElecMid:Emit(if isMain then 3 else 2)
		slot.topElecDischarge:Emit(if isMain then 3 else 2)

		slot.impactBurst:Emit(if isMain then 3 else 2)
		slot.impactElec01:Emit(if isMain then 4 else 2)
		slot.impactElec06:Emit(if isMain then 3 else 2)
		slot.impactArc:Emit(if isMain then 6 else 3)
		slot.impactResidue:Emit(if isMain then 18 else 9)
		slot.impactWave:Emit(if isMain then 2 else 1)

		if slot.light then
			slot.light.Enabled = true
			slot.light.Brightness = if isMain then 7.5 else 4.5
		end

		slot.active = true
		slot.age = 0
		slot.dur = if isMain then 0.58 else 0.42
		slot.isMain = isMain
	end

	local bulkParts: { BasePart } = {}
	local bulkCFs: { CFrame } = {}
	local curAlpha = 0.0
	local curStorm = 0.0
	local curEnding = 0.0
	local nextAutoBoltAt = 1.6
	local nextCloudFlashAt = 1.1

	return {
		SetAlpha = function(alpha: number, stormIntensity: number, ending01: number)
			curAlpha = math.clamp(alpha, 0, 1)
			curStorm = math.clamp(stormIntensity, 0, 1)
			curEnding = math.clamp(ending01, 0, 1)
		end,

		TriggerMainStrike = function(refPos: Vector3, lookDir: Vector3)
			local topPt, botPt = SkyLayout.GetStrike(refPos, lookDir, { rootFolder })
			fireOrganicStrike(topPt, botPt, true)
			for _, cl in ipairs(clouds) do
				if cl.flashEmitter then
					cl.flashEmitter:Emit(2)
				end
				if cl.elecEmitter then
					cl.elecEmitter:Emit(2)
				end
			end
		end,

		TriggerDistantArc = function(refPos: Vector3)
			local ang = math.random() * math.pi * 2
			local dist = math.random(70, 155)
			local bot = Vector3.new(refPos.X + math.cos(ang) * dist, math.max(3, refPos.Y - 3), refPos.Z + math.sin(ang) * dist)
			local top = bot + Vector3.new(math.random(-18, 18), 120, math.random(-18, 18))
			fireOrganicStrike(top, bot, false)
		end,

		Update = function(dt: number, totalClock: number, _camPos: Vector3, refPos: Vector3, lookDir: Vector3)
			local visScale = curAlpha * (1 - curEnding)
			local stormVis = visScale * curStorm

			table.clear(bulkParts)
			table.clear(bulkCFs)

			for _, cl in ipairs(clouds) do
				local dx = ((cl.baseX + totalClock * cl.speed + 260) % 520) - 260
				local cPos = Vector3.new(refPos.X * 0.45 + dx, cl.baseY + math.sin(totalClock * 0.55 + cl.seed) * 3, refPos.Z + cl.baseZ)
				for _, b in ipairs(cl.parts) do
					b.part.Transparency = 1 - visScale * 0.90
					table.insert(bulkParts, b.part)
					table.insert(bulkCFs, CFrame.new(cPos + b.off))
				end
			end

			if not disableVFX and visScale > 0.45 and curEnding < 0.05 and totalClock >= nextCloudFlashAt and #clouds > 0 then
				nextCloudFlashAt = totalClock + 1.4 + math.random() * 2.0
				local pick = clouds[math.random(1, math.min(5, #clouds))]
				if pick and pick.flashEmitter then
					pick.flashEmitter:Emit(1)
				end
				if pick and pick.elecEmitter then
					pick.elecEmitter:Emit(2)
				end
			end

			local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
			local dir = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, 1)
			rainAnchor.CFrame = CFrame.new(refPos + Vector3.new(0, 44, 0) + dir * 12)
			splashAnchor.CFrame = CFrame.new(Vector3.new(refPos.X, math.max(1.0, refPos.Y - 2.4), refPos.Z) + dir * 12)
			if rainEmitter then
				rainEmitter.Rate = math.round(budget.rainRate * stormVis)
			end
			if windEmitter then
				windEmitter.Rate = math.round(budget.windRate * 1.3 * stormVis)
			end
			if rippleEmitter then
				rippleEmitter.Rate = math.round(budget.mistRate * 1.1 * stormVis)
			end
			if splashEmitter then
				splashEmitter.Rate = math.round(budget.mistRate * 0.9 * stormVis)
			end

			if stormVis > 0.55 and curEnding < 0.05 and totalClock >= nextAutoBoltAt then
				local minGap = math.max(2.6, budget.boltIntervalMin * 0.65)
				local maxGap = math.max(minGap + 1.5, budget.boltIntervalMax * 0.65)
				nextAutoBoltAt = totalClock + minGap + math.random() * (maxGap - minGap)
				local lat = (math.random() - 0.5) * 145
				local fwd = math.random(55, 165)
				local strikeBase = Vector3.new(refPos.X + lat, math.max(2, refPos.Y - 4), refPos.Z) + dir * fwd
				local top = strikeBase + Vector3.new(math.random(-18, 18), 125, math.random(-18, 18))
				fireOrganicStrike(top, strikeBase, false)
				if onAmbientBolt then
					pcall(onAmbientBolt)
				end
			end

			for _, slot in ipairs(strikePool) do
				if slot.active then
					slot.age += dt
					local a = math.clamp(slot.age / slot.dur, 0, 1)
					if a >= 1 then
						slot.active = false
						slot.beamUpper.Enabled = false
						slot.beamLower.Enabled = false
						if slot.light then
							slot.light.Enabled = false
							slot.light.Brightness = 0
						end
					else
						local flicker = if (a > 0.22 and a < 0.36) then 0.55 else (1 - a)
						local tr = 1 - math.clamp(flicker, 0, 1)
						slot.beamUpper.Transparency = NumberSequence.new(tr)
						slot.beamLower.Transparency = NumberSequence.new(tr)
						if slot.light then
							slot.light.Brightness = (if slot.isMain then 7.5 else 4.5) * math.max(0, 1 - a)
						end
					end
				end
			end

			if #bulkParts > 0 then
				Workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end,

		Destroy = function()
			cleanup:Destroy()
		end,
	}
end

return ThunderEffects
