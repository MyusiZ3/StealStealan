--!strict
-- TrainingSystem.luau
-- Server-validated Treadmill Speed Training + Trail Multipliers + Dynamic WalkSpeed & Terrain Penalties

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(game.ReplicatedStorage.Config.GameConfig)
local BiomeConfig = require(game.ReplicatedStorage.Config.BiomeConfig)
local AnimalConfig = require(game.ReplicatedStorage.Config.AnimalConfig)
local TrailConfig = require(game.ReplicatedStorage.Config.TrailConfig)
local VehicleConfig = require(game.ReplicatedStorage.Config.VehicleConfig)
local FormatUtil = require(game.ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)

local DataService = require(script.Parent.Parent.Services.DataService)
local PlotService = require(script.Parent.Parent.Services.PlotService)
local PassManager = require(script.Parent.Parent.Services.PassManager)
local AdminService = require(script.Parent.Parent.Services.AdminService)
local MissionService = require(script.Parent.Parent.Services.MissionService)

local TrainingSystem = {}

type BubbleOffer = {
	token: string,
	mult: number,
	dur: number,
	expiresAt: number,
}

local treadmillCooldownUntil: { [number]: number } = {}
local treadmillEnteredAt: { [number]: number } = {}
local lastTreadmillFullSync: { [number]: number } = {}
local treadmillSyncDirty: { [number]: boolean } = {}
local bubbleBoostUntil: { [number]: number } = {}
local bubbleBoostMult: { [number]: number } = {}
local lastBubbleClaim: { [number]: number } = {}
local nextBubbleSpawnAt: { [number]: number } = {}
local activeBubbleOffer: { [number]: BubbleOffer } = {}

local TREADMILL_FULL_SYNC_INTERVAL = 4.0

local function getTrailSpeedMult(trailId: string): number
	for _, t in ipairs(TrailConfig) do
		if t.id == trailId then return t.speedMultiplier end
	end
	return 1.0
end

local function getVehicleDef(vehicleId: string)
	for _, v in ipairs(VehicleConfig) do
		if v.id == vehicleId then return v end
	end
	return VehicleConfig[1]
end

local function getMountedPetStats(player: Player, profile: any): (boolean, number, number, number)
	if player:GetAttribute("IsRidingVehicle") == true then
		return false, 1.0, 0, 1
	end
	local uid = tostring(player:GetAttribute("MountedAnimalUid") or "")
	if uid == "" then
		return false, 1.0, 0, 1
	end
	local animal = if profile and profile.inventoryAnimals then profile.inventoryAnimals[uid] else nil
	if animal then
		local mult, bonus = AnimalConfig.ComputeMountSpeedStats(animal.speciesId, animal.sizeRatio, animal.mutation)
		local spec = AnimalConfig.GetById(animal.speciesId)
		local rarityIdx = if spec then GameConfig.GetRarityTier(spec.rarity) else 1
		return true, mult, bonus, rarityIdx
	end
	-- Anti-dupe ghost mount cleanup: never fall back to stale attributes when pet was sold/merged
	DataService.ForceDismountIfMatches(player, uid)
	return false, 1.0, 0, 1
end

local function computeBaseAndTotalMultiplier(player: Player, profile: any): (number, number, number, number, number, number, number)
	local trailMult = getTrailSpeedMult(profile.equippedTrail)
	local passMult = PassManager.GetSpeedLadderMultiplier(player)
	local vipMult = if PassManager.OwnsPass(player, "VIP") then 1.5 else 1.0
	local potionMult = PassManager.GetPersonalSpeedMultiplier(player)
	local indexMult = 1.0
	if profile.zoneIndexBonusesClaimed.PineWoods then indexMult += 0.15 end
	if profile.zoneIndexBonusesClaimed.AlpinePeaks then indexMult += 0.50 end
	if profile.zoneIndexBonusesClaimed.VolcanicJungle then indexMult += 1.00 end
	local adminMult = AdminService.GetSpeedMultiplier()
	local bubbleMult = if os.clock() < (bubbleBoostUntil[player.UserId] or 0) then (bubbleBoostMult[player.UserId] or 3) else 1.0
	local permanentBaseMult = trailMult * passMult * vipMult * potionMult * indexMult * adminMult
	local baseMult = permanentBaseMult * bubbleMult
	local vehicleDef = getVehicleDef(profile.equippedVehicle)
	local onTread = player:GetAttribute("OnTreadmill") == true
	local ridingVehicle = (not onTread) and (player:GetAttribute("IsRidingVehicle") == true)
	local ridingPet, activeMountMult = false, 1.0
	if not onTread then
		ridingPet, activeMountMult = getMountedPetStats(player, profile)
	end
	local activeVehMult = if ridingVehicle then vehicleDef.speedMultiplier else 1.0
	local rideMult = if ridingVehicle then activeVehMult elseif ridingPet then activeMountMult else 1.0
	local totalMult = baseMult * rideMult
	local effectiveRunMult = permanentBaseMult * rideMult
	return baseMult, totalMult, activeVehMult, trailMult, activeMountMult, rideMult, effectiveRunMult
