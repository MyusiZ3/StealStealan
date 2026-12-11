--!strict
-- BackpackHotbarController.luau
-- Custom Thumbnail-Only Bottom Hotbar (1..9 + Orange Backpack Counter), Floating Hover / Hold Tooltip,
-- Unified Desktop+Mobile Drag-and-Drop, and Image-2 Dense Thumbnail Inventory Grid.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local LassoConfig = require(ReplicatedStorage.Config.LassoConfig)
local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local AnimalVisualBuilder = require(ReplicatedStorage.Modules.AnimalVisualBuilder)
local RarityEffects = require(ReplicatedStorage.Modules.RarityEffects)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local localPlayer = Players.LocalPlayer

local BackpackHotbarController = {}

export type ControllerDeps = {
	gui: ScreenGui,
	hudRoot: Frame,
	playerGui: PlayerGui,
	invWindow: Frame,
	getProfile: () -> Types.PlayerProfileSchema?,
	getCurrentModal: () -> string?,
	openModal: (name: string?) -> (),
	playClickSFX: () -> (),
	onSelectionChanged: () -> (),
	showToast: (msg: string) -> (),
}

export type TooltipInfo = {
	title: string,
	rarity: string,
	rarityCol: Color3,
	stat1: string,
	stat1Col: Color3?,
	stat2: string?,
	stat3: string?,
}

export type ItemDescriptor = {
	key: string,
	kind: "Lasso" | "Vehicle" | "Crate" | "Pet",
	uid: string,
	sortTier: number,
	sortIncome: number,
	sortTime: number,
	rarity: string,
	rarityCol: Color3,
	searchKey: string,
	locked: boolean,
	inPen: boolean,
	isMerged: boolean,
	isEquipped: boolean,
	tooltip: TooltipInfo,
	iconAsset: string?,
	thumbKey: string?,
	vehicleDef: Types.VehicleDefinition?,
	builder: () -> Model?,
}

local CUSTOM_SLOT_MIN = 3
local CUSTOM_SLOT_MAX = 9

local KEY_BY_NUM: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
}

