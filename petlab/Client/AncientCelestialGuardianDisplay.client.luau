--!strict
-- AncientCelestialGuardianDisplay.client.luau
-- Drives all 7 articulated animation states for AncientCelestialGuardian_Showcase in PetLab_Showroom:
-- Idle, Walk, Run, Mount, Treadmill, Spawn, Capture (auto-cycles every 4s or via E prompt).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Exhibit = require(ReplicatedStorage:WaitForChild("PetLab"):WaitForChild("AncientCelestialGuardianExhibit"))

local STATES = { "Idle", "Walk", "Run", "Mount", "Treadmill", "Spawn", "Capture" }
local STATE_DURATION = 4.0

-- Exact Roblox-space Halo normal (Blender Rx(+32) * (0,1,0) mapped via (x, z, -y))
local HALO_NORMAL = Vector3.new(0, 0.529919, -0.848048).Unit

type Rig = {
	model: Model,
	baseOrigin: CFrame,
	torsoRest: CFrame,
	torsoToChild: { [string]: CFrame },
	headToChild: { [string]: CFrame },
	tail1ToTail2: CFrame,
	bones: { [string]: Model },
	portalDisc: BasePart?,
	portalRim: BasePart?,
	spawnEmitter: ParticleEmitter?,
	coreLight: PointLight?,
	corePulse: ParticleEmitter?,
	runTrail: ParticleEmitter?,
	stateLabel: TextLabel?,
	stateIdx: number,
	stateClock: number,
	totalClock: number,
	autoCycle: boolean,
}

local activeRigs: { [Model]: Rig } = {}

local function register(inst: Instance)
	if not inst:IsA("Model") or not inst:GetAttribute("AncientCelestialGuardian") or activeRigs[inst] then
		return
	end

	pcall(function()
		Exhibit.MountClientMeshes(inst)
	end)

	local baseOrigin = inst:GetPivot()
	local boneNames = {
		"Torso", "ChestCore", "Head", "Jaw", "Halo", "Shards",
		"Wing_L", "Wing_R", "Leg_FL", "Leg_FR", "Leg_BL", "Leg_BR", "Tail_1", "Tail_2",
	}
	local bones: { [string]: Model } = {}
	for _, bn in boneNames do
		local b = inst:FindFirstChild(bn)
		if b and b:IsA("Model") then
			bones[bn] = b
		end
	end

	local torso = bones.Torso
	local head = bones.Head
	local tail1 = bones.Tail_1
	if not torso then
		return
	end

	local torsoCF = torso:GetPivot()
	local torsoRest = baseOrigin:ToObjectSpace(torsoCF)
	local torsoToChild: { [string]: CFrame } = {}
	for _, bn in { "ChestCore", "Head", "Wing_L", "Wing_R", "Leg_FL", "Leg_FR", "Leg_BL", "Leg_BR", "Tail_1" } do
		if bones[bn] then
			torsoToChild[bn] = torsoCF:ToObjectSpace(bones[bn]:GetPivot())
		end
	end

	local headToChild: { [string]: CFrame } = {}
	if head then
		local hCF = head:GetPivot()
		for _, bn in { "Jaw", "Halo", "Shards" } do
			if bones[bn] then
				headToChild[bn] = hCF:ToObjectSpace(bones[bn]:GetPivot())
			end
		end
	end

	local tail1ToTail2 = if (tail1 and bones.Tail_2) then tail1:GetPivot():ToObjectSpace(bones.Tail_2:GetPivot()) else CFrame.identity

	local sf = inst:FindFirstChild("SpecialEffects")
	local portalModel = if sf then sf:FindFirstChild("CosmicSpawnPortal") else nil
	local portalDisc = if portalModel then portalModel:FindFirstChild("PortalDisc") :: BasePart? else nil
	local portalRim = if portalModel then portalModel:FindFirstChild("PortalRim") :: BasePart? else nil
	local spawnEmitter = if portalDisc then portalDisc:FindFirstChild("SpawnMagicBurst") :: ParticleEmitter? else nil
	local coreAnchor = if sf then sf:FindFirstChild("CoreVFXAnchor") else nil
	local coreLight = if coreAnchor then coreAnchor:FindFirstChild("CoreLight") :: PointLight? else nil
	local corePulse = if coreAnchor then coreAnchor:FindFirstChild("EnergyPulse") :: ParticleEmitter? else nil
	local trailAnchor = if sf then sf:FindFirstChild("RunTrailAnchor") else nil
	local runTrail = if trailAnchor then trailAnchor:FindFirstChild("CosmicRunTrail") :: ParticleEmitter? else nil
	local plaqueAnchor = if sf then sf:FindFirstChild("StatePlaqueAnchor") else nil
	local bb = if plaqueAnchor then plaqueAnchor:FindFirstChild("DragonStateBillboard") else nil
	local stateLabel = if bb then bb:FindFirstChild("StateLabel") :: TextLabel? else nil

	local rig: Rig = {
		model = inst,
		baseOrigin = baseOrigin,
		torsoRest = torsoRest,
		torsoToChild = torsoToChild,
		headToChild = headToChild,
		tail1ToTail2 = tail1ToTail2,
		bones = bones,
		portalDisc = portalDisc,
		portalRim = portalRim,
		spawnEmitter = spawnEmitter,
		coreLight = coreLight,
		corePulse = corePulse,
		runTrail = runTrail,
		stateLabel = stateLabel,
		stateIdx = 1,
		stateClock = 0,
		totalClock = 0,
		autoCycle = true,
	}
	activeRigs[inst] = rig

	local prompt = if coreAnchor then coreAnchor:FindFirstChild("CycleAnimPrompt") else nil
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function()
			rig.autoCycle = false
			rig.stateIdx = (rig.stateIdx % #STATES) + 1
			rig.stateClock = 0
		end)
	end

	inst.AncestryChanged:Connect(function(_, parent)
		if not parent then
			activeRigs[inst] = nil
		end
	end)
