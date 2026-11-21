--!strict
-- HubLandmarkAnimatorClient.client.luau
-- Lightweight, graphics-quality-aware animator for CentralPlazaLandmark and SanctuaryGrandGate.
-- Drives gentle bob/spin on the Sanctuary crystalspire & rune orbs, subtle pulse on altar lanterns,
-- and soft breeze sway on Grand Gate banners.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local localPlayer = Players.LocalPlayer
local currentQuality = "Medium"
local lowVFXEnabled = false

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

type OrbEntry = {
	part: BasePart,
	angle: number,
	radius: number,
	baseY: number,
	centerPos: Vector3,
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

type LightEntry = {
	light: PointLight,
	baseBrightness: number,
	phase: number,
}

local cachedHub: Instance? = nil
local crystalCore: BasePart? = nil
local crystalBaseCF: CFrame? = nil
local runeOrbs: { OrbEntry } = {}
local lanterns: { LightEntry } = {}
local gateBanners: { BannerEntry } = {}
local hubConns: { RBXScriptConnection } = {}
local rescanPending = false

local function clearCache()
	for _, c in ipairs(hubConns) do
		c:Disconnect()
	end
	table.clear(hubConns)
	table.clear(runeOrbs)
	table.clear(lanterns)
	table.clear(gateBanners)
	crystalCore = nil
	crystalBaseCF = nil
	cachedHub = nil
end

local function scanTarget(hub: Instance)
	crystalCore = nil
	crystalBaseCF = nil
	table.clear(runeOrbs)
	table.clear(lanterns)
	table.clear(gateBanners)

	local landmark = hub:FindFirstChild("CentralPlazaLandmark")
	if landmark then
		local core = landmark:FindFirstChild("LandmarkCrystalCore")
		if core and core:IsA("BasePart") then
			crystalCore = core
			local attr = core:GetAttribute("BaseCFrame")
			crystalBaseCF = if typeof(attr) == "CFrame" then attr else core.CFrame
		end
		for _, ch in ipairs(landmark:GetDescendants()) do
			if ch:IsA("BasePart") and string.sub(ch.Name, 1, 16) == "LandmarkRuneOrb_" then
				local ang = tonumber(ch:GetAttribute("OrbitAngle")) or 0
				local rad = tonumber(ch:GetAttribute("OrbitRadius")) or 4.6
				local bY = tonumber(ch:GetAttribute("BaseY")) or ch.Position.Y
				local cen = ch:GetAttribute("CenterPos")
				table.insert(runeOrbs, {
					part = ch,
					angle = ang,
					radius = rad,
					baseY = bY,
					centerPos = if typeof(cen) == "Vector3" then cen else Vector3.new(0, bY, -6),
				})
			elseif ch:IsA("PointLight") then
				table.insert(lanterns, {
					light = ch,
					baseBrightness = tonumber(ch:GetAttribute("BaseBrightness")) or ch.Brightness,
					phase = #lanterns * 1.4,
				})
			end
		end
	end

	local gate = hub:FindFirstChild("SanctuaryGrandGate")
	if gate then
		for _, ch in ipairs(gate:GetDescendants()) do
			if ch:IsA("PointLight") then
				table.insert(lanterns, {
					light = ch,
					baseBrightness = tonumber(ch:GetAttribute("BaseBrightness")) or ch.Brightness,
					phase = #lanterns * 1.7,
				})
			elseif ch:IsA("Model") and ch:GetAttribute("GrandGateBanner") == true then
				local piv = ch:GetAttribute("PivotCFrame")
				if typeof(piv) == "CFrame" then
					local invPiv = piv:Inverse()
					local bParts: { BannerPartEntry } = {}
					for _, bp in ipairs(ch:GetDescendants()) do
						if bp:IsA("BasePart") and bp:GetAttribute("StaticHanger") ~= true then
							table.insert(bParts, {
								part = bp,
								relCF = invPiv * bp.CFrame,
							})
						end
					end
					if #bParts > 0 then
						table.insert(gateBanners, {
							pivotCF = piv,
							parts = bParts,
							phase = #gateBanners * 1.3,
						})
					end
				end
			end
		end
	end
end

local function bindHub(hub: Instance)
	if cachedHub == hub then return end
	clearCache()
	cachedHub = hub
	scanTarget(hub)

	local function scheduleRescan()
		if not rescanPending then
			rescanPending = true
			task.delay(0.4, function()
				rescanPending = false
				if cachedHub == hub and hub.Parent then
					scanTarget(hub)
				end
			end)
		end
	end

	table.insert(hubConns, hub.ChildAdded:Connect(function(ch)
		if ch.Name == "CentralPlazaLandmark" or ch.Name == "SanctuaryGrandGate" then
			scheduleRescan()
		end
	end))
	table.insert(hubConns, hub.ChildRemoved:Connect(function(ch)
		if ch.Name == "CentralPlazaLandmark" or ch.Name == "SanctuaryGrandGate" then
			scheduleRescan()
		end
	end))
	table.insert(hubConns, hub.Destroying:Connect(function()
		if cachedHub == hub then
			clearCache()
		end
	end))
end

task.spawn(function()
	local gw = Workspace:WaitForChild("GameWorld", 15)
	if not gw then return end
	local hub = gw:FindFirstChild("SanctuaryHub") or gw:WaitForChild("SanctuaryHub", 10)
	if hub then
		bindHub(hub)
	else
		gw.ChildAdded:Connect(function(ch)
			if ch.Name == "SanctuaryHub" then
				bindHub(ch)
			end
		end)
	end
end)

local HUB_CENTER_POS = Vector3.new(0, 6, 40)
local MAX_DIST = 210
local accum = 0

RunService.Heartbeat:Connect(function(dt: number)
	if not cachedHub or not cachedHub.Parent then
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
	if (camPos - HUB_CENTER_POS).Magnitude > MAX_DIST then
		return
	end

	local now = os.clock()

	if crystalCore and crystalCore.Parent and crystalBaseCF then
		local bobY = math.sin(now * 1.9) * 0.55
		local spinY = now * 0.55
		crystalCore.CFrame = crystalBaseCF * CFrame.new(0, bobY, 0) * CFrame.Angles(0, spinY, 0)
	end

	for _, orb in ipairs(runeOrbs) do
		if orb.part.Parent then
			local theta = orb.angle + now * 0.45
			local oy = orb.baseY + math.sin(now * 2.3 + orb.angle) * 0.45
			local px = orb.centerPos.X + math.cos(theta) * orb.radius
			local pz = orb.centerPos.Z + math.sin(theta) * orb.radius
			orb.part.CFrame = CFrame.new(px, oy, pz) * CFrame.Angles(now * 0.8 + orb.angle, theta, now * 0.5)
		end
	end

	for _, lan in ipairs(lanterns) do
		if lan.light.Parent then
			local wave = math.sin(now * 4.5 + lan.phase) * 0.07 + math.sin(now * 9.8 + lan.phase) * 0.03
			lan.light.Brightness = lan.baseBrightness * (0.96 + wave)
		end
	end

	for _, ban in ipairs(gateBanners) do
		local swing = math.sin(now * 1.65 + ban.phase) * math.rad(2.4)
		local swungCF = ban.pivotCF * CFrame.Angles(swing, 0, math.sin(now * 1.05 + ban.phase) * math.rad(0.8))
		for _, bp in ipairs(ban.parts) do
			if bp.part.Parent then
				bp.part.CFrame = swungCF * bp.relCF
			end
		end
	end
end)
