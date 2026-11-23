--!strict
-- BlockyMapBiomeGenerator.luau
-- Full Voxel Environment Generator for all 5 Stylized Biomes (PineWoods, MangroveSwamp, SavannaCamp, AlpinePeaks, VolcanicJungle)
-- Features stepped voxel strata terraces, variegated mosaic ground & paths, waterfalls/lavafalls,
-- flanking floating sky islands, foreground/midground/background composition, and warm reference lighting.
-- STRICT RULE: Main pathways, floors, terrace bases, bridges, CrateSpawns, PoacherPatrol & EndOfWorldWall stay intact & unobstructed.
-- All decorative assets strictly enforce CanCollide = false, CanQuery = false, CanTouch = false.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local DefaultBuilder = require(ReplicatedStorage.Modules.ClassicStudBiomeBuilder)
local JungleBiomeAssetBuilder = require(ReplicatedStorage.Modules.JungleBiomeAssetBuilder)
local MudBiomeAssetBuilder = require(ReplicatedStorage.Modules.MudBiomeAssetBuilder)
local DesertBiomeAssetBuilder = require(ReplicatedStorage.Modules.DesertBiomeAssetBuilder)
local WinterBiomeAssetBuilder = require(ReplicatedStorage.Modules.WinterBiomeAssetBuilder)
local LavaBiomeAssetBuilder = require(ReplicatedStorage.Modules.LavaBiomeAssetBuilder)

local BlockyMapBiomeGenerator = {}

type TerraceSeg = {
	zCenter: number,
	t1X: number,
	t1Y: number,
	t2X: number,
	t2Y: number,
	t3X: number,
	t3Y: number,
}

