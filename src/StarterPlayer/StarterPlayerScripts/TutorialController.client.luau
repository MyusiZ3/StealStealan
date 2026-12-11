--!strict
-- TutorialController.client.luau
-- Anti-slop 6-step New Player Onboarding HUD & 3D Ranger Trail Guide for Wild Rescue.
-- Design Read: Tactile stud-voxel ranger HUD (ENERGY 3 / RHYTHM 2 / MOTION 2).
--   - Box-free floating FredokaOne typography with thick #0C0E16 strokes (no dark frosted cards, no emojis)
--   - Real uploaded game asset icons (LassoConfig / RewardConfig)
--   - Smooth ground trail Beam + sculpted 3D Voxel Double Chevron pointing to real live targets
--   - Respects Setting_reducedMotion, Setting_disableVFX, and hides cleanly during cinematics

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TutorialConfig = require(ReplicatedStorage.Config.TutorialConfig)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local PAL = TutorialConfig.PALETTE

local profile: any = nil
local locallyDismissed = false
local completionFired = false
local activeStepIndex = 0
local lastCompletedStep = 0
local flashUntil = 0
local testModeStep = 1
local prevTowedCount = 0

-- ============================================================================
-- 1. 2D BOX-FREE FLOATING HEADER HUD
-- ============================================================================
local oldGui = playerGui:FindFirstChild("TutorialGuideGui")
if oldGui then
	oldGui:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "TutorialGuideGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 18
gui.Enabled = false
gui.Parent = playerGui

local uiScale = Instance.new("UIScale")
uiScale.Name = "ResponsiveScale"
uiScale.Scale = 1
uiScale.Parent = gui

local function updateResponsiveScale()
	local cam = Workspace.CurrentCamera
	local vp = gui.AbsoluteSize
	if vp.X < 100 or vp.Y < 100 then
		vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	end
	if vp.X < 100 or vp.Y < 100 then
		vp = Vector2.new(1280, 720)
	end
	uiScale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.62, 1.05)
end
updateResponsiveScale()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateResponsiveScale)

-- Box-free floating container (BackgroundTransparency = 1)
local stack = Instance.new("Frame")
stack.Name = "FloatingObjectiveStack"
stack.AnchorPoint = Vector2.new(0.5, 0)
stack.Position = UDim2.new(0.5, 0, 0, 56)
stack.Size = UDim2.fromOffset(660, 108)
stack.BackgroundTransparency = 1
stack.Active = false
stack.Parent = gui

local stackLayout = Instance.new("UIListLayout")
stackLayout.FillDirection = Enum.FillDirection.Vertical
stackLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
stackLayout.VerticalAlignment = Enum.VerticalAlignment.Top
stackLayout.SortOrder = Enum.SortOrder.LayoutOrder
stackLayout.Padding = UDim.new(0, 3)
stackLayout.Parent = stack

-- Row 1: Functional Step Chip (radius 6px) + Dismiss Button (radius 10px, >=44px touch target)
local metaRow = Instance.new("Frame")
metaRow.Name = "MetaRow"
metaRow.LayoutOrder = 1
metaRow.Size = UDim2.new(1, 0, 0, 32)
metaRow.BackgroundTransparency = 1
metaRow.Parent = stack

local metaLayout = Instance.new("UIListLayout")
metaLayout.FillDirection = Enum.FillDirection.Horizontal
metaLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
metaLayout.VerticalAlignment = Enum.VerticalAlignment.Center
metaLayout.Padding = UDim.new(0, 8)
metaLayout.Parent = metaRow

local stepChip = Instance.new("TextLabel")
stepChip.Name = "StepChip"
stepChip.LayoutOrder = 1
stepChip.Size = UDim2.fromOffset(82, 24)
stepChip.BackgroundColor3 = PAL.chipBg
stepChip.Text = "Step 1/6"
stepChip.TextColor3 = PAL.accentGold
stepChip.Font = Enum.Font.GothamBold
stepChip.TextSize = 12
stepChip.Parent = metaRow
Instance.new("UICorner", stepChip).CornerRadius = UDim.new(0, 6)
local chipStroke = Instance.new("UIStroke")
chipStroke.Thickness = 2
chipStroke.Color = PAL.strokeDark
chipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
chipStroke.Parent = stepChip

