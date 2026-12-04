--!strict
-- OnboardingArrow.client.luau
-- Once-per-account 3D Guided Tutorial with floating 3D Neon Arrow + Guide Beam + Compact Step Banner:
-- 1. Step on Treadmill -> 2. Pull Crate with Lasso -> 3. Return Crate to Pen -> 4. Place & Hatch Crate ->
-- 5. Claim Cash from Pen -> 6. Upgrade Treadmill -> 7. Visit/Buy Better Lasso at Lasso Shop!
-- Persisted once via profile.tutorialCompleted (CompleteTutorial remote).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local profile: any = nil
local tutorialCompleted = false
local tutorialSkipped = false
local currentStep = 1

-- Baseline counts captured on first ProfileSync so existing accounts can also play through once
local baselineCaptured = false
local baseSpeedStat = 0
local baseTreadLv = 1
local baseAnimalCount = 0
local baseLassoCount = 0
local baseCrateTotal = 0
local sawTowedInStep2 = false
local sawCrateInStep4 = false

local function countMap(tbl: any): number
	if type(tbl) ~= "table" then
		return 0
	end
	local n = 0
	for _ in pairs(tbl) do
		n += 1
	end
	return n
end

local function getTotalCrates(prof: any): number
	return countMap(prof.crateInventory) + countMap(prof.pendingCrates)
end

-- 3D Target Anchor + Floating 3D Arrow Marker
local targetAttachPart = Instance.new("Part")
targetAttachPart.Name = "OnboardingTargetAnchor"
targetAttachPart.Size = Vector3.new(1, 1, 1)
targetAttachPart.Anchored = true
targetAttachPart.CanCollide = false
targetAttachPart.CanQuery = false
targetAttachPart.CanTouch = false
targetAttachPart.Transparency = 1
targetAttachPart.Parent = Workspace

local targetAttach = Instance.new("Attachment")
targetAttach.Parent = targetAttachPart

local arrowModel = Instance.new("Model")
arrowModel.Name = "Onboarding3DArrow"
arrowModel.Parent = Workspace

