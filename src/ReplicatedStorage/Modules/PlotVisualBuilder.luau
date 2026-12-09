--!strict
-- PlotVisualBuilder.luau
-- Builds & updates evolving Open-Pen Fencing (5 visual tiers), evolving Treadmills (5 visual tiers),
-- clean belt stand anchors facing the console screen, and 3D Wooden-Post Upgrade Signboards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VoxelTreadmillBuilder = require(ReplicatedStorage.Modules.VoxelTreadmillBuilder)
local WildTreadmillVisuals = require(ReplicatedStorage.Modules.WildTreadmillVisuals)
local VoxelUpgradeSignBuilder = require(ReplicatedStorage.Modules.VoxelUpgradeSignBuilder)
local VoxelCashStorageBuilder = require(ReplicatedStorage.Modules.VoxelCashStorageBuilder)
local RewardConfig = require(ReplicatedStorage.Config.RewardConfig)

local PlotVisualBuilder = {}

local BELT_LOCAL_REL_Y = 1.24

function PlotVisualBuilder.MakePart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	materialVariant: string?,
	studded: boolean?,
	canCollide: boolean?,
	canQuery: boolean?,
	transparency: number?,
	shape: Enum.PartType?,
	parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cframe
	p.Color = props.color
	if props.materialVariant == "Studs" or (props.studded and (not props.materialVariant or props.materialVariant == "")) then
		p.Material = Enum.Material.Plastic
		p.MaterialVariant = "Studs"
		p.TopSurface = Enum.SurfaceType.Smooth
	else
		p.Material = props.material or Enum.Material.SmoothPlastic
		if props.materialVariant and props.materialVariant ~= "" then
			p.MaterialVariant = props.materialVariant
		end
		p.TopSurface = if props.studded then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	end
	if props.shape then
		p.Shape = props.shape
	end
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else true
	p.CanQuery = if props.canQuery ~= nil then props.canQuery else true
	p.Transparency = props.transparency or 0
	p.Parent = props.parent
	return p
end

local makePart = PlotVisualBuilder.MakePart

function PlotVisualBuilder.AddSurfaceSign(part: BasePart, face: Enum.NormalId, titleText: string, subText: string?, bgColor: Color3?, accentColor: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = face
	gui.Active = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 42
	gui.LightInfluence = 0.25
	gui.Parent = part

	local baseCol = bgColor or Color3.fromRGB(24, 30, 42)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = baseCol
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, baseCol:Lerp(Color3.new(1, 1, 1), 0.14)),
		ColorSequenceKeypoint.new(1, baseCol:Lerp(Color3.new(0, 0, 0), 0.35)),
	})
	grad.Parent = frame

	if accentColor then
		local inner = Instance.new("Frame")
		inner.Name = "InsetFrame"
		inner.Size = UDim2.new(1, -18, 1, -18)
		inner.Position = UDim2.fromOffset(9, 9)
		inner.BackgroundColor3 = baseCol:Lerp(Color3.new(0, 0, 0), 0.22)
		inner.BackgroundTransparency = 0.35
		inner.BorderSizePixel = 0
		inner.ZIndex = 1
		inner.Parent = frame
		local ic = Instance.new("UICorner")
		ic.CornerRadius = UDim.new(0, 14)
		ic.Parent = inner
		local ist = Instance.new("UIStroke")
		ist.Thickness = 4
		ist.Color = accentColor
		ist.Parent = inner
	end

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = if subText then UDim2.fromScale(0.88, 0.50) else UDim2.fromScale(0.88, 0.80)
	title.Position = UDim2.fromScale(0.06, 0.12)
	title.BackgroundTransparency = 1
	title.Text = titleText
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.ZIndex = 2
	title.Parent = frame
	local tStroke = Instance.new("UIStroke")
	tStroke.Thickness = 3
	tStroke.Color = Color3.fromRGB(10, 12, 16)
	tStroke.Parent = title

	if subText then
		local sub = Instance.new("TextLabel")
		sub.Name = "Subtitle"
		sub.Size = UDim2.fromScale(0.88, 0.28)
		sub.Position = UDim2.fromScale(0.06, 0.63)
		sub.BackgroundTransparency = 1
		sub.Text = subText
		sub.TextColor3 = Color3.fromRGB(255, 224, 96)
		sub.Font = Enum.Font.FredokaOne
		sub.TextScaled = true
		sub.ZIndex = 2
		sub.Parent = frame
		local sStroke = Instance.new("UIStroke")
		sStroke.Thickness = 2.2
		sStroke.Color = Color3.fromRGB(10, 12, 16)
		sStroke.Parent = sub
	end
end

function PlotVisualBuilder.MakeEnhancedPad(opts: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	accentColor: Color3,
	bgColor: Color3,
	titleText: string,
	subText: string,
	canCollide: boolean?,
	withHalo: boolean?,
	parent: Instance,
}): Part
	local col = if opts.canCollide ~= nil then opts.canCollide else true

	-- 1. Dark Metallic Base Plinth
	makePart({
		name = opts.name .. "_Plinth",
		size = Vector3.new(opts.size.X + 1.8, opts.size.Y + 0.12, opts.size.Z + 1.8),
		cframe = opts.cframe * CFrame.new(0, -0.14, 0),
		color = Color3.fromRGB(24, 28, 38),
		material = Enum.Material.Metal,
		canCollide = col,
		canQuery = false,
		parent = opts.parent,
	})

	-- 2. Crisp Clean Perimeter Rim (Non-Neon so sunlight/bloom never blows out!)
	makePart({
		name = opts.name .. "_NeonRim",
		size = Vector3.new(opts.size.X + 0.95, opts.size.Y - 0.08, opts.size.Z + 0.95),
		cframe = opts.cframe * CFrame.new(0, -0.06, 0),
		color = opts.accentColor,
		material = Enum.Material.SmoothPlastic,
		canCollide = false,
		canQuery = false,
		parent = opts.parent,
	})

	-- 3. Corner Accent Pillars with Colored Caps
	local hx = opts.size.X * 0.5 + 0.45
	local hz = opts.size.Z * 0.5 + 0.45
	for i, corner in ipairs({
		Vector3.new(-hx, 0, -hz),
		Vector3.new(hx, 0, -hz),
		Vector3.new(-hx, 0, hz),
		Vector3.new(hx, 0, hz),
	}) do
		makePart({
			name = opts.name .. "_Corner_" .. i,
			size = Vector3.new(1.15, opts.size.Y + 0.36, 1.15),
			cframe = opts.cframe * CFrame.new(corner + Vector3.new(0, 0.04, 0)),
			color = Color3.fromRGB(32, 36, 48),
			material = Enum.Material.Metal,
			canCollide = false,
			canQuery = false,
			parent = opts.parent,
		})
		makePart({
			name = opts.name .. "_CornerGlow_" .. i,
			size = Vector3.new(0.85, 0.16, 0.85),
			cframe = opts.cframe * CFrame.new(corner + Vector3.new(0, opts.size.Y * 0.5 + 0.24, 0)),
			color = opts.accentColor,
			material = Enum.Material.SmoothPlastic,
			canCollide = false,
			canQuery = false,
			parent = opts.parent,
		})
	end

	-- 4. Interactive Top Deck
	local deck = makePart({
		name = opts.name,
		size = opts.size,
		cframe = opts.cframe,
		color = opts.bgColor,
		material = Enum.Material.SmoothPlastic,
		canCollide = col,
		parent = opts.parent,
	})
	PlotVisualBuilder.AddSurfaceSign(deck, Enum.NormalId.Top, opts.titleText, opts.subText, opts.bgColor, opts.accentColor)

	if opts.withHalo then
		local halo = makePart({
			name = opts.name .. "_Halo",
			size = Vector3.new(opts.size.X + 2.8, 0.08, opts.size.Z + 2.8),
			cframe = opts.cframe * CFrame.new(0, -opts.size.Y * 0.5 + 0.05, 0),
			color = opts.accentColor,
			material = Enum.Material.SmoothPlastic,
			canCollide = false,
			canQuery = false,
			transparency = 0.72,
			parent = opts.parent,
		})
		halo.CastShadow = false
	end

	return deck