local function makeCorner(parent: Instance, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

local function makeStroke(parent: Instance, thick: number, col: Color3, trans: number?): UIStroke
	local st = Instance.new("UIStroke")
	st.Thickness = thick
	st.Color = col
	st.Transparency = trans or 0
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = parent
	return st
end

local function makeTextLabel(parent: Instance, text: string, size: UDim2, pos: UDim2, col: Color3, textSz: number, strokeThick: number?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = col
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = textSz
	lbl.Parent = parent
	if strokeThick and strokeThick > 0 then
		local ts = Instance.new("UIStroke")
		ts.Thickness = strokeThick
		ts.Color = Color3.fromRGB(10, 12, 18)
		ts.Parent = lbl
	end
	return lbl
end

local viewportFrameTemplates: { [string]: ViewportFrame } = {}
local viewportFrameOrder: { string } = {}
local MAX_VIEWPORT_FRAME_TEMPLATES = 360

local function cacheViewportFrameTemplate(key: string, vp: ViewportFrame)
	if viewportFrameTemplates[key] ~= nil then
		return
	end
	viewportFrameTemplates[key] = vp
	table.insert(viewportFrameOrder, key)
	while #viewportFrameOrder > MAX_VIEWPORT_FRAME_TEMPLATES do
		local oldest = table.remove(viewportFrameOrder, 1)
		if oldest then
			local oldVp = viewportFrameTemplates[oldest]
			viewportFrameTemplates[oldest] = nil
			if oldVp then
				oldVp:Destroy()
			end
		end
	end
end

local function cloneCachedViewportInto(holder: Instance, templateVp: ViewportFrame)
	for _, ch in ipairs(holder:GetChildren()) do
		ch:Destroy()
	end
	local vp = templateVp:Clone()
	local cam = vp:FindFirstChildOfClass("Camera")
	if cam then
		vp.CurrentCamera = cam
	end
	vp.Parent = holder
end

local function buildViewportFrameForModel(m: Model): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Interactable = false
	vp.Ambient = Color3.fromRGB(200, 210, 224)
	vp.LightColor = Color3.fromRGB(255, 250, 240)
	vp.LightDirection = Vector3.new(-1, -1, -1)

	-- Static anchored preview parts render directly inside ViewportFrame with zero WorldModel physics broadphase cost
	m.Parent = vp

	AnimalVisualBuilder.FrameViewportCamera(vp, m, {
		fov = 30,
		yawDeg = 30,
		pitchDeg = 16,
		fill = 0.95,
		aspect = 1.0,
	})
	return vp
end

local function mountViewportModel(holder: Instance, m: Model, thumbKey: string?)
	if thumbKey and thumbKey ~= "" and viewportFrameTemplates[thumbKey] == nil then
		local tplVp = buildViewportFrameForModel(m)
		cacheViewportFrameTemplate(thumbKey, tplVp)
		if holder.Parent then
			cloneCachedViewportInto(holder, tplVp)
		end
		return
	end
	for _, ch in ipairs(holder:GetChildren()) do
		ch:Destroy()
	end
	local vp = buildViewportFrameForModel(m)
	vp.Parent = holder
end

local function populateViewportThumb(holder: Instance, builder: () -> Model?, thumbKey: string?)
	if thumbKey and thumbKey ~= "" then
		local cachedVp = viewportFrameTemplates[thumbKey]
		if cachedVp then
			if holder.Parent then
				cloneCachedViewportInto(holder, cachedVp)
			end
			return
		end
	end
	local ok, m = pcall(builder)
	if not ok or not m then
		return
	end
	if not holder.Parent then
		if thumbKey and thumbKey ~= "" and viewportFrameTemplates[thumbKey] == nil then
			local tplVp = buildViewportFrameForModel(m)
			cacheViewportFrameTemplate(thumbKey, tplVp)
		else
			m:Destroy()
		end
		return
	end
	mountViewportModel(holder, m, thumbKey)
end

local function populateItemThumb(holder: Instance, desc: ItemDescriptor)
	if desc.iconAsset and desc.iconAsset ~= "" then
		for _, ch in ipairs(holder:GetChildren()) do
			ch:Destroy()
		end
		local img = Instance.new("ImageLabel")
		img.Name = "SpriteThumbIcon"
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.fromScale(0.5, 0.5)
		img.Size = UDim2.fromScale(0.95, 0.95)
		img.BackgroundTransparency = 1
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = desc.iconAsset
		img.Interactable = false
		img.ZIndex = if holder:IsA("GuiObject") then holder.ZIndex else 1
		img.Parent = holder
		return
	end
	populateViewportThumb(holder, desc.builder, desc.thumbKey)
end

local function buildOrangeBackpackIcon(parent: Instance)
	local wrap = Instance.new("Frame")
	wrap.Size = UDim2.fromScale(0.76, 0.78)
	wrap.Position = UDim2.fromScale(0.12, 0.12)
	wrap.BackgroundTransparency = 1
	wrap.Interactable = false
	wrap.Parent = parent

	-- Top strap handle
	local handle = Instance.new("Frame")
	handle.Size = UDim2.fromScale(0.36, 0.16)
	handle.Position = UDim2.fromScale(0.32, 0.02)
	handle.BackgroundColor3 = Color3.fromRGB(154, 72, 22)
	handle.ZIndex = 2
	handle.Parent = wrap
	makeCorner(handle, 4)
	makeStroke(handle, 1.8, Color3.fromRGB(48, 22, 8))

	-- Main orange bag body
	local body = Instance.new("Frame")
	body.Size = UDim2.fromScale(0.84, 0.80)
	body.Position = UDim2.fromScale(0.08, 0.15)
	body.BackgroundColor3 = Color3.fromRGB(246, 136, 42)
	body.ZIndex = 3
	body.Parent = wrap
	makeCorner(body, 9)
	makeStroke(body, 2.0, Color3.fromRGB(54, 24, 8))

	-- Upper curved flap
	local flap = Instance.new("Frame")
	flap.Size = UDim2.fromScale(1.0, 0.44)
	flap.Position = UDim2.fromScale(0, 0)
	flap.BackgroundColor3 = Color3.fromRGB(255, 162, 62)
	flap.ZIndex = 4
	flap.Parent = body
	makeCorner(flap, 8)
	makeStroke(flap, 1.5, Color3.fromRGB(82, 36, 12))

	-- Gold buckle clasps
	for _, bx in ipairs({ 0.20, 0.68 }) do
		local buckle = Instance.new("Frame")
		buckle.Size = UDim2.fromScale(0.12, 0.16)
		buckle.Position = UDim2.fromScale(bx, 0.36)
		buckle.BackgroundColor3 = Color3.fromRGB(255, 214, 74)
		buckle.ZIndex = 5
		buckle.Parent = body
		makeCorner(buckle, 3)
		makeStroke(buckle, 1.2, Color3.fromRGB(64, 34, 8))
	end

	-- Front pocket
	local pocket = Instance.new("Frame")
	pocket.Size = UDim2.fromScale(0.68, 0.36)
	pocket.Position = UDim2.fromScale(0.16, 0.56)
	pocket.BackgroundColor3 = Color3.fromRGB(218, 108, 28)
	pocket.ZIndex = 4
	pocket.Parent = body
	makeCorner(pocket, 6)
	makeStroke(pocket, 1.5, Color3.fromRGB(72, 30, 10))
end

local function findBiomeLabel(biomeId: string): string
	for _, b in ipairs(BiomeConfig) do
		if b.id == biomeId then
			return b.name or biomeId
		end
	end
	return biomeId
end

local function findLassoDef(id: string): Types.LassoDefinition
	for _, l in ipairs(LassoConfig) do
		if l.id == id then
			return l
		end
	end
	return LassoConfig[1]
end

local function findVehicleDef(id: string): Types.VehicleDefinition
	for _, v in ipairs(VehicleConfig) do
		if v.id == id then
			return v
		end
	end
	return VehicleConfig[1]
end

function BackpackHotbarController.Create(deps: ControllerDeps)
	local playerGui = deps.playerGui
	local invWindow = deps.invWindow

	-- Purge any stale overlay ScreenGui from prior UI init
	local staleOv = playerGui:FindFirstChild("BackpackOverlayGui")
	if staleOv then
		staleOv:Destroy()
	end

	local overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "BackpackOverlayGui"
	overlayGui.IgnoreGuiInset = true
	overlayGui.ScreenInsets = Enum.ScreenInsets.None
	overlayGui.ResetOnSpawn = false
	overlayGui.DisplayOrder = 120
	overlayGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	overlayGui.Parent = playerGui

	-- =========================================================================
	-- FLOATING HOVER / LONG-PRESS TOOLTIP CARD (Image 1 & 2 Style)
	-- =========================================================================
	local tooltipCard = Instance.new("Frame")
	tooltipCard.Name = "ItemHoverTooltip"
	tooltipCard.AnchorPoint = Vector2.new(0.5, 1)
	tooltipCard.Size = UDim2.fromOffset(224, 0)
	tooltipCard.AutomaticSize = Enum.AutomaticSize.Y
	tooltipCard.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
	tooltipCard.BackgroundTransparency = 0.06
	tooltipCard.Visible = false
	tooltipCard.Interactable = false
	tooltipCard.ZIndex = 80
	tooltipCard.Parent = overlayGui
	makeCorner(tooltipCard, 12)
	makeStroke(tooltipCard, 2.0, Color3.fromRGB(58, 68, 96))

	local tooltipScale = Instance.new("UIScale")
	tooltipScale.Scale = 1
	tooltipScale.Parent = tooltipCard

	do
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 10)
		pad.PaddingBottom = UDim.new(0, 10)
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = tooltipCard

		local lay = Instance.new("UIListLayout")
		lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Padding = UDim.new(0, 4)
		lay.Parent = tooltipCard
	end

	local ttTitle = makeTextLabel(tooltipCard, "Item", UDim2.new(1, 0, 0, 22), UDim2.new(), Color3.new(1, 1, 1), 17, 2.0)
	ttTitle.LayoutOrder = 1
	ttTitle.TextWrapped = true
	ttTitle.AutomaticSize = Enum.AutomaticSize.Y

	local ttDivider = Instance.new("Frame")
	ttDivider.Size = UDim2.new(0.92, 0, 0, 1)
	ttDivider.BackgroundColor3 = Color3.fromRGB(68, 80, 112)
	ttDivider.BorderSizePixel = 0
	ttDivider.LayoutOrder = 2
	ttDivider.Parent = tooltipCard

	local ttRarity = makeTextLabel(tooltipCard, "Common", UDim2.new(1, 0, 0, 18), UDim2.new(), Color3.new(1, 1, 1), 14, 1.6)
	ttRarity.LayoutOrder = 3

	local ttStat1 = makeTextLabel(tooltipCard, "", UDim2.new(1, 0, 0, 18), UDim2.new(), Color3.fromRGB(255, 118, 166), 14, 1.6)
	ttStat1.LayoutOrder = 4
	ttStat1.TextWrapped = true
	ttStat1.AutomaticSize = Enum.AutomaticSize.Y

	local ttStat2 = makeTextLabel(tooltipCard, "", UDim2.new(1, 0, 0, 16), UDim2.new(), Color3.fromRGB(255, 198, 66), 12, 1.4)
	ttStat2.LayoutOrder = 5
	ttStat2.Font = Enum.Font.GothamBold
	ttStat2.TextWrapped = true
	ttStat2.AutomaticSize = Enum.AutomaticSize.Y

	local ttStat3 = makeTextLabel(tooltipCard, "", UDim2.new(1, 0, 0, 16), UDim2.new(), Color3.fromRGB(92, 245, 152), 12, 1.4)
	ttStat3.LayoutOrder = 6
	ttStat3.Font = Enum.Font.GothamBold
	ttStat3.TextWrapped = true
	ttStat3.AutomaticSize = Enum.AutomaticSize.Y

	local currentHudScale = 1.0
	local currentViewport = Vector2.new(1280, 720)
	local hoveredTooltipTarget: GuiObject? = nil

	local function getAbsoluteBoundsInOverlay(obj: GuiObject): (Vector2, Vector2)
		-- GuiObject.AbsolutePosition is ALWAYS measured relative to the topbar GuiInset origin (0,0 = below topbar),
		-- even inside ScreenGuis with IgnoreGuiInset=true; GetMouseLocation() and overlayGui (IgnoreGuiInset=true)
		-- use raw window coordinates (0,0 = very top-left), so always add GuiService:GetGuiInset()!
		local topInset = GuiService:GetGuiInset()
		local pos = obj.AbsolutePosition
		local sz = obj.AbsoluteSize
		return Vector2.new(pos.X + topInset.X, pos.Y + topInset.Y), sz
	end

	local function showTooltipForTarget(target: GuiObject, info: TooltipInfo)
		hoveredTooltipTarget = target
		ttTitle.Text = info.title
		ttRarity.Text = info.rarity
		RarityEffects.ApplyTextEffect(ttRarity, info.rarity)
		if GameConfig.GetRarityTier(info.rarity) < GameConfig.COSMIC_TIER_THRESHOLD then
			ttRarity.TextColor3 = info.rarityCol
		end

		ttStat1.Text = info.stat1
		ttStat1.TextColor3 = info.stat1Col or Color3.fromRGB(255, 118, 166)
		ttStat1.Visible = (info.stat1 ~= "")

		ttStat2.Text = info.stat2 or ""
		ttStat2.Visible = (info.stat2 ~= nil and info.stat2 ~= "")

		ttStat3.Text = info.stat3 or ""
		ttStat3.Visible = (info.stat3 ~= nil and info.stat3 ~= "")

		tooltipScale.Scale = math.clamp(currentHudScale, 0.72, 1.08)
		local tPos, tSz = getAbsoluteBoundsInOverlay(target)
		local halfW = 114 * tooltipScale.Scale
		local centerX = math.clamp(tPos.X + tSz.X * 0.5, halfW + 10, math.max(halfW + 10, currentViewport.X - halfW - 10))
		local topY = math.max(120 * tooltipScale.Scale, tPos.Y - 10)
		tooltipCard.Position = UDim2.fromOffset(math.round(centerX), math.round(topY))
		tooltipCard.Visible = true
	end

	local function hideTooltip()
		hoveredTooltipTarget = nil
		tooltipCard.Visible = false
	end

	-- =========================================================================
	-- CUSTOM BOTTOM THUMBNAIL HOTBAR (Slots 1..9 + Orange Backpack Button)
	-- =========================================================================
	local hotbar = Instance.new("Frame")
	hotbar.Name = "CustomBottomHotbar"
	hotbar.AnchorPoint = Vector2.new(0.5, 1)
	hotbar.Size = UDim2.fromOffset(634, 62)
	hotbar.Position = UDim2.new(0.5, 0, 1, -8)
	hotbar.BackgroundTransparency = 1
	hotbar.ZIndex = 12
	hotbar.Parent = deps.hudRoot

	local hotbarUiScale = Instance.new("UIScale")
	hotbarUiScale.Scale = 1
	hotbarUiScale.Parent = hotbar

	do
		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		lay.VerticalAlignment = Enum.VerticalAlignment.Bottom
		lay.Padding = UDim.new(0, 6)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Parent = hotbar
	end

	-- Rightmost Orange Backpack Slot (Slot 10)
	local backpackSlotBtn = Instance.new("TextButton")
	backpackSlotBtn.Name = "BackpackToggleSlot"
	backpackSlotBtn.LayoutOrder = 10
	backpackSlotBtn.Size = UDim2.fromOffset(58, 58)
	backpackSlotBtn.BackgroundColor3 = Color3.fromRGB(34, 38, 50)
	backpackSlotBtn.BackgroundTransparency = 0.10
	backpackSlotBtn.Text = ""
	backpackSlotBtn.AutoButtonColor = false
	backpackSlotBtn.ZIndex = 13
	backpackSlotBtn.Parent = hotbar
	makeCorner(backpackSlotBtn, 10)
	local bpSlotStroke = makeStroke(backpackSlotBtn, 2.0, Color3.fromRGB(14, 16, 22))
	buildOrangeBackpackIcon(backpackSlotBtn)

	local bpKeyLbl = makeTextLabel(backpackSlotBtn, "B", UDim2.fromOffset(16, 14), UDim2.fromOffset(4, 2), Color3.fromRGB(238, 244, 255), 11, 1.4)
	bpKeyLbl.Name = "KeybindHint"
	bpKeyLbl.TextXAlignment = Enum.TextXAlignment.Left
	bpKeyLbl.Interactable = false
	bpKeyLbl.ZIndex = 16

	local bpCountBadge = makeTextLabel(
		backpackSlotBtn,
		"0",
		UDim2.fromOffset(30, 18),
		UDim2.new(1, -24, 0, -6),
		Color3.new(1, 1, 1),
		12,
		1.5
	)
	bpCountBadge.Name = "ItemCountBadge"
	bpCountBadge.BackgroundColor3 = Color3.fromRGB(238, 48, 58)
	bpCountBadge.BackgroundTransparency = 0
	bpCountBadge.ZIndex = 16
	makeCorner(bpCountBadge, 9)
	makeStroke(bpCountBadge, 1.6, Color3.fromRGB(16, 14, 18))

	backpackSlotBtn.MouseButton1Click:Connect(function()
		deps.playClickSFX()
		hideTooltip()
		deps.openModal(if deps.getCurrentModal() == "Inventory" then nil else "Inventory")
	end)

	-- =========================================================================
	-- STATE: PINS, DESCRIPTORS, SELECTION, & INV FILTERS
	-- =========================================================================
	type PinnedSlotItem = { kind: "Crate" | "Pet", uid: string }
	local customPins: { [number]: PinnedSlotItem } = {}
	local pinsInitialized = false
	local knownPinUids: { [string]: boolean } = {}
	local manuallyUnpinned: { [string]: boolean } = {}
	local selectedSlot = 0 -- 0=none, 1=lasso, 2=vehicle, 3..9=custom
	local activeTab: "All" | "Pets" | "Crates" | "Locked" | "Gear" = "All"
	local sortMode: "Rarest" | "Income" | "Newest" = "Rarest"
	local searchQuery = ""
	local sellModeActive = false

	-- Persistent slot button frames 1..9
	type HotbarSlotUi = {
		btn: TextButton,
		stroke: UIStroke,
		vpHolder: Frame,
		dot: Frame,
		badgeLbl: TextLabel,
		renderKey: string,
		thumbGen: number,
		desc: ItemDescriptor?,
	}
	local hotbarSlots: { [number]: HotbarSlotUi } = {}
	local destroyed = false

	local cachedDescProfile: any = nil
	local cachedDescMountUid = ""
	local cachedDescRiding = false
	local cachedDescList: { ItemDescriptor } = {}
	local cachedDescByKey: { [string]: ItemDescriptor } = {}

	local function invalidateDescriptorCache()
		cachedDescProfile = nil
	end

	local function buildDescriptors(): ({ ItemDescriptor }, { [string]: ItemDescriptor })
		local profile = deps.getProfile()
		if not profile then
			cachedDescProfile = nil
			return {}, {}
		end
		local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		local isRiding = (localPlayer:GetAttribute("IsRidingVehicle") == true)
		if cachedDescProfile == profile and cachedDescMountUid == activeMountUid and cachedDescRiding == isRiding then
			return cachedDescList, cachedDescByKey
		end

		local list: { ItemDescriptor } = {}
		local byKey: { [string]: ItemDescriptor } = {}

		local roamingSet: { [string]: boolean } = {}
		for _, uid in ipairs(profile.roamingAnimalUids or {}) do
			roamingSet[uid] = true
		end

		-- Crates
		if type(profile.crateInventory) == "table" then
			for uid, crate in pairs(profile.crateInventory) do
				local sp = if typeof(crate.speciesId) == "string" then AnimalConfig.GetById(crate.speciesId) else nil
				local varIdx = tonumber(crate.variantIdx) or (if sp then ((sp.indexNumber % 3) + 1) else 1)
				local cTitle = AnimalVisualBuilder.GetCrateVariantInfo(crate.biomeId, crate.rarity, varIdx)
				local isMerged = (crate.originSource == "Merge")
				local rarCol = (GameConfig.RARITY_COLORS :: any)[crate.rarity] or Color3.fromRGB(168, 182, 172)
				local tier = GameConfig.GetRarityTier(crate.rarity)
				local crRef = crate
				local desc: ItemDescriptor = {
					key = "Crate:" .. uid,
					kind = "Crate",
					uid = uid,
					sortTier = tier,
					sortIncome = tier * 10,
					sortTime = crate.acquiredAt or 0,
					rarity = crate.rarity,
					rarityCol = rarCol,
					searchKey = string.lower(cTitle .. " " .. crate.rarity .. " " .. crate.biomeId),
					locked = false,
					inPen = false,
					isMerged = isMerged,
					isEquipped = false,
					tooltip = {
						title = (if isMerged then "⚡ " else "") .. crate.rarity .. " " .. cTitle,
						rarity = crate.rarity,
						rarityCol = rarCol,
						stat1 = "Place in your Pen to Hatch",
						stat1Col = Color3.fromRGB(108, 255, 168),
						stat2 = "Biome: " .. findBiomeLabel(crate.biomeId),
						stat3 = if isMerged then "Merged Boosted Crate • Drag to Hotbar" else "Click to hold • Drag to Hotbar",
					},
					builder = function()
						return AnimalVisualBuilder.BuildViewportCrateClone(crRef.rarity, crRef.biomeId, varIdx)
					end,
					thumbKey = "Crate:" .. tostring(crate.rarity) .. "|" .. tostring(crate.biomeId) .. "|" .. tostring(varIdx),
				}
				table.insert(list, desc)
				byKey[desc.key] = desc
			end
		end

		-- Pets
		for uid, animal in pairs(profile.inventoryAnimals or {}) do
			local spec = AnimalConfig.GetById(animal.speciesId)
			local rarity = if spec then spec.rarity else "Common"
			local rarCol = (GameConfig.RARITY_COLORS :: any)[rarity] or Color3.fromRGB(168, 182, 172)
			local tier = GameConfig.GetRarityTier(rarity)
			local inc = AnimalConfig.ComputeIncomePerSec(animal)
			local mountMult = AnimalConfig.ComputeMountSpeedStats(animal.speciesId, animal.sizeRatio, animal.mutation)
			local mut = tostring(animal.mutation or "None")
			local prefix = if mut ~= "None" then (mut .. " ") else ""
			local spName = if spec then spec.name else animal.speciesId
			local fullName = prefix .. spName
			local oddsDen = GameConfig.ComputePullOddsDenominator(rarity, mut)
			local inPen = roamingSet[uid] == true
			local isMounted = (activeMountUid == uid)
			local anRef = animal

			local stat3Parts: { string } = {}
			if mut ~= "None" then
				table.insert(stat3Parts, mut)
			end
			table.insert(stat3Parts, "1 in " .. FormatUtil.Number(oddsDen))
			if inPen then
				table.insert(stat3Parts, "In Pen")
			end
			if animal.locked then
				table.insert(stat3Parts, "Locked 🔒")
			end

			local desc: ItemDescriptor = {
				key = "Pet:" .. uid,
				kind = "Pet",
				uid = uid,
				sortTier = tier,
				sortIncome = inc,
				sortTime = animal.acquiredAt or 0,
				rarity = rarity,
				rarityCol = rarCol,
				searchKey = string.lower(fullName .. " " .. rarity .. " " .. mut),
				locked = (animal.locked == true),
				inPen = inPen or isMounted,
				isMerged = false,
				isEquipped = inPen or isMounted,
				tooltip = {
					title = fullName,
					rarity = rarity,
					rarityCol = rarCol,
					stat1 = string.format("+$%s/s", FormatUtil.Number(inc)),
					stat1Col = Color3.fromRGB(255, 118, 166),
					stat2 = string.format("%.2fx Size • %s KG • x%s Ride", animal.sizeRatio or 1, FormatUtil.Weight(animal.weightKg or 5), FormatUtil.Multiplier(mountMult)),
					stat3 = table.concat(stat3Parts, " • "),
				},
				builder = function()
					return AnimalVisualBuilder.BuildViewportAnimalClone(anRef.speciesId, anRef.mutation)
				end,
				thumbKey = "Pet:" .. tostring(animal.speciesId) .. "|" .. mut,
			}
			table.insert(list, desc)
			byKey[desc.key] = desc
		end

		-- Owned Lassos (for Gear tab & Slot 1)
		for _, l in ipairs(LassoConfig) do
			if profile.ownedLassos and profile.ownedLassos[l.id] then
				local lRef = l
				local eq = (profile.equippedLasso == l.id)
				local rarName = l.rarity or "Common"
				local rarCol = ((GameConfig.RARITY_COLORS :: any)[rarName] :: Color3?) or l.beamColor
				local desc: ItemDescriptor = {
					key = "Lasso:" .. l.id,
					kind = "Lasso",
					uid = l.id,
					sortTier = 0,
					sortIncome = l.pullPower,
					sortTime = 0,
					rarity = if eq then "Equipped" else rarName,
					rarityCol = rarCol,
					searchKey = string.lower(l.name .. " " .. rarName .. " lasso"),
					locked = false,
					inPen = false,
					isMerged = false,
					isEquipped = eq,
					iconAsset = l.iconAsset,
					tooltip = {
						title = l.name,
						rarity = string.format("%s Lasso%s", rarName, if eq then " • Equipped" else ""),
						rarityCol = rarCol,
						stat1 = string.format("⚡ %s Pull Power", FormatUtil.Number(l.pullPower)),
						stat1Col = Color3.fromRGB(112, 224, 255),
						stat2 = string.format("Max Range: %dm", l.maxRange),
						stat3 = if eq then "Press [1] to Hold Lasso" else "Click to Equip Lasso",
					},
					builder = function()
						return AnimalVisualBuilder.BuildViewportLassoClone(lRef)
					end,
					thumbKey = "Lasso:" .. l.id,
				}
				table.insert(list, desc)
				byKey[desc.key] = desc
			end
		end

		-- Owned Vehicles (for Gear tab & Slot 2)
		for _, v in ipairs(VehicleConfig) do
			if profile.ownedVehicles and profile.ownedVehicles[v.id] then
				local vRef = v
				local eq = (profile.equippedVehicle == v.id)
				local isRiding = (localPlayer:GetAttribute("IsRidingVehicle") == true)
				local vRar = v.rarity or "Vehicle"
				local vRarCol = if v.rarity then ((GameConfig.RARITY_COLORS :: any)[v.rarity] or v.primaryColor) else v.primaryColor
				local isPrim = (v.rarity == "Primordial")
				local desc: ItemDescriptor = {
					key = "Vehicle:" .. v.id,
					kind = "Vehicle",
					uid = v.id,
					sortTier = if isPrim then 15 else 0,
					sortIncome = v.speedMultiplier,
					sortTime = 0,
					rarity = if eq then "Equipped" else vRar,
					rarityCol = vRarCol,
					searchKey = string.lower(v.name .. " " .. vRar .. " vehicle mount"),
					locked = false,
					inPen = eq and isRiding,
					isMerged = isPrim,
					isEquipped = eq,
					tooltip = {
						title = v.name,
						rarity = if isPrim then "Primordial" elseif eq then "Equipped Vehicle" else (vRar .. " Vehicle"),
						rarityCol = vRarCol,
						stat1 = string.format("x%s Movement Speed", FormatUtil.Number(v.speedMultiplier)),
						stat1Col = Color3.fromRGB(255, 212, 74),
						stat2 = string.format("Tow Capacity: %d Crates • %d Shields", v.towCapacity, v.shieldHits),
						stat3 = if eq
							then (if v.boostDuration then "Press [2]/[V] Ride • [Shift] Void Boost" else "Press [2] to Ride / Dismount")
							else "Click to Equip Vehicle",
					},
					vehicleDef = vRef,
					builder = function()
						return AnimalVisualBuilder.BuildViewportVehicleClone(vRef)
					end,
					thumbKey = "Vehicle:" .. v.id,
				}
				table.insert(list, desc)
				byKey[desc.key] = desc
			end
		end

		cachedDescProfile = profile
		cachedDescMountUid = activeMountUid
		cachedDescRiding = isRiding
		cachedDescList = list
		cachedDescByKey = byKey
		return list, byKey
	end

	local function compactCustomPins(byKey: { [string]: ItemDescriptor }?): ({ PinnedSlotItem }, { [string]: boolean })
		local compacted: { PinnedSlotItem } = {}
		local seen: { [string]: boolean } = {}
		for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
			local p = customPins[s]
			if p then
				local dKey = p.kind .. ":" .. p.uid
				if (not byKey or byKey[dKey]) and not seen[dKey] then
					seen[dKey] = true
					table.insert(compacted, p)
				end
			end
			customPins[s] = nil
		end
		for i, p in ipairs(compacted) do
			customPins[CUSTOM_SLOT_MIN + i - 1] = p
		end
		return compacted, seen
	end

	local function findFirstEmptyCustomSlot(): number?
		for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
			if not customPins[s] then
				return s
			end
		end
		return nil
	end

	local function findPinnedSlotByUid(kind: string, uid: string): number?
		for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
			local p = customPins[s]
			if p and p.kind == kind and p.uid == uid then
				return s
			end
		end
		return nil
	end

	local function reconcilePins(byKey: { [string]: ItemDescriptor }, itemList: { ItemDescriptor })
		local selectedPinBefore: PinnedSlotItem? = if selectedSlot >= CUSTOM_SLOT_MIN and selectedSlot <= CUSTOM_SLOT_MAX
			then customPins[selectedSlot]
			else nil

		local _, seen = compactCustomPins(byKey)

		-- Sort Crates before Pets; within kind, rarest / highest income / newest first
		local cratesAndPets: { ItemDescriptor } = {}
		for _, d in ipairs(itemList) do
			if d.kind == "Crate" or d.kind == "Pet" then
				table.insert(cratesAndPets, d)
			end
		end
		table.sort(cratesAndPets, function(a, b)
			if a.kind ~= b.kind then
				return a.kind == "Crate"
			end
			if a.sortTier ~= b.sortTier then
				return a.sortTier > b.sortTier
			end
			if math.abs(a.sortIncome - b.sortIncome) > 0.01 then
				return a.sortIncome > b.sortIncome
			end
			if a.sortTime ~= b.sortTime then
				return a.sortTime > b.sortTime
			end
			return a.uid < b.uid
		end)

		local newCrates: { ItemDescriptor } = {}
		local newPets: { ItemDescriptor } = {}
		if not pinsInitialized then
			pinsInitialized = true
			for _, d in ipairs(cratesAndPets) do
				knownPinUids[d.uid] = true
			end
		else
			for _, d in ipairs(cratesAndPets) do
				if not knownPinUids[d.uid] then
					knownPinUids[d.uid] = true
					manuallyUnpinned[d.key] = nil
					if d.kind == "Crate" then
						table.insert(newCrates, d)
					elseif d.kind == "Pet" then
						table.insert(newPets, d)
					end
				end
			end
		end

		local replacedSlots: { [number]: boolean } = {}

		-- Newly rescued/received Crates replace a trailing Pet if slots 3..9 are full
		for _, d in ipairs(newCrates) do
			if not seen[d.key] then
				local emptyS = findFirstEmptyCustomSlot()
				if emptyS then
					customPins[emptyS] = { kind = "Crate", uid = d.uid }
					seen[d.key] = true
					replacedSlots[emptyS] = true
				else
					for s = CUSTOM_SLOT_MAX, CUSTOM_SLOT_MIN, -1 do
						local cur = customPins[s]
						if not replacedSlots[s] and cur and cur.kind == "Pet" then
							customPins[s] = { kind = "Crate", uid = d.uid }
							seen[d.key] = true
							replacedSlots[s] = true
							break
						end
					end
				end
			end
		end

		-- Newly hatched / opened Pets automatically appear on the bottom hotbar (fill empty slot, or replace a trailing Pet slot)
		if #newPets > 1 then
			table.sort(newPets, function(a, b)
				if a.sortTime ~= b.sortTime then
					return a.sortTime > b.sortTime
				end
				if a.sortTier ~= b.sortTier then
					return a.sortTier > b.sortTier
				end
				return a.sortIncome > b.sortIncome
			end)
		end
		for _, d in ipairs(newPets) do
			if not seen[d.key] then
				local emptyS = findFirstEmptyCustomSlot()
				if emptyS then
					customPins[emptyS] = { kind = "Pet", uid = d.uid }
					seen[d.key] = true
					replacedSlots[emptyS] = true
				else
					local targetSlot: number? = nil
					-- Prefer replacing a trailing non-selected Pet slot first, then any trailing Pet slot, then any non-fresh slot
					for s = CUSTOM_SLOT_MAX, CUSTOM_SLOT_MIN, -1 do
						local cur = customPins[s]
						if not replacedSlots[s] and s ~= selectedSlot and cur and cur.kind == "Pet" then
							targetSlot = s
							break
						end
					end
					if not targetSlot then
						for s = CUSTOM_SLOT_MAX, CUSTOM_SLOT_MIN, -1 do
							local cur = customPins[s]
							if not replacedSlots[s] and cur and cur.kind == "Pet" then
								targetSlot = s
								break
							end
						end
					end
					if not targetSlot then
						for s = CUSTOM_SLOT_MAX, CUSTOM_SLOT_MIN, -1 do
							if not replacedSlots[s] then
								targetSlot = s
								break
							end
						end
					end
					if targetSlot then
						customPins[targetSlot] = { kind = "Pet", uid = d.uid }
						seen[d.key] = true
						replacedSlots[targetSlot] = true
					end
				end
			end
		end

		-- Auto-fill remaining empty slots left-to-right from available Crates & Pets
		for _, d in ipairs(cratesAndPets) do
			local emptyS = findFirstEmptyCustomSlot()
			if not emptyS then
				break
			end
			if not seen[d.key] and not manuallyUnpinned[d.key] then
				customPins[emptyS] = { kind = d.kind :: "Crate" | "Pet", uid = d.uid }
				seen[d.key] = true
			end
		end

		if selectedPinBefore then
			selectedSlot = findPinnedSlotByUid(selectedPinBefore.kind, selectedPinBefore.uid) or 0
		end
	end

	local function syncHeldToServer()
		local profile = deps.getProfile()
		if selectedSlot == 1 and profile then
			Remotes.Get("SetHeldItem"):FireServer("Lasso", profile.equippedLasso)
		elseif selectedSlot >= CUSTOM_SLOT_MIN and selectedSlot <= CUSTOM_SLOT_MAX then
			local p = customPins[selectedSlot]
			if p then
				Remotes.Get("SetHeldItem"):FireServer(p.kind, p.uid)
			else
				selectedSlot = 0
				Remotes.Get("SetHeldItem"):FireServer("", "")
			end
		elseif selectedSlot == 0 then
			Remotes.Get("SetHeldItem"):FireServer("", "")
		end
		deps.onSelectionChanged()
	end

	local function updateSlotVisualSelection()
		local ridingVeh = (localPlayer:GetAttribute("IsRidingVehicle") == true)
		local mountedUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		local heldType = tostring(localPlayer:GetAttribute("HeldItemType") or "")
		if selectedSlot == 1 and heldType ~= "Lasso" and heldType ~= "" then
			selectedSlot = 0
		elseif selectedSlot >= CUSTOM_SLOT_MIN and selectedSlot <= CUSTOM_SLOT_MAX then
			local pin = customPins[selectedSlot]
			if not pin or (pin.kind == "Pet" and mountedUid ~= "") then
				selectedSlot = 0
			end
		end

		for s = 1, 9 do
			local ui = hotbarSlots[s]
			if ui then
				local active = (s == selectedSlot) or (s == 2 and ridingVeh)
				ui.btn.BackgroundColor3 = if active then Color3.fromRGB(62, 70, 92) else Color3.fromRGB(34, 38, 50)
				ui.btn.BackgroundTransparency = if active then 0.04 else 0.14
				ui.stroke.Thickness = if active then 2.8 else 1.8
				ui.stroke.Color = if active then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(16, 18, 26)
			end
		end
		local invOpen = (deps.getCurrentModal() == "Inventory")
		bpSlotStroke.Color = if invOpen then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(14, 16, 22)
		bpSlotStroke.Thickness = if invOpen then 2.8 else 2.0
	end

	local function activateSlot(slotIdx: number)
		local ui = hotbarSlots[slotIdx]
		if not ui or not ui.desc then
			if selectedSlot == slotIdx then
				selectedSlot = 0
				syncHeldToServer()
			end
			updateSlotVisualSelection()
			return
		end

		if slotIdx == 2 then
			selectedSlot = 0
			syncHeldToServer()
			localPlayer:SetAttribute("ToggleVehicleRequest", not (localPlayer:GetAttribute("ToggleVehicleRequest") == true))
			updateSlotVisualSelection()
			return
		end

		if selectedSlot == slotIdx then
			selectedSlot = 0
		else
			if ui.desc.kind == "Pet" and tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") ~= "" then
				deps.showToast("Dismount first before holding a pet!")
				updateSlotVisualSelection()
				return
			end
			selectedSlot = slotIdx
		end
		syncHeldToServer()
		updateSlotVisualSelection()
	end

	-- =========================================================================
	-- DRAG & DROP + HOVER / LONG-PRESS INPUT CONTROLLER (Desktop + Touch)
	-- =========================================================================
	local TOUCH_HOLD_DRAG_SECONDS = 0.18
	local TOUCH_SCROLL_SLOP_PX = 10

	type DragState = {
		desc: ItemDescriptor,
		fromSlot: number?,
		startPos: Vector2,
		lastPos: Vector2,
		lastSampleTime: number,
		scrollVelY: number,
		isTouch: boolean,
		touchInput: InputObject?,
		holdArmed: boolean,
		touchPanning: boolean,
		dragging: boolean,
		holdShown: boolean,
		onTap: () -> (),
		sourceBtn: TextButton,
		origStrokeColor: Color3?,
		origStrokeThickness: number?,
	}
	local activeDrag: DragState? = nil
	local flingSeq = 0
	local dragGhost: Frame? = nil
	local renderInventoryFn: () -> ()
	local renderHotbarFn: () -> ()

	local function setHoldTileHighlight(state: DragState, active: boolean)
		local st = state.sourceBtn:FindFirstChildOfClass("UIStroke")
		if not st then
			return
		end
		if active then
			if state.origStrokeColor == nil then
				state.origStrokeColor = st.Color
				state.origStrokeThickness = st.Thickness
			end
			st.Color = Color3.fromRGB(96, 255, 168)
			st.Thickness = 3.2
		elseif state.origStrokeColor ~= nil then
			st.Color = state.origStrokeColor
			st.Thickness = state.origStrokeThickness or 1.8
			state.origStrokeColor = nil
			state.origStrokeThickness = nil
		end
	end

	local function destroyDragGhost()
		if dragGhost then
			dragGhost:Destroy()
			dragGhost = nil
		end
		-- Sweep any stray/orphaned drag ghost frames left behind by race/cancel edge cases
		for _, child in ipairs(overlayGui:GetChildren()) do
			if child.Name == "DragThumbGhost" then
				child:Destroy()
			end
		end
		for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
			local ui = hotbarSlots[s]
			if ui then
				ui.stroke.Color = if s == selectedSlot then Color3.new(1, 1, 1) else Color3.fromRGB(16, 18, 26)
				ui.stroke.Thickness = if s == selectedSlot then 2.8 else 1.8
			end
		end
	end

	local function cancelActiveDrag()
		if activeDrag then
			setHoldTileHighlight(activeDrag, false)
		end
		activeDrag = nil
		if invScroll then
			invScroll.ScrollingEnabled = true
		end
		hideTooltip()
		destroyDragGhost()
	end

	local function isScreenPtInObj(screenPt: Vector2, obj: GuiObject, padPx: number): boolean
		if not obj.Visible then
			return false
		end
		local pos, sz = getAbsoluteBoundsInOverlay(obj)
		return screenPt.X >= pos.X - padPx
			and screenPt.X <= pos.X + sz.X + padPx
			and screenPt.Y >= pos.Y - padPx
			and screenPt.Y <= pos.Y + sz.Y + padPx
	end

	local function findHoveredCustomSlot(screenPt: Vector2): number?
		for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
			local ui = hotbarSlots[s]
			if ui and isScreenPtInObj(screenPt, ui.btn, 10) then
				return s
			end
		end
		return nil
	end

	local function highlightDropTarget(slotIdx: number?)
		for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
			local ui = hotbarSlots[s]
			if ui then
				if slotIdx == s then
					ui.stroke.Color = Color3.fromRGB(96, 255, 132)
					ui.stroke.Thickness = 3.2
				elseif s == selectedSlot then
					ui.stroke.Color = Color3.new(1, 1, 1)
					ui.stroke.Thickness = 2.8
				else
					ui.stroke.Color = Color3.fromRGB(16, 18, 26)
					ui.stroke.Thickness = 1.8
				end
			end
		end
	end

	-- Forward declaration for ScrollFrame ref
	local invScroll: ScrollingFrame

	local function bindInteractiveTile(btn: TextButton, getDesc: () -> ItemDescriptor?, fromSlot: number?, onTap: () -> ())
		btn.MouseEnter:Connect(function()
			if activeDrag and activeDrag.dragging then
				return
			end
			local d = getDesc()
			if d then
				showTooltipForTarget(btn, d.tooltip)
			end
		end)
		btn.MouseLeave:Connect(function()
			if hoveredTooltipTarget == btn then
				hideTooltip()
			end
		end)
		btn.InputBegan:Connect(function(inp)
			local isMouse = (inp.UserInputType == Enum.UserInputType.MouseButton1)
			local isTouch = (inp.UserInputType == Enum.UserInputType.Touch)
			if not isMouse and not isTouch then
				return
			end
			-- Always clear any lingering drag state/ghost before starting a new interaction
			if activeDrag or dragGhost then
				cancelActiveDrag()
			end
			local d = getDesc()
			if not d then
				if fromSlot then
					deps.playClickSFX()
					onTap()
				end
				return
			end
			local loc = UserInputService:GetMouseLocation()
			if isTouch then
				loc = Vector2.new(inp.Position.X, inp.Position.Y) + GuiService:GetGuiInset()
			end
			local state: DragState = {
				desc = d,
				fromSlot = fromSlot,
				startPos = loc,
				lastPos = loc,
				lastSampleTime = os.clock(),
				scrollVelY = 0,
				isTouch = isTouch,
				touchInput = if isTouch then inp else nil,
				holdArmed = (not isTouch) or (fromSlot ~= nil),
				touchPanning = false,
				dragging = false,
				holdShown = false,
				onTap = onTap,
				sourceBtn = btn,
				origStrokeColor = nil,
				origStrokeThickness = nil,
			}
			activeDrag = state
			flingSeq += 1
			-- Always lock native ScrollingFrame while tracking a tile gesture so Roblox never steals/cancels touch mid-drag.
			-- Quick swipes manually pan CanvasPosition smoothly; steady holds arm drag-to-hotbar reliably!
			if not fromSlot and invScroll then
				invScroll.ScrollingEnabled = false
			end
			if isTouch and not fromSlot then
				task.delay(TOUCH_HOLD_DRAG_SECONDS, function()
					if activeDrag ~= state or state.dragging or state.touchPanning then
						return
					end
					if (state.lastPos - state.startPos).Magnitude >= TOUCH_SCROLL_SLOP_PX then
						return
					end
					state.holdArmed = true
					state.holdShown = true
					setHoldTileHighlight(state, true)
					showTooltipForTarget(btn, d.tooltip)
				end)
			elseif isTouch and fromSlot then
				task.delay(0.24, function()
					if activeDrag == state and not state.dragging then
						state.holdShown = true
						showTooltipForTarget(btn, d.tooltip)
					end
				end)
			end
		end)
	end

	local function getMaxInvCanvasY(): number
		if not invScroll then
			return 0
		end
		return math.max(0, invScroll.AbsoluteCanvasSize.Y - invScroll.AbsoluteWindowSize.Y)
	end

	local function startTouchScrollFling(initVelY: number)
		if not invScroll or math.abs(initVelY) < 40 then
			return
		end
		flingSeq += 1
		local mySeq = flingSeq
		local vel = math.clamp(initVelY, -2400, 2400)
		task.spawn(function()
			local lastT = os.clock()
			while not destroyed and flingSeq == mySeq and not activeDrag and invWindow.Visible do
				RunService.RenderStepped:Wait()
				if destroyed or flingSeq ~= mySeq or activeDrag or not invWindow.Visible then
					break
				end
				local now = os.clock()
				local dt = math.clamp(now - lastT, 0.001, 0.05)
				lastT = now
				local maxY = getMaxInvCanvasY()
				local nextY = math.clamp(invScroll.CanvasPosition.Y + vel * dt, 0, maxY)
				invScroll.CanvasPosition = Vector2.new(invScroll.CanvasPosition.X, nextY)
				vel *= math.exp(-7.5 * dt)
				if math.abs(vel) < 25 or (nextY <= 0 and vel < 0) or (nextY >= maxY and vel > 0) then
					break
				end
			end
		end)
	end

	local function finishDragAt(state: DragState, loc: Vector2)
		setHoldTileHighlight(state, false)
		activeDrag = nil
		if invScroll then
			invScroll.ScrollingEnabled = true
		end
		hideTooltip()

		if state.touchPanning then
			destroyDragGhost()
			startTouchScrollFling(state.scrollVelY)
			return
		end

		if not state.dragging then
			destroyDragGhost()
			local movedFarOnTouch = state.isTouch and ((loc - state.startPos).Magnitude >= TOUCH_SCROLL_SLOP_PX)
			if not state.holdShown and not movedFarOnTouch then
				deps.playClickSFX()
				state.onTap()
			end
			return
		end

		local dropSlot = findHoveredCustomSlot(loc)
		local pKind = state.desc.kind
		if (pKind == "Pet" or pKind == "Crate") and dropSlot then
			local kindTyped = pKind :: "Crate" | "Pet"
			manuallyUnpinned[state.desc.key] = nil
			local sourceSlot = state.fromSlot or findPinnedSlotByUid(kindTyped, state.desc.uid)
			if sourceSlot then
				local targetPin = customPins[dropSlot]
				local draggedPin = customPins[sourceSlot]
				if targetPin then
					customPins[dropSlot] = draggedPin
					customPins[sourceSlot] = targetPin
					if selectedSlot == sourceSlot then
						selectedSlot = dropSlot
					elseif selectedSlot == dropSlot then
						selectedSlot = sourceSlot
					end
				elseif draggedPin then
					-- Moving onto an empty trailing slot compacts left and places at end (no left gap)
					local selPinBefore: PinnedSlotItem? = if selectedSlot >= CUSTOM_SLOT_MIN and selectedSlot <= CUSTOM_SLOT_MAX
						then customPins[selectedSlot]
						else nil
					customPins[sourceSlot] = nil
					compactCustomPins(nil)
					local endSlot = findFirstEmptyCustomSlot() or CUSTOM_SLOT_MAX
					customPins[endSlot] = draggedPin
					if selPinBefore then
						selectedSlot = findPinnedSlotByUid(selPinBefore.kind, selPinBefore.uid) or 0
					end
				end
			elseif customPins[dropSlot] then
				customPins[dropSlot] = { kind = kindTyped, uid = state.desc.uid }
				if not (kindTyped == "Pet" and tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") ~= "") then
					selectedSlot = dropSlot
				end
			else
				local firstEmpty = findFirstEmptyCustomSlot() or dropSlot
				customPins[firstEmpty] = { kind = kindTyped, uid = state.desc.uid }
				if not (kindTyped == "Pet" and tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") ~= "") then
					selectedSlot = firstEmpty
				end
			end
			deps.playClickSFX()
			destroyDragGhost()
			renderHotbarFn()
			syncHeldToServer()
			if deps.getCurrentModal() == "Inventory" then
				renderInventoryFn()
			end
			return
		elseif state.fromSlot and invWindow.Visible and isScreenPtInObj(loc, invWindow, 8) then
			-- Unpin when dragged back into Inventory window, then compact & backfill right away
			manuallyUnpinned[state.desc.key] = true
			customPins[state.fromSlot] = nil
			if selectedSlot == state.fromSlot then
				selectedSlot = 0
			end
			deps.playClickSFX()
			destroyDragGhost()
			renderHotbarFn()
			syncHeldToServer()
			if deps.getCurrentModal() == "Inventory" then
				renderInventoryFn()
			end
			return
		end

		destroyDragGhost()
	end

	UserInputService.InputChanged:Connect(function(inp)
		if not activeDrag then
			return
		end
		if activeDrag.isTouch then
			if inp.UserInputType ~= Enum.UserInputType.Touch or inp ~= activeDrag.touchInput then
				return
			end
		elseif inp.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		else
			-- If mouse button was released during fast drag movement before InputEnded arrives, complete the drop cleanly!
			if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
				finishDragAt(activeDrag, UserInputService:GetMouseLocation())
				return
			end
		end

		local nowClk = os.clock()
		local loc = if activeDrag.isTouch
			then (Vector2.new(inp.Position.X, inp.Position.Y) + GuiService:GetGuiInset())
			else UserInputService:GetMouseLocation()
		local deltaY = loc.Y - activeDrag.lastPos.Y
		local dt = math.max(0.004, nowClk - activeDrag.lastSampleTime)
		activeDrag.lastPos = loc
		activeDrag.lastSampleTime = nowClk

		-- On Touch inside Inventory before hold arms: swipe enters smooth manual scroll panning!
		if activeDrag.isTouch and (not activeDrag.fromSlot) and (not activeDrag.holdArmed) then
			if not activeDrag.touchPanning then
				if (loc - activeDrag.startPos).Magnitude >= TOUCH_SCROLL_SLOP_PX then
					activeDrag.touchPanning = true
					hideTooltip()
					-- Apply initial displacement from startPos so scroll doesn't jump
					if invScroll then
						local initDeltaY = loc.Y - activeDrag.startPos.Y
						local maxY = getMaxInvCanvasY()
						invScroll.CanvasPosition = Vector2.new(invScroll.CanvasPosition.X, math.clamp(invScroll.CanvasPosition.Y - initDeltaY, 0, maxY))
					end
				end
				return
			end
			if invScroll then
				local maxY = getMaxInvCanvasY()
				invScroll.CanvasPosition = Vector2.new(invScroll.CanvasPosition.X, math.clamp(invScroll.CanvasPosition.Y - deltaY, 0, maxY))
				activeDrag.scrollVelY = activeDrag.scrollVelY * 0.45 + ((-deltaY / dt) * 0.55)
			end
			return
		end

		local dragThreshold = if activeDrag.isTouch and (not activeDrag.fromSlot) then 6 else 10
		if not activeDrag.dragging and activeDrag.holdArmed and (loc - activeDrag.startPos).Magnitude >= dragThreshold then
			if activeDrag.desc.kind ~= "Crate" and activeDrag.desc.kind ~= "Pet" then
				return
			end
			setHoldTileHighlight(activeDrag, false)
			destroyDragGhost()
			activeDrag.dragging = true
			hideTooltip()

			local dragRef = activeDrag
			local gf = Instance.new("Frame")
			gf.Name = "DragThumbGhost"
			gf.AnchorPoint = Vector2.new(0.5, 0.5)
			gf.Size = UDim2.fromOffset(math.round(60 * currentHudScale), math.round(60 * currentHudScale))
			gf.Position = UDim2.fromOffset(loc.X, loc.Y)
			gf.BackgroundColor3 = Color3.fromRGB(32, 38, 52)
			gf.BackgroundTransparency = 0.14
			gf.Interactable = false
			gf.ZIndex = 95
			gf.Parent = overlayGui
			makeCorner(gf, 10)
			makeStroke(gf, 2.4, Color3.new(1, 1, 1))
			local vpH = Instance.new("Frame")
			vpH.Size = UDim2.fromScale(0.96, 0.96)
			vpH.Position = UDim2.fromScale(0.02, 0.02)
			vpH.BackgroundTransparency = 1
			vpH.Parent = gf
			-- Register dragGhost BEFORE populateViewportThumb so any cancel during build destroys it cleanly
			dragGhost = gf
			populateViewportThumb(vpH, dragRef.desc.builder, dragRef.desc.thumbKey)
			if destroyed or activeDrag ~= dragRef or not dragRef.dragging or dragGhost ~= gf then
				gf:Destroy()
				if dragGhost == gf then
					dragGhost = nil
				end
				return
			end
		end

		if activeDrag and activeDrag.dragging and dragGhost then
			dragGhost.Position = UDim2.fromOffset(loc.X, loc.Y)
			highlightDropTarget(findHoveredCustomSlot(loc))
		end
	end)

	UserInputService.WindowFocusReleased:Connect(function()
		if activeDrag or dragGhost then
			cancelActiveDrag()
		end
	end)

	invWindow:GetPropertyChangedSignal("Visible"):Connect(function()
		if not invWindow.Visible and (activeDrag or dragGhost) then
			cancelActiveDrag()
		end
	end)

	UserInputService.InputEnded:Connect(function(inp)
		if not activeDrag then
			if dragGhost and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
				destroyDragGhost()
			end
			return
		end
		if inp.UserInputState == Enum.UserInputState.Cancel then
			cancelActiveDrag()
			return
		end
		if activeDrag.isTouch then
			if inp.UserInputType ~= Enum.UserInputType.Touch or (activeDrag.touchInput and inp ~= activeDrag.touchInput) then
				return
			end
		elseif inp.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end

		local state = activeDrag
		local loc = if state.isTouch
			then (Vector2.new(inp.Position.X, inp.Position.Y) + GuiService:GetGuiInset())
			else UserInputService:GetMouseLocation()
		finishDragAt(state, loc)
	end)

	-- Initialize persistent Hotbar slot buttons 1..9
	for s = 1, 9 do
		local slotBtn = Instance.new("TextButton")
		slotBtn.Name = "HotbarSlot_" .. s
		slotBtn.LayoutOrder = s
		slotBtn.Size = UDim2.fromOffset(58, 58)
		slotBtn.BackgroundColor3 = Color3.fromRGB(34, 38, 50)
		slotBtn.BackgroundTransparency = 0.14
		slotBtn.Text = ""
		slotBtn.AutoButtonColor = false
		slotBtn.ZIndex = 13
		slotBtn.Parent = hotbar
		makeCorner(slotBtn, 10)
		local st = makeStroke(slotBtn, 1.8, Color3.fromRGB(16, 18, 26))

		local numLbl = makeTextLabel(slotBtn, tostring(s), UDim2.fromOffset(16, 14), UDim2.fromOffset(4, 2), Color3.fromRGB(238, 244, 255), 11, 1.4)
		numLbl.TextXAlignment = Enum.TextXAlignment.Left
		numLbl.Interactable = false
		numLbl.ZIndex = 16

		local vpHolder = Instance.new("Frame")
		vpHolder.Name = "ThumbHolder"
		vpHolder.Size = UDim2.fromScale(0.96, 0.96)
		vpHolder.Position = UDim2.fromScale(0.02, 0.02)
		vpHolder.BackgroundTransparency = 1
		vpHolder.Interactable = false
		vpHolder.ZIndex = 14
		vpHolder.Parent = slotBtn

		local dot = Instance.new("Frame")
		dot.Name = "StatusDot"
		dot.Size = UDim2.fromOffset(10, 10)
		dot.Position = UDim2.new(1, -13, 0, 4)
		dot.BackgroundColor3 = Color3.fromRGB(84, 245, 132)
		dot.Visible = false
		dot.Interactable = false
		dot.ZIndex = 16
		dot.Parent = slotBtn
		makeCorner(dot, 99)
		makeStroke(dot, 1.3, Color3.fromRGB(12, 14, 18))

		local badgeLbl = makeTextLabel(slotBtn, "", UDim2.fromOffset(16, 16), UDim2.new(1, -18, 1, -18), Color3.fromRGB(255, 224, 96), 12, 1.2)
		badgeLbl.Visible = false
		badgeLbl.Interactable = false
		badgeLbl.ZIndex = 16

		local slotRec: HotbarSlotUi = {
			btn = slotBtn,
			stroke = st,
			vpHolder = vpHolder,
			dot = dot,
			badgeLbl = badgeLbl,
			renderKey = "",
			thumbGen = 0,
			desc = nil,
		}
		hotbarSlots[s] = slotRec

		bindInteractiveTile(slotBtn, function()
			return slotRec.desc
		end, if s >= CUSTOM_SLOT_MIN then s else nil, function()
			activateSlot(s)
		end)
	end

	-- =========================================================================
	-- REDESIGNED INVENTORY WINDOW (Image 2 Style inside deps.invWindow)
	-- =========================================================================
	invWindow:ClearAllChildren()
	invWindow.Size = UDim2.fromOffset(664, 386)
	invWindow.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
	invWindow.BackgroundTransparency = 0.06
	makeCorner(invWindow, 14)
	makeStroke(invWindow, 2.4, Color3.fromRGB(12, 14, 20))

	local invBgGrad = Instance.new("UIGradient")
	invBgGrad.Rotation = 90
	invBgGrad.Color = ColorSequence.new(Color3.fromRGB(32, 37, 54), Color3.fromRGB(20, 23, 34))
	invBgGrad.Parent = invWindow

	-- Top Header
	local invHeader = Instance.new("Frame")
	invHeader.Name = "HeaderBar"
	invHeader.Size = UDim2.new(1, 0, 0, 46)
	invHeader.BackgroundTransparency = 1
	invHeader.Parent = invWindow

	local invTitleLbl = makeTextLabel(invHeader, "All Items", UDim2.fromOffset(140, 28), UDim2.fromOffset(16, 9), Color3.new(1, 1, 1), 20, 2.0)
	invTitleLbl.TextXAlignment = Enum.TextXAlignment.Left

	local invCountLbl = makeTextLabel(invHeader, "0", UDim2.fromOffset(58, 24), UDim2.fromOffset(152, 11), Color3.fromRGB(178, 190, 214), 15, 1.5)
	invCountLbl.TextXAlignment = Enum.TextXAlignment.Left

	local invHintLbl = makeTextLabel(invHeader, "Click a pet twice to lock it", UDim2.fromOffset(220, 20), UDim2.fromOffset(214, 13), Color3.fromRGB(190, 202, 224), 12, 1.4)
	invHintLbl.Font = Enum.Font.GothamBold
	invHintLbl.TextXAlignment = Enum.TextXAlignment.Left

	local searchBox = Instance.new("TextBox")
	searchBox.Name = "SearchInput"
	searchBox.Size = UDim2.fromOffset(168, 30)
	searchBox.Position = UDim2.new(1, -214, 0, 8)
	searchBox.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	searchBox.BackgroundTransparency = 0.12
	searchBox.PlaceholderText = "Search..."
	searchBox.PlaceholderColor3 = Color3.fromRGB(152, 164, 188)
	searchBox.Text = ""
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.TextColor3 = Color3.new(1, 1, 1)
	searchBox.Font = Enum.Font.GothamBold
	searchBox.TextSize = 14
	searchBox.Parent = invHeader
	makeCorner(searchBox, 8)
	makeStroke(searchBox, 1.6, Color3.fromRGB(64, 76, 102))
	do
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 8)
		pad.Parent = searchBox
	end

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.Position = UDim2.new(1, -40, 0, 7)
	closeBtn.BackgroundColor3 = Color3.fromRGB(224, 48, 56)
	closeBtn.Text = "×"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.TextSize = 22
	closeBtn.ZIndex = 6
	closeBtn.Parent = invHeader
	makeCorner(closeBtn, 9)
	makeStroke(closeBtn, 2.0, Color3.fromRGB(16, 18, 24))
	closeBtn.MouseButton1Click:Connect(function()
		deps.playClickSFX()
		hideTooltip()
		deps.openModal(nil)
	end)

	-- External Left Sidebar Tabs + SORT BY + Sell (moves cleanly inside header on portrait phones)
	local sidebarFrame = Instance.new("Frame")
	sidebarFrame.Name = "SidebarTabs"
	sidebarFrame.AnchorPoint = Vector2.new(1, 0)
	sidebarFrame.Position = UDim2.new(0, -10, 0, 8)
	sidebarFrame.Size = UDim2.fromOffset(102, 368)
	sidebarFrame.BackgroundTransparency = 1
	sidebarFrame.Parent = invWindow

	local sideLayout = Instance.new("UIListLayout")
	sideLayout.FillDirection = Enum.FillDirection.Vertical
	sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	sideLayout.Padding = UDim.new(0, 6)
	sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sideLayout.Parent = sidebarFrame

	local tabDefs: { { id: "All" | "Pets" | "Crates" | "Locked" | "Gear", label: string } } = {
		{ id = "All", label = "All Items" },
		{ id = "Pets", label = "Pets" },
		{ id = "Crates", label = "Cages" },
		{ id = "Locked", label = "Locked" },
		{ id = "Gear", label = "Gear" },
	}
	local sideTabBtns: { [string]: { btn: TextButton, st: UIStroke } } = {}
	for idx, td in ipairs(tabDefs) do
		local tb = Instance.new("TextButton")
		tb.Name = "Tab_" .. td.id
		tb.LayoutOrder = idx
		tb.Size = UDim2.fromOffset(102, 38)
		tb.BackgroundColor3 = Color3.fromRGB(48, 52, 66)
		tb.Text = td.label
		tb.TextColor3 = Color3.new(1, 1, 1)
		tb.Font = Enum.Font.FredokaOne
		tb.TextSize = 15
		tb.Parent = sidebarFrame
		makeCorner(tb, 10)
		local tst = makeStroke(tb, 1.8, Color3.fromRGB(16, 18, 26))
		local tTs = Instance.new("UIStroke")
		tTs.Thickness = 1.6
		tTs.Color = Color3.fromRGB(12, 14, 18)
		tTs.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		tTs.Parent = tb
		sideTabBtns[td.id] = { btn = tb, st = tst }
		tb.MouseButton1Click:Connect(function()
			deps.playClickSFX()
			activeTab = td.id
			renderInventoryFn()
		end)
	end

	local sortHeader = makeTextLabel(sidebarFrame, "SORT BY", UDim2.fromOffset(96, 16), UDim2.new(), Color3.fromRGB(236, 240, 248), 11, 1.5)
	sortHeader.LayoutOrder = 10

	local sortBtn = Instance.new("TextButton")
	sortBtn.Name = "SortButton"
	sortBtn.LayoutOrder = 11
	sortBtn.Size = UDim2.fromOffset(102, 36)
	sortBtn.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	sortBtn.Text = "Rarest"
	sortBtn.TextColor3 = Color3.fromRGB(255, 212, 74)
	sortBtn.Font = Enum.Font.FredokaOne
	sortBtn.TextSize = 15
	sortBtn.Parent = sidebarFrame
	makeCorner(sortBtn, 10)
	makeStroke(sortBtn, 2.0, Color3.fromRGB(12, 14, 20))
	sortBtn.MouseButton1Click:Connect(function()
		deps.playClickSFX()
		sortMode = if sortMode == "Rarest" then "Income" elseif sortMode == "Income" then "Newest" else "Rarest"
		sortBtn.Text = sortMode
		renderInventoryFn()
	end)

	local sellBtn = Instance.new("TextButton")
	sellBtn.Name = "SellToggleButton"
	sellBtn.LayoutOrder = 12
	sellBtn.Size = UDim2.fromOffset(102, 34)
	sellBtn.BackgroundColor3 = Color3.fromRGB(204, 42, 54)
	sellBtn.Text = "Sell Mode"
	sellBtn.TextColor3 = Color3.new(1, 1, 1)
	sellBtn.Font = Enum.Font.FredokaOne
	sellBtn.TextSize = 14
	sellBtn.Parent = sidebarFrame
	makeCorner(sellBtn, 10)
	makeStroke(sellBtn, 1.8, Color3.fromRGB(16, 14, 18))
	sellBtn.MouseButton1Click:Connect(function()
		deps.playClickSFX()
		sellModeActive = not sellModeActive
		renderInventoryFn()
	end)

	-- Dense Thumbnail Grid
	invScroll = Instance.new("ScrollingFrame")
	invScroll.Name = "ItemsGridScroll"
	invScroll.Size = UDim2.new(1, -24, 1, -56)
	invScroll.Position = UDim2.fromOffset(12, 48)
	invScroll.BackgroundColor3 = Color3.fromRGB(16, 19, 28)
	invScroll.BackgroundTransparency = 0.45
	invScroll.ScrollBarThickness = 6
	invScroll.ScrollBarImageColor3 = Color3.fromRGB(160, 174, 204)
	invScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	invScroll.CanvasSize = UDim2.fromScale(0, 0)
	invScroll.Parent = invWindow
	makeCorner(invScroll, 10)

	local invGrid = Instance.new("UIGridLayout")
	invGrid.CellSize = UDim2.fromOffset(81, 81)
	invGrid.CellPadding = UDim2.fromOffset(6, 6)
	invGrid.SortOrder = Enum.SortOrder.LayoutOrder
	invGrid.Parent = invScroll

	do
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 8)
		pad.PaddingBottom = UDim.new(0, 8)
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		pad.Parent = invScroll
	end

	-- Pooled Grid Tiles (eliminates lag when opening 100+ items)
	type GridTileRec = {
		btn: TextButton,
		stroke: UIStroke,
		vpHolder: Frame,
		dot: Frame,
		badgeLbl: TextLabel,
		thumbSig: string,
		thumbLoaded: boolean,
		thumbLoading: boolean,
		thumbGen: number,
		desc: ItemDescriptor,
	}
	local tilePool: { [string]: GridTileRec } = {}
	local lastPetClickAt: { [string]: number } = {}

	-- Invisible micro GPU warmup ViewportFrame (uploads Blender MeshPart buffers once in background, then hides with 0 idle GPU cost)
	local gpuWarmVp = Instance.new("ViewportFrame")
	gpuWarmVp.Name = "ThumbGpuWarmStage"
	gpuWarmVp.Size = UDim2.fromOffset(16, 16)
	gpuWarmVp.Position = UDim2.fromOffset(0, 0)
	gpuWarmVp.BackgroundTransparency = 1
	gpuWarmVp.ImageTransparency = 0.99
	gpuWarmVp.Interactable = false
	gpuWarmVp.ZIndex = -10
	gpuWarmVp.Visible = false
	gpuWarmVp.Ambient = Color3.fromRGB(200, 210, 224)
	gpuWarmVp.LightColor = Color3.fromRGB(255, 250, 240)
	gpuWarmVp.LightDirection = Vector3.new(-1, -1, -1)
	gpuWarmVp.Parent = overlayGui

	local gpuWarmQueue: { { key: string, model: Model } } = {}
	local gpuWarmedKeys: { [string]: boolean } = {}
	local gpuWarmRunning = false

	local function enqueueGpuWarm(warmKey: string, model: Model)
		if destroyed or gpuWarmedKeys[warmKey] then
			model:Destroy()
			return
		end
		gpuWarmedKeys[warmKey] = true
		table.insert(gpuWarmQueue, { key = warmKey, model = model })
		if gpuWarmRunning then
			return
		end
		gpuWarmRunning = true
		task.spawn(function()
			while not destroyed and #gpuWarmQueue > 0 do
				local entry = table.remove(gpuWarmQueue, 1)
				if entry and entry.model and gpuWarmVp.Parent then
					gpuWarmVp:ClearAllChildren()
					entry.model.Parent = gpuWarmVp
					AnimalVisualBuilder.FrameViewportCamera(gpuWarmVp, entry.model, {
						fov = 30,
						yawDeg = 30,
						pitchDeg = 16,
						fill = 0.95,
						aspect = 1.0,
					})
					gpuWarmVp.Visible = true
					task.wait()
					if gpuWarmVp.Parent then
						gpuWarmVp:ClearAllChildren()
					end
				elseif entry and entry.model then
					entry.model:Destroy()
				end
			end
			if gpuWarmVp.Parent then
				gpuWarmVp.Visible = false
				gpuWarmVp:ClearAllChildren()
			end
			gpuWarmRunning = false
		end)
	end

	local function createEmptyGridTile(d: ItemDescriptor): GridTileRec
		local btn = Instance.new("TextButton")
		btn.Name = "Tile_" .. d.key
		btn.BackgroundColor3 = Color3.fromRGB(30, 35, 48)
		btn.BackgroundTransparency = 0.08
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Visible = false
		btn.Parent = invScroll
		makeCorner(btn, 10)
		local st = makeStroke(btn, 1.8, Color3.fromRGB(54, 64, 88))

		local vpHolder = Instance.new("Frame")
		vpHolder.Size = UDim2.fromScale(0.98, 0.98)
		vpHolder.Position = UDim2.fromScale(0.01, 0.01)
		vpHolder.BackgroundTransparency = 1
		vpHolder.Interactable = false
		vpHolder.Parent = btn

		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(10, 10)
		dot.Position = UDim2.new(1, -13, 0, 5)
		dot.BackgroundColor3 = d.rarityCol
		dot.Interactable = false
		dot.ZIndex = 4
		dot.Parent = btn
		makeCorner(dot, 99)
		makeStroke(dot, 1.3, Color3.fromRGB(12, 14, 18))

		local badgeLbl = makeTextLabel(btn, "", UDim2.fromOffset(16, 16), UDim2.new(1, -18, 1, -18), Color3.fromRGB(255, 224, 96), 13, 1.3)
		badgeLbl.Visible = false
		badgeLbl.Interactable = false
		badgeLbl.ZIndex = 5

		local newRec: GridTileRec = {
			btn = btn,
			stroke = st,
			vpHolder = vpHolder,
			dot = dot,
			badgeLbl = badgeLbl,
			thumbSig = d.key,
			thumbLoaded = false,
			thumbLoading = false,
			thumbGen = 0,
			desc = d,
		}
		tilePool[d.key] = newRec
		return newRec
	end

	local function isDescThumbInstant(d: ItemDescriptor): boolean
		if d.iconAsset and d.iconAsset ~= "" then
			return true
		end
		if d.kind == "Vehicle" and d.vehicleDef then
			return AnimalVisualBuilder.IsVehicleViewportReady(d.vehicleDef)
		end
		return true
	end

	local function populateGridTileThumb(rec: GridTileRec, allowAsyncIfNotReady: boolean)
		if destroyed or rec.thumbLoaded or rec.thumbLoading or not rec.btn.Parent then
			return
		end
		local d = rec.desc
		if d.iconAsset and d.iconAsset ~= "" then
			populateItemThumb(rec.vpHolder, d)
			rec.thumbLoaded = true
			return
		end
		if allowAsyncIfNotReady and not isDescThumbInstant(d) then
			rec.thumbLoading = true
			rec.thumbGen += 1
			local myGen = rec.thumbGen
			task.spawn(function()
				local ok, built = pcall(d.builder)
				if destroyed or rec.thumbGen ~= myGen or not rec.btn.Parent then
					if ok and built then
						built:Destroy()
					end
					rec.thumbLoading = false
					return
				end
				if ok and built then
					mountViewportModel(rec.vpHolder, built, d.thumbKey)
					rec.thumbLoaded = true
				end
				rec.thumbLoading = false
			end)
			return
		end
		populateItemThumb(rec.vpHolder, d)
		rec.thumbLoaded = true
	end

	local handleInventoryTileTap: (d: ItemDescriptor) -> ()
	local function getOrCreateGridTile(d: ItemDescriptor): GridTileRec
		local rec = tilePool[d.key]
		if rec then
			return rec
		end
		local newRec = createEmptyGridTile(d)
		bindInteractiveTile(newRec.btn, function()
			return newRec.desc
		end, nil, function()
			handleInventoryTileTap(newRec.desc)
		end)
		return newRec
	end

	local vehiclesPrewarmStarted = false
	local tilePrewarmSeq = 0
	local tilePrewarmRunning = false
	local tilePrewarmQueue: { ItemDescriptor } = {}
	local tilePrewarmQueuedKeys: { [string]: boolean } = {}
	local invStreamSeq = 0

	local function startVehicleCatalogPrewarm(ownedVehicles: { [string]: boolean }?)
		if vehiclesPrewarmStarted or destroyed then
			return
		end
		vehiclesPrewarmStarted = true
		-- Prewarm owned vehicles first, then remaining shop vehicles in parallel (zero UI blocking)
		local ordered: { Types.VehicleDefinition } = {}
		for _, v in ipairs(VehicleConfig) do
			if ownedVehicles and ownedVehicles[v.id] then
				table.insert(ordered, v)
			end
		end
		for _, v in ipairs(VehicleConfig) do
			if not (ownedVehicles and ownedVehicles[v.id]) then
				table.insert(ordered, v)
			end
		end
		for _, v in ipairs(ordered) do
			local vRef = v
			task.spawn(function()
				if destroyed then
					return
				end
				local ok, clone = pcall(AnimalVisualBuilder.BuildViewportVehicleClone, vRef)
				if ok and clone then
					enqueueGpuWarm("Vehicle:" .. vRef.id, clone)
				end
			end)
		end
	end

	local function scheduleBackgroundTilePrewarm(allList: { ItemDescriptor })
		if destroyed or #allList == 0 then
			return
		end

		-- Append newly-unbuilt items to persistent prewarm queue without cancelling in-flight work on ProfileSync
		local gearItems: { ItemDescriptor } = {}
		local otherItems: { ItemDescriptor } = {}
		for _, d in ipairs(allList) do
			local existing = tilePool[d.key]
			if not tilePrewarmQueuedKeys[d.key] and not (existing and (existing.thumbLoaded or existing.thumbLoading)) then
				if d.kind == "Vehicle" or d.kind == "Lasso" then
					table.insert(gearItems, d)
				else
					table.insert(otherItems, d)
				end
			end
		end
		if #gearItems == 0 and #otherItems == 0 then
			return
		end
		table.sort(otherItems, function(a, b)
			if a.kind ~= b.kind then
				return a.kind == "Crate"
			end
			if a.sortTier ~= b.sortTier then
				return a.sortTier > b.sortTier
			end
			if math.abs(a.sortIncome - b.sortIncome) > 0.01 then
				return a.sortIncome > b.sortIncome
			end
			return a.uid < b.uid
		end)
		for _, d in ipairs(gearItems) do
			tilePrewarmQueuedKeys[d.key] = true
			table.insert(tilePrewarmQueue, d)
		end
		local maxOthers = math.min(#otherItems, 140)
		for i = 1, maxOthers do
			local d = otherItems[i]
			tilePrewarmQueuedKeys[d.key] = true
			table.insert(tilePrewarmQueue, d)
		end

		if tilePrewarmRunning then
			return
		end
		tilePrewarmRunning = true
		local mySeq = tilePrewarmSeq

		task.spawn(function()
			-- Brief initial yield only once on first launch so login frame settles
			task.wait(0.12)
			local sliceStart = os.clock()
			while not destroyed and mySeq == tilePrewarmSeq and #tilePrewarmQueue > 0 do
				while invWindow.Visible and not destroyed and mySeq == tilePrewarmSeq do
					task.wait(0.1)
					sliceStart = os.clock()
				end
				if destroyed or mySeq ~= tilePrewarmSeq then
					break
				end
				local d = table.remove(tilePrewarmQueue, 1)
				if d then
					tilePrewarmQueuedKeys[d.key] = nil
					local rec = getOrCreateGridTile(d)
					if not rec.thumbLoaded and not rec.thumbLoading then
						populateGridTileThumb(rec, true)
					end
					if os.clock() - sliceStart >= 0.0022 then
						task.wait()
						sliceStart = os.clock()
					end
				end
			end
			tilePrewarmRunning = false
		end)
	end

	handleInventoryTileTap = function(d: ItemDescriptor)
		if d.kind == "Lasso" then
			Remotes.Get("EquipLasso"):FireServer(d.uid)
			return
		elseif d.kind == "Vehicle" then
			Remotes.Get("EquipVehicle"):FireServer(d.uid)
			return
		elseif d.kind == "Crate" then
			manuallyUnpinned[d.key] = nil
			local existingSlot = findPinnedSlotByUid("Crate", d.uid)
			local sNum = existingSlot or findFirstEmptyCustomSlot() or CUSTOM_SLOT_MAX
			customPins[sNum] = { kind = "Crate", uid = d.uid }
			selectedSlot = sNum
			renderHotbarFn()
			syncHeldToServer()
			deps.openModal(nil)
			deps.showToast("Click inside your Pen to drop Crate!")
			return
		elseif d.kind == "Pet" then
			local now = os.clock()
			if now - (lastPetClickAt[d.uid] or 0) <= 0.36 then
				lastPetClickAt[d.uid] = 0
				local prof = deps.getProfile()
				if prof and prof.inventoryAnimals[d.uid] then
					prof.inventoryAnimals[d.uid].locked = not prof.inventoryAnimals[d.uid].locked
				end
				invalidateDescriptorCache()
				Remotes.Get("ToggleLockAnimal"):FireServer(d.uid)
				renderHotbarFn()
				renderInventoryFn()
				return
			end
			lastPetClickAt[d.uid] = now

			if sellModeActive then
				if d.locked then
					deps.showToast("Locked pet! Click twice to unlock before selling.")
					return
				end
				Remotes.Get("SellAnimal"):FireServer(d.uid)
				return
			end

			if tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") ~= "" then
				deps.showToast("Dismount first before holding a pet!")
				return
			end

			manuallyUnpinned[d.key] = nil
			local existingSlot = findPinnedSlotByUid("Pet", d.uid)
			local sNum = existingSlot or findFirstEmptyCustomSlot() or CUSTOM_SLOT_MAX
			customPins[sNum] = { kind = "Pet", uid = d.uid }
			selectedSlot = if existingSlot ~= nil and selectedSlot == existingSlot then 0 else sNum
			renderHotbarFn()
			syncHeldToServer()
			renderInventoryFn()
		end
	end

	renderHotbarFn = function()
		local profile = deps.getProfile()
		local allList, byKey = buildDescriptors()
		reconcilePins(byKey, allList)

		local totalOwnedCount = 0
		if profile then
			for _ in pairs(profile.inventoryAnimals or {}) do
				totalOwnedCount += 1
			end
			if type(profile.crateInventory) == "table" then
				for _ in pairs(profile.crateInventory) do
					totalOwnedCount += 1
				end
			end
		end
		bpCountBadge.Text = if totalOwnedCount > 999 then "999+" else tostring(totalOwnedCount)
		bpCountBadge.Visible = totalOwnedCount > 0

		for s = 1, 9 do
			local ui = hotbarSlots[s]
			if not ui then
				continue
			end
			local desc: ItemDescriptor? = nil
			if s == 1 and profile then
				desc = byKey["Lasso:" .. profile.equippedLasso]
			elseif s == 2 and profile then
				desc = byKey["Vehicle:" .. profile.equippedVehicle]
			elseif s >= CUSTOM_SLOT_MIN then
				local p = customPins[s]
				if p then
					desc = byKey[p.kind .. ":" .. p.uid]
				end
			end

			ui.desc = desc
			if desc then
				-- Key on desc.key only (lock badge is an overlay; toggling lock must never destroy/rebuild the 3D ViewportFrame)
				local keyStr = desc.key
				if ui.renderKey ~= keyStr then
					ui.renderKey = keyStr
					ui.thumbGen += 1
					local myGen = ui.thumbGen
					if isDescThumbInstant(desc) then
						populateItemThumb(ui.vpHolder, desc)
					else
						ui.vpHolder:ClearAllChildren()
						local dRef = desc
						task.spawn(function()
							local ok, built = pcall(dRef.builder)
							if destroyed or ui.thumbGen ~= myGen or not ui.vpHolder.Parent then
								if ok and built then
									built:Destroy()
								end
								return
							end
							if ok and built then
								mountViewportModel(ui.vpHolder, built, dRef.thumbKey)
							end
						end)
					end
				end
				ui.dot.Visible = true
				ui.dot.BackgroundColor3 = if desc.inPen then Color3.fromRGB(72, 248, 128) else desc.rarityCol
				if desc.locked then
					ui.badgeLbl.Text = "🔒"
					ui.badgeLbl.Visible = true
				elseif desc.isMerged then
					ui.badgeLbl.Text = "⚡"
					ui.badgeLbl.Visible = true
				else
					ui.badgeLbl.Visible = false
				end
			else
				if ui.renderKey ~= "" then
					ui.renderKey = ""
					ui.thumbGen += 1
					ui.vpHolder:ClearAllChildren()
				end
				ui.dot.Visible = false
				ui.badgeLbl.Visible = false
			end
		end
		updateSlotVisualSelection()
		if profile then
			startVehicleCatalogPrewarm(profile.ownedVehicles)
			scheduleBackgroundTilePrewarm(allList)
		end
	end

	renderInventoryFn = function()
		local profile = deps.getProfile()
		local allList, byKey = buildDescriptors()
		reconcilePins(byKey, allList)

		for id, ref in pairs(sideTabBtns) do
			local act = (activeTab == id)
			ref.btn.BackgroundColor3 = if act then Color3.fromRGB(18, 22, 32) else Color3.fromRGB(52, 57, 72)
			ref.st.Color = if act then Color3.new(1, 1, 1) else Color3.fromRGB(16, 18, 26)
			ref.st.Thickness = if act then 2.2 else 1.6
		end

		sellBtn.Visible = (activeTab == "All" or activeTab == "Pets")
		sellBtn.Text = if sellModeActive then "SELL: ON" else "Sell Mode"
		sellBtn.BackgroundColor3 = if sellModeActive then Color3.fromRGB(255, 62, 68) else Color3.fromRGB(204, 42, 54)

		local tabTitles = {
			All = "All Items",
			Pets = if sellModeActive then "Click Pet to Sell" else "All Pets",
			Crates = "Cages",
			Locked = "Locked Pets",
			Gear = "Gear",
		}
		invTitleLbl.Text = tabTitles[activeTab] or "All Items"

		local q = string.lower(searchQuery)
		local filtered: { ItemDescriptor } = {}
		local validPoolKeys: { [string]: boolean } = {}
		for _, d in ipairs(allList) do
			validPoolKeys[d.key] = true
			local matchTab = if activeTab == "All"
				then (d.kind == "Pet" or d.kind == "Crate" or d.isEquipped)
				elseif activeTab == "Pets" then (d.kind == "Pet")
				elseif activeTab == "Crates" then (d.kind == "Crate")
				elseif activeTab == "Locked" then (d.kind == "Pet" and d.locked)
				else (d.kind == "Lasso" or d.kind == "Vehicle")
			if matchTab and (q == "" or string.find(d.searchKey, q, 1, true) ~= nil) then
				table.insert(filtered, d)
			end
		end

		-- Prune stale pool entries & detach remaining
		for k, rec in pairs(tilePool) do
			if not validPoolKeys[k] or not profile then
				rec.btn:Destroy()
				tilePool[k] = nil
			else
				rec.btn.Visible = false
			end
		end

		table.sort(filtered, function(a, b)
			local aPin = false
			local bPin = false
			for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
				local p = customPins[s]
				if p and p.kind == a.kind and p.uid == a.uid then
					aPin = true
				end
				if p and p.kind == b.kind and p.uid == b.uid then
					bPin = true
				end
			end
			if sortMode == "Newest" then
				if a.sortTime ~= b.sortTime then
					return a.sortTime > b.sortTime
				end
			elseif sortMode == "Income" then
				if math.abs(a.sortIncome - b.sortIncome) > 0.01 then
					return a.sortIncome > b.sortIncome
				end
			else
				if a.sortTier ~= b.sortTier then
					return a.sortTier > b.sortTier
				end
				if math.abs(a.sortIncome - b.sortIncome) > 0.01 then
					return a.sortIncome > b.sortIncome
				end
			end
			if aPin ~= bPin then
				return aPin
			end
			return a.uid < b.uid
		end)

		invCountLbl.Text = tostring(#filtered)

		invStreamSeq += 1
		local myStreamSeq = invStreamSeq
		local syncStart = os.clock()
		local syncCount = 0
		local deferredTiles: { GridTileRec } = {}

		for idx, d in ipairs(filtered) do
			local pinned = false
			for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
				local p = customPins[s]
				if p and p.kind == d.kind and p.uid == d.uid then
					pinned = true
					break
				end
			end

			local r = getOrCreateGridTile(d)
			r.desc = d
			r.btn.LayoutOrder = idx
			r.btn.Visible = true
			r.dot.BackgroundColor3 = if d.inPen then Color3.fromRGB(72, 248, 128) else d.rarityCol
			r.stroke.Thickness = if d.inPen or pinned or d.isEquipped then 2.4 else 1.6
			r.stroke.Color = if d.inPen or (d.kind == "Lasso" and d.isEquipped) or (d.kind == "Vehicle" and d.isEquipped)
				then Color3.fromRGB(72, 248, 128)
				elseif pinned then Color3.new(1, 1, 1)
				else Color3.fromRGB(54, 64, 88)

			if d.locked then
				r.badgeLbl.Text = "🔒"
				r.badgeLbl.Visible = true
			elseif d.isMerged then
				r.badgeLbl.Text = "⚡"
				r.badgeLbl.Visible = true
			else
				r.badgeLbl.Visible = false
			end

			if not r.thumbLoaded and not r.thumbLoading then
				if not isDescThumbInstant(d) then
					-- Non-blocking async build for any Blender vehicle whose server template is still booting
					populateGridTileThumb(r, true)
				elseif syncCount < 24 and (syncCount < 10 or (os.clock() - syncStart) < 0.0045) then
					syncCount += 1
					populateGridTileThumb(r, false)
				else
					table.insert(deferredTiles, r)
				end
			end
		end

		if #deferredTiles > 0 then
			task.spawn(function()
				local sliceStart = os.clock()
				for _, rec in ipairs(deferredTiles) do
					if destroyed or myStreamSeq ~= invStreamSeq then
						return
					end
					if rec.btn.Parent and not rec.thumbLoaded and not rec.thumbLoading then
						populateGridTileThumb(rec, true)
					end
					if os.clock() - sliceStart >= 0.004 then
						task.wait()
						sliceStart = os.clock()
					end
				end
			end)
		end
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = searchBox.Text
		if deps.getCurrentModal() == "Inventory" then
			renderInventoryFn()
		end
	end)

	invWindow:GetPropertyChangedSignal("Visible"):Connect(function()
		if not invWindow.Visible then
			hideTooltip()
		end
		updateSlotVisualSelection()
	end)

	-- Keyboard Hotbar 1..9 & Backquote (`) / B Backpack toggle
	UserInputService.InputBegan:Connect(function(inp, gp)
		if gp or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		local numSlot = KEY_BY_NUM[inp.KeyCode]
		if numSlot then
			deps.playClickSFX()
			activateSlot(numSlot)
		elseif inp.KeyCode == Enum.KeyCode.Backquote or inp.KeyCode == Enum.KeyCode.B then
			deps.playClickSFX()
			hideTooltip()
			deps.openModal(if deps.getCurrentModal() == "Inventory" then nil else "Inventory")
		end
	end)

	local function updateScale(hudScale: number, viewportSize: Vector2)
		currentHudScale = hudScale
		currentViewport = viewportSize
		local logicalW = viewportSize.X / math.max(0.4, hudScale)
		hotbarUiScale.Scale = if logicalW < 660 then math.clamp((logicalW - 14) / 634, 0.72, 1.0) else 1.0

		local isPortrait = (viewportSize.X < 620)
		if isPortrait then
			sidebarFrame.AnchorPoint = Vector2.new(0, 0)
			sidebarFrame.Position = UDim2.fromOffset(10, 44)
			sidebarFrame.Size = UDim2.new(1, -20, 0, 34)
			sideLayout.FillDirection = Enum.FillDirection.Horizontal
			sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			for _, ref in pairs(sideTabBtns) do
				ref.btn.Size = UDim2.fromOffset(72, 28)
				ref.btn.TextSize = 12
			end
			sortHeader.Visible = false
			sortBtn.Size = UDim2.fromOffset(66, 28)
			sortBtn.TextSize = 12
			sellBtn.Size = UDim2.fromOffset(68, 28)
			sellBtn.TextSize = 12
			invHintLbl.Visible = false
			invScroll.Position = UDim2.fromOffset(10, 84)
			invScroll.Size = UDim2.new(1, -20, 1, -92)
		else
			sidebarFrame.AnchorPoint = Vector2.new(1, 0)
			sidebarFrame.Position = UDim2.new(0, -10, 0, 8)
			sidebarFrame.Size = UDim2.fromOffset(102, 368)
			sideLayout.FillDirection = Enum.FillDirection.Vertical
			sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			for _, ref in pairs(sideTabBtns) do
				ref.btn.Size = UDim2.fromOffset(102, 38)
				ref.btn.TextSize = 15
			end
			sortHeader.Visible = true
			sortBtn.Size = UDim2.fromOffset(102, 36)
			sortBtn.TextSize = 15
			sellBtn.Size = UDim2.fromOffset(102, 34)
			sellBtn.TextSize = 14
			invHintLbl.Visible = true
			invScroll.Position = UDim2.fromOffset(12, 48)
			invScroll.Size = UDim2.new(1, -24, 1, -56)
		end

		if hoveredTooltipTarget and not hoveredTooltipTarget.Visible then
			hideTooltip()
		end
	end

	local function clearSelection()
		selectedSlot = 0
		syncHeldToServer()
		updateSlotVisualSelection()
	end

	local function equipCrateByUid(crateUid: string): boolean
		if type(crateUid) ~= "string" or crateUid == "" then
			return false
		end
		local profile = deps.getProfile()
		if not profile or type(profile.crateInventory) ~= "table" or not profile.crateInventory[crateUid] then
			return false
		end
		manuallyUnpinned["Crate:" .. crateUid] = nil
		local existingSlot = findPinnedSlotByUid("Crate", crateUid)
		local sNum = existingSlot or findFirstEmptyCustomSlot() or CUSTOM_SLOT_MAX
		customPins[sNum] = { kind = "Crate", uid = crateUid }
		selectedSlot = sNum
		renderHotbarFn()
		syncHeldToServer()
		return true
	end

	local function destroyAll()
		destroyed = true
		tilePrewarmSeq += 1
		invStreamSeq += 1
		for _, entry in ipairs(gpuWarmQueue) do
			if entry.model then
				entry.model:Destroy()
			end
		end
		table.clear(gpuWarmQueue)
		hideTooltip()
		cancelActiveDrag()
		if overlayGui.Parent then
			overlayGui:Destroy()
		end
		for _, rec in pairs(tilePool) do
			if rec.btn then
				rec.btn:Destroy()
			end
		end
		table.clear(tilePool)
	end

	renderHotbarFn()

	return {
		renderHotbar = renderHotbarFn,
		renderInventory = renderInventoryFn,
		updateSlotVisuals = updateSlotVisualSelection,
		syncHeldToServer = syncHeldToServer,
		clearSelection = clearSelection,
		equipCrateByUid = equipCrateByUid,
		updateScale = updateScale,
		hideTooltip = hideTooltip,
		destroy = destroyAll,
	}
end

return BackpackHotbarController
