--!strict
-- Mounts client-side EditableMeshes for Lv. 10 (CosmicPortal) and Lv. 11 (TwinDragon)
-- streaming-safely, and drives ambient animations, owner-gated belt scroll/rollers, and dynamic cosmic VFX.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local CosmicPortalBuilder = require(Modules:WaitForChild("CosmicPortalBuilder"))
local TwinDragonBuilder = require(Modules:WaitForChild("TwinDragonBuilder"))

local localPlayer = Players.LocalPlayer

-- Exact Roblox-space normal of OrbitHalo (Blender Euler XYZ(-16, -22, 0) mapped via (x, z, -y))
local RUNE_ORBIT_NORMAL = Vector3.new(-0.360095, 0.891266, -0.275637).Unit

type BeltSegEntry = {
	model: Model,
	restRelCF: CFrame,
	restZ: number,
}

type PivotedGroupEntry = {
	model: Model,
	restRelCF: CFrame,
}

type LightEntry = {
	light: PointLight,
	baseBrightness: number,
}

type EmitterEntry = {
	emitter: ParticleEmitter,
	baseRate: number,
}

type TrackedTreadmill = {
	model: Model,
	kind: "CosmicPortal" | "TwinDragon",
	scale: number,
	beltPhase: number,
	rollerAngle: number,
	animClock: number,
	refreshQueued: boolean,
	beltSegs: { BeltSegEntry },
	beltSpan: number,
	beltZMin: number,
	beltZMax: number,
	rollers: { PivotedGroupEntry },
	rollerSeen: { [Model]: boolean },
	segSeen: { [Model]: boolean },
	lightSeen: { [PointLight]: boolean },
	emitterSeen: { [ParticleEmitter]: boolean },
	core: PivotedGroupEntry?,
	runes: PivotedGroupEntry?,
	wingL: PivotedGroupEntry?,
	wingR: PivotedGroupEntry?,
	lights: { LightEntry },
	emitters: { EmitterEntry },
	conns: { RBXScriptConnection },
}

local tracked: { [Model]: TrackedTreadmill } = {}
local watchedModels: { [Model]: RBXScriptConnection } = {}

local function getKind(m: Model): ("CosmicPortal" | "TwinDragon")?
	if m.Name ~= "TreadmillVisual" then
		return nil
	end
	if m:GetAttribute("CosmicPortal") == true then
		return "CosmicPortal"
	elseif m:GetAttribute("TwinDragon") == true then
		return "TwinDragon"
	end
	return nil
end

local function makePivotedEntry(inst: Instance?, basePivot: CFrame): PivotedGroupEntry?
	if inst and inst:IsA("Model") then
		return {
			model = inst,
			restRelCF = basePivot:ToObjectSpace(inst:GetPivot()),
		}
	end
	return nil
end

local function refreshEntry(entry: TrackedTreadmill)
	local m = entry.model
	if not m.Parent then
		return
	end

	entry.scale = tonumber(m:GetAttribute("TreadScale")) or entry.scale

	if m:GetAttribute("ClientMeshesMounted") ~= true then
		local okMount, errMount = pcall(function()
			if entry.kind == "CosmicPortal" then
				CosmicPortalBuilder.MountClientMeshes(m)
			else
				TwinDragonBuilder.MountClientMeshes(m)
			end
		end)
		if not okMount then
			warn("[CustomTreadmillAnimator] MountClientMeshes failed:", errMount)
		end
	end

	local basePivot = m:GetPivot()

	if not entry.core then
		entry.core = makePivotedEntry(m:FindFirstChild("Core"), basePivot)
	end
	if not entry.runes then
		entry.runes = makePivotedEntry(m:FindFirstChild("Runes"), basePivot)
	end
	if not entry.wingL then
		entry.wingL = makePivotedEntry(m:FindFirstChild("Wing_L"), basePivot)
	end
	if not entry.wingR then
		entry.wingR = makePivotedEntry(m:FindFirstChild("Wing_R"), basePivot)
	end

	local arrowsFolder = m:FindFirstChild("BeltArrows")
	if arrowsFolder then
		local addedSeg = false
		for _, child in arrowsFolder:GetChildren() do
			if child:IsA("Model") and string.sub(child.Name, 1, 8) == "BeltSeg_" and not entry.segSeen[child] then
				entry.segSeen[child] = true
				local relCF = basePivot:ToObjectSpace(child:GetPivot())
				table.insert(entry.beltSegs, {
					model = child,
					restRelCF = relCF,
					restZ = relCF.Position.Z,
				})
				addedSeg = true
			end
		end
		if addedSeg and #entry.beltSegs >= 2 then
			local zMinRaw, zMaxRaw = math.huge, -math.huge
			for _, seg in entry.beltSegs do
				if seg.restZ < zMinRaw then zMinRaw = seg.restZ end
				if seg.restZ > zMaxRaw then zMaxRaw = seg.restZ end
			end
			local rawDist = math.max(0.1, zMaxRaw - zMinRaw)
			local segCount = #entry.beltSegs
			entry.beltSpan = rawDist * (segCount / (segCount - 1))
			local midZ = (zMinRaw + zMaxRaw) * 0.5
			entry.beltZMin = midZ - entry.beltSpan * 0.5
			entry.beltZMax = midZ + entry.beltSpan * 0.5
		end
	end

	local rollersFolder = m:FindFirstChild("Rollers")
	if rollersFolder then
		for _, rName in { "FrontRoller", "RearRoller" } do
			local rInst = rollersFolder:FindFirstChild(rName)
			if rInst and rInst:IsA("Model") and not entry.rollerSeen[rInst] then
				entry.rollerSeen[rInst] = true
				local re = makePivotedEntry(rInst, basePivot)
				if re then
					table.insert(entry.rollers, re)
				end
			end
		end
	end

	local vfxFolder = m:FindFirstChild("SpecialEffects")
	if vfxFolder then
		for _, d in vfxFolder:GetDescendants() do
			if d:IsA("PointLight") and not entry.lightSeen[d] then
				entry.lightSeen[d] = true
				table.insert(entry.lights, { light = d, baseBrightness = d.Brightness })
			elseif d:IsA("ParticleEmitter") and not entry.emitterSeen[d] then
				entry.emitterSeen[d] = true
				table.insert(entry.emitters, { emitter = d, baseRate = d.Rate })
			end
		end
	end
