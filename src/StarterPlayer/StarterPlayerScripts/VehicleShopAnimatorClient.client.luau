--!strict
-- VehicleShopAnimatorClient.client.luau
-- Lightweight, graphics-quality-aware client animator for Workspace.GameWorld.SanctuaryHub.VehicleShop.
-- Drives blue neon interior pulse, warm lantern flickering, blinking rooftop warning beacon,
-- slow mechanical gear rotation, and subtle breeze sway on the front car banner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local localPlayer = Players.LocalPlayer
local currentQuality = "Medium"
local lowVFXEnabled = false

type LightEntry = {
	light: PointLight,
	baseBrightness: number,
	phase: number,
}

type RelPartEntry = {
	part: BasePart,
	relCF: CFrame,
}

type BannerEntry = {
	pivotCF: CFrame,
	parts: { RelPartEntry },
	phase: number,
}

type GearEntry = {
	pivotCF: CFrame,
	speed: number,
	parts: { RelPartEntry },
}

local cachedShop: Model? = nil
local lanterns: { LightEntry } = {}
local neons: { LightEntry } = {}
local beaconLights: { LightEntry } = {}
local beaconDomes: { BasePart } = {}
local banners: { BannerEntry } = {}
local gears: { GearEntry } = {}
local basePartCFrames: { [BasePart]: CFrame } = {}
local shopOriginPos = Vector3.new(21.8, 6.5, 68.0)
local shopConns: { RBXScriptConnection } = {}
local rebuildPending = false

local function refreshQualityAttr()
	local q = localPlayer:GetAttribute("LocalOverride_graphicsQuality")
	if q == "Low" or q == "Medium" or q == "High" then
		currentQuality = q
	end
end
localPlayer:GetAttributeChangedSignal("LocalOverride_graphicsQuality"):Connect(refreshQualityAttr)
Remotes.Get("ProfileSync").OnClientEvent:Connect(function(profile)
	if type(profile) == "table" and type(profile.settings) == "table" then
		lowVFXEnabled = (profile.settings.lowVFX == true)
		local ov = localPlayer:GetAttribute("LocalOverride_graphicsQuality")
		local q = if ov == "Low" or ov == "Medium" or ov == "High" then ov else profile.settings.graphicsQuality
		if q == "Low" or q == "Medium" or q == "High" then
			currentQuality = q
		end
	end
end)
refreshQualityAttr()

local function clearShopCache()
	for _, c in ipairs(shopConns) do
		c:Disconnect()
	end
	table.clear(shopConns)
	table.clear(lanterns)
	table.clear(neons)
	table.clear(beaconLights)
	table.clear(beaconDomes)
	table.clear(banners)
	table.clear(gears)
	table.clear(basePartCFrames)
	cachedShop = nil
end

