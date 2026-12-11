--!strict
-- PlotService.luau
-- Manages 6 Open-Pen Roaming Plots, Passive Income/sec (Size + Mutation + Multipliers),
-- Pen Capacity Upgrades (8->20), Crate Delivery/Unboxing, and Animal Index Registration.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Types = require(game.ReplicatedStorage.Shared.Types)
local GameConfig = require(game.ReplicatedStorage.Config.GameConfig)
local MissionConfig = require(game.ReplicatedStorage.Config.MissionConfig)
local AnimalConfig = require(game.ReplicatedStorage.Config.AnimalConfig)
local TrailConfig = require(game.ReplicatedStorage.Config.TrailConfig)
local VehicleConfig = require(game.ReplicatedStorage.Config.VehicleConfig)
local FormatUtil = require(game.ReplicatedStorage.Modules.FormatUtil)
local PlotVisualBuilder = require(game.ReplicatedStorage.Modules.PlotVisualBuilder)
local PlotPrefabSystem = require(game.ReplicatedStorage.Modules.PlotPrefabSystem)
local VoxelCashStorageBuilder = require(game.ReplicatedStorage.Modules.VoxelCashStorageBuilder)
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)

local DataService = require(script.Parent.DataService)
local BadgeAwardService = require(script.Parent.BadgeAwardService)
local TutorialService = require(script.Parent.TutorialService)
local PassManager = require(script.Parent.PassManager)
local AnalyticsTracker = require(script.Parent.AnalyticsTracker)

local PlotService = {}

local plotOwners: { [number]: Player? } = {} -- plotIndex (1..6) -> Player
local playerPlots: { [number]: number } = {} -- userId -> plotIndex

local onHatchCallback: ((Player) -> ())? = nil
function PlotService.RegisterOnHatchCallback(cb: (Player) -> ())
	onHatchCallback = cb
end

-- Live event hooks injected by AdminService to avoid circular dependency
local liveGetters = {
	getCashMultiplier = function(): number return 1.0 end,
	getMutationLuckMultiplier = function(): number return 1.0 end,
	getGiantSizeMultiplier = function(): number return 1.0 end,
	isInstantUnbox = function(_player: Player): boolean return false end,
	getMutationWeightOverrides = function(): { [string]: number }? return nil end,
	getForcedWildMutation = function(): string? return nil end,
	getSizeBracketOverrides = function(): { [string]: number }? return nil end,
	getMaxCrateSize = function(): number return 4.80 end,
}

local penDropHandler: ((Player) -> ())? = nil
local lastCashClaimTick: { [number]: number } = {}
local lastPlotRemoteAt: { [number]: number } = {}
local lastAllPlotsBroadcastAt = 0
local allPlotsBroadcastScheduled = false
local allPlotsBroadcastSeq = 0
local ALL_PLOTS_BROADCAST_INTERVAL = 0.12
local HARD_MAX_CRATE_INVENTORY = 450

local function checkPlotRateLimit(player: Player, minInterval: number): boolean
	local uid = player.UserId
	local now = os.clock()
	if now - (lastPlotRemoteAt[uid] or 0) < minInterval then
		return false
	end
	lastPlotRemoteAt[uid] = now
	return true
end

local function countMapEntries(tbl: any): number
	if type(tbl) ~= "table" then
		return 0
	end
	local c = 0
	for _ in pairs(tbl) do
		c += 1
	end
	return c
end

function PlotService.RegisterLiveGetters(getters: typeof(liveGetters))
	liveGetters = getters
end

function PlotService.RegisterPenDropHandler(fn: (Player) -> ())
	penDropHandler = fn
end

local function getPlotsFolder(): Folder?
	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local plots = if hub then hub:FindFirstChild("Plots") else nil
	return plots :: Folder?
end

function PlotService.GetPlotModel(plotIndex: number): Model?
	local folder = getPlotsFolder()
	if not folder then
		return nil
	end
	local m = folder:FindFirstChild("Plot_" .. tostring(plotIndex))
	return if m and m:IsA("Model") then m else nil
end

function PlotService.GetPlayerPlotIndex(player: Player): number?
	return playerPlots[player.UserId]
end

function PlotService.GetPlotSpawnCFrame(plotIndex: number): CFrame?
	local model = PlotService.GetPlotModel(plotIndex)
	if not model then
		return nil
	end
	local base = model.PrimaryPart or model:FindFirstChild("PlotBase")
	if not base or not base:IsA("BasePart") then
		return nil
	end
	local plotCF = base.CFrame
	local spawnPos = (plotCF * CFrame.new(0, 4.5, -24)).Position
	local lookAtPos = (plotCF * CFrame.new(0, 4.5, -48)).Position
	return CFrame.lookAt(spawnPos, lookAtPos)
end

function PlotService.TeleportPlayerToPlot(player: Player)
	local idx = playerPlots[player.UserId]
	if not idx then
		return
	end
	local cf = PlotService.GetPlotSpawnCFrame(idx)
	local char = player.Character
	if cf and char then
		task.spawn(function()
			pcall(function()
				player:RequestStreamAroundAsync(cf.Position, 2.5)
			end)
			if player.Parent and player.Character == char and char.Parent then
				local hrp = char:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					hrp.AssemblyLinearVelocity = Vector3.zero
				end
				char:PivotTo(cf)
			end
		end)
	end
end

function PlotService.GetMaxPenCapacity(player: Player, profile: Types.PlayerProfileSchema): number
	local maxCap = GameConfig.PEN.MAX_CAPACITY_FREE
	if PassManager.OwnsPass(player, "ExtraZooCapacity") then
		maxCap += GameConfig.PEN.MAX_CAPACITY_PASS_BONUS
	end
	-- Add Savanna Index bonus if completed
	if profile.zoneIndexBonusesClaimed.SavannaCamp then
		maxCap += 1
	end
	return maxCap
end

function PlotService.EnforcePenCapacityLimit(_player: Player, profile: Types.PlayerProfileSchema): number
	local allowedCap = math.max(1, math.floor(tonumber(profile.penCapacity) or GameConfig.PEN.STARTING_CAPACITY))
	local validList: { { uid: string, income: number, origIdx: number } } = {}
	local seen: { [string]: boolean } = {}
	for idx, uid in ipairs(profile.roamingAnimalUids) do
		local animal = profile.inventoryAnimals[uid]
		if animal and not seen[uid] then
			seen[uid] = true
			table.insert(validList, {
				uid = uid,
				income = AnimalConfig.ComputeIncomePerSec(animal),
				origIdx = idx,
			})
		end
	end

	if #validList <= allowedCap then
		if #validList ~= #profile.roamingAnimalUids then
			local cleaned: { string } = {}
			for _, item in ipairs(validList) do
				table.insert(cleaned, item.uid)
			end
			profile.roamingAnimalUids = cleaned
		end
		return 0
	end

	-- Keep the top `allowedCap` highest cash/s pets; excess lowest-cash pets return to backpack cleanly
	table.sort(validList, function(a, b)
		if math.abs(a.income - b.income) > 0.0001 then
			return a.income > b.income
		end
		return a.origIdx < b.origIdx
	end)

	local keepSet: { [string]: boolean } = {}
	for i = 1, allowedCap do
		keepSet[validList[i].uid] = true
	end

	local nextRoaming: { string } = {}
	for _, uid in ipairs(profile.roamingAnimalUids) do
		if keepSet[uid] then
			table.insert(nextRoaming, uid)
			keepSet[uid] = nil
		end
	end

	profile.roamingAnimalUids = nextRoaming
	return #validList - allowedCap
end

function PlotService.GetMaxInventoryCapacity(player: Player): number
	local maxInv = GameConfig.PEN.MAX_INVENTORY_FREE
	if PassManager.OwnsPass(player, "ExtraZooCapacity") then
		maxInv += GameConfig.PEN.MAX_INVENTORY_PASS_BONUS
	end
	return maxInv
end

function PlotService.GetPetInventoryCount(player: Player): number
	local profile = DataService.GetProfile(player)
	if not profile then
		return 0
	end
	return countMapEntries(profile.inventoryAnimals)
end

function PlotService.GetCrateInventoryCount(player: Player): number
	local profile = DataService.GetProfile(player)
	if not profile then
		return 0
	end
	return countMapEntries(profile.crateInventory)
end

function PlotService.IsCrateInventoryFull(player: Player): boolean
	return PlotService.GetCrateInventoryCount(player) >= PlotService.GetMaxInventoryCapacity(player)
end

function PlotService.IsPetInventoryFull(player: Player): boolean
	return PlotService.GetPetInventoryCount(player) >= PlotService.GetMaxInventoryCapacity(player)
end

function PlotService.GetPenUpgradeCost(profile: Types.PlayerProfileSchema): number
	return GameConfig.GetPenUpgradeCost(profile.penUpgradeLevel)