end

local function cleanupTracked(m: Model)
	local entry = tracked[m]
	if entry then
		for _, c in entry.conns do
			c:Disconnect()
		end
		tracked[m] = nil
	end
	local wc = watchedModels[m]
	if wc then
		wc:Disconnect()
		watchedModels[m] = nil
	end
end

local function registerTreadmill(m: Model)
	if tracked[m] or not m.Parent then
		return
	end
	local kind = getKind(m)
	if not kind then
		return
	end

	local wc = watchedModels[m]
	if wc then
		wc:Disconnect()
		watchedModels[m] = nil
	end

	local entry: TrackedTreadmill = {
		model = m,
		kind = kind,
		scale = tonumber(m:GetAttribute("TreadScale")) or 1,
		beltPhase = 0,
		rollerAngle = 0,
		animClock = 0,
		refreshQueued = false,
		beltSegs = {},
		beltSpan = 1,
		beltZMin = -1,
		beltZMax = 1,
		rollers = {},
		rollerSeen = {},
		segSeen = {},
		lightSeen = {},
		emitterSeen = {},
		core = nil,
		runes = nil,
		wingL = nil,
		wingR = nil,
		lights = {},
		emitters = {},
		conns = {},
	}
	tracked[m] = entry

	local function scheduleRefresh()
		if entry.refreshQueued or not tracked[m] then
			return
		end
		entry.refreshQueued = true
		task.defer(function()
			entry.refreshQueued = false
			if tracked[m] and m.Parent then
				refreshEntry(entry)
			end
		end)
	end

	-- Stream-safe: handle descendants arriving over multiple StreamingEnabled packets
	table.insert(entry.conns, m.DescendantAdded:Connect(function(desc)
		if desc:GetAttribute("_ClientMounted") == true then
			return
		end
		scheduleRefresh()
	end))
	table.insert(entry.conns, m.AttributeChanged:Connect(function(attrName)
		if attrName == "TreadScale" then
			entry.scale = tonumber(m:GetAttribute("TreadScale")) or entry.scale
		end
	end))

	refreshEntry(entry)
end

local function inspectCandidate(d: Instance)
	if not d:IsA("Model") or d.Name ~= "TreadmillVisual" then
		return
	end
	if getKind(d) then
		task.defer(registerTreadmill, d)
		return
	end
	-- Attribute may replicate slightly after the Model enters Workspace
	if not watchedModels[d] then
		watchedModels[d] = d.AttributeChanged:Connect(function()
			if getKind(d) then
				registerTreadmill(d)
			end
		end)
	end
end

local function findOwnerPlayer(m: Model): Player?
	local cur: Instance? = m.Parent
	while cur and cur ~= Workspace do
		local uid = cur:GetAttribute("OwnerUserId")
		if type(uid) == "number" and uid > 0 then
			return Players:GetPlayerByUserId(uid)
		end
		cur = cur.Parent
	end
	return nil
end