end

function TrainingSystem.ComputeSpeedMetrics(player: Player, profile: any): (number, number, number, number, number, number)
	local baseMult, totalMult, vehMult, trailMult, mountMult, _, effectiveRunMult = computeBaseAndTotalMultiplier(player, profile)
	local displayedSpeed = math.floor(profile.speedStat * effectiveRunMult + 0.5)
	local baseStep = GameConfig.GetTreadmillBaseStep(profile.treadmillLevel)
	-- Treadmill step gain strictly uses baseMult (NEVER Vehicle/Pet rideMult!)
	local stepGain = math.max(1, math.floor(baseStep * baseMult))
	player:SetAttribute("StepGainPerPulse", stepGain)
	player:SetAttribute("StepSpeedMultiplier", baseMult)
	return displayedSpeed, baseMult, totalMult, vehMult, trailMult, mountMult
end

local function computeSpeedGainPerPulse(player: Player): (number, number)
	local profile = DataService.GetProfile(player)
	if not profile then return 0, 1.0 end
	local base = GameConfig.GetTreadmillBaseStep(profile.treadmillLevel)
	local baseMult = computeBaseAndTotalMultiplier(player, profile)
	return base * baseMult, baseMult
end

function TrainingSystem.ComputeEffectiveWalkSpeed(player: Player, zPos: number): number
	if player:GetAttribute("FrozenByAdmin") then
		return 0
	end
	local stunnedUntil = tonumber(player:GetAttribute("StunnedUntil")) or 0
	if os.clock() < stunnedUntil then
		return 0
	end
	if player:GetAttribute("OnTreadmill") == true then
		return 0
	end
	if player:GetAttribute("SlowMode") == true then
		return GameConfig.SPEED.BASE_WALK_SPEED
	end
	local profile = DataService.GetProfile(player)
	if not profile then
		return GameConfig.SPEED.BASE_WALK_SPEED
	end
	local _, _, _, trailMult, _, _, effectiveRunMult = computeBaseAndTotalMultiplier(player, profile)
	local vehicleDef = getVehicleDef(profile.equippedVehicle)
	local ridingVehicle = player:GetAttribute("IsRidingVehicle") == true
	local ridingPet, _, mountWalkBonus, mountRarityIdx = getMountedPetStats(player, profile)
	local effectiveSpeedStat = profile.speedStat * effectiveRunMult

	-- Steeper log10 stat curve + scaled ride bonuses so higher Speed & higher Vehicle/Pet tiers feel distinctly faster!
	local statBonus = if effectiveSpeedStat > 0
		then math.log10(1 + effectiveSpeedStat) * GameConfig.SPEED.STAT_TO_WALKSPEED_LOG_SCALE
		else 0
	local trailWalkBonus = if trailMult > 1 then math.log10(trailMult) * 5.0 else 0
	local vehicleBonus = if ridingVehicle then (vehicleDef.baseSpeedBonus * 0.35) else 0
	local boostUntil = tonumber(player:GetAttribute("VehicleBoostUntil")) or 0
	local isBoosting = ridingVehicle and (vehicleDef.boostSpeedBonus ~= nil) and (Workspace:GetServerTimeNow() < boostUntil)
	local boostBonus = if isBoosting then (vehicleDef.boostSpeedBonus or 0) else 0
	local mountBonus = if ridingPet then (mountWalkBonus * 0.45) else 0
	local total = GameConfig.SPEED.BASE_WALK_SPEED + statBonus + trailWalkBonus + vehicleBonus + mountBonus + boostBonus

	-- Biome Speed Scaling (NO artificial slow once player meets/exceeds biome recommendedSpeed!
	-- Under-leveled players feel Zone Drag + scaled terrain resistance; mastered players get full speed + overdrive.)
	local biomeFactor = 1.0
	if zPos > GameConfig.WORLD.SAFE_ZONE_Z_MAX then
		for _, biome in ipairs(BiomeConfig) do
			if zPos >= biome.zStart and zPos <= biome.zEnd then
				biomeFactor = GameConfig.ComputeBiomeSpeedFactor(effectiveSpeedStat, biome.recommendedSpeed)
				total *= biomeFactor
				if effectiveSpeedStat < biome.recommendedSpeed and not (ridingVehicle and vehicleDef.ignoresTerrainPenalty) then
					-- Smoothly fades terrain penalty from full (1 decade below) to 0% as player approaches recommendedSpeed
					local ratio = math.max(1e-6, effectiveSpeedStat / math.max(1, biome.recommendedSpeed))
					local underFrac = math.clamp(-math.log10(ratio), 0, 1)
					total *= (1 - biome.speedPenalty * underFrac)
				end
				break
			end
		end
	end

	-- Dynamic Crate Carry Weight Penalty (scales with physical crate size + contained pet KG; higher-tier vehicles relieve weight!)
	local rawWeightPen = tonumber(player:GetAttribute("TowedCrateWeightPenalty")) or 0
	local appliedWeightPen = 0
	if rawWeightPen > 0 then
		local relief = if ridingVehicle
			then math.clamp((vehicleDef.tier - 1) * (GameConfig.SPEED.VEHICLE_TOW_RELIEF_PER_TIER or 0.07), 0, 0.42)
			elseif ridingPet then math.clamp((mountRarityIdx - 1) * 0.025, 0, 0.30)
			else 0
		appliedWeightPen = math.clamp(rawWeightPen * (1 - relief), 0, GameConfig.SPEED.MAX_TOW_WEIGHT_PENALTY or 0.45)
		total *= (1 - appliedWeightPen)
	end

	-- Tiered WalkSpeed ceiling: Foot (~198) < Pet Mount (208..288) < Vehicle Tier 1..7 (211..320) + Void Boost (+38)
	local tierCap = if ridingVehicle
		then GameConfig.ComputeTierWalkSpeedCap("Vehicle", vehicleDef.tier)
		elseif ridingPet then GameConfig.ComputeTierWalkSpeedCap("Pet", mountRarityIdx)
		else GameConfig.ComputeTierWalkSpeedCap("Foot", 1)
	local maxCap = tierCap + boostBonus
	total = math.min(maxCap, total)

	if player:GetAttribute("AdminSuperSpeed") == true then
		total = math.max(total, 180)
	end
	local finalSpd = math.max(6, total)

	-- Replicate rounded WalkSpeed, BiomeSpeedFactor, & AppliedCrateWeightPenalty only when changed (zero spam)
	local roundedWs = math.floor(finalSpd + 0.5)
	if player:GetAttribute("ActualWalkSpeed") ~= roundedWs then
		player:SetAttribute("ActualWalkSpeed", roundedWs)
	end
	local roundedFactor = math.floor(biomeFactor * 100 + 0.5) / 100
	if player:GetAttribute("BiomeSpeedFactor") ~= roundedFactor then
		player:SetAttribute("BiomeSpeedFactor", roundedFactor)
	end
	local roundedWeightPct = math.floor(appliedWeightPen * 100 + 0.5)
	if player:GetAttribute("AppliedCrateWeightPct") ~= roundedWeightPct then
		player:SetAttribute("AppliedCrateWeightPct", roundedWeightPct)
	end

	return finalSpd