end

local function getTrailCashBonus(trailId: string): number
	for _, t in ipairs(TrailConfig) do
		if t.id == trailId then
			return t.cashBonus
		end
	end
	return 0
end

local function getIndexCashBonus(profile: Types.PlayerProfileSchema): number
	local bonus = 0
	if profile.zoneIndexBonusesClaimed.PineWoods then bonus += 0.10 end
	if profile.zoneIndexBonusesClaimed.SavannaCamp then bonus += 0.35 end
	if profile.zoneIndexBonusesClaimed.VolcanicJungle then bonus += 1.00 end
	return bonus
end

function PlotService.ComputePlayerCashMultiplier(player: Player, profile: Types.PlayerProfileSchema): number
	local penMult = 1 + (profile.penUpgradeLevel - 1) * GameConfig.PEN.INCOME_BONUS_PER_LEVEL
	local rebirthMult = GameConfig.ComputeRebirthCashMultiplier(profile.rebirths)
	local vipMult = if PassManager.OwnsPass(player, "VIP") then 1.5 else 1.0
	local doubleCashMult = if PassManager.OwnsPass(player, "DoubleCash") then 2.0 else 1.0
	local potionCashMult = PassManager.GetPersonalCashMultiplier(player)
	local trailMult = 1 + getTrailCashBonus(profile.equippedTrail)
	local indexMult = 1 + getIndexCashBonus(profile)
	local friendMult = 1 + PassManager.GetFriendBoost(player)
	local eventMult = liveGetters.getCashMultiplier()

	return penMult * rebirthMult * vipMult * doubleCashMult * potionCashMult * trailMult * indexMult * friendMult * eventMult
end

function PlotService.ComputePlayerIncomePerSec(player: Player, profile: Types.PlayerProfileSchema): number
	local baseSum = 0
	for _, uid in ipairs(profile.roamingAnimalUids) do
		local animal = profile.inventoryAnimals[uid]
		if animal then
			baseSum += AnimalConfig.ComputeIncomePerSec(animal)
		end
	end
	return baseSum * PlotService.ComputePlayerCashMultiplier(player, profile)
end

local function updateSignGui(part: Instance?, titleText: string, subText: string?)
	if not part then
		return
	end
	local gui = part:FindFirstChild("SignGui")
	if not gui then
		return
	end
	local frame = gui:FindFirstChildOfClass("Frame")
	if not frame then
		return
	end
	local title = frame:FindFirstChild("Title")
	if title and title:IsA("TextLabel") then
		title.Text = titleText
	end
	local sub = frame:FindFirstChild("Subtitle")
	if sub and sub:IsA("TextLabel") and subText then
		sub.Text = subText
	end
end