-- Touch-friendly wrapper (44px tall hit target on mobile while keeping clean 28px visual button)
local dismissHit = Instance.new("TextButton")
dismissHit.Name = "DismissTutorialButton"
dismissHit.LayoutOrder = 2
dismissHit.Size = UDim2.fromOffset(128, 44)
dismissHit.BackgroundTransparency = 1
dismissHit.Text = ""
dismissHit.AutoButtonColor = false
dismissHit.Selectable = true
dismissHit.Parent = metaRow

local dismissVis = Instance.new("Frame")
dismissVis.Name = "Visual"
dismissVis.AnchorPoint = Vector2.new(0.5, 0.5)
dismissVis.Position = UDim2.fromScale(0.5, 0.5)
dismissVis.Size = UDim2.fromOffset(122, 26)
dismissVis.BackgroundColor3 = Color3.fromRGB(52, 62, 88)
dismissVis.Parent = dismissHit
Instance.new("UICorner", dismissVis).CornerRadius = UDim.new(0, 10)
local dismissBorder = Instance.new("UIStroke")
dismissBorder.Thickness = 2.2
dismissBorder.Color = PAL.strokeDark
dismissBorder.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
dismissBorder.Parent = dismissVis

local dismissLbl = Instance.new("TextLabel")
dismissLbl.Size = UDim2.fromScale(1, 1)
dismissLbl.BackgroundTransparency = 1
dismissLbl.Text = "Skip Tutorial"
dismissLbl.TextColor3 = PAL.textMain
dismissLbl.Font = Enum.Font.FredokaOne
dismissLbl.TextSize = 13
dismissLbl.Parent = dismissVis

dismissHit.MouseEnter:Connect(function()
	dismissVis.BackgroundColor3 = PAL.btnHover
end)
dismissHit.MouseLeave:Connect(function()
	dismissVis.BackgroundColor3 = PAL.btnBg
end)
dismissHit.SelectionGained:Connect(function()
	dismissBorder.Color = PAL.accentGold
end)
dismissHit.SelectionLost:Connect(function()
	dismissBorder.Color = PAL.strokeDark
end)

-- Row 2: Focal Point (Real Uploaded Game Icon 36x36 + Floating FredokaOne Title)
local titleRow = Instance.new("Frame")
titleRow.Name = "TitleRow"
titleRow.LayoutOrder = 2
titleRow.Size = UDim2.new(1, 0, 0, 38)
titleRow.BackgroundTransparency = 1
titleRow.Parent = stack

local titleRowScale = Instance.new("UIScale")
titleRowScale.Scale = 1
titleRowScale.Parent = titleRow

local titleLayout = Instance.new("UIListLayout")
titleLayout.FillDirection = Enum.FillDirection.Horizontal
titleLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
titleLayout.VerticalAlignment = Enum.VerticalAlignment.Center
titleLayout.Padding = UDim.new(0, 8)
titleLayout.Parent = titleRow

local iconImg = Instance.new("ImageLabel")
iconImg.Name = "StepIcon"
iconImg.LayoutOrder = 1
iconImg.Size = UDim2.fromOffset(36, 36)
iconImg.BackgroundTransparency = 1
iconImg.ScaleType = Enum.ScaleType.Fit
iconImg.Image = ""
iconImg.Parent = titleRow

local titleLbl = Instance.new("TextLabel")
titleLbl.Name = "ObjectiveTitle"
titleLbl.LayoutOrder = 2
titleLbl.AutomaticSize = Enum.AutomaticSize.X
titleLbl.Size = UDim2.fromOffset(0, 36)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = ""
titleLbl.TextColor3 = PAL.textMain
titleLbl.Font = Enum.Font.FredokaOne
titleLbl.TextSize = 24
titleLbl.Parent = titleRow

local titleGrad = Instance.new("UIGradient")
titleGrad.Rotation = 90
titleGrad.Color = ColorSequence.new(PAL.titleGradTop, PAL.titleGradBot)
titleGrad.Parent = titleLbl

local titleStroke = Instance.new("UIStroke")
titleStroke.Thickness = 2.6
titleStroke.Color = PAL.strokeDark
titleStroke.Parent = titleLbl

-- Row 3: 1-line Contextual Sub-instruction
local subLbl = Instance.new("TextLabel")
subLbl.Name = "ObjectiveSubtitle"
subLbl.LayoutOrder = 3
subLbl.Size = UDim2.new(1, -24, 0, 22)
subLbl.BackgroundTransparency = 1
subLbl.Text = ""
subLbl.TextColor3 = PAL.textSub
subLbl.Font = Enum.Font.GothamBold
subLbl.TextSize = 14
subLbl.TextWrapped = true
subLbl.Parent = stack

