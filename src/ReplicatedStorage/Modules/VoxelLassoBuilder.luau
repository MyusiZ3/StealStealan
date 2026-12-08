--!strict
-- VoxelLassoBuilder.luau
-- Builds 11 distinct chunky, blocky Roblox 3D lasso models (bottom grip + chunky rope loop + tier silhouettes).
-- Particle effects are emitted ONLY on Tiers 7-11 (Cosmic -> Primordial) and disabled under lowVFX.

local LassoConfig = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("LassoConfig"))

local VoxelLassoBuilder = {}
local BlenderModels = require(script.Parent.BlenderLassoModels)
VoxelLassoBuilder.MeshReady = BlenderModels.Ready

type TierTheme = {
	ropeMain: Color3,
	ropeAlt: Color3,
	bandCol: Color3,
	handleCol: Color3,
	handleMat: Enum.Material,
	ropeMat: Enum.Material,
	altMat: Enum.Material,
	bandMat: Enum.Material,
	glowCol: Color3,
}

local TIER_THEMES: { [number]: TierTheme } = {
	[1] = {
		ropeMain = Color3.fromRGB(186, 114, 52),
		ropeAlt = Color3.fromRGB(168, 98, 44),
		bandCol = Color3.fromRGB(98, 52, 22),
		handleCol = Color3.fromRGB(132, 74, 32),
		handleMat = Enum.Material.Wood,
		ropeMat = Enum.Material.SmoothPlastic,
		altMat = Enum.Material.SmoothPlastic,
		bandMat = Enum.Material.SmoothPlastic,
		glowCol = Color3.fromRGB(196, 128, 62),
	},
	[2] = {
		ropeMain = Color3.fromRGB(156, 112, 46),
		ropeAlt = Color3.fromRGB(82, 198, 68),
		bandCol = Color3.fromRGB(72, 232, 62),
		handleCol = Color3.fromRGB(118, 72, 34),
		handleMat = Enum.Material.Wood,
		ropeMat = Enum.Material.SmoothPlastic,
		altMat = Enum.Material.SmoothPlastic,
		bandMat = Enum.Material.Neon,
		glowCol = Color3.fromRGB(72, 224, 68),
	},
	[3] = {
		ropeMain = Color3.fromRGB(178, 108, 48),
		ropeAlt = Color3.fromRGB(48, 188, 255),
		bandCol = Color3.fromRGB(78, 214, 255),
		handleCol = Color3.fromRGB(134, 76, 36),
		handleMat = Enum.Material.Wood,
		ropeMat = Enum.Material.SmoothPlastic,
		altMat = Enum.Material.Neon,
		bandMat = Enum.Material.Neon,
		glowCol = Color3.fromRGB(48, 198, 255),
	},
	[4] = {
		ropeMain = Color3.fromRGB(182, 78, 252),
		ropeAlt = Color3.fromRGB(114, 48, 174),
		bandCol = Color3.fromRGB(224, 134, 255),
		handleCol = Color3.fromRGB(122, 68, 42),
		handleMat = Enum.Material.SmoothPlastic,
		ropeMat = Enum.Material.SmoothPlastic,
		altMat = Enum.Material.SmoothPlastic,
		bandMat = Enum.Material.Neon,
		glowCol = Color3.fromRGB(188, 78, 255),
	},
	[5] = {
		ropeMain = Color3.fromRGB(252, 204, 52),
		ropeAlt = Color3.fromRGB(224, 152, 28),
		bandCol = Color3.fromRGB(255, 238, 132),
		handleCol = Color3.fromRGB(218, 146, 26),
		handleMat = Enum.Material.Metal,
		ropeMat = Enum.Material.Metal,
		altMat = Enum.Material.SmoothPlastic,
		bandMat = Enum.Material.Neon,
		glowCol = Color3.fromRGB(255, 206, 48),
	},
	[6] = {
		ropeMain = Color3.fromRGB(238, 48, 32),
		ropeAlt = Color3.fromRGB(72, 24, 20),
		bandCol = Color3.fromRGB(255, 168, 36),
		handleCol = Color3.fromRGB(128, 64, 34),
		handleMat = Enum.Material.SmoothPlastic,
		ropeMat = Enum.Material.SmoothPlastic,
		altMat = Enum.Material.CrackedLava,
		bandMat = Enum.Material.Neon,
		glowCol = Color3.fromRGB(255, 62, 38),
	},
	[7] = {
		ropeMain = Color3.fromRGB(48, 36, 128),
		ropeAlt = Color3.fromRGB(98, 62, 245),
		bandCol = Color3.fromRGB(68, 206, 255),
		handleCol = Color3.fromRGB(38, 24, 96),
		handleMat = Enum.Material.SmoothPlastic,
		ropeMat = Enum.Material.SmoothPlastic,
		altMat = Enum.Material.Neon,
		bandMat = Enum.Material.Neon,
		glowCol = Color3.fromRGB(108, 72, 255),
	},
	[8] = {
		ropeMain = Color3.fromRGB(252, 248, 238),
		ropeAlt = Color3.fromRGB(255, 212, 68),
		bandCol = Color3.fromRGB(255, 234, 124),
		handleCol = Color3.fromRGB(244, 188, 38),
		handleMat = Enum.Material.Metal,
		ropeMat = Enum.Material.SmoothPlastic,
		altMat = Enum.Material.Neon,
		bandMat = Enum.Material.Neon,
		glowCol = Color3.fromRGB(255, 222, 86),
	},
	[9] = {
		ropeMain = Color3.fromRGB(42, 216, 255),
		ropeAlt = Color3.fromRGB(24, 128, 244),
		bandCol = Color3.fromRGB(158, 248, 255),
		handleCol = Color3.fromRGB(20, 108, 226),
		handleMat = Enum.Material.Neon,
		ropeMat = Enum.Material.Neon,
		altMat = Enum.Material.SmoothPlastic,
		bandMat = Enum.Material.Neon,
		glowCol = Color3.fromRGB(38, 234, 255),
	},
	[10] = {
		ropeMain = Color3.fromRGB(52, 24, 86),
		ropeAlt = Color3.fromRGB(148, 48, 244),
		bandCol = Color3.fromRGB(198, 86, 255),
		handleCol = Color3.fromRGB(32, 16, 56),
		handleMat = Enum.Material.SmoothPlastic,
		ropeMat = Enum.Material.SmoothPlastic,
		altMat = Enum.Material.Neon,
		bandMat = Enum.Material.Neon,
		glowCol = Color3.fromRGB(156, 48, 255),
	},
	[11] = {
		ropeMain = Color3.fromRGB(84, 24, 18),
		ropeAlt = Color3.fromRGB(255, 96, 22),
		bandCol = Color3.fromRGB(255, 206, 48),
		handleCol = Color3.fromRGB(64, 20, 16),
		handleMat = Enum.Material.CrackedLava,
		ropeMat = Enum.Material.CrackedLava,
		altMat = Enum.Material.Neon,
		bandMat = Enum.Material.Neon,
		glowCol = Color3.fromRGB(255, 96, 24),
	},
}