function PlotService.RefreshPlotBoardVisuals(player: Player)
	local plotIdx = playerPlots[player.UserId]
	local profile = DataService.GetProfile(player)
	if not plotIdx or not profile then
		return
	end
	local model = PlotService.GetPlotModel(plotIdx)
	if not model then
		return
	end
	local cashMult = PlotService.ComputePlayerCashMultiplier(player, profile)
	local incomePerSec = PlotService.ComputePlayerIncomePerSec(player, profile)
	player:SetAttribute("CashMult", cashMult)
	player:SetAttribute("IncomePerSec", incomePerSec)
	local maxCap = PlotService.GetMaxPenCapacity(player, profile)

	-- Keep Roblox Top-Right PlayerList (leaderstats: Cash/s & Speed) synced
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		ls = folder
	end
	local cashStat = ls:FindFirstChild("Cash/s")
	if not cashStat or not cashStat:IsA("StringValue") then
		local sv = Instance.new("StringValue")
		sv.Name = "Cash/s"
		sv.Parent = ls
		cashStat = sv
	end
	(cashStat :: StringValue).Value = FormatUtil.Number(incomePerSec)

	local speedStat = ls:FindFirstChild("Speed")
	if not speedStat or not speedStat:IsA("StringValue") then
		local sv = Instance.new("StringValue")
		sv.Name = "Speed"
		sv.Parent = ls
		speedStat = sv
	end
	local trailMult = 1.0
	for _, t in ipairs(TrailConfig) do
		if t.id == profile.equippedTrail then
			trailMult = t.speedMultiplier
			break
		end
	end
	local rideMult = 1.0
	if player:GetAttribute("IsRidingVehicle") == true then
		for _, v in ipairs(VehicleConfig) do
			if v.id == profile.equippedVehicle then
				rideMult = v.speedMultiplier
				break
			end
		end
	elseif tostring(player:GetAttribute("MountedAnimalUid") or "") ~= "" then
		rideMult = math.max(1.0, tonumber(player:GetAttribute("MountedAnimalSpeedMult")) or 1.0)
	end
	local attrEffective = tonumber(player:GetAttribute("EffectiveSpeedStat"))
	local effectiveSpeedVal = if attrEffective ~= nil then attrEffective else math.floor(profile.speedStat * trailMult * rideMult + 0.5)
	local speedValObj = speedStat :: StringValue
	speedValObj.Value = FormatUtil.Number(effectiveSpeedVal)

	-- Evolve physical Pen Fence & Treadmill tiers dynamically
	PlotVisualBuilder.ApplyPlotEvolution(model, profile.penUpgradeLevel, profile.treadmillLevel)

	local signBoard = model:FindFirstChild("OwnerSignBoard")
	updateSignGui(signBoard, player.DisplayName .. "'s ZOO", string.format("Open-Pen (%d/%d Animals)", #profile.roamingAnimalUids, profile.penCapacity))

	local cashPad = model:FindFirstChild("CashCollectorPad")
	updateSignGui(cashPad, "COLLECT: $" .. FormatUtil.Number(profile.unclaimedPenCoins), "$" .. FormatUtil.Number(incomePerSec) .. "/sec")
	PlotVisualBuilder.UpdateCashPileVisual(model, profile.unclaimedPenCoins, incomePerSec)

	local upgradeBoard = model:FindFirstChild("PenUpgradeBoard")
	if profile.penCapacity >= maxCap then
		PlotVisualBuilder.UpdateUpgradeBoardGui(
			upgradeBoard,
			"Upgrade Cage",
			string.format("Lv. %d MAX (%d Slots)", profile.penUpgradeLevel, profile.penCapacity),
			"MAX",
			true
		)
	else
		local cost = PlotService.GetPenUpgradeCost(profile)
		PlotVisualBuilder.UpdateUpgradeBoardGui(
			upgradeBoard,
			"Upgrade Cage",
			string.format("Lv. %d → %d (%d Slots)", profile.penUpgradeLevel, profile.penUpgradeLevel + 1, profile.penCapacity + 1),
			"$" .. FormatUtil.Number(cost),
			false
		)
	end

	local treadBoard = model:FindFirstChild("TreadmillUpgradeBoard")
	local treadLv = math.clamp(math.floor(tonumber(profile.treadmillLevel) or 1), 1, GameConfig.TREADMILL.MAX_LEVEL)
	if treadLv >= GameConfig.TREADMILL.MAX_LEVEL then
		PlotVisualBuilder.UpdateUpgradeBoardGui(
			treadBoard,
			"Upgrade Treadmill",
			"Lv. 12 MAX (+125K/Step)",
			"MAX",
			true
		)
	else
		local nextCost = GameConfig.GetTreadmillUpgradeCost(treadLv) or 400
		local nextStep = GameConfig.GetTreadmillBaseStep(treadLv + 1)
		PlotVisualBuilder.UpdateUpgradeBoardGui(
			treadBoard,
			"Upgrade Treadmill",
			string.format("Lv. %d → %d (+%s/Step)", treadLv, treadLv + 1, FormatUtil.Number(nextStep)),
			"$" .. FormatUtil.Number(nextCost),
			false
		)
	end
end

local function buildAllPlotsPayload()
	local payload: { [string]: {
		plotIndex: number,
		ownerUserId: number,
		ownerName: string,
		ownerUsername: string,
		roamingAnimals: { any },
		pendingCrates: { any },
	} } = {}

	for i = 1, GameConfig.PLOT_COUNT do
		local owner = plotOwners[i]
		local list: { any } = {}
		local crates: { any } = {}
		local activeOwner = if owner and owner.Parent then owner else nil
		if activeOwner then
			local prof = DataService.GetProfile(activeOwner)
			if prof then
				for _, uid in ipairs(prof.roamingAnimalUids) do
					local a = prof.inventoryAnimals[uid]
					if a then
						table.insert(list, {
							uid = a.uid,
							speciesId = a.speciesId,
							sizeRatio = a.sizeRatio,
							weightKg = a.weightKg,
							mutation = a.mutation,
							locked = a.locked,
							acquiredAt = a.acquiredAt,
							originSource = a.originSource,
						})
					end
				end
				local cIdx = 0
				for _, c in pairs(prof.pendingCrates) do
					cIdx += 1
					local spec = if typeof(c.speciesId) == "string" then AnimalConfig.GetById(c.speciesId) else nil
					local varIdx = c.variantIdx or (if spec then ((spec.indexNumber % 3) + 1) else (((tonumber(c.placedSlot) or cIdx) - 1) % 3) + 1)
					-- Sanitized crate DTO: hide speciesId, customSizeRatio, customMutation & internal metadata until unboxed
					table.insert(crates, {
						uid = c.uid,
						biomeId = c.biomeId,
						rarity = c.rarity,
						variantIdx = varIdx,
						unlockAt = c.unlockAt,
						hatchDuration = c.hatchDuration,
						placedSlot = c.placedSlot,
						sizeScale = c.sizeScale,
						localX = c.localX,
						localZ = c.localZ,
						originSource = c.originSource,
					})
				end
			end
		end
		payload[tostring(i)] = {
			plotIndex = i,
			ownerUserId = if activeOwner then activeOwner.UserId else 0,
			ownerName = if activeOwner then activeOwner.DisplayName else "Vacant",
			ownerUsername = if activeOwner then activeOwner.Name else "",
			roamingAnimals = list,
			pendingCrates = crates,
		}
	end
	return payload
end

function PlotService.SendAllPlotsToPlayer(player: Player)
	if not player or not player.Parent then
		return
	end
	Remotes.Get("AllPlotsSync"):FireClient(player, buildAllPlotsPayload())
end

function PlotService.BroadcastAllPlotsSync(immediate: boolean?)
	local now = os.clock()
	local elapsed = now - lastAllPlotsBroadcastAt
	if immediate or elapsed >= ALL_PLOTS_BROADCAST_INTERVAL then
		allPlotsBroadcastSeq += 1
		lastAllPlotsBroadcastAt = now
		allPlotsBroadcastScheduled = false
		Remotes.Get("AllPlotsSync"):FireAllClients(buildAllPlotsPayload())
		return
	end
	if allPlotsBroadcastScheduled then
		return
	end
	allPlotsBroadcastScheduled = true
	local mySeq = allPlotsBroadcastSeq
	task.delay(ALL_PLOTS_BROADCAST_INTERVAL - elapsed, function()
		if allPlotsBroadcastSeq ~= mySeq then
			return
		end
		allPlotsBroadcastScheduled = false
		lastAllPlotsBroadcastAt = os.clock()
		Remotes.Get("AllPlotsSync"):FireAllClients(buildAllPlotsPayload())
	end)
end

function PlotService.RegisterAnimalDiscovery(profile: Types.PlayerProfileSchema, speciesId: string, sizeRatio: number, mutation: Types.AnimalMutation)
	local entry = profile.discoveredIndex[speciesId]
	if not entry then
		entry = {
			count = 0,
			maxSizeRatio = sizeRatio,
			mutationsFound = {},
			rewardClaimed = false,
		}
		profile.discoveredIndex[speciesId] = entry
	end
	entry.count += 1
	if sizeRatio > entry.maxSizeRatio then
		entry.maxSizeRatio = sizeRatio
	end
	entry.mutationsFound[mutation] = true
end

function PlotService.GrantAnimalToPlayer(
	player: Player,
	speciesId: string,
	forcedSizeRatio: number?,
	forcedMutation: Types.AnimalMutation?,
	originMeta: { originSource: Types.ItemOriginSource?, parentUids: { string }? }?
): Types.AnimalInstance?
	local profile = DataService.GetProfile(player)
	if not profile then
		return nil
	end
	local spec = AnimalConfig.GetById(speciesId) or AnimalConfig.ALL[1]
	BadgeAwardService.OnAnimalObtained(player, spec.rarity)
	local luckMult = PassManager.GetServerLuckMultiplier()
		* PassManager.GetPersonalMutationLuckMultiplier(player)
		* liveGetters.getMutationLuckMultiplier()
	local mutOverrides = if liveGetters.getMutationWeightOverrides then liveGetters.getMutationWeightOverrides() else nil
	local forcedWild = if liveGetters.getForcedWildMutation then liveGetters.getForcedWildMutation() else nil
	local sizeOverrides = if liveGetters.getSizeBracketOverrides then liveGetters.getSizeBracketOverrides() else nil
	local maxCrateSz = if liveGetters.getMaxCrateSize then liveGetters.getMaxCrateSize() else 4.80
	local sizeRatio = forcedSizeRatio or AnimalConfig.RollSizeRatio(liveGetters.getGiantSizeMultiplier(), sizeOverrides, maxCrateSz)
	local mutation = forcedMutation or AnimalConfig.RollMutation(luckMult, mutOverrides, forcedWild)
	local weightKg = math.floor(spec.baseWeightKg * math.pow(sizeRatio, 2.2) * 10 + 0.5) / 10

	local uid, serialNonce = DataService.MintUniqueId(profile)
	DataService.RegisterUidOwner(uid, player.UserId, "PetInv")
	local animal: Types.AnimalInstance = {
		uid = uid,
		speciesId = spec.id,
		sizeRatio = sizeRatio,
		weightKg = weightKg,
		mutation = mutation,
		locked = (mutation ~= "None" or GameConfig.GetRarityTier(spec.rarity) >= 5),
		acquiredAt = os.time(),
		serialNonce = serialNonce,
		mintedByUserId = player.UserId,
		originSource = if originMeta and originMeta.originSource then originMeta.originSource else "Hatch",
		parentUids = if originMeta then originMeta.parentUids else nil,
	}

	profile.inventoryAnimals[uid] = animal
	PlotService.RegisterAnimalDiscovery(profile, spec.id, sizeRatio, mutation)

	-- Automatically place into Open Pen if there is room!
	if #profile.roamingAnimalUids < profile.penCapacity and not table.find(profile.roamingAnimalUids, uid) then
		table.insert(profile.roamingAnimalUids, uid)
	end

	PlotService.RefreshPlotBoardVisuals(player)
	PlotService.BroadcastAllPlotsSync()
	DataService.SyncProfile(player)
	return animal
end

local function resolveCrateLocalXZ(crate: Types.CrateInstance, fallbackIdx: number): (number, number)
	if type(crate.localX) == "number" and type(crate.localZ) == "number" then
		return crate.localX, crate.localZ
	end
	local slotIdx = tonumber(crate.placedSlot) or fallbackIdx
	local idx0 = math.clamp(slotIdx - 1, 0, GameConfig.PEN.MAX_PLACED_CRATES - 1)
	local col = idx0 % 6
	local row = math.floor(idx0 / 6)
	return -15 + col * 6.0, -10 + row * 6.0
end

function PlotService.AddCrateToInventory(
	player: Player,
	biomeId: string,
	rarity: Types.AnimalRarity,
	speciesId: string,
	sizeScale: number?,
	customStats: {
		customSizeRatio: number?,
		customMutation: Types.AnimalMutation?,
		originSource: Types.ItemOriginSource?,
		parentUids: { string }?,
		bypassCap: boolean?,
		suppressFullNotify: boolean?,
		deferSync: boolean?,
	}?
): string?
	local profile = DataService.GetProfile(player)
	if not profile then
		return nil
	end
	if type(profile.crateInventory) ~= "table" then
		profile.crateInventory = {}
	end
	local origin = if customStats and customStats.originSource then customStats.originSource else "Wild"
	local bypassCap = (customStats ~= nil and customStats.bypassCap == true) or origin == "Admin" or origin == "Merge"
	local curCrates = countMapEntries(profile.crateInventory)
	local maxCap = PlotService.GetMaxInventoryCapacity(player)
	if not bypassCap and curCrates >= maxCap then
		if not (customStats and customStats.suppressFullNotify == true) then
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Crate Backpack full (%d/%d)! Place & hatch crates in your Pen first.", curCrates, maxCap),
				Color3.fromRGB(255, 196, 62)
			)
		end
		return nil
	end
	if curCrates >= HARD_MAX_CRATE_INVENTORY and origin ~= "Admin" and not (customStats and customStats.bypassCap == true) then
		return nil
	end
	local crateUid, serialNonce = DataService.MintUniqueId(profile)
	DataService.RegisterUidOwner(crateUid, player.UserId, "CrateInv")
	local dur = GameConfig.ComputeHatchSeconds(rarity, biomeId)
	if liveGetters.isInstantUnbox(player) then
		dur = 0
	end
	local spec = AnimalConfig.GetById(speciesId)
	local varIdx = if spec then ((spec.indexNumber % 3) + 1) else 1
	local rec: Types.InventoryCrate = {
		uid = crateUid,
		biomeId = biomeId,
		rarity = rarity,
		speciesId = speciesId,
		variantIdx = varIdx,
		sizeScale = sizeScale or GameConfig.ComputeCrateScale(rarity),
		hatchDuration = dur,
		acquiredAt = os.time(),
		customSizeRatio = if customStats then customStats.customSizeRatio else nil,
		customMutation = if customStats then customStats.customMutation else nil,
		serialNonce = serialNonce,
		mintedByUserId = player.UserId,
		originSource = origin,
		parentUids = if customStats then customStats.parentUids else nil,
	}
	profile.crateInventory[crateUid] = rec
	if not (customStats and customStats.deferSync) then
		DataService.SyncProfile(player)
	end
	return crateUid
end

function PlotService.PlaceCrateInPen(player: Player, crateUid: string, targetLocalX: number, targetLocalZ: number): boolean
	if
		typeof(targetLocalX) ~= "number"
		or typeof(targetLocalZ) ~= "number"
		or targetLocalX ~= targetLocalX
		or targetLocalZ ~= targetLocalZ
		or math.abs(targetLocalX) > 1e6
		or math.abs(targetLocalZ) > 1e6
	then
		return false
	end
	local profile = DataService.GetProfile(player)
	if not profile or type(profile.crateInventory) ~= "table" then
		return false
	end
	if DataService.IsUidConsumed(profile, crateUid) or profile.pendingCrates[crateUid] ~= nil then
		profile.crateInventory[crateUid] = nil
		return false
	end
	if not DataService.AcquireTransactionLock(player.UserId, { crateUid }) then
		return false
	end
	local invCrate = profile.crateInventory[crateUid]
	if not invCrate then
		DataService.ReleaseTransactionLock(player.UserId, { crateUid })
		return false
	end

	local usedSlots: { [number]: boolean } = {}
	local count = 0
	local plotIdx = playerPlots[player.UserId]
	local plotModel = if plotIdx then PlotService.GetPlotModel(plotIdx) else nil
	local paddock = if plotModel then plotModel:FindFirstChild("OpenPaddockFloor") else nil
	local halfX = if paddock and paddock:IsA("BasePart") then math.max(14.0, paddock.Size.X * 0.5 - 2.5) else 17.5
	local halfZ = if paddock and paddock:IsA("BasePart") then math.max(14.0, paddock.Size.Z * 0.5 - 2.5) else 17.5
	local lx = math.clamp(targetLocalX, -halfX, halfX)
	local lz = math.clamp(targetLocalZ, -halfZ, halfZ)
	local newScale = tonumber(invCrate.sizeScale) or GameConfig.ComputeCrateScale(invCrate.rarity)

	local idxCounter = 0
	for _, existing in pairs(profile.pendingCrates) do
		count += 1
		idxCounter += 1
		if type(existing.placedSlot) == "number" then
			usedSlots[existing.placedSlot] = true
		end
		local ex, ez = resolveCrateLocalXZ(existing, idxCounter)
		local exScale = tonumber(existing.sizeScale) or GameConfig.ComputeCrateScale(existing.rarity)
		local reqDist = 2.8 + (newScale + exScale) * 2.1
		local dx = lx - ex
		local dz = lz - ez
		if math.sqrt(dx * dx + dz * dz) < reqDist then
			DataService.ReleaseTransactionLock(player.UserId, { crateUid })
			Remotes.Get("NotifyClient"):FireClient(player, "Too close to another crate! Pick an open spot in your Pen.", Color3.fromRGB(255, 196, 62))
			return false
		end
	end

	if count >= GameConfig.PEN.MAX_PLACED_CRATES then
		DataService.ReleaseTransactionLock(player.UserId, { crateUid })
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("Pen crate slots full (%d/%d)! Hatch crates first.", count, GameConfig.PEN.MAX_PLACED_CRATES),
			Color3.fromRGB(255, 196, 62)
		)
		return false
	end

	local freeSlot = 1
	for s = 1, GameConfig.PEN.MAX_PLACED_CRATES do
		if not usedSlots[s] then
			freeSlot = s
			break
		end
	end

	local dur = GameConfig.ComputeHatchSeconds(invCrate.rarity, invCrate.biomeId)
	if liveGetters.isInstantUnbox(player) then
		dur = 0
	end

	-- Atomic handover: remove from crateInventory FIRST, then insert into pendingCrates
	profile.crateInventory[crateUid] = nil
	DataService.RegisterUidOwner(crateUid, player.UserId, "PendingCrate")
	profile.pendingCrates[crateUid] = {
		uid = crateUid,
		biomeId = invCrate.biomeId,
		rarity = invCrate.rarity,
		speciesId = invCrate.speciesId,
		variantIdx = invCrate.variantIdx,
		unlockAt = os.time() + dur,
		hatchDuration = dur,
		placedSlot = freeSlot,
		sizeScale = newScale,
		localX = lx,
		localZ = lz,
		customSizeRatio = invCrate.customSizeRatio,
		customMutation = invCrate.customMutation,
		serialNonce = invCrate.serialNonce,
		mintedByUserId = invCrate.mintedByUserId,
		originSource = invCrate.originSource,
		parentUids = invCrate.parentUids,
	}
	DataService.ReleaseTransactionLock(player.UserId, { crateUid })

	PlotService.RefreshPlotBoardVisuals(player)
	PlotService.BroadcastAllPlotsSync()
	DataService.SyncProfile(player)
	Remotes.Get("NotifyClient"):FireClient(
		player,
		string.format("Placed [%s] Crate in Pen! Hatches in %ds.", invCrate.rarity, dur),
		GameConfig.RARITY_COLORS[invCrate.rarity] or Color3.fromRGB(84, 245, 148)
	)
	return true