local subStroke = Instance.new("UIStroke")
subStroke.Thickness = 1.8
subStroke.Color = PAL.strokeDark
subStroke.Parent = subLbl

-- ============================================================================
-- 2. ANIMATED 3D MARCHING CHEVRON ARROWS & HIGH-VISIBILITY DESTINATION BEACON
-- ============================================================================
local oldFolder = Workspace:FindFirstChild("ClientTutorialGuide3D")
if oldFolder then
	oldFolder:Destroy()
end

local guideFolder = Instance.new("Folder")
guideFolder.Name = "ClientTutorialGuide3D"
guideFolder.Parent = Workspace

local function makeGuidePart(name: string, size: Vector3, col: Color3, mat: Enum.Material, transp: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = col
	p.Material = mat
	p.Transparency = transp or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = guideFolder
	return p
end

local PARK_CF = CFrame.new(0, -500, 0)

-- A. Marching 3D Ground Chevron Arrows from Player -> Destination (replaces faint trail beam)
type PathArrow = {
	frameL: Part,
	frameR: Part,
	coreL: Part,
	coreR: Part,
}
local PATH_ARROW_COUNT = 8
local pathArrows: { PathArrow } = {}
local PATH_ARM_OFF_L = CFrame.new(-0.62, 0, 0) * CFrame.Angles(0, math.rad(-42), 0)
local PATH_ARM_OFF_R = CFrame.new(0.62, 0, 0) * CFrame.Angles(0, math.rad(42), 0)

for i = 1, PATH_ARROW_COUNT do
	local fl = makeGuidePart("PathArrowFrameL_" .. i, Vector3.new(0.44, 0.22, 1.98), PAL.chevronFrame, Enum.Material.SmoothPlastic, 0)
	local fr = makeGuidePart("PathArrowFrameR_" .. i, Vector3.new(0.44, 0.22, 1.98), PAL.chevronFrame, Enum.Material.SmoothPlastic, 0)
	local cl = makeGuidePart("PathArrowCoreL_" .. i, Vector3.new(0.30, 0.28, 1.80), PAL.arrowCore, Enum.Material.Neon, 0)
	local cr = makeGuidePart("PathArrowCoreR_" .. i, Vector3.new(0.30, 0.28, 1.80), PAL.arrowCore, Enum.Material.Neon, 0)
	fl.CFrame = PARK_CF
	fr.CFrame = PARK_CF
	cl.CFrame = PARK_CF
	cr.CFrame = PARK_CF
	table.insert(pathArrows, { frameL = fl, frameR = fr, coreL = cl, coreR = cr })
end

-- B. Large High-Visibility Sculpted 3D Downward Double-Chevron Arrow above the Target
type ChevronPiece = { part: Part, offset: CFrame }
local chevronPieces: { ChevronPiece } = {}

local function addChevronArm(yOff: number, scale: number)
	local armLen = 3.0 * scale
	local coreW = 0.62 * scale
	local frameW = 0.88 * scale
	for _, side in ipairs({ -1, 1 }) do
		-- Negative side tilt points the chevron tip cleanly DOWNWARD (V shape) at the target object
		local ang = -side * math.rad(38)
		local xOff = side * 1.02 * scale
		local baseCF = CFrame.new(xOff, yOff, 0) * CFrame.Angles(0, 0, ang)
		local framePart = makeGuidePart("ChevronFrame", Vector3.new(frameW, armLen + 0.18, frameW * 0.85), PAL.chevronFrame, Enum.Material.SmoothPlastic, 0)
		framePart.CFrame = PARK_CF
		table.insert(chevronPieces, { part = framePart, offset = baseCF })
		local corePart = makeGuidePart("ChevronCore", Vector3.new(coreW, armLen, frameW * 0.98), PAL.arrowCore, Enum.Material.Neon, 0)
		corePart.CFrame = PARK_CF
		table.insert(chevronPieces, { part = corePart, offset = baseCF })
	end
end

addChevronArm(0.0, 1.0)
addChevronArm(2.05, 0.78)

-- Always-visible distance marker above destination arrow so players can spot it even behind fences/trees
local markerAnchor = makeGuidePart("DestinationMarkerAnchor", Vector3.one * 0.2, PAL.accentGold, Enum.Material.SmoothPlastic, 1)
markerAnchor.CFrame = PARK_CF
local distBb = Instance.new("BillboardGui")
distBb.Name = "TutorialDistanceMarker"
distBb.Size = UDim2.fromOffset(120, 44)
distBb.StudsOffset = Vector3.new(0, 3.6, 0)
distBb.AlwaysOnTop = true
distBb.MaxDistance = 500
distBb.Enabled = false
distBb.Parent = markerAnchor

local distLbl = Instance.new("TextLabel")
distLbl.Size = UDim2.fromScale(1, 1)
distLbl.BackgroundTransparency = 1
distLbl.Text = ""
distLbl.TextColor3 = PAL.arrowCore
distLbl.Font = Enum.Font.FredokaOne
distLbl.TextSize = 20
distLbl.Parent = distBb
local distStroke = Instance.new("UIStroke")
distStroke.Thickness = 2.4
distStroke.Color = PAL.strokeDark
distStroke.Parent = distLbl

local chevronVisible = false

local function set3DGuideVisible(vis: boolean)
	if not vis then
		distBb.Enabled = false
		if chevronVisible then
			chevronVisible = false
			markerAnchor.CFrame = PARK_CF
			for _, piece in ipairs(chevronPieces) do
				piece.part.CFrame = PARK_CF
			end
			for _, pa in ipairs(pathArrows) do
				pa.frameL.CFrame = PARK_CF
				pa.frameR.CFrame = PARK_CF
				pa.coreL.CFrame = PARK_CF
				pa.coreR.CFrame = PARK_CF
			end
		end
	end
end

local function cleanupTutorialCompletely()
	gui.Enabled = false
	set3DGuideVisible(false)
	if guideFolder.Parent then
		guideFolder:Destroy()
	end
end

dismissHit.MouseButton1Click:Connect(function()
	locallyDismissed = true
	cleanupTutorialCompletely()
	Remotes.Get("DismissTutorial"):FireServer()
end)

-- Optional test-only "Lanjut >" button while FORCE_TEST_MODE = true so old players can preview all 6 steps easily
if TutorialConfig.FORCE_TEST_MODE then
	local nextHit = Instance.new("TextButton")
	nextHit.Name = "TestNextStepButton"
	nextHit.LayoutOrder = 3
	nextHit.Size = UDim2.fromOffset(86, 44)
	nextHit.BackgroundTransparency = 1
	nextHit.Text = ""
	nextHit.AutoButtonColor = false
	nextHit.Parent = metaRow

	local nextVis = Instance.new("Frame")
	nextVis.AnchorPoint = Vector2.new(0.5, 0.5)
	nextVis.Position = UDim2.fromScale(0.5, 0.5)
	nextVis.Size = UDim2.fromOffset(82, 24)
	nextVis.BackgroundColor3 = PAL.chipBg
	nextVis.Parent = nextHit
	Instance.new("UICorner", nextVis).CornerRadius = UDim.new(0, 10)
	local nBorder = Instance.new("UIStroke")
	nBorder.Thickness = 2
	nBorder.Color = PAL.strokeDark
	nBorder.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	nBorder.Parent = nextVis

	local nLbl = Instance.new("TextLabel")
	nLbl.Size = UDim2.fromScale(1, 1)
	nLbl.BackgroundTransparency = 1
	nLbl.Text = "Next Step"
	nLbl.TextColor3 = PAL.accentGold
	nLbl.Font = Enum.Font.GothamBold
	nLbl.TextSize = 11
	nLbl.Parent = nextVis

	nextHit.MouseButton1Click:Connect(function()
		testModeStep += 1
		if testModeStep > TutorialConfig.TOTAL_STEPS then
			testModeStep = 1
		end
	end)

	Remotes.Get("CrateDelivered").OnClientEvent:Connect(function()
		if testModeStep == 2 then
			testModeStep = 3
		end
	end)
	Remotes.Get("CrateHatchReveal").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and tonumber(payload.openerUserId) == localPlayer.UserId and testModeStep == 3 then
			testModeStep = 4
		end
	end)
	Remotes.Get("PlayWorldVFX").OnClientEvent:Connect(function(vfxType)
		if vfxType == "CashPileSuction" and testModeStep == 4 then
			testModeStep = 5
		end
	end)