end

for _, d in Workspace:GetDescendants() do
	if d:IsA("Model") and d:GetAttribute("AncientCelestialGuardian") then
		task.defer(register, d)
	end
end
Workspace.DescendantAdded:Connect(function(d)
	if d:IsA("Model") and d:GetAttribute("AncientCelestialGuardian") then
		task.defer(register, d)
	end
end)

RunService.Heartbeat:Connect(function(dt: number)
	local step = math.min(dt, 0.1)

	for m, rig in activeRigs do
		if not m.Parent then
			activeRigs[m] = nil
			continue
		end

		rig.totalClock += step
		rig.stateClock += step
		if rig.autoCycle and rig.stateClock >= STATE_DURATION then
			rig.stateClock = 0
			rig.stateIdx = (rig.stateIdx % #STATES) + 1
		end

		local state = STATES[rig.stateIdx]
		local t = rig.totalClock
		local st = rig.stateClock

		if rig.stateLabel then
			local modeTxt = if rig.autoCycle then "AUTO" else "LOCKED"
			rig.stateLabel.Text = string.format("STATE: %s [%s • E Next]", string.upper(state), modeTxt)
		end

		-- Compute per-bone deltas for each of the 7 requested animation states
		local dTorso = CFrame.identity
		local dCore = CFrame.identity
		local dHead = CFrame.identity
		local dJaw = CFrame.identity
		local dHalo = CFrame.fromAxisAngle(HALO_NORMAL, t * 1.15)
		local dShards = CFrame.fromAxisAngle(HALO_NORMAL, -t * 1.65)
		local dWingL = CFrame.identity
		local dWingR = CFrame.identity
		local dFL, dFR, dBL, dBR = CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity
		local dTail1, dTail2 = CFrame.identity, CFrame.identity

		local lightBright = 1.6
		local pulseRate = 10
		local trailRate = 0
		local spawnRate = 0
		local portalAlpha = 1.0

		if state == "Idle" then
			-- Bernapas, ekor bergoyang, halo berputar
			local breath = math.sin(t * 2.2)
			dTorso = CFrame.new(0, breath * 0.06, 0) * CFrame.Angles(math.rad(breath * 1.5), 0, 0)
			dCore = CFrame.new(0, 0, -math.max(0, breath) * 0.04)
			dHead = CFrame.Angles(math.rad(breath * 2.2), math.rad(math.sin(t * 0.9) * 5), 0)
			dJaw = CFrame.Angles(math.rad(math.max(0, breath) * 3.5), 0, 0)
			dTail1 = CFrame.Angles(math.rad(breath * 3), math.rad(math.sin(t * 1.8) * 9), 0)
			dTail2 = CFrame.Angles(math.rad(math.cos(t * 1.8) * 5), math.rad(math.sin(t * 1.8 - 0.8) * 14), 0)
			local wFlap = math.rad(3 + math.sin(t * 2.0) * 4)
			dWingL = CFrame.Angles(0, wFlap, wFlap * 0.4)
			dWingR = CFrame.Angles(0, -wFlap, -wFlap * 0.4)

		elseif state == "Walk" then
			-- Gerakan empat kaki (alternating diagonal gait)
			local g = t * 5.2
			local sFL = math.sin(g)
			local sFR = math.sin(g + math.pi)
			local sBL = math.sin(g + math.pi)
			local sBR = math.sin(g)
			dTorso = CFrame.new(0, math.abs(math.cos(g)) * 0.09, 0) * CFrame.Angles(0, 0, math.rad(sFL * 2.2))
			dHead = CFrame.Angles(math.rad(math.sin(g * 2) * 3.5), math.rad(-sFL * 3.5), 0)
			dFL = CFrame.new(0, math.max(0, math.cos(g)) * 0.14, 0) * CFrame.Angles(math.rad(sFL * 26), 0, 0)
			dFR = CFrame.new(0, math.max(0, math.cos(g + math.pi)) * 0.14, 0) * CFrame.Angles(math.rad(sFR * 26), 0, 0)
			dBL = CFrame.new(0, math.max(0, math.cos(g + math.pi)) * 0.14, 0) * CFrame.Angles(math.rad(sBL * 26), 0, 0)
			dBR = CFrame.new(0, math.max(0, math.cos(g)) * 0.14, 0) * CFrame.Angles(math.rad(sBR * 26), 0, 0)
			dTail1 = CFrame.Angles(0, math.rad(math.sin(g) * 11), 0)
			dTail2 = CFrame.Angles(0, math.rad(math.sin(g - 0.7) * 15), 0)
			local wWalk = math.rad(6 + math.sin(g * 2) * 4)
			dWingL = CFrame.Angles(0, wWalk, 0)
			dWingR = CFrame.Angles(0, -wWalk, 0)

		elseif state == "Run" then
			-- Berlari kencang dengan jejak energi ungu
			local g = t * 10.5
			local front = math.sin(g)
			local back = math.sin(g + 0.55)
			dTorso = CFrame.new(0, math.abs(math.sin(g)) * 0.22, 0) * CFrame.Angles(math.rad(math.cos(g) * 7), 0, 0)
			dHead = CFrame.Angles(math.rad(-4 + math.cos(g) * 5), 0, 0)
			dFL = CFrame.new(0, math.max(0, math.cos(g)) * 0.24, 0) * CFrame.Angles(math.rad(front * 38), 0, 0)
			dFR = CFrame.new(0, math.max(0, math.cos(g + 0.35)) * 0.24, 0) * CFrame.Angles(math.rad(math.sin(g + 0.35) * 38), 0, 0)
			dBL = CFrame.new(0, math.max(0, math.cos(g + math.pi)) * 0.24, 0) * CFrame.Angles(math.rad(-back * 38), 0, 0)
			dBR = CFrame.new(0, math.max(0, math.cos(g + math.pi + 0.35)) * 0.24, 0) * CFrame.Angles(math.rad(-math.sin(g + 0.35) * 38), 0, 0)
			dTail1 = CFrame.Angles(math.rad(-8 + math.sin(g) * 8), math.rad(math.sin(g * 0.5) * 8), 0)
			dTail2 = CFrame.Angles(math.rad(math.cos(g) * 10), 0, 0)
			local wRun = math.rad(14 + math.sin(g) * 10)
			dWingL = CFrame.Angles(0, wRun, math.rad(8))
			dWingR = CFrame.Angles(0, -wRun, math.rad(-8))
			dHalo = CFrame.fromAxisAngle(HALO_NORMAL, t * 2.4)
			dShards = CFrame.fromAxisAngle(HALO_NORMAL, -t * 3.0)
			lightBright = 2.4
			pulseRate = 22
			trailRate = 32

		elseif state == "Mount" then
			-- Sayap sedikit terbuka, gagah siap ditunggangi
			local breath = math.sin(t * 2.4)
			dTorso = CFrame.new(0, breath * 0.05, 0)
			dHead = CFrame.Angles(math.rad(4 + breath * 2), math.rad(math.sin(t * 0.8) * 6), 0)
			local wSpreadYaw = math.rad(-14 + math.sin(t * 2.2) * 3)
			local wSpreadRoll = math.rad(-10 - math.sin(t * 2.2) * 2)
			dWingL = CFrame.Angles(0, wSpreadYaw, wSpreadRoll)
			dWingR = CFrame.Angles(0, -wSpreadYaw, -wSpreadRoll)
			dTail1 = CFrame.Angles(math.rad(4), math.rad(math.sin(t * 1.4) * 7), 0)
			dTail2 = CFrame.Angles(math.rad(6), math.rad(math.sin(t * 1.4 - 0.6) * 10), 0)
			lightBright = 2.0
			pulseRate = 16

		elseif state == "Treadmill" then
			-- Running loop cepat dengan sayap terlipat rapat
			local g = t * 12.0
			local sFL = math.sin(g)
			local sFR = math.sin(g + math.pi)
			dTorso = CFrame.new(0, math.abs(math.cos(g)) * 0.12, 0) * CFrame.Angles(math.rad(3), 0, 0)
			dHead = CFrame.Angles(math.rad(-3 + math.sin(g * 2) * 2.5), 0, 0)
			dFL = CFrame.new(0, math.max(0, math.cos(g)) * 0.20, 0) * CFrame.Angles(math.rad(sFL * 34), 0, 0)
			dFR = CFrame.new(0, math.max(0, math.cos(g + math.pi)) * 0.20, 0) * CFrame.Angles(math.rad(sFR * 34), 0, 0)
			dBL = CFrame.new(0, math.max(0, math.cos(g + math.pi)) * 0.20, 0) * CFrame.Angles(math.rad(sFR * 34), 0, 0)
			dBR = CFrame.new(0, math.max(0, math.cos(g)) * 0.20, 0) * CFrame.Angles(math.rad(sFL * 34), 0, 0)
			-- Folded wings tucked sleekly back
			dWingL = CFrame.Angles(math.rad(-8), math.rad(28), math.rad(22))
			dWingR = CFrame.Angles(math.rad(-8), math.rad(-28), math.rad(-22))
			dTail1 = CFrame.Angles(math.rad(-4), math.rad(math.sin(g) * 6), 0)
			dTail2 = CFrame.Angles(0, math.rad(math.sin(g - 0.5) * 9), 0)
			dHalo = CFrame.fromAxisAngle(HALO_NORMAL, t * 2.8)
			dShards = CFrame.fromAxisAngle(HALO_NORMAL, -t * 3.4)
			lightBright = 2.3
			pulseRate = 18
			trailRate = 24

		elseif state == "Spawn" then
			-- Portal kosmik muncul dari tanah + partikel magis naik saat naga turun mendarat
			local prog = math.clamp(st / 2.2, 0, 1)
			local lift = (1 - prog) * 2.4
			portalAlpha = if prog < 0.85 then 0.22 else (0.22 + (prog - 0.85) / 0.15 * 0.78)
			spawnRate = if prog < 0.85 then 45 else 10
			lightBright = 3.2 - prog * 1.0
			pulseRate = 28
			dTorso = CFrame.new(0, lift, 0) * CFrame.Angles(math.rad((1 - prog) * -12), 0, 0)
			local wOpen = math.rad(-20 * (1 - prog) + math.sin(t * 6) * 12 * (1 - prog))
			dWingL = CFrame.Angles(0, wOpen, wOpen * 0.6)
			dWingR = CFrame.Angles(0, -wOpen, -wOpen * 0.6)
			dHead = CFrame.Angles(math.rad(14 * (1 - prog)), 0, 0)
			dJaw = CFrame.Angles(math.rad(18 * (1 - prog)), 0, 0)
			dHalo = CFrame.fromAxisAngle(HALO_NORMAL, t * 3.8)
			dShards = CFrame.fromAxisAngle(HALO_NORMAL, -t * 4.5)

		elseif state == "Capture" then
			-- Perlawanan sengit, rahang mengaum, sayap mengibas defensif, dan denyut energi
			local thrash = math.sin(t * 14.0)
			local pulse = 0.5 + 0.5 * math.sin(t * 9.0)
			dTorso = CFrame.new(thrash * 0.08, math.abs(math.cos(t * 10)) * 0.12, 0) * CFrame.Angles(math.rad(-8), math.rad(thrash * 6), math.rad(thrash * 5))
			dHead = CFrame.Angles(math.rad(10 + math.sin(t * 11) * 9), math.rad(-thrash * 18), math.rad(thrash * 8))
			dJaw = CFrame.Angles(math.rad(18 + math.sin(t * 16) * 14), 0, 0)
			local flap = math.rad(-14 + math.sin(t * 15) * 16)
			dWingL = CFrame.Angles(0, flap, flap * 0.5)
			dWingR = CFrame.Angles(0, -flap, -flap * 0.5)
			dFL = CFrame.Angles(math.rad(-16), 0, math.rad(-10))
			dFR = CFrame.Angles(math.rad(-16), 0, math.rad(10))
			dBL = CFrame.Angles(math.rad(14), 0, math.rad(-8))
			dBR = CFrame.Angles(math.rad(14), 0, math.rad(8))
			dTail1 = CFrame.Angles(math.rad(8), math.rad(-thrash * 18), 0)
			dTail2 = CFrame.Angles(math.rad(12), math.rad(-thrash * 24), 0)
			dCore = CFrame.new(0, 0, -pulse * 0.08)
			lightBright = 1.6 + pulse * 2.8
			pulseRate = math.floor(16 + pulse * 36)
		end

		-- Apply hierarchical transforms cleanly
		local torsoCF = rig.baseOrigin * rig.torsoRest * dTorso
		rig.bones.Torso:PivotTo(torsoCF)

		local childDeltas: { [string]: CFrame } = {
			ChestCore = dCore,
			Head = dHead,
			Wing_L = dWingL,
			Wing_R = dWingR,
			Leg_FL = dFL,
			Leg_FR = dFR,
			Leg_BL = dBL,
			Leg_BR = dBR,
			Tail_1 = dTail1,
		}
		for bn, dCF in childDeltas do
			local b = rig.bones[bn]
			local rel = rig.torsoToChild[bn]
			if b and rel then
				b:PivotTo(torsoCF * rel * dCF)
			end
		end

		local headCF = if rig.bones.Head and rig.torsoToChild.Head then torsoCF * rig.torsoToChild.Head * dHead else torsoCF
		local headChildren: { [string]: CFrame } = {
			Jaw = dJaw,
			Halo = dHalo,
			Shards = dShards,
		}
		for bn, dCF in headChildren do
			local b = rig.bones[bn]
			local rel = rig.headToChild[bn]
			if b and rel then
				b:PivotTo(headCF * rel * dCF)
			end
		end

		if rig.bones.Tail_2 and rig.torsoToChild.Tail_1 then
			local t1CF = torsoCF * rig.torsoToChild.Tail_1 * dTail1
			rig.bones.Tail_2:PivotTo(t1CF * rig.tail1ToTail2 * dTail2)
		end

		-- Apply dynamic VFX intensities & portal visuals
		if rig.portalDisc then
			rig.portalDisc.Transparency = portalAlpha
			rig.portalDisc.CFrame = rig.baseOrigin * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, t * 2.5, math.pi * 0.5)
		end
		if rig.portalRim then
			rig.portalRim.Transparency = portalAlpha
			rig.portalRim.CFrame = rig.baseOrigin * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, -t * 1.8, math.pi * 0.5)
		end
		if rig.spawnEmitter then rig.spawnEmitter.Rate = spawnRate end
		if rig.coreLight then rig.coreLight.Brightness = lightBright end
		if rig.corePulse then rig.corePulse.Rate = pulseRate end
		if rig.runTrail then rig.runTrail.Rate = trailRate end
	end
end)