end

function PlotService.AddPendingCrate(player: Player, biomeId: string, rarity: Types.AnimalRarity, speciesId: string, sizeScale: number?): boolean
	local profile = DataService.GetProfile(player)
	if not profile then
		return false
	end

	local usedSlots: { [number]: boolean } = {}
	local count = 0
	for _, existing in pairs(profile.pendingCrates) do
		count += 1
		if type(existing.placedSlot) == "number" then
			usedSlots[existing.placedSlot] = true
		end
	end
	if count >= GameConfig.PEN.MAX_PLACED_CRATES then
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("Pen crate slots full (%d/%d)! Hatch crates inside your pen first.", count, GameConfig.PEN.MAX_PLACED_CRATES),
			Color3.fromRGB(255, 196, 62)
		)
		return false
	end

	local freeSlot = 1
	for s = 1, GameConfig.PEN.MAX_PLACED_CRATES do
		if not usedSlots[s] then
			freeSlot = s
			break
		end
	end

	local dur = GameConfig.ComputeHatchSeconds(rarity, biomeId)
	if liveGetters.isInstantUnbox(player) then
		dur = 0
	end
	local crateUid, serialNonce = DataService.MintUniqueId(profile)
	DataService.RegisterUidOwner(crateUid, player.UserId, "PendingCrate")
	local spec = AnimalConfig.GetById(speciesId)
	local varIdx = if spec then ((spec.indexNumber % 3) + 1) else 1
	local crate: Types.CrateInstance = {
		uid = crateUid,
		biomeId = biomeId,
		rarity = rarity,
		speciesId = speciesId,
		variantIdx = varIdx,
		unlockAt = os.time() + dur,
		hatchDuration = dur,
		placedSlot = freeSlot,
		sizeScale = sizeScale or GameConfig.ComputeCrateScale(rarity),
		serialNonce = serialNonce,
		mintedByUserId = player.UserId,
		originSource = "Wild",
	}
	profile.pendingCrates[crateUid] = crate
	PlotService.RefreshPlotBoardVisuals(player)
	PlotService.BroadcastAllPlotsSync()
	DataService.SyncProfile(player)
	return true
end