local function addBlock(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addPawEmblem(
	model: Model,
	sc: number,
	centerPos: Vector3,
	plateRadius: number,
	plateCol: Color3,
	plateMat: Enum.Material,
	rimCol: Color3,
	pawCol: Color3,
	pawMat: Enum.Material,
	octagonRim: boolean
)
	local d = plateRadius * 2 * sc
	addBlock(model, "EmblemBacking", Vector3.new(d, d, 0.28 * sc), CFrame.new(centerPos), plateCol, plateMat)
	if octagonRim then
		addBlock(model, "EmblemRim", Vector3.new(d * 1.06, d * 1.06, 0.18 * sc), CFrame.new(centerPos) * CFrame.Angles(0, 0, math.rad(45)), rimCol, Enum.Material.Neon)
	else
		addBlock(model, "EmblemRim", Vector3.new(d * 1.16, d * 1.16, 0.18 * sc), CFrame.new(centerPos), rimCol, Enum.Material.SmoothPlastic)
	end

	local zOff = 0.16 * sc
	local toeData = {
		{ x = -0.14, y = 0.11, s = 0.085 },
		{ x = -0.05, y = 0.17, s = 0.085 },
		{ x = 0.05, y = 0.17, s = 0.085 },
		{ x = 0.14, y = 0.11, s = 0.085 },
	}
	for sideIdx, zSign in ipairs({ -1, 1 }) do
		local faceZ = zOff * zSign
		addBlock(model, "PawPalm_" .. sideIdx, Vector3.new(0.24 * sc, 0.18 * sc, 0.07 * sc), CFrame.new(centerPos + Vector3.new(0, -0.06 * sc, faceZ)), pawCol, pawMat)
		for tIdx, toe in ipairs(toeData) do
			addBlock(
				model,
				string.format("PawToe_%d_%d", sideIdx, tIdx),
				Vector3.new(toe.s * sc, toe.s * 1.15 * sc, 0.07 * sc),
				CFrame.new(centerPos + Vector3.new(toe.x * sc, toe.y * sc, faceZ)),
				pawCol,
				pawMat
			)
		end
	end
end

local function attachTierParticles(anchorPart: BasePart, tier: number, sc: number, colPrimary: Color3, colSecondary: Color3)
	if tier < 7 then
		return
	end
	local em = Instance.new("ParticleEmitter")
	em.Name = "LassoTierAuraVFX"
	em.Color = ColorSequence.new(colPrimary, colSecondary)
	em.LightInfluence = 0
	em.LightEmission = 0.85
	em.LockedToPart = true
	em.SpreadAngle = Vector2.new(180, 180)
	em.Drag = 2.0
	em.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.2, 0.25),
		NumberSequenceKeypoint.new(0.75, 0.65),
		NumberSequenceKeypoint.new(1, 1.0),
	})

	if tier <= 9 then
		-- T7 Cosmic stars / T8 Divine gold sparkles / T9 Infinity cyan energy motes
		em.Texture = "rbxassetid://14032952906"
		em.Rate = 6 + (tier - 7) * 2
		em.Lifetime = NumberRange.new(0.55, 0.95)
		em.Speed = NumberRange.new(0.7 * sc, 1.8 * sc)
		em.RotSpeed = NumberRange.new(-90, 90)
		em.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.16 * sc),
			NumberSequenceKeypoint.new(0.45, 0.30 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
	elseif tier == 10 then
		-- T10 Singularity swirling dark-purple vortex wisps
		em.Texture = "rbxassetid://1360388830"
		em.Rate = 10
		em.Lifetime = NumberRange.new(0.5, 0.9)
		em.Speed = NumberRange.new(0.9 * sc, 2.1 * sc)
		em.RotSpeed = NumberRange.new(-160, 160)
		em.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24 * sc),
			NumberSequenceKeypoint.new(0.5, 0.42 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
	else
		-- T11 Primordial rising lava embers
		em.Texture = "rbxassetid://1360388830"
		em.Rate = 11
		em.Lifetime = NumberRange.new(0.45, 0.85)
		em.Speed = NumberRange.new(1.2 * sc, 2.8 * sc)
		em.Acceleration = Vector3.new(0, 3.2 * sc, 0)
		em.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22 * sc),
			NumberSequenceKeypoint.new(0.45, 0.38 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
	end

	em.Parent = anchorPart
end

local function resolveLassoSpec(lassoOrIdOrColor: any): (number, Color3, Color3)
	if typeof(lassoOrIdOrColor) == "table" then
		local t = math.clamp(math.round(tonumber(lassoOrIdOrColor.tier) or 1), 1, 11)
		local theme = TIER_THEMES[t] or TIER_THEMES[1]
		return t, lassoOrIdOrColor.beamColor or theme.glowCol, lassoOrIdOrColor.secondaryColor or theme.ropeAlt
	elseif type(lassoOrIdOrColor) == "string" then
		for _, def in ipairs(LassoConfig) do
			if def.id == lassoOrIdOrColor then
				local t = math.clamp(def.tier, 1, 11)
				local theme = TIER_THEMES[t] or TIER_THEMES[1]
				return t, def.beamColor, def.secondaryColor or theme.ropeAlt
			end
		end
	elseif typeof(lassoOrIdOrColor) == "Color3" then
		return 1, lassoOrIdOrColor, TIER_THEMES[1].ropeAlt
	end
	return 1, TIER_THEMES[1].glowCol, TIER_THEMES[1].ropeAlt
end

function VoxelLassoBuilder.Build(lassoOrIdOrColor: any, scaleFactor: number?, lowVFX: boolean?): Model
	local sc = scaleFactor or 1.0
	local tier, glowCol, secCol = resolveLassoSpec(lassoOrIdOrColor)
	local theme = TIER_THEMES[tier] or TIER_THEMES[1]
	local overrideT1 = (typeof(lassoOrIdOrColor) == "Color3")
	if not overrideT1 then
		local model = BlenderModels.Clone(tier, sc)
		if model then return model end
	end

	local ropeMain = if overrideT1 then (lassoOrIdOrColor :: Color3) else theme.ropeMain
	local ropeAlt = if overrideT1 then (lassoOrIdOrColor :: Color3):Lerp(Color3.new(0, 0, 0), 0.22) else theme.ropeAlt

	local m = Instance.new("Model")
	m.Name = "LassoVisual_T" .. tostring(tier)

	-- 1. Chunky Bottom Handle (PrimaryPart at origin)
	local handle = addBlock(m, "Handle", Vector3.new(0.38 * sc, 0.64 * sc, 0.38 * sc), CFrame.new(0, 0, 0), theme.handleCol, theme.handleMat)
	m.PrimaryPart = handle

	local collarMat = if tier == 1 then Enum.Material.SmoothPlastic else theme.bandMat
	addBlock(m, "HandleCollar", Vector3.new(0.46 * sc, 0.16 * sc, 0.46 * sc), CFrame.new(0, 0.25 * sc, 0), theme.bandCol, collarMat)

	if tier >= 8 then
		-- Crystal / Flame pointed pommel at bottom of grip (Divine, Infinity, Singularity, Primordial)
		local tipCol = if tier == 8 then glowCol elseif tier == 9 then Color3.fromRGB(48, 238, 255) elseif tier == 10 then Color3.fromRGB(162, 54, 255) else Color3.fromRGB(255, 118, 28)
		addBlock(m, "HandlePommelNeck", Vector3.new(0.42 * sc, 0.18 * sc, 0.42 * sc), CFrame.new(0, -0.34 * sc, 0), secCol, Enum.Material.SmoothPlastic)
		addBlock(
			m,
			"HandleCrystalTip",
			Vector3.new(0.30 * sc, 0.30 * sc, 0.30 * sc),
			CFrame.new(0, -0.52 * sc, 0) * CFrame.Angles(0, 0, math.rad(45)),
			tipCol,
			Enum.Material.Neon
		)
	else
		addBlock(m, "HandlePommel", Vector3.new(0.44 * sc, 0.16 * sc, 0.44 * sc), CFrame.new(0, -0.34 * sc, 0), ropeAlt, theme.altMat)
	end

	-- 2. Chunky Blocky Rope Loop (10 segments centered cleanly at Y = 1.18 * sc)
	local loopCenterY = 1.18 * sc
	local rx = 0.78 * sc
	local ry = 0.68 * sc
	local segCount = 10
	local segLen = 0.50 * sc
	local segThick = if tier >= 8 then 0.31 * sc else 0.29 * sc

	for i = 1, segCount do
		local th = -math.pi * 0.5 + (i - 0.5) * (math.pi * 2 / segCount)
		local pos = Vector3.new(rx * math.cos(th), loopCenterY + ry * math.sin(th), 0)
		local tx = -rx * math.sin(th)
		local ty = ry * math.cos(th)
		local rotZ = math.atan2(ty, tx)
		local useAlt = (i % 2 == 0)
		local segCol = if useAlt then ropeAlt else ropeMain
		local segMat = if useAlt then theme.altMat else theme.ropeMat
		addBlock(m, "LoopSeg_" .. i, Vector3.new(segLen, segThick, segThick), CFrame.new(pos) * CFrame.Angles(0, 0, rotZ), segCol, segMat)

		-- Contrasting blocky rope wrap bands
		if i == 2 or i == 6 or i == 9 then
			addBlock(
				m,
				"LoopBand_" .. i,
				Vector3.new(0.14 * sc, segThick * 1.14, segThick * 1.14),
				CFrame.new(pos) * CFrame.Angles(0, 0, rotZ),
				theme.bandCol,
				theme.bandMat
			)
		end
	end

	-- 3. Knot Hub + Tier-Specific Chunky Silhouettes (Distinct per tier 1-11)
	local knotPos = Vector3.new(0, 0.48 * sc, 0)
	if tier == 1 then
		addBlock(m, "RopeKnot", Vector3.new(0.50 * sc, 0.40 * sc, 0.44 * sc), CFrame.new(knotPos), ropeMain, theme.ropeMat)
	elseif tier == 2 then
		addBlock(m, "RopeKnot", Vector3.new(0.52 * sc, 0.42 * sc, 0.46 * sc), CFrame.new(knotPos), theme.bandCol, Enum.Material.SmoothPlastic)
		-- Leaf fins flanking loop
		addBlock(m, "LeafFinL", Vector3.new(0.36 * sc, 0.22 * sc, 0.14 * sc), CFrame.new(-0.92 * sc, 1.32 * sc, 0) * CFrame.Angles(0, 0, math.rad(28)), Color3.fromRGB(88, 242, 68), Enum.Material.Neon)
		addBlock(m, "LeafFinR", Vector3.new(0.36 * sc, 0.22 * sc, 0.14 * sc), CFrame.new(0.92 * sc, 1.04 * sc, 0) * CFrame.Angles(0, 0, math.rad(-26)), Color3.fromRGB(64, 214, 52), Enum.Material.SmoothPlastic)
	elseif tier == 3 then
		addBlock(m, "RopeKnot", Vector3.new(0.52 * sc, 0.42 * sc, 0.46 * sc), CFrame.new(knotPos), theme.bandCol, Enum.Material.Neon)
		-- Azure rune tabs
		addBlock(m, "AzureTabL", Vector3.new(0.30 * sc, 0.30 * sc, 0.18 * sc), CFrame.new(-0.90 * sc, 1.24 * sc, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(58, 214, 255), Enum.Material.Neon)
		addBlock(m, "AzureTabR", Vector3.new(0.30 * sc, 0.30 * sc, 0.18 * sc), CFrame.new(0.90 * sc, 1.24 * sc, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(58, 214, 255), Enum.Material.Neon)
	elseif tier == 4 then
		-- Gold-framed diamond amethyst crystal knot + twin upper crystal spikes
		addBlock(m, "CrystalFrame", Vector3.new(0.54 * sc, 0.54 * sc, 0.34 * sc), CFrame.new(knotPos) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 206, 58), Enum.Material.Metal)
		addBlock(m, "CrystalCore", Vector3.new(0.40 * sc, 0.40 * sc, 0.40 * sc), CFrame.new(knotPos) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(214, 86, 255), Enum.Material.Neon)
		addBlock(m, "CrystalSpikeL", Vector3.new(0.24 * sc, 0.44 * sc, 0.24 * sc), CFrame.new(-0.84 * sc, 1.62 * sc, 0) * CFrame.Angles(0, 0, math.rad(42)), Color3.fromRGB(204, 84, 255), Enum.Material.Neon)
		addBlock(m, "CrystalSpikeR", Vector3.new(0.24 * sc, 0.44 * sc, 0.24 * sc), CFrame.new(0.84 * sc, 1.62 * sc, 0) * CFrame.Angles(0, 0, math.rad(-42)), Color3.fromRGB(204, 84, 255), Enum.Material.Neon)
	elseif tier == 5 then
		-- Golden Paw Medallion + Crown Prongs
		addPawEmblem(m, sc, knotPos, 0.34, Color3.fromRGB(255, 208, 48), Enum.Material.Metal, Color3.fromRGB(218, 138, 18), Color3.fromRGB(255, 248, 214), Enum.Material.Neon, false)
		addBlock(m, "CrownCenter", Vector3.new(0.22 * sc, 0.34 * sc, 0.24 * sc), CFrame.new(0, 2.02 * sc, 0), Color3.fromRGB(255, 232, 92), Enum.Material.Neon)
		addBlock(m, "CrownSideL", Vector3.new(0.20 * sc, 0.28 * sc, 0.22 * sc), CFrame.new(-0.34 * sc, 1.94 * sc, 0) * CFrame.Angles(0, 0, math.rad(22)), Color3.fromRGB(255, 208, 48), Enum.Material.Metal)
		addBlock(m, "CrownSideR", Vector3.new(0.20 * sc, 0.28 * sc, 0.22 * sc), CFrame.new(0.34 * sc, 1.94 * sc, 0) * CFrame.Angles(0, 0, math.rad(-22)), Color3.fromRGB(255, 208, 48), Enum.Material.Metal)
	elseif tier == 6 then
		-- Mythic Flame Shield Paw + Swept Flame Fin Spikes (0 particles!)
		addPawEmblem(m, sc, knotPos, 0.35, Color3.fromRGB(224, 34, 28), Enum.Material.SmoothPlastic, Color3.fromRGB(255, 194, 42), Color3.new(1, 1, 1), Enum.Material.Neon, true)
		local fins = {
			{ pos = Vector3.new(-0.96 * sc, 0.92 * sc, 0), rot = 54, sz = Vector3.new(0.22, 0.50, 0.18), col = Color3.fromRGB(255, 86, 24) },
			{ pos = Vector3.new(0.96 * sc, 0.92 * sc, 0), rot = -54, sz = Vector3.new(0.22, 0.50, 0.18), col = Color3.fromRGB(255, 86, 24) },
			{ pos = Vector3.new(-0.88 * sc, 1.56 * sc, 0), rot = 34, sz = Vector3.new(0.20, 0.46, 0.16), col = Color3.fromRGB(255, 178, 36) },
			{ pos = Vector3.new(0.88 * sc, 1.56 * sc, 0), rot = -34, sz = Vector3.new(0.20, 0.46, 0.16), col = Color3.fromRGB(255, 178, 36) },
			{ pos = Vector3.new(0, 2.02 * sc, 0), rot = 0, sz = Vector3.new(0.26, 0.44, 0.18), col = Color3.fromRGB(255, 76, 28) },
		}
		for idx, f in ipairs(fins) do
			addBlock(m, "FlameFin_" .. idx, f.sz * sc, CFrame.new(f.pos) * CFrame.Angles(0, 0, math.rad(f.rot)), f.col, Enum.Material.Neon)
		end
	elseif tier == 7 then
		-- Cosmic Galaxy Paw Orb + Tilted Orbital Planetary Ring Arc
		addPawEmblem(m, sc, knotPos, 0.33, Color3.fromRGB(48, 32, 134), Enum.Material.SmoothPlastic, Color3.fromRGB(134, 86, 255), Color3.fromRGB(238, 244, 255), Enum.Material.Neon, true)
		for oIdx = -2, 2 do
			local frac = oIdx / 2
			local ox = frac * 1.18 * sc
			local oy = (loopCenterY + frac * 0.42 * sc)
			local oz = (if math.abs(oIdx) <= 1 then 0.26 else -0.14) * sc
			addBlock(
				m,
				"OrbitRing_" .. (oIdx + 3),
				Vector3.new(0.52 * sc, 0.12 * sc, 0.14 * sc),
				CFrame.new(ox, oy, oz) * CFrame.Angles(0, math.rad(-frac * 14), math.rad(20)),
				if oIdx % 2 == 0 then Color3.fromRGB(84, 218, 255) else Color3.fromRGB(168, 96, 255),
				Enum.Material.Neon
			)
		end
	elseif tier == 8 then
		-- Divine Radiant Sun Paw + Chunky 3-Feather Sweeping Golden/White Angel Wings
		addPawEmblem(m, sc, knotPos, 0.35, Color3.fromRGB(255, 216, 68), Enum.Material.Metal, Color3.fromRGB(255, 248, 178), Color3.fromRGB(255, 255, 244), Enum.Material.Neon, true)
		for _, side in ipairs({ -1, 1 }) do
			local tag = if side < 0 then "L" else "R"
			addBlock(m, "WingMount_" .. tag, Vector3.new(0.32 * sc, 0.28 * sc, 0.22 * sc), CFrame.new(0.56 * side * sc, 0.72 * sc, 0) * CFrame.Angles(0, 0, math.rad(-22 * side)), Color3.fromRGB(255, 214, 58), Enum.Material.Neon)
			addBlock(m, "WingFeather1_" .. tag, Vector3.new(0.68 * sc, 0.24 * sc, 0.16 * sc), CFrame.new(1.06 * side * sc, 1.38 * sc, 0) * CFrame.Angles(0, 0, math.rad(42 * side)), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
			addBlock(m, "WingFeather2_" .. tag, Vector3.new(0.64 * sc, 0.22 * sc, 0.16 * sc), CFrame.new(1.02 * side * sc, 1.10 * sc, 0) * CFrame.Angles(0, 0, math.rad(24 * side)), Color3.fromRGB(255, 252, 238), Enum.Material.SmoothPlastic)
			addBlock(m, "WingFeather3_" .. tag, Vector3.new(0.54 * sc, 0.20 * sc, 0.16 * sc), CFrame.new(0.92 * side * sc, 0.84 * sc, 0) * CFrame.Angles(0, 0, math.rad(8 * side)), Color3.fromRGB(255, 224, 96), Enum.Material.Neon)
		end
	elseif tier == 9 then
		-- Infinity Cyan Crystal Diamond Emblem + Jagged Energy Shards
		addBlock(m, "DiamondOuter", Vector3.new(0.58 * sc, 0.76 * sc, 0.34 * sc), CFrame.new(knotPos) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(20, 118, 244), Enum.Material.SmoothPlastic)
		addBlock(m, "DiamondCore", Vector3.new(0.42 * sc, 0.56 * sc, 0.42 * sc), CFrame.new(knotPos) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(118, 248, 255), Enum.Material.Neon)
		local shards = {
			{ pos = Vector3.new(0.96 * sc, 1.56 * sc, 0), rot = -32, sz = Vector3.new(0.24, 0.52, 0.20), col = Color3.fromRGB(112, 246, 255) },
			{ pos = Vector3.new(-0.98 * sc, 1.24 * sc, 0), rot = 42, sz = Vector3.new(0.22, 0.46, 0.20), col = Color3.fromRGB(38, 214, 255) },
			{ pos = Vector3.new(0.98 * sc, 0.94 * sc, 0), rot = -56, sz = Vector3.new(0.20, 0.42, 0.18), col = Color3.fromRGB(58, 178, 255) },
			{ pos = Vector3.new(-0.42 * sc, 1.98 * sc, 0), rot = 18, sz = Vector3.new(0.22, 0.40, 0.18), col = Color3.fromRGB(132, 248, 255) },
		}
		for idx, s in ipairs(shards) do
			addBlock(m, "EnergyShard_" .. idx, s.sz * sc, CFrame.new(s.pos) * CFrame.Angles(0, 0, math.rad(s.rot)), s.col, Enum.Material.Neon)
		end
	elseif tier == 10 then
		-- Singularity Concentric Dark Purple Vortex Eye + Twin Curved Void Crescents
		addBlock(m, "VortexRim", Vector3.new(0.70 * sc, 0.70 * sc, 0.28 * sc), CFrame.new(knotPos), Color3.fromRGB(32, 14, 58), Enum.Material.SmoothPlastic)
		addBlock(m, "VortexSwirl", Vector3.new(0.50 * sc, 0.50 * sc, 0.34 * sc), CFrame.new(knotPos) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(152, 48, 248), Enum.Material.Neon)
		addBlock(m, "VortexCore", Vector3.new(0.24 * sc, 0.24 * sc, 0.40 * sc), CFrame.new(knotPos), Color3.fromRGB(224, 152, 255), Enum.Material.Neon)
		for _, side in ipairs({ -1, 1 }) do
			local tag = if side < 0 then "L" else "R"
			addBlock(m, "VoidHornLow_" .. tag, Vector3.new(0.22 * sc, 0.48 * sc, 0.20 * sc), CFrame.new(0.96 * side * sc, 0.88 * sc, 0) * CFrame.Angles(0, 0, math.rad(-42 * side)), Color3.fromRGB(118, 36, 206), Enum.Material.Neon)
			addBlock(m, "VoidHornMid_" .. tag, Vector3.new(0.22 * sc, 0.52 * sc, 0.20 * sc), CFrame.new(1.08 * side * sc, 1.32 * sc, 0) * CFrame.Angles(0, 0, math.rad(14 * side)), Color3.fromRGB(58, 22, 98), Enum.Material.SmoothPlastic)
			addBlock(m, "VoidHornTop_" .. tag, Vector3.new(0.18 * sc, 0.46 * sc, 0.18 * sc), CFrame.new(0.86 * side * sc, 1.78 * sc, 0) * CFrame.Angles(0, 0, math.rad(48 * side)), Color3.fromRGB(178, 72, 255), Enum.Material.Neon)
		end
	elseif tier == 11 then
		-- Primordial Ancient Lava Crest Paw + Volcanic Jagged Magma Horns
		addPawEmblem(m, sc, knotPos, 0.36, Color3.fromRGB(92, 24, 14), Enum.Material.CrackedLava, Color3.fromRGB(255, 118, 24), Color3.fromRGB(255, 204, 48), Enum.Material.Neon, true)
		local spikes = {
			{ pos = Vector3.new(-0.98 * sc, 0.96 * sc, 0), rot = 48, sz = Vector3.new(0.24, 0.54, 0.22), col = Color3.fromRGB(255, 96, 22), mat = Enum.Material.Neon },
			{ pos = Vector3.new(0.98 * sc, 0.96 * sc, 0), rot = -48, sz = Vector3.new(0.24, 0.54, 0.22), col = Color3.fromRGB(255, 96, 22), mat = Enum.Material.Neon },
			{ pos = Vector3.new(-0.88 * sc, 1.62 * sc, 0), rot = 28, sz = Vector3.new(0.26, 0.50, 0.24), col = Color3.fromRGB(72, 20, 14), mat = Enum.Material.CrackedLava },
			{ pos = Vector3.new(0.88 * sc, 1.62 * sc, 0), rot = -28, sz = Vector3.new(0.26, 0.50, 0.24), col = Color3.fromRGB(72, 20, 14), mat = Enum.Material.CrackedLava },
			{ pos = Vector3.new(-0.28 * sc, 2.02 * sc, 0), rot = 16, sz = Vector3.new(0.24, 0.46, 0.22), col = Color3.fromRGB(255, 178, 34), mat = Enum.Material.Neon },
			{ pos = Vector3.new(0.28 * sc, 2.02 * sc, 0), rot = -16, sz = Vector3.new(0.24, 0.46, 0.22), col = Color3.fromRGB(255, 178, 34), mat = Enum.Material.Neon },
		}
		for idx, sp in ipairs(spikes) do
			addBlock(m, "PrimordialHorn_" .. idx, sp.sz * sc, CFrame.new(sp.pos) * CFrame.Angles(0, 0, math.rad(sp.rot)), sp.col, sp.mat)
		end
	end

	-- 4. Particle Effects ONLY on Tiers 7-11 (disabled when lowVFX == true)
	if tier >= 7 and not lowVFX then
		local vfxAnchor = addBlock(m, "LoopVfxAnchor", Vector3.new(0.1 * sc, 0.1 * sc, 0.1 * sc), CFrame.new(0, loopCenterY, 0), glowCol, Enum.Material.SmoothPlastic, 1)
		attachTierParticles(vfxAnchor, tier, sc, glowCol, secCol)
	end

	return m
end

return VoxelLassoBuilder