end

function PlotVisualBuilder.AddPrompt(parent: Instance, actionText: string, objectText: string, tag: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = tag
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

function PlotVisualBuilder.GetPenTier(penLevel: number): number
	local lv = math.max(1, math.floor(tonumber(penLevel) or 1))
	return math.clamp(math.floor((lv - 1) / 3) + 1, 1, 5)
end

function PlotVisualBuilder.GetTreadmillTier(treadLevel: number): number
	return math.clamp(math.floor(tonumber(treadLevel) or 1), 1, 12)
end

function PlotVisualBuilder.GetPlotSurfaceY(plotCF: CFrame): number
	return plotCF.Position.Y + 1.0 -- PlotBase size.Y=2 centered at plotCF.Y => top is +1.0
end

type PenTierStyle = {
	curb: Color3,
	curbMat: Enum.Material,
	post: Color3,
	postMat: Enum.Material,
	rail: Color3,
	railMat: Enum.Material,
	spindle: Color3,
	spindleMat: Enum.Material,
	trim: Color3,
	glow: Color3,
	paddock: Color3,
	walkway: Color3,
}

local PEN_TIER_STYLES: { [number]: PenTierStyle } = {
	[1] = {
		-- Tier 1 (Lv.1-3): Sanctuary Cedar Timber & Carved Sandstone
		curb = Color3.fromRGB(172, 164, 148),
		curbMat = Enum.Material.Cobblestone,
		post = Color3.fromRGB(116, 72, 38),
		postMat = Enum.Material.Wood,
		rail = Color3.fromRGB(148, 96, 52),
		railMat = Enum.Material.Wood,
		spindle = Color3.fromRGB(48, 52, 62),
		spindleMat = Enum.Material.Metal,
		trim = Color3.fromRGB(224, 178, 72),
		glow = Color3.fromRGB(255, 212, 94),
		paddock = Color3.fromRGB(114, 198, 90),
		walkway = Color3.fromRGB(194, 182, 156),
	},
	[2] = {
		-- Tier 2 (Lv.4-6): Ivory Manor & Brass Reserve
		curb = Color3.fromRGB(196, 186, 168),
		curbMat = Enum.Material.Brick,
		post = Color3.fromRGB(122, 66, 42),
		postMat = Enum.Material.Wood,
		rail = Color3.fromRGB(238, 240, 246),
		railMat = Enum.Material.SmoothPlastic,
		spindle = Color3.fromRGB(224, 228, 236),
		spindleMat = Enum.Material.SmoothPlastic,
		trim = Color3.fromRGB(236, 188, 62),
		glow = Color3.fromRGB(255, 224, 128),
		paddock = Color3.fromRGB(108, 202, 98),
		walkway = Color3.fromRGB(218, 214, 206),
	},
	[3] = {
		-- Tier 3 (Lv.7-9): Slate Bastion & Wrought-Iron Citadel
		curb = Color3.fromRGB(108, 114, 128),
		curbMat = Enum.Material.Cobblestone,
		post = Color3.fromRGB(78, 84, 98),
		postMat = Enum.Material.Slate,
		rail = Color3.fromRGB(36, 40, 48),
		railMat = Enum.Material.Metal,
		spindle = Color3.fromRGB(46, 52, 64),
		spindleMat = Enum.Material.Metal,
		trim = Color3.fromRGB(212, 158, 64),
		glow = Color3.fromRGB(255, 184, 72),
		paddock = Color3.fromRGB(102, 196, 108),
		walkway = Color3.fromRGB(142, 148, 162),
	},
	[4] = {
		-- Tier 4 (Lv.10-12): Royal Marble & Gilded Conservatory
		curb = Color3.fromRGB(228, 232, 240),
		curbMat = Enum.Material.Marble,
		post = Color3.fromRGB(240, 242, 248),
		postMat = Enum.Material.Marble,
		rail = Color3.fromRGB(238, 190, 58),
		railMat = Enum.Material.Metal,
		spindle = Color3.fromRGB(232, 184, 54),
		spindleMat = Enum.Material.Metal,
		trim = Color3.fromRGB(244, 202, 74),
		glow = Color3.fromRGB(88, 236, 178),
		paddock = Color3.fromRGB(96, 204, 124),
		walkway = Color3.fromRGB(236, 238, 244),
	},
	[5] = {
		-- Tier 5 (Lv.13-15): Celestial Obsidian & Astral Sanctum
		curb = Color3.fromRGB(30, 28, 44),
		curbMat = Enum.Material.Basalt,
		post = Color3.fromRGB(26, 24, 38),
		postMat = Enum.Material.Basalt,
		rail = Color3.fromRGB(238, 194, 68),
		railMat = Enum.Material.Metal,
		spindle = Color3.fromRGB(58, 208, 242),
		spindleMat = Enum.Material.SmoothPlastic,
		trim = Color3.fromRGB(242, 198, 72),
		glow = Color3.fromRGB(186, 98, 255),
		paddock = Color3.fromRGB(88, 206, 146),
		walkway = Color3.fromRGB(44, 42, 66),
	},
}

local function buildFenceSegment(
	parent: Instance,
	startPos: Vector3,
	endPos: Vector3,
	plotCF: CFrame,
	surfaceY: number,
	tier: number
)
	local a = (plotCF * CFrame.new(startPos.X, 0, startPos.Z)).Position
	local b = (plotCF * CFrame.new(endPos.X, 0, endPos.Z)).Position
	local flatA = Vector3.new(a.X, surfaceY, a.Z)
	local flatB = Vector3.new(b.X, surfaceY, b.Z)
	local segVec = flatB - flatA
	local length = segVec.Magnitude
	if length < 0.5 then
		return
	end
	local mid = (flatA + flatB) * 0.5
	local segCF = CFrame.lookAt(mid, flatB)
	local st = PEN_TIER_STYLES[tier] or PEN_TIER_STYLES[1]

	-- 1. Sculpted Stone/Marble/Obsidian Foundation Curb + Beveled Coping Cap
	local curbH = if tier >= 3 then 1.15 else 0.78
	makePart({
		name = "BaseCurb",
		size = Vector3.new(1.65, curbH, length),
		cframe = segCF * CFrame.new(0, curbH * 0.5, 0),
		color = st.curb,
		material = st.curbMat,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	makePart({
		name = "CurbLedge",
		size = Vector3.new(1.85, 0.20, length),
		cframe = segCF * CFrame.new(0, curbH + 0.08, 0),
		color = st.curb:Lerp(Color3.new(1, 1, 1), 0.12),
		material = Enum.Material.SmoothPlastic,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})

	-- 2. Horizontal Open Rails + Decorative Mid Accent Strip
	if tier == 1 then
		-- Dual rich cedar beams with dark wrought-iron top crest
		makePart({
			name = "LowerBeam",
			size = Vector3.new(0.62, 0.42, length),
			cframe = segCF * CFrame.new(0, 1.55, 0),
			color = st.rail,
			material = st.railMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "UpperBeam",
			size = Vector3.new(0.76, 0.46, length),
			cframe = segCF * CFrame.new(0, 3.05, 0),
			color = st.rail,
			material = st.railMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "IronCrestBand",
			size = Vector3.new(0.42, 0.18, length),
			cframe = segCF * CFrame.new(0, 3.36, 0),
			color = st.spindle,
			material = st.spindleMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
	elseif tier == 2 then
		makePart({
			name = "LowerRail",
			size = Vector3.new(0.72, 0.40, length),
			cframe = segCF * CFrame.new(0, 1.35, 0),
			color = st.rail,
			material = st.railMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "UpperRail",
			size = Vector3.new(0.84, 0.44, length),
			cframe = segCF * CFrame.new(0, 3.15, 0),
			color = st.rail,
			material = st.railMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "BrassInlay",
			size = Vector3.new(0.44, 0.16, length),
			cframe = segCF * CFrame.new(0, 3.44, 0),
			color = st.trim,
			material = Enum.Material.Metal,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
	elseif tier == 3 then
		makePart({
			name = "IronMidRail",
			size = Vector3.new(0.48, 0.28, length),
			cframe = segCF * CFrame.new(0, 2.35, 0),
			color = st.rail,
			material = st.railMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "IronTopRail",
			size = Vector3.new(0.70, 0.40, length),
			cframe = segCF * CFrame.new(0, 3.85, 0),
			color = st.rail,
			material = st.railMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
	elseif tier == 4 then
		makePart({
			name = "GoldMidRail",
			size = Vector3.new(0.48, 0.28, length),
			cframe = segCF * CFrame.new(0, 2.25, 0),
			color = st.rail,
			material = st.railMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "GoldCrestRail",
			size = Vector3.new(0.76, 0.42, length),
			cframe = segCF * CFrame.new(0, 3.95, 0),
			color = st.rail,
			material = st.railMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
	else
		makePart({
			name = "AstralEnergyBeam",
			size = Vector3.new(0.28, 0.26, length),
			cframe = segCF * CFrame.new(0, 2.55, 0),
			color = st.spindle,
			material = Enum.Material.SmoothPlastic,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "GoldCrestRail",
			size = Vector3.new(0.80, 0.46, length),
			cframe = segCF * CFrame.new(0, 4.15, 0),
			color = st.rail,
			material = st.railMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
	end

	-- 3. Spaced Sculpted Posts + Vertical Balusters/Grilles (open view inside paddock!)
	local spanStep = if tier >= 3 then 2.3 else 2.4
	local count = math.max(2, math.floor(length / spanStep))
	local pierModulo = if tier >= 4 then 3 else 3
	for i = 0, count do
		local zOff = -length * 0.5 + (i / count) * length
		local isPier = (i == 0 or i == count or i % pierModulo == 0)
		if isPier then
			local pW = if tier >= 3 then 1.55 else 1.25
			local pH = if tier >= 4 then 4.75 elseif tier == 3 then 4.45 else 3.85
			makePart({
				name = "PierFoot",
				size = Vector3.new(pW + 0.42, 0.65, pW + 0.42),
				cframe = segCF * CFrame.new(0, curbH + 0.30, zOff),
				color = st.curb,
				material = st.curbMat,
				canCollide = false,
				canQuery = false,
				parent = parent,
			})
			makePart({
				name = "PierShaft",
				size = Vector3.new(pW, pH, pW),
				cframe = segCF * CFrame.new(0, pH * 0.5, zOff),
				color = st.post,
				material = st.postMat,
				canCollide = false,
				canQuery = false,
				parent = parent,
			})
			makePart({
				name = "PierCollar",
				size = Vector3.new(pW + 0.28, 0.24, pW + 0.28),
				cframe = segCF * CFrame.new(0, pH - 0.55, zOff),
				color = st.trim,
				material = Enum.Material.Metal,
				canCollide = false,
				canQuery = false,
				parent = parent,
			})
			makePart({
				name = "PierCap",
				size = Vector3.new(pW + 0.46, 0.38, pW + 0.46),
				cframe = segCF * CFrame.new(0, pH + 0.16, zOff),
				color = if tier >= 4 then st.trim else st.curb,
				material = if tier >= 4 then Enum.Material.Metal else Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
				parent = parent,
			})
			-- Accent glowing finial on alternating major piers (Tier 3+ or midpoint)
			if (tier >= 3 or i % (pierModulo * 2) == 0) and i > 0 and i < count then
				makePart({
					name = "PierOrb",
					size = Vector3.new(0.74, 0.74, 0.74),
					cframe = segCF * CFrame.new(0, pH + 0.72, zOff) * (if tier >= 5 then CFrame.Angles(0, math.rad(45), math.rad(45)) else CFrame.identity),
					color = st.glow,
					material = if tier >= 4 then Enum.Material.Neon else Enum.Material.SmoothPlastic,
					shape = if tier == 4 then Enum.PartType.Ball else Enum.PartType.Block,
					canCollide = false,
					canQuery = false,
					parent = parent,
				})
			end
		else
			-- Open intermediate spindles / pickets
			if tier == 1 then
				makePart({
					name = "CedarPicket",
					size = Vector3.new(0.36, 2.35, 0.48),
					cframe = segCF * CFrame.new(0, curbH + 1.15, zOff),
					color = st.rail:Lerp(Color3.new(1, 1, 1), 0.08),
					material = st.railMat,
					canCollide = false,
					canQuery = false,
					parent = parent,
				})
			elseif tier == 2 then
				makePart({
					name = "IvoryBaluster",
					size = Vector3.new(0.42, 2.45, 0.48),
					cframe = segCF * CFrame.new(0, curbH + 1.22, zOff),
					color = st.spindle,
					material = st.spindleMat,
					canCollide = false,
					canQuery = false,
					parent = parent,
				})
			elseif tier == 3 then
				makePart({
					name = "WroughtBar",
					size = Vector3.new(0.26, 2.85, 0.26),
					cframe = segCF * CFrame.new(0, curbH + 1.40, zOff),
					color = st.spindle,
					material = st.spindleMat,
					canCollide = false,
					canQuery = false,
					parent = parent,
				})
				makePart({
					name = "SpearTip",
					size = Vector3.new(0.34, 0.34, 0.34),
					cframe = segCF * CFrame.new(0, 4.18, zOff) * CFrame.Angles(0, math.rad(45), math.rad(45)),
					color = st.trim,
					material = Enum.Material.Metal,
					canCollide = false,
					canQuery = false,
					parent = parent,
				})
			elseif tier == 4 then
				makePart({
					name = "GoldSpindle",
					size = Vector3.new(0.28, 2.85, 0.28),
					cframe = segCF * CFrame.new(0, curbH + 1.42, zOff),
					color = st.spindle,
					material = st.spindleMat,
					canCollide = false,
					canQuery = false,
					parent = parent,
				})
			else
				makePart({
					name = "AstralPylon",
					size = Vector3.new(0.34, 2.95, 0.34),
					cframe = segCF * CFrame.new(0, curbH + 1.48, zOff),
					color = if i % 2 == 0 then st.spindle else st.rail,
					material = Enum.Material.SmoothPlastic,
					canCollide = false,
					canQuery = false,
					parent = parent,
				})
			end
		end
	end
end

local function buildCornerLanternPost(parent: Instance, worldPos: Vector3, st: PenTierStyle, tier: number, tag: string)
	local baseH = if tier >= 3 then 5.8 else 5.0
	local rot = CFrame.new(worldPos)
	makePart({
		name = "CornerPlinth_" .. tag,
		size = Vector3.new(2.35, 1.05, 2.35),
		cframe = rot * CFrame.new(0, 0.52, 0),
		color = st.curb,
		material = st.curbMat,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	makePart({
		name = "CornerShaft_" .. tag,
		size = Vector3.new(1.65, baseH, 1.65),
		cframe = rot * CFrame.new(0, baseH * 0.5, 0),
		color = st.post,
		material = st.postMat,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	makePart({
		name = "CornerTrimBand_" .. tag,
		size = Vector3.new(1.92, 0.32, 1.92),
		cframe = rot * CFrame.new(0, baseH - 0.65, 0),
		color = st.trim,
		material = Enum.Material.Metal,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	makePart({
		name = "CornerEave_" .. tag,
		size = Vector3.new(2.35, 0.42, 2.35),
		cframe = rot * CFrame.new(0, baseH + 0.18, 0),
		color = st.curb,
		material = Enum.Material.SmoothPlastic,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	makePart({
		name = "CornerLanternCore_" .. tag,
		size = Vector3.new(1.18, 1.18, 1.18),
		cframe = rot * CFrame.new(0, baseH + 0.96, 0),
		color = st.glow,
		material = Enum.Material.Neon,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	makePart({
		name = "CornerRoofCap_" .. tag,
		size = Vector3.new(1.65, 0.38, 1.65),
		cframe = rot * CFrame.new(0, baseH + 1.72, 0),
		color = st.trim,
		material = Enum.Material.Metal,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
end

local function buildSanctuaryGateArchway(
	parent: Instance,
	plotCF: CFrame,
	surfaceY: number,
	zFront: number,
	st: PenTierStyle,
	tier: number
)
	local rotOnly = plotCF - plotCF.Position
	local gateHalfW = 7.2
	local pillarH = if tier >= 4 then 8.4 elseif tier >= 3 then 8.0 else 7.4
	local gateLeft = (plotCF * CFrame.new(-gateHalfW, 0, zFront)).Position
	local gateRight = (plotCF * CFrame.new(gateHalfW, 0, zFront)).Position

	for _, gp in ipairs({
		{ tag = "L", p = gateLeft, inSign = 1 },
		{ tag = "R", p = gateRight, inSign = -1 },
	}) do
		local baseCF = CFrame.new(gp.p.X, surfaceY, gp.p.Z) * rotOnly
		makePart({
			name = "GateBastionFoot_" .. gp.tag,
			size = Vector3.new(2.6, 1.15, 2.6),
			cframe = baseCF * CFrame.new(0, 0.57, 0),
			color = st.curb,
			material = st.curbMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "GateBastionPillar_" .. gp.tag,
			size = Vector3.new(1.78, pillarH, 1.78),
			cframe = baseCF * CFrame.new(0, pillarH * 0.5, 0),
			color = st.post,
			material = st.postMat,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "GateBastionBand_" .. gp.tag,
			size = Vector3.new(2.05, 0.34, 2.05),
			cframe = baseCF * CFrame.new(0, pillarH - 1.1, 0),
			color = st.trim,
			material = Enum.Material.Metal,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "GateBastionRoof_" .. gp.tag,
			size = Vector3.new(2.45, 0.45, 2.45),
			cframe = baseCF * CFrame.new(0, pillarH + 0.22, 0),
			color = st.trim,
			material = Enum.Material.Metal,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "GateBastionFinial_" .. gp.tag,
			size = Vector3.new(0.95, 0.95, 0.95),
			cframe = baseCF * CFrame.new(0, pillarH + 0.92, 0) * CFrame.Angles(0, math.rad(45), math.rad(45)),
			color = st.glow,
			material = Enum.Material.Neon,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		-- Hanging iron bracket + warm lantern facing front road
		makePart({
			name = "GateLanternArm_" .. gp.tag,
			size = Vector3.new(1.25, 0.26, 0.32),
			cframe = baseCF * CFrame.new(gp.inSign * 1.15, pillarH - 1.75, -0.35),
			color = st.spindle,
			material = Enum.Material.Metal,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
		makePart({
			name = "GateHangLantern_" .. gp.tag,
			size = Vector3.new(0.86, 1.05, 0.86),
			cframe = baseCF * CFrame.new(gp.inSign * 1.55, pillarH - 2.38, -0.35),
			color = st.glow,
			material = Enum.Material.Neon,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
	end

	-- Stepped Sanctuary Crossbeam + Central Crest Crown
	local gateMid = (gateLeft + gateRight) * 0.5
	local midCF = CFrame.new(gateMid.X, surfaceY, gateMid.Z) * rotOnly
	makePart({
		name = "GateArchLowerBeam",
		size = Vector3.new(gateHalfW * 2 + 2.2, 0.95, 1.72),
		cframe = midCF * CFrame.new(0, pillarH + 0.15, 0),
		color = st.post,
		material = st.postMat,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	makePart({
		name = "GateArchUpperCornice",
		size = Vector3.new(gateHalfW * 2 + 3.0, 0.44, 2.05),
		cframe = midCF * CFrame.new(0, pillarH + 0.82, 0),
		color = st.trim,
		material = Enum.Material.Metal,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	makePart({
		name = "GateCrestBase",
		size = Vector3.new(5.4, 1.55, 1.85),
		cframe = midCF * CFrame.new(0, pillarH + 1.55, 0),
		color = st.curb,
		material = st.curbMat,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	makePart({
		name = "GateCrestCap",
		size = Vector3.new(6.0, 0.34, 2.15),
		cframe = midCF * CFrame.new(0, pillarH + 2.48, 0),
		color = st.trim,
		material = Enum.Material.Metal,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	-- Golden Sanctuary Paw/Crown emblem sculpted on front of GateCrestBase (-Z faces road)
	makePart({
		name = "GatePawPad",
		size = Vector3.new(1.55, 0.92, 0.28),
		cframe = midCF * CFrame.new(0, pillarH + 1.40, -1.0),
		color = st.glow,
		material = Enum.Material.Neon,
		canCollide = false,
		canQuery = false,
		parent = parent,
	})
	for toeIdx, tx in ipairs({ -0.82, 0, 0.82 }) do
		makePart({
			name = "GatePawToe_" .. toeIdx,
			size = Vector3.new(0.46, 0.46, 0.28),
			cframe = midCF * CFrame.new(tx, pillarH + 2.06 - math.abs(tx) * 0.14, -1.0),
			color = st.glow,
			material = Enum.Material.Neon,
			canCollide = false,
			canQuery = false,
			parent = parent,
		})
	end
end

local TERRITORY_SIDE_RAILS: { [string]: boolean } = {
	Left_RailTop = true,
	Left_RailBot = true,
	Right_RailTop = true,
	Right_RailBot = true,
}

local TERRITORY_REAR_CORNERS: { [string]: boolean } = {
	Left_Post_0 = true,
	Left_StoneFoot_0 = true,
	Left_LampCap_0 = true,
	Left_Lantern_0 = true,
	Right_Post_0 = true,
	Right_StoneFoot_0 = true,
	Right_LampCap_0 = true,
	Right_Lantern_0 = true,
}

local function syncTerritoryFenceToPenDepth(plotModel: Model, plotCF: CFrame, zBack: number)
	local plotIndex = tonumber(plotModel:GetAttribute("PlotIndex"))
	if not plotIndex or plotIndex <= 0 then
		local numStr = string.match(plotModel.Name, "^Plot_(%d+)$")
		plotIndex = if numStr then tonumber(numStr) else nil
	end
	if not plotIndex or plotIndex <= 0 then
		return
	end

	local gw = workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local pfFolder = if hub then hub:FindFirstChild("PlotTerritoryFences") else nil
	local fenceModel = if pfFolder then pfFolder:FindFirstChild("PlotFence_" .. tostring(plotIndex)) else nil
	if not fenceModel then
		return
	end

	local frontZ = -31.2
	local baseBackZ = 31.2
	local targetBackZ = math.max(baseBackZ, zBack - 0.3)

	-- Clean old dynamically added intermediate extension posts
	local oldExt = fenceModel:FindFirstChild("DynamicExtPosts")
	if oldExt then
		oldExt:Destroy()
	end

	-- Update existing rails (stretch seamlessly to targetBackZ) and rear wing/corner parts (slide to targetBackZ)
	for _, ch in ipairs(fenceModel:GetChildren()) do
		if ch:IsA("BasePart") then
			local n = ch.Name
			if TERRITORY_SIDE_RAILS[n] then
				local relCF = plotCF:ToObjectSpace(ch.CFrame)
				local rotOnly = relCF - relCF.Position
				local newLen = targetBackZ - frontZ
				local midZ = (frontZ + targetBackZ) * 0.5
				ch.Size = Vector3.new(ch.Size.X, ch.Size.Y, newLen)
				ch.CFrame = plotCF * CFrame.new(relCF.Position.X, relCF.Position.Y, midZ) * rotOnly
			elseif TERRITORY_REAR_CORNERS[n] or string.sub(n, 1, 6) == "RearL_" or string.sub(n, 1, 6) == "RearR_" then
				local relCF = plotCF:ToObjectSpace(ch.CFrame)
				local rotOnly = relCF - relCF.Position
				ch.CFrame = plotCF * CFrame.new(relCF.Position.X, relCF.Position.Y, targetBackZ) * rotOnly
			end
		end
	end

	-- Add matching intermediate wooden fence posts, cobblestone feet & alternating warm lanterns along the extended span
	if targetBackZ > baseBackZ + 0.5 then
		local extFolder = Instance.new("Folder")
		extFolder.Name = "DynamicExtPosts"
		extFolder.Parent = fenceModel

		local stepIdx = 0
		local zPos = baseBackZ
		while zPos <= targetBackZ - 3.9 do
			for _, sideSign in ipairs({ -1, 1 }) do
				local xPos = sideSign * 31.2
				local tag = (if sideSign < 0 then "LeftExt_" else "RightExt_") .. tostring(stepIdx)
				makePart({
					name = tag .. "_StoneFoot",
					size = Vector3.new(1.15, 0.65, 1.15),
					cframe = plotCF * CFrame.new(xPos, 1.32, zPos),
					color = Color3.fromRGB(154, 150, 144),
					material = Enum.Material.Cobblestone,
					canCollide = false,
					canQuery = false,
					parent = extFolder,
				})
				makePart({
					name = tag .. "_Post",
					size = Vector3.new(0.68, 3.10, 0.68),
					cframe = plotCF * CFrame.new(xPos, 2.55, zPos),
					color = Color3.fromRGB(108, 64, 34),
					material = Enum.Material.Wood,
					canCollide = false,
					canQuery = false,
					parent = extFolder,
				})
				if stepIdx % 2 == 0 then
					makePart({
						name = tag .. "_LampCap",
						size = Vector3.new(1.05, 0.30, 1.05),
						cframe = plotCF * CFrame.new(xPos, 4.20, zPos),
						color = Color3.fromRGB(72, 42, 24),
						material = Enum.Material.SmoothPlastic,
						canCollide = false,
						canQuery = false,
						parent = extFolder,
					})
					makePart({
						name = tag .. "_Lantern",
						size = Vector3.new(0.70, 0.72, 0.70),
						cframe = plotCF * CFrame.new(xPos, 4.70, zPos),
						color = Color3.fromRGB(255, 212, 92),
						material = Enum.Material.Neon,
						canCollide = false,
						canQuery = false,
						parent = extFolder,
					})
				end
			end
			stepIdx += 1
			zPos += 7.8
		end
	end
end

function PlotVisualBuilder.BuildPenFences(plotModel: Model, plotCF: CFrame, penLevel: number)
	-- Clear old fence container & legacy single-part fences
	local old = plotModel:FindFirstChild("PenFenceVisuals")
	if old then
		old:Destroy()
	end
	for _, legacyName in ipairs({ "FenceBack", "FenceLeft", "FenceRight", "FenceFront_-16.5", "FenceFront_16.5" }) do
		local leg = plotModel:FindFirstChild(legacyName)
		if leg then
			leg:Destroy()
		end
	end

	local lv = math.max(1, math.floor(tonumber(penLevel) or 1))
	local tier = PlotVisualBuilder.GetPenTier(lv)
	local subLevel = (lv - 1) % 3
	local st = PEN_TIER_STYLES[tier] or PEN_TIER_STYLES[1]
	local folder = Instance.new("Model")
	folder.Name = "PenFenceVisuals"
	folder.Parent = plotModel

	local surfaceY = PlotVisualBuilder.GetPlotSurfaceY(plotCF)
	-- True 1:1 square (40x40) at Lv. 1; fixed front gate at Z = -8.5 and expands +2.5 studs backward (+Z) per level
	local penWidth = 40.0
	local xFence = 20.5
	local zFront = -8.5
	local penDepth = 40.0 + (lv - 1) * 2.5
	local zBack = zFront + penDepth
	local zCenter = (zFront + zBack) * 0.5
	local rotOnly = plotCF - plotCF.Position

	local paddock = plotModel:FindFirstChild("OpenPaddockFloor")
	if paddock and paddock:IsA("BasePart") then
		paddock.Size = Vector3.new(penWidth, 0.08, penDepth)
		paddock.CFrame = plotCF * CFrame.new(0, 1.00, zCenter)
		paddock.Color = st.paddock
	end

	-- Extend PlotBase foundation seamlessly backward (+Z) when pen grows beyond default Z=+32
	if lv > 1 and (zBack + 2.5 > 32.0) then
		local extLen = (zBack + 2.5) - 32.0
		local extMidZ = 32.0 + extLen * 0.5
		makePart({
			name = "PlotBaseRearExt",
			size = Vector3.new(64, 2, extLen),
			cframe = plotCF * CFrame.new(0, 0, extMidZ),
			color = Color3.fromRGB(108, 184, 88),
			material = Enum.Material.Plastic,
			materialVariant = "Studs",
			studded = true,
			parent = folder,
		})
	end

	-- Flush Sanctuary Threshold & Inner Border Trim around OpenPaddockFloor
	makePart({
		name = "GateThresholdOuter",
		size = Vector3.new(12.2, 0.06, 4.2),
		cframe = plotCF * CFrame.new(0, 1.03, zFront),
		color = st.curb,
		material = st.curbMat,
		canCollide = false,
		canQuery = false,
		parent = folder,
	})
	makePart({
		name = "GateThresholdInlay",
		size = Vector3.new(10.8, 0.07, 3.0),
		cframe = plotCF * CFrame.new(0, 1.035, zFront),
		color = st.walkway,
		material = Enum.Material.SmoothPlastic,
		canCollide = false,
		canQuery = false,
		parent = folder,
	})
	for idx, borderSpec in ipairs({
		{ sz = Vector3.new(penWidth + 0.6, 0.06, 1.15), pos = Vector3.new(0, 1.03, zBack - 0.6) },
		{ sz = Vector3.new(1.15, 0.06, penDepth - 0.6), pos = Vector3.new(-penWidth * 0.5 + 0.55, 1.03, zCenter) },
		{ sz = Vector3.new(1.15, 0.06, penDepth - 0.6), pos = Vector3.new(penWidth * 0.5 - 0.55, 1.03, zCenter) },
	}) do
		makePart({
			name = "PaddockWalkTrim_" .. idx,
			size = borderSpec.sz,
			cframe = plotCF * CFrame.new(borderSpec.pos),
			color = st.walkway,
			material = st.curbMat,
			canCollide = false,
			canQuery = false,
			parent = folder,
		})
	end

	-- 5 Sculpted Perimeter Fence Runs
	buildFenceSegment(folder, Vector3.new(-xFence, 0, zBack), Vector3.new(xFence, 0, zBack), plotCF, surfaceY, tier)
	buildFenceSegment(folder, Vector3.new(-xFence, 0, zFront), Vector3.new(-xFence, 0, zBack), plotCF, surfaceY, tier)
	buildFenceSegment(folder, Vector3.new(xFence, 0, zFront), Vector3.new(xFence, 0, zBack), plotCF, surfaceY, tier)
	buildFenceSegment(folder, Vector3.new(-xFence, 0, zFront), Vector3.new(-6.8, 0, zFront), plotCF, surfaceY, tier)
	buildFenceSegment(folder, Vector3.new(6.8, 0, zFront), Vector3.new(xFence, 0, zFront), plotCF, surfaceY, tier)

	-- 4 Corner Bastion Lantern Towers (present from Lv. 1+)
	for idx, cLocal in ipairs({
		Vector3.new(-xFence, 0, zFront),
		Vector3.new(xFence, 0, zFront),
		Vector3.new(-xFence, 0, zBack),
		Vector3.new(xFence, 0, zBack),
	}) do
		local wp = (plotCF * CFrame.new(cLocal)).Position
		buildCornerLanternPost(folder, Vector3.new(wp.X, surfaceY, wp.Z), st, tier, tostring(idx))
	end

	-- Signature Multi-Tiered Sanctuary Gate Archway (present from Lv. 1+)
	buildSanctuaryGateArchway(folder, plotCF, surfaceY, zFront, st, tier)

	-- Flanking Front Entry Hedge Planters (kept cleanly between gate and side fences)
	for sideIdx, fx in ipairs({ -11.4, 11.4 }) do
		local fp = (plotCF * CFrame.new(fx, 0, zFront - 1.25)).Position
		local fCF = CFrame.new(fp.X, surfaceY, fp.Z) * rotOnly
		makePart({
			name = "EntryPlanterBox_" .. sideIdx,
			size = Vector3.new(4.4, 0.72, 1.35),
			cframe = fCF * CFrame.new(0, 0.36, 0),
			color = st.curb,
			material = st.curbMat,
			canCollide = false,
			canQuery = false,
			parent = folder,
		})
		makePart({
			name = "EntryPlanterRim_" .. sideIdx,
			size = Vector3.new(4.65, 0.16, 1.55),
			cframe = fCF * CFrame.new(0, 0.74, 0),
			color = st.trim,
			material = Enum.Material.Metal,
			canCollide = false,
			canQuery = false,
			parent = folder,
		})
		makePart({
			name = "EntryPlanterBush_" .. sideIdx,
			size = Vector3.new(3.8, 0.62, 0.95),
			cframe = fCF * CFrame.new(0, 1.05, 0),
			color = if tier >= 5 then Color3.fromRGB(48, 178, 152) else Color3.fromRGB(72, 172, 68),
			material = Enum.Material.Grass,
			canCollide = false,
			canQuery = false,
			parent = folder,
		})
		for bIdx, bx in ipairs({ -1.2, 0, 1.2 }) do
			makePart({
				name = "EntryBlossom_" .. sideIdx .. "_" .. bIdx,
				size = Vector3.new(0.42, 0.32, 0.42),
				cframe = fCF * CFrame.new(bx, 1.44, 0),
				color = st.glow,
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
				parent = folder,
			})
		end
	end

	-- Progressive Accessories: Sub-Level +1 / Tier 2+ (Side Wall Planter Beds)
	if subLevel >= 1 or tier >= 2 then
		for boxIdx, bLocal in ipairs({
			Vector3.new(-(xFence + 1.45), 0, zCenter),
			Vector3.new(xFence + 1.45, 0, zCenter),
		}) do
			local bp = (plotCF * CFrame.new(bLocal)).Position
			local sCF = CFrame.new(bp.X, surfaceY, bp.Z) * rotOnly
			makePart({
				name = "SidePlanterBox_" .. boxIdx,
				size = Vector3.new(1.45, 0.75, 7.2),
				cframe = sCF * CFrame.new(0, 0.37, 0),
				color = st.curb,
				material = st.curbMat,
				canCollide = false,
				canQuery = false,
				parent = folder,
			})
			makePart({
				name = "SidePlanterFlora_" .. boxIdx,
				size = Vector3.new(1.0, 0.56, 6.4),
				cframe = sCF * CFrame.new(0, 0.96, 0),
				color = if tier >= 5 then Color3.fromRGB(52, 186, 158) else Color3.fromRGB(76, 178, 72),
				material = Enum.Material.Grass,
				canCollide = false,
				canQuery = false,
				parent = folder,
			})
		end
	end

	-- Progressive Accessories: Sub-Level +2 / Tier 3+ (Rear Sanctuary Crystal Pedestals)
	if subLevel >= 2 or tier >= 3 then
		for sideIdx, sx in ipairs({ -13.0, 0, 13.0 }) do
			local wp = (plotCF * CFrame.new(sx, 0, zBack - 2.3)).Position
			local tCF = CFrame.new(wp.X, surfaceY, wp.Z) * rotOnly
			makePart({
				name = "RearPedestalFoot_" .. sideIdx,
				size = Vector3.new(2.7, 0.9, 2.7),
				cframe = tCF * CFrame.new(0, 0.45, 0),
				color = st.curb,
				material = st.curbMat,
				canCollide = false,
				canQuery = false,
				parent = folder,
			})
			makePart({
				name = "RearPedestalShaft_" .. sideIdx,
				size = Vector3.new(1.75, 4.1, 1.75),
				cframe = tCF * CFrame.new(0, 2.5, 0),
				color = st.post,
				material = st.postMat,
				canCollide = false,
				canQuery = false,
				parent = folder,
			})
			makePart({
				name = "RearPedestalCap_" .. sideIdx,
				size = Vector3.new(2.25, 0.36, 2.25),
				cframe = tCF * CFrame.new(0, 4.7, 0),
				color = st.trim,
				material = Enum.Material.Metal,
				canCollide = false,
				canQuery = false,
				parent = folder,
			})
			makePart({
				name = "RearPedestalGem_" .. sideIdx,
				size = Vector3.new(1.35, 1.35, 1.35),
				cframe = tCF * CFrame.new(0, 5.8, 0) * CFrame.Angles(0, math.rad(45), math.rad(45)),
				color = st.glow,
				material = Enum.Material.Neon,
				canCollide = false,
				canQuery = false,
				parent = folder,
			})
		end
	end

	-- Kandang tidak punya collider: semua part pagar/dekorasi tembus, kecuali lantai perluasan plot
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "PlotBaseRearExt" then
			d.CanCollide = false
			d.CanQuery = false
		end
	end

	syncTerritoryFenceToPenDepth(plotModel, plotCF, zBack)

	plotModel:SetAttribute("AppliedPenTier", tier)
	plotModel:SetAttribute("AppliedPenLevel", lv)
end

function PlotVisualBuilder.BuildTreadmillTier(plotModel: Model, plotCF: CFrame, treadLevel: number)
	-- Remove previous visual models cleanly
	for _, oldName in ipairs({ "TreadmillVisual", "Hero_Treadmill_AI", "Hero_Treadmill" }) do
		local ex = plotModel:FindFirstChild(oldName)
		if ex then
			ex:Destroy()
		end
	end

	local lv = PlotVisualBuilder.GetTreadmillTier(treadLevel)
	local surfaceY = PlotVisualBuilder.GetPlotSurfaceY(plotCF)
	local treadScale = 0.84

	-- Base CFrame at front-right of plot; local +Z points toward front road (where tall screen console sits)
	-- Player stands at local -Z on the belt and faces +Z (toward the screen console!).
	local treadBaseCF = plotCF * CFrame.new(12, 0, -23.5) * CFrame.Angles(0, math.pi, 0)
	local rotOnly = treadBaseCF - treadBaseCF.Position
	local groundedCF = CFrame.new(treadBaseCF.Position.X, surfaceY, treadBaseCF.Position.Z) * rotOnly

	local treadModel = VoxelTreadmillBuilder.Build(lv, groundedCF)
	treadModel.Name = "TreadmillVisual"
	treadModel:SetAttribute("TreadScale", treadScale)
	for _, d in ipairs(treadModel:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	pcall(function()
		treadModel:ScaleTo(treadScale)
	end)
	treadModel.Parent = plotModel

	local beltHeight = if lv == 10 then 1.59 elseif lv == 11 then 2.11 else 1.325
	local beltSurfaceY = surfaceY + beltHeight * treadScale

	-- Non-colliding floor marker so the treadmill never blocks players walking over it
	local beltCollider = makePart({
		name = "BeltFloorCollider",
		size = Vector3.new(4.2, 0.3, 8.6),
		cframe = CFrame.new(treadBaseCF.Position.X, beltSurfaceY - 0.15, treadBaseCF.Position.Z)
			* rotOnly
			* CFrame.new(0, 0, -0.4),
		color = Color3.fromRGB(24, 28, 34),
		material = Enum.Material.SmoothPlastic,
		transparency = 1,
		canCollide = false,
		canQuery = false,
		parent = treadModel,
	})
	beltCollider.CanTouch = false

	-- Keep invisible trigger zone for TrainingSystem (NO visible glowing slab on floor!)
	local oldZone = plotModel:FindFirstChild("TreadmillPad")
	if oldZone and oldZone:IsA("BasePart") then
		oldZone.Size = Vector3.new(7.2, 6.0, 10.6)
		oldZone.CFrame = CFrame.new(treadBaseCF.Position.X, surfaceY + 2.5, treadBaseCF.Position.Z) * rotOnly
		oldZone.Transparency = 1
		oldZone.CanCollide = false
		oldZone.CanQuery = false
		oldZone.CanTouch = false
	end

	-- Position TreadmillStandAnchor ON the belt (local z = -0.7) facing +Z (straight into the console screen!)
	local standAnchor = plotModel:FindFirstChild("TreadmillStandAnchor")
	if standAnchor and standAnchor:IsA("BasePart") then
		local standWorldPos = Vector3.new(treadBaseCF.Position.X, beltSurfaceY + 3.05, treadBaseCF.Position.Z)
			+ (rotOnly * Vector3.new(0, 0, -0.7))
		local lookTargetPos = Vector3.new(treadBaseCF.Position.X, beltSurfaceY + 3.05, treadBaseCF.Position.Z)
			+ (rotOnly * Vector3.new(0, 0, 3.0))
		standAnchor.CFrame = CFrame.lookAt(standWorldPos, lookTargetPos)
		standAnchor:SetAttribute("BeltSurfaceY", beltSurfaceY)

		local oldBadge = standAnchor:FindFirstChild("TreadmillStepBadge")
		if oldBadge then
			oldBadge:Destroy()
		end
		local stepBb = Instance.new("BillboardGui")
		stepBb.Name = "TreadmillStepBadge"
		stepBb.Size = UDim2.fromOffset(268, 40)
		stepBb.StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0)
		stepBb.AlwaysOnTop = false
		stepBb.MaxDistance = 85
		stepBb.Enabled = false
		stepBb.Parent = standAnchor

		local row = Instance.new("Frame")
		row.Name = "StepRow"
		row.Size = UDim2.fromScale(1, 1)
		row.BackgroundTransparency = 1
		row.Parent = stepBb

		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		lay.VerticalAlignment = Enum.VerticalAlignment.Center
		lay.Padding = UDim.new(0, 5)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Parent = row

		local speedIcon = Instance.new("ImageLabel")
		speedIcon.Name = "SpeedIcon"
		speedIcon.LayoutOrder = 1
		speedIcon.Size = UDim2.fromOffset(30, 30)
		speedIcon.BackgroundTransparency = 1
		speedIcon.Image = RewardConfig.ICONS.Speed
		speedIcon.ScaleType = Enum.ScaleType.Fit
		speedIcon.Parent = row

		local stepLbl = Instance.new("TextLabel")
		stepLbl.Name = "ValueLabel"
		stepLbl.LayoutOrder = 2
		stepLbl.AutomaticSize = Enum.AutomaticSize.X
		stepLbl.Size = UDim2.fromOffset(0, 36)
		stepLbl.BackgroundTransparency = 1
		stepLbl.Text = "+2/Step"
		stepLbl.TextColor3 = Color3.fromRGB(96, 224, 255)
		stepLbl.Font = Enum.Font.FredokaOne
		stepLbl.TextScaled = false
		stepLbl.TextSize = 24
		stepLbl.Parent = row
		local stepSt = Instance.new("UIStroke")
		stepSt.Thickness = 2.6
		stepSt.Color = Color3.fromRGB(10, 14, 20)
		stepSt.Parent = stepLbl
	end

	plotModel:SetAttribute("AppliedTreadTier", lv)
	plotModel:SetAttribute("AppliedTreadLevel", lv)
end

function PlotVisualBuilder.ApplyImportedUpgradeBoard(board: BasePart, boardType: "Cage" | "Treadmill", groundedCF: CFrame): boolean
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	local kit = if prefabs then prefabs:FindFirstChild("UpgradeBoardVisuals") else nil
	local template = if kit then kit:FindFirstChild(boardType) else nil
	local plaque = if board.Parent then board.Parent:FindFirstChild(board.Name .. "_WoodBase") else nil
	if not template or not template:IsA("Model") or not plaque or not plaque:IsA("BasePart") then
		return false
	end

	local gui = plaque:FindFirstChild("SignGui")
	local frame = if gui and gui:IsA("SurfaceGui") then gui:FindFirstChildOfClass("Frame") else nil
	local subtitle = if frame then frame:FindFirstChild("Subtitle") else nil
	local price = if frame then frame:FindFirstChild("PriceButton") else nil
	local plaqueSize = template:GetAttribute("PlaqueSize")
	local plaqueOffset = template:GetAttribute("PlaqueOffset")
	local hitboxSize = template:GetAttribute("HitboxSize")
	if not frame or not subtitle or not subtitle:IsA("TextLabel") or not price or not price:IsA("TextLabel")
		or typeof(plaqueSize) ~= "Vector3" or typeof(plaqueOffset) ~= "Vector3" or typeof(hitboxSize) ~= "Vector3"
	then
		return false
	end

	local visual = template:Clone()
	visual.Name = "VisualMesh"
	visual:PivotTo(groundedCF)
	local previous = board:FindFirstChild("VisualMesh")
	if previous then
		previous:Destroy()
	end
	visual.Parent = board
	board:SetAttribute("UpgradeBoardAssetId", template:GetAttribute("UpgradeBoardAssetId"))
	board.Size = hitboxSize
	board.CFrame = groundedCF * CFrame.new(0, hitboxSize.Y / 2, -0.12)

	plaque.Transparency = 1
	plaque.CastShadow = false
	plaque.CanCollide = false
	plaque.CanQuery = false
	plaque.CanTouch = false
	plaque.Size = plaqueSize
	plaque.CFrame = groundedCF * CFrame.new(plaqueOffset)
	frame.BackgroundTransparency = 1
	local border = frame:FindFirstChildOfClass("UIStroke")
	if border then
		border.Enabled = false
	end
	subtitle.Position = UDim2.fromScale(0.055, 0.125)
	subtitle.Size = UDim2.fromScale(0.605, 0.75)
	price.Position = UDim2.fromScale(0.73, 0.145)
	price.Size = UDim2.fromScale(0.23, 0.71)
	return true
end

function PlotVisualBuilder.BuildUpgradeSignboard(opts: {
	name: string,
	boardType: ("Cage" | "Treadmill")?,
	boardCF: CFrame,
	surfaceY: number,
	titleText: string,
	subText: string,
	priceText: string,
	accentColor: Color3,
	promptName: string,
	actionText: string,
	objectText: string,
	plotIndex: number,
	parent: Instance,
}): Part
	local rotOnly = opts.boardCF - opts.boardCF.Position
	local basePos = Vector3.new(opts.boardCF.Position.X, opts.surfaceY, opts.boardCF.Position.Z)
	local groundedCF = CFrame.new(basePos) * rotOnly
	local resolvedType: "Cage" | "Treadmill" = opts.boardType
		or (if string.find(opts.name, "Treadmill") then "Treadmill" else "Cage")
	local hitboxW = if resolvedType == "Treadmill" then 8.8 else 7.6

	-- Transparent clickable hitbox framing the full 3D voxel signboard
	local board = makePart({
		name = opts.name,
		size = Vector3.new(hitboxW, 6.4, 2.0),
		cframe = groundedCF * CFrame.new(0, 3.4, 0),
		color = Color3.fromRGB(198, 112, 42),
		material = Enum.Material.SmoothPlastic,
		canCollide = false,
		transparency = 1,
		parent = opts.parent,
	})
	board.CanTouch = false
	board.CastShadow = false
	board:SetAttribute("PlotIndex", opts.plotIndex)

	VoxelUpgradeSignBuilder.Build({
		boardType = resolvedType,
		groundedCF = groundedCF,
		subText = opts.subText,
		priceText = opts.priceText,
		parent = board,
		plaqueParent = opts.parent,
		plaqueName = opts.name .. "_WoodBase",
	})
	PlotVisualBuilder.ApplyImportedUpgradeBoard(board, resolvedType, groundedCF)

	local cd = Instance.new("ClickDetector")
	cd.Name = opts.promptName .. "_Click"
	cd.MaxActivationDistance = 24
	cd.Parent = board

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = opts.promptName
	prompt.ActionText = opts.actionText
	prompt.ObjectText = opts.objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = board

	return board
end

function PlotVisualBuilder.UpdateUpgradeBoardGui(board: Instance?, titleText: string, subText: string, priceText: string, isMaxed: boolean?)
	if not board then
		return
	end
	local plaqueSibling = if board.Parent then board.Parent:FindFirstChild(board.Name .. "_WoodBase") else nil
	local targets = { board, plaqueSibling }
	for _, target in ipairs(targets) do
		if target then
			for _, guiName in ipairs({ "SignGui", "SignGuiBack" }) do
				local gui = target:FindFirstChild(guiName, true)
				local frame = if gui then gui:FindFirstChildOfClass("Frame") else nil
				if frame then
					local title = frame:FindFirstChild("Title")
					if title and title:IsA("TextLabel") then
						title.Text = titleText
					end
					local sub = frame:FindFirstChild("Subtitle")
					if sub and sub:IsA("TextLabel") then
						sub.Text = subText
					end
					local btn = frame:FindFirstChild("PriceButton")
					if btn and btn:IsA("TextLabel") then
						btn.Text = priceText
						btn.BackgroundColor3 = if isMaxed then Color3.fromRGB(245, 194, 48) else Color3.fromRGB(78, 214, 48)
					end
				end
			end
		end
	end
	local prompt = board:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ActionText = if isMaxed then "Max Level" else "Upgrade"
		prompt.ObjectText = if prompt.Name == "UpgradePenPrompt"
			then "Cage"
			elseif prompt.Name == "UpgradeTreadmillPrompt" then "Treadmill"
			else titleText
	end
end

function PlotVisualBuilder.UpdateCashPileVisual(plotModel: Model, unclaimedCoins: number, incomePerSec: number): number
	if plotModel:FindFirstChild("CashCollectorPad_Visual") then
		local legacyPile = plotModel:FindFirstChild("VoxelCashPile")
		if legacyPile then
			legacyPile:Destroy()
		end
		return VoxelCashStorageBuilder.UpdateState(plotModel, unclaimedCoins, incomePerSec)
	end

	local cashPad = plotModel:FindFirstChild("CashCollectorPad")
	if not cashPad or not cashPad:IsA("BasePart") then
		return 0
	end

	local targetBundles = 0
	if unclaimedCoins >= 1 then
		local ratio = if incomePerSec > 0 then (unclaimedCoins / incomePerSec) else (math.log10(1 + unclaimedCoins) * 4)
		targetBundles = math.clamp(math.ceil(ratio / 2.0), 1, 24)
	end

	local pileModel = plotModel:FindFirstChild("VoxelCashPile")
	if not pileModel or not pileModel:IsA("Model") then
		if pileModel then pileModel:Destroy() end
		local nm = Instance.new("Model")
		nm.Name = "VoxelCashPile"
		nm.Parent = plotModel
		pileModel = nm
	end
	local pm = pileModel :: Model
	if pm:GetAttribute("BundleCount") == targetBundles then
		return targetBundles
	end

	pm:ClearAllChildren()
	pm:SetAttribute("BundleCount", targetBundles)

	for i = 1, targetBundles do
		local layer = math.floor((i - 1) / 12)
		local idxInLayer = (i - 1) % 12
		local col = idxInLayer % 4
		local row = math.floor(idxInLayer / 4)
		local ox = (col - 1.5) * 1.45
		local oz = (row - 1.0) * 1.85
		local oy = 0.38 + layer * 0.30
		local isGold = (i > 20)
		local yaw = ((i * 19) % 15 - 7) * 0.025
		local billCF = cashPad.CFrame * CFrame.new(ox, oy, oz) * CFrame.Angles(0, yaw, 0)

		local bill = makePart({
			name = "CashBundle_" .. i,
			size = Vector3.new(1.18, 0.26, 0.68),
			cframe = billCF,
			color = if isGold then Color3.fromRGB(255, 206, 54) else Color3.fromRGB(68, 204, 92),
			material = if isGold then Enum.Material.Metal else Enum.Material.SmoothPlastic,
			canCollide = false,
			canQuery = false,
			parent = pm,
		})
		bill.CastShadow = false

		if not isGold then
			local band = makePart({
				name = "Band_" .. i,
				size = Vector3.new(0.32, 0.28, 0.72),
				cframe = billCF,
				color = Color3.fromRGB(242, 246, 242),
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				canQuery = false,
				parent = pm,
			})
			band.CastShadow = false
		end
	end

	return targetBundles
end

function PlotVisualBuilder.ApplyPlotEvolution(plotModel: Model, penLevel: number, treadmillLevel: number)
	local base = plotModel.PrimaryPart or plotModel:FindFirstChild("PlotBase")
	if not base or not base:IsA("BasePart") then
		return
	end
	local plotCF = base.CFrame

	local cleanPenLv = math.max(1, math.floor(tonumber(penLevel) or 1))
	if plotModel:GetAttribute("AppliedPenLevel") ~= cleanPenLv then
		PlotVisualBuilder.BuildPenFences(plotModel, plotCF, cleanPenLv)
	end

	local targetTreadLv = PlotVisualBuilder.GetTreadmillTier(treadmillLevel)
	local treadmill = plotModel:FindFirstChild("TreadmillVisual")
	if plotModel:GetAttribute("AppliedTreadLevel") ~= targetTreadLv
		or not treadmill
		or not treadmill:IsA("Model")
		or treadmill:GetAttribute("Level") ~= targetTreadLv
	then
		PlotVisualBuilder.BuildTreadmillTier(plotModel, plotCF, targetTreadLv)
	else
		WildTreadmillVisuals.Apply(treadmill, targetTreadLv)
	end
end

return PlotVisualBuilder