function PlotService.InstantUnboxPendingCrates(player: Player, maxCount: number?): number
	local profile = DataService.GetProfile(player)
	if not profile or type(profile.pendingCrates) ~= "table" then
		return 0
	end
	local list: { { uid: string, unlockAt: number } } = {}
	for uid, cr in pairs(profile.pendingCrates) do
		if type(cr) == "table" then
			table.insert(list, { uid = uid, unlockAt = tonumber(cr.unlockAt) or 0 })
		end
	end
	table.sort(list, function(a, b)
		return a.unlockAt < b.unlockAt
	end)
	local cap = math.max(1, math.floor(maxCount or 1))
	local opened = 0
	for i = 1, math.min(#list, cap) do
		local uid = list[i].uid
		local cr = profile.pendingCrates[uid]
		if cr then
			cr.unlockAt = 0
			PlotService.OpenCrate(player, uid, true)
			opened += 1
		end
	end
	return opened
end

function PlotService.OpenCrate(player: Player, crateUid: string, bypassCap: boolean?)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	if DataService.IsUidConsumed(profile, crateUid) then
		profile.pendingCrates[crateUid] = nil
		return
	end
	if not DataService.AcquireTransactionLock(player.UserId, { crateUid }) then
		return
	end
	local crate = profile.pendingCrates[crateUid]
	if not crate then
		DataService.ReleaseTransactionLock(player.UserId, { crateUid })
		return
	end
	if os.time() < crate.unlockAt and not liveGetters.isInstantUnbox(player) then
		DataService.ReleaseTransactionLock(player.UserId, { crateUid })
		local rem = crate.unlockAt - os.time()
		Remotes.Get("NotifyClient"):FireClient(player, "Crate unlocks in " .. rem .. "s!", Color3.fromRGB(255, 206, 62))
		return
	end
	if not bypassCap then
		local autoSellMap = if type(profile.settings) == "table" then (profile.settings :: any).autoSellRarities else nil
		local maybeAutoSold = type(autoSellMap) == "table"
			and autoSellMap[crate.rarity] == true
			and MissionConfig.IsAutoSellAllowedRarity(crate.rarity)
			and (crate.customMutation == nil or crate.customMutation == "None")
		local petCount = countMapEntries(profile.inventoryAnimals)
		local maxPets = PlotService.GetMaxInventoryCapacity(player)
		if not maybeAutoSold and petCount >= maxPets then
			DataService.ReleaseTransactionLock(player.UserId, { crateUid })
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Pet Backpack full (%d/%d)! Sell or Fuse pets first.", petCount, maxPets),
				Color3.fromRGB(255, 196, 62)
			)
			return
		end
	end
	local revealPayload = {
		crateUid = crateUid,
		plotIndex = playerPlots[player.UserId] or 1,
		biomeId = crate.biomeId,
		rarity = crate.rarity,
		sizeScale = crate.sizeScale or GameConfig.ComputeCrateScale(crate.rarity),
		placedSlot = crate.placedSlot,
		localX = crate.localX,
		localZ = crate.localZ,
	}
	-- Consume crate, record tombstone, & mint hatched pet atomically under transaction lock!
	local animal: Types.AnimalInstance? = nil
	local txOk, txErr = pcall(function()
		profile.pendingCrates[crateUid] = nil
		profile.crateInventory[crateUid] = nil
		DataService.MarkUidConsumed(profile, crateUid)

		local currentOpened = (player:GetAttribute("CratesOpened") or 0) + 1
		player:SetAttribute("CratesOpened", currentOpened)

		local targetSpeciesId = tostring(crate.speciesId or "")
		local existingSpec = AnimalConfig.GetById(targetSpeciesId)
		local validBiomeMatch = existingSpec ~= nil and ((crate.originSource == "Admin") or (crate.biomeId == "" or existingSpec.biomeId == crate.biomeId))
		if not existingSpec or existingSpec.rarity ~= crate.rarity or not validBiomeMatch then
			targetSpeciesId = AnimalConfig.RollSpeciesForRarity(crate.rarity, crate.biomeId).id
		end

		animal = PlotService.GrantAnimalToPlayer(player, targetSpeciesId, crate.customSizeRatio, crate.customMutation, {
			originSource = "Hatch",
			parentUids = { crateUid },
		})
	end)
	DataService.ReleaseTransactionLock(player.UserId, { crateUid })
	if not txOk then
		warn("[PlotService] OpenCrate transaction error:", txErr)
		return
	end
	if animal then
		local spec = AnimalConfig.GetById(animal.speciesId)
		local specName = if spec then spec.name else animal.speciesId
		local mutText = if animal.mutation ~= "None" then ("[" .. animal.mutation .. "] ") else ""
		local oddsDenom = GameConfig.ComputePullOddsDenominator(crate.rarity, animal.mutation)
		local tier = GameConfig.GetRarityTier(crate.rarity)

		-- Player Feature #3: Optional Auto-Sell for low-rarity non-mutated pets (Mythic+ and Mutated pets always protected!)
		local autoSoldValue: number? = nil
		local autoSellMap = if type(profile.settings) == "table" then (profile.settings :: any).autoSellRarities else nil
		if
			type(autoSellMap) == "table"
			and autoSellMap[crate.rarity] == true
			and MissionConfig.IsAutoSellAllowedRarity(crate.rarity)
			and animal.mutation == "None"
		then
			local sellVal = math.max(10, math.floor(AnimalConfig.ComputeIncomePerSec(animal) * 35))
			profile.inventoryAnimals[animal.uid] = nil
			for rIdx = #profile.roamingAnimalUids, 1, -1 do
				if profile.roamingAnimalUids[rIdx] == animal.uid then
					table.remove(profile.roamingAnimalUids, rIdx)
				end
			end
			DataService.MarkUidConsumed(profile, animal.uid)
			profile.coins += sellVal
			autoSoldValue = sellVal
			PlotService.RefreshPlotBoardVisuals(player)
			PlotService.BroadcastAllPlotsSync()
			DataService.SyncProfile(player)
		end

		Remotes.Get("CrateHatchReveal"):FireAllClients({
			openerUserId = player.UserId,
			openerName = player.DisplayName,
			crateUid = revealPayload.crateUid,
			plotIndex = revealPayload.plotIndex,
			biomeId = revealPayload.biomeId,
			rarity = revealPayload.rarity,
			sizeScale = revealPayload.sizeScale,
			placedSlot = revealPayload.placedSlot,
			localX = revealPayload.localX,
			localZ = revealPayload.localZ,
			animalUid = animal.uid,
			speciesId = animal.speciesId,
			mutation = animal.mutation,
			sizeRatio = animal.sizeRatio,
			weightKg = animal.weightKg,
			oddsDenom = oddsDenom,
		})
		if tier >= 10 or oddsDenom >= 2500 then
			Remotes.Get("GlobalEventBanner"):FireAllClients(
				string.format("[%s - 1 IN %s] %s hatched %s%s!", string.upper(crate.rarity), FormatUtil.Number(oddsDenom), player.DisplayName, mutText, specName),
				GameConfig.RARITY_COLORS[crate.rarity] or Color3.fromRGB(186, 128, 255),
				8
			)
		end
		-- Player Feature #4: Global Server Chat Announcement for Cosmic+ / Primordial / Rainbow-Celestial Hatches
		if tier >= 7 or animal.mutation == "Rainbow" or animal.mutation == "Celestial" then
			local col: Color3 = GameConfig.RARITY_COLORS[crate.rarity] or Color3.fromRGB(186, 128, 255)
			local hex = string.format("#%02X%02X%02X", math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255))
			Remotes.Get("ServerChatAnnounce"):FireAllClients({
				text = string.format(
					"[HATCH] %s hatched %s%s (%s, 1 in %s)!",
					player.DisplayName,
					mutText,
					specName,
					string.upper(crate.rarity),
					FormatUtil.Number(oddsDenom)
				),
				colorHex = hex,
				kind = "Hatch",
			})
		end
		if autoSoldValue then
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("💰 Auto-Sold [%s] %s for +$%s!", crate.rarity, specName, FormatUtil.Number(autoSoldValue)),
				Color3.fromRGB(255, 214, 72)
			)
		else
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Hatched %s%s (%.2fx Size | %s kg)!", mutText, specName, animal.sizeRatio, FormatUtil.Weight(animal.weightKg)),
				GameConfig.RARITY_COLORS[crate.rarity] or Color3.fromRGB(84, 245, 148)
			)
		end
		if onHatchCallback then
			onHatchCallback(player)
		end
	else
		PlotService.BroadcastAllPlotsSync()
		DataService.SyncProfile(player)
	end
end

function PlotService.AssignPlot(player: Player)
	if playerPlots[player.UserId] then
		return
	end
	for i = 1, GameConfig.PLOT_COUNT do
		local curOwner = plotOwners[i]
		if curOwner == nil or not curOwner.Parent then
			if curOwner then
				playerPlots[curOwner.UserId] = nil
			end
			plotOwners[i] = player
			playerPlots[player.UserId] = i
			local model = PlotService.GetPlotModel(i)
			if model then
				model:SetAttribute("OwnerUsername", player.Name)
				model:SetAttribute("OwnerUserId", player.UserId)
			end
			PlotService.RefreshPlotBoardVisuals(player)
			PlotService.BroadcastAllPlotsSync(true)
			PlotService.TeleportPlayerToPlot(player)
			return
		end
	end
end