end

-- ============================================================================
-- 3. REAL-TIME STEP EVALUATION & LIVE 3D TARGET RESOLUTION
-- ============================================================================
local function countDict(tbl: any): number
	if type(tbl) ~= "table" then
		return 0
	end
	local n = 0
	for _ in pairs(tbl) do
		n += 1
	end
	return n
end

local function hasUpgradedLasso(prof: any): boolean
	if type(prof) ~= "table" or type(prof.ownedLassos) ~= "table" then
		return false
	end
	for id, owned in pairs(prof.ownedLassos) do
		if owned == true and id ~= "RopeLasso" then
			return true
		end
	end
	return false
end

local function isCinematicOrModalBlocking(): boolean
	if playerGui:FindFirstChild("HatchCinematicGui")
		or playerGui:FindFirstChild("CrateHatchCinematicGui")
		or playerGui:FindFirstChild("NexusCinematicControl")
	then
		return true
	end
	local cam = Workspace.CurrentCamera
	if cam and cam.CameraType == Enum.CameraType.Scriptable then
		return true
	end
	return false
end

local function getMyPlotModel(): Model?
	local plotIdx = tonumber(localPlayer:GetAttribute("AssignedPlotIndex"))
		or (if profile then tonumber(profile.assignedPlotIndex) else nil)
	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local plots = if hub then hub:FindFirstChild("Plots") else nil
	if not plots then
		return nil
	end
	if plotIdx then
		local m = plots:FindFirstChild("Plot_" .. tostring(plotIdx))
		if m and m:IsA("Model") then
			return m
		end
	end
	for _, ch in ipairs(plots:GetChildren()) do
		if ch:IsA("Model") and tonumber(ch:GetAttribute("OwnerUserId")) == localPlayer.UserId then
			return ch
		end
	end
	return nil