task.spawn(function()
	local gw = Workspace:WaitForChild("GameWorld", 15)
	local hub = if gw then gw:WaitForChild("SanctuaryHub", 15) else nil
	local plots = if hub then hub:WaitForChild("Plots", 15) else nil
	local watchRoot: Instance = plots or Workspace
	for _, d in watchRoot:GetDescendants() do
		inspectCandidate(d)
	end
	watchRoot.DescendantAdded:Connect(inspectCandidate)
	watchRoot.DescendantRemoving:Connect(function(d)
		if d:IsA("Model") and (tracked[d] or watchedModels[d]) then
			cleanupTracked(d)
		end
	end)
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

RunService.Heartbeat:Connect(function(dt: number)
	animAccum += dt
	local targetStep = if lowVFXMode then (1 / 15) else (1 / 30)
	if animAccum < targetStep then
		return
	end
	local stepDt = math.min(animAccum, 0.12)
	animAccum = 0
	local nowUnix = os.time()
	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else nil
	farTick = (farTick + 1) % 3

	for m, entry in tracked do
		if not m.Parent then
			cleanupTracked(m)
			continue
		end

		local basePivot = m:GetPivot()
		if camPos then
			local dist = (basePivot.Position - camPos).Magnitude
			if dist > MAX_ANIM_DIST then
				continue
			end
			if dist > FAR_ANIM_DIST and farTick ~= 0 then
				continue
			end
		end

		local ownerPlr = findOwnerPlayer(m)
		local isRunning = ownerPlr ~= nil
			and (
				(ownerPlr:GetAttribute("OnTreadmill") == true)
				or (ownerPlr == localPlayer and ownerPlr:GetAttribute("ClientOnTreadmill") == true)
			)
		if lowVFXMode and not isRunning then
			continue
		end
		local isBoosted = isRunning
			and ownerPlr ~= nil
			and ((tonumber(ownerPlr:GetAttribute("TreadmillBoostEndsAt")) or 0) > nowUnix)

		local animMult = if isBoosted then 2.2 elseif isRunning then 1.45 else 0.7
		entry.animClock += stepDt * animMult

		local t = entry.animClock

		-- Floating core bob + spin (both CosmicPortal & TwinDragon)
		if entry.core and entry.core.model.Parent then
			local bob = math.sin(t * 2.3) * 0.15 * entry.scale
			local spin = CFrame.Angles(0, t * 1.4, 0)
			entry.core.model:PivotTo(basePivot * entry.core.restRelCF * CFrame.new(0, bob, 0) * spin)
		end

		-- In-plane halo spin around exact tilted ring normal (CosmicPortal)
		if entry.runes and entry.runes.model.Parent then
			local orbit = CFrame.fromAxisAngle(RUNE_ORBIT_NORMAL, t * 0.75)
			entry.runes.model:PivotTo(basePivot * entry.runes.restRelCF * orbit)
		end

		-- Mechanical wings flap (TwinDragon)
		if entry.wingL and entry.wingL.model.Parent then
			local wave = math.sin(t * 2.5)
			local yaw = math.rad(if isRunning then 11 + wave * 7 else 4 + wave * 3)
			local roll = math.rad(if isRunning then wave * 5 else wave * 2)
			entry.wingL.model:PivotTo(basePivot * entry.wingL.restRelCF * CFrame.Angles(0, yaw, roll))
		end
		if entry.wingR and entry.wingR.model.Parent then
			local wave = math.sin(t * 2.5)
			local yaw = math.rad(if isRunning then 11 + wave * 7 else 4 + wave * 3)
			local roll = math.rad(if isRunning then wave * 5 else wave * 2)
			entry.wingR.model:PivotTo(basePivot * entry.wingR.restRelCF * CFrame.Angles(0, -yaw, -roll))
		end

		-- Belt arrows + rollers ONLY move while owner is actively running on the treadmill
		if isRunning then
			local beltSpeed = (if isBoosted then 11.5 else 6.8) * entry.scale
			entry.beltPhase = (entry.beltPhase + stepDt * beltSpeed) % entry.beltSpan
			for _, seg in entry.beltSegs do
				if seg.model.Parent then
					local shifted = seg.restZ - entry.beltPhase
					while shifted < entry.beltZMin do
						shifted += entry.beltSpan
					end
					while shifted >= entry.beltZMax do
						shifted -= entry.beltSpan
					end
					local dz = shifted - seg.restZ
					seg.model:PivotTo(basePivot * CFrame.new(0, 0, dz) * seg.restRelCF)
				end
			end

			entry.rollerAngle = (entry.rollerAngle + stepDt * (beltSpeed / (0.35 * entry.scale))) % (math.pi * 2)
			local rRot = CFrame.Angles(-entry.rollerAngle, 0, 0)
			for _, roller in entry.rollers do
				if roller.model.Parent then
					roller.model:PivotTo(basePivot * roller.restRelCF * rRot)
				end
			end
		end

		-- Dynamic VFX scaling
		local lightMult = if isBoosted then 2.1 elseif isRunning then 1.5 else 1.0
		local rateMult = if isBoosted then 3.2 elseif isRunning then 1.9 else 1.0
		local pulse = 1 + 0.1 * math.sin(t * 4.5)
		for _, le in entry.lights do
			if le.light.Parent then
				le.light.Brightness = le.baseBrightness * lightMult * pulse
			end
		end
		for _, ee in entry.emitters do
			if ee.emitter.Parent then
				ee.emitter.Rate = ee.baseRate * rateMult
			end
		end
	end
end)