end

local lastVehicleBoostAt: { [number]: number } = {}
local lastMovementStateAt: { [number]: number } = {}
local lastTreadmillStateAt: { [number]: number } = {}

function TrainingSystem.Init()
	DataService.RegisterSpeedMetricsGetter(TrainingSystem.ComputeSpeedMetrics)

	Players.PlayerRemoving:Connect(function(p)
		lastVehicleBoostAt[p.UserId] = nil
		lastMovementStateAt[p.UserId] = nil
		lastTreadmillStateAt[p.UserId] = nil
	end)

	Remotes.Get("SetMovementState").OnServerEvent:Connect(function(player, stateKey, stateVal)
		if typeof(stateKey) ~= "string" or typeof(stateVal) ~= "boolean" then
			return
		end
		local nowClk = os.clock()
		if nowClk - (lastMovementStateAt[player.UserId] or 0) < 0.15 then
			return
		end
		lastMovementStateAt[player.UserId] = nowClk
		if stateKey == "SlowMode" or stateKey == "IsRidingVehicle" then
			if (player:GetAttribute(stateKey) == true) == stateVal then
				return
			end
			local char = player.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if stateKey == "IsRidingVehicle" and stateVal == true then
				local stunnedUntil = tonumber(player:GetAttribute("StunnedUntil")) or 0
				if
					player:GetAttribute("OnTreadmill") == true
					or player:GetAttribute("FrozenByAdmin") == true
					or os.clock() < stunnedUntil
					or not hum
					or hum.Health <= 0
				then
					player:SetAttribute("IsRidingVehicle", false)
					player:SetAttribute("VehicleBoostUntil", 0)
					Remotes.Get("SpawnVehicle"):FireClient(player, false)
					return
				end
			end
			player:SetAttribute(stateKey, stateVal)
			if stateKey == "IsRidingVehicle" and stateVal == false then
				player:SetAttribute("VehicleBoostUntil", 0)
			elseif stateKey == "IsRidingVehicle" and stateVal == true then
				player:SetAttribute("MountedAnimalUid", "")
				player:SetAttribute("MountedAnimalId", "")
				player:SetAttribute("MountedAnimalMutation", "None")
				player:SetAttribute("MountedAnimalSize", 1)
				player:SetAttribute("MountedAnimalSpeedBonus", 0)
				player:SetAttribute("MountedAnimalSpeedMult", 1)
			end
			DataService.SyncProfile(player, true)
			PlotService.RefreshPlotBoardVisuals(player)
			if hum and root and root:IsA("BasePart") then
				hum.WalkSpeed = TrainingSystem.ComputeEffectiveWalkSpeed(player, root.Position.Z)
			end
		end
	end)

	Remotes.Get("VehicleBoost").OnServerEvent:Connect(function(player)
		local profile = DataService.GetProfile(player)
		if not profile then
			return
		end
		if player:GetAttribute("IsRidingVehicle") ~= true then
			return
		end
		local stunnedUntil = tonumber(player:GetAttribute("StunnedUntil")) or 0
		if
			player:GetAttribute("OnTreadmill") == true
			or player:GetAttribute("FrozenByAdmin") == true
			or os.clock() < stunnedUntil
		then
			return
		end
		local equippedId = profile.equippedVehicle
		if not (profile.ownedVehicles and profile.ownedVehicles[equippedId] == true) then
			return
		end
		local def = getVehicleDef(equippedId)
		local dur = def.boostDuration
		local cd = def.boostCooldown or 8.0
		if not dur or dur <= 0 then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local prev = lastVehicleBoostAt[player.UserId] or 0
		if (now - prev) < math.max(0.5, cd - 0.15) then
			return
		end
		lastVehicleBoostAt[player.UserId] = now
		local boostEnd = now + dur
		local nextSeq = (tonumber(player:GetAttribute("VehicleBoostSeq")) or 0) + 1
		player:SetAttribute("VehicleBoostUntil", boostEnd)
		player:SetAttribute("VehicleBoostCooldownEnd", now + cd)
		player:SetAttribute("VehicleBoostSeq", nextSeq)

		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hum and root and root:IsA("BasePart") then
			hum.WalkSpeed = TrainingSystem.ComputeEffectiveWalkSpeed(player, root.Position.Z)
		end

		task.delay(dur + 0.05, function()
			if not player.Parent then
				return
			end
			local curUntil = tonumber(player:GetAttribute("VehicleBoostUntil")) or 0
			if Workspace:GetServerTimeNow() >= curUntil - 0.02 then
				local c = player.Character
				local h = if c then c:FindFirstChildOfClass("Humanoid") else nil
				local r = if c then c:FindFirstChild("HumanoidRootPart") else nil
				if h and r and r:IsA("BasePart") then
					h.WalkSpeed = TrainingSystem.ComputeEffectiveWalkSpeed(player, r.Position.Z)
				end
			end
		end)
	end)

	Remotes.Get("TrainingTapOrb").OnServerEvent:Connect(function(player, mode, token)
		-- Server-authoritative Speed Bubble claim ONLY (reject all legacy/forged remote speed taps)
		if mode ~= "BubbleBoost" or typeof(token) ~= "string" or token == "" then
			return
		end
		if player:GetAttribute("OnTreadmill") ~= true then
			return
		end
		local now = os.clock()
		local uid = player.UserId
		local offer = activeBubbleOffer[uid]
		if not offer or offer.token ~= token or now > offer.expiresAt then
			return
		end
		if now - (lastBubbleClaim[uid] or 0) < 6.0 then
			return
		end
		-- Consume single-use server token atomically before applying server-rolled boost
		activeBubbleOffer[uid] = nil
		lastBubbleClaim[uid] = now
		local chosenMult = offer.mult
		local chosenDur = offer.dur
		bubbleBoostMult[uid] = chosenMult
		bubbleBoostUntil[uid] = now + chosenDur
		local expiresUnix = math.floor(workspace:GetServerTimeNow()) + chosenDur
		player:SetAttribute("TreadmillBoostMult", chosenMult)
		player:SetAttribute("TreadmillBoostEndsAt", expiresUnix)
		local profile = DataService.GetProfile(player)
		if profile then
			TrainingSystem.ComputeSpeedMetrics(player, profile)
		end
		DataService.SyncProfile(player, true)
		PlotService.RefreshPlotBoardVisuals(player)
	end)

	local function syncLightweightSpeedState(player: Player, profile: any)
		local displayedSpeed, baseMult, totalMult, vehMult, trailMult, mountMult = TrainingSystem.ComputeSpeedMetrics(player, profile)
		player:SetAttribute("RawSpeedStat", profile.speedStat)
		player:SetAttribute("EffectiveSpeedStat", displayedSpeed)
		player:SetAttribute("BaseSpeedMult", baseMult)
		player:SetAttribute("TotalSpeedMult", totalMult)
		player:SetAttribute("TrailSpeedMult", trailMult)
		player:SetAttribute("VehicleSpeedMult", vehMult)
		player:SetAttribute("MountSpeedMult", mountMult)
		local ls = player:FindFirstChild("leaderstats")
		local spd = if ls then ls:FindFirstChild("Speed") else nil
		if spd and spd:IsA("StringValue") then
			spd.Value = FormatUtil.Number(displayedSpeed)
		end
	end

	Remotes.Get("TreadmillState").OnServerEvent:Connect(function(player, wantsJoin)
		if typeof(wantsJoin) ~= "boolean" then return end
		local uid = player.UserId
		local nowClk = os.clock()
		if nowClk - (lastTreadmillStateAt[uid] or 0) < 0.25 then
			return
		end
		lastTreadmillStateAt[uid] = nowClk
		if not wantsJoin then
			treadmillEnteredAt[uid] = nil
			activeBubbleOffer[uid] = nil
			nextBubbleSpawnAt[uid] = nil
			player:SetAttribute("OnTreadmill", false)
			treadmillCooldownUntil[uid] = nowClk + 2.0
			Remotes.Get("TreadmillState"):FireClient(player, false, nil)
			if treadmillSyncDirty[uid] then
				treadmillSyncDirty[uid] = nil
				lastTreadmillFullSync[uid] = nowClk
				DataService.SyncProfile(player, true)
			end
		end
	end)

	-- Periodic check if player enters/stands on their Plot's TreadmillPad + update WalkSpeed
	local accum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		local doTrainingTick = accum >= 0.50
		if doTrainingTick then
			accum = 0
		end

		local now = os.clock()
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if hum and root and root:IsA("BasePart") then
				hum.WalkSpeed = TrainingSystem.ComputeEffectiveWalkSpeed(player, root.Position.Z)

				local plotIdx = PlotService.GetPlayerPlotIndex(player)
				local plotModel = if plotIdx then PlotService.GetPlotModel(plotIdx) else nil
				local treadPad = if plotModel then plotModel:FindFirstChild("TreadmillPad") else nil
				local treadAnchor = if plotModel then plotModel:FindFirstChild("TreadmillStandAnchor") else nil

				if treadPad and treadPad:IsA("BasePart") then
					local localOffset = treadPad.CFrame:PointToObjectSpace(root.Position)
					local inZone = math.abs(localOffset.X) <= (treadPad.Size.X * 0.5 + 1.0)
						and math.abs(localOffset.Z) <= (treadPad.Size.Z * 0.5 + 1.0)
						and math.abs(localOffset.Y) <= 9
					local inExitZone = math.abs(localOffset.X) <= (treadPad.Size.X * 0.5 + 3.0)
						and math.abs(localOffset.Z) <= (treadPad.Size.Z * 0.5 + 3.0)
						and math.abs(localOffset.Y) <= 12

					local isOn = player:GetAttribute("OnTreadmill") == true
					if not isOn and inZone and now >= (treadmillCooldownUntil[player.UserId] or 0) then
						local stunnedUntil = tonumber(player:GetAttribute("StunnedUntil")) or 0
						if now >= stunnedUntil then
							-- Set OnTreadmill BEFORE dismounting so client mount handler skips +0.8 hop-up!
							treadmillEnteredAt[player.UserId] = now
							player:SetAttribute("OnTreadmill", true)
							local dismountedOnEntry = false
							if player:GetAttribute("IsRidingVehicle") == true then
								player:SetAttribute("IsRidingVehicle", false)
								Remotes.Get("SpawnVehicle"):FireClient(player, false)
								dismountedOnEntry = true
							end
							if tostring(player:GetAttribute("MountedAnimalUid") or "") ~= "" then
								player:SetAttribute("MountedAnimalUid", "")
								player:SetAttribute("MountedAnimalId", "")
								player:SetAttribute("MountedAnimalMutation", "None")
								player:SetAttribute("MountedAnimalSize", 1)
								player:SetAttribute("MountedAnimalSpeedBonus", 0)
								player:SetAttribute("MountedAnimalSpeedMult", 1)
								dismountedOnEntry = true
							end
							if dismountedOnEntry then
								DataService.SyncProfile(player, true)
								PlotService.RefreshPlotBoardVisuals(player)
							end
							local snapCF = if treadAnchor and treadAnchor:IsA("BasePart")
								then treadAnchor.CFrame
								else (treadPad.CFrame * CFrame.new(0, 3.0, 0))
							local beltY = if treadAnchor then treadAnchor:GetAttribute("BeltSurfaceY") else nil
							activeBubbleOffer[player.UserId] = nil
							nextBubbleSpawnAt[player.UserId] = now + math.random(15, 22)
							Remotes.Get("TreadmillState"):FireClient(player, true, snapCF, beltY)
							isOn = true
						end
					elseif isOn and not inExitZone and (now - (treadmillEnteredAt[player.UserId] or 0)) >= 0.85 then
						treadmillEnteredAt[player.UserId] = nil
						activeBubbleOffer[player.UserId] = nil
						nextBubbleSpawnAt[player.UserId] = nil
						treadmillCooldownUntil[player.UserId] = now + 2.0
						player:SetAttribute("OnTreadmill", false)
						Remotes.Get("TreadmillState"):FireClient(player, false, nil)
						isOn = false
						if treadmillSyncDirty[player.UserId] then
							treadmillSyncDirty[player.UserId] = nil
							lastTreadmillFullSync[player.UserId] = now
							DataService.SyncProfile(player, true)
						end
					end

					if isOn then
						local uid = player.UserId
						local curOffer = activeBubbleOffer[uid]
						if curOffer and now > curOffer.expiresAt then
							activeBubbleOffer[uid] = nil
							curOffer = nil
						end
						local nextAt = nextBubbleSpawnAt[uid]
						if nextAt and now >= nextAt and not curOffer then
							nextBubbleSpawnAt[uid] = now + math.random(10, 16)
							local chosenMult = ({ 2, 3, 4 })[math.random(1, 3)]
							local chosenDur = math.random(4, 5)
							local token = HttpService:GenerateGUID(false)
							activeBubbleOffer[uid] = {
								token = token,
								mult = chosenMult,
								dur = chosenDur,
								expiresAt = now + 6.5,
							}
							Remotes.Get("TrainingTapOrb"):FireClient(player, "SpawnBubble", token, chosenMult, chosenDur)
						end
					end

					if doTrainingTick and isOn then
						local profile = DataService.GetProfile(player)
						if profile then
							local rawGain, totalMult = computeSpeedGainPerPulse(player)
							local gain = math.max(1, math.floor(rawGain))
							profile.speedStat += gain
							MissionService.RecordProgress(player, "treadmill", 1, true)
							syncLightweightSpeedState(player, profile)
							Remotes.Get("TrainingPulse"):FireClient(player, gain, totalMult, true)
							if now - (lastTreadmillFullSync[player.UserId] or 0) >= TREADMILL_FULL_SYNC_INTERVAL then
								lastTreadmillFullSync[player.UserId] = now
								treadmillSyncDirty[player.UserId] = nil
								DataService.SyncProfile(player, true)
							else
								treadmillSyncDirty[player.UserId] = true
							end
						end
					end
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		local uid = player.UserId
		treadmillCooldownUntil[uid] = nil
		treadmillEnteredAt[uid] = nil
		lastTreadmillFullSync[uid] = nil
		treadmillSyncDirty[uid] = nil
		bubbleBoostUntil[uid] = nil
		bubbleBoostMult[uid] = nil
		lastBubbleClaim[uid] = nil
		nextBubbleSpawnAt[uid] = nil
		activeBubbleOffer[uid] = nil
	end)
end

return TrainingSystem