end

local function findNearestPineCrate(fromPos: Vector3): Vector3?
	local gw = Workspace:FindFirstChild("GameWorld")
	local crates = if gw then gw:FindFirstChild("ActiveCrates") else nil
	if not crates then
		return nil
	end
	local bestOnboard: Vector3? = nil
	local bestOnboardDist = math.huge
	local bestAny: Vector3? = nil
	local bestAnyDist = math.huge

	for _, cr in ipairs(crates:GetChildren()) do
		if cr:IsA("Model") and cr:GetAttribute("BiomeId") == "PineWoods" then
			local pp = cr.PrimaryPart or cr:FindFirstChildWhichIsA("BasePart", true)
			if pp then
				local d = (pp.Position - fromPos).Magnitude
				if cr:GetAttribute("IsOnboarding") == true then
					if d < bestOnboardDist then
						bestOnboardDist = d
						bestOnboard = pp.Position
					end
				elseif d < bestAnyDist then
					bestAnyDist = d
					bestAny = pp.Position
				end
			end
		end
	end
	return bestOnboard or bestAny
end

local function findPlacedCrateInPen(plotModel: Model): Vector3?
	local gw = Workspace:FindFirstChild("GameWorld")
	local placedFolder = if gw then gw:FindFirstChild("PlacedPenCrates") else nil
	if placedFolder then
		for _, ch in ipairs(placedFolder:GetChildren()) do
			if ch:IsA("Model") and tonumber(ch:GetAttribute("OwnerUserId")) == localPlayer.UserId then
				local pp = ch.PrimaryPart or ch:FindFirstChildWhichIsA("BasePart", true)
				if pp then
					return pp.Position
				end
			end
		end
	end
	local paddock = plotModel:FindFirstChild("OpenPaddockFloor")
	return if paddock and paddock:IsA("BasePart") then paddock.Position else nil
end