local function makeBlock(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	materialVariant: string?,
	studded: boolean?,
	canCollide: boolean?,
	canQuery: boolean?,
	canTouch: boolean?,
	castShadow: boolean?,
	transparency: number?,
	parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cframe
	p.Color = props.color
	local mat = props.material or Enum.Material.Plastic
	p.Material = mat
	if props.materialVariant and props.materialVariant ~= "" then
		p.MaterialVariant = props.materialVariant
	elseif props.studded ~= false and mat == Enum.Material.Plastic then
		p.MaterialVariant = "Studs"
	end
	p.TopSurface = if props.studded ~= false then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else true
	p.CanQuery = if props.canQuery ~= nil then props.canQuery else true
	p.CanTouch = if props.canTouch ~= nil then props.canTouch else true
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else false
	p.Transparency = props.transparency or 0
	p.Parent = props.parent
	return p
end

local function placeDecorModel(model: Model, parent: Instance): Model
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Anchored = true
		end
	end
	model.Parent = parent
	return model
end

local function addBiomeDividerLine(zPos: number, biome: any, parent: Instance)
	makeBlock({
		name = "BiomeDivider_" .. biome.id,
		size = Vector3.new(188, 0.25, 2.2),
		cframe = CFrame.new(0, 0.24, zPos),
		color = biome.accentColor,
		material = Enum.Material.SmoothPlastic,
		studded = false,
		canCollide = false,
		canQuery = false,
		canTouch = false,
		parent = parent,
	})
end

local function addSurfaceParticles(part: BasePart, rate: number, colA: Color3, colB: Color3, sizeSeq: NumberSequence, dir: Enum.NormalId, lightEmit: number, speed: NumberRange, life: NumberRange)
	local em = Instance.new("ParticleEmitter")
	em.Name = "EnvParticle"
	em.Color = ColorSequence.new(colA, colB)
	em.Rate = rate
	em.Size = sizeSeq
	em.EmissionDirection = dir
	em.LightEmission = lightEmit
	em.Speed = speed
	em.Lifetime = life
	em.SpreadAngle = Vector2.new(45, 45)
	em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	em.Parent = part
end

-- ============================================================================
-- DYNAMIC SCALE VARIATION HELPERS
-- ============================================================================

local function randTreeScale(rng: Random): number
	local r = rng:NextNumber()
	if r < 0.26 then
		return rng:NextNumber(0.68, 0.85)
	elseif r < 0.74 then
		return rng:NextNumber(0.95, 1.25)
	else
		return rng:NextNumber(1.38, 1.78)
	end
end

local function randFloraScale(rng: Random): number
	local r = rng:NextNumber()
	if r < 0.34 then
		return rng:NextNumber(0.68, 0.88)
	elseif r < 0.80 then
		return rng:NextNumber(0.95, 1.22)
	else
		return rng:NextNumber(1.32, 1.65)
	end
end

local function randRockScale(rng: Random): number
	local r = rng:NextNumber()
	if r < 0.32 then
		return rng:NextNumber(0.65, 0.86)
	elseif r < 0.76 then
		return rng:NextNumber(0.95, 1.25)
	else
		return rng:NextNumber(1.38, 1.82)
	end
end

-- ============================================================================
-- STEPPED VOXEL TERRACES, WATERFALLS & VARIEGATED MOSAIC FLOOR
-- ============================================================================

local TERRACE_PALETTES = {
	PineWoods = {
		strataA = Color3.fromRGB(132, 86, 54),
		strataB = Color3.fromRGB(108, 70, 42),
		cap = Color3.fromRGB(86, 168, 68),
		capAlt = Color3.fromRGB(108, 188, 74),
		trailShades = { Color3.fromRGB(64, 134, 52), Color3.fromRGB(74, 148, 58), Color3.fromRGB(54, 118, 46) },
		floorShades = { Color3.fromRGB(98, 174, 72), Color3.fromRGB(78, 146, 62), Color3.fromRGB(116, 190, 78) },
		fallKind = "Water",
	},
	MangroveSwamp = {
		strataA = Color3.fromRGB(88, 66, 46),
		strataB = Color3.fromRGB(68, 52, 36),
		cap = Color3.fromRGB(88, 132, 62),
		capAlt = Color3.fromRGB(74, 108, 52),
		trailShades = { Color3.fromRGB(108, 78, 52), Color3.fromRGB(92, 66, 44), Color3.fromRGB(118, 114, 104) },
		floorShades = { Color3.fromRGB(82, 108, 56), Color3.fromRGB(94, 72, 48), Color3.fromRGB(68, 118, 64) },
		fallKind = "Water",
	},
	SavannaCamp = {
		strataA = Color3.fromRGB(224, 164, 88),
		strataB = Color3.fromRGB(186, 108, 54),
		cap = Color3.fromRGB(238, 198, 108),
		capAlt = Color3.fromRGB(224, 178, 92),
		trailShades = { Color3.fromRGB(224, 174, 84), Color3.fromRGB(236, 188, 96), Color3.fromRGB(204, 148, 72) },
		floorShades = { Color3.fromRGB(234, 192, 102), Color3.fromRGB(214, 164, 82), Color3.fromRGB(242, 206, 118) },
		fallKind = "Water",
	},
	AlpinePeaks = {
		strataA = Color3.fromRGB(122, 186, 232),
		strataB = Color3.fromRGB(94, 152, 204),
		cap = Color3.fromRGB(238, 246, 255),
		capAlt = Color3.fromRGB(198, 230, 250),
		trailShades = { Color3.fromRGB(112, 184, 240), Color3.fromRGB(142, 204, 248), Color3.fromRGB(182, 224, 252) },
		floorShades = { Color3.fromRGB(232, 244, 255), Color3.fromRGB(192, 226, 248), Color3.fromRGB(244, 250, 255) },
		fallKind = "Water",
	},
	VolcanicJungle = {
		strataA = Color3.fromRGB(54, 44, 58),
		strataB = Color3.fromRGB(38, 30, 42),
		cap = Color3.fromRGB(68, 54, 72),
		capAlt = Color3.fromRGB(48, 38, 52),
		trailShades = { Color3.fromRGB(72, 62, 74), Color3.fromRGB(58, 50, 62), Color3.fromRGB(84, 72, 86) },
		floorShades = { Color3.fromRGB(52, 42, 54), Color3.fromRGB(68, 54, 68), Color3.fromRGB(42, 34, 46) },
		fallKind = "Lava",
	},
}

local function buildTerracesAndMosaic(biome: any, terrainGroup: Folder, propsFolder: Folder, rng: Random): { [number]: { TerraceSeg } }
	local pal = TERRACE_PALETTES[biome.id] or TERRACE_PALETTES.PineWoods
	local lenZ = biome.zEnd - biome.zStart
	local centerZ = (biome.zStart + biome.zEnd) * 0.5

	local lenScale = math.clamp(lenZ / 450, 1.0, 2.0)
	local trailStep = math.round(12 * lenScale)
	local floorStep = math.round(18 * lenScale)

	-- Central Road Mosaic Tiles (subtle color checkerboard along ExpeditionTrail, non-colliding thin veneer at Y = 0.43)
	for z = biome.zStart + trailStep * 0.5, biome.zEnd - trailStep * 0.5, trailStep do
		for rowXIdx, tx in ipairs({ -12.5, -4.2, 4.2, 12.5 }) do
			if rng:NextNumber() < 0.72 then
				local col = pal.trailShades[rng:NextInteger(1, #pal.trailShades)]
				makeBlock({
					name = "TrailMosaicTile",
					size = Vector3.new(7.8, 0.06, trailStep - 0.6),
					cframe = CFrame.new(tx, 0.43, z),
					color = col,
					studded = true,
					canCollide = false,
					canQuery = false,
					canTouch = false,
					parent = terrainGroup,
				})
			end
		end
	end

	-- Flanking Floor Mosaic Tiles & Subtle Glow/Water Accents
	for z = biome.zStart + floorStep * 0.5, biome.zEnd - floorStep * 0.5, floorStep do
		for _, cx in ipairs({ -44, -27, 27, 44 }) do
			local col = pal.floorShades[rng:NextInteger(1, #pal.floorShades)]
			makeBlock({
				name = "FloorMosaicTile",
				size = Vector3.new(15.5, 0.14, floorStep - 1.5),
				cframe = CFrame.new(cx, 0.06, z),
				color = col,
				studded = true,
				canCollide = false,
				canQuery = false,
				canTouch = false,
				parent = terrainGroup,
			})
		end
	end

	-- Biome-specific flanking floor surface features (lagoons, lava veins, ice sheets, moss pools)
	if biome.id == "PineWoods" then
		for z = biome.zStart + 60, biome.zEnd - 60, 110 do
			local side = if math.floor(z) % 2 == 0 then 1 else -1
			makeBlock({
				name = "ForestMossClearing",
				size = Vector3.new(24, 0.24, 22),
				cframe = CFrame.new(side * 38, 0.14, z),
				color = Color3.fromRGB(118, 206, 78),
				studded = true,
				canCollide = false,
				canQuery = false,
				canTouch = false,
				parent = terrainGroup,
			})
		end
	elseif biome.id == "MangroveSwamp" then
		for z = biome.zStart + 42, biome.zEnd - 42, 74 do
			local side = if (math.floor(z / 74) % 2 == 0) then 1 else -1
			local poolX = side * 38
			makeBlock({
				name = "SwampMudRim",
				size = Vector3.new(32, 0.32, 42),
				cframe = CFrame.new(poolX, 0.14, z),
				color = Color3.fromRGB(68, 52, 34),
				studded = true,
				parent = terrainGroup,
			})
			makeBlock({
				name = "SwampLagoonWater",
				size = Vector3.new(26, 0.36, 34),
				cframe = CFrame.new(poolX, 0.19, z),
				color = Color3.fromRGB(54, 152, 126),
				material = Enum.Material.Glass,
				studded = false,
				transparency = 0.25,
				canCollide = false,
				canQuery = false,
				canTouch = false,
				parent = terrainGroup,
			})
			makeBlock({
				name = "SwampStepStone",
				size = Vector3.new(7, 0.55, 7),
				cframe = CFrame.new(poolX - side * 5, 0.28, z + 4) * CFrame.Angles(0, 0.25, 0),
				color = Color3.fromRGB(92, 148, 68),
				studded = true,
				parent = terrainGroup,
			})
		end
	elseif biome.id == "SavannaCamp" then
		for z = biome.zStart + 70, biome.zEnd - 70, 140 do
			local oasisX = if (math.floor(z) % 280 < 140) then -38 else 38
			makeBlock({
				name = "OasisSandRim",
				size = Vector3.new(28, 0.32, 30),
				cframe = CFrame.new(oasisX, 0.16, z),
				color = Color3.fromRGB(238, 198, 112),
				studded = true,
				parent = terrainGroup,
			})
			makeBlock({
				name = "OasisWaterPoolSurface",
				size = Vector3.new(20, 0.38, 22),
				cframe = CFrame.new(oasisX, 0.22, z),
				color = Color3.fromRGB(52, 198, 228),
				material = Enum.Material.Glass,
				studded = false,
				transparency = 0.22,
				canCollide = false,
				canQuery = false,
				canTouch = false,
				parent = terrainGroup,
			})
		end
	elseif biome.id == "AlpinePeaks" then
		for z = biome.zStart + 48, biome.zEnd - 48, 86 do
			local side = if (math.floor(z / 86) % 2 == 0) then 1 else -1
			makeBlock({
				name = "GlacierIcePool",
				size = Vector3.new(26, 0.36, 36),
				cframe = CFrame.new(side * 38, 0.18, z),
				color = Color3.fromRGB(98, 204, 250),
				material = Enum.Material.Ice,
				studded = false,
				canCollide = false,
				canQuery = false,
				canTouch = false,
				parent = terrainGroup,
			})
		end
	elseif biome.id == "VolcanicJungle" then
		-- Magma road edge glow cracks (very low profile, walkable floor underneath)
		for _, curbEdgeX in ipairs({ -18.8, 18.8 }) do
			makeBlock({
				name = "RoadsideLavaGlow",
				size = Vector3.new(2.2, 0.16, lenZ - 12),
				cframe = CFrame.new(curbEdgeX, 0.12, centerZ),
				color = Color3.fromRGB(255, 112, 24),
				material = Enum.Material.Neon,
				studded = false,
				canCollide = false,
				canQuery = false,
				canTouch = false,
				parent = terrainGroup,
			})
		end
		-- Flanking molten lava pools & safe basalt stepping paths
		for z = biome.zStart + 50, biome.zEnd - 50, 82 do
			for _, side in ipairs({ -1, 1 }) do
				makeBlock({
					name = "FlankLavaChannel",
					size = Vector3.new(24, 0.16, 48),
					cframe = CFrame.new(side * 36, 0.10, z),
					color = Color3.fromRGB(255, 96, 22),
					material = Enum.Material.Neon,
					studded = false,
					canCollide = false,
					canQuery = false,
					canTouch = false,
					parent = terrainGroup,
				})
				makeBlock({
					name = "BasaltSteppingSlab",
					size = Vector3.new(12, 0.65, 14),
					cframe = CFrame.new(side * 36, 0.30, z + 6),
					color = Color3.fromRGB(54, 44, 58),
					studded = true,
					parent = terrainGroup,
				})
			end
		end
	end

	-- 3-Tier Stepped Voxel Terraces flanking both sides (Replaces flat 24-stud CliffWall!)
	local segMap: { [number]: { TerraceSeg } } = { [-1] = {}, [1] = {} }
	local segLen = math.round(26 * math.clamp(lenZ / 420, 1.0, 1.9))
	local segCount = math.max(8, math.floor(lenZ / segLen))
	local actualSegLen = lenZ / segCount

	for _, sideSign in ipairs({ -1, 1 }) do
		for i = 1, segCount do
			local zC = biome.zStart + (i - 0.5) * actualSegLen
			local t1H = rng:NextNumber(3.6, 5.0)
			local t2H = rng:NextNumber(8.2, 10.6)
			local t3H = rng:NextNumber(13.6, 17.4)

			local t1InX = sideSign * (52 + rng:NextNumber(-3, 3))
			local t2InX = sideSign * (68 + rng:NextNumber(-3, 3))
			local t3InX = sideSign * (88 + rng:NextNumber(-3, 3))

			local t1W = 24
			local t2W = 26
			local t3W = 36

			local t1CenterX = t1InX + sideSign * (t1W * 0.5)
			local t2CenterX = t2InX + sideSign * (t2W * 0.5)
			local t3CenterX = t3InX + sideSign * (t3W * 0.5)

			-- Tier 1
			makeBlock({
				name = "Terrace1_Strata",
				size = Vector3.new(t1W, t1H - 0.9, actualSegLen + 0.6),
				cframe = CFrame.new(t1CenterX, (t1H - 0.9) * 0.5, zC),
				color = pal.strataA,
				canQuery = false,
				parent = terrainGroup,
			})
			makeBlock({
				name = "Terrace1_Cap",
				size = Vector3.new(t1W + 1.2, 0.9, actualSegLen + 0.8),
				cframe = CFrame.new(t1CenterX - sideSign * 0.3, t1H - 0.45, zC),
				color = if i % 2 == 0 then pal.cap else pal.capAlt,
				parent = terrainGroup,
			})

			-- Tier 2
			makeBlock({
				name = "Terrace2_Strata",
				size = Vector3.new(t2W, t2H - 1.0, actualSegLen + 0.6),
				cframe = CFrame.new(t2CenterX, (t2H - 1.0) * 0.5, zC),
				color = pal.strataB,
				canQuery = false,
				parent = terrainGroup,
			})
			makeBlock({
				name = "Terrace2_Cap",
				size = Vector3.new(t2W + 1.2, 1.0, actualSegLen + 0.8),
				cframe = CFrame.new(t2CenterX - sideSign * 0.3, t2H - 0.5, zC),
				color = if i % 2 == 1 then pal.cap else pal.capAlt,
				parent = terrainGroup,
			})

			-- Tier 3 Outer Horizon Ridge (keeps sky open above Y ~ 16 so floating islands shine!)
			makeBlock({
				name = "Terrace3_Strata",
				size = Vector3.new(t3W, t3H - 1.2, actualSegLen + 0.6),
				cframe = CFrame.new(t3CenterX, (t3H - 1.2) * 0.5, zC),
				color = if i % 2 == 0 then pal.strataA else pal.strataB,
				canQuery = false,
				parent = terrainGroup,
			})
			makeBlock({
				name = "Terrace3_Cap",
				size = Vector3.new(t3W + 1.4, 1.2, actualSegLen + 0.8),
				cframe = CFrame.new(t3CenterX - sideSign * 0.4, t3H - 0.6, zC),
				color = pal.cap,
				canQuery = false,
				parent = terrainGroup,
			})

			table.insert(segMap[sideSign], {
				zCenter = zC,
				t1X = t1InX + sideSign * 8,
				t1Y = t1H,
				t2X = t2InX + sideSign * 10,
				t2Y = t2H,
				t3X = t3InX + sideSign * 12,
				t3Y = t3H,
			})
		end

		-- Add 1 dramatic Terrace Cascade Waterfall / Lavafall per side flowing down the steps!
		local fallIdx = if sideSign == -1 then math.max(2, math.floor(segCount * 0.35)) else math.max(3, math.floor(segCount * 0.72))
		local fSeg = segMap[sideSign][fallIdx]
		if fSeg then
			local startX = fSeg.t3X - sideSign * 10
			local endX = fSeg.t1X - sideSign * 10
			local midX = (startX + endX) * 0.5
			if pal.fallKind == "Lava" then
				local fall = makeBlock({
					name = "TerraceLavaCascade",
					size = Vector3.new(math.abs(startX - endX) + 4, fSeg.t3Y + 0.5, 7.5),
					cframe = CFrame.new(midX, fSeg.t3Y * 0.5, fSeg.zCenter),
					color = Color3.fromRGB(255, 108, 24),
					material = Enum.Material.Neon,
					studded = false,
					canCollide = false,
					canQuery = false,
					canTouch = false,
					parent = propsFolder,
				})
				addSurfaceParticles(fall, 5, Color3.fromRGB(255, 210, 64), Color3.fromRGB(255, 74, 22), NumberSequence.new(0.3, 0.05), Enum.NormalId.Top, 0.8, NumberRange.new(2, 4), NumberRange.new(1, 2))
			else
				local fall = makeBlock({
					name = "TerraceWaterfall",
					size = Vector3.new(3.2, fSeg.t3Y + 0.5, 7.5),
					cframe = CFrame.new(midX, fSeg.t3Y * 0.5, fSeg.zCenter),
					color = Color3.fromRGB(74, 206, 250),
					material = Enum.Material.Glass,
					studded = false,
					transparency = 0.22,
					canCollide = false,
					canQuery = false,
					canTouch = false,
					parent = propsFolder,
				})
				makeBlock({
					name = "WaterfallSplashFoam",
					size = Vector3.new(8.5, 0.75, 10.5),
					cframe = CFrame.new(endX - sideSign * 4, 0.42, fSeg.zCenter),
					color = Color3.fromRGB(238, 250, 255),
					canCollide = false,
					canQuery = false,
					canTouch = false,
					parent = propsFolder,
				})
				addSurfaceParticles(fall, 6, Color3.fromRGB(220, 248, 255), Color3.fromRGB(255, 255, 255), NumberSequence.new(0.8, 2.0), Enum.NormalId.Top, 0.2, NumberRange.new(1.5, 3.5), NumberRange.new(1, 1.8))
			end
		end
	end

	return segMap
end

-- ============================================================================
-- BIOME-SPECIFIC DENSE FOREGROUND / MIDGROUND / TERRACE COMPOSITION
-- ============================================================================

local function collectPineWoodsCrates(biomeModel: Instance?, biome: any, fallbackRng: Random?): { Vector3 }
	local coords: { Vector3 } = {}
	if biomeModel then
		local cs = biomeModel:FindFirstChild("CrateSpawns")
		if cs then
			for _, ch in ipairs(cs:GetChildren()) do
				if ch:IsA("BasePart") then
					table.insert(coords, ch.Position)
				end
			end
		end
	end
	if #coords == 0 then
		-- Exact deterministic coordinates generated for PineWoods CrateSpawns
		local lenZ = biome.zEnd - biome.zStart
		local detRng = fallbackRng or Random.new(42069)
		table.insert(coords, Vector3.new(10, 0.25, 174))
		for s = 1, 11 do
			local side = if s % 2 == 0 then 1 else -1
			local sx = side * detRng:NextNumber(20, 46)
			local sz = biome.zStart + 30 + ((s - 1) / 10) * (lenZ - 65)
			table.insert(coords, Vector3.new(sx, 0.2, sz))
		end
	end
	return coords
end

local function populatePineWoodsDecor(
	propsFolder: Folder,
	biome: any,
	segMap: { [number]: { TerraceSeg } },
	builder: any,
	rng: Random,
	crateCoordsOverride: { Vector3 }?,
	assetBuilderOverride: any?
)
	local jbab = assetBuilderOverride or JungleBiomeAssetBuilder
	jbab.EnsureLibrary()

	local lenZ = biome.zEnd - biome.zStart
	local crateCoords = crateCoordsOverride or collectPineWoodsCrates(propsFolder.Parent, biome)

	-- Horizon Archway framing biome entry
	placeDecorModel(builder.BuildBiomeHorizonArchway(CFrame.new(0, 0.25, biome.zStart + 10), 1.0, propsFolder, "PineWoods"), propsFolder)

	local function isNearCrate(x: number, z: number, minDist: number): boolean
		local minSq = minDist * minDist
		for _, c in ipairs(crateCoords) do
			local dx = x - c.X
			local dz = z - c.Z
			if dx * dx + dz * dz < minSq then
				return true
			end
		end
		return false
	end

	local heroSpots: { Vector3 } = {}
	local function isNearHero(x: number, z: number, minDist: number): boolean
		local minSq = minDist * minDist
		for _, h in ipairs(heroSpots) do
			local dx = x - h.X
			local dz = z - h.Z
			if dx * dx + dz * dz < minSq then
				return true
			end
		end
		return false
	end

	local function findSafeGroundX(prefX: number, z: number, sideSign: number, minCrateDist: number): number?
		for _, shift in ipairs({ 0, -4 * sideSign, 4 * sideSign, -8 * sideSign, 8 * sideSign }) do
			local candX = math.clamp(math.abs(prefX + shift), 22, 47) * sideSign
			if not isNearCrate(candX, z, minCrateDist) and not isNearHero(candX, z, 9.5) then
				return candX
			end
		end
		return nil
	end

	local function spawnAsset(category: string, assetName: string, cframe: CFrame, scale: number?): Model
		return jbab.SpawnFromLibrary(category, assetName, cframe, scale, propsFolder)
	end

	local giantTreeNames = {
		"GiantJungleTree_CanopyArch",
		"GiantJungleTree_TwinFork",
		"GiantJungleTree_AncientBanyan",
		"GiantJungleTree_LayeredPine",
		"GiantJungleTree_OverhangLimb",
	}
	local smallTreeNames = {
		"SmallJungleTree_Broadleaf",
		"SmallJungleTree_TropicalPalm",
		"SmallJungleTree_SplitUmbrella",
		"SmallJungleTree_SteppedCanopy",
		"SmallJungleTree_SpruceSapling",
	}
	local bushNames = {
		"Bush_DenseBlocky",
		"Bush_UprightBerry",
		"Bush_PinkBlossom",
		"Bush_RedBlossom",
		"Bush_PurpleBlossom",
		"Bush_WideLowThicket",
	}
	local plantNames = {
		"Plant_TallGrassTuft",
		"Plant_BroadBananaLeaf",
		"Plant_LushJungleFern",
		"Plant_SpireSapling",
		"Plant_TropicalReeds",
		"Plant_SpreadingLowFern",
		"Plant_BroadMonstera",
		"Plant_MossyCloverPatch",
	}
	local flowerNames = {
		"Flower_BlueVioletStalks",
		"Flower_RedOrangeCluster",
		"Flower_PurpleLavenderDuo",
		"Flower_SunnyWildflowerMix",
		"Flower_TropicalOrchidPatch",
	}
	local rockNames = {
		"Rock_TallMossyBoulder",
		"Rock_MediumMossyMound",
		"Rock_LowFlatMossStone",
		"Rock_LayeredMonolith",
		"Rock_CobbleScatterCluster",
		"Rock_SteppedCliffOutcrop",
	}
	local mushroomNames = {
		"Mushroom_RedSpottedTrio",
		"Mushroom_GiantRedToadstool",
		"Mushroom_BrownShelfCluster",
		"Mushroom_GlowJungleShrooms",
	}
	local rootNames = {
		"TreeRoot_GiantArch",
		"TreeRoot_TwistedSprawl",
		"TreeRoot_MossyButtress",
		"TreeRoot_ExposedKnuckle",
	}
	local logNames = {
		"FallenLog_HollowMossy",
		"FallenLog_SplitTimber",
		"FallenLog_VineBridge",
	}
	local lanternNames = {
		"Lantern_OverhangArmPost",
		"Lantern_StandingPathPost",
		"Lantern_FencePostLamp",
	}

	local cursors: { [string]: number } = {}
	local function pickNext(key: string, list: { string }): string
		local idx = ((cursors[key] or 0) % #list) + 1
		cursors[key] = idx
		return list[idx]
	end

	local function spawnNaturalCluster(cx: number, cy: number, cz: number, sideSign: number, includeShroom: boolean)
		local bushCount = rng:NextInteger(1, 2)
		for _ = 1, bushCount do
			local bx = cx + rng:NextNumber(-4.2, 4.2)
			local bz = cz + rng:NextNumber(-4.2, 4.2)
			if math.abs(bx) >= 21 and math.abs(bx) <= 49 and not isNearCrate(bx, bz, 5.2) then
				spawnAsset("Bushes", pickNext("bush", bushNames), CFrame.new(bx, cy, bz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.82, 1.24))
			end
		end
		local plantCount = rng:NextInteger(1, 2)
		for _ = 1, plantCount do
			local px = cx + rng:NextNumber(-4.6, 4.6)
			local pz = cz + rng:NextNumber(-4.6, 4.6)
			if math.abs(px) >= 20.5 and math.abs(px) <= 49 and not isNearCrate(px, pz, 4.5) then
				spawnAsset("Plants", pickNext("plant", plantNames), CFrame.new(px, cy, pz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.84, 1.28))
			end
		end
		local fx = cx + rng:NextNumber(-3.6, 3.6)
		local fz = cz + rng:NextNumber(-3.6, 3.6)
		if math.abs(fx) >= 20.5 and math.abs(fx) <= 49 and not isNearCrate(fx, fz, 4.5) then
			if includeShroom then
				spawnAsset("Mushrooms", pickNext("shroom", mushroomNames), CFrame.new(fx, cy, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.25))
			else
				spawnAsset("Flowers", pickNext("flower", flowerNames), CFrame.new(fx, cy, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.24))
			end
		end
		if rng:NextNumber() < 0.45 then
			local rx = cx - sideSign * rng:NextNumber(1.6, 3.8)
			local rz = cz + rng:NextNumber(-3.4, 3.4)
			if math.abs(rx) >= 22 and math.abs(rx) <= 48 and not isNearCrate(rx, rz, 5.5) then
				spawnAsset("Rocks", pickNext("rock", rockNames), CFrame.new(rx, cy, rz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.75, 1.15))
			end
		end
	end

	-- 1. Hero WaterFeatures (Ponds & Animated Mini Waterfalls) nestled in clearings facing road
	local waterPlacements = {
		{ name = "WaterFeature_MiniWaterfallPond", x = -38, z = biome.zStart + 104, sc = 1.12, side = -1 },
		{ name = "WaterFeature_CascadeRockBasin", x = 38, z = biome.zStart + 126, sc = 1.10, side = 1 },
		{ name = "WaterFeature_MiniWaterfallPond", x = 37, z = biome.zStart + 214, sc = 1.14, side = 1 },
		{ name = "WaterFeature_LilyPadPond", x = 36, z = biome.zStart + 40, sc = 1.08, side = 1 },
		{ name = "WaterFeature_StoneLotusPool", x = -36, z = biome.zStart + 154, sc = 1.08, side = -1 },
		{ name = "WaterFeature_LilyPadPond", x = -37, z = biome.zStart + 250, sc = 1.05, side = -1 },
	}
	for _, wp in ipairs(waterPlacements) do
		local gx = findSafeGroundX(wp.x, wp.z, wp.side, 10.5)
		if gx then
			local yaw = math.rad(-wp.side * 76)
			spawnAsset("WaterFeatures", wp.name, CFrame.new(gx, 0, wp.z) * CFrame.Angles(0, yaw, 0), wp.sc)
			table.insert(heroSpots, Vector3.new(gx, 0, wp.z))
			spawnNaturalCluster(gx, 0, wp.z, wp.side, false)
		end
	end

	-- 2. Ancient Mossy Stone Ruins (All 3 Ruin variants placed along asymmetric clearings)
	local ruinPlacements = {
		{ name = "Ruin_MossyStoneArchway", x = -36, z = biome.zStart + 52, yawDeg = 24, sc = 1.15, side = -1 },
		{ name = "Ruin_BrokenArchWall", x = 36, z = biome.zStart + 92, yawDeg = -22, sc = 1.12, side = 1 },
		{ name = "Ruin_PillarAndPawBanner", x = -30, z = biome.zStart + 126, yawDeg = 76, sc = 1.05, side = -1 },
		{ name = "Ruin_MossyStoneArchway", x = 37, z = biome.zStart + 190, yawDeg = -20, sc = 1.12, side = 1 },
		{ name = "Ruin_BrokenArchWall", x = -37, z = biome.zStart + 228, yawDeg = 18, sc = 1.10, side = -1 },
		{ name = "Ruin_PillarAndPawBanner", x = 31, z = biome.zStart + 262, yawDeg = -82, sc = 1.05, side = 1 },
	}
	for _, rp in ipairs(ruinPlacements) do
		local gx = findSafeGroundX(rp.x, rp.z, rp.side, 10.5)
		if gx then
			spawnAsset("Ruins", rp.name, CFrame.new(gx, 0, rp.z) * CFrame.Angles(0, math.rad(rp.yawDeg), 0), rp.sc)
			table.insert(heroSpots, Vector3.new(gx, 0, rp.z))
			spawnNaturalCluster(gx, 0, rp.z, rp.side, true)
		end
	end

	-- 3. Giant Jungle Tree Side Landmarks + Flanked Tree Roots & Fallen Logs
	local giantLandmarks = {
		{ name = "GiantJungleTree_CanopyArch", x = -43, z = biome.zStart + 36, sc = 1.38, side = -1 },
		{ name = "GiantJungleTree_AncientBanyan", x = 44, z = biome.zStart + 62, sc = 1.32, side = 1 },
		{ name = "GiantJungleTree_LayeredPine", x = -42, z = biome.zStart + 100, sc = 1.34, side = -1 },
		{ name = "GiantJungleTree_TwinFork", x = 43, z = biome.zStart + 146, sc = 1.35, side = 1 },
		{ name = "GiantJungleTree_OverhangLimb", x = -43, z = biome.zStart + 190, sc = 1.34, side = -1 },
		{ name = "GiantJungleTree_CanopyArch", x = 43, z = biome.zStart + 224, sc = 1.38, side = 1 },
		{ name = "GiantJungleTree_AncientBanyan", x = -42, z = biome.zStart + 264, sc = 1.28, side = -1 },
		{ name = "GiantJungleTree_LayeredPine", x = 43, z = biome.zStart + 278, sc = 1.30, side = 1 },
	}
	for idx, gt in ipairs(giantLandmarks) do
		local gx = findSafeGroundX(gt.x, gt.z, gt.side, 10.5)
		if gx then
			local yaw = rng:NextNumber(0, 6.28)
			spawnAsset("Trees", gt.name, CFrame.new(gx, 0, gt.z) * CFrame.Angles(0, yaw, 0), gt.sc)
			table.insert(heroSpots, Vector3.new(gx, 0, gt.z))
			local rootZ = gt.z + (if idx % 2 == 0 then -4.2 else 4.2)
			local rootX = gx - gt.side * 3.6
			if math.abs(rootX) >= 22 and not isNearCrate(rootX, rootZ, 6.5) then
				spawnAsset("Decorations", pickNext("root", rootNames), CFrame.new(rootX, 0, rootZ) * CFrame.Angles(0, yaw + 0.6, 0), rng:NextNumber(0.92, 1.18))
			end
			spawnNaturalCluster(gx - gt.side * 2.5, 0, gt.z, gt.side, idx % 2 == 1)
		end
	end

	-- Fallen Logs tucked naturally in forest glades
	for idx, lg in ipairs({
		{ x = -32, z = biome.zStart + 48, side = -1, name = "FallenLog_HollowMossy" },
		{ x = 31, z = biome.zStart + 114, side = 1, name = "FallenLog_SplitTimber" },
		{ x = -33, z = biome.zStart + 174, side = -1, name = "FallenLog_VineBridge" },
		{ x = 33, z = biome.zStart + 244, side = 1, name = "FallenLog_HollowMossy" },
	}) do
		local gx = findSafeGroundX(lg.x, lg.z, lg.side, 7.2)
		if gx then
			spawnAsset("Decorations", lg.name, CFrame.new(gx, 0, lg.z) * CFrame.Angles(0, rng:NextNumber(-0.8, 0.8), 0), rng:NextNumber(0.95, 1.15))
			table.insert(heroSpots, Vector3.new(gx, 0, lg.z))
			if idx % 2 == 1 then
				spawnAsset("Mushrooms", pickNext("shroom", mushroomNames), CFrame.new(gx - lg.side * 2.4, 0, lg.z + 2.0), rng:NextNumber(0.95, 1.25))
			end
		end
	end

	-- 4. Asymmetric Non-Uniform Roadside Lanterns & Flora Pockets (X = +/- 21.0..23.5)
	for _, sideSign in ipairs({ -1, 1 }) do
		local z = biome.zStart + rng:NextNumber(22, 30)
		while z <= biome.zEnd - 20 do
			local lx = sideSign * 21.4
			local placeZ = z
			if isNearCrate(lx, placeZ, 6.2) then
				placeZ += 8.5
			end
			if placeZ <= biome.zEnd - 18 and not isNearCrate(lx, placeZ, 6.2) then
				local lName = pickNext("lantern_" .. tostring(sideSign), lanternNames)
				local yaw = if lName == "Lantern_FencePostLamp"
					then (if sideSign == -1 then 0 else math.pi)
					elseif lName == "Lantern_OverhangArmPost" then (if sideSign == -1 then 0 else math.pi)
					else rng:NextNumber(0, 6.28)
				spawnAsset("Decorations", lName, CFrame.new(lx, 0.2, placeZ) * CFrame.Angles(0, yaw, 0), rng:NextNumber(0.88, 0.98))

				local pocketX = sideSign * rng:NextNumber(23.5, 26.0)
				if not isNearCrate(pocketX, placeZ + 3.2, 5.2) then
					spawnAsset("Plants", pickNext("plant", plantNames), CFrame.new(pocketX, 0, placeZ + 3.2) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.2))
				end
				if not isNearCrate(pocketX, placeZ - 3.6, 5.2) then
					local pickFlora = if rng:NextNumber() < 0.65 then "Flowers" else "Bushes"
					local fName = if pickFlora == "Flowers" then pickNext("flower", flowerNames) else pickNext("bush", bushNames)
					spawnAsset(pickFlora, fName, CFrame.new(pocketX, 0, placeZ - 3.6) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.85, 1.18))
				end
			end
			z += rng:NextNumber(34, 52)
		end
	end

	-- 5. Organic Mid-Flank Small Trees & Stepped 3-Tier Skyline Canopies
	for _, sideSign in ipairs({ -1, 1 }) do
		for segIdx, seg in ipairs(segMap[sideSign]) do
			-- Playable mid-flank natural clusters (with glade breathing gaps)
			local fz = seg.zCenter + rng:NextNumber(-7.5, 7.5)
			local fx = sideSign * rng:NextNumber(27, 45)
			if not isNearHero(fx, fz, 9.5) and not isNearCrate(fx, fz, 7.2) then
				if rng:NextNumber() < 0.72 then
					local treeName = pickNext("smallTree", smallTreeNames)
					spawnAsset("Trees", treeName, CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.92, 1.32))
					spawnNaturalCluster(fx, 0, fz, sideSign, segIdx % 3 == 0)
				else
					spawnAsset("Rocks", pickNext("rock", rockNames), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.85, 1.32))
					spawnNaturalCluster(fx, 0, fz, sideSign, true)
				end
			elseif rng:NextNumber() < 0.55 then
				local fxAlt = sideSign * rng:NextNumber(23, 28)
				if not isNearHero(fxAlt, fz, 7.5) and not isNearCrate(fxAlt, fz, 5.5) then
					spawnNaturalCluster(fxAlt, 0, fz, sideSign, false)
				end
			end

			-- Tier 1 Top Dressing (strictly grounded at seg.t1Y)
			local t1z = seg.zCenter + rng:NextNumber(-6.5, 6.5)
			if segIdx % 4 == 2 then
				local gt1 = pickNext("giantTier", giantTreeNames)
				spawnAsset("Trees", gt1, CFrame.new(seg.t1X, seg.t1Y, t1z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.12, 1.32))
			elseif rng:NextNumber() < 0.85 then
				local st1 = pickNext("smallT1", smallTreeNames)
				spawnAsset("Trees", st1, CFrame.new(seg.t1X, seg.t1Y, t1z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.24))
			end
			spawnAsset("Bushes", pickNext("bushT1", bushNames), CFrame.new(seg.t1X - sideSign * rng:NextNumber(2.8, 5.5), seg.t1Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.85, 1.22))
			if segIdx % 2 == 0 then
				spawnAsset("Plants", pickNext("plantT1", plantNames), CFrame.new(seg.t1X - sideSign * 4.5, seg.t1Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.9, 1.25))
			end

			-- Tier 2 Canopy & Boulders (strictly grounded at seg.t2Y)
			local t2Name = if segIdx % 5 == 0 then pickNext("giantTier", giantTreeNames) else pickNext("smallT2", smallTreeNames)
			spawnAsset("Trees", t2Name, CFrame.new(seg.t2X, seg.t2Y, seg.zCenter + rng:NextNumber(-7, 7)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.02, 1.35))
			if segIdx % 3 == 1 then
				spawnAsset("Rocks", pickNext("rockT2", rockNames), CFrame.new(seg.t2X - sideSign * 4, seg.t2Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.35))
			end

			-- Tier 3 Outer Skyline (strictly grounded at seg.t3Y)
			if segIdx % 2 == 1 then
				spawnAsset("Trees", pickNext("giantTier3", giantTreeNames), CFrame.new(seg.t3X, seg.t3Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.18, 1.48))
			else
				spawnAsset("Trees", pickNext("smallT3", smallTreeNames), CFrame.new(seg.t3X, seg.t3Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.08, 1.38))
			end

			if segIdx % 2 == 0 then
				task.wait()
			end
		end
	end
end

local function populateMangroveSwampDecor(
	propsFolder: Folder,
	biome: any,
	segMap: { [number]: { TerraceSeg } },
	builder: any,
	rng: Random,
	crateCoordsOverride: { Vector3 }?,
	mudBuilderOverride: any?
)
	local mbab = mudBuilderOverride or MudBiomeAssetBuilder
	mbab.EnsureLibrary()

	local biomeModel = propsFolder.Parent
	local crateCoords = crateCoordsOverride or collectPineWoodsCrates(biomeModel, biome)

	placeDecorModel(builder.BuildBiomeHorizonArchway(CFrame.new(0, 0.25, biome.zStart + 10), 1.0, propsFolder, "MangroveSwamp"), propsFolder)

	-- Collect live or canonical SwampLagoonWater rectangles (26x34 centered at X=+/-38)
	local lagoons: { { x: number, z: number } } = {}
	local terrainGroup = if biomeModel then biomeModel:FindFirstChild("BlockyTerrain") else nil
	if terrainGroup then
		for _, ch in ipairs(terrainGroup:GetChildren()) do
			if ch:IsA("BasePart") and ch.Name == "SwampLagoonWater" then
				table.insert(lagoons, { x = ch.Position.X, z = ch.Position.Z })
			end
		end
	end
	if #lagoons == 0 then
		lagoons = {
			{ x = 38, z = 492 },
			{ x = -38, z = 566 },
			{ x = 38, z = 640 },
			{ x = -38, z = 714 },
		}
	end

	local function isInLagoon(x: number, z: number, pad: number): boolean
		for _, lag in ipairs(lagoons) do
			if math.abs(x - lag.x) < (14 + pad) and math.abs(z - lag.z) < (18 + pad) then
				return true
			end
		end
		return false
	end

	local function isNearCrate(x: number, z: number, minDist: number): boolean
		local minSq = minDist * minDist
		for _, c in ipairs(crateCoords) do
			local dx = x - c.X
			local dz = z - c.Z
			if dx * dx + dz * dz < minSq then
				return true
			end
		end
		return false
	end

	local heroSpots: { Vector3 } = {}
	local function isNearHero(x: number, z: number, minDist: number): boolean
		local minSq = minDist * minDist
		for _, h in ipairs(heroSpots) do
			local dx = x - h.X
			local dz = z - h.Z
			if dx * dx + dz * dz < minSq then
				return true
			end
		end
		return false
	end

	local function findSafeDryX(prefX: number, z: number, sideSign: number, minCrateDist: number): number?
		for _, shift in ipairs({ 0, -4 * sideSign, 4 * sideSign, -7 * sideSign, 7 * sideSign }) do
			local candX = math.clamp(math.abs(prefX + shift), 22, 46) * sideSign
			if not isInLagoon(candX, z, 2.5) and not isNearCrate(candX, z, minCrateDist) and not isNearHero(candX, z, 9.5) then
				return candX
			end
		end
		return nil
	end

	local function spawnAsset(category: string, assetName: string, cframe: CFrame, scale: number?): Model
		return mbab.SpawnFromLibrary(category, assetName, cframe, scale, propsFolder)
	end

	local allTrees = { "GiantSwampTree", "WillowTree", "MossCoveredTree", "DeadSwampTree", "SmallMudlandTree" }
	local giantTrees = { "GiantSwampTree", "WillowTree", "MossCoveredTree", "DeadSwampTree" }
	local bushes = { "MudBush_Dense", "MossBush_Lush", "ToxicBush_SwampGlow" }
	local plants = { "SwampFern", "TallReeds", "Cattails", "SwampGrass", "HangingVines", "PurpleSwampFlowers", "ToxicGreenPlants" }
	local shorelinePlants = { "Cattails", "TallReeds", "PurpleSwampFlowers", "SwampFern" }
	local rocks = { "MuddyBoulder", "MossyRock", "AncientStone", "BrokenStonePillars" }
	local terrainProps = { "ExposedTreeRoots", "FallenSwampLog", "MudCracks", "SmallMudMounds" }
	local extraDecor = { "SwampMushrooms", "SwampCrystalCluster", "OldWoodenBarrel", "BrokenWoodenCart", "WoodenSignpost" }
	local lanterns = { "SwampWoodenLantern", "SwampLanternFence" }

	local cursors: { [string]: number } = {}
	local function pickNext(key: string, list: { string }): string
		local idx = ((cursors[key] or 0) % #list) + 1
		cursors[key] = idx
		return list[idx]
	end

	local function spawnSwampCluster(cx: number, cy: number, cz: number, sideSign: number, mysticAccent: boolean)
		local bx = cx + rng:NextNumber(-4.0, 4.0)
		local bz = cz + rng:NextNumber(-4.0, 4.0)
		if math.abs(bx) >= 21 and math.abs(bx) <= 48 and not isInLagoon(bx, bz, 0.5) and not isNearCrate(bx, bz, 5.0) then
			spawnAsset("Bushes", pickNext("bush", bushes), CFrame.new(bx, cy, bz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.84, 1.24))
		end

		local plantCount = rng:NextInteger(1, 2)
		for _ = 1, plantCount do
			local px = cx + rng:NextNumber(-4.5, 4.5)
			local pz = cz + rng:NextNumber(-4.5, 4.5)
			if math.abs(px) >= 20.5 and math.abs(px) <= 48 and not isInLagoon(px, pz, 0.5) and not isNearCrate(px, pz, 4.5) then
				spawnAsset("Plants", pickNext("plant", plants), CFrame.new(px, cy, pz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.85, 1.25))
			end
		end

		local fx = cx - sideSign * rng:NextNumber(1.6, 3.8)
		local fz = cz + rng:NextNumber(-3.6, 3.6)
		if math.abs(fx) >= 21 and math.abs(fx) <= 48 and not isInLagoon(fx, fz, 0.5) and not isNearCrate(fx, fz, 5.2) then
			if mysticAccent then
				spawnAsset("Decorations", pickNext("decor", extraDecor), CFrame.new(fx, cy, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.16))
			else
				spawnAsset("TerrainProps", pickNext("tprop", terrainProps), CFrame.new(fx, cy, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.84, 1.18))
			end
		end
	end

	-- 1. Dress Existing 4 SwampLagoonWater Lagoons with Lily Pads, Ripples, Mud Bubbles, Leaves & Bridges
	for idx, lag in ipairs(lagoons) do
		local dir = if lag.x < 0 then 1 else -1
		local lxA, lzA = lag.x - dir * 3.5, lag.z - 5.5
		if not isNearCrate(lxA, lzA, 5.0) then
			spawnAsset("WaterFeatures", "SwampLilyPads", CFrame.new(lxA, 0.36, lzA) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.15))
		end
		local lxB, lzB = lag.x + dir * 4.2, lag.z + 6.5
		if not isNearCrate(lxB, lzB, 5.0) then
			spawnAsset("WaterFeatures", "SwampLilyPads", CFrame.new(lxB, 0.36, lzB) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.1))
		end
		spawnAsset("WaterFeatures", "FloatingSwampLeaves", CFrame.new(lag.x + dir * 2.0, 0.36, lag.z - 1.5) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.0, 1.25))
		spawnAsset("WaterFeatures", "SwampWaterRipples", CFrame.new(lag.x - dir * 1.5, 0.36, lag.z + 1.2), rng:NextNumber(0.95, 1.15))
		if not isNearCrate(lag.x + dir * 5.0, lag.z - 9.0, 5.5) then
			spawnAsset("WaterFeatures", "MudBubblePatch", CFrame.new(lag.x + dir * 5.0, 0.25, lag.z - 9.0), rng:NextNumber(0.9, 1.1))
		end
		for _, dz in ipairs({ -18, 18 }) do
			local sx = lag.x + dir * rng:NextNumber(4, 11)
			local sz = lag.z + dz
			if not isNearCrate(sx, sz, 5.0) then
				spawnAsset("Plants", pickNext("shore", shorelinePlants), CFrame.new(sx, 0.14, sz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.9, 1.2))
			end
		end
		if idx <= 2 then
			local bx = lag.x + dir * 7.0
			if not isNearCrate(bx, lag.z - 2.0, 9.5) then
				spawnAsset("Structures", "AbandonedSwampBridge", CFrame.new(bx, 0.2, lag.z - 2.0) * CFrame.Angles(0, math.rad(if dir > 0 then -14 else 14), 0), 1.12)
				table.insert(heroSpots, Vector3.new(bx, 0, lag.z - 2.0))
			end
		end
	end

	-- 2. Hero WaterFeatures & Structures placed in verified dry glades clear of crates & lagoons
	local heroStructures = {
		{ cat = "WaterFeatures", name = "SmallSwampWaterfall", x = -38, z = 468, yaw = 74, sc = 1.12, side = -1 },
		{ cat = "Structures", name = "SwampStiltCabin", x = -38, z = 514, yaw = 22, sc = 1.16, side = -1 },
		{ cat = "WaterFeatures", name = "SmallSwampWaterfall", x = 37, z = 534, yaw = -76, sc = 1.12, side = 1 },
		{ cat = "Structures", name = "SwampWoodenWatchtower", x = 36, z = 594, yaw = -18, sc = 1.18, side = 1 },
		{ cat = "Structures", name = "AncientSwampRuins", x = -37, z = 622, yaw = 20, sc = 1.14, side = -1 },
		{ cat = "WaterFeatures", name = "MuddyWaterPool", x = -36, z = 678, yaw = 76, sc = 1.10, side = -1 },
		{ cat = "Structures", name = "AncientSwampRuins", x = 37, z = 708, yaw = -22, sc = 1.12, side = 1 },
		{ cat = "Structures", name = "SwampStiltCabin", x = -39, z = 764, yaw = 18, sc = 1.15, side = -1 },
		{ cat = "WaterFeatures", name = "MuddyWaterPool", x = 36, z = 768, yaw = -76, sc = 1.08, side = 1 },
	}
	for idx, hs in ipairs(heroStructures) do
		local gx = findSafeDryX(hs.x, hs.z, hs.side, 10.5)
		if gx then
			spawnAsset(hs.cat, hs.name, CFrame.new(gx, 0, hs.z) * CFrame.Angles(0, math.rad(hs.yaw), 0), hs.sc)
			table.insert(heroSpots, Vector3.new(gx, 0, hs.z))
			-- Storytelling nearby props around cabins/ruins/watchtower
			local propX = gx - hs.side * 5.8
			local propZ = hs.z + (if idx % 2 == 0 then 5.2 else -5.2)
			if math.abs(propX) >= 22 and not isInLagoon(propX, propZ, 1.5) and not isNearCrate(propX, propZ, 6.0) then
				spawnAsset("Decorations", pickNext("heroDecor", extraDecor), CFrame.new(propX, 0, propZ) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.15))
			end
			spawnSwampCluster(gx - hs.side * 3.5, 0, hs.z, hs.side, idx % 2 == 1)
		end
	end

	-- 3. Landmark Giant / Willow / Dead / Moss Swamp Trees + Roots & Fallen Logs on dry edges
	local swampLandmarks = {
		{ name = "WillowTree", x = -43, z = 492, sc = 1.24, side = -1 },
		{ name = "GiantSwampTree", x = 43, z = 518, sc = 1.28, side = 1 },
		{ name = "MossCoveredTree", x = -43, z = 540, sc = 1.22, side = -1 },
		{ name = "DeadSwampTree", x = 42, z = 556, sc = 1.18, side = 1 },
		{ name = "GiantSwampTree", x = -42, z = 656, sc = 1.26, side = -1 },
		{ name = "WillowTree", x = 43, z = 678, sc = 1.24, side = 1 },
		{ name = "DeadSwampTree", x = -42, z = 742, sc = 1.18, side = -1 },
		{ name = "MossCoveredTree", x = 43, z = 748, sc = 1.22, side = 1 },
	}
	for idx, lt in ipairs(swampLandmarks) do
		local gx = findSafeDryX(lt.x, lt.z, lt.side, 10.0)
		if gx then
			local yaw = rng:NextNumber(0, 6.28)
			spawnAsset("Trees", lt.name, CFrame.new(gx, 0, lt.z) * CFrame.Angles(0, yaw, 0), lt.sc)
			table.insert(heroSpots, Vector3.new(gx, 0, lt.z))
			local propX = gx - lt.side * 3.8
			local propZ = lt.z + (if idx % 2 == 0 then -4.0 else 4.0)
			if math.abs(propX) >= 22 and not isInLagoon(propX, propZ, 1.0) and not isNearCrate(propX, propZ, 6.5) then
				local tp = if idx % 2 == 0 then "ExposedTreeRoots" else "FallenSwampLog"
				spawnAsset("TerrainProps", tp, CFrame.new(propX, 0, propZ) * CFrame.Angles(0, yaw + 0.5, 0), rng:NextNumber(0.95, 1.18))
			end
			spawnSwampCluster(gx - lt.side * 2.5, 0, lt.z, lt.side, idx % 2 == 0)
		end
	end

	-- 4. Non-Uniform Roadside Warm Yellow Lanterns & Swamp Pockets (X = +/-21.4)
	local swampRoadScale = math.clamp((biome.zEnd - biome.zStart) / 420, 1.0, 1.6)
	for _, sideSign in ipairs({ -1, 1 }) do
		local z = biome.zStart + rng:NextNumber(22, 30)
		while z <= biome.zEnd - 20 do
			local lx = sideSign * 21.4
			local placeZ = z
			if isNearCrate(lx, placeZ, 6.2) then
				placeZ += 8.5
			end
			if placeZ <= biome.zEnd - 18 and not isNearCrate(lx, placeZ, 6.2) then
				local lName = pickNext("lantern_" .. tostring(sideSign), lanterns)
				local yaw = if sideSign == -1 then 0 else math.pi
				spawnAsset("Decorations", lName, CFrame.new(lx, 0.2, placeZ) * CFrame.Angles(0, yaw, 0), rng:NextNumber(0.88, 0.98))

				local pocketX = sideSign * rng:NextNumber(22.8, 25.0)
				if not isInLagoon(pocketX, placeZ + 3.0, 0.5) and not isNearCrate(pocketX, placeZ + 3.0, 5.2) then
					spawnAsset("Plants", pickNext("plant", plants), CFrame.new(pocketX, 0, placeZ + 3.0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.2))
				end
				if not isInLagoon(pocketX, placeZ - 3.4, 0.5) and not isNearCrate(pocketX, placeZ - 3.4, 5.2) then
					if rng:NextNumber() < 0.5 then
						spawnAsset("Decorations", pickNext("decor", extraDecor), CFrame.new(pocketX, 0, placeZ - 3.4) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.15))
					else
						spawnAsset("Rocks", pickNext("rock", rocks), CFrame.new(pocketX, 0, placeZ - 3.4) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.75, 1.05))
					end
				end
			end
			z += rng:NextNumber(34, 52) * swampRoadScale
		end
	end

	-- 5. Organic Mid-Flank Trees, Boulders & 3-Tier Terrace Skyline
	for _, sideSign in ipairs({ -1, 1 }) do
		for segIdx, seg in ipairs(segMap[sideSign]) do
			local fz = seg.zCenter + rng:NextNumber(-7.5, 7.5)
			local fx = sideSign * rng:NextNumber(26, 44)
			if not isInLagoon(fx, fz, 2.0) and not isNearHero(fx, fz, 9.5) and not isNearCrate(fx, fz, 10.0) then
				if rng:NextNumber() < 0.68 then
					spawnAsset("Trees", pickNext("midTree", allTrees), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.9, 1.25))
					spawnSwampCluster(fx, 0, fz, sideSign, segIdx % 2 == 0)
				else
					spawnAsset("Rocks", pickNext("rock", rocks), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.86, 1.25))
					spawnSwampCluster(fx, 0, fz, sideSign, true)
				end
			elseif rng:NextNumber() < 0.55 then
				local fxAlt = sideSign * rng:NextNumber(22, 26)
				if not isInLagoon(fxAlt, fz, 1.0) and not isNearHero(fxAlt, fz, 7.5) and not isNearCrate(fxAlt, fz, 5.5) then
					spawnSwampCluster(fxAlt, 0, fz, sideSign, segIdx % 2 == 1)
				end
			end

			-- Tier 1 Top Dressing (strictly grounded at seg.t1Y, avoiding TerraceWaterfall chutes on seg 4/-1 and seg 9/1)
			local onChute = (sideSign == -1 and segIdx == 4) or (sideSign == 1 and segIdx == 9)
			if not onChute then
				local t1z = seg.zCenter + rng:NextNumber(-6.5, 6.5)
				if segIdx % 4 == 2 then
					spawnAsset("Trees", pickNext("giantT1", giantTrees), CFrame.new(seg.t1X, seg.t1Y, t1z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.12, 1.28))
				elseif rng:NextNumber() < 0.85 then
					spawnAsset("Trees", pickNext("treeT1", allTrees), CFrame.new(seg.t1X, seg.t1Y, t1z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.2))
				end
				spawnAsset("Bushes", pickNext("bushT1", bushes), CFrame.new(seg.t1X - sideSign * rng:NextNumber(2.8, 5.2), seg.t1Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.85, 1.2))
				if segIdx % 2 == 0 then
					spawnAsset("Plants", pickNext("plantT1", plants), CFrame.new(seg.t1X - sideSign * 4.4, seg.t1Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.9, 1.2))
				end
			end

			-- Tier 2 Canopy & Boulders (strictly grounded at seg.t2Y)
			if not onChute then
				local t2Name = if segIdx % 5 == 0 then pickNext("giantT2", giantTrees) else pickNext("treeT2", allTrees)
				spawnAsset("Trees", t2Name, CFrame.new(seg.t2X, seg.t2Y, seg.zCenter + rng:NextNumber(-6.5, 6.5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.02, 1.3))
			end
			if segIdx % 3 == 1 then
				spawnAsset("Rocks", pickNext("rockT2", rocks), CFrame.new(seg.t2X - sideSign * 4.0, seg.t2Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.92, 1.28))
			end

			-- Tier 3 Outer Skyline (strictly grounded at seg.t3Y)
			if segIdx % 2 == 1 then
				spawnAsset("Trees", pickNext("giantT3", giantTrees), CFrame.new(seg.t3X, seg.t3Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.16, 1.42))
			else
				spawnAsset("Trees", "SmallMudlandTree", CFrame.new(seg.t3X, seg.t3Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.08, 1.32))
			end

			if segIdx % 2 == 0 then
				task.wait()
			end
		end
	end
end

local function populateSavannaCampDecor(
	propsFolder: Folder,
	biome: any,
	segMap: { [number]: { TerraceSeg } },
	builder: any,
	rng: Random,
	crateCoordsOverride: { Vector3 }?,
	desertBuilderOverride: any?
)
	local dbab = desertBuilderOverride or DesertBiomeAssetBuilder
	dbab.EnsureLibrary()

	local biomeModel = propsFolder.Parent
	local crateCoords = crateCoordsOverride or collectPineWoodsCrates(biomeModel, biome)

	placeDecorModel(builder.BuildBiomeHorizonArchway(CFrame.new(0, 0.25, biome.zStart + 10), 1.0, propsFolder, "SavannaCamp"), propsFolder)

	-- Collect live or canonical OasisWaterPoolSurface rectangles (28x30 rim centered at (-38,870) and (38,1010))
	local oases: { { x: number, z: number } } = {}
	local terrainGroup = if biomeModel then biomeModel:FindFirstChild("BlockyTerrain") else nil
	if terrainGroup then
		for _, ch in ipairs(terrainGroup:GetChildren()) do
			if ch:IsA("BasePart") and ch.Name == "OasisWaterPoolSurface" then
				table.insert(oases, { x = ch.Position.X, z = ch.Position.Z })
			end
		end
	end
	if #oases == 0 then
		oases = {
			{ x = -38, z = 870 },
			{ x = 38, z = 1010 },
		}
	end

	local function isInOasis(x: number, z: number, pad: number): boolean
		for _, oa in ipairs(oases) do
			if math.abs(x - oa.x) < (14 + pad) and math.abs(z - oa.z) < (15 + pad) then
				return true
			end
		end
		return false
	end

	local function isNearCrate(x: number, z: number, minDist: number): boolean
		local minSq = minDist * minDist
		for _, c in ipairs(crateCoords) do
			local dx = x - c.X
			local dz = z - c.Z
			if dx * dx + dz * dz < minSq then
				return true
			end
		end
		return false
	end

	local heroSpots: { Vector3 } = {}
	local function isNearHero(x: number, z: number, minDist: number): boolean
		local minSq = minDist * minDist
		for _, h in ipairs(heroSpots) do
			local dx = x - h.X
			local dz = z - h.Z
			if dx * dx + dz * dz < minSq then
				return true
			end
		end
		return false
	end

	local function findSafeGroundX(prefX: number, z: number, sideSign: number, minCrateDist: number): number?
		for _, shift in ipairs({ 0, -4 * sideSign, 4 * sideSign, -7 * sideSign, 7 * sideSign }) do
			local candX = math.clamp(math.abs(prefX + shift), 23, 46) * sideSign
			if not isInOasis(candX, z, 2.5) and not isNearCrate(candX, z, minCrateDist) and not isNearHero(candX, z, 9.5) then
				return candX
			end
		end
		return nil
	end

	local function spawnAsset(category: string, assetName: string, cframe: CFrame, scale: number?): Model
		return dbab.SpawnFromLibrary(category, assetName, cframe, scale, propsFolder)
	end

	local allTrees = { "DesertPalmTree", "SmallPalmTree", "DeadDesertTree", "AncientTwistedTree" }
	local allCacti = { "TallSaguaroCactus", "SmallSaguaroCactus", "PricklyPearCactus", "FloweringCactus" }
	local floraTop = { "TallSaguaroCactus", "DesertPalmTree", "DeadDesertTree", "AncientTwistedTree", "SmallPalmTree", "SmallSaguaroCactus" }
	local bushes = { "DryDesertBush", "SmallSucculentBush" }
	local plants = { "GoldenDryGrass", "DesertFern", "FloweringDesertPlant", "SmallPurpleDesertFlowers", "DesertReeds" }
	local rocks = { "SandstoneBoulder", "LayeredSandstoneRock", "TallRockPillar", "SmallRockClusters" }
	local terrainProps = { "SandDunes", "CrackedDryGround", "SandstoneCliffs", "BrokenRockFormations" }
	local extraDecor = { "WoodenBarrels", "WoodenCrates", "MerchantCart", "DesertSignpost", "AnimalBonesAndSkull", "AncientTreasureChest", "DesertBanners" }
	local roadsideFixtures = { "WoodenDesertLantern", "SmallWoodenFences", "DesertBanners", "DesertSignpost" }

	local cursors: { [string]: number } = {}
	local function pickNext(key: string, list: { string }): string
		local idx = ((cursors[key] or 0) % #list) + 1
		cursors[key] = idx
		return list[idx]
	end

	local function spawnDesertCluster(cx: number, cy: number, cz: number, sideSign: number, includeDecor: boolean)
		local bx = cx + rng:NextNumber(-4.0, 4.0)
		local bz = cz + rng:NextNumber(-4.0, 4.0)
		if math.abs(bx) >= 21.5 and math.abs(bx) <= 48 and not isInOasis(bx, bz, 0.5) and not isNearCrate(bx, bz, 5.2) then
			if rng:NextNumber() < 0.55 then
				spawnAsset("Bushes", pickNext("bush", bushes), CFrame.new(bx, cy, bz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.85, 1.25))
			else
				spawnAsset("Cacti", pickNext("smallCac", allCacti), CFrame.new(bx, cy, bz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.82, 1.12))
			end
		end

		local px = cx + rng:NextNumber(-4.4, 4.4)
		local pz = cz + rng:NextNumber(-4.4, 4.4)
		if math.abs(px) >= 21 and math.abs(px) <= 48 and not isInOasis(px, pz, 0.5) and not isNearCrate(px, pz, 4.8) then
			spawnAsset("Plants", pickNext("plant", plants), CFrame.new(px, cy, pz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.86, 1.25))
		end

		local rx = cx - sideSign * rng:NextNumber(1.8, 3.8)
		local rz = cz + rng:NextNumber(-3.6, 3.6)
		if math.abs(rx) >= 22 and math.abs(rx) <= 48 and not isInOasis(rx, rz, 0.5) and not isNearCrate(rx, rz, 5.4) then
			if includeDecor then
				spawnAsset("TerrainProps", pickNext("tprop", terrainProps), CFrame.new(rx, cy, rz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.84, 1.15))
			else
				spawnAsset("Rocks", pickNext("rock", rocks), CFrame.new(rx, cy, rz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.82, 1.16))
			end
		end
	end

	-- 1. Dress Existing 2 OasisWaterPoolSurface Lagoons with Palms, Shoreline Reeds & Animated Water Channels
	for _, oa in ipairs(oases) do
		local sideSign = if oa.x < 0 then -1 else 1
		local palmSpots = {
			{ x = oa.x + sideSign * 7, z = oa.z - 16, name = "DesertPalmTree", sc = 1.28 },
			{ x = oa.x - sideSign * 8, z = oa.z + 16, name = "DesertPalmTree", sc = 1.15 },
			{ x = oa.x - sideSign * 10, z = oa.z - 12, name = "SmallPalmTree", sc = 1.08 },
		}
		for _, ps in ipairs(palmSpots) do
			if math.abs(ps.x) >= 22 and not isNearCrate(ps.x, ps.z, 10.0) then
				spawnAsset("Trees", ps.name, CFrame.new(ps.x, 0, ps.z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), ps.sc)
				table.insert(heroSpots, Vector3.new(ps.x, 0, ps.z))
			end
		end
		for _, dz in ipairs({ -4, 4 }) do
			local rx = oa.x - sideSign * 7.5
			local rz = oa.z + dz
			if not isNearCrate(rx, rz, 5.2) then
				spawnAsset("Plants", "DesertReeds", CFrame.new(rx, 0.14, rz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.2))
			end
		end
		local chX = oa.x - sideSign * 12.5
		if math.abs(chX) >= 23.5 and not isNearCrate(chX, oa.z, 9.5) then
			local yaw = math.rad(if sideSign == -1 then -90 else 90)
			spawnAsset("WaterFeatures", "SmallWaterChannels", CFrame.new(chX, 0.12, oa.z) * CFrame.Angles(0, yaw, 0), 1.04)
			table.insert(heroSpots, Vector3.new(chX, 0, oa.z))
		end
	end

	-- 2. Curated 4 Desert Zones (Sandy Desert, Cactus Canyon, Hidden Oasis, Ancient Ruins Kingdom)
	local heroLandmarks = {
		-- Zone 1: Sandy Desert (Z=800..900)
		{ cat = "WaterFeatures", name = "OasisWithLilyPads", x = 35, z = 826, yaw = -74, sc = 1.10, side = 1 },
		{ cat = "Decorations", name = "MerchantCart", x = 33, z = 894, yaw = -24, sc = 1.12, side = 1 },
		-- Zone 2: Cactus Canyon (Z=900..1000)
		{ cat = "WaterFeatures", name = "DryRiverbed", x = -35, z = 932, yaw = 14, sc = 1.15, side = -1 },
		{ cat = "TerrainProps", name = "SandstoneCliffs", x = -41, z = 944, yaw = 20, sc = 1.25, side = -1 },
		{ cat = "Structures", name = "AbandonedWatchtower", x = 37, z = 960, yaw = -18, sc = 1.18, side = 1 },
		{ cat = "Rocks", name = "TallRockPillar", x = 40, z = 922, yaw = -12, sc = 1.24, side = 1 },
		{ cat = "Decorations", name = "AnimalBonesAndSkull", x = -34, z = 988, yaw = 32, sc = 1.15, side = -1 },
		-- Zone 3: Hidden Oasis Sanctuary (Z=995..1095)
		{ cat = "WaterFeatures", name = "TurquoiseWaterPond", x = -37, z = 1002, yaw = 76, sc = 1.12, side = -1 },
		{ cat = "WaterFeatures", name = "SmallOasisWaterfall", x = -38, z = 1062, yaw = 74, sc = 1.14, side = -1 },
		{ cat = "WaterFeatures", name = "SmallDesertOasis", x = 36, z = 1094, yaw = -76, sc = 1.10, side = 1 },
		-- Zone 4: Ancient Ruins Kingdom (Z=1090..1200)
		{ cat = "Structures", name = "AncientStoneGate", x = 36, z = 1106, yaw = -22, sc = 1.14, side = 1 },
		{ cat = "Structures", name = "DesertTempleEntrance", x = -38, z = 1130, yaw = 22, sc = 1.16, side = -1 },
		{ cat = "Structures", name = "SandstoneMonument", x = 35, z = 1166, yaw = -18, sc = 1.18, side = 1 },
		{ cat = "Ruins", name = "SmallRuinedTemple", x = -39, z = 1180, yaw = 16, sc = 1.14, side = -1 },
		{ cat = "Ruins", name = "AncientSandstoneArch", x = -35, z = 1090, yaw = 28, sc = 1.12, side = -1 },
		{ cat = "Ruins", name = "BrokenAncientPillars", x = 34, z = 1044, yaw = -25, sc = 1.12, side = 1 },
		{ cat = "Ruins", name = "RuinedWalls", x = 34, z = 1186, yaw = -15, sc = 1.10, side = 1 },
	}
	for idx, hl in ipairs(heroLandmarks) do
		local gx = findSafeGroundX(hl.x, hl.z, hl.side, 10.5)
		if gx then
			spawnAsset(hl.cat, hl.name, CFrame.new(gx, 0, hl.z) * CFrame.Angles(0, math.rad(hl.yaw), 0), hl.sc)
			table.insert(heroSpots, Vector3.new(gx, 0, hl.z))
			local dX = gx - hl.side * 6.0
			local dZ = hl.z + (if idx % 2 == 0 then 5.5 else -5.5)
			if math.abs(dX) >= 22 and not isInOasis(dX, dZ, 1.5) and not isNearCrate(dX, dZ, 6.0) then
				spawnAsset("Decorations", pickNext("heroDecor", extraDecor), CFrame.new(dX, 0, dZ) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.15))
			end
			spawnDesertCluster(gx - hl.side * 3.5, 0, hl.z, hl.side, idx % 2 == 1)
		end
	end

	-- 3. Non-Uniform Roadside Warm Lanterns, Banners, Signposts & Flora Pockets (X = +/-21.4)
	local savannaRoadScale = math.clamp((biome.zEnd - biome.zStart) / 450, 1.0, 1.65)
	for _, sideSign in ipairs({ -1, 1 }) do
		local z = biome.zStart + rng:NextNumber(22, 30)
		while z <= biome.zEnd - 18 do
			local lx = sideSign * 21.4
			local placeZ = z
			if isNearCrate(lx, placeZ, 6.2) then
				placeZ += 8.5
			end
			if placeZ <= biome.zEnd - 16 and not isNearCrate(lx, placeZ, 6.2) then
				local fixName = pickNext("road_" .. tostring(sideSign), roadsideFixtures)
				local yaw = if sideSign == -1 then 0 else math.pi
				spawnAsset("Decorations", fixName, CFrame.new(lx, 0.2, placeZ) * CFrame.Angles(0, yaw, 0), rng:NextNumber(0.9, 1.0))

				local pocketX = sideSign * rng:NextNumber(23.0, 25.5)
				if not isInOasis(pocketX, placeZ + 3.0, 0.5) and not isNearCrate(pocketX, placeZ + 3.0, 5.2) then
					if rng:NextNumber() < 0.55 then
						spawnAsset("Cacti", pickNext("roadCac", allCacti), CFrame.new(pocketX, 0, placeZ + 3.0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.84, 1.12))
					else
						spawnAsset("Plants", pickNext("plant", plants), CFrame.new(pocketX, 0, placeZ + 3.0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.2))
					end
				end
				if not isInOasis(pocketX, placeZ - 3.4, 0.5) and not isNearCrate(pocketX, placeZ - 3.4, 5.2) then
					if rng:NextNumber() < 0.45 then
						spawnAsset("Decorations", pickNext("decor", extraDecor), CFrame.new(pocketX, 0, placeZ - 3.4) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.9, 1.12))
					else
						spawnAsset("Rocks", pickNext("rock", rocks), CFrame.new(pocketX, 0, placeZ - 3.4) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.75, 1.08))
					end
				end
			end
			z += rng:NextNumber(38, 56) * savannaRoadScale
		end
	end

	-- 4. Mid-Flank Canyon Flora & 3-Tier Terrace Skyline
	for _, sideSign in ipairs({ -1, 1 }) do
		for segIdx, seg in ipairs(segMap[sideSign]) do
			local fz = seg.zCenter + rng:NextNumber(-7.5, 7.5)
			local fx = sideSign * rng:NextNumber(26, 44)
			if not isInOasis(fx, fz, 2.0) and not isNearHero(fx, fz, 9.5) and not isNearCrate(fx, fz, 10.0) then
				if rng:NextNumber() < 0.36 then
					spawnAsset("Trees", pickNext("midTree", allTrees), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.24))
				elseif rng:NextNumber() < 0.72 then
					spawnAsset("Cacti", pickNext("midCac", allCacti), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.92, 1.26))
				else
					spawnAsset("Rocks", pickNext("midRock", rocks), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.24))
				end
				spawnDesertCluster(fx, 0, fz, sideSign, segIdx % 2 == 0)
			elseif rng:NextNumber() < 0.5 then
				local fxAlt = sideSign * rng:NextNumber(22.5, 26)
				if not isInOasis(fxAlt, fz, 1.0) and not isNearHero(fxAlt, fz, 7.5) and not isNearCrate(fxAlt, fz, 5.5) then
					spawnDesertCluster(fxAlt, 0, fz, sideSign, segIdx % 2 == 1)
				end
			end

			-- Tier 1..3 Skyline (avoiding TerraceWaterfall chutes at segIdx == 5/-1 and segIdx == 10/1)
			local onChute = (sideSign == -1 and segIdx == 5) or (sideSign == 1 and segIdx == 10)
			if not onChute then
				local t1Item = pickNext("t1", floraTop)
				local t1Cat = if string.find(t1Item, "Cactus", 1, true) then "Cacti" else "Trees"
				spawnAsset(t1Cat, t1Item, CFrame.new(seg.t1X, seg.t1Y, seg.zCenter + rng:NextNumber(-6.5, 6.5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.92, 1.24))
				if segIdx % 2 == 1 then
					spawnAsset("Bushes", pickNext("bushT1", bushes), CFrame.new(seg.t1X - sideSign * rng:NextNumber(2.8, 5.0), seg.t1Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.2))
				end
			end

			if not onChute then
				if segIdx % 4 == 0 then
					spawnAsset("Ruins", "AncientSandstoneArch", CFrame.new(seg.t2X, seg.t2Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.05, 1.22))
				else
					local t2Item = pickNext("t2", floraTop)
					local t2Cat = if string.find(t2Item, "Cactus", 1, true) then "Cacti" else "Trees"
					spawnAsset(t2Cat, t2Item, CFrame.new(seg.t2X, seg.t2Y, seg.zCenter + rng:NextNumber(-6.5, 6.5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.02, 1.3))
				end
			end
			if segIdx % 3 == 2 then
				spawnAsset("Rocks", pickNext("rockT2", rocks), CFrame.new(seg.t2X - sideSign * 4.0, seg.t2Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.3))
			end

			if segIdx % 2 == 1 then
				spawnAsset("Cacti", "TallSaguaroCactus", CFrame.new(seg.t3X, seg.t3Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.16, 1.42))
			else
				spawnAsset("TerrainProps", "SandstoneCliffs", CFrame.new(seg.t3X, seg.t3Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.08, 1.32))
			end

			if segIdx % 2 == 0 then
				task.wait()
			end
		end
	end
end

local function populateAlpinePeaksDecor(
	propsFolder: Folder,
	biome: any,
	segMap: { [number]: { TerraceSeg } },
	builder: any,
	rng: Random,
	crateCoordsOverride: { Vector3 }?,
	winterBuilderOverride: any?
)
	local wbab = winterBuilderOverride or WinterBiomeAssetBuilder
	wbab.EnsureLibrary()

	local biomeModel = propsFolder.Parent
	local crateCoords = crateCoordsOverride or collectPineWoodsCrates(biomeModel, biome)

	placeDecorModel(builder.BuildBiomeHorizonArchway(CFrame.new(0, 0.25, biome.zStart + 10), 1.0, propsFolder, "AlpinePeaks"), propsFolder)

	-- Collect live or canonical GlacierIcePool rectangles (26x36 centered at X = +/-38)
	local icePools: { { x: number, z: number } } = {}
	local terrainGroup = if biomeModel then biomeModel:FindFirstChild("BlockyTerrain") else nil
	if terrainGroup then
		for _, ch in ipairs(terrainGroup:GetChildren()) do
			if ch:IsA("BasePart") and (ch.Name == "GlacierIcePool" or ch.Name == "GlacierIcePoolSurface") then
				table.insert(icePools, { x = ch.Position.X, z = ch.Position.Z })
			end
		end
	end
	if #icePools == 0 then
		icePools = {
			{ x = 38, z = 1248 },
			{ x = -38, z = 1334 },
			{ x = 38, z = 1420 },
			{ x = -38, z = 1506 },
			{ x = 38, z = 1592 },
		}
	end

	local function isInIcePool(x: number, z: number, pad: number): boolean
		for _, ip in ipairs(icePools) do
			if math.abs(x - ip.x) < (13 + pad) and math.abs(z - ip.z) < (18 + pad) then
				return true
			end
		end
		return false
	end

	local function isNearCrate(x: number, z: number, minDist: number): boolean
		local minSq = minDist * minDist
		for _, c in ipairs(crateCoords) do
			local dx = x - c.X
			local dz = z - c.Z
			if dx * dx + dz * dz < minSq then
				return true
			end
		end
		return false
	end

	local heroSpots: { Vector3 } = {}
	local function isNearHero(x: number, z: number, minDist: number): boolean
		local minSq = minDist * minDist
		for _, h in ipairs(heroSpots) do
			local dx = x - h.X
			local dz = z - h.Z
			if dx * dx + dz * dz < minSq then
				return true
			end
		end
		return false
	end

	local function findSafeGroundX(prefX: number, z: number, sideSign: number, minCrateDist: number): number?
		for _, shift in ipairs({ 0, -4 * sideSign, 4 * sideSign, -7 * sideSign, 7 * sideSign }) do
			local candX = math.clamp(math.abs(prefX + shift), 24, 46) * sideSign
			if not isInIcePool(candX, z, 2.5) and not isNearCrate(candX, z, minCrateDist) and not isNearHero(candX, z, 8.5) then
				return candX
			end
		end
		return nil
	end

	local function spawnAsset(category: string, assetName: string, cframe: CFrame, scale: number?): Model
		return wbab.SpawnFromLibrary(category, assetName, cframe, scale, propsFolder)
	end

	local allTrees = {
		"LargeSnowPineTree",
		"MediumSnowPineTree",
		"SmallSnowPineTree",
		"FrostedSpruceTree",
		"FrozenDeadTree",
		"TwistedWinterTree",
		"SnowCoveredOakTree",
	}
	local allBushes = { "SnowCoveredBush", "FrozenGreenBush", "SmallSnowCoveredShrubs" }
	local allPlants = { "SmallFrostFern", "WinterGrass", "PurpleFrostFlowers", "BlueCrystalPlants", "FrozenReeds" }
	local allRocks = { "SnowCoveredBoulder", "FrozenRockFormation", "FrozenCliffRocks", "SmallIceRocks" }
	local allCrystals = { "IceSpikes", "BlueIceCrystalCluster" }
	local terrainProps = { "SnowMounds", "SnowCoveredFallenLogs" }
	local extraDecor = {
		"WoodenCrates",
		"FrozenWoodenBarrels",
		"SnowCoveredSignposts",
		"WoodenFences",
		"FrozenBenches",
		"SmallSnowCoveredWagons",
		"DecorativeIceSculptures",
		"Snowman",
	}
	local roadsideFixtures = { "WoodenWinterLantern", "WoodenFences", "SnowCoveredSignposts", "FrozenBenches" }

	local cursors: { [string]: number } = {}
	local function pickNext(key: string, list: { string }): string
		local idx = ((cursors[key] or 0) % #list) + 1
		cursors[key] = idx
		return list[idx]
	end

	local function spawnWinterCluster(cx: number, cy: number, cz: number, sideSign: number, includeDecor: boolean)
		local bx = cx + rng:NextNumber(-3.8, 3.8)
		local bz = cz + rng:NextNumber(-3.8, 3.8)
		if math.abs(bx) >= 21.5 and math.abs(bx) <= 48 and not isInIcePool(bx, bz, 0.5) and not isNearCrate(bx, bz, 5.2) then
			if rng:NextNumber() < 0.65 then
				spawnAsset("Bushes", pickNext("bush", allBushes), CFrame.new(bx, cy, bz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.86, 1.2))
			else
				spawnAsset("IceCrystals", pickNext("crys", allCrystals), CFrame.new(bx, cy, bz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.84, 1.12))
			end
		end

		local px = cx + rng:NextNumber(-4.2, 4.2)
		local pz = cz + rng:NextNumber(-4.2, 4.2)
		if math.abs(px) >= 21.2 and math.abs(px) <= 48 and not isInIcePool(px, pz, 0.5) and not isNearCrate(px, pz, 4.8) then
			spawnAsset("Plants", pickNext("plant", allPlants), CFrame.new(px, cy, pz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.24))
		end

		local rx = cx - sideSign * rng:NextNumber(1.8, 3.6)
		local rz = cz + rng:NextNumber(-3.4, 3.4)
		if math.abs(rx) >= 22 and math.abs(rx) <= 48 and not isInIcePool(rx, rz, 0.5) and not isNearCrate(rx, rz, 5.4) then
			if includeDecor then
				spawnAsset("TerrainProps", pickNext("tprop", terrainProps), CFrame.new(rx, cy, rz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.86, 1.15))
			else
				spawnAsset("Rocks", pickNext("rock", allRocks), CFrame.new(rx, cy, rz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.82, 1.14))
			end
		end
	end

	-- 1. Dress Existing 5 GlacierIcePools (Shore Edges, Frozen Reeds, Bridges & Rivers)
	for poolIdx, ip in ipairs(icePools) do
		local sideSign = if ip.x < 0 then -1 else 1
		local bankSpots = {
			{ x = ip.x - sideSign * 7, z = ip.z - 19, cat = "Trees", name = "FrostedSpruceTree", sc = 1.18 },
			{ x = ip.x + sideSign * 6, z = ip.z + 19, cat = "Trees", name = "SmallSnowPineTree", sc = 1.12 },
		}
		for _, bs in ipairs(bankSpots) do
			if math.abs(bs.x) >= 23 and not isNearCrate(bs.x, bs.z, 9.5) then
				spawnAsset(bs.cat, bs.name, CFrame.new(bs.x, 0, bs.z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), bs.sc)
				table.insert(heroSpots, Vector3.new(bs.x, 0, bs.z))
			end
		end

		local edgeYaw = math.rad(if sideSign == -1 then 90 else -90)
		local edgeZ = ip.z + (if poolIdx == 5 then 8 else -7)
		if not isNearCrate(ip.x - sideSign * 12.0, edgeZ, 6.5) then
			spawnAsset("WaterFeatures", "SnowCoveredWaterEdges", CFrame.new(ip.x - sideSign * 12.0, 0.14, edgeZ) * CFrame.Angles(0, edgeYaw, 0), 1.05)
		end

		for _, dz in ipairs({ -5, 6 }) do
			local rx = ip.x - sideSign * 10.5
			local rz = ip.z + dz
			if not isNearCrate(rx, rz, 5.5) then
				spawnAsset("Plants", "FrozenReeds", CFrame.new(rx, 0.14, rz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.18))
			end
		end
	end

	-- Exact Glacier Bridges & Animated FrozenRiverSections
	spawnAsset("WaterFeatures", "IceBridges", CFrame.new(38, 0.2, 1420), 1.24)
	table.insert(heroSpots, Vector3.new(38, 0, 1420))
	spawnAsset("WaterFeatures", "IceBridges", CFrame.new(-36, 0.2, 1506), 1.24)
	table.insert(heroSpots, Vector3.new(-36, 0, 1506))
	spawnAsset("WaterFeatures", "FrozenRiverSections", CFrame.new(-26.5, 0.14, 1506) * CFrame.Angles(0, math.rad(-90), 0), 0.92)
	table.insert(heroSpots, Vector3.new(-26.5, 0, 1506))
	spawnAsset("WaterFeatures", "IceBridges", CFrame.new(35, 0.2, 1592), 1.24)
	table.insert(heroSpots, Vector3.new(35, 0, 1592))
	spawnAsset("WaterFeatures", "FrozenRiverSections", CFrame.new(26.5, 0.14, 1592) * CFrame.Angles(0, math.rad(90), 0), 0.92)
	table.insert(heroSpots, Vector3.new(26.5, 0, 1592))

	-- EnvironmentalEffects Across the 4 Sub-Areas (Snowfall, Ice Sparkles, Frost Aura, Wind Drift)
	spawnAsset("EnvironmentalEffects", "SnowfallEmitter", CFrame.new(-28, 0, 1292), 1.0)
	spawnAsset("EnvironmentalEffects", "SnowfallEmitter", CFrame.new(24, 0, 1520), 1.0)
	spawnAsset("EnvironmentalEffects", "FloatingIceSparkles", CFrame.new(32, 0, 1358), 1.1)
	spawnAsset("EnvironmentalEffects", "FloatingIceSparkles", CFrame.new(-34, 0, 1398), 1.1)
	spawnAsset("EnvironmentalEffects", "GlowingFrostAura", CFrame.new(-34, 0, 1368), 1.08)
	spawnAsset("EnvironmentalEffects", "GlowingFrostAura", CFrame.new(34, 0, 1410), 1.08)
	spawnAsset("EnvironmentalEffects", "SnowWindDrift", CFrame.new(-26, 0, 1582), 1.05)
	spawnAsset("EnvironmentalEffects", "SnowWindDrift", CFrame.new(28, 0, 1624), 1.05)

	-- 2. Curated 4 Winter Sub-Areas (Snowy Forest, Crystal Valley, Frozen Kingdom, Frozen Lake)
	local heroLandmarks = {
		-- Area 1: Snowy Forest (Z = 1200..1315)
		{ cat = "TerrainProps", name = "SnowCoveredFallenLogs", x = -34, z = 1244, yaw = 32, sc = 1.1, side = -1 },
		{ cat = "Decorations", name = "Snowman", x = -27, z = 1254, yaw = 72, sc = 1.18, side = -1 },
		{ cat = "Decorations", name = "WinterCampfire", x = -29, z = 1262, yaw = 0, sc = 1.08, side = -1 },
		{ cat = "Structures", name = "SmallAbandonedWatchtower", x = -38, z = 1272, yaw = 22, sc = 1.14, side = -1 },
		{ cat = "Decorations", name = "SmallSnowCoveredWagons", x = -34, z = 1290, yaw = 36, sc = 1.06, side = -1 },
		{ cat = "WaterFeatures", name = "FrozenWaterfall", x = 38, z = 1296, yaw = -90, sc = 1.36, side = 1 },
		-- Area 2: Crystal Valley (Z = 1315..1430)
		{ cat = "IceCrystals", name = "LargeCrystalFormation", x = 40, z = 1352, yaw = -20, sc = 1.2, side = 1 },
		{ cat = "IceCrystals", name = "LargeCrystalFormation", x = -40, z = 1372, yaw = 24, sc = 1.18, side = -1 },
		{ cat = "WaterFeatures", name = "IceCaveEntrance", x = 39, z = 1384, yaw = -90, sc = 1.12, side = 1 },
		{ cat = "WaterFeatures", name = "BlueIceCrystalPonds", x = -40, z = 1412, yaw = 74, sc = 1.08, side = -1 },
		-- Area 3: Frozen Kingdom (Z = 1430..1545)
		{ cat = "Structures", name = "FrozenTempleEntrance", x = -39, z = 1436, yaw = 90, sc = 1.14, side = -1 },
		{ cat = "Ruins", name = "SnowCoveredStoneWalls", x = 37, z = 1448, yaw = -78, sc = 1.1, side = 1 },
		{ cat = "Structures", name = "FrozenCastleDecoration", x = 38, z = 1468, yaw = -22, sc = 1.14, side = 1 },
		{ cat = "Decorations", name = "WinterCampfire", x = 30, z = 1476, yaw = 0, sc = 1.06, side = 1 },
		{ cat = "Ruins", name = "AncientSnowRuins", x = 38, z = 1522, yaw = -68, sc = 1.08, side = 1 },
		{ cat = "Structures", name = "FrozenStoneGate", x = 38, z = 1544, yaw = -24, sc = 1.12, side = 1 },
		-- Area 4: Frozen Lake (Z = 1545..1650)
		{ cat = "Ruins", name = "AncientFrozenStoneArch", x = -30, z = 1556, yaw = 26, sc = 1.06, side = -1 },
		{ cat = "Ruins", name = "BrokenIcePillars", x = 29, z = 1560, yaw = -24, sc = 1.08, side = 1 },
		{ cat = "Structures", name = "IceMonument", x = -39, z = 1568, yaw = 18, sc = 1.16, side = -1 },
		{ cat = "WaterFeatures", name = "FrozenWaterfall", x = -38, z = 1594, yaw = 90, sc = 1.34, side = -1 },
		{ cat = "Decorations", name = "DecorativeIceSculptures", x = 34, z = 1618, yaw = -32, sc = 1.12, side = 1 },
		{ cat = "WaterFeatures", name = "FrozenLake", x = -39, z = 1636, yaw = 76, sc = 1.06, side = -1 },
		{ cat = "WaterFeatures", name = "SmallIcePond", x = 36, z = 1634, yaw = -70, sc = 1.08, side = 1 },
	}
	for idx, hl in ipairs(heroLandmarks) do
		local gx = findSafeGroundX(hl.x, hl.z, hl.side, 10.2)
		if gx then
			spawnAsset(hl.cat, hl.name, CFrame.new(gx, 0, hl.z) * CFrame.Angles(0, math.rad(hl.yaw), 0), hl.sc)
			table.insert(heroSpots, Vector3.new(gx, 0, hl.z))
			local dX = gx - hl.side * 5.8
			local dZ = hl.z + (if idx % 2 == 0 then 5.2 else -5.2)
			if math.abs(dX) >= 22 and not isInIcePool(dX, dZ, 1.5) and not isNearCrate(dX, dZ, 5.8) then
				spawnAsset("Decorations", pickNext("heroDecor", extraDecor), CFrame.new(dX, 0, dZ) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.12))
			end
			spawnWinterCluster(gx - hl.side * 3.2, 0, hl.z, hl.side, idx % 2 == 1)
		end
	end

	-- 3. Non-Uniform Roadside Warm Lanterns, Fences, Signposts, Benches & Snow Flora Pockets
	local alpineRoadScale = math.clamp((biome.zEnd - biome.zStart) / 480, 1.0, 1.75)
	for _, sideSign in ipairs({ -1, 1 }) do
		local z = biome.zStart + rng:NextNumber(22, 30)
		while z <= biome.zEnd - 18 do
			local lx = sideSign * 21.4
			local placeZ = z
			if isNearCrate(lx, placeZ, 6.2) then
				placeZ += 8.5
			end
			if placeZ <= biome.zEnd - 16 and not isNearCrate(lx, placeZ, 6.2) then
				local fixName = pickNext("road_" .. tostring(sideSign), roadsideFixtures)
				local yaw = if sideSign == -1 then 0 else math.pi
				spawnAsset("Decorations", fixName, CFrame.new(lx, 0.2, placeZ) * CFrame.Angles(0, yaw, 0), rng:NextNumber(0.88, 0.98))

				local pocketX = sideSign * rng:NextNumber(23.0, 25.2)
				if not isInIcePool(pocketX, placeZ + 3.0, 0.5) and not isNearCrate(pocketX, placeZ + 3.0, 5.2) then
					if rng:NextNumber() < 0.45 then
						spawnAsset("Bushes", pickNext("roadBush", allBushes), CFrame.new(pocketX, 0, placeZ + 3.0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.86, 1.16))
					else
						spawnAsset("Plants", pickNext("roadPlant", allPlants), CFrame.new(pocketX, 0, placeZ + 3.0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.2))
					end
				end
				if not isInIcePool(pocketX, placeZ - 3.4, 0.5) and not isNearCrate(pocketX, placeZ - 3.4, 5.2) then
					if rng:NextNumber() < 0.42 then
						spawnAsset("IceCrystals", pickNext("roadCrys", allCrystals), CFrame.new(pocketX, 0, placeZ - 3.4) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.84, 1.12))
					else
						spawnAsset("Rocks", pickNext("roadRock", allRocks), CFrame.new(pocketX, 0, placeZ - 3.4) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.76, 1.06))
					end
				end
			end
			z += rng:NextNumber(40, 58) * alpineRoadScale
		end
	end

	-- 4. Mid-Flank Groves & 3-Tier Terrace Skyline (17 segments/side)
	for _, sideSign in ipairs({ -1, 1 }) do
		for segIdx, seg in ipairs(segMap[sideSign]) do
			local fz = seg.zCenter + rng:NextNumber(-7.5, 7.5)
			local fx = sideSign * rng:NextNumber(26, 44)
			if not isInIcePool(fx, fz, 2.0) and not isNearHero(fx, fz, 8.8) and not isNearCrate(fx, fz, 10.0) then
				if rng:NextNumber() < 0.58 then
					spawnAsset("Trees", pickNext("midTree", allTrees), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.92, 1.2))
				elseif rng:NextNumber() < 0.78 then
					spawnAsset("IceCrystals", pickNext("midCrys", allCrystals), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.92, 1.22))
				else
					spawnAsset("Rocks", pickNext("midRock", allRocks), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.18))
				end
				spawnWinterCluster(fx, 0, fz, sideSign, segIdx % 2 == 0)
			elseif rng:NextNumber() < 0.5 then
				local fxAlt = sideSign * rng:NextNumber(22.5, 26)
				if not isInIcePool(fxAlt, fz, 1.0) and not isNearHero(fxAlt, fz, 7.5) and not isNearCrate(fxAlt, fz, 5.5) then
					spawnWinterCluster(fxAlt, 0, fz, sideSign, segIdx % 2 == 1)
				end
			end

			-- Tier 1..3 Skyline (avoiding TerraceWaterfall chutes at segIdx == 5/-1 and segIdx == 12/1)
			local onChute = (sideSign == -1 and segIdx == 5) or (sideSign == 1 and segIdx == 12)
			if not onChute then
				spawnAsset("Trees", pickNext("t1Tree", allTrees), CFrame.new(seg.t1X, seg.t1Y, seg.zCenter + rng:NextNumber(-6.5, 6.5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.92, 1.22))
				if segIdx % 2 == 1 then
					spawnAsset("Bushes", pickNext("t1Bush", allBushes), CFrame.new(seg.t1X - sideSign * rng:NextNumber(2.8, 5.0), seg.t1Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.16))
				end

				if segIdx % 5 == 0 then
					spawnAsset("IceCrystals", "LargeCrystalFormation", CFrame.new(seg.t2X, seg.t2Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.05, 1.24))
				elseif segIdx % 4 == 2 then
					spawnAsset("Ruins", "AncientFrozenStoneArch", CFrame.new(seg.t2X, seg.t2Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.02, 1.18))
				else
					spawnAsset("Trees", pickNext("t2Tree", allTrees), CFrame.new(seg.t2X, seg.t2Y, seg.zCenter + rng:NextNumber(-6.5, 6.5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.02, 1.26))
				end
			end

			if segIdx % 3 == 1 then
				spawnAsset("Rocks", pickNext("t2Rock", allRocks), CFrame.new(seg.t2X - sideSign * 4.0, seg.t2Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.24))
			end

			if segIdx % 3 == 0 then
				spawnAsset("Rocks", "FrozenCliffRocks", CFrame.new(seg.t3X, seg.t3Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.06, 1.28))
			elseif segIdx % 2 == 1 then
				spawnAsset("Trees", pickNext("t3Tree", allTrees), CFrame.new(seg.t3X, seg.t3Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.12, 1.32))
			else
				spawnAsset("TerrainProps", "SnowMounds", CFrame.new(seg.t3X, seg.t3Y, seg.zCenter + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.06, 1.26))
			end

			if segIdx % 2 == 0 then
				task.wait()
			end
		end
	end
end

local function populateVolcanicJungleDecor(
	propsFolder: Folder,
	biome: any,
	segMap: { [number]: { TerraceSeg } },
	builder: any,
	rng: Random,
	crateCoordsOverride: { Vector3 }?,
	lavaBuilderOverride: any?
)
	local lbab = lavaBuilderOverride or LavaBiomeAssetBuilder
	lbab.EnsureLibrary()

	local biomeModel = propsFolder.Parent
	local crateCoords = crateCoordsOverride or collectPineWoodsCrates(biomeModel, biome)

	local patrolCoords: { Vector3 } = {
		Vector3.new(-30, 3, biome.zStart + (biome.zEnd - biome.zStart) * 0.25),
		Vector3.new(30, 3, biome.zStart + (biome.zEnd - biome.zStart) * 0.45),
		Vector3.new(-28, 3, biome.zStart + (biome.zEnd - biome.zStart) * 0.70),
		Vector3.new(28, 3, biome.zStart + (biome.zEnd - biome.zStart) * 0.85),
	}
	if biomeModel then
		local patrol = biomeModel:FindFirstChild("PoacherPatrol")
		if patrol then
			local liveWps: { Vector3 } = {}
			for _, wp in ipairs(patrol:GetChildren()) do
				if wp:IsA("BasePart") then
					table.insert(liveWps, wp.Position)
				end
			end
			if #liveWps > 0 then
				patrolCoords = liveWps
			end
		end
	end

	-- Collect live or canonical FlankLavaChannels (24x48 centered at X = +/-36)
	local lavaChannels: { { x: number, z: number } } = {}
	local terrainGroup = if biomeModel then biomeModel:FindFirstChild("BlockyTerrain") else nil
	if terrainGroup then
		for _, ch in ipairs(terrainGroup:GetChildren()) do
			if ch:IsA("BasePart") and ch.Name == "FlankLavaChannel" then
				table.insert(lavaChannels, { x = ch.Position.X, z = ch.Position.Z })
			end
		end
	end
	if #lavaChannels == 0 then
		for z = biome.zStart + 50, biome.zEnd - 50, 82 do
			table.insert(lavaChannels, { x = -36, z = z })
			table.insert(lavaChannels, { x = 36, z = z })
		end
	end

	local function isInLavaChannel(x: number, z: number, pad: number): boolean
		for _, lc in ipairs(lavaChannels) do
			if math.abs(x - lc.x) < (12 + pad) and math.abs(z - lc.z) < (24 + pad) then
				return true
			end
		end
		return false
	end

	local function isNearBlockedSpot(x: number, z: number, minCrateDist: number): boolean
		local minCSq = minCrateDist * minCrateDist
		for _, c in ipairs(crateCoords) do
			local dx = x - c.X
			local dz = z - c.Z
			if dx * dx + dz * dz < minCSq then
				return true
			end
		end
		for _, wp in ipairs(patrolCoords) do
			local dx = x - wp.X
			local dz = z - wp.Z
			if dx * dx + dz * dz < 25 then
				return true
			end
		end
		return false
	end

	local function spawnAsset(category: string, assetName: string, cframe: CFrame, scale: number?): Model
		return lbab.SpawnFromLibrary(category, assetName, cframe, scale, propsFolder)
	end

	local cursors: { [string]: number } = {}
	local function pickNext(key: string, list: { string }): string
		local idx = ((cursors[key] or 0) % #list) + 1
		cursors[key] = idx
		return list[idx]
	end

	local lenZ = biome.zEnd - biome.zStart
	local archZ1 = biome.zStart + 20
	local archZ2 = biome.zStart + math.floor(lenZ * 0.54)

	-- 1. Hero Volcanic Lava Archways framing the Main Pathway (clear width 33+, clear height 14+)
	spawnAsset("VolcanicRocks", "VolcanicLavaArch", CFrame.new(0, 0.25, archZ1), 1.0)
	spawnAsset("VolcanicRocks", "VolcanicLavaArch", CFrame.new(0, 0.25, archZ2), 0.96)

	-- 2. Outer Flank Landmarks (well clear of central road, CrateSpawns & FlankLavaChannels)
	local gateZ = biome.zStart + lenZ * 0.30
	local craterZ = biome.zStart + lenZ * 0.64
	local monoZ = biome.zStart + lenZ * 0.58
	placeDecorModel(builder.BuildVolcanicBasaltGateRuin(CFrame.new(-36, 0, gateZ) * CFrame.Angles(0, math.rad(18), 0), 1.28, propsFolder), propsFolder)
	placeDecorModel(builder.BuildVolcanoCraterLandmark(CFrame.new(-44, 0, craterZ), 1.32, propsFolder), propsFolder)
	placeDecorModel(builder.BuildObsidianMonolithRuins(CFrame.new(41, 0, monoZ) * CFrame.Angles(0, math.rad(-22), 0), 1.28, propsFolder), propsFolder)

	-- 3. Modular Pathway Edge Tiles & Borders (70% Dark Basalt / 20% Flora+Crystal / 10% Lava Cracks)
	-- Placed cleanly on outer road edge (|X| = 16.0..19.2), keeping central |X| < 15.5 unobstructed!
	local volcRoadScale = math.clamp(lenZ / 520, 1.0, 1.8)
	local curbStep = math.round(18 * volcRoadScale)
	local vigStep = math.round(26 * volcRoadScale)
	local pathCurbIdx = 0
	for z = biome.zStart + 28, biome.zEnd - 24, curbStep do
		if math.abs(z - archZ1) >= 8 and math.abs(z - archZ2) >= 8 then
			pathCurbIdx += 1
			for _, side in ipairs({ -1, 1 }) do
				local roll = (pathCurbIdx + (if side > 0 then 2 else 0)) % 7
				local borderX = side * 18.4
				local shoulderTileX = side * 15.8
				local yaw = if side < 0 then 0 else math.pi
				if roll == 0 then
					spawnAsset("PathAssets", "LavaEdgePiece", CFrame.new(borderX, 0.24, z) * CFrame.Angles(0, yaw, 0), 0.95)
				elseif roll == 1 or roll == 3 or roll == 5 then
					spawnAsset("PathAssets", "RaisedStoneBorder", CFrame.new(borderX, 0.24, z) * CFrame.Angles(0, yaw, 0), 0.95)
				elseif roll == 2 then
					spawnAsset("PathAssets", "BrokenStonePavement", CFrame.new(borderX + side * 0.6, 0.24, z) * CFrame.Angles(0, yaw, 0), 0.85)
				elseif roll == 4 then
					spawnAsset("PathAssets", "CrackedVolcanicStoneTile", CFrame.new(shoulderTileX, 0.43, z), 0.52)
				else
					local tileName = if pathCurbIdx % 3 == 0 then "LavaCrackTile" else "DarkBasaltPathTile"
					spawnAsset("PathAssets", tileName, CFrame.new(shoulderTileX, 0.43, z), 0.52)
				end
			end
		end
	end

	-- 4. Alternating Main Pathway Roadside Vignettes (X = ±20.5 .. ±24.8, zero clutter, strong volcanic rhythm)
	local crystalColors = { "RedMagmaCrystal", "OrangeGlowingCrystal", "MagentaMagmaCrystal" }
	local midRocks = { "SmallVolcanicRock", "MediumBasaltFormation", "LavaCrackedRock" }
	local roadsideProps = { "WoodenCrate", "WoodenBarrel", "VolcanicWarningSign", "SmallVolcanicProps" }

	local vigIdx = 0
	for z = biome.zStart + 38, biome.zEnd - 26, vigStep do
		if math.abs(z - archZ1) >= 10 and math.abs(z - archZ2) >= 10 then
			vigIdx += 1
			for _, side in ipairs({ -1, 1 }) do
				local vz = z + (if side > 0 then 12 else 0)
				local edgeX = side * 20.8
				local outerX = side * 23.6
				local inwardYaw = if side < 0 then math.rad(90) else math.rad(-90)
				local roadFaceYaw = if side < 0 then math.rad(180) else 0
				local pat = (vigIdx + (if side > 0 then 1 else 0)) % 4

				if not isNearBlockedSpot(edgeX, vz, 6.2) then
					if pat == 0 then
						-- Focal Red Paw Banner + Fence + Glowing Crystal Cluster
						spawnAsset("DecorativeObjects", "RedPawBannerPost", CFrame.new(edgeX, 0.25, vz) * CFrame.Angles(0, roadFaceYaw, 0), 0.92)
						if not isNearBlockedSpot(edgeX, vz + 6.5, 6.8) then
							spawnAsset("DecorativeObjects", "DarkWoodenFence", CFrame.new(edgeX, 0.22, vz + 6.5) * CFrame.Angles(0, inwardYaw, 0), 0.92)
						end
						if not isNearBlockedSpot(outerX, vz - 4.2, 5.2) then
							spawnAsset("Crystals", "SmallCrystalCluster", CFrame.new(outerX, 0.20, vz - 4.2) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), 1.0)
						end
					elseif pat == 1 then
						-- Warm Lantern Post + Basalt Formation + Dark Red Bush
						spawnAsset("DecorativeObjects", "VolcanicLanternPost", CFrame.new(edgeX, 0.25, vz), 0.96)
						if not isNearBlockedSpot(outerX, vz + 4.0, 5.8) then
							spawnAsset("VolcanicRocks", pickNext("rRock", midRocks), CFrame.new(outerX, 0.15, vz + 4.0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), 0.92)
						end
						if not isNearBlockedSpot(edgeX, vz - 3.8, 5.0) then
							spawnAsset("Vegetation", "DarkRedBush", CFrame.new(edgeX, 0.20, vz - 3.8) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), 0.88)
						end
					elseif pat == 2 then
						-- Dark Wooden Fence + Dead Tree + Red/Orange Crystal + Crates/Cones
						if not isNearBlockedSpot(edgeX, vz, 6.8) then
							spawnAsset("DecorativeObjects", "DarkWoodenFence", CFrame.new(edgeX, 0.22, vz) * CFrame.Angles(0, inwardYaw, 0), 0.95)
						end
						if not isNearBlockedSpot(outerX, vz - 2.5, 6.2) then
							spawnAsset("Vegetation", "DeadVoxelTree", CFrame.new(outerX, 0.15, vz - 2.5) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.92, 1.12))
						end
						if not isNearBlockedSpot(edgeX + side * 1.4, vz + 4.2, 5.4) then
							spawnAsset("Crystals", pickNext("rCrys", crystalColors), CFrame.new(edgeX + side * 1.4, 0.18, vz + 4.2) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), 0.85)
						end
						if not isNearBlockedSpot(edgeX, vz - 4.4, 5.0) then
							spawnAsset("DecorativeObjects", pickNext("rProp", roadsideProps), CFrame.new(edgeX, 0.24, vz - 4.4) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), 0.95)
						end
					else
						-- Stone Pillar / Banner Wall Post + Low Plant + Magma Vent / Stepping Stones
						local pillarOrBan = if vigIdx % 2 == 0 then "BasaltStonePillar" else "VolcanicBannerWallPost"
						spawnAsset("DecorativeObjects", pillarOrBan, CFrame.new(edgeX, 0.24, vz) * CFrame.Angles(0, inwardYaw, 0), 0.92)
						if not isNearBlockedSpot(outerX, vz + 3.8, 5.8) then
							local ventOrRock = if vigIdx % 3 == 0 then "SmallMagmaVent" else "SmallVolcanicRock"
							spawnAsset("VolcanicRocks", ventOrRock, CFrame.new(outerX, 0.15, vz + 3.8) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), 0.92)
						end
						if not isNearBlockedSpot(edgeX, vz - 3.6, 4.8) then
							spawnAsset("Vegetation", "SmallRedVolcanicPlant", CFrame.new(edgeX, 0.22, vz - 3.6), 0.96)
						end
					end
				end
			end
		end
	end

	-- 5. Dress FlankLavaChannels with clean Basalt SteppingStones & Shoreline Crystal Spires
	for lcIdx, lc in ipairs(lavaChannels) do
		local side = if lc.x < 0 then -1 else 1
		local bankX = lc.x - side * 12.6
		local bankZ = lc.z + (if lcIdx % 2 == 0 then -8 else 8)
		if not isNearBlockedSpot(bankX, bankZ, 4.5) then
			spawnAsset("PathAssets", "SteppingStones", CFrame.new(bankX, 0.12, bankZ) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), 1.0)
		end
		local shoreRockZ = lc.z + (if lcIdx % 2 == 0 then 14 else -14)
		if not isNearBlockedSpot(bankX, shoreRockZ, 5.2) then
			spawnAsset("Crystals", if lcIdx % 2 == 0 then "OrangeGlowingCrystal" else "RedMagmaCrystal", CFrame.new(bankX, 0.12, shoreRockZ), 0.92)
		end
	end

	-- 6. Midground & 3-Tier Volcanic Terrace Skyline
	local allRocks = { "MediumBasaltFormation", "LargeVolcanicBoulder", "LayeredRockCluster", "LavaCrackedRock", "SmallMagmaVent" }
	local allVeg = { "DeadVoxelTree", "TallDeadVolcanicTree", "DarkRedBush", "ScatteredDeadBranches" }
	local allCrystals = { "RedMagmaCrystal", "OrangeGlowingCrystal", "LargeCrystalFormation" }

	for _, sideSign in ipairs({ -1, 1 }) do
		for i, seg in ipairs(segMap[sideSign]) do
			local skipHero = (sideSign == -1 and (math.abs(seg.zCenter - gateZ) < 16 or math.abs(seg.zCenter - craterZ) < 20))
				or (sideSign == 1 and math.abs(seg.zCenter - monoZ) < 18)

			if not skipHero then
				local fx = sideSign * rng:NextNumber(27, 46)
				local fz = seg.zCenter + rng:NextNumber(-7, 7)
				if not isInLavaChannel(fx, fz, 1.5) and not isNearBlockedSpot(fx, fz, 6.5) then
					if i % 3 == 0 then
						spawnAsset("VolcanicRocks", pickNext("fgRock", allRocks), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.92, 1.18))
					elseif i % 3 == 1 then
						spawnAsset("Vegetation", pickNext("fgVeg", allVeg), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.20))
					else
						spawnAsset("Crystals", pickNext("fgCry", allCrystals), CFrame.new(fx, 0, fz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.12))
					end
				end
			end

			-- Tier 1..3 Skyline Silhouettes (70% basalt / 20% crystal-flora / 10% lava cascade)
			local t1Asset = if i % 4 == 0 then pickNext("t1Rock", allRocks) else pickNext("t1Veg", { "DeadVoxelTree", "DarkRedBush", "TallDeadVolcanicTree" })
			local t1Cat = if i % 4 == 0 then "VolcanicRocks" else "Vegetation"
			spawnAsset(t1Cat, t1Asset, CFrame.new(seg.t1X, seg.t1Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.96, 1.24))

			local t2Rot = if sideSign < 0 then math.rad(90) else math.rad(-90)
			if i % 6 == 0 then
				spawnAsset("VolcanicRocks", "LavaCascadeRock", CFrame.new(seg.t2X, seg.t2Y, seg.zCenter) * CFrame.Angles(0, t2Rot, 0), 1.08)
			elseif i % 4 == 2 then
				spawnAsset("Crystals", "LargeCrystalFormation", CFrame.new(seg.t2X, seg.t2Y, seg.zCenter + rng:NextNumber(-4, 4)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.0, 1.22))
			else
				spawnAsset("VolcanicRocks", pickNext("t2Rock", { "LargeVolcanicBoulder", "LayeredRockCluster", "LavaCrackedRock" }), CFrame.new(seg.t2X, seg.t2Y, seg.zCenter + rng:NextNumber(-4, 4)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.05, 1.32))
			end

			if i % 2 == 0 then
				local t3Cat = if i % 4 == 0 then "Vegetation" else "VolcanicRocks"
				local t3Name = if i % 4 == 0 then "TallDeadVolcanicTree" else "LayeredRockCluster"
				spawnAsset(t3Cat, t3Name, CFrame.new(seg.t3X, seg.t3Y, seg.zCenter + rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.15, 1.38))
			end
		end
	end