local function resetPlotModelToVacant(idx: number)
	local model = PlotService.GetPlotModel(idx)
	if model then
		model:SetAttribute("OwnerUsername", "")
		model:SetAttribute("OwnerUserId", 0)
		PlotVisualBuilder.ApplyPlotEvolution(model, 1, 1)
		updateSignGui(model:FindFirstChild("OwnerSignBoard"), "ZOO SANCTUARY #" .. idx, "Vacant Plot")
		updateSignGui(model:FindFirstChild("CashCollectorPad"), "COLLECT: $0", "$0/s Pen Income")
		PlotVisualBuilder.UpdateCashPileVisual(model, 0, 0)
		PlotVisualBuilder.UpdateUpgradeBoardGui(model:FindFirstChild("PenUpgradeBoard"), "Upgrade Cage", "Lv. 1 → 2 (9 Slots)", "$600", false)
		PlotVisualBuilder.UpdateUpgradeBoardGui(model:FindFirstChild("TreadmillUpgradeBoard"), "Upgrade Treadmill", "Lv. 1 → 2 (+6/Step)", "$400", false)
	end
end

function PlotService.ReleasePlot(player: Player)
	lastCashClaimTick[player.UserId] = nil
	lastPlotRemoteAt[player.UserId] = nil
	local releasedIndices: { number } = {}
	local idx = playerPlots[player.UserId]
	if idx then
		plotOwners[idx] = nil
		playerPlots[player.UserId] = nil
		table.insert(releasedIndices, idx)
	end
	for i = 1, GameConfig.PLOT_COUNT do
		local cur = plotOwners[i]
		if cur == player or (cur and not cur.Parent) then
			if cur then
				playerPlots[cur.UserId] = nil
			end
			plotOwners[i] = nil
			if i ~= idx then
				table.insert(releasedIndices, i)
			end
		end
	end
	if #releasedIndices > 0 then
		if ReplicatedStorage:GetAttribute("ServerShuttingDown") == true or #Players:GetPlayers() == 0 then
			return
		end
		for _, rIdx in ipairs(releasedIndices) do
			resetPlotModelToVacant(rIdx)
		end
		PlotService.BroadcastAllPlotsSync(true)
	end
end

function PlotService.UpgradeTreadmill(player: Player)
	local prof = DataService.GetProfile(player)
	if not prof then return end
	local curLv = math.clamp(math.floor(tonumber(prof.treadmillLevel) or 1), 1, GameConfig.TREADMILL.MAX_LEVEL)
	if curLv >= GameConfig.TREADMILL.MAX_LEVEL then
		Remotes.Get("NotifyClient"):FireClient(player, "Treadmill is already MAX Level (Lv. 12)!", Color3.fromRGB(255, 206, 62))
		return
	end
	local cost = GameConfig.GetTreadmillUpgradeCost(curLv) or 400
	local curCoins = tonumber(prof.coins) or 0
	if curCoins ~= curCoins or curCoins < cost then
		local short = math.max(0, cost - (if curCoins == curCoins then curCoins else 0))
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("Not enough Cash! Need $%s more to Upgrade Treadmill ($%s)", FormatUtil.Number(short), FormatUtil.Number(cost)),
			Color3.fromRGB(255, 86, 86)
		)
		return
	end
	prof.coins = math.max(0, curCoins - cost)
	prof.treadmillLevel = curLv + 1
	BadgeAwardService.OnTreadmillUpgraded(player)
	PlotService.RefreshPlotBoardVisuals(player)
	DataService.SyncProfile(player, true)

	local plotIdx = playerPlots[player.UserId]
	local plotModel = if plotIdx then PlotService.GetPlotModel(plotIdx) else nil
	local pad = if plotModel then plotModel:FindFirstChild("TreadmillPad") else nil
	local hrp = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	local treadPos = if pad and pad:IsA("BasePart")
		then pad.Position
		elseif hrp and hrp:IsA("BasePart") then hrp.Position
		else nil
	Remotes.Get("PlayWorldVFX"):FireAllClients({
		kind = "TreadmillUpgrade",
		userId = player.UserId,
		level = prof.treadmillLevel,
		pos = treadPos,
	})

	local newStep = GameConfig.GetTreadmillBaseStep(prof.treadmillLevel)
	Remotes.Get("NotifyClient"):FireClient(player, string.format("Treadmill upgraded to Lv.%d (+%s/Step)!", prof.treadmillLevel, FormatUtil.Number(newStep)), Color3.fromRGB(58, 188, 255))
end

local function bindBoardTrigger(board: Instance?, promptName: string, pIdx: number, cb: (Player) -> ())
	if not board then return end
	local prompt = board:FindFirstChild(promptName)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(player)
			if playerPlots[player.UserId] ~= pIdx then
				Remotes.Get("NotifyClient"):FireClient(player, "That belongs to another player's Sanctuary Plot!", Color3.fromRGB(255, 118, 96))
				return
			end
			cb(player)
		end)
	end
	local cd = board:FindFirstChild(promptName .. "_Click")
	if cd and cd:IsA("ClickDetector") then
		cd.MouseClick:Connect(function(player)
			if playerPlots[player.UserId] ~= pIdx then
				Remotes.Get("NotifyClient"):FireClient(player, "That belongs to another player's Sanctuary Plot!", Color3.fromRGB(255, 118, 96))
				return
			end
			cb(player)
		end)
	end
end

local function bindPlotPrompts()
	local folder = getPlotsFolder()
	if not folder then
		return
	end
	for _, plotModel in ipairs(folder:GetChildren()) do
		local pIdx = plotModel:GetAttribute("PlotIndex")
		if type(pIdx) == "number" then
			bindBoardTrigger(plotModel:FindFirstChild("CashCollectorPad"), "CollectCashPrompt", pIdx, PlotService.ClaimPenCoins)
			local cashVisual = plotModel:FindFirstChild("CashCollectorPad_Visual")
			if cashVisual then
				bindBoardTrigger(cashVisual:FindFirstChild("CashCollectButtonHitbox"), "CollectCashPrompt", pIdx, PlotService.ClaimPenCoins)
			end

			local paddock = plotModel:FindFirstChild("OpenPaddockFloor")
			local dropPrompt = if paddock then paddock:FindFirstChild("PenDropPrompt") else nil
			if dropPrompt then
				dropPrompt:Destroy()
			end

			bindBoardTrigger(plotModel:FindFirstChild("PenUpgradeBoard"), "UpgradePenPrompt", pIdx, PlotService.UpgradePen)
			bindBoardTrigger(plotModel:FindFirstChild("TreadmillUpgradeBoard"), "UpgradeTreadmillPrompt", pIdx, PlotService.UpgradeTreadmill)
		end
	end
end

function PlotService.ClaimPenCoins(player: Player)
	local now = os.clock()
	if now - (lastCashClaimTick[player.UserId] or 0) < 0.35 then
		return
	end
	local profile = DataService.GetProfile(player)
	if not profile or profile.unclaimedPenCoins < 1 then
		if profile and now - (lastCashClaimTick[player.UserId] or 0) > 1.0 then
			Remotes.Get("NotifyClient"):FireClient(player, "Equip pets in your Pen to earn Cash", Color3.fromRGB(255, 198, 62))
		end
		return
	end
	lastCashClaimTick[player.UserId] = now
	local plotIdx = playerPlots[player.UserId]
	local model = if plotIdx then PlotService.GetPlotModel(plotIdx) else nil
	local cashVis = if model then model:FindFirstChild("CashCollectorPad_Visual") else nil
	local pile = if model then model:FindFirstChild("VoxelCashPile") else nil
	local bundleCount = math.clamp(
		tonumber(cashVis and cashVis:GetAttribute("BundleCount"))
			or tonumber(pile and pile:GetAttribute("BundleCount"))
			or 8,
		5,
		18
	)

	local amount = math.floor(profile.unclaimedPenCoins)
	profile.unclaimedPenCoins = 0
	profile.coins += amount
	TutorialService.OnPenCashClaimed(player)
	AnalyticsTracker.LogEconomy(player, true, "Coins", amount, profile.coins, "Gameplay", "PenIncome")
	PlotService.RefreshPlotBoardVisuals(player)
	DataService.SyncProfile(player, true)
	if plotIdx then
		Remotes.Get("PlayWorldVFX"):FireClient(player, "CashPileSuction", {
			plotIndex = plotIdx,
			bundleCount = bundleCount,
			amount = amount,
		})
	end
	Remotes.Get("NotifyClient"):FireClient(player, "+$" .. FormatUtil.Number(amount) .. " collected from Zoo Pen!", Color3.fromRGB(84, 245, 148))
end