local function resolveCurrentStepAndTarget(hrpPos: Vector3): (number, string?, Vector3?)
	if not profile or locallyDismissed then
		return 0, nil, nil
	end

	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local gate = if hub then hub:FindFirstChild("SanctuaryExitGate") else nil
	local myPlot = getMyPlotModel()

	if TutorialConfig.FORCE_TEST_MODE then
		local towedNow = tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0
		if testModeStep == 1 and towedNow > prevTowedCount then
			testModeStep = 2
		elseif testModeStep == 2 and towedNow == 0 and prevTowedCount > 0 then
			testModeStep = 1
		end
		prevTowedCount = towedNow

		if testModeStep == 5 and localPlayer:GetAttribute("OnTreadmill") == true then
			testModeStep = 6
		end

		if testModeStep == 1 then
			local cratePos = findNearestPineCrate(hrpPos)
			if cratePos then
				return 1, nil, cratePos
			end
			local gatePos = if gate and gate:FindFirstChildWhichIsA("BasePart", true)
				then (gate:FindFirstChildWhichIsA("BasePart", true) :: BasePart).Position
				else Vector3.new(0, 4, 152)
			return 1, TutorialConfig.STEPS[1].altSubtitle, gatePos
		elseif testModeStep == 2 then
			local pFloor = if myPlot then myPlot:FindFirstChild("OpenPaddockFloor") else nil
			local tPos = if pFloor and pFloor:IsA("BasePart") then pFloor.Position else Vector3.new(0, 4, 130)
			return 2, nil, tPos
		elseif testModeStep == 3 then
			local pos = if myPlot then findPlacedCrateInPen(myPlot) else nil
			return 3, nil, pos or Vector3.new(0, 4, 100)
		elseif testModeStep == 4 then
			local pad = if myPlot then (myPlot:FindFirstChild("CashCollectorPad") or myPlot:FindFirstChild("CashCollectorPad_Visual")) else nil
			local padPos: Vector3? = nil
			if pad and pad:IsA("BasePart") then
				padPos = pad.Position
			elseif pad and pad:IsA("Model") then
				local pp = pad.PrimaryPart or pad:FindFirstChildWhichIsA("BasePart", true)
				if pp then padPos = pp.Position end
			end
			return 4, nil, padPos or Vector3.new(0, 4, 100)
		elseif testModeStep == 5 then
			local tInst = if myPlot then (myPlot:FindFirstChild("TreadmillPad") or myPlot:FindFirstChild("TreadmillUpgradeBoard")) else nil
			local tPos: Vector3? = nil
			if tInst and tInst:IsA("BasePart") then
				tPos = tInst.Position
			elseif tInst and tInst:IsA("Model") then
				local pp = tInst.PrimaryPart or tInst:FindFirstChildWhichIsA("BasePart", true)
				if pp then tPos = pp.Position end
			end
			return 5, nil, tPos or Vector3.new(0, 4, 100)
		else
			local shopZone = if hub then hub:FindFirstChild("LassoShopZone") else nil
			local targetPos = if shopZone and shopZone:IsA("BasePart") then shopZone.Position else Vector3.new(-34, 2, 122)
			return 6, nil, targetPos
		end
	end

	if (profile :: any).tutorialDone == true or (tonumber(profile.rebirths) or 0) > 0 then
		return 0, nil, nil
	end

	local treadLv = math.floor(tonumber(profile.treadmillLevel) or 1)
	local upgradedLasso = hasUpgradedLasso(profile)
	if treadLv >= 2 and upgradedLasso then
		if not completionFired then
			completionFired = true
			Remotes.Get("CompleteTutorial"):FireServer()
		end
		return 0, nil, nil
	end

	local animalCount = countDict(profile.inventoryAnimals)
	local invCrateCount = countDict(profile.crateInventory)
	local pendingCrateCount = countDict(profile.pendingCrates)
	local towedCount = tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0
	local coins = tonumber(profile.coins) or 0
	local claimedCash = (profile :: any).tutorialCashClaimed == true

	-- Step 1 & 2: First rescue loop (before player has any pet or banked crate)
	if animalCount == 0 and invCrateCount == 0 and pendingCrateCount == 0 then
		if towedCount >= 1 then
			local targetPos: Vector3? = nil
			if myPlot then
				local pFloor = myPlot:FindFirstChild("OpenPaddockFloor")
				if pFloor and pFloor:IsA("BasePart") then
					targetPos = pFloor.Position
				end
			end
			if not targetPos and gate then
				local gp = gate:FindFirstChildWhichIsA("BasePart", true)
				if gp then
					targetPos = gp.Position
				end
			end
			return 2, nil, targetPos or Vector3.new(0, 4, 130)
		else
			local cratePos = findNearestPineCrate(hrpPos)
			if cratePos then
				return 1, nil, cratePos
			end
			local gatePos = if gate and gate:FindFirstChildWhichIsA("BasePart", true)
				then (gate:FindFirstChildWhichIsA("BasePart", true) :: BasePart).Position
				else Vector3.new(0, 4, 152)
			return 1, TutorialConfig.STEPS[1].altSubtitle, gatePos
		end
	end

	-- Step 3: Place & hatch first crate in pen
	if animalCount == 0 and (invCrateCount > 0 or pendingCrateCount > 0) then
		local pos: Vector3? = nil
		if myPlot then
			if pendingCrateCount > 0 then
				pos = findPlacedCrateInPen(myPlot)
			else
				local pFloor = myPlot:FindFirstChild("OpenPaddockFloor")
				if pFloor and pFloor:IsA("BasePart") then
					pos = pFloor.Position
				end
			end
		end
		local subOverride = if pendingCrateCount > 0 then TutorialConfig.STEPS[3].altSubtitle else nil
		return 3, subOverride, pos
	end

	-- Step 4: Claim first Cash from Pen
	if not claimedCash and coins < TutorialConfig.TREADMILL_LV2_COST and treadLv < 2 then
		local padPos: Vector3? = nil
		if myPlot then
			local pad = myPlot:FindFirstChild("CashCollectorPad") or myPlot:FindFirstChild("CashCollectorPad_Visual")
			if pad and pad:IsA("BasePart") then
				padPos = pad.Position
			elseif pad and pad:IsA("Model") then
				local pp = pad.PrimaryPart or pad:FindFirstChildWhichIsA("BasePart", true)
				if pp then
					padPos = pp.Position
				end
			end
		end
		local unclaimed = tonumber(profile.unclaimedPenCoins) or 0
		local subOverride = if unclaimed < 1 then TutorialConfig.STEPS[4].altSubtitle else nil
		return 4, subOverride, padPos
	end

	-- Step 5: Train Speed on Treadmill & Upgrade to Lv. 2 ($400)
	if treadLv < 2 then
		local canAfford = coins >= TutorialConfig.TREADMILL_LV2_COST
		local targetPos: Vector3? = nil
		if myPlot then
			local targetName = if canAfford then "TreadmillUpgradeBoard" else "TreadmillPad"
			local inst = myPlot:FindFirstChild(targetName)
			if inst and inst:IsA("BasePart") then
				targetPos = inst.Position
			elseif inst and inst:IsA("Model") then
				local pp = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
				if pp then
					targetPos = pp.Position
				end
			end
		end
		local subOverride = if canAfford
			then TutorialConfig.STEPS[5].altSubtitle
			else string.format("Run on your Treadmill for Speed, collect Cash ($%s / $400), then upgrade Lv. 2.", FormatUtil.Number(coins))
		return 5, subOverride, targetPos
	end

	-- Step 6: Buy Uncommon Vine Lasso ($2,500) at Lasso Shop
	if not upgradedLasso then
		local shopZone = if hub then hub:FindFirstChild("LassoShopZone") else nil
		local targetPos = if shopZone and shopZone:IsA("BasePart") then shopZone.Position else Vector3.new(-34, 2, 122)
		local subOverride = if coins >= TutorialConfig.VINE_LASSO_COST
			then "Enough Cash! Step into the Lasso Shop circle and buy the Uncommon Vine Lasso ($2,500)."
			else string.format("Collect $%s / $2,500 then buy the Uncommon Vine Lasso at the Lasso Shop.", FormatUtil.Number(coins))
		return 6, subOverride, targetPos
	end

	return 0, nil, nil
