--!strict
-- PrimordialFangAnimator.client.luau
-- Drives smooth client-side articulation for all Level 12 PrimordialFang treadmills:
--   Jaw (chomp), Roller (spinX), Tail (rockY wag), and Lids (periodic blink).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PrimordialFangBuilder = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("PrimordialFangBuilder"))
local localPlayer = Players.LocalPlayer

type ArticulatedPart = {
	model: Model,
	basePivot: CFrame,
}

type BeltSeg = {
	model: Model,
	startFrac: number,
}

type FangRig = {
	root: Model,
	originCF: CFrame,
	treadScale: number,
	jaw: ArticulatedPart?,
	roller: ArticulatedPart?,
	tail: ArticulatedPart?,
	beltSegs: { BeltSeg },
	beltPhase: number,
	rollerAngle: number,
	currentSpeed: number,
	lidParts: { BasePart },
	phase: number,
}

local rigs: { [Model]: FangRig } = {}

local function capturePart(parent: Model, name: string): ArticulatedPart?
	local child = parent:FindFirstChild(name)
	if child and child:IsA("Model") then
		return {
			model = child,
			basePivot = child:GetPivot(),
		}
	end
	return nil
end

local function register(m: Instance)
	if not m:IsA("Model") or not m:GetAttribute("PrimordialFang") or rigs[m] then
		return
	end
	-- Mount local Client EditableMesh assemblies so server-cloned Level 12 treadmills render reliably
	if m.Name == "TreadmillVisual" then
		PrimordialFangBuilder.MountClientMeshes(m)
	end
	local lidParts: { BasePart } = {}
	local lids = m:FindFirstChild("Lids")
	if lids then
		for _, d in ipairs(lids:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = 1
				table.insert(lidParts, d)
			end
		end
	end
	local beltSegs: { BeltSeg } = {}
	local belt = m:FindFirstChild("Belt")
	if belt then
		for _, ch in ipairs(belt:GetChildren()) do
			if ch:IsA("Model") and string.sub(ch.Name, 1, 8) == "BeltSeg_" then
				table.insert(beltSegs, {
					model = ch,
					startFrac = tonumber(ch:GetAttribute("StartFrac")) or 0,
				})
			end
		end
	end
	local rootPart = m:FindFirstChild("Root")
	local originCF = if rootPart and rootPart:IsA("BasePart") then rootPart.CFrame else m:GetPivot()
	local treadScale = tonumber(m:GetAttribute("TreadScale")) or 1.0
	rigs[m] = {
		root = m,
		originCF = originCF,
		treadScale = treadScale,
		jaw = capturePart(m, "Jaw"),
		roller = capturePart(m, "Roller"),
		tail = capturePart(m, "Tail"),
		beltSegs = beltSegs,
		beltPhase = 0,
		rollerAngle = 0,
		currentSpeed = 0,
		lidParts = lidParts,
		phase = math.random() * 6.28,
	}
	m.AncestryChanged:Connect(function(_, parent)
		if not parent then
			rigs[m] = nil
		end
	end)
end

task.spawn(function()
	local gw = Workspace:WaitForChild("GameWorld", 15)
	local hub = if gw then gw:WaitForChild("SanctuaryHub", 15) else nil
	local plots = if hub then hub:WaitForChild("Plots", 15) else nil
	local watchRoot: Instance = plots or Workspace
	for _, d in ipairs(watchRoot:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("PrimordialFang") then
			register(d)
		end
	end
	watchRoot.DescendantAdded:Connect(register)
end)

local MAX_ANIM_DIST = 180
local FAR_ANIM_DIST = 95
local farTick = 0
local animAccum = 0
local lowVFXMode = (localPlayer:GetAttribute("Setting_lowVFX") == true)
	or (localPlayer:GetAttribute("Setting_disableVFX") == true)
	or (tostring(localPlayer:GetAttribute("Setting_graphicsQuality") or "Medium") == "Low")

localPlayer.AttributeChanged:Connect(function(attr: string)
	if attr == "Setting_lowVFX" or attr == "Setting_disableVFX" or attr == "Setting_graphicsQuality" then
		lowVFXMode = (localPlayer:GetAttribute("Setting_lowVFX") == true)
			or (localPlayer:GetAttribute("Setting_disableVFX") == true)
			or (tostring(localPlayer:GetAttribute("Setting_graphicsQuality") or "Medium") == "Low")
	end
end)

local elapsed = 0
RunService.Heartbeat:Connect(function(dt: number)
	elapsed += dt
	animAccum += dt
	local targetStep = if lowVFXMode then (1 / 15) else (1 / 30)
	if animAccum < targetStep then
		return
	end
	local stepDt = math.min(animAccum, 0.12)
	animAccum = 0
	dt = stepDt
	local nowUnix = math.floor(Workspace:GetServerTimeNow())
	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else nil
	farTick = (farTick + 1) % 3
	for m, rig in pairs(rigs) do
		if not m.Parent then
			rigs[m] = nil
			continue
		end
		if camPos then
			local dist = (rig.originCF.Position - camPos).Magnitude
			if dist > MAX_ANIM_DIST then
				continue
			end
			if dist > FAR_ANIM_DIST and farTick ~= 0 then
				continue
			end
		end

		-- Belt & Roller only run when a player is on the treadmill (always demo-scroll in PetLab showcase)
		local isShowcase = (m.Name ~= "TreadmillVisual")
		local isOccupied = isShowcase
		local isBoosted = false
		if not isShowcase then
			local plotM = m.Parent
			local ownerId = if plotM then (tonumber(plotM:GetAttribute("OwnerUserId")) or 0) else 0
			local ownerPlr = if ownerId > 0 then Players:GetPlayerByUserId(ownerId) else nil
			if ownerPlr then
				isOccupied = (ownerPlr:GetAttribute("OnTreadmill") == true)
				isBoosted = ((tonumber(ownerPlr:GetAttribute("TreadmillBoostEndsAt")) or 0) > nowUnix)
			elseif localPlayer and ownerId == localPlayer.UserId then
				isOccupied = (localPlayer:GetAttribute("OnTreadmill") == true)
				isBoosted = ((tonumber(localPlayer:GetAttribute("TreadmillBoostEndsAt")) or 0) > nowUnix)
			end
		end
		if lowVFXMode and not isOccupied then
			continue
		end
		local t = elapsed + rig.phase
		if rig.jaw then
			-- Chomp downward around local X
			local chompRad = math.rad(16) * (0.5 + 0.5 * math.sin(t * 3.6))
			rig.jaw.model:PivotTo(rig.jaw.basePivot * CFrame.Angles(-chompRad, 0, 0))
		end

		local targetSpeed = if isOccupied then (if isBoosted then 1.8 else 0.9) else 0
		rig.currentSpeed += (targetSpeed - rig.currentSpeed) * math.min(1, dt * 8.0)
		if not isOccupied and rig.currentSpeed < 0.01 then
			rig.currentSpeed = 0
		end

		if rig.currentSpeed > 0 then
			if rig.roller then
				rig.rollerAngle += dt * rig.currentSpeed * 6.0
				rig.roller.model:PivotTo(rig.roller.basePivot * CFrame.Angles(rig.rollerAngle, 0, 0))
			end
			if #rig.beltSegs > 0 then
				rig.beltPhase = (rig.beltPhase + dt * rig.currentSpeed) % 1
				local zStart = 4.0 * rig.treadScale
				local zEnd = -4.2 * rig.treadScale
				local spanZ = zStart - zEnd
				local yLocal = 0.9 * rig.treadScale
				for _, seg in ipairs(rig.beltSegs) do
					local frac = (seg.startFrac + rig.beltPhase) % 1
					local zLocal = zStart - frac * spanZ
					seg.model:PivotTo(rig.originCF * CFrame.new(0, yLocal, zLocal))
				end
			end
		end
		if rig.tail then
			-- Dragon tail wag around local Y
			local wagRad = math.rad(12) * math.sin(t * 3.2)
			rig.tail.model:PivotTo(rig.tail.basePivot * CFrame.Angles(0, wagRad, 0))
		end
		if #rig.lidParts > 0 then
			-- Quick 0.14s blink every ~3.8s
			local blinkCycle = t % 3.8
			local blinkAlpha = if blinkCycle < 0.14 then 0 else 1
			for _, p in ipairs(rig.lidParts) do
				if p.Transparency ~= blinkAlpha then
					p.Transparency = blinkAlpha
				end
			end
		end
	end
end)