function PlotService.UpgradePen(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local maxCap = PlotService.GetMaxPenCapacity(player, profile)
	if profile.penCapacity >= maxCap then
		Remotes.Get("NotifyClient"):FireClient(player, "Pen Capacity is already MAX (" .. maxCap .. ")!", Color3.fromRGB(255, 206, 62))
		return
	end
	local cost = PlotService.GetPenUpgradeCost(profile)
	local curCoins = tonumber(profile.coins) or 0
	if curCoins ~= curCoins or curCoins < cost then
		local short = math.max(0, cost - (if curCoins == curCoins then curCoins else 0))
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("Not enough Cash! Need $%s more to Upgrade Pen ($%s)", FormatUtil.Number(short), FormatUtil.Number(cost)),
			Color3.fromRGB(255, 86, 86)
		)
		return
	end
	profile.coins = math.max(0, curCoins - cost)
	profile.penCapacity += 1
	profile.penUpgradeLevel += 1
	BadgeAwardService.OnPenUpgraded(player)
	AnalyticsTracker.LogEconomy(player, false, "Coins", cost, profile.coins, "Upgrade", "PenCapacity_" .. tostring(profile.penCapacity))
	if profile.analyticsMeta.onboardingStep < 4 then
		profile.analyticsMeta.onboardingStep = 4
		AnalyticsTracker.LogOnboardingStep(player, 4, "FirstPenUpgrade")
	end
	PlotService.RefreshPlotBoardVisuals(player)
	DataService.SyncProfile(player, true)
	Remotes.Get("NotifyClient"):FireClient(player, string.format("Pen Upgraded to %d/%d Animals (+10%% Income)!", profile.penCapacity, maxCap), Color3.fromRGB(168, 108, 255))
end