local function scanShop(shop: Model)
	table.clear(lanterns)
	table.clear(neons)
	table.clear(beaconLights)
	table.clear(beaconDomes)
	table.clear(banners)
	table.clear(gears)

	local prim = shop.PrimaryPart
	if prim then
		shopOriginPos = prim.Position
	end

	for _, desc in ipairs(shop:GetDescendants()) do
		if desc:IsA("PointLight") then
			local baseB = tonumber(desc:GetAttribute("BaseBrightness")) or desc.Brightness
			if desc:GetAttribute("VehicleShopLantern") == true then
				table.insert(lanterns, { light = desc, baseBrightness = baseB, phase = #lanterns * 1.9 })
			elseif desc:GetAttribute("VehicleShopNeon") == true then
				table.insert(neons, { light = desc, baseBrightness = baseB, phase = #neons * 1.4 })
			elseif desc:GetAttribute("VehicleShopBeaconLight") == true then
				table.insert(beaconLights, { light = desc, baseBrightness = baseB, phase = 0 })
			end
		elseif desc:IsA("BasePart") and desc:GetAttribute("VehicleShopBeacon") == true then
			table.insert(beaconDomes, desc)
		elseif desc:IsA("Model") and desc:GetAttribute("VehicleShopBanner") == true then
			local piv = desc:GetAttribute("PivotCFrame")
			if typeof(piv) == "CFrame" then
				local bParts: { RelPartEntry } = {}
				local invPiv = piv:Inverse()
				for _, bp in ipairs(desc:GetDescendants()) do
					if bp:IsA("BasePart") and bp:GetAttribute("StaticHanger") ~= true then
						local baseCF = basePartCFrames[bp] or bp.CFrame
						basePartCFrames[bp] = baseCF
						table.insert(bParts, { part = bp, relCF = invPiv * baseCF })
					end
				end
				if #bParts > 0 then
					table.insert(banners, { pivotCF = piv, parts = bParts, phase = #banners * 1.3 })
				end
			end
		elseif desc:IsA("Model") and desc:GetAttribute("VehicleShopGear") == true then
			local piv = desc:GetAttribute("GearPivotCF")
			if typeof(piv) == "CFrame" then
				local gParts: { RelPartEntry } = {}
				local invPiv = piv:Inverse()
				for _, gp in ipairs(desc:GetDescendants()) do
					if gp:IsA("BasePart") and gp:GetAttribute("StaticGearPart") ~= true then
						local baseCF = basePartCFrames[gp] or gp.CFrame
						basePartCFrames[gp] = baseCF
						table.insert(gParts, { part = gp, relCF = invPiv * baseCF })
					end
				end
				if #gParts > 0 then
					table.insert(gears, {
						pivotCF = piv,
						speed = tonumber(desc:GetAttribute("GearSpeed")) or 0.4,
						parts = gParts,
					})
				end
			end
		end
	end
end

local function bindShop(shop: Model)
	if cachedShop == shop then return end
	clearShopCache()
	cachedShop = shop
	scanShop(shop)

	table.insert(shopConns, shop.DescendantAdded:Connect(function()
		if not rebuildPending then
			rebuildPending = true
			task.delay(0.3, function()
				rebuildPending = false
				if cachedShop == shop and shop.Parent then
					scanShop(shop)
				end
			end)
		end
	end))
	table.insert(shopConns, shop.Destroying:Connect(function()
		if cachedShop == shop then
			clearShopCache()
		end
	end))
end

local function watchHub(hub: Instance)
	local existing = hub:FindFirstChild("VehicleShop")
	if existing and existing:IsA("Model") then
		bindShop(existing)
	end
	hub.ChildAdded:Connect(function(ch)
		if ch.Name == "VehicleShop" and ch:IsA("Model") then
			bindShop(ch)
		end
	end)
	hub.ChildRemoved:Connect(function(ch)
		if ch == cachedShop then
			clearShopCache()
		end
	end)
end

task.spawn(function()
	local gw = Workspace:WaitForChild("GameWorld", 15)
	if not gw then return end
	local hub = gw:FindFirstChild("SanctuaryHub") or gw:WaitForChild("SanctuaryHub", 10)
	if hub then
		watchHub(hub)
	else
		gw.ChildAdded:Connect(function(ch)
			if ch.Name == "SanctuaryHub" then
				watchHub(ch)
			end
		end)
	end
end)

local MAX_ANIMATE_DIST = 120
local accum = 0
local BEACON_ON = Color3.fromRGB(255, 62, 62)
local BEACON_DIM = Color3.fromRGB(115, 22, 26)
local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}

RunService.Heartbeat:Connect(function(dt: number)
	if not cachedShop or not cachedShop.Parent or cachedShop:GetAttribute("UsesBlenderShop") == true then
		return
	end
	if currentQuality == "Low" or lowVFXEnabled then
		return
	end

	accum += dt
	if accum < (1 / 30) then
		return
	end
	accum = 0

	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	if (camPos - shopOriginPos).Magnitude > MAX_ANIMATE_DIST then
		return
	end

	local now = os.clock()
	table.clear(bulkParts)
	table.clear(bulkCFs)
	local bulkCount = 0

	-- Warm lantern subtle flicker
	for _, lan in ipairs(lanterns) do
		if lan.light.Parent then
			local wave = math.sin(now * 5.2 + lan.phase) * 0.08 + math.sin(now * 11.7 + lan.phase) * 0.04
			lan.light.Brightness = lan.baseBrightness * (0.96 + wave)
		end
	end

	-- Blue neon showroom interior gentle breath pulse
	for _, ne in ipairs(neons) do
		if ne.light.Parent then
			local pulse = 0.85 + math.sin(now * 2.2 + ne.phase) * 0.18
			ne.light.Brightness = ne.baseBrightness * pulse
		end
	end

	-- Rooftop red warning beacon blink (~1.1 Hz pulse)
	local blink = math.sin(now * 6.8) > 0.15
	for _, dom in ipairs(beaconDomes) do
		if dom.Parent then
			dom.Color = if blink then BEACON_ON else BEACON_DIM
		end
	end
	for _, bl in ipairs(beaconLights) do
		if bl.light.Parent then
			bl.light.Brightness = if blink then bl.baseBrightness else 0.15
		end
	end

	-- Slow counter-rotation on sign & roof mechanical gears (batched via BulkMoveTo)
	for _, g in ipairs(gears) do
		local rotCF = g.pivotCF * CFrame.Angles(0, 0, now * g.speed)
		for _, gp in ipairs(g.parts) do
			if gp.part.Parent then
				bulkCount += 1
				bulkParts[bulkCount] = gp.part
				bulkCFs[bulkCount] = rotCF * gp.relCF
			end
		end
	end

	-- Gentle breeze pendulum sway on hanging front car banner
	for _, ban in ipairs(banners) do
		local ang = math.sin(now * 1.75 + ban.phase) * math.rad(1.8)
		local swungCF = ban.pivotCF * CFrame.Angles(ang, 0, math.sin(now * 1.05) * math.rad(0.6))
		for _, bp in ipairs(ban.parts) do
			if bp.part.Parent then
				bulkCount += 1
				bulkParts[bulkCount] = bp.part
				bulkCFs[bulkCount] = swungCF * bp.relCF
			end
		end
	end

	if bulkCount > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
