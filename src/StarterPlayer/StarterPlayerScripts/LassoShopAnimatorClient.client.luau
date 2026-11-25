--!strict
-- LassoShopAnimatorClient.client.luau
-- Lightweight, graphics-quality-aware client animator for Workspace.GameWorld.SanctuaryHub.LassoShop.
-- Drives subtle warm lantern flicker, breeze sway on banners, gentle pulse on the 3 rarity lassos,
-- and slow rustic spin on the western windmill blades.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local localPlayer = Players.LocalPlayer
local currentQuality = "Medium"
local lowVFXEnabled = false

type LanternEntry = {
	light: PointLight,
	baseBrightness: number,
	phase: number,
}

type BannerPartEntry = {
	part: BasePart,
	relCF: CFrame,
}

type BannerEntry = {
	pivotCF: CFrame,
	parts: { BannerPartEntry },
	phase: number,
}

type PulseEntry = {
	part: BasePart,
	baseCF: CFrame,
	basePos: Vector3,
	phase: number,
}

type WindmillEntry = {
	hubCF: CFrame,
	parts: { BannerPartEntry },
}

local cachedShop: Model? = nil
local lanterns: { LanternEntry } = {}
local banners: { BannerEntry } = {}
local pulses: { PulseEntry } = {}
local windmills: { WindmillEntry } = {}
local emitters: { ParticleEmitter } = {}
local basePartCFrames: { [BasePart]: CFrame } = {}
local shopOriginPos = Vector3.new(-34, 6, 133.5)
local shopConns: { RBXScriptConnection } = {}
local rebuildPending = false

local function applyEmitterQualityState()
	local enableFX = (currentQuality ~= "Low") and (not lowVFXEnabled)
	for _, pe in ipairs(emitters) do
		if pe.Parent then
			pe.Enabled = enableFX
		end
	end
end

local function refreshQualityAttr()
	local q = localPlayer:GetAttribute("LocalOverride_graphicsQuality")
	if q == "Low" or q == "Medium" or q == "High" then
		currentQuality = q
		applyEmitterQualityState()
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
		applyEmitterQualityState()
	end
end)
refreshQualityAttr()

local function phaseFromModelName(name: string): number
	local sum = 0
	for i = 1, #name do
		sum += string.byte(name, i)
	end
	return sum * 0.41
end

local function clearShopCache()
	for _, c in ipairs(shopConns) do
		c:Disconnect()
	end
	table.clear(shopConns)
	table.clear(lanterns)
	table.clear(banners)
	table.clear(pulses)
	table.clear(windmills)
	table.clear(emitters)
	table.clear(basePartCFrames)
	cachedShop = nil
end

local function scanShop(shop: Model)
	table.clear(lanterns)
	table.clear(banners)
	table.clear(pulses)
	table.clear(windmills)
	table.clear(emitters)

	local prim = shop.PrimaryPart
	if prim then
		shopOriginPos = prim.Position
	end

	for _, desc in ipairs(shop:GetDescendants()) do
		if desc:IsA("PointLight") and desc:GetAttribute("LassoShopLantern") == true then
			table.insert(lanterns, {
				light = desc,
				baseBrightness = tonumber(desc:GetAttribute("BaseBrightness")) or desc.Brightness,
				phase = #lanterns * 1.9,
			})
		elseif desc:IsA("ParticleEmitter") then
			table.insert(emitters, desc)
		elseif desc:IsA("Model") and desc:GetAttribute("LassoShopBanner") == true then
			local piv = desc:GetAttribute("PivotCFrame")
			if typeof(piv) == "CFrame" then
				local bParts: { BannerPartEntry } = {}
				local invPiv = piv:Inverse()
				for _, bp in ipairs(desc:GetDescendants()) do
					if bp:IsA("BasePart") and bp:GetAttribute("StaticHanger") ~= true then
						local baseCF = basePartCFrames[bp] or bp.CFrame
						basePartCFrames[bp] = baseCF
						table.insert(bParts, {
							part = bp,
							relCF = invPiv * baseCF,
						})
					end
				end
				if #bParts > 0 then
					table.insert(banners, {
						pivotCF = piv,
						parts = bParts,
						phase = #banners * 1.3,
					})
				end
			end
		elseif desc:IsA("Model") and desc:GetAttribute("LassoShopWindmill") == true then
			local hubCF = desc:GetAttribute("HubCFrame")
			if typeof(hubCF) == "CFrame" then
				local wParts: { BannerPartEntry } = {}
				local invHub = hubCF:Inverse()
				for _, wp in ipairs(desc:GetDescendants()) do
					if wp:IsA("BasePart") and wp:GetAttribute("StaticRotorPart") ~= true then
						local baseCF = basePartCFrames[wp] or wp.CFrame
						basePartCFrames[wp] = baseCF
						table.insert(wParts, {
							part = wp,
							relCF = invHub * baseCF,
						})
					end
				end
				if #wParts > 0 then
					table.insert(windmills, {
						hubCF = hubCF,
						parts = wParts,
					})
				end
			end
		elseif desc:IsA("BasePart") and desc:GetAttribute("LassoShopPulse") == true then
			local baseCF = basePartCFrames[desc] or desc.CFrame
			basePartCFrames[desc] = baseCF
			local parentName = if desc.Parent then desc.Parent.Name else desc.Name
			table.insert(pulses, {
				part = desc,
				baseCF = baseCF,
				basePos = baseCF.Position,
				phase = phaseFromModelName(parentName),
			})
		end
	end
	applyEmitterQualityState()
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
	local existing = hub:FindFirstChild("LassoShop")
	if existing and existing:IsA("Model") then
		bindShop(existing)
	end
	hub.ChildAdded:Connect(function(ch)
		if ch.Name == "LassoShop" and ch:IsA("Model") then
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
local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}

RunService.Heartbeat:Connect(function(dt: number)
	if not cachedShop or not cachedShop.Parent then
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

	-- Gentle breeze pendulum sway on front hanging paw banners (batched via BulkMoveTo)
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

	-- Slow western windmill spin around rotor hub
	for _, wm in ipairs(windmills) do
		local spinCF = wm.hubCF * CFrame.Angles(0, 0, now * 0.55)
		for _, wp in ipairs(wm.parts) do
			if wp.part.Parent then
				bulkCount += 1
				bulkParts[bulkCount] = wp.part
				bulkCFs[bulkCount] = spinCF * wp.relCF
			end
		end
	end

	-- Subtle hover pulse on displayed Blue (Rare), Golden (Legendary), Purple (Epic) lassos
	for _, pu in ipairs(pulses) do
		if pu.part.Parent then
			local bobY = math.sin(now * 2.5 + pu.phase) * 0.055
			local rot = pu.baseCF - pu.baseCF.Position
			bulkCount += 1
			bulkParts[bulkCount] = pu.part
			bulkCFs[bulkCount] = CFrame.new(pu.basePos + Vector3.new(0, bobY, 0)) * rot
		end
	end

	if bulkCount > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
