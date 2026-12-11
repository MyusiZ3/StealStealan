--!strict
-- AvatarCatalogModal.luau
-- Centered 2-Column In-Game Roblox Avatar Catalog Shop UI:
-- Left: Live 3D Character Preview ViewportFrame (drag to rotate 360, auto-syncs on Try On / Reset Avatar)
-- Right: Search, Sort, Categories, Wearing Tab, Item Grid (Try On / Remove / Buy with Robux), & Load More

local AvatarEditorService = game:GetService("AvatarEditorService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AvatarCatalogModal = {}

type CatalogItem = {
	id: number,
	itemType: string, -- "Asset" | "Bundle"
	name: string,
	creatorName: string,
	price: number,
	assetTypeId: number,
}

type CategoryDef = {
	id: string,
	label: string,
	isBundle: boolean?,
	bundleTypes: { Enum.BundleType }?,
	isWearing: boolean?,
	assetTypes: { Enum.AvatarAssetType }?,
}

local CATEGORIES: { CategoryDef } = {
	{
		id = "Popular",
		label = "Popular",
		assetTypes = {
			Enum.AvatarAssetType.Shirt,
			Enum.AvatarAssetType.Pants,
			Enum.AvatarAssetType.Hat,
			Enum.AvatarAssetType.HairAccessory,
			Enum.AvatarAssetType.BackAccessory,
			Enum.AvatarAssetType.JacketAccessory,
		},
	},
	{
		id = "Shirts",
		label = "Shirts",
		assetTypes = {
			Enum.AvatarAssetType.Shirt,
			Enum.AvatarAssetType.ShirtAccessory,
			Enum.AvatarAssetType.JacketAccessory,
			Enum.AvatarAssetType.SweaterAccessory,
			Enum.AvatarAssetType.TShirtAccessory,
		},
	},
	{
		id = "Pants",
		label = "Pants",
		assetTypes = {
			Enum.AvatarAssetType.Pants,
			Enum.AvatarAssetType.PantsAccessory,
			Enum.AvatarAssetType.ShortsAccessory,
			Enum.AvatarAssetType.DressSkirtAccessory,
		},
	},
	{
		id = "Hair",
		label = "Hair",
		assetTypes = { Enum.AvatarAssetType.HairAccessory },
	},
	{
		id = "Hats",
		label = "Hats",
		assetTypes = { Enum.AvatarAssetType.Hat },
	},
	{
		id = "Back",
		label = "Accessories",
		assetTypes = {
			Enum.AvatarAssetType.BackAccessory,
			Enum.AvatarAssetType.ShoulderAccessory,
			Enum.AvatarAssetType.FrontAccessory,
			Enum.AvatarAssetType.NeckAccessory,
			Enum.AvatarAssetType.WaistAccessory,
		},
	},
	{
		id = "Faces",
		label = "Faces",
		assetTypes = {
			Enum.AvatarAssetType.Face,
			Enum.AvatarAssetType.FaceAccessory,
		},
	},
	{
		id = "Bundles",
		label = "Bundles",
		isBundle = true,
		bundleTypes = { Enum.BundleType.BodyParts, Enum.BundleType.DynamicHead },
	},
	{
		id = "Animations",
		label = "Animations",
		isBundle = true,
		bundleTypes = { Enum.BundleType.Animations },
	},
	{
		id = "Wearing",
		label = "Wearing",
		isWearing = true,
	},
}

local SORT_MODES = {
	{ id = "Relevance", label = "Sort: Popular", enumVal = Enum.CatalogSortType.Relevance },
	{ id = "MostFavorited", label = "Sort: Top Rated", enumVal = Enum.CatalogSortType.MostFavorited },
	{ id = "PriceLow", label = "Sort: Cheapest", enumVal = Enum.CatalogSortType.PriceLowToHigh },
	{ id = "PriceHigh", label = "Sort: Priciest", enumVal = Enum.CatalogSortType.PriceHighToLow },
}

local C = {
	Bg = Color3.fromRGB(16, 20, 32),
	Header = Color3.fromRGB(22, 28, 46),
	PreviewBg = Color3.fromRGB(12, 16, 28),
	Card = Color3.fromRGB(26, 33, 52),
	Input = Color3.fromRGB(14, 18, 28),
	Stroke = Color3.fromRGB(58, 72, 108),
	Accent = Color3.fromRGB(56, 189, 248),
	Green = Color3.fromRGB(34, 197, 94),
	Gold = Color3.fromRGB(250, 204, 21),
	Red = Color3.fromRGB(239, 68, 68),
	Purple = Color3.fromRGB(139, 92, 246),
	TextMain = Color3.fromRGB(244, 247, 255),
	TextMuted = Color3.fromRGB(152, 166, 196),
}

local function addCorner(inst: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end

local function addStroke(inst: GuiObject, thick: number, col: Color3, transp: number?)
	local s = Instance.new("UIStroke")
	s.Thickness = thick
	s.Color = col
	s.Transparency = transp or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function makeThumbUrl(item: CatalogItem): string
	if item.itemType == "Bundle" then
		return string.format("rbxthumb://type=BundleThumbnail&id=%d&w=150&h=150", item.id)
	end
	return string.format("rbxthumb://type=Asset&id=%d&w=150&h=150", item.id)
end

local function resolveAssetTypeId(rawAssetType: any): number
	local num = tonumber(rawAssetType)
	if num and num > 0 then
		return math.floor(num)
	end
	if typeof(rawAssetType) == "EnumItem" then
		return (rawAssetType :: EnumItem).Value
	end
	if type(rawAssetType) == "string" and rawAssetType ~= "" then
		local ok1, e1 = pcall(function()
			return (Enum.AssetType :: any)[rawAssetType]
		end)
		if ok1 and typeof(e1) == "EnumItem" then
			return (e1 :: EnumItem).Value
		end
		local ok2, e2 = pcall(function()
			return (Enum.AvatarAssetType :: any)[rawAssetType]
		end)
		if ok2 and typeof(e2) == "EnumItem" then
			return (e2 :: EnumItem).Value
		end
	end
	return 0
end

local function parseCatalogPage(rawPage: { any }, defaultBundle: boolean): { CatalogItem }
	local out: { CatalogItem } = {}
	for _, raw in ipairs(rawPage) do
		if type(raw) == "table" then
			local id = math.floor(tonumber(raw.Id) or 0)
			if id > 0 then
				local itemType = if defaultBundle or tostring(raw.ItemType) == "Bundle" then "Bundle" else "Asset"
				local price = math.max(0, math.floor(tonumber(raw.Price) or tonumber(raw.LowestPrice) or 0))
				local assetTypeId = if itemType == "Bundle" then 0 else resolveAssetTypeId(raw.AssetType)
				table.insert(out, {
					id = id,
					itemType = itemType,
					name = tostring(raw.Name or "Catalog Item"),
					creatorName = tostring(raw.CreatorName or "Roblox"),
					price = price,
					assetTypeId = assetTypeId,
				})
			end
		end
	end
	return out
end

export type CatalogController = {
	Open: () -> (),
	Close: () -> (),
	Toggle: () -> (),
	IsOpen: () -> boolean,
}

function AvatarCatalogModal.Mount(playerGui: PlayerGui, onOpenChanged: ((boolean) -> ())?): CatalogController
	local localPlayer = Players.LocalPlayer
	local oldGui = playerGui:FindFirstChild("AvatarCatalogGui")
	if oldGui then
		oldGui:Destroy()
	end

	local catalogGui = Instance.new("ScreenGui")
	catalogGui.Name = "AvatarCatalogGui"
	catalogGui.ResetOnSpawn = false
	catalogGui.IgnoreGuiInset = true
	catalogGui.ScreenInsets = Enum.ScreenInsets.None
	catalogGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	catalogGui.DisplayOrder = 25
	catalogGui.Enabled = false
	catalogGui.Parent = playerGui

	-- Full-screen dimmed backdrop (plain Frame with Active=true: blocks world clicks, NEVER closes accidentally on click!)
	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Active = true
	backdrop.ZIndex = 45
	backdrop.Parent = catalogGui

	local panel = Instance.new("Frame")
	panel.Name = "AvatarCatalogPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.new(0.5, 0, 0.5, 18)
	panel.Size = UDim2.new(0.88, 0, 0.84, 0)
	panel.BackgroundColor3 = C.Bg
	panel.Active = true
	panel.ClipsDescendants = true
	panel.ZIndex = 46
	panel.Parent = backdrop
	addCorner(panel, 16)
	addStroke(panel, 2, C.Stroke, 0.15)

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(320, 300)
	sizeConstraint.MaxSize = Vector2.new(960, 620)
	sizeConstraint.Parent = panel

	-- Header Bar
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundColor3 = C.Header
	header.BorderSizePixel = 0
	header.ZIndex = 47
	header.Parent = panel

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(16, 4)
	titleLbl.Size = UDim2.new(1, -180, 0, 24)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = "AVATAR CATALOG SHOP"
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextSize = 20
	titleLbl.TextColor3 = C.TextMain
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.ZIndex = 48
	titleLbl.Parent = header

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(16, 27)
	subLbl.Size = UDim2.new(1, -180, 0, 16)
	subLbl.BackgroundTransparency = 1
	subLbl.Text = "Try on outfits live on your character & buy directly to your Roblox Avatar!"
	subLbl.Font = Enum.Font.GothamMedium
	subLbl.TextSize = 11
	subLbl.TextColor3 = C.TextMuted
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.ZIndex = 48
	subLbl.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -10, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.BackgroundColor3 = C.Red
	closeBtn.Text = "X"
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.TextSize = 15
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.ZIndex = 48
	closeBtn.Parent = header
	addCorner(closeBtn, 9)

	-- Body Container (Left: 3D Character Preview | Right: Catalog Browser) above Bottom Wearing Remove Tray
	local body = Instance.new("Frame")
	body.Position = UDim2.fromOffset(12, 54)
	body.Size = UDim2.new(1, -24, 1, -124)
	body.BackgroundTransparency = 1
	body.ZIndex = 47
	body.Parent = panel

	-- BOTTOM TRAY: Per-Object Remove Bar for EVERY item currently worn on the avatar (like Catalog Avatar Creator!)
	local wornTrayBar = Instance.new("Frame")
	wornTrayBar.Name = "CurrentlyWearingTray"
	wornTrayBar.AnchorPoint = Vector2.new(0, 1)
	wornTrayBar.Position = UDim2.new(0, 12, 1, -8)
	wornTrayBar.Size = UDim2.new(1, -24, 0, 56)
	wornTrayBar.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
	wornTrayBar.ZIndex = 47
	wornTrayBar.Parent = panel
	addCorner(wornTrayBar, 10)
	addStroke(wornTrayBar, 1, C.Stroke, 0.3)

	local wornTrayLbl = Instance.new("TextLabel")
	wornTrayLbl.Position = UDim2.fromOffset(10, 0)
	wornTrayLbl.Size = UDim2.new(0, 118, 1, 0)
	wornTrayLbl.BackgroundTransparency = 1
	wornTrayLbl.Text = "WEARING\n(Click X to remove)"
	wornTrayLbl.Font = Enum.Font.GothamBold
	wornTrayLbl.TextSize = 10
	wornTrayLbl.TextColor3 = C.TextMuted
	wornTrayLbl.TextXAlignment = Enum.TextXAlignment.Left
	wornTrayLbl.ZIndex = 48
	wornTrayLbl.Parent = wornTrayBar

	local wornTrayScroll = Instance.new("ScrollingFrame")
	wornTrayScroll.Position = UDim2.fromOffset(130, 4)
	wornTrayScroll.Size = UDim2.new(1, -138, 1, -8)
	wornTrayScroll.BackgroundTransparency = 1
	wornTrayScroll.BorderSizePixel = 0
	wornTrayScroll.ScrollBarThickness = 4
	wornTrayScroll.ScrollBarImageColor3 = C.Accent
	wornTrayScroll.ScrollingDirection = Enum.ScrollingDirection.X
	wornTrayScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	wornTrayScroll.CanvasSize = UDim2.fromOffset(0, 0)
	wornTrayScroll.ZIndex = 48
	wornTrayScroll.Parent = wornTrayBar

	local wornTrayLayout = Instance.new("UIListLayout")
	wornTrayLayout.FillDirection = Enum.FillDirection.Horizontal
	wornTrayLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	wornTrayLayout.SortOrder = Enum.SortOrder.LayoutOrder
	wornTrayLayout.Padding = UDim.new(0, 6)
	wornTrayLayout.Parent = wornTrayScroll

	-- LEFT COLUMN: 3D Character Preview
	local previewCol = Instance.new("Frame")
	previewCol.Name = "CharacterPreviewCol"
	previewCol.Position = UDim2.fromOffset(0, 0)
	previewCol.Size = UDim2.new(0.31, -6, 1, 0)
	previewCol.BackgroundColor3 = C.PreviewBg
	previewCol.ClipsDescendants = true
	previewCol.ZIndex = 47
	previewCol.Parent = body
	addCorner(previewCol, 12)
	addStroke(previewCol, 1.5, C.Stroke, 0.25)

	local previewGrad = Instance.new("UIGradient")
	previewGrad.Rotation = 90
	previewGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 38, 66)),
		ColorSequenceKeypoint.new(0.65, Color3.fromRGB(16, 22, 38)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 14, 24)),
	})
	previewGrad.Parent = previewCol

	local previewNameLbl = Instance.new("TextLabel")
	previewNameLbl.Position = UDim2.fromOffset(10, 8)
	previewNameLbl.Size = UDim2.new(1, -20, 0, 20)
	previewNameLbl.BackgroundTransparency = 1
	previewNameLbl.Text = if localPlayer then localPlayer.DisplayName else "Your Avatar"
	previewNameLbl.Font = Enum.Font.FredokaOne
	previewNameLbl.TextSize = 15
	previewNameLbl.TextColor3 = C.TextMain
	previewNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	previewNameLbl.ZIndex = 49
	previewNameLbl.Parent = previewCol

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "AvatarViewport"
	viewport.Position = UDim2.fromOffset(4, 28)
	viewport.Size = UDim2.new(1, -8, 1, -104)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(190, 200, 220)
	viewport.LightColor = Color3.fromRGB(255, 250, 242)
	viewport.LightDirection = Vector3.new(-1, -1, -1)
	viewport.ZIndex = 48
	viewport.Parent = previewCol

	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = viewport

	local vpCam = Instance.new("Camera")
	vpCam.FieldOfView = 34
	vpCam.Parent = viewport
	viewport.CurrentCamera = vpCam

	local dragHint = Instance.new("TextLabel")
	dragHint.AnchorPoint = Vector2.new(0.5, 1)
	dragHint.Position = UDim2.new(0.5, 0, 1, -56)
	dragHint.Size = UDim2.new(1, -16, 0, 16)
	dragHint.BackgroundTransparency = 1
	dragHint.Text = "Drag to rotate 360°"
	dragHint.Font = Enum.Font.GothamMedium
	dragHint.TextSize = 10
	dragHint.TextColor3 = C.TextMuted
	dragHint.ZIndex = 49
	dragHint.Parent = previewCol

	local wearingCountLbl = Instance.new("TextLabel")
	wearingCountLbl.AnchorPoint = Vector2.new(0.5, 1)
	wearingCountLbl.Position = UDim2.new(0.5, 0, 1, -40)
	wearingCountLbl.Size = UDim2.new(1, -16, 0, 16)
	wearingCountLbl.BackgroundTransparency = 1
	wearingCountLbl.Text = "Trying On: 0 items"
	wearingCountLbl.Font = Enum.Font.GothamBold
	wearingCountLbl.TextSize = 11
	wearingCountLbl.TextColor3 = C.Accent
	wearingCountLbl.ZIndex = 49
	wearingCountLbl.Parent = previewCol

	local resetBtn = Instance.new("TextButton")
	resetBtn.AnchorPoint = Vector2.new(0.5, 1)
	resetBtn.Position = UDim2.new(0.5, 0, 1, -8)
	resetBtn.Size = UDim2.new(1, -20, 0, 28)
	resetBtn.BackgroundColor3 = Color3.fromRGB(48, 58, 86)
	resetBtn.Text = "Reset Avatar"
	resetBtn.Font = Enum.Font.GothamBold
	resetBtn.TextSize = 12
	resetBtn.TextColor3 = C.TextMain
	resetBtn.ZIndex = 49
	resetBtn.Parent = previewCol
	addCorner(resetBtn, 8)
	addStroke(resetBtn, 1, C.Accent, 0.35)

	-- RIGHT COLUMN: Catalog Browser
	local browserCol = Instance.new("Frame")
	browserCol.Name = "CatalogBrowserCol"
	browserCol.AnchorPoint = Vector2.new(1, 0)
	browserCol.Position = UDim2.new(1, 0, 0, 0)
	browserCol.Size = UDim2.new(0.69, -6, 1, 0)
	browserCol.BackgroundTransparency = 1
	browserCol.ZIndex = 47
	browserCol.Parent = body

	-- Search & Sort Row
	local searchRow = Instance.new("Frame")
	searchRow.Position = UDim2.fromOffset(0, 0)
	searchRow.Size = UDim2.new(1, 0, 0, 32)
	searchRow.BackgroundTransparency = 1
	searchRow.ZIndex = 47
	searchRow.Parent = browserCol

	local searchBox = Instance.new("TextBox")
	searchBox.Size = UDim2.new(1, -204, 1, 0)
	searchBox.BackgroundColor3 = C.Input
	searchBox.PlaceholderText = "Search shirts, pants, hair, hats, wings..."
	searchBox.PlaceholderColor3 = C.TextMuted
	searchBox.Text = ""
	searchBox.ClearTextOnFocus = false
	searchBox.Font = Enum.Font.GothamMedium
	searchBox.TextSize = 12
	searchBox.TextColor3 = C.TextMain
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.ZIndex = 48
	searchBox.Parent = searchRow
	addCorner(searchBox, 8)
	addStroke(searchBox, 1, C.Stroke, 0.25)
	local sbPad = Instance.new("UIPadding")
	sbPad.PaddingLeft = UDim.new(0, 9)
	sbPad.PaddingRight = UDim.new(0, 9)
	sbPad.Parent = searchBox

	local searchBtn = Instance.new("TextButton")
	searchBtn.AnchorPoint = Vector2.new(1, 0)
	searchBtn.Position = UDim2.new(1, -120, 0, 0)
	searchBtn.Size = UDim2.fromOffset(78, 32)
	searchBtn.BackgroundColor3 = C.Accent
	searchBtn.Text = "Search"
	searchBtn.Font = Enum.Font.GothamBold
	searchBtn.TextSize = 12
	searchBtn.TextColor3 = Color3.fromRGB(10, 16, 28)
	searchBtn.ZIndex = 48
	searchBtn.Parent = searchRow
	addCorner(searchBtn, 8)

	local sortBtn = Instance.new("TextButton")
	sortBtn.AnchorPoint = Vector2.new(1, 0)
	sortBtn.Position = UDim2.new(1, 0, 0, 0)
	sortBtn.Size = UDim2.fromOffset(114, 32)
	sortBtn.BackgroundColor3 = C.Card
	sortBtn.Text = SORT_MODES[1].label
	sortBtn.Font = Enum.Font.GothamBold
	sortBtn.TextSize = 10
	sortBtn.TextColor3 = C.TextMain
	sortBtn.ZIndex = 48
	sortBtn.Parent = searchRow
	addCorner(sortBtn, 8)
	addStroke(sortBtn, 1, C.Stroke, 0.25)

	-- Category Strip
	local catScroll = Instance.new("ScrollingFrame")
	catScroll.Position = UDim2.fromOffset(0, 38)
	catScroll.Size = UDim2.new(1, 0, 0, 30)
	catScroll.BackgroundTransparency = 1
	catScroll.BorderSizePixel = 0
	catScroll.ScrollBarThickness = 0
	catScroll.ScrollingDirection = Enum.ScrollingDirection.X
	catScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	catScroll.CanvasSize = UDim2.fromOffset(0, 0)
	catScroll.ZIndex = 47
	catScroll.Parent = browserCol

	local catLayout = Instance.new("UIListLayout")
	catLayout.FillDirection = Enum.FillDirection.Horizontal
	catLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	catLayout.SortOrder = Enum.SortOrder.LayoutOrder
	catLayout.Padding = UDim.new(0, 5)
	catLayout.Parent = catScroll

	-- Items Grid Scroll
	local gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Position = UDim2.fromOffset(0, 74)
	gridScroll.Size = UDim2.new(1, 0, 1, -110)
	gridScroll.BackgroundColor3 = Color3.fromRGB(12, 15, 24)
	gridScroll.BorderSizePixel = 0
	gridScroll.ScrollBarThickness = 6
	gridScroll.ScrollBarImageColor3 = C.Accent
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.CanvasSize = UDim2.fromOffset(0, 0)
	gridScroll.ZIndex = 47
	gridScroll.Parent = browserCol
	addCorner(gridScroll, 10)

	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 8)
	gridPad.PaddingBottom = UDim.new(0, 10)
	gridPad.PaddingLeft = UDim.new(0, 8)
	gridPad.PaddingRight = UDim.new(0, 8)
	gridPad.Parent = gridScroll

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(132, 192)
	gridLayout.CellPadding = UDim2.fromOffset(8, 8)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.Parent = gridScroll

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Position = UDim2.fromOffset(0, 74)
	statusLbl.Size = UDim2.new(1, 0, 1, -110)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Text = "Loading catalog..."
	statusLbl.Font = Enum.Font.GothamBold
	statusLbl.TextSize = 13
	statusLbl.TextColor3 = C.TextMuted
	statusLbl.Visible = false
	statusLbl.ZIndex = 49
	statusLbl.Parent = browserCol

	local loadMoreBtn = Instance.new("TextButton")
	loadMoreBtn.AnchorPoint = Vector2.new(1, 1)
	loadMoreBtn.Position = UDim2.new(1, 0, 1, 0)
	loadMoreBtn.Size = UDim2.fromOffset(146, 30)
	loadMoreBtn.BackgroundColor3 = C.Purple
	loadMoreBtn.Text = "Load More Items"
	loadMoreBtn.Font = Enum.Font.GothamBold
	loadMoreBtn.TextSize = 11
	loadMoreBtn.TextColor3 = Color3.new(1, 1, 1)
	loadMoreBtn.Visible = false
	loadMoreBtn.ZIndex = 48
	loadMoreBtn.Parent = browserCol
	addCorner(loadMoreBtn, 8)

	-- 3D Character Preview Logic (Clone player's live character + drag to rotate 360)
	local previewRig: Model? = nil
	local previewYaw = 0.25
	local isDraggingPreview = false
	local lastDragX = 0
	local previewCenter = Vector3.new(0, 2.7, 0)
	local previewDist = 7.4
	local refreshPreviewGen = 0

	local function updatePreviewCamera()
		local offset = CFrame.Angles(0, previewYaw, 0):VectorToWorldSpace(Vector3.new(0, 0.35, -previewDist))
		vpCam.CFrame = CFrame.lookAt(previewCenter + offset, previewCenter)
	end

	local function rebuildCharacterPreview()
		refreshPreviewGen += 1
		local myGen = refreshPreviewGen
		if previewRig then
			previewRig:Destroy()
			previewRig = nil
		end
		local char = if localPlayer then localPlayer.Character else nil
		if not char then
			return
		end
		local prevArch = char.Archivable
		char.Archivable = true
		local clone = char:Clone()
		char.Archivable = prevArch
		if not clone or myGen ~= refreshPreviewGen then
			if clone then clone:Destroy() end
			return
		end

		-- Strip scripts, held pets/tools, sound, & nameplates from the preview clone
		for _, desc in ipairs(clone:GetDescendants()) do
			if
				desc:IsA("Script")
				or desc:IsA("LocalScript")
				or desc:IsA("ModuleScript")
				or desc:IsA("Sound")
				or desc:IsA("BillboardGui")
				or desc:IsA("ParticleEmitter")
				or desc:IsA("Beam")
				or desc:IsA("Trail")
				or desc:IsA("PointLight")
			then
				desc:Destroy()
			elseif desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
			end
		end
		for _, ch in ipairs(clone:GetChildren()) do
			if ch:IsA("Tool") or string.sub(ch.Name, 1, 10) == "ClientHeld" or string.sub(ch.Name, 1, 10) == "RemoteHeld" then
				ch:Destroy()
			end
		end

		local hum = clone:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end

		local cf, sz = clone:GetBoundingBox()
		local pivotOff = clone:GetPivot().Position - cf.Position
		clone:PivotTo(CFrame.new(pivotOff))
		clone.Parent = worldModel
		previewRig = clone

		local _, fitSz = clone:GetBoundingBox()
		previewCenter = Vector3.new(0, 0.05, 0)
		previewDist = math.clamp(math.max(fitSz.Y, fitSz.X) * 1.48, 6.2, 10.5)
		updatePreviewCamera()
	end

	viewport.InputBegan:Connect(function(inp: InputObject)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			isDraggingPreview = true
			lastDragX = inp.Position.X
		end
	end)
	UserInputService.InputChanged:Connect(function(inp: InputObject)
		if not isDraggingPreview or not catalogGui.Enabled then
			return
		end
		if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
			local dx = inp.Position.X - lastDragX
			lastDragX = inp.Position.X
			previewYaw -= dx * 0.015
			updatePreviewCamera()
		end
	end)
	UserInputService.InputEnded:Connect(function(inp: InputObject)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			isDraggingPreview = false
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		if catalogGui.Enabled and previewRig and not isDraggingPreview then
			previewYaw += dt * 0.35
			updatePreviewCamera()
		end
	end)

	-- Catalog State
	local activeCatIdx = 1
	local activeSortIdx = 1
	local currentPages: CatalogPages? = nil
	local currentItems: { CatalogItem } = {}
	local wornList: { CatalogItem } = {}
	local currentOutfitList: { CatalogItem } = {}
	local wornMap: { [string]: boolean } = {}
	local fetchGen = 0
	local isLoading = false
	local hasLoadedOnce = false
	local catButtons: { TextButton } = {}

	local function itemKey(itemType: string, id: number): string
		return itemType .. ":" .. tostring(id)
	end

	local isCompactMobile = false

	local function renderWearingTray()
		for _, ch in ipairs(wornTrayScroll:GetChildren()) do
			if ch:IsA("Frame") or ch:IsA("TextLabel") then
				ch:Destroy()
			end
		end
		if #currentOutfitList == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.fromOffset(220, if isCompactMobile then 24 else 36)
			empty.BackgroundTransparency = 1
			empty.Text = "No worn accessories or clothes detected."
			empty.Font = Enum.Font.GothamMedium
			empty.TextSize = if isCompactMobile then 10 else 11
			empty.TextColor3 = C.TextMuted
			empty.TextXAlignment = Enum.TextXAlignment.Left
			empty.ZIndex = 49
			empty.Parent = wornTrayScroll
			return
		end
		local chipPx = if isCompactMobile then 28 else 46
		local rmPx = if isCompactMobile then 14 else 18
		for idx, item in ipairs(currentOutfitList) do
			local chip = Instance.new("Frame")
			chip.Name = "WornChip_" .. tostring(item.id)
			chip.LayoutOrder = idx
			chip.Size = UDim2.fromOffset(chipPx, chipPx)
			chip.BackgroundColor3 = C.Card
			chip.ZIndex = 49
			chip.Parent = wornTrayScroll
			addCorner(chip, if isCompactMobile then 6 else 8)
			addStroke(chip, 1, if wornMap[itemKey(item.itemType, item.id)] then C.Green else C.Stroke, 0.2)

			local img = Instance.new("ImageLabel")
			img.Position = UDim2.fromOffset(2, 2)
			img.Size = UDim2.new(1, -4, 1, -4)
			img.BackgroundTransparency = 1
			img.Image = makeThumbUrl(item)
			img.ScaleType = Enum.ScaleType.Fit
			img.ZIndex = 50
			img.Parent = chip

			local rmBtn = Instance.new("TextButton")
			rmBtn.AnchorPoint = Vector2.new(1, 0)
			rmBtn.Position = UDim2.new(1, 2, 0, -2)
			rmBtn.Size = UDim2.fromOffset(rmPx, rmPx)
			rmBtn.BackgroundColor3 = C.Red
			rmBtn.Text = "X"
			rmBtn.Font = Enum.Font.FredokaOne
			rmBtn.TextSize = if isCompactMobile then 8 else 10
			rmBtn.TextColor3 = Color3.new(1, 1, 1)
			rmBtn.ZIndex = 52
			rmBtn.Parent = chip
			addCorner(rmBtn, 999)

			rmBtn.MouseButton1Click:Connect(function()
				Remotes.Get("AvatarCatalogAction"):FireServer({
					action = "RemoveCurrent",
					id = item.id,
					itemType = item.itemType,
				})
			end)
		end
	end

	local function refreshCategoryStyles()
		for i, btn in ipairs(catButtons) do
			local cat = CATEGORIES[i]
			local isAct = (i == activeCatIdx)
			btn.BackgroundColor3 = if isAct then C.Accent else C.Card
			btn.TextColor3 = if isAct then Color3.fromRGB(10, 16, 28) else C.TextMain
			if cat.isWearing then
				btn.Text = string.format("Wearing (%d)", #wornList)
			else
				btn.Text = cat.label
			end
		end
		wearingCountLbl.Text = string.format("Trying On: %d item%s", #wornList, if #wornList == 1 then "" else "s")
	end

	local function clearGrid()
		for _, ch in ipairs(gridScroll:GetChildren()) do
			if ch:IsA("Frame") then
				ch:Destroy()
			end
		end
	end

	local function renderItems(items: { CatalogItem })
		clearGrid()
		statusLbl.Visible = (#items == 0)
		if #items == 0 then
			local cat = CATEGORIES[activeCatIdx]
			if cat.isWearing then
				statusLbl.Text = "Not trying on any items yet. Click 'Try On' on any item!"
			else
				statusLbl.Text = "No catalog items found. Try another keyword or category."
			end
			return
		end

		local compact = isCompactMobile
		local padX = if compact then 4 else 7
		local thumbH = if compact then 44 else 92
		local nameY = if compact then 50 else 103
		local nameH = if compact then 14 else 26
		local priceY = if compact then 64 else 130
		local priceH = if compact then 12 else 15
		local btnH = if compact then 20 else 28
		local btnBottom = if compact then -24 else -36
		local btnGap = if compact then 6 else 9
		local textSz = if compact then 9 else 10

		for idx, item in ipairs(items) do
			local isWorn = wornMap[itemKey(item.itemType, item.id)] == true
			local card = Instance.new("Frame")
			card.Name = "Item_" .. tostring(item.id)
			card.LayoutOrder = idx
			card.BackgroundColor3 = C.Card
			card.ZIndex = 48
			card.Parent = gridScroll
			addCorner(card, if compact then 8 else 10)
			addStroke(card, if isWorn then 2 else 1, if isWorn then C.Green else C.Stroke, if isWorn then 0.05 else 0.35)

			local thumbBg = Instance.new("Frame")
			thumbBg.Position = UDim2.fromOffset(padX, padX)
			thumbBg.Size = UDim2.new(1, -padX * 2, 0, thumbH)
			thumbBg.BackgroundColor3 = Color3.fromRGB(18, 23, 38)
			thumbBg.ZIndex = 49
			thumbBg.Parent = card
			addCorner(thumbBg, if compact then 6 else 8)

			local thumb = Instance.new("ImageLabel")
			thumb.Size = UDim2.fromScale(1, 1)
			thumb.BackgroundTransparency = 1
			thumb.Image = makeThumbUrl(item)
			thumb.ScaleType = Enum.ScaleType.Fit
			thumb.ZIndex = 50
			thumb.Parent = thumbBg

			if isWorn then
				local badge = Instance.new("TextLabel")
				badge.AnchorPoint = Vector2.new(1, 0)
				badge.Position = UDim2.new(1, -3, 0, 3)
				badge.Size = UDim2.fromOffset(if compact then 40 else 54, if compact then 12 else 15)
				badge.BackgroundColor3 = C.Green
				badge.Text = if compact then "WORN" else "WEARING"
				badge.Font = Enum.Font.GothamBlack
				badge.TextSize = if compact then 7 else 8
				badge.TextColor3 = Color3.fromRGB(8, 20, 12)
				badge.ZIndex = 51
				badge.Parent = thumbBg
				addCorner(badge, 4)
			end

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Position = UDim2.fromOffset(padX, nameY)
			nameLbl.Size = UDim2.new(1, -padX * 2, 0, nameH)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Text = item.name
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextSize = textSz
			nameLbl.TextColor3 = C.TextMain
			nameLbl.TextWrapped = not compact
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextYAlignment = Enum.TextYAlignment.Top
			nameLbl.ZIndex = 49
			nameLbl.Parent = card

			local priceLbl = Instance.new("TextLabel")
			priceLbl.Position = UDim2.fromOffset(padX, priceY)
			priceLbl.Size = UDim2.new(1, -padX * 2, 0, priceH)
			priceLbl.BackgroundTransparency = 1
			priceLbl.Text = if item.price > 0 then ("R$ " .. tostring(item.price)) else (if compact then "Free" else "Free / Off-Sale")
			priceLbl.Font = Enum.Font.GothamBold
			priceLbl.TextSize = textSz
			priceLbl.TextColor3 = if item.price > 0 then C.Gold else C.TextMuted
			priceLbl.TextXAlignment = Enum.TextXAlignment.Left
			priceLbl.ZIndex = 49
			priceLbl.Parent = card

			local tryBtn = Instance.new("TextButton")
			tryBtn.Position = UDim2.new(0, padX, 1, btnBottom)
			tryBtn.Size = UDim2.new(0.5, -btnGap, 0, btnH)
			tryBtn.BackgroundColor3 = if isWorn then Color3.fromRGB(245, 158, 11) else Color3.fromRGB(46, 60, 94)
			tryBtn.Text = if isWorn then (if compact then "Off" else "Remove") else (if compact then "Try" else "Try On")
			tryBtn.Font = Enum.Font.GothamBold
			tryBtn.TextSize = textSz
			tryBtn.TextColor3 = Color3.new(1, 1, 1)
			tryBtn.ZIndex = 49
			tryBtn.Parent = card
			addCorner(tryBtn, if compact then 5 else 7)

			tryBtn.MouseButton1Click:Connect(function()
				Remotes.Get("AvatarCatalogAction"):FireServer({
					action = "TryOn",
					id = item.id,
					itemType = item.itemType,
					assetTypeId = item.assetTypeId,
					name = item.name,
					price = item.price,
				})
			end)

			local buyBtn = Instance.new("TextButton")
			buyBtn.AnchorPoint = Vector2.new(1, 0)
			buyBtn.Position = UDim2.new(1, -padX, 1, btnBottom)
			buyBtn.Size = UDim2.new(0.5, -btnGap, 0, btnH)
			buyBtn.BackgroundColor3 = C.Green
			buyBtn.Text = "Buy"
			buyBtn.Font = Enum.Font.GothamBold
			buyBtn.TextSize = textSz
			buyBtn.TextColor3 = Color3.fromRGB(8, 22, 12)
			buyBtn.ZIndex = 49
			buyBtn.Parent = card
			addCorner(buyBtn, if compact then 5 else 7)

			buyBtn.MouseButton1Click:Connect(function()
				Remotes.Get("AvatarCatalogAction"):FireServer({
					action = "Buy",
					id = item.id,
					itemType = item.itemType,
				})
			end)
		end
	end

	local function fetchCatalog(reset: boolean)
		local cat = CATEGORIES[activeCatIdx]
		refreshCategoryStyles()
		if cat.isWearing then
			currentPages = nil
			loadMoreBtn.Visible = false
			currentItems = wornList
			renderItems(currentItems)
			return
		end

		if isLoading and not reset then
			return
		end
		fetchGen += 1
		local myGen = fetchGen
		isLoading = true
		if reset then
			currentPages = nil
			currentItems = {}
			clearGrid()
			statusLbl.Text = "Loading Roblox Catalog..."
			statusLbl.Visible = true
			loadMoreBtn.Visible = false
			gridScroll.CanvasPosition = Vector2.new(0, 0)
		else
			loadMoreBtn.Text = "Loading..."
		end

		task.spawn(function()
			local ok, result = pcall(function()
				if reset or not currentPages then
					local params = CatalogSearchParams.new()
					local kw = string.gsub(searchBox.Text, "^%s*(.-)%s*$", "%1")
					if kw ~= "" then
						params.SearchKeyword = kw
					end
					params.SortType = SORT_MODES[activeSortIdx].enumVal
					params.Limit = 30
					if cat.isBundle then
						params.BundleTypes = cat.bundleTypes or { Enum.BundleType.BodyParts, Enum.BundleType.DynamicHead }
					elseif cat.assetTypes then
						params.AssetTypes = cat.assetTypes
					end
					return AvatarEditorService:SearchCatalog(params)
				else
					currentPages:AdvanceToNextPageAsync()
					return currentPages
				end
			end)

			if myGen ~= fetchGen then
				return
			end
			isLoading = false
			loadMoreBtn.Text = "Load More Items"

			if not ok or not result then
				if reset then
					statusLbl.Text = "Could not load catalog right now. Please try again."
					statusLbl.Visible = true
				end
				loadMoreBtn.Visible = false
				return
			end

			currentPages = result :: CatalogPages
			local pageOk, pageData = pcall(function()
				return (currentPages :: CatalogPages):GetCurrentPage()
			end)
			if pageOk and type(pageData) == "table" then
				local parsed = parseCatalogPage(pageData, cat.isBundle == true)
				for _, it in ipairs(parsed) do
					table.insert(currentItems, it)
				end
			end

			hasLoadedOnce = true
			renderItems(currentItems)
			loadMoreBtn.Visible = (currentPages ~= nil and not (currentPages :: CatalogPages).IsFinished)
		end)
	end

	for idx, cat in ipairs(CATEGORIES) do
		local cBtn = Instance.new("TextButton")
		cBtn.Name = "Cat_" .. cat.id
		cBtn.LayoutOrder = idx
		cBtn.Size = UDim2.fromOffset(82, 28)
		cBtn.AutomaticSize = Enum.AutomaticSize.X
		cBtn.BackgroundColor3 = if idx == activeCatIdx then C.Accent else C.Card
		cBtn.Text = cat.label
		cBtn.Font = Enum.Font.GothamBold
		cBtn.TextSize = 11
		cBtn.TextColor3 = if idx == activeCatIdx then Color3.fromRGB(10, 16, 28) else C.TextMain
		cBtn.ZIndex = 48
		cBtn.Parent = catScroll
		addCorner(cBtn, 7)
		local p = Instance.new("UIPadding")
		p.PaddingLeft = UDim.new(0, 10)
		p.PaddingRight = UDim.new(0, 10)
		p.Parent = cBtn

		cBtn.MouseButton1Click:Connect(function()
			activeCatIdx = idx
			fetchCatalog(true)
		end)
		table.insert(catButtons, cBtn)
	end

	searchBtn.MouseButton1Click:Connect(function()
		if CATEGORIES[activeCatIdx].isWearing then
			activeCatIdx = 1
		end
		fetchCatalog(true)
	end)

	searchBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			if CATEGORIES[activeCatIdx].isWearing then
				activeCatIdx = 1
			end
			fetchCatalog(true)
		end
	end)

	sortBtn.MouseButton1Click:Connect(function()
		activeSortIdx = (activeSortIdx % #SORT_MODES) + 1
		sortBtn.Text = SORT_MODES[activeSortIdx].label
		if not CATEGORIES[activeCatIdx].isWearing then
			fetchCatalog(true)
		end
	end)

	loadMoreBtn.MouseButton1Click:Connect(function()
		fetchCatalog(false)
	end)

	resetBtn.MouseButton1Click:Connect(function()
		Remotes.Get("AvatarCatalogAction"):FireServer({ action = "Reset" })
	end)

	-- Sync worn list + refresh 3D character preview after server applies HumanoidDescription
	Remotes.Get("AvatarCatalogAction").OnClientEvent:Connect(function(data: any)
		if type(data) == "table" and data.kind == "WornSync" and type(data.worn) == "table" then
			wornList = {}
			wornMap = {}
			for _, entry in ipairs(data.worn) do
				local id = math.floor(tonumber(entry.id) or 0)
				if id > 0 then
					local itemType = if tostring(entry.itemType) == "Bundle" then "Bundle" else "Asset"
					wornMap[itemKey(itemType, id)] = true
					table.insert(wornList, {
						id = id,
						itemType = itemType,
						name = tostring(entry.name or "Item"),
						creatorName = "",
						price = math.max(0, math.floor(tonumber(entry.price) or 0)),
						assetTypeId = math.floor(tonumber(entry.assetTypeId) or 0),
					})
				end
			end
			currentOutfitList = {}
			if type(data.currentOutfit) == "table" then
				for _, entry in ipairs(data.currentOutfit) do
					local id = math.floor(tonumber(entry.id) or 0)
					if id > 0 then
						local itemType = if tostring(entry.itemType) == "Bundle" then "Bundle" else "Asset"
						table.insert(currentOutfitList, {
							id = id,
							itemType = itemType,
							name = tostring(entry.name or "Item"),
							creatorName = "",
							price = math.max(0, math.floor(tonumber(entry.price) or 0)),
							assetTypeId = math.floor(tonumber(entry.assetTypeId) or 0),
						})
					end
				end
			end
			refreshCategoryStyles()
			renderWearingTray()
			if catalogGui.Enabled then
				if CATEGORIES[activeCatIdx].isWearing then
					currentItems = wornList
				end
				renderItems(currentItems)
				-- Refresh 3D preview right after server replication, plus a follow-up pass for slower UGC meshes/textures
				task.delay(0.18, function()
					if catalogGui.Enabled then
						rebuildCharacterPreview()
					end
				end)
				task.delay(0.65, function()
					if catalogGui.Enabled then
						rebuildCharacterPreview()
					end
				end)
			end
		end
	end)

	local function updateGridAreaBounds()
		local topY = if isCompactMobile then 56 else 74
		local bottomReserve = if loadMoreBtn.Visible then (if isCompactMobile then 26 else 36) else 0
		gridScroll.Position = UDim2.fromOffset(0, topY)
		gridScroll.Size = UDim2.new(1, 0, 1, -(topY + bottomReserve))
		statusLbl.Position = gridScroll.Position
		statusLbl.Size = gridScroll.Size
	end

	local function syncPanelLayout()
		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local isPortrait = vp.X < 620
		local isCompact = UserInputService.TouchEnabled or vp.Y < 540 or vp.X < 860
		local wasCompact = isCompactMobile
		isCompactMobile = isCompact

		if isCompact then
			panel.Position = UDim2.new(0.5, 0, 0.5, 0)
			header.Size = UDim2.new(1, 0, 0, 34)
			titleLbl.Position = UDim2.fromOffset(12, 5)
			titleLbl.Size = UDim2.new(1, -60, 0, 24)
			titleLbl.TextSize = 15
			subLbl.Visible = false
			closeBtn.Position = UDim2.new(1, -6, 0.5, 0)
			closeBtn.Size = UDim2.fromOffset(26, 26)
			closeBtn.TextSize = 13

			wornTrayBar.Position = UDim2.new(0, 8, 1, -4)
			wornTrayBar.Size = UDim2.new(1, -16, 0, 36)
			wornTrayLbl.Position = UDim2.fromOffset(8, 0)
			wornTrayLbl.Size = UDim2.new(0, 62, 1, 0)
			wornTrayLbl.Text = "WEARING"
			wornTrayLbl.TextSize = 9
			wornTrayScroll.Position = UDim2.fromOffset(72, 2)
			wornTrayScroll.Size = UDim2.new(1, -78, 1, -4)

			body.Position = UDim2.fromOffset(8, 38)
			body.Size = UDim2.new(1, -16, 1, -82)

			previewNameLbl.Position = UDim2.fromOffset(6, 4)
			previewNameLbl.Size = UDim2.new(1, -12, 0, 16)
			previewNameLbl.TextSize = 12
			viewport.Position = UDim2.fromOffset(2, 20)
			viewport.Size = UDim2.new(1, -4, 1, -60)
			dragHint.Visible = false
			wearingCountLbl.Position = UDim2.new(0.5, 0, 1, -28)
			wearingCountLbl.Size = UDim2.new(1, -10, 0, 13)
			wearingCountLbl.TextSize = 9
			resetBtn.Position = UDim2.new(0.5, 0, 1, -4)
			resetBtn.Size = UDim2.new(1, -12, 0, 22)
			resetBtn.TextSize = 10

			searchRow.Size = UDim2.new(1, 0, 0, 26)
			searchBox.Size = UDim2.new(1, -154, 1, 0)
			searchBox.TextSize = 11
			searchBtn.Position = UDim2.new(1, -92, 0, 0)
			searchBtn.Size = UDim2.fromOffset(58, 26)
			searchBtn.TextSize = 11
			sortBtn.Size = UDim2.fromOffset(88, 26)
			sortBtn.TextSize = 9

			catScroll.Position = UDim2.fromOffset(0, 30)
			catScroll.Size = UDim2.new(1, 0, 0, 22)
			for _, btn in ipairs(catButtons) do
				btn.Size = UDim2.fromOffset(62, 21)
				btn.TextSize = 10
			end

			gridPad.PaddingTop = UDim.new(0, 5)
			gridPad.PaddingBottom = UDim.new(0, 6)
			gridPad.PaddingLeft = UDim.new(0, 5)
			gridPad.PaddingRight = UDim.new(0, 5)

			loadMoreBtn.Size = UDim2.fromOffset(118, 22)
			loadMoreBtn.TextSize = 10
		else
			panel.Position = UDim2.new(0.5, 0, 0.5, 18)
			header.Size = UDim2.new(1, 0, 0, 48)
			titleLbl.Position = UDim2.fromOffset(16, 4)
			titleLbl.Size = UDim2.new(1, -180, 0, 24)
			titleLbl.TextSize = 20
			subLbl.Visible = true
			closeBtn.Position = UDim2.new(1, -10, 0.5, 0)
			closeBtn.Size = UDim2.fromOffset(32, 32)
			closeBtn.TextSize = 15

			wornTrayBar.Position = UDim2.new(0, 12, 1, -8)
			wornTrayBar.Size = UDim2.new(1, -24, 0, 56)
			wornTrayLbl.Position = UDim2.fromOffset(10, 0)
			wornTrayLbl.Size = UDim2.new(0, 118, 1, 0)
			wornTrayLbl.Text = "WEARING\n(Click X to remove)"
			wornTrayLbl.TextSize = 10
			wornTrayScroll.Position = UDim2.fromOffset(130, 4)
			wornTrayScroll.Size = UDim2.new(1, -138, 1, -8)

			body.Position = UDim2.fromOffset(12, 54)
			body.Size = UDim2.new(1, -24, 1, -124)

			previewNameLbl.Position = UDim2.fromOffset(10, 8)
			previewNameLbl.Size = UDim2.new(1, -20, 0, 20)
			previewNameLbl.TextSize = 15
			viewport.Position = UDim2.fromOffset(4, 28)
			viewport.Size = UDim2.new(1, -8, 1, -104)
			dragHint.Visible = true
			wearingCountLbl.Position = UDim2.new(0.5, 0, 1, -40)
			wearingCountLbl.Size = UDim2.new(1, -16, 0, 16)
			wearingCountLbl.TextSize = 11
			resetBtn.Position = UDim2.new(0.5, 0, 1, -8)
			resetBtn.Size = UDim2.new(1, -20, 0, 28)
			resetBtn.TextSize = 12

			searchRow.Size = UDim2.new(1, 0, 0, 32)
			searchBox.Size = UDim2.new(1, -204, 1, 0)
			searchBox.TextSize = 12
			searchBtn.Position = UDim2.new(1, -120, 0, 0)
			searchBtn.Size = UDim2.fromOffset(78, 32)
			searchBtn.TextSize = 12
			sortBtn.Size = UDim2.fromOffset(114, 32)
			sortBtn.TextSize = 10

			catScroll.Position = UDim2.fromOffset(0, 38)
			catScroll.Size = UDim2.new(1, 0, 0, 30)
			for _, btn in ipairs(catButtons) do
				btn.Size = UDim2.fromOffset(82, 28)
				btn.TextSize = 11
			end

			gridPad.PaddingTop = UDim.new(0, 8)
			gridPad.PaddingBottom = UDim.new(0, 10)
			gridPad.PaddingLeft = UDim.new(0, 8)
			gridPad.PaddingRight = UDim.new(0, 8)

			loadMoreBtn.Size = UDim2.fromOffset(146, 30)
			loadMoreBtn.TextSize = 11
		end

		if isPortrait then
			panel.Size = UDim2.new(0.96, 0, 0.92, 0)
			previewCol.Position = UDim2.fromOffset(0, 0)
			previewCol.Size = UDim2.new(1, 0, 0.27, -4)
			browserCol.AnchorPoint = Vector2.new(0, 1)
			browserCol.Position = UDim2.new(0, 0, 1, 0)
			browserCol.Size = UDim2.new(1, 0, 0.73, -4)
			gridLayout.CellSize = UDim2.fromOffset(100, 106)
			gridLayout.CellPadding = UDim2.fromOffset(5, 5)
		elseif isCompact then
			panel.Size = UDim2.new(0.96, 0, 0.94, 0)
			previewCol.Position = UDim2.fromOffset(0, 0)
			previewCol.Size = UDim2.new(0.25, -4, 1, 0)
			browserCol.AnchorPoint = Vector2.new(1, 0)
			browserCol.Position = UDim2.new(1, 0, 0, 0)
			browserCol.Size = UDim2.new(0.75, -4, 1, 0)
			gridLayout.CellSize = UDim2.fromOffset(94, 102)
			gridLayout.CellPadding = UDim2.fromOffset(5, 5)
		else
			panel.Size = UDim2.new(0.86, 0, 0.84, 0)
			previewCol.Position = UDim2.fromOffset(0, 0)
			previewCol.Size = UDim2.new(0.31, -6, 1, 0)
			browserCol.AnchorPoint = Vector2.new(1, 0)
			browserCol.Position = UDim2.new(1, 0, 0, 0)
			browserCol.Size = UDim2.new(0.69, -6, 1, 0)
			gridLayout.CellSize = UDim2.fromOffset(132, 192)
			gridLayout.CellPadding = UDim2.fromOffset(8, 8)
		end

		updateGridAreaBounds()
		if wasCompact ~= isCompactMobile and catalogGui.Enabled then
			renderWearingTray()
			renderItems(currentItems)
		end
	end
	loadMoreBtn:GetPropertyChangedSignal("Visible"):Connect(updateGridAreaBounds)
	syncPanelLayout()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(syncPanelLayout)
	end

	local function closeModal()
		if not catalogGui.Enabled then
			return
		end
		catalogGui.Enabled = false
		if onOpenChanged then
			onOpenChanged(false)
		end
	end

	local function openModal()
		syncPanelLayout()
		if onOpenChanged then
			onOpenChanged(true)
		end
		catalogGui.Enabled = true
		rebuildCharacterPreview()
		Remotes.Get("AvatarCatalogAction"):FireServer({ action = "SyncWorn" })
		if not hasLoadedOnce then
			fetchCatalog(true)
		else
			refreshCategoryStyles()
			renderItems(currentItems)
		end
	end

	closeBtn.MouseButton1Click:Connect(closeModal)

	return {
		Open = openModal,
		Close = closeModal,
		Toggle = function()
			if catalogGui.Enabled then
				closeModal()
			else
				openModal()
			end
		end,
		IsOpen = function()
			return catalogGui.Enabled
		end,
	}
end

return AvatarCatalogModal
