--!strict
-- HubLandmarkAnimatorClient.client.luau
-- Lightweight, graphics-quality-aware animator for CentralLandmark (Sanctuary Paw Monument)
-- and SanctuaryGrandGate:
--   - FloatingPawCrystal gentle vertical bob
--   - GoldenHaloRing smooth slow rotation
--   - FloatingShard_* gentle orbital rotation & bob
--   - Soft pulse on cyan crystal light & altar lanterns
--   - Quality-aware particle sparks + soft breeze sway on banners

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local localPlayer = Players.LocalPlayer
local currentQuality = "Medium"
local lowVFXEnabled = false

type RelPartEntry = {
	part: BasePart,
	relCF: CFrame,
}

type RigidGroupEntry = {
	pivotCF: CFrame,
	parts: { RelPartEntry },
}

type ShardEntry = {
	part: BasePart,
	angle: number,
	radius: number,
	baseY: number,
	tiltRad: number,
	centerPos: Vector3,
}

type BannerEntry = {
	pivotCF: CFrame,
	parts: { RelPartEntry },
	phase: number,
	maxAngleRad: number,
}

type LightEntry = {
	light: PointLight,
	baseBrightness: number,
	phase: number,
	isCrystal: boolean,
}

local cachedHub: Instance? = nil
local pawCrystalGroup: RigidGroupEntry? = nil
local goldenRingGroup: RigidGroupEntry? = nil
local shardGroups: { [number]: RigidGroupEntry } = {}
local crystalEmitters: { ParticleEmitter } = {}
local shards: { ShardEntry } = {}
local lights: { LightEntry } = {}
local banners: { BannerEntry } = {}
local hubConns: { RBXScriptConnection } = {}
local rescanPending = false

local function syncParticlesEnabled()
	local enabled = (currentQuality ~= "Low") and (not lowVFXEnabled)
	for _, em in ipairs(crystalEmitters) do
		if em.Parent then
			em.Enabled = enabled
		end
	end
end

local function refreshQualityAttr()
	local q = localPlayer:GetAttribute("LocalOverride_graphicsQuality")
	if q == "Low" or q == "Medium" or q == "High" then
		currentQuality = q
	end
	syncParticlesEnabled()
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
		syncParticlesEnabled()
	end
end)
refreshQualityAttr()

local function clearCache()
	for _, c in ipairs(hubConns) do
		c:Disconnect()
	end
	table.clear(hubConns)
	table.clear(crystalEmitters)
	table.clear(shards)
	table.clear(shardGroups)
	table.clear(lights)
	table.clear(banners)
	pawCrystalGroup = nil
	goldenRingGroup = nil
	cachedHub = nil
end

local function buildRigidGroup(model: Model): RigidGroupEntry?
	local pivAttr = model:GetAttribute("PivotCFrame")
	if typeof(pivAttr) ~= "CFrame" then
		return nil
	end
	local invPiv = pivAttr:Inverse()
	local parts: { RelPartEntry } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, {
				part = d,
				relCF = invPiv * d.CFrame,
			})
		end
	end
	if #parts == 0 then
		return nil
	end
	return {
		pivotCF = pivAttr,
		parts = parts,
	}
end

local function collectBannerModel(banModel: Model, maxAngleDeg: number)
	local piv = banModel:GetAttribute("PivotCFrame")
	if typeof(piv) ~= "CFrame" then return end
	local invPiv = piv:Inverse()
	local bParts: { RelPartEntry } = {}
	for _, bp in ipairs(banModel:GetDescendants()) do
		if bp:IsA("BasePart") and bp:GetAttribute("StaticHanger") ~= true then
			table.insert(bParts, {
				part = bp,
				relCF = invPiv * bp.CFrame,
			})
		end
	end
	if #bParts > 0 then
		table.insert(banners, {
			pivotCF = piv,
			parts = bParts,
			phase = #banners * 1.3,
			maxAngleRad = math.rad(maxAngleDeg),
		})
	end
end