end

local function applyStepVisual(stepIdx: number, subOverride: string?)
	local def = TutorialConfig.STEPS[stepIdx]
	if not def then
		return
	end
	if stepIdx ~= activeStepIndex then
		if activeStepIndex > 0 and stepIdx > activeStepIndex then
			lastCompletedStep = activeStepIndex
			flashUntil = os.clock() + 0.65
			if localPlayer:GetAttribute("Setting_reducedMotion") ~= true then
				titleRowScale.Scale = 1.08
				TweenService:Create(titleRowScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Scale = 1.0,
				}):Play()
			end
		end
		activeStepIndex = stepIdx
		stepChip.Text = string.format("Step %d/%d", stepIdx, TutorialConfig.TOTAL_STEPS)
		titleLbl.Text = def.title
		iconImg.Image = def.iconAsset
	end
	subLbl.Text = subOverride or def.subtitle
end

Remotes.Get("ProfileSync").OnClientEvent:Connect(function(newProfile)
	if type(newProfile) ~= "table" then
		return
	end
	profile = newProfile
	if not TutorialConfig.FORCE_TEST_MODE and (profile :: any).tutorialDone == true then
		cleanupTutorialCompletely()
	end
end)

-- Single lightweight RenderStepped loop (state evaluation throttled to 5 Hz, 3D chevron smooth)
local evalAccum = 0
local clock = 0
local currentTargetPos: Vector3? = nil