end

-- ============================================================================
-- MAIN BUILDER ENTRY POINT
-- ============================================================================

function BlockyMapBiomeGenerator.Build(worldFolder: Folder, builderOverride: any?): Folder
	local builder = builderOverride or DefaultBuilder
	builder.EnsureClassicStudsVariant()
	builder.ApplyReferenceLighting()

	if not worldFolder:FindFirstChild("BrushedDecor") then
		local brushed = Instance.new("Folder")
		brushed.Name = "BrushedDecor"
		brushed.Parent = worldFolder
	end

	local skyFolder = worldFolder:FindFirstChild("SkyIslands")
	if not skyFolder then
		skyFolder = Instance.new("Folder")
		skyFolder.Name = "SkyIslands"
		skyFolder.Parent = worldFolder
	end
	for _, ch in ipairs(skyFolder:GetChildren()) do
		if string.sub(ch.Name, 1, 15) == "BiomeSkyIsland_" or ch.Name == "ColossalHorizonVolcano" then
			ch:Destroy()
		end
	end

	local existing = worldFolder:FindFirstChild("Biomes")
	if existing then
		existing:Destroy()
	end

	local biomesFolder = Instance.new("Folder")
	biomesFolder.Name = "Biomes"
	biomesFolder.Parent = worldFolder

	local rng = Random.new(42069)
	local mapWidth = 220

	for _, biome in ipairs(BiomeConfig) do
		local biomeModel = Instance.new("Folder")
		biomeModel.Name = biome.id
		biomeModel:SetAttribute("BiomeId", biome.id)
		biomeModel:SetAttribute("ZStart", biome.zStart)
		biomeModel:SetAttribute("ZEnd", biome.zEnd)
		biomeModel.Parent = biomesFolder

		local lenZ = biome.zEnd - biome.zStart
		local centerZ = (biome.zStart + biome.zEnd) / 2

		local terrainGroup = Instance.new("Folder")
		terrainGroup.Name = "BlockyTerrain"
		terrainGroup.Parent = biomeModel

		-- Base Main Floor (Preserved exact bounds, height & collision)
		makeBlock({
			name = "BiomeMainFloor",
			size = Vector3.new(mapWidth, 4, lenZ),
			cframe = CFrame.new(0, -2, centerZ),
			color = biome.groundColor,
			material = biome.materialName,
			materialVariant = biome.materialVariant,
			studded = true,
			parent = terrainGroup,
		})

		-- Floating Sky-Island Strata Under-Hull
		makeBlock({
			name = "BiomeIslandHullUpper",
			size = Vector3.new(mapWidth - 10, 18, lenZ - 4),
			cframe = CFrame.new(0, -13, centerZ),
			color = biome.cliffColor,
			material = Enum.Material.Slate,
			canCollide = false,
			canQuery = false,
			canTouch = false,
			parent = terrainGroup,
		})
		makeBlock({
			name = "BiomeIslandHullKeel",
			size = Vector3.new(mapWidth - 74, 24, lenZ - 24),
			cframe = CFrame.new(0, -32, centerZ),
			color = biome.cliffColor:Lerp(Color3.fromRGB(28, 24, 34), 0.35),
			material = Enum.Material.Basalt,
			canCollide = false,
			canQuery = false,
			canTouch = false,
			parent = terrainGroup,
		})

		-- Central Expedition Pathway (Preserved exact X=0, Width=34, Y=0.2)
		makeBlock({
			name = "ExpeditionTrail",
			size = Vector3.new(34, 0.45, lenZ),
			cframe = CFrame.new(0, 0.2, centerZ),
			color = biome.accentColor,
			material = Enum.Material.Plastic,
			materialVariant = "Studs",
			studded = true,
			parent = terrainGroup,
		})
		for _, curbX in ipairs({ -17.5, 17.5 }) do
			makeBlock({
				name = "TrailBorderTrim",
				size = Vector3.new(1.8, 0.55, lenZ),
				cframe = CFrame.new(curbX, 0.25, centerZ),
				color = biome.accentColor:Lerp(Color3.new(1, 1, 1), 0.25),
				material = Enum.Material.Cobblestone,
				studded = true,
				canQuery = false,
				parent = terrainGroup,
			})
		end

		if biome.order > 1 then
			addBiomeDividerLine(biome.zStart, biome, biomeModel)
		end

		-- Invisible Side Perimeter Barriers so players cannot climb off the low terraces or leave the map
		for _, sideSign in ipairs({ -1, 1 }) do
			makeBlock({
				name = "BiomeSideWall_" .. tostring(sideSign),
				size = Vector3.new(4, 72, lenZ + 4),
				cframe = CFrame.new(sideSign * 70, 34, centerZ),
				color = Color3.fromRGB(32, 32, 32),
				material = Enum.Material.SmoothPlastic,
				studded = false,
				canCollide = true,
				canQuery = false,
				canTouch = false,
				castShadow = false,
				transparency = 1,
				parent = terrainGroup,
			})
			makeBlock({
				name = "BiomeOuterSideWall_" .. tostring(sideSign),
				size = Vector3.new(4, 72, lenZ + 4),
				cframe = CFrame.new(sideSign * 112, 34, centerZ),
				color = Color3.fromRGB(32, 32, 32),
				material = Enum.Material.SmoothPlastic,
				studded = false,
				canCollide = true,
				canQuery = false,
				canTouch = false,
				castShadow = false,
				transparency = 1,
				parent = terrainGroup,
			})
		end

		local propsFolder = Instance.new("Folder")
		propsFolder.Name = "CuratedDecor"
		propsFolder.Parent = biomeModel

		local biomeRng = Random.new(biome.order * 1000 + 42)
		local segMap = buildTerracesAndMosaic(biome, terrainGroup, propsFolder, biomeRng)

		if biome.id == "PineWoods" then
			populatePineWoodsDecor(propsFolder, biome, segMap, builder, biomeRng)
		elseif biome.id == "MangroveSwamp" then
			populateMangroveSwampDecor(propsFolder, biome, segMap, builder, biomeRng)
		elseif biome.id == "SavannaCamp" then
			populateSavannaCampDecor(propsFolder, biome, segMap, builder, biomeRng)
		elseif biome.id == "AlpinePeaks" then
			populateAlpinePeaksDecor(propsFolder, biome, segMap, builder, biomeRng)
		elseif biome.id == "VolcanicJungle" then
			populateVolcanicJungleDecor(propsFolder, biome, segMap, builder, biomeRng)
		end

		-- Per-Biome Floating Sky Islands flanking left & right horizon (4 per biome, placed in SkyIslands for streaming)
		local skySpots = {
			{ x = -154, y = 36, z = biome.zStart + lenZ * 0.28, sc = 1.15, fall = true, fallSide = 1 },
			{ x = 158, y = 40, z = biome.zStart + lenZ * 0.48, sc = 1.25, fall = true, fallSide = -1 },
			{ x = -168, y = 46, z = biome.zStart + lenZ * 0.72, sc = 1.32, fall = true, fallSide = 1 },
			{ x = 162, y = 44, z = biome.zStart + lenZ * 0.88, sc = 1.18, fall = true, fallSide = -1 },
		}
		for _, ss in ipairs(skySpots) do
			placeDecorModel(
				builder.BuildBiomeFloatingSkyIsland(CFrame.new(ss.x, ss.y, ss.z), ss.sc, skyFolder, biome.id, ss.fall, ss.fallSide),
				skyFolder
			)
		end

		-- Deterministic Crate Spawn Anchors (safely on playable X = 20..48 ground)
		local crateSpawnsFolder = Instance.new("Folder")
		crateSpawnsFolder.Name = "CrateSpawns"
		crateSpawnsFolder.Parent = biomeModel

		if biome.order == 1 then
			local onboardingAnchor = makeBlock({
				name = "OnboardingCrateSpawn",
				size = Vector3.new(4, 0.4, 4),
				cframe = CFrame.new(10, 0.25, 174),
				color = Color3.fromRGB(242, 206, 78),
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
				canTouch = false,
				transparency = 0.6,
				parent = crateSpawnsFolder,
			})
			onboardingAnchor:SetAttribute("IsOnboarding", true)
			onboardingAnchor:SetAttribute("BiomeId", biome.id)
		end

		for s = 1, 11 do
			local side = if s % 2 == 0 then 1 else -1
			local sx = side * rng:NextNumber(20, 46)
			local sz = biome.zStart + 30 + ((s - 1) / 10) * (lenZ - 65)
			local anchor = makeBlock({
				name = "CrateSpawn_" .. tostring(s),
				size = Vector3.new(4, 0.3, 4),
				cframe = CFrame.new(sx, 0.2, sz),
				color = biome.accentColor,
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
				canTouch = false,
				transparency = 0.75,
				parent = crateSpawnsFolder,
			})
			anchor:SetAttribute("BiomeId", biome.id)
		end

		-- Poacher Patrol Waypoints
		local patrolFolder = Instance.new("Folder")
		patrolFolder.Name = "PoacherPatrol"
		patrolFolder.Parent = biomeModel

		local waypoints = {
			Vector3.new(-30, 3, biome.zStart + lenZ * 0.25),
			Vector3.new(30, 3, biome.zStart + lenZ * 0.45),
			Vector3.new(-28, 3, biome.zStart + lenZ * 0.70),
			Vector3.new(28, 3, biome.zStart + lenZ * 0.85),
		}
		for idx, wp in ipairs(waypoints) do
			local marker = makeBlock({
				name = "Waypoint_" .. idx,
				size = Vector3.new(2, 2, 2),
				cframe = CFrame.new(wp),
				color = Color3.fromRGB(255, 64, 64),
				canCollide = false,
				canQuery = false,
				canTouch = false,
				transparency = 1,
				parent = patrolFolder,
			})
			marker:SetAttribute("Order", idx)
		end

		task.wait()
	end

	-- Seal SanctuaryHub-to-Biome 1 corner transition wings (Z = 150, |X| = 68..136)
	for _, sideSign in ipairs({ -1, 1 }) do
		makeBlock({
			name = "HubToBiomeWingWall_" .. tostring(sideSign),
			size = Vector3.new(68, 72, 4),
			cframe = CFrame.new(sideSign * 102, 34, BiomeConfig[1].zStart),
			color = Color3.fromRGB(32, 32, 32),
			material = Enum.Material.SmoothPlastic,
			studded = false,
			canCollide = true,
			canQuery = false,
			canTouch = false,
			castShadow = false,
			transparency = 1,
			parent = biomesFolder,
		})
	end

	-- Invisible Abyss Barrier at end of Biome 5 + Colossal Horizon Volcano backdrop!
	local endZ = BiomeConfig[#BiomeConfig].zEnd + 6
	makeBlock({
		name = "EndOfWorldWall",
		size = Vector3.new(mapWidth + 28, 72, 8),
		cframe = CFrame.new(0, 34, endZ),
		color = Color3.fromRGB(32, 24, 34),
		material = Enum.Material.SmoothPlastic,
		studded = false,
		canCollide = true,
		canQuery = false,
		canTouch = false,
		castShadow = false,
		transparency = 1,
		parent = biomesFolder,
	})

	makeBlock({
		name = "EndOfWorldCurb",
		size = Vector3.new(mapWidth, 1.0, 4),
		cframe = CFrame.new(0, 0.35, endZ - 6),
		color = Color3.fromRGB(255, 108, 42),
		material = Enum.Material.Basalt,
		studded = true,
		parent = biomesFolder,
	})

	placeDecorModel(builder.BuildColossalHorizonVolcano(CFrame.new(0, -4, endZ + 85), 1.2, skyFolder), skyFolder)

	return biomesFolder
end

local function rebuildSingleBiomeDecor(
	worldFolder: Folder,
	biomeIndex: number,
	builderOverride: any?,
	populateFn: (propsFolder: Folder, biome: any, segMap: { [number]: { TerraceSeg } }, builder: any, rng: Random, crateCoords: { Vector3 }) -> ()
): Folder
	local builder = builderOverride or DefaultBuilder
	builder.EnsureClassicStudsVariant()

	local targetBiome = BiomeConfig[biomeIndex]
	local biomesFolder = worldFolder:FindFirstChild("Biomes")
	local biomeModel = if biomesFolder then biomesFolder:FindFirstChild(targetBiome.id) else nil
	if not biomeModel then
		error(string.format("[BlockyMapBiomeGenerator] Workspace.GameWorld.Biomes.%s not found", targetBiome.id))
	end

	local terrainGroup = biomeModel:FindFirstChild("BlockyTerrain")
	local propsFolder = biomeModel:FindFirstChild("CuratedDecor")
	if not propsFolder or not propsFolder:IsA("Folder") then
		propsFolder = Instance.new("Folder")
		propsFolder.Name = "CuratedDecor"
		propsFolder.Parent = biomeModel
	end

	local preservedWaterfalls: { Instance } = {}
	for _, ch in ipairs(propsFolder:GetChildren()) do
		if ch.Name == "TerraceWaterfall" or ch.Name == "WaterfallSplashFoam" or ch.Name == "TerraceLavaCascade" then
			ch.Parent = nil
			table.insert(preservedWaterfalls, ch)
		end
	end

	local existingChildren = propsFolder:GetChildren()
	for i, ch in ipairs(existingChildren) do
		ch:Destroy()
		if i % 60 == 0 then
			task.wait()
		end
	end

	for _, wf in ipairs(preservedWaterfalls) do
		wf.Parent = propsFolder
	end

	local segMap: { [number]: { TerraceSeg } } = { [-1] = {}, [1] = {} }
	if terrainGroup then
		local t1Caps: { [number]: { BasePart } } = { [-1] = {}, [1] = {} }
		local t2Caps: { [number]: { BasePart } } = { [-1] = {}, [1] = {} }
		local t3Caps: { [number]: { BasePart } } = { [-1] = {}, [1] = {} }
		for _, ch in ipairs(terrainGroup:GetChildren()) do
			if ch:IsA("BasePart") then
				local side = if ch.Position.X < 0 then -1 else 1
				if ch.Name == "Terrace1_Cap" then
					table.insert(t1Caps[side], ch)
				elseif ch.Name == "Terrace2_Cap" then
					table.insert(t2Caps[side], ch)
				elseif ch.Name == "Terrace3_Cap" then
					table.insert(t3Caps[side], ch)
				end
			end
		end
		local function byZ(a: BasePart, b: BasePart): boolean
			return a.Position.Z < b.Position.Z
		end
		for _, sideSign in ipairs({ -1, 1 }) do
			table.sort(t1Caps[sideSign], byZ)
			table.sort(t2Caps[sideSign], byZ)
			table.sort(t3Caps[sideSign], byZ)
			local count = math.min(#t1Caps[sideSign], #t2Caps[sideSign], #t3Caps[sideSign])
			for i = 1, count do
				local c1 = t1Caps[sideSign][i]
				local c2 = t2Caps[sideSign][i]
				local c3 = t3Caps[sideSign][i]
				table.insert(segMap[sideSign], {
					zCenter = c1.Position.Z,
					t1X = c1.Position.X - sideSign * 3.7,
					t1Y = c1.Position.Y + c1.Size.Y * 0.5,
					t2X = c2.Position.X - sideSign * 2.7,
					t2Y = c2.Position.Y + c2.Size.Y * 0.5,
					t3X = c3.Position.X - sideSign * 5.6,
					t3Y = c3.Position.Y + c3.Size.Y * 0.5,
				})
			end
		end
	end

	local crateCoords = collectPineWoodsCrates(biomeModel, targetBiome)
	local biomeRng = Random.new(targetBiome.order * 1000 + 42)
	populateFn(propsFolder :: Folder, targetBiome, segMap, builder, biomeRng, crateCoords)

	return propsFolder :: Folder
end

-- Rebuilds ONLY PineWoods.CuratedDecor in-place without disturbing BlockyTerrain, CrateSpawns, PoacherPatrol, Biomes 2-5, or SkyIslands.
function BlockyMapBiomeGenerator.RebuildPineWoodsDecor(worldFolder: Folder, builderOverride: any?, assetBuilderOverride: any?): Folder
	local jbab = assetBuilderOverride or JungleBiomeAssetBuilder
	jbab.EnsureLibrary()
	return rebuildSingleBiomeDecor(worldFolder, 1, builderOverride, function(propsFolder, biome, segMap, builder, rng, crates)
		populatePineWoodsDecor(propsFolder, biome, segMap, builder, rng, crates, jbab)
	end)
end

-- Rebuilds ONLY MangroveSwamp.CuratedDecor in-place without disturbing BlockyTerrain, CrateSpawns, PoacherPatrol, PineWoods, Biomes 3-5, or SkyIslands.
function BlockyMapBiomeGenerator.RebuildMangroveSwampDecor(worldFolder: Folder, builderOverride: any?, mudBuilderOverride: any?): Folder
	local mbab = mudBuilderOverride or MudBiomeAssetBuilder
	mbab.EnsureLibrary()
	return rebuildSingleBiomeDecor(worldFolder, 2, builderOverride, function(propsFolder, biome, segMap, builder, rng, crates)
		populateMangroveSwampDecor(propsFolder, biome, segMap, builder, rng, crates, mbab)
	end)
end

-- Rebuilds ONLY SavannaCamp.CuratedDecor in-place without disturbing BlockyTerrain, CrateSpawns, PoacherPatrol, Biomes 1/2/4/5, or SkyIslands.
function BlockyMapBiomeGenerator.RebuildSavannaCampDecor(worldFolder: Folder, builderOverride: any?, desertBuilderOverride: any?): Folder
	local dbab = desertBuilderOverride or DesertBiomeAssetBuilder
	dbab.EnsureLibrary()
	return rebuildSingleBiomeDecor(worldFolder, 3, builderOverride, function(propsFolder, biome, segMap, builder, rng, crates)
		populateSavannaCampDecor(propsFolder, biome, segMap, builder, rng, crates, dbab)
	end)
end

-- Rebuilds ONLY AlpinePeaks.CuratedDecor in-place without disturbing BlockyTerrain, CrateSpawns, PoacherPatrol, Biomes 1/2/3/5, or SkyIslands.
function BlockyMapBiomeGenerator.RebuildAlpinePeaksDecor(worldFolder: Folder, builderOverride: any?, winterBuilderOverride: any?): Folder
	local wbab = winterBuilderOverride or WinterBiomeAssetBuilder
	wbab.EnsureLibrary()
	return rebuildSingleBiomeDecor(worldFolder, 4, builderOverride, function(propsFolder, biome, segMap, builder, rng, crates)
		populateAlpinePeaksDecor(propsFolder, biome, segMap, builder, rng, crates, wbab)
	end)
end

-- Rebuilds ONLY VolcanicJungle.CuratedDecor in-place without disturbing BlockyTerrain, CrateSpawns, PoacherPatrol, Biomes 1-4, or SkyIslands.
function BlockyMapBiomeGenerator.RebuildVolcanicJungleDecor(worldFolder: Folder, builderOverride: any?, lavaBuilderOverride: any?): Folder
	local lbab = lavaBuilderOverride or LavaBiomeAssetBuilder
	lbab.EnsureLibrary()
	return rebuildSingleBiomeDecor(worldFolder, 5, builderOverride, function(propsFolder, biome, segMap, builder, rng, crates)
		populateVolcanicJungleDecor(propsFolder, biome, segMap, builder, rng, crates, lbab)
	end)
end

return BlockyMapBiomeGenerator