local function scanTarget(hub: Instance)
	pawCrystalGroup = nil
	goldenRingGroup = nil
	table.clear(crystalEmitters)
	table.clear(shards)
	table.clear(shardGroups)
	table.clear(lights)
	table.clear(banners)

	local landmark = hub:FindFirstChild("CentralLandmark") or hub:FindFirstChild("CentralPlazaLandmark")
	if landmark then
		local pawModel = landmark:FindFirstChild("FloatingPawCrystal")
		if pawModel and pawModel:IsA("Model") then
			pawCrystalGroup = buildRigidGroup(pawModel)
		end

		local ringModel = landmark:FindFirstChild("GoldenHaloRing")
		if ringModel and ringModel:IsA("Model") then
			goldenRingGroup = buildRigidGroup(ringModel)
		end

		for _, ch in ipairs(landmark:GetDescendants()) do
			local shardIndex = ch:GetAttribute("LandmarkShard")
			if ch:IsA("Model") and type(shardIndex) == "number" then
				shardGroups[shardIndex] = buildRigidGroup(ch)
			elseif ch:IsA("ParticleEmitter") then
				table.insert(crystalEmitters, ch)
			elseif ch:IsA("BasePart") and (string.sub(ch.Name, 1, 14) == "FloatingShard_" or string.sub(ch.Name, 1, 16) == "LandmarkRuneOrb_") then
				local ang = tonumber(ch:GetAttribute("OrbitAngle")) or 0
				local rad = tonumber(ch:GetAttribute("OrbitRadius")) or 4.65
				local bY = tonumber(ch:GetAttribute("BaseY")) or ch.Position.Y
				local tilt = tonumber(ch:GetAttribute("TiltRad")) or math.rad(24)
				local cen = ch:GetAttribute("CenterPos")
				table.insert(shards, {
					part = ch,
					angle = ang,
					radius = rad,
					baseY = bY,
					tiltRad = tilt,
					centerPos = if typeof(cen) == "Vector3" then cen else Vector3.new(0, bY, -6),
				})
			elseif ch:IsA("PointLight") then
				local isCrys = (ch:GetAttribute("LandmarkCrystalLight") == true) or (ch.Name == "LandmarkCrystalLight")
				table.insert(lights, {
					light = ch,
					baseBrightness = tonumber(ch:GetAttribute("BaseBrightness")) or ch.Brightness,
					phase = #lights * 1.4,
					isCrystal = isCrys,
				})
			elseif ch:IsA("Model") and ch:GetAttribute("LandmarkBanner") == true then
				collectBannerModel(ch, 1.35)
			end
		end
	end

	local gate = hub:FindFirstChild("SanctuaryGrandGate")
	if gate then
		for _, ch in ipairs(gate:GetDescendants()) do
			if ch:IsA("PointLight") then
				table.insert(lights, {
					light = ch,
					baseBrightness = tonumber(ch:GetAttribute("BaseBrightness")) or ch.Brightness,
					phase = #lights * 1.7,
					isCrystal = false,
				})
			elseif ch:IsA("Model") and ch:GetAttribute("GrandGateBanner") == true then
				collectBannerModel(ch, 2.4)
			end
		end
	end

	syncParticlesEnabled()
end

local function isLandmarkOrGate(inst: Instance): boolean
	return inst.Name == "CentralLandmark"
		or inst.Name == "CentralPlazaLandmark"
		or inst.Name == "SanctuaryGrandGate"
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
		if isLandmarkOrGate(ch) then
			scheduleRescan()
		end
	end))
	table.insert(hubConns, hub.ChildRemoved:Connect(function(ch)
		if isLandmarkOrGate(ch) then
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
local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}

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
	table.clear(bulkParts)
	table.clear(bulkCFs)
	local bulkCount = 0

	if pawCrystalGroup then
		local bobY = math.sin(now * 1.85) * 0.42
		local targetCF = pawCrystalGroup.pivotCF * CFrame.new(0, bobY, 0)
		for _, rp in ipairs(pawCrystalGroup.parts) do
			if rp.part.Parent then
				bulkCount += 1
				bulkParts[bulkCount] = rp.part
				bulkCFs[bulkCount] = targetCF * rp.relCF
			end
		end
	end

	if goldenRingGroup then
		local spinCF = goldenRingGroup.pivotCF * CFrame.Angles(0, now * 0.48, 0)
		for _, rp in ipairs(goldenRingGroup.parts) do
			if rp.part.Parent then
				bulkCount += 1
				bulkParts[bulkCount] = rp.part
				bulkCFs[bulkCount] = spinCF * rp.relCF
			end
		end
	end

	for _, sh in ipairs(shards) do
		if sh.part.Parent then
			local theta = sh.angle + now * 0.34
			local oy = sh.baseY + math.sin(now * 2.1 + sh.angle) * 0.38
			local pos = Vector3.new(sh.centerPos.X + math.sin(theta) * sh.radius, oy, sh.centerPos.Z + math.cos(theta) * sh.radius)
			bulkCount += 1
			bulkParts[bulkCount] = sh.part
			bulkCFs[bulkCount] = CFrame.lookAt(pos, Vector3.new(sh.centerPos.X, pos.Y, sh.centerPos.Z)) * CFrame.Angles(sh.tiltRad, now * 0.65 + sh.angle, 0)
		end
	end

	for index, group in pairs(shardGroups) do
		local phase = now * 1.85 + index * 0.8
		local motion = group.pivotCF * CFrame.new(0, math.sin(phase) * 0.34, 0)
			* CFrame.Angles(math.sin(phase) * 0.14, 0, math.cos(phase) * 0.17)
		for _, entry in ipairs(group.parts) do
			if entry.part.Parent then
				bulkCount += 1
				bulkParts[bulkCount] = entry.part
				bulkCFs[bulkCount] = motion * entry.relCF
			end
		end
	end

	for _, le in ipairs(lights) do
		if le.light.Parent then
			if le.isCrystal then
				le.light.Brightness = le.baseBrightness * (0.86 + 0.24 * math.sin(now * 2.3))
			else
				local wave = math.sin(now * 4.5 + le.phase) * 0.07 + math.sin(now * 9.8 + le.phase) * 0.03
				le.light.Brightness = le.baseBrightness * (0.96 + wave)
			end
		end
	end

	for _, ban in ipairs(banners) do
		local swing = math.sin(now * 1.65 + ban.phase) * ban.maxAngleRad
		local swungCF = ban.pivotCF * CFrame.Angles(swing, 0, math.sin(now * 1.05 + ban.phase) * (ban.maxAngleRad * 0.32))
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