RunService.RenderStepped:Connect(function(dt: number)
	if locallyDismissed or not guideFolder.Parent then
		return
	end
	local safeDt = math.min(dt, 0.1)
	clock += safeDt
	evalAccum += safeDt

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp or not profile then
		gui.Enabled = false
		set3DGuideVisible(false)
		return
	end

	if evalAccum >= 0.2 then
		evalAccum = 0
		local stepIdx, subOverride, targetPos = resolveCurrentStepAndTarget(hrp.Position)
		if stepIdx == 0 then
			gui.Enabled = false
			set3DGuideVisible(false)
			currentTargetPos = nil
			return
		end
		applyStepVisual(stepIdx, subOverride)
		currentTargetPos = targetPos
	end

	if activeStepIndex == 0 or not currentTargetPos then
		gui.Enabled = false
		set3DGuideVisible(false)
		return
	end

	-- Hide cleanly during Hatch or WorldEvent full cinematics
	if isCinematicOrModalBlocking() then
		gui.Enabled = false
		set3DGuideVisible(false)
		return
	end

	gui.Enabled = true

	-- Completion accent flash (Emerald for 0.65s on step advance, then back to Ranger Gold)
	local isFlashing = os.clock() < flashUntil and lastCompletedStep > 0
	stepChip.TextColor3 = if isFlashing then PAL.accentDone else PAL.accentGold
	titleGrad.Color = if isFlashing
		then ColorSequence.new(Color3.new(1, 1, 1), PAL.accentDone)
		else ColorSequence.new(PAL.titleGradTop, PAL.titleGradBot)

	-- Update Animated 3D Marching Arrow Path & High-Visibility Destination Arrow
	local disableVfx = localPlayer:GetAttribute("Setting_disableVFX") == true
	local reducedMotion = localPlayer:GetAttribute("Setting_reducedMotion") == true
	local flatDelta = Vector3.new(currentTargetPos.X - hrp.Position.X, 0, currentTargetPos.Z - hrp.Position.Z)
	local dist = flatDelta.Magnitude

	if disableVfx then
		set3DGuideVisible(false)
		return
	end

	chevronVisible = true

	-- 1. Marching 3D chevron arrows leading along the ground from player toward destination
	local showPath = dist > 7.5
	if showPath then
		local dir = flatDelta.Unit
		local maxSpan = math.min(dist - 4.0, 52.0)
		local startDist = 5.0
		local span = math.max(1.0, maxSpan - startDist)
		local baseY = hrp.Position.Y - 1.95
		local flowOffset = if reducedMotion then 0 else ((clock * 1.15) % 1)

		for idx, pa in ipairs(pathArrows) do
			local frac = ((idx - 1 + flowOffset) / PATH_ARROW_COUNT) % 1
			local along = startDist + frac * span
			if along > dist - 3.5 then
				pa.frameL.CFrame = PARK_CF
				pa.frameR.CFrame = PARK_CF
				pa.coreL.CFrame = PARK_CF
				pa.coreR.CFrame = PARK_CF
			else
				local pt = Vector3.new(hrp.Position.X + dir.X * along, baseY, hrp.Position.Z + dir.Z * along)
				local arrowCF = CFrame.lookAt(pt, pt + dir)
				-- Smoothly fade in near player and fade out near target tip
				local edgeFade = math.min(frac * 5.0, (1 - frac) * 4.0, 1.0)
				local transp = 1 - math.clamp(edgeFade, 0, 1)
				pa.frameL.Transparency = transp
				pa.frameR.Transparency = transp
				pa.coreL.Transparency = transp
				pa.frameL.CFrame = arrowCF * PATH_ARM_OFF_L
				pa.frameR.CFrame = arrowCF * PATH_ARM_OFF_R
				pa.coreL.CFrame = arrowCF * PATH_ARM_OFF_L
				pa.coreR.CFrame = arrowCF * PATH_ARM_OFF_R
			end
		end
	else
		for _, pa in ipairs(pathArrows) do
			pa.frameL.CFrame = PARK_CF
			pa.frameR.CFrame = PARK_CF
			pa.coreL.CFrame = PARK_CF
			pa.coreR.CFrame = PARK_CF
		end
	end

	-- 2. Large overhead downward double-chevron arrow + AlwaysOnTop distance tag
	local bob = if reducedMotion then 0 else math.sin(clock * 4.2) * 0.75
	local yaw = if reducedMotion then 0 else clock * 1.35
	local targetTop = currentTargetPos + Vector3.new(0, 7.6 + bob, 0)
	local chevronCenter = CFrame.new(targetTop) * CFrame.Angles(0, yaw, 0)
	for _, piece in ipairs(chevronPieces) do
		piece.part.CFrame = chevronCenter * piece.offset
	end

	markerAnchor.CFrame = CFrame.new(targetTop)
	distBb.Enabled = true
	distLbl.Text = string.format("%dm", math.max(1, math.floor(dist / 3.5)))
end)