function PlotService.Init()
	local gw = Workspace:FindFirstChild("GameWorld")
	if gw and PlotPrefabSystem.GetOpenPlotPrefab() then
		PlotPrefabSystem.SyncAllPlotsFromPrefab(gw, false)
	end
	for i = 1, GameConfig.PLOT_COUNT do
		if plotOwners[i] == nil then
			local plotModel = PlotService.GetPlotModel(i)
			if plotModel then
				VoxelCashStorageBuilder.UpgradeExisting(plotModel)
				PlotVisualBuilder.ApplyPlotEvolution(plotModel, 1, 1)
				PlotVisualBuilder.UpdateUpgradeBoardGui(plotModel:FindFirstChild("TreadmillUpgradeBoard"), "Upgrade Treadmill", "Lv. 1 → 2 (+6/Step)", "$400", false)
			end
		end
	end
	bindPlotPrompts()

	-- Failsafe: release plot cleanly on PlayerRemoving even if another handler yields or disconnects late
	Players.PlayerRemoving:Connect(function(player)
		if playerPlots[player.UserId] ~= nil then
			PlotService.ReleasePlot(player)
		end
	end)

	Remotes.Get("ClaimPenCoins").OnServerEvent:Connect(function(player)
		if not checkPlotRateLimit(player, 0.25) then return end
		PlotService.ClaimPenCoins(player)
	end)
	Remotes.Get("UpgradePen").OnServerEvent:Connect(function(player)
		if not checkPlotRateLimit(player, 0.25) then return end
		PlotService.UpgradePen(player)
	end)
	Remotes.Get("OpenPendingCrate").OnServerEvent:Connect(function(player, crateUid)
		if typeof(crateUid) ~= "string" then return end
		if crateUid == "__OPEN_ALL_READY__" then
			if not checkPlotRateLimit(player, 0.25) then return end
			local profile = DataService.GetProfile(player)
			if not profile or type(profile.pendingCrates) ~= "table" then return end
			local nowUnix = os.time()
			local instantNow = liveGetters.isInstantUnbox(player)
			local readyList: { { uid: string, tier: number } } = {}
			for uid, cr in pairs(profile.pendingCrates) do
				if instantNow or nowUnix >= (cr.unlockAt or 0) then
					table.insert(readyList, {
						uid = uid,
						tier = GameConfig.GetRarityTier(cr.rarity),
					})
				end
			end
			if #readyList == 0 then
				Remotes.Get("NotifyClient"):FireClient(player, "No ready crates to open yet!", Color3.fromRGB(255, 196, 62))
				return
			end
			-- Open highest rarity first so the hatch cinematic showcases the best crate
			table.sort(readyList, function(a, b)
				return a.tier > b.tier
			end)
			local opened = 0
			for _, item in ipairs(readyList) do
				if profile.pendingCrates[item.uid] then
					PlotService.OpenCrate(player, item.uid)
					if not profile.pendingCrates[item.uid] then
						opened += 1
					end
				end
			end
			if opened > 0 then
				PlotService.RefreshPlotBoardVisuals(player)
				PlotService.BroadcastAllPlotsSync()
				DataService.SyncProfile(player, true)
				Remotes.Get("NotifyClient"):FireClient(
					player,
					string.format("Opened %d ready %s!", opened, if opened == 1 then "crate" else "crates"),
					Color3.fromRGB(84, 245, 148)
				)
			end
			return
		end
		if not checkPlotRateLimit(player, 0.12) then return end
		PlotService.OpenCrate(player, crateUid)
	end)
	local function isPlayerNearOwnPen(player: Player): boolean
		local plotIdx = playerPlots[player.UserId]
		local plotModel = if plotIdx then PlotService.GetPlotModel(plotIdx) else nil
		local paddock = if plotModel then plotModel:FindFirstChild("OpenPaddockFloor") else nil
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not paddock or not paddock:IsA("BasePart") or not hrp or not hrp:IsA("BasePart") then
			return false
		end
		local rel = paddock.CFrame:PointToObjectSpace(hrp.Position)
		return math.abs(rel.X) <= (paddock.Size.X * 0.5 + 10.0)
			and math.abs(rel.Z) <= (paddock.Size.Z * 0.5 + 10.0)
			and math.abs(rel.Y) <= 16.0
	end

	Remotes.Get("PlaceCrateInPen").OnServerEvent:Connect(function(player, crateUid, localX, localZ)
		if not checkPlotRateLimit(player, 0.15) then return end
		if typeof(crateUid) == "string" and typeof(localX) == "number" and typeof(localZ) == "number" then
			if not isPlayerNearOwnPen(player) then
				Remotes.Get("NotifyClient"):FireClient(player, "Move closer to your Pen to place crates!", Color3.fromRGB(255, 196, 62))
				return
			end
			PlotService.PlaceCrateInPen(player, crateUid, localX, localZ)
		end
	end)
	local function sendPenFullNotice(player: Player, profile: Types.PlayerProfileSchema)
		local maxCap = PlotService.GetMaxPenCapacity(player, profile)
		local msg = if profile.penCapacity >= maxCap
			then "Pen full (MAX)! Unequip a pet in My Pets to swap."
			else "Pen full! Upgrade Pen or unequip a pet to swap."
		Remotes.Get("NotifyClient"):FireClient(player, msg, Color3.fromRGB(255, 196, 62))
	end

	Remotes.Get("PlacePetInPen").OnServerEvent:Connect(function(player, animalUid, _localX, _localZ)
		if not checkPlotRateLimit(player, 0.18) then return end
		if typeof(animalUid) ~= "string" then return end
		if not isPlayerNearOwnPen(player) then
			Remotes.Get("NotifyClient"):FireClient(player, "Move closer to your Pen to place pets!", Color3.fromRGB(255, 196, 62))
			return
		end
		local profile = DataService.GetProfile(player)
		if not profile or not profile.inventoryAnimals[animalUid] then return end
		for _, uid in ipairs(profile.roamingAnimalUids) do
			if uid == animalUid then
				Remotes.Get("NotifyClient"):FireClient(player, "Pet is already roaming inside your Pen!", Color3.fromRGB(118, 224, 255))
				return
			end
		end
		if #profile.roamingAnimalUids >= profile.penCapacity then
			sendPenFullNotice(player, profile)
			return
		end
		table.insert(profile.roamingAnimalUids, animalUid)
		PlotService.RefreshPlotBoardVisuals(player)
		PlotService.BroadcastAllPlotsSync()
		DataService.SyncProfile(player)
		Remotes.Get("NotifyClient"):FireClient(player, "Placed pet into your Sanctuary Pen!", Color3.fromRGB(84, 245, 148))
	end)

	Remotes.Get("EquipAnimalToPen").OnServerEvent:Connect(function(player, animalUid)
		if not checkPlotRateLimit(player, 0.18) then return end
		if typeof(animalUid) ~= "string" then return end
		local profile = DataService.GetProfile(player)
		if not profile or not profile.inventoryAnimals[animalUid] then return end
		for _, uid in ipairs(profile.roamingAnimalUids) do
			if uid == animalUid then return end
		end
		if #profile.roamingAnimalUids >= profile.penCapacity then
			sendPenFullNotice(player, profile)
			return
		end
		table.insert(profile.roamingAnimalUids, animalUid)
		PlotService.RefreshPlotBoardVisuals(player)
		PlotService.BroadcastAllPlotsSync()
		DataService.SyncProfile(player)
	end)

	Remotes.Get("UnequipPenAnimal").OnServerEvent:Connect(function(player, animalUid)
		if not checkPlotRateLimit(player, 0.18) then return end
		if typeof(animalUid) ~= "string" then return end
		local profile = DataService.GetProfile(player)
		if not profile then return end
		if animalUid == "__ALL__" then
			if #profile.roamingAnimalUids > 0 then
				table.clear(profile.roamingAnimalUids)
				PlotService.RefreshPlotBoardVisuals(player)
				PlotService.BroadcastAllPlotsSync()
				DataService.SyncProfile(player)
			end
			return
		end
		for i, uid in ipairs(profile.roamingAnimalUids) do
			if uid == animalUid then
				table.remove(profile.roamingAnimalUids, i)
				PlotService.RefreshPlotBoardVisuals(player)
				PlotService.BroadcastAllPlotsSync()
				DataService.SyncProfile(player)
				return
			end
		end
	end)

	Remotes.Get("EquipBestAnimals").OnServerEvent:Connect(function(player)
		if not checkPlotRateLimit(player, 0.50) then return end
		local profile = DataService.GetProfile(player)
		if not profile then return end
		local list: { { uid: string, income: number } } = {}
		for uid, animal in pairs(profile.inventoryAnimals) do
			table.insert(list, { uid = uid, income = AnimalConfig.ComputeIncomePerSec(animal) })
		end
		if #list == 0 then
			Remotes.Get("NotifyClient"):FireClient(player, "No pets in your Backpack yet! Rescue crates first.", Color3.fromRGB(255, 198, 62))
			return
		end
		table.sort(list, function(a, b)
			return a.income > b.income
		end)
		local limit = math.min(#list, profile.penCapacity)
		local wantedSet: { [string]: boolean } = {}
		for i = 1, limit do
			wantedSet[list[i].uid] = true
		end

		-- Preserve currently roaming pets that stay in top N so their pen positions never reset!
		local keptSet: { [string]: boolean } = {}
		local nextRoaming: { string } = {}
		for _, existingUid in ipairs(profile.roamingAnimalUids) do
			if wantedSet[existingUid] and not keptSet[existingUid] then
				table.insert(nextRoaming, existingUid)
				keptSet[existingUid] = true
			end
		end
		for i = 1, limit do
			local uid = list[i].uid
			if not keptSet[uid] then
				table.insert(nextRoaming, uid)
				keptSet[uid] = true
			end
		end
		profile.roamingAnimalUids = nextRoaming
		PlotService.RefreshPlotBoardVisuals(player)
		PlotService.BroadcastAllPlotsSync()
		DataService.SyncProfile(player)
		Remotes.Get("NotifyClient"):FireClient(player, "Equipped Best Animals to your Sanctuary Pen!", Color3.fromRGB(84, 245, 148))
	end)

	-- Rideable Animal Mount System
	Remotes.Get("MountAnimal").OnServerEvent:Connect(function(player, animalUid)
		if not checkPlotRateLimit(player, 0.25) then return end
		if typeof(animalUid) ~= "string" then return end
		local profile = DataService.GetProfile(player)
		if not profile then return end
		if animalUid == "" or player:GetAttribute("MountedAnimalUid") == animalUid then
			player:SetAttribute("MountedAnimalUid", "")
			player:SetAttribute("MountedAnimalId", "")
			player:SetAttribute("MountedAnimalMutation", "None")
			player:SetAttribute("MountedAnimalSize", 1)
			player:SetAttribute("MountedAnimalSpeedBonus", 0)
			player:SetAttribute("MountedAnimalSpeedMult", 1)
			DataService.SyncProfile(player, true)
			PlotService.RefreshPlotBoardVisuals(player)
			Remotes.Get("NotifyClient"):FireClient(player, "Dismounted animal.", Color3.fromRGB(200, 210, 225))
			return
		end
		local animal = profile.inventoryAnimals[animalUid]
		local spec = if animal then AnimalConfig.GetById(animal.speciesId) else nil
		if not animal or not spec then return end
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local stunnedUntil = tonumber(player:GetAttribute("StunnedUntil")) or 0
		if
			player:GetAttribute("OnTreadmill") == true
			or player:GetAttribute("FrozenByAdmin") == true
			or os.clock() < stunnedUntil
			or not hum
			or hum.Health <= 0
		then
			return
		end
		-- Dismount vehicle if active, and clear any Pet currently held overhead
		player:SetAttribute("IsRidingVehicle", false)
		if player:GetAttribute("HeldItemType") == "Pet" then
			player:SetAttribute("HeldItemType", "")
			player:SetAttribute("HeldItemId", "")
			player:SetAttribute("HeldItemSpecies", "")
			player:SetAttribute("HeldItemMutation", "")
			player:SetAttribute("HeldItemBiome", "")
			player:SetAttribute("HeldItemRarity", "")
			player:SetAttribute("HeldItemScale", 1)
			player:SetAttribute("HeldItemMerged", false)
		end
		local mountMult, speedBonus = AnimalConfig.ComputeMountSpeedStats(spec.id, animal.sizeRatio, animal.mutation)
		player:SetAttribute("MountedAnimalUid", animalUid)
		BadgeAwardService.OnPetMounted(player)
		player:SetAttribute("MountedAnimalId", spec.id)
		player:SetAttribute("MountedAnimalMutation", animal.mutation)
		player:SetAttribute("MountedAnimalSize", animal.sizeRatio)
		player:SetAttribute("MountedAnimalSpeedBonus", speedBonus)
		player:SetAttribute("MountedAnimalSpeedMult", mountMult)
		DataService.SyncProfile(player, true)
		PlotService.RefreshPlotBoardVisuals(player)
		Remotes.Get("NotifyClient"):FireClient(player, string.format("Riding %s (x%s Speed, +%d WalkSpeed)!", spec.name, FormatUtil.Multiplier(mountMult), speedBonus), Color3.fromRGB(84, 245, 148))
	end)

	-- Responsive step-on CashCollectorPad check (sucks up VoxelCashPile cleanly when stepping on pad)
	task.spawn(function()
		while true do
			task.wait(0.25)
			for _, player in ipairs(Players:GetPlayers()) do
				local profile = DataService.GetProfile(player)
				local pIdx = playerPlots[player.UserId]
				if profile and profile.unclaimedPenCoins >= 1 and pIdx then
					local model = PlotService.GetPlotModel(pIdx)
					local cashPad = if model then model:FindFirstChild("CashCollectorPad") else nil
					local char = player.Character
					local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
					if cashPad and cashPad:IsA("BasePart") and hrp and hrp:IsA("BasePart") then
						local rel = cashPad.CFrame:PointToObjectSpace(hrp.Position)
						if math.abs(rel.X) <= cashPad.Size.X * 0.5 + 1.2 and math.abs(rel.Z) <= cashPad.Size.Z * 0.5 + 1.2 and math.abs(rel.Y) <= 6.5 then
							PlotService.ClaimPenCoins(player)
						end
					end
				end
			end
		end
	end)

	-- Income accumulation + auto-unbox loop
	task.spawn(function()
		while true do
			task.wait(GameConfig.ECONOMY.INCOME_TICK_SECONDS)
			local now = os.time()
			for _, player in ipairs(Players:GetPlayers()) do
				local profile = DataService.GetProfile(player)
				if profile then
					local perSec = PlotService.ComputePlayerIncomePerSec(player, profile)
					local coinsOnlyChanged = false
					local cratesChanged = false
					local boardChanged = false

					local ownsAutoPass = PassManager.OwnsPass(player, "AutoUnboxCollect")
					local autoCollectOn = ownsAutoPass and (type(profile.settings) ~= "table" or (profile.settings :: any).autoCollectEnabled ~= false)
					local autoUnboxOn = ownsAutoPass and (type(profile.settings) ~= "table" or (profile.settings :: any).autoUnboxEnabled ~= false)

					if perSec > 0 then
						local gain = perSec * GameConfig.ECONOMY.INCOME_TICK_SECONDS
						if autoCollectOn then
							profile.coins += math.floor(gain)
							coinsOnlyChanged = true
						else
							profile.unclaimedPenCoins += gain
							boardChanged = true
						end
					elseif tonumber(player:GetAttribute("IncomePerSec")) ~= 0 then
						boardChanged = true
					end

					if autoUnboxOn then
						for uid, crate in pairs(profile.pendingCrates) do
							if now >= crate.unlockAt then
								PlotService.OpenCrate(player, uid)
								cratesChanged = true
								boardChanged = true
							end
						end
					end

					if boardChanged then
						PlotService.RefreshPlotBoardVisuals(player)
					end
					if cratesChanged then
						DataService.SyncProfile(player, true)
					elseif coinsOnlyChanged then
						-- Lightweight attribute update avoids sending the full profile table over the network every income tick
						player:SetAttribute("Coins", profile.coins)
					end
				end
			end
		end
	end)
end

return PlotService