local function makeArrowPart(name: string, size: Vector3, col: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = col
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = arrowModel
	return p
end

local arrowShaft = makeArrowPart("Shaft", Vector3.new(0.75, 2.2, 0.75), Color3.fromRGB(255, 214, 56))
local arrowHeadL = makeArrowPart("HeadL", Vector3.new(0.75, 1.85, 0.75), Color3.fromRGB(84, 255, 162))
local arrowHeadR = makeArrowPart("HeadR", Vector3.new(0.75, 1.85, 0.75), Color3.fromRGB(84, 255, 162))
local arrowRing = makeArrowPart("Ring", Vector3.new(3.2, 0.22, 3.2), Color3.fromRGB(84, 255, 162))
arrowRing.Shape = Enum.PartType.Cylinder
arrowRing.Transparency = 0.35

local hintGui = Instance.new("BillboardGui")
hintGui.Size = UDim2.fromOffset(230, 50)
hintGui.StudsOffset = Vector3.new(0, 7.2, 0)
hintGui.AlwaysOnTop = true
hintGui.Enabled = false
hintGui.Parent = targetAttachPart

local hintLbl = Instance.new("TextLabel")
hintLbl.Size = UDim2.fromScale(1, 1)
hintLbl.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
hintLbl.BackgroundTransparency = 0.16
hintLbl.Text = ""
hintLbl.TextColor3 = Color3.fromRGB(255, 224, 72)
hintLbl.Font = Enum.Font.FredokaOne
hintLbl.TextScaled = true
hintLbl.Parent = hintGui
Instance.new("UICorner", hintLbl).CornerRadius = UDim.new(0, 9)
local st = Instance.new("UIStroke")
st.Thickness = 2
st.Color = Color3.fromRGB(12, 14, 18)
st.Parent = hintLbl

-- Compact Top-Center Tutorial Step Banner with Skip button
local hudGui = Instance.new("ScreenGui")
hudGui.Name = "TutorialGuideGui"
hudGui.ResetOnSpawn = false
hudGui.IgnoreGuiInset = true
hudGui.DisplayOrder = 12
hudGui.Enabled = false
hudGui.Parent = playerGui

local banner = Instance.new("Frame")
banner.Name = "TutorialBanner"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Size = UDim2.fromOffset(400, 42)
banner.Position = UDim2.new(0.5, 0, 0, 58)
banner.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
banner.BackgroundTransparency = 0.12
banner.Parent = hudGui
Instance.new("UICorner", banner).CornerRadius = UDim.new(0, 10)
local bStroke = Instance.new("UIStroke")
bStroke.Thickness = 2
bStroke.Color = Color3.fromRGB(84, 255, 162)
bStroke.Parent = banner

local bannerLbl = Instance.new("TextLabel")
bannerLbl.Size = UDim2.new(1, -74, 1, -6)
bannerLbl.Position = UDim2.fromOffset(10, 3)
bannerLbl.BackgroundTransparency = 1
bannerLbl.Text = "Tutorial"
bannerLbl.TextColor3 = Color3.fromRGB(255, 232, 108)
bannerLbl.Font = Enum.Font.FredokaOne
bannerLbl.TextSize = 15
bannerLbl.TextXAlignment = Enum.TextXAlignment.Left
bannerLbl.TextTruncate = Enum.TextTruncate.AtEnd
bannerLbl.Parent = banner

local skipBtn = Instance.new("TextButton")
skipBtn.Name = "SkipTutorialBtn"
skipBtn.AnchorPoint = Vector2.new(1, 0.5)
skipBtn.Size = UDim2.fromOffset(56, 26)
skipBtn.Position = UDim2.new(1, -8, 0.5, 0)
skipBtn.BackgroundColor3 = Color3.fromRGB(54, 62, 82)
skipBtn.Text = "Skip"
skipBtn.TextColor3 = Color3.new(1, 1, 1)
skipBtn.Font = Enum.Font.GothamBold
skipBtn.TextSize = 12
skipBtn.Parent = banner
Instance.new("UICorner", skipBtn).CornerRadius = UDim.new(0, 7)

local guideBeam: Beam? = nil
local hbConn: RBXScriptConnection? = nil
local cachedPlot: Model? = nil
local cachedLassoShopPos: Vector3? = nil

local function cleanupGuide()
	if hbConn then
		hbConn:Disconnect()
		hbConn = nil
	end
	if guideBeam then
		guideBeam:Destroy()
		guideBeam = nil
	end
	if arrowModel and arrowModel.Parent then
		arrowModel:Destroy()
	end
	if targetAttachPart and targetAttachPart.Parent then
		targetAttachPart:Destroy()
	end
	hintGui.Enabled = false
	hudGui.Enabled = false
end

local function finishTutorial(showCongrats: boolean)
	if tutorialCompleted then
		return
	end
	tutorialCompleted = true
	pcall(function()
		Remotes.Get("CompleteTutorial"):FireServer()
	end)
	if showCongrats then
		if hbConn then
			hbConn:Disconnect()
			hbConn = nil
		end
		if guideBeam then
			guideBeam:Destroy()
			guideBeam = nil
		end
		if arrowModel and arrowModel.Parent then
			arrowModel:Destroy()
		end
		hintGui.Enabled = false
		bannerLbl.Text = "🎉 Tutorial Complete! Explore Biomes!"
		bStroke.Color = Color3.fromRGB(255, 214, 56)
		skipBtn.Visible = false
		task.delay(3.5, cleanupGuide)
	else
		cleanupGuide()
	end
end

skipBtn.MouseButton1Click:Connect(function()
	tutorialSkipped = true
	finishTutorial(false)
end)

local function findMyPlot(): Model?
	if cachedPlot and cachedPlot.Parent and cachedPlot:GetAttribute("OwnerUserId") == localPlayer.UserId then
		return cachedPlot
	end
	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local plots = if hub then hub:FindFirstChild("Plots") else nil
	if plots then
		for _, p in ipairs(plots:GetChildren()) do
			if p:IsA("Model") and p:GetAttribute("OwnerUserId") == localPlayer.UserId then
				cachedPlot = p
				return p
			end
		end
	end
	return nil
end

local function findLassoShopPos(): Vector3
	if cachedLassoShopPos then
		return cachedLassoShopPos
	end
	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local shop = if hub then hub:FindFirstChild("LassoShop") else nil
	if shop and shop:IsA("Model") then
		local ok, cf = pcall(function()
			return shop:GetBoundingBox()
		end)
		if ok and cf then
			cachedLassoShopPos = cf.Position + Vector3.new(0, 1, 6)
			return cachedLassoShopPos :: Vector3
		end
	end
	return Vector3.new(-33.8, 4.5, 139.6)
end

local function findNearestStarterCrate(fromPos: Vector3): Vector3
	local gw = Workspace:FindFirstChild("GameWorld")
	local activeCrates = if gw then gw:FindFirstChild("ActiveCrates") else nil
	local bestPos: Vector3? = nil
	local bestDist = math.huge
	if activeCrates then
		for _, cr in ipairs(activeCrates:GetChildren()) do
			if cr:IsA("Model") then
				local bId = tostring(cr:GetAttribute("BiomeId") or "")
				if bId == "" or bId == "PineWoods" then
					local anchor = cr.PrimaryPart or cr:FindFirstChildWhichIsA("BasePart")
					if anchor then
						local d = (anchor.Position - fromPos).Magnitude
						if d < bestDist then
							bestDist = d
							bestPos = anchor.Position
						end
					end
				end
			end
		end
	end
	return bestPos or Vector3.new(10, 2.5, 174)
end

local function update3DArrowTransform(targetPos: Vector3, now: number)
	local bobY = math.sin(now * 4.2) * 0.65
	local rotY = (now * 1.8) % (math.pi * 2)
	local centerPos = targetPos + Vector3.new(0, 4.2 + bobY, 0)
	local rotCF = CFrame.new(centerPos) * CFrame.Angles(0, rotY, 0)

	arrowShaft.CFrame = rotCF * CFrame.new(0, 0.9, 0)
	arrowHeadL.CFrame = rotCF * CFrame.new(-0.55, -0.15, 0) * CFrame.Angles(0, 0, math.rad(-40))
	arrowHeadR.CFrame = rotCF * CFrame.new(0.55, -0.15, 0) * CFrame.Angles(0, 0, math.rad(40))
	arrowRing.CFrame = CFrame.new(targetPos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi * 0.5)
end

Remotes.Get("ProfileSync").OnClientEvent:Connect(function(newProf)
	if type(newProf) ~= "table" or tutorialSkipped or tutorialCompleted then
		return
	end
	profile = newProf
	if newProf.tutorialCompleted == true then
		tutorialCompleted = true
		cleanupGuide()
		return
	end
	if not baselineCaptured then
		baselineCaptured = true
		baseSpeedStat = tonumber(newProf.speedStat) or 0
		baseTreadLv = math.floor(tonumber(newProf.treadmillLevel) or 1)
		baseAnimalCount = countMap(newProf.inventoryAnimals)
		baseLassoCount = countMap(newProf.ownedLassos)
		baseCrateTotal = getTotalCrates(newProf)
	end
end)

hbConn = RunService.Heartbeat:Connect(function()
	if tutorialCompleted or tutorialSkipped or not profile then
		return
	end
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end

	local pAttach = root:FindFirstChild("OnboardingPlayerAttach") :: Attachment?
	if not pAttach then
		pAttach = Instance.new("Attachment")
		pAttach.Name = "OnboardingPlayerAttach"
		pAttach.Parent = root
	end

	if not guideBeam or not guideBeam.Parent then
		local b = Instance.new("Beam")
		b.Name = "OnboardingBeam"
		b.Attachment0 = pAttach
		b.Attachment1 = targetAttach
		b.Width0 = 1.15
		b.Width1 = 1.15
		b.TextureSpeed = 2.5
		b.Color = ColorSequence.new(Color3.fromRGB(84, 255, 162), Color3.fromRGB(255, 224, 72))
		b.FaceCamera = true
		b.Parent = root
		guideBeam = b
	end

	local myPlot = findMyPlot()
	local towed = tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0
	local onTreadmill = (localPlayer:GetAttribute("OnTreadmill") == true) or (localPlayer:GetAttribute("ClientOnTreadmill") == true)
	local speedNow = tonumber(profile.speedStat) or 0
	local treadLv = math.floor(tonumber(profile.treadmillLevel) or 1)
	local animalCount = countMap(profile.inventoryAnimals)
	local lassoCount = countMap(profile.ownedLassos)
	local crateTotal = getTotalCrates(profile)
	local coins = tonumber(profile.coins) or 0
	local nextTreadCost = GameConfig.GetTreadmillUpgradeCost(treadLv)

	-- Step transitions (works seamlessly for both brand-new players and existing accounts)
	if currentStep == 1 then
		if onTreadmill or speedNow > baseSpeedStat then
			currentStep = 2
		end
	elseif currentStep == 2 then
		if towed > 0 then
			sawTowedInStep2 = true
			currentStep = 3
		elseif crateTotal > baseCrateTotal then
			currentStep = 4
		end
	elseif currentStep == 3 then
		if towed == 0 and (sawTowedInStep2 or crateTotal > baseCrateTotal) then
			currentStep = 4
		end
	elseif currentStep == 4 then
		if countMap(profile.pendingCrates) > 0 or countMap(profile.crateInventory) > 0 then
			sawCrateInStep4 = true
		end
		if animalCount > baseAnimalCount or (sawCrateInStep4 and countMap(profile.pendingCrates) == 0 and animalCount > 0) then
			currentStep = 5
		end
	elseif currentStep == 5 then
		if myPlot then
			local cashPad = myPlot:FindFirstChild("CashCollectorPad")
			if cashPad and cashPad:IsA("BasePart") and (root.Position - cashPad.Position).Magnitude <= 9.5 then
				currentStep = 6
			end
		end
	elseif currentStep == 6 then
		if treadLv > baseTreadLv then
			currentStep = 7
		elseif nextTreadCost == nil or coins < nextTreadCost then
			-- If already max level or testing without enough cash, walking to the board advances to Step 7
			if myPlot then
				local board = myPlot:FindFirstChild("TreadmillUpgradeBoard")
				if board and board:IsA("BasePart") and (root.Position - board.Position).Magnitude <= 9.5 then
					currentStep = 7
				end
			end
		end
	elseif currentStep == 7 then
		local shopPos = findLassoShopPos()
		if lassoCount > baseLassoCount or (lassoCount > 1 and (root.Position - shopPos).Magnitude <= 12) then
			finishTutorial(true)
			return
		end
	end

	-- Resolve target & prompt for currentStep
	local targetPos = Vector3.new(10, 2.5, 174)
	local stepText = "Step 1/7: Step on Treadmill (+Speed)!"

	if currentStep == 1 then
		if myPlot then
			local tread = myPlot:FindFirstChild("TreadmillStandAnchor") or myPlot:FindFirstChild("TreadmillPad")
			if tread and tread:IsA("BasePart") then
				targetPos = tread.Position + Vector3.new(0, 1.5, 0)
			end
		end
		stepText = "Step 1/7: Step on Treadmill (+Speed)!"
	elseif currentStep == 2 then
		targetPos = findNearestStarterCrate(root.Position)
		stepText = "Step 2/7: Pull a Crate with Lasso!"
	elseif currentStep == 3 then
		if myPlot then
			local pad = myPlot:FindFirstChild("OpenPaddockFloor")
			if pad and pad:IsA("BasePart") then
				targetPos = pad.Position + Vector3.new(0, 2.5, 0)
			end
		end
		stepText = "Step 3/7: Bring Crate to Your Pen!"
	elseif currentStep == 4 then
		local pendingKey, pendingCrate = if type(profile.pendingCrates) == "table" then next(profile.pendingCrates) else nil, nil
		if pendingKey and type(pendingCrate) == "table" and myPlot then
			local pad = myPlot:FindFirstChild("OpenPaddockFloor")
			if pad and pad:IsA("BasePart") then
				local lx = tonumber(pendingCrate.localX) or 0
				local lz = tonumber(pendingCrate.localZ) or 0
				targetPos = pad.CFrame:PointToWorldSpace(Vector3.new(lx, 2.5, lz))
			end
			stepText = "Step 4/7: Click / [E] Crate to Hatch Pet!"
		elseif myPlot then
			local pad = myPlot:FindFirstChild("OpenPaddockFloor")
			if pad and pad:IsA("BasePart") then
				targetPos = pad.Position + Vector3.new(0, 2.5, 0)
			end
			stepText = "Step 4/7: Equip Crate & Click Pen to Place!"
		end
	elseif currentStep == 5 then
		if myPlot then
			local cashPad = myPlot:FindFirstChild("CashCollectorPad")
			if cashPad and cashPad:IsA("BasePart") then
				targetPos = cashPad.Position + Vector3.new(0, 1.5, 0)
			end
		end
		stepText = "Step 5/7: Step on Cash Pad to Claim $!"
	elseif currentStep == 6 then
		if myPlot then
			local board = myPlot:FindFirstChild("TreadmillUpgradeBoard")
			if board and board:IsA("BasePart") then
				targetPos = board.Position + Vector3.new(0, 1.5, 0)
			end
		end
		stepText = if nextTreadCost then "Step 6/7: Upgrade Treadmill!" else "Step 6/7: Check Treadmill Upgrade Board!"
	elseif currentStep == 7 then
		targetPos = findLassoShopPos()
		stepText = "Step 7/7: Visit Lasso Shop to Buy Lasso!"
	end

	local dist = math.round((targetPos - root.Position).Magnitude)
	targetAttachPart.Position = targetPos
	update3DArrowTransform(targetPos, os.clock())
	hintLbl.Text = string.format("%s (%dm)", stepText, dist)
	hintGui.Enabled = true
	bannerLbl.Text = stepText
	hudGui.Enabled = true
end)
