--!strict
-- DataService.luau
-- Unified DataStore (PlayerData_v2) + BanStore (BanStore_v1) with graceful Studio fallback & retry

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Types = require(game.ReplicatedStorage.Shared.Types)
local AnimalConfig = require(game.ReplicatedStorage.Config.AnimalConfig)
local GameConfig = require(game.ReplicatedStorage.Config.GameConfig)
local TrailConfig = require(game.ReplicatedStorage.Config.TrailConfig)
local VehicleConfig = require(game.ReplicatedStorage.Config.VehicleConfig)
local FormatUtil = require(game.ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)

local DataService = {}

local function getTrailMultiplier(trailId: string?): number
	if not trailId or trailId == "" then
		return 1.0
	end
	for _, t in ipairs(TrailConfig) do
		if t.id == trailId then
			return t.speedMultiplier
		end
	end
	return 1.0
end

local function getVehicleMultiplier(player: Player, vehicleId: string): number
	if player:GetAttribute("IsRidingVehicle") ~= true then
		return 1.0
	end
	for _, v in ipairs(VehicleConfig) do
		if v.id == vehicleId then
			return v.speedMultiplier
		end
	end
	return 1.0
end

local speedMetricsFn: ((Player, Types.PlayerProfileSchema) -> (number, number, number, number, number, number))? = nil
local profileSyncHooks: { (Player, Types.PlayerProfileSchema) -> () } = {}

function DataService.RegisterSpeedMetricsGetter(fn: (Player, Types.PlayerProfileSchema) -> (number, number, number, number, number, number))
	speedMetricsFn = fn
end

function DataService.RegisterProfileSyncHook(fn: (Player, Types.PlayerProfileSchema) -> ())
	table.insert(profileSyncHooks, fn)
end

local function computeSpeedMetricsFallback(player: Player, profile: Types.PlayerProfileSchema): (number, number, number, number, number, number)
	if speedMetricsFn then
		return speedMetricsFn(player, profile)
	end
	local trailMult = getTrailMultiplier(profile.equippedTrail)
	local ridingVeh = player:GetAttribute("IsRidingVehicle") == true
	local vehMult = getVehicleMultiplier(player, profile.equippedVehicle)
	local mountedUid = tostring(player:GetAttribute("MountedAnimalUid") or "")
	local ridingPet = (not ridingVeh) and (mountedUid ~= "")
	local mountMult = if ridingPet then math.max(1.0, tonumber(player:GetAttribute("MountedAnimalSpeedMult")) or 1.0) else 1.0
	local rideMult = if ridingVeh then vehMult elseif ridingPet then mountMult else 1.0
	local displayed = math.floor(profile.speedStat * trailMult * rideMult + 0.5)
	return displayed, trailMult, trailMult * rideMult, vehMult, trailMult, mountMult
end

local DATASTORE_NAME = "PlayerData_v2"
local BANSTORE_NAME = "BanStore_v1"
local ADMIN_ROLESTORE_NAME = "AdminRoles_v1"

local playerStore: DataStore? = nil
local banStore: DataStore? = nil
local adminRoleStore: DataStore? = nil
pcall(function()
	playerStore = DataStoreService:GetDataStore(DATASTORE_NAME)
	banStore = DataStoreService:GetDataStore(BANSTORE_NAME)
	adminRoleStore = DataStoreService:GetDataStore(ADMIN_ROLESTORE_NAME)
end)

export type AdminRoleGrant = {
	userId: number,
	username: string,
	title: "Owner" | "Admin",
	rank: number,
	grantedBy: string,
	updatedAt: number,
}

local profiles: { [number]: Types.PlayerProfileSchema } = {}
local memoryBans: { [number]: { expiresAt: number, reason: string, byAdmin: string } } = {}
local memoryAdminRoles: { [number]: AdminRoleGrant } = {}
local savingPlayers: { [number]: boolean } = {}
local releasedForTeleport: { [number]: boolean } = {}
local isShuttingDown = false

function DataService.BeginShutdown()
	isShuttingDown = true
end

-- ============================================================================
-- ANTI-DUPE ENGINE: Global UID Registry, Consumed Tombstones & Transaction Mutex
-- ============================================================================
local MAX_CONSUMED_HISTORY = 600
local MAX_PROCESSED_RECEIPTS = 120
local SESSION_LOCK_TTL = 75
local IS_STUDIO = RunService:IsStudio()
local SERVER_SESSION_ID = if game.JobId ~= "" then game.JobId else ("Studio_" .. HttpService:GenerateGUID(false))

local function isForeignActiveLock(oldData: any, now: number): (boolean, string)
	if type(oldData) ~= "table" or type(oldData.sessionLock) ~= "table" then
		return false, ""
	end
	local lockJob = tostring(oldData.sessionLock.jobId or "")
	local lockTime = tonumber(oldData.sessionLock.timestamp) or 0
	if lockJob == "" or lockJob == SERVER_SESSION_ID then
		return false, lockJob
	end
	-- Rapid Stop -> Play in Roblox Studio creates a new Studio_* session ID; reclaim stale Studio locks immediately
	if IS_STUDIO and string.sub(lockJob, 1, 7) == "Studio_" then
		return false, lockJob
	end
	return (now - lockTime) < SESSION_LOCK_TTL, lockJob
end

-- Maps active Item/Crate UID -> { ownerUserId, container ("PetInv" | "CrateInv" | "PendingCrate") }
local globalActiveUids: { [string]: { ownerUserId: number, container: string } } = {}
local lockedUids: { [string]: boolean } = {}
local playerTxLocks: { [number]: boolean } = {}

function DataService.NewGuid(): string
	return HttpService:GenerateGUID(false)
end

function DataService.ForceDismountIfMatches(player: Player, animalUid: string)
	if typeof(animalUid) ~= "string" or animalUid == "" then
		return
	end
	if tostring(player:GetAttribute("MountedAnimalUid") or "") == animalUid then
		player:SetAttribute("MountedAnimalUid", "")
		player:SetAttribute("MountedAnimalId", "")
		player:SetAttribute("MountedAnimalMutation", "None")
		player:SetAttribute("MountedAnimalSize", 1)
		player:SetAttribute("MountedAnimalSpeedBonus", 0)
		player:SetAttribute("MountedAnimalSpeedMult", 1)
	end
end

function DataService.HasProcessedReceipt(profile: Types.PlayerProfileSchema, purchaseId: string): boolean
	if typeof(purchaseId) ~= "string" or purchaseId == "" then
		return false
	end
	if type(profile.processedReceipts) ~= "table" then
		return false
	end
	return table.find(profile.processedReceipts, purchaseId) ~= nil
end

function DataService.MarkReceiptProcessed(profile: Types.PlayerProfileSchema, purchaseId: string)
	if typeof(purchaseId) ~= "string" or purchaseId == "" then
		return
	end
	if type(profile.processedReceipts) ~= "table" then
		profile.processedReceipts = {}
	end
	local list = profile.processedReceipts :: { string }
	if not table.find(list, purchaseId) then
		table.insert(list, purchaseId)
		while #list > MAX_PROCESSED_RECEIPTS do
			table.remove(list, 1)
		end
	end
end

function DataService.IsUidConsumed(profile: Types.PlayerProfileSchema, uid: string): boolean
	if type(profile.consumedUids) ~= "table" then
		return false
	end
	return table.find(profile.consumedUids, uid) ~= nil
end

function DataService.MarkUidConsumed(profile: Types.PlayerProfileSchema, uid: string)
	if typeof(uid) ~= "string" or uid == "" then
		return
	end
	globalActiveUids[uid] = nil
	if type(profile.consumedUids) ~= "table" then
		profile.consumedUids = {}
	end
	local list = profile.consumedUids :: { string }
	if not table.find(list, uid) then
		table.insert(list, uid)
		while #list > MAX_CONSUMED_HISTORY do
			table.remove(list, 1)
		end
	end
end

function DataService.RegisterUidOwner(uid: string, userId: number, container: string): boolean
	if typeof(uid) ~= "string" or uid == "" then
		return false
	end
	local existing = globalActiveUids[uid]
	if existing and existing.ownerUserId ~= userId then
		warn(string.format("[AntiDupe] Blocked cross-player duplicate UID %s (Owner=%d, Attempt=%d, Container=%s)", uid, existing.ownerUserId, userId, container))
		return false
	end
	globalActiveUids[uid] = {
		ownerUserId = userId,
		container = container,
	}
	return true
end

function DataService.UnregisterPlayerUids(userId: number)
	for uid, info in pairs(globalActiveUids) do
		if info.ownerUserId == userId then
			globalActiveUids[uid] = nil
			lockedUids[uid] = nil
		end
	end
end

function DataService.MintUniqueId(profile: Types.PlayerProfileSchema): (string, number)
	local nextSerial = (tonumber(profile.itemSerialCounter) or 0) + 1
	profile.itemSerialCounter = nextSerial
	local uid = HttpService:GenerateGUID(false)
	while globalActiveUids[uid] ~= nil or DataService.IsUidConsumed(profile, uid) do
		uid = HttpService:GenerateGUID(false)
	end
	return uid, nextSerial
end

function DataService.AcquireTransactionLock(userId: number, uids: { string }?): boolean
	if playerTxLocks[userId] then
		return false
	end
	if uids then
		local seenInBatch: { [string]: boolean } = {}
		for _, u in ipairs(uids) do
			if typeof(u) ~= "string" or u == "" or lockedUids[u] or seenInBatch[u] then
				return false
			end
			seenInBatch[u] = true
		end
		for _, u in ipairs(uids) do
			lockedUids[u] = true
		end
	end
	playerTxLocks[userId] = true
	return true
end

function DataService.ReleaseTransactionLock(userId: number, uids: { string }?)
	playerTxLocks[userId] = nil
	if uids then
		for _, u in ipairs(uids) do
			if typeof(u) == "string" then
				lockedUids[u] = nil
			end
		end
	end
end

function DataService.SanitizeProfileIntegrity(userId: number, profile: Types.PlayerProfileSchema): number
	local purged = 0
	if type(profile.consumedUids) ~= "table" then
		profile.consumedUids = {}
	end
	local consumedSet: { [string]: boolean } = {}
	for _, cuid in ipairs(profile.consumedUids :: { string }) do
		if type(cuid) == "string" then
			consumedSet[cuid] = true
		end
	end

	-- 1. Validate inventoryAnimals: unique UID, matches key, not consumed, not owned by another player
	if type(profile.inventoryAnimals) ~= "table" then
		profile.inventoryAnimals = {}
	end
	local seenUidsInProfile: { [string]: string } = {}
	for uidKey, animal in pairs(profile.inventoryAnimals) do
		if type(animal) ~= "table" or typeof(uidKey) ~= "string" or uidKey == "" then
			profile.inventoryAnimals[uidKey] = nil
			purged += 1
		else
			animal.uid = uidKey
			if consumedSet[uidKey] or seenUidsInProfile[uidKey] or not DataService.RegisterUidOwner(uidKey, userId, "PetInv") then
				warn(string.format("[AntiDupe] Purged duplicate/consumed Pet UID %s from userId %d", uidKey, userId))
				profile.inventoryAnimals[uidKey] = nil
				purged += 1
			else
				seenUidsInProfile[uidKey] = "PetInv"
			end
		end
	end

	-- 2. Validate pendingCrates (in Pen): unique UID, not consumed, not in PetInv
	if type(profile.pendingCrates) ~= "table" then
		profile.pendingCrates = {}
	end
	for uidKey, crate in pairs(profile.pendingCrates) do
		if type(crate) ~= "table" or typeof(uidKey) ~= "string" or uidKey == "" then
			profile.pendingCrates[uidKey] = nil
			purged += 1
		else
			crate.uid = uidKey
			if consumedSet[uidKey] or seenUidsInProfile[uidKey] or not DataService.RegisterUidOwner(uidKey, userId, "PendingCrate") then
				warn(string.format("[AntiDupe] Purged duplicate/consumed PendingCrate UID %s from userId %d", uidKey, userId))
				profile.pendingCrates[uidKey] = nil
				purged += 1
			else
				seenUidsInProfile[uidKey] = "PendingCrate"
			end
		end
	end

	-- 3. Validate crateInventory (in Backpack): mutual exclusion with pendingCrates & PetInv!
	if type(profile.crateInventory) ~= "table" then
		profile.crateInventory = {}
	end
	for uidKey, crate in pairs(profile.crateInventory) do
		if type(crate) ~= "table" or typeof(uidKey) ~= "string" or uidKey == "" then
			profile.crateInventory[uidKey] = nil
			purged += 1
		else
			crate.uid = uidKey
			if consumedSet[uidKey] or seenUidsInProfile[uidKey] or not DataService.RegisterUidOwner(uidKey, userId, "CrateInv") then
				warn(string.format("[AntiDupe] Purged duplicate/consumed Backpack Crate UID %s from userId %d", uidKey, userId))
				profile.crateInventory[uidKey] = nil
				purged += 1
			else
				seenUidsInProfile[uidKey] = "CrateInv"
			end
		end
	end

	-- 4. Deduplicate & verify roamingAnimalUids against verified inventoryAnimals
	if type(profile.roamingAnimalUids) ~= "table" then
		profile.roamingAnimalUids = {}
	end
	local cleanRoaming: { string } = {}
	local roamingSeen: { [string]: boolean } = {}
	for _, rUid in ipairs(profile.roamingAnimalUids) do
		if typeof(rUid) == "string" and not roamingSeen[rUid] and profile.inventoryAnimals[rUid] ~= nil then
			roamingSeen[rUid] = true
			table.insert(cleanRoaming, rUid)
		else
			purged += 1
		end
	end
	profile.roamingAnimalUids = cleanRoaming

	return purged
end

local function deepCopy<T>(tbl: T): T
	if type(tbl) ~= "table" then
		return tbl
	end
	local copy: any = {}
	for k, v in pairs(tbl :: any) do
		copy[k] = deepCopy(v)
	end
	return copy :: T
end

function DataService.CreateDefaultProfile(): Types.PlayerProfileSchema
	return {
		schemaVersion = 2,
		coins = GameConfig.ECONOMY.STARTING_COINS,
		gems = 0,
		speedStat = 0,
		rebirths = 0,

		penCapacity = GameConfig.PEN.STARTING_CAPACITY,
		penUpgradeLevel = 1,
		treadmillLevel = 1,
		speedLadderTier = 0,
		unclaimedPenCoins = 0,

		equippedLasso = "RopeLasso",
		ownedLassos = { RopeLasso = true },
		equippedTrail = "BreezeTrail",
		ownedTrails = { BreezeTrail = true },
		equippedVehicle = "StarterATV",
		ownedVehicles = { StarterATV = true },

		roamingAnimalUids = {},
		inventoryAnimals = {},
		crateInventory = {},
		pendingCrates = {},
		discoveredIndex = {},
		zoneIndexBonusesClaimed = {},

		dailyReward = {
			lastClaimTime = 0,
			streak = 0,
		},
		afkRewards = {
			elapsedSeconds = 0,
			claimedTiers = {},
		},
		activeBoosts = {},
		settings = deepCopy(GameConfig.DEFAULT_SETTINGS),
		analyticsMeta = {
			firstJoinTime = os.time(),
			totalPlaytimeSeconds = 0,
			onboardingStep = 0,
		},
		saveVersion = 1,
		itemSerialCounter = 0,
		consumedUids = {},
		processedReceipts = {},
		giftedPasses = {},
		revokedPasses = {},
		redeemedCodes = {},
		missions = {
			dayKey = math.floor(os.time() / 86400),
			progress = {},
			claimed = {},
		},
		lastLogoutAt = os.time(),
		pendingOfflineCash = nil,
		poacherArmorCharges = 3,
		poacherArmorRechargeAt = 0,
	}
end

local function migrateProfile(raw: any): Types.PlayerProfileSchema
	local def = DataService.CreateDefaultProfile()
	if type(raw) ~= "table" then
		return def
	end
	for k, v in pairs(def :: any) do
		if raw[k] == nil then
			raw[k] = deepCopy(v)
		end
	end
	if type(raw.settings) ~= "table" then
		raw.settings = deepCopy(GameConfig.DEFAULT_SETTINGS)
	else
		for sk, sv in pairs(GameConfig.DEFAULT_SETTINGS :: any) do
			if raw.settings[sk] == nil then
				raw.settings[sk] = sv
			end
		end
		local gq = raw.settings.graphicsQuality
		if gq ~= "Low" and gq ~= "Medium" and gq ~= "High" then
			raw.settings.graphicsQuality = "Medium"
		end
		local sm = (raw.settings :: any).skyMode
		if sm ~= "Day" and sm ~= "Sunset" and sm ~= "Night" then
			(raw.settings :: any).skyMode = if raw.settings.nightMode == true then "Night" else "Sunset"
		end
		raw.settings.nightMode = ((raw.settings :: any).skyMode == "Night")
	end
	raw.penCapacity = math.max(GameConfig.PEN.STARTING_CAPACITY, raw.penCapacity or GameConfig.PEN.STARTING_CAPACITY)
	raw.penUpgradeLevel = math.max(1, raw.penUpgradeLevel or 1)
	raw.treadmillLevel = math.clamp(math.floor(tonumber(raw.treadmillLevel) or 1), 1, GameConfig.TREADMILL.MAX_LEVEL)
	raw.speedLadderTier = math.clamp(math.floor(tonumber(raw.speedLadderTier) or 0), 0, 6)
	raw.poacherArmorCharges = math.clamp(math.floor(tonumber(raw.poacherArmorCharges) or 3), 0, 3)
	raw.poacherArmorRechargeAt = math.max(0, math.floor(tonumber(raw.poacherArmorRechargeAt) or 0))
	raw.saveVersion = math.max(1, tonumber(raw.saveVersion) or 1)
	raw.itemSerialCounter = math.max(0, tonumber(raw.itemSerialCounter) or 0)
	if type(raw.consumedUids) ~= "table" then
		raw.consumedUids = {}
	end
	if type(raw.processedReceipts) ~= "table" then
		raw.processedReceipts = {}
	end
	if type(raw.giftedPasses) ~= "table" then
		raw.giftedPasses = {}
	end
	if type(raw.revokedPasses) ~= "table" then
		raw.revokedPasses = {}
	end
	if raw.ownerCosmetics ~= nil and type(raw.ownerCosmetics) ~= "table" then
		raw.ownerCosmetics = nil
	end
	if type(raw.lastLogoutAt) ~= "number" or raw.lastLogoutAt ~= raw.lastLogoutAt or raw.lastLogoutAt < 0 then
		raw.lastLogoutAt = os.time()
	end
	if raw.pendingOfflineCash ~= nil and type(raw.pendingOfflineCash) ~= "table" then
		raw.pendingOfflineCash = nil
	end
	if type(raw.redeemedCodes) ~= "table" then
		raw.redeemedCodes = {}
	end
	if type(raw.missions) ~= "table" then
		raw.missions = {
			dayKey = math.floor(os.time() / 86400),
			progress = {},
			claimed = {},
		}
	else
		raw.missions.dayKey = tonumber(raw.missions.dayKey) or math.floor(os.time() / 86400)
		if type(raw.missions.progress) ~= "table" then
			raw.missions.progress = {}
		end
		if type(raw.missions.claimed) ~= "table" then
			raw.missions.claimed = {}
		end
	end
	if type(raw.settings.autoSellRarities) ~= "table" then
		raw.settings.autoSellRarities = {}
	end
	if type(raw.crateInventory) ~= "table" then
		raw.crateInventory = {}
	end
	if type(raw.afkRewards) ~= "table" then
		raw.afkRewards = { elapsedSeconds = 0, claimedTiers = {} }
	else
		raw.afkRewards.elapsedSeconds = math.max(0, tonumber(raw.afkRewards.elapsedSeconds) or 0)
		if type(raw.afkRewards.claimedTiers) ~= "table" then
			raw.afkRewards.claimedTiers = {}
		end
	end
	if type(raw.activeBoosts) ~= "table" then
		raw.activeBoosts = {}
	end
	if type(raw.pendingCrates) == "table" then
		local usedSlots: { [number]: boolean } = {}
		for _, c in pairs(raw.pendingCrates) do
			if type(c) == "table" and type(c.placedSlot) == "number" then
				usedSlots[c.placedSlot] = true
			end
		end
		for _, c in pairs(raw.pendingCrates) do
			if type(c) == "table" then
				if type(c.sizeScale) ~= "number" then
					c.sizeScale = GameConfig.ComputeCrateScale(tostring(c.rarity or "Common"))
				end
				if type(c.hatchDuration) ~= "number" then
					c.hatchDuration = GameConfig.ComputeHatchSeconds(tostring(c.rarity or "Common"), tostring(c.biomeId or "PineWoods"))
				end
				if type(c.placedSlot) ~= "number" then
					for s = 1, GameConfig.PEN.MAX_PLACED_CRATES do
						if not usedSlots[s] then
							usedSlots[s] = true
							c.placedSlot = s
							break
						end
					end
				end
			end
		end
	end
	raw.schemaVersion = 2
	return raw :: Types.PlayerProfileSchema
end

function DataService.CheckBan(userId: number): (boolean, string?)
	local mem = memoryBans[userId]
	if mem then
		if mem.expiresAt == 0 or mem.expiresAt > os.time() then
			return true, mem.reason
		else
			memoryBans[userId] = nil
		end
	end
	if banStore then
		local checkSucceeded = false
		for attempt = 1, 3 do
			local ok, data = pcall(function()
				return (banStore :: DataStore):GetAsync("ban_" .. tostring(userId))
			end)
			if ok then
				checkSucceeded = true
				if type(data) == "table" then
					if data.expiresAt == 0 or data.expiresAt > os.time() then
						return true, tostring(data.reason or "Banned by Moderator")
					end
				end
				break
			elseif string.find(tostring(data), "StudioAccessToApisNotAllowed", 1, true) then
				banStore = nil
				playerStore = nil
				checkSucceeded = true
				break
			end
			task.wait(0.35 * attempt)
		end
		if banStore and not checkSucceeded then
			warn(string.format("[DataService] CheckBan DataStore failure for userId %d — failing closed", userId))
			return true, "Could not verify account status safely (DataStore busy). Please rejoin!"
		end
	end
	return false, nil
end

function DataService.BanUser(userId: number, durationSeconds: number, reason: string, byAdmin: string)
	local expiresAt = if durationSeconds <= 0 then 0 else os.time() + durationSeconds
	local record = {
		expiresAt = expiresAt,
		reason = reason,
		byAdmin = byAdmin,
		createdAt = os.time(),
	}
	memoryBans[userId] = record
	if banStore then
		pcall(function()
			(banStore :: DataStore):SetAsync("ban_" .. tostring(userId), record)
		end)
	end
	local target = Players:GetPlayerByUserId(userId)
	if target then
		target:Kick("You have been banned: " .. reason)
	end
end

function DataService.UnbanUser(userId: number)
	memoryBans[userId] = nil
	if banStore then
		pcall(function()
			(banStore :: DataStore):RemoveAsync("ban_" .. tostring(userId))
		end)
	end
end

function DataService.GetAdminRoleGrant(userId: number, username: string): AdminRoleGrant?
	local cached = memoryAdminRoles[userId]
	if cached then
		if cached.userId == userId and string.lower(cached.username) == string.lower(username) then
			return cached
		end
		return nil
	end
	if adminRoleStore then
		local ok, data = pcall(function()
			return (adminRoleStore :: DataStore):GetAsync("role_" .. tostring(userId))
		end)
		if ok and type(data) == "table" then
			local recUid = tonumber(data.userId)
			local recName = tostring(data.username or "")
			local recTitle = tostring(data.title or "")
			local recRank = tonumber(data.rank) or 0
			if recUid == userId and recName ~= "" and string.lower(recName) == string.lower(username) and (recTitle == "Owner" or recTitle == "Admin") and recRank >= 2 then
				local grant: AdminRoleGrant = {
					userId = recUid,
					username = recName,
					title = recTitle :: any,
					rank = recRank,
					grantedBy = tostring(data.grantedBy or "Owner"),
					updatedAt = tonumber(data.updatedAt) or os.time(),
				}
				memoryAdminRoles[userId] = grant
				return grant
			end
		elseif not ok and string.find(tostring(data), "StudioAccessToApisNotAllowed", 1, true) then
			adminRoleStore = nil
		end
	end
	return nil
end

function DataService.GetAdminRoleGrantByUserId(userId: number): AdminRoleGrant?
	local cached = memoryAdminRoles[userId]
	if cached then
		return cached
	end
	if adminRoleStore then
		local ok, data = pcall(function()
			return (adminRoleStore :: DataStore):GetAsync("role_" .. tostring(userId))
		end)
		if ok and type(data) == "table" then
			local recUid = tonumber(data.userId)
			local recName = tostring(data.username or "")
			local recTitle = tostring(data.title or "")
			local recRank = tonumber(data.rank) or 0
			if recUid == userId and recName ~= "" and (recTitle == "Owner" or recTitle == "Admin") and recRank >= 2 then
				local grant: AdminRoleGrant = {
					userId = recUid,
					username = recName,
					title = recTitle :: any,
					rank = recRank,
					grantedBy = tostring(data.grantedBy or "Owner"),
					updatedAt = tonumber(data.updatedAt) or os.time(),
				}
				memoryAdminRoles[userId] = grant
				return grant
			end
		elseif not ok and string.find(tostring(data), "StudioAccessToApisNotAllowed", 1, true) then
			adminRoleStore = nil
		end
	end
	return nil
end

function DataService.SetAdminRoleGrant(userId: number, username: string, title: "Owner" | "Admin", rank: number, grantedBy: string)
	local grant: AdminRoleGrant = {
		userId = userId,
		username = username,
		title = title,
		rank = rank,
		grantedBy = grantedBy,
		updatedAt = os.time(),
	}
	memoryAdminRoles[userId] = grant
	if adminRoleStore then
		pcall(function()
			(adminRoleStore :: DataStore):SetAsync("role_" .. tostring(userId), grant)
		end)
	end
end

function DataService.RemoveAdminRoleGrant(userId: number)
	memoryAdminRoles[userId] = nil
	if adminRoleStore then
		pcall(function()
			(adminRoleStore :: DataStore):RemoveAsync("role_" .. tostring(userId))
		end)
	end
end

function DataService.ResetProfileData(player: Player): Types.PlayerProfileSchema?
	local uid = player.UserId
	local old = profiles[uid]
	local oldVer = if old then (tonumber(old.saveVersion) or 1) else 1
	DataService.UnregisterPlayerUids(uid)
	local fresh = DataService.CreateDefaultProfile()
	fresh.saveVersion = oldVer + 1
	profiles[uid] = fresh
	DataService.SaveProfile(player, false)
	DataService.SyncProfile(player)
	return fresh
end

-- Owner-only helper: revokes or restores GamePass keys directly in DataStore for an offline (or cross-server) UserId.
function DataService.UpdateOfflinePassRevocation(userId: number, passKeys: { string }, revoke: boolean): (boolean, string)
	if type(userId) ~= "number" or userId <= 0 then
		return false, "Invalid UserId."
	end
	userId = math.floor(userId)
	if profiles[userId] ~= nil then
		return false, "ONLINE_LOCAL"
	end
	if not playerStore then
		return false, "DataStore unavailable (Studio API Access is OFF)."
	end
	local key = "player_" .. tostring(userId)
	local ok, err = pcall(function()
		(playerStore :: DataStore):UpdateAsync(key, function(oldData: any)
			local data = if type(oldData) == "table" then oldData else DataService.CreateDefaultProfile()
			if type(data.giftedPasses) ~= "table" then
				data.giftedPasses = {}
			end
			if type(data.revokedPasses) ~= "table" then
				data.revokedPasses = {}
			end
			for _, pk in ipairs(passKeys) do
				if revoke then
					data.giftedPasses[pk] = nil
					data.revokedPasses[pk] = true
				else
					data.revokedPasses[pk] = nil
				end
			end
			-- Do NOT increment saveVersion here: if the target is currently online in another server,
			-- bumping cloud saveVersion would trip AntiDupe's stale-save guard on that server before
			-- MessagingService delivers RemotePassRevokeSync.
			return data
		end)
	end)
	if not ok then
		return false, "DataStore error: " .. tostring(err)
	end
	return true, "Saved to DataStore"
end

-- Owner-only read-only DataStore lookup for offline players (never touches sessionLock!)
function DataService.InspectOfflineProfile(userId: number): (any?, string?)
	if type(userId) ~= "number" or userId <= 0 then
		return nil, "Invalid UserId."
	end
	userId = math.floor(userId)
	local localProf = profiles[userId]
	if localProf then
		return localProf, "ONLINE_LOCAL"
	end
	if not playerStore then
		return nil, "DataStore unavailable (Studio API Access is OFF)."
	end
	local key = "player_" .. tostring(userId)
	local ok, data = pcall(function()
		return (playerStore :: DataStore):GetAsync(key)
	end)
	if not ok then
		return nil, "DataStore read failed: " .. tostring(data)
	end
	if type(data) ~= "table" then
		return nil, "No saved profile found for UserId " .. tostring(userId)
	end
	return data, "OFFLINE"
end

-- Owner-only safe offline wipe (bumps saveVersion & resets to default profile; blocks if active lock on another server unless force)
function DataService.WipeOfflineProfile(userId: number): (boolean, string)
	if type(userId) ~= "number" or userId <= 0 then
		return false, "Invalid UserId."
	end
	userId = math.floor(userId)
	if profiles[userId] ~= nil then
		return false, "ONLINE_LOCAL"
	end
	if not playerStore then
		return false, "DataStore unavailable (Studio API Access is OFF)."
	end
	local key = "player_" .. tostring(userId)
	local blockedByLock = false
	local ok, err = pcall(function()
		(playerStore :: DataStore):UpdateAsync(key, function(oldData: any)
			local now = os.time()
			if isForeignActiveLock(oldData, now) then
				blockedByLock = true
				return nil
			end
			local oldVer = if type(oldData) == "table" then (tonumber(oldData.saveVersion) or 1) else 1
			local fresh = DataService.CreateDefaultProfile()
			fresh.saveVersion = oldVer + 1
			fresh.sessionLock = nil
			return fresh
		end)
	end)
	if not ok then
		return false, "DataStore error: " .. tostring(err)
	end
	if blockedByLock then
		return false, "Target is currently online in another server (sessionLock active). Ban first, then wipe after they disconnect."
	end
	return true, "Offline profile wiped cleanly!"
end

function DataService.LoadProfile(player: Player): (Types.PlayerProfileSchema?, string?)
	local userId = player.UserId
	releasedForTeleport[userId] = nil
	local key = "player_" .. tostring(userId)
	local loaded: any = nil
	local loadSucceeded = false
	local blockedByActiveLock = false

	if playerStore then
		for attempt = 1, 4 do
			local lockedByOther = false
			local ok, result = pcall(function()
				return (playerStore :: DataStore):UpdateAsync(key, function(oldData: any)
					local now = os.time()
					if isForeignActiveLock(oldData, now) then
						lockedByOther = true
						return nil
					end
					if type(oldData) ~= "table" then
						local fresh = DataService.CreateDefaultProfile()
						fresh.sessionLock = { jobId = SERVER_SESSION_ID, timestamp = now }
						return fresh
					end
					oldData.sessionLock = { jobId = SERVER_SESSION_ID, timestamp = now }
					return oldData
				end)
			end)
			if ok and not lockedByOther then
				loaded = result
				loadSucceeded = true
				print(string.format("[DataService] Loaded DataStore profile for %s (%s)", player.Name, if result then "existing" else "new"))
				break
			end
			if lockedByOther then
				blockedByActiveLock = true
			end
			if not ok and string.find(tostring(result), "StudioAccessToApisNotAllowed", 1, true) then
				warn("[DataService] Studio API Access is OFF. Enable 'Enable Studio Access to API Services' in Game Settings -> Security for cloud DataStore persistence in Studio.")
				playerStore = nil
				banStore = nil
				loadSucceeded = true
				break
			end
			task.wait(0.75 * attempt)
		end

		if playerStore and not loadSucceeded then
			if blockedByActiveLock then
				warn(string.format("[AntiDupe] Rejected join for %s: profile sessionLock still active on another server!", player.Name))
				return nil, "Your save data is still closing on another server. Please rejoin in a few seconds!"
			end
			warn(string.format("[AntiDupe] Rejected join for %s: DataStore failed to load safely.", player.Name))
			return nil, "Could not load your save data safely (DataStore busy). Please rejoin!"
		end
	end

	local profile = migrateProfile(loaded)
	DataService.SanitizeProfileIntegrity(userId, profile)
	profiles[userId] = profile
	return profile, nil
end

function DataService.SaveProfile(player: Player, releaseSessionLock: boolean?): boolean
	local uid = player.UserId
	if releasedForTeleport[uid] then
		return true
	end
	if savingPlayers[uid] then
		if isShuttingDown and IS_STUDIO then
			return true
		end
		local waited = 0
		while savingPlayers[uid] and waited < (if IS_STUDIO then 1.0 else 2.5) do
			task.wait(0.1)
			waited += 0.1
		end
		if savingPlayers[uid] then
			return false
		end
	end
	local profile = profiles[uid]
	if not profile then
		return false
	end
	DataService.SanitizeProfileIntegrity(uid, profile)
	if not playerStore then
		return true
	end
	savingPlayers[uid] = true
	local key = "player_" .. tostring(uid)
	local maxAttempts = if (isShuttingDown and IS_STUDIO) then 1 else 3
	for attempt = 1, maxAttempts do
		local rejectedByVersion = false
		local ok, err = pcall(function()
			(playerStore :: DataStore):UpdateAsync(key, function(oldData: any)
				local now = os.time()
				local hasForeignLock, lockJob = isForeignActiveLock(oldData, now)
				if hasForeignLock then
					warn(string.format("[AntiDupe] Blocked save overwrite for %s (owned by server %s)", player.Name, lockJob))
					rejectedByVersion = true
					return nil
				end
				local oldVer = if type(oldData) == "table" then (tonumber(oldData.saveVersion) or 0) else 0
				local curVer = tonumber(profile.saveVersion) or 1
				if oldVer > curVer then
					warn(string.format("[AntiDupe] Blocked stale save overwrite for %s (LocalVer=%d < CloudVer=%d)", player.Name, curVer, oldVer))
					rejectedByVersion = true
					return nil
				end
				local nextVer = math.max(oldVer, curVer) + 1
				profile.saveVersion = nextVer
				profile.lastLogoutAt = now
				local snapshot = deepCopy(profile)
				if releaseSessionLock then
					snapshot.sessionLock = nil
				else
					snapshot.sessionLock = { jobId = SERVER_SESSION_ID, timestamp = now }
				end
				return snapshot
			end)
		end)
		if ok then
			savingPlayers[uid] = nil
			if not rejectedByVersion then
				print(string.format("[DataService] Saved DataStore profile for %s (Coins=%s, Speed=%s)", player.Name, tostring(profile.coins), tostring(profile.speedStat)))
			end
			return not rejectedByVersion
		end
		if string.find(tostring(err), "StudioAccessToApisNotAllowed", 1, true) then
			playerStore = nil
			savingPlayers[uid] = nil
			return true
		end
		if attempt < maxAttempts then
			task.wait(0.4 * attempt)
		end
	end
	savingPlayers[uid] = nil
	return false
end

function DataService.GetProfile(player: Player): Types.PlayerProfileSchema?
	return profiles[player.UserId]
end

function DataService.FlushAndReleaseForTeleport(player: Player): boolean
	local uid = player.UserId
	local ok = DataService.SaveProfile(player, true)
	if ok then
		releasedForTeleport[uid] = true
	end
	return ok
end

function DataService.RestoreAfterFailedTeleport(player: Player)
	releasedForTeleport[player.UserId] = nil
end

function DataService.ReleaseProfile(player: Player)
	local uid = player.UserId
	if not releasedForTeleport[uid] then
		DataService.SaveProfile(player, true)
	end
	releasedForTeleport[uid] = nil
	DataService.UnregisterPlayerUids(uid)
	playerTxLocks[uid] = nil
	savingPlayers[uid] = nil
	profiles[uid] = nil
end

local function computeCrateVariantIdx(speciesId: any, fallback: number): number
	if typeof(speciesId) == "string" and speciesId ~= "" then
		local spec = AnimalConfig.GetById(speciesId)
		if spec then
			return (spec.indexNumber % 3) + 1
		end
	end
	return ((math.max(1, fallback) - 1) % 3) + 1
end

local function buildClientProfilePayload(profile: Types.PlayerProfileSchema): { [string]: any }
	-- Sanitize crateInventory: never replicate hidden speciesId, customSizeRatio, customMutation, or internal anti-dupe metadata
	local safeCrateInv: { [string]: any } = {}
	if type(profile.crateInventory) == "table" then
		local idx = 0
		for uid, cr in pairs(profile.crateInventory) do
			idx += 1
			safeCrateInv[uid] = {
				uid = cr.uid,
				biomeId = cr.biomeId,
				rarity = cr.rarity,
				variantIdx = cr.variantIdx or computeCrateVariantIdx(cr.speciesId, idx),
				sizeScale = cr.sizeScale,
				hatchDuration = cr.hatchDuration,
				acquiredAt = cr.acquiredAt,
				originSource = cr.originSource,
			}
		end
	end

	-- Sanitize pendingCrates: hide unhatched RNG outcomes until OpenCrate reveals them
	local safePendingCrates: { [string]: any } = {}
	if type(profile.pendingCrates) == "table" then
		local idx = 0
		for uid, cr in pairs(profile.pendingCrates) do
			idx += 1
			safePendingCrates[uid] = {
				uid = cr.uid,
				biomeId = cr.biomeId,
				rarity = cr.rarity,
				variantIdx = cr.variantIdx or computeCrateVariantIdx(cr.speciesId, tonumber(cr.placedSlot) or idx),
				unlockAt = cr.unlockAt,
				hatchDuration = cr.hatchDuration,
				placedSlot = cr.placedSlot,
				sizeScale = cr.sizeScale,
				localX = cr.localX,
				localZ = cr.localZ,
				originSource = cr.originSource,
			}
		end
	end

	-- Sanitize inventoryAnimals: omit internal anti-dupe audit fields (serialNonce/mintedByUserId/parentUids)
	local safeAnimals: { [string]: any } = {}
	if type(profile.inventoryAnimals) == "table" then
		for uid, a in pairs(profile.inventoryAnimals) do
			safeAnimals[uid] = {
				uid = a.uid,
				speciesId = a.speciesId,
				sizeRatio = a.sizeRatio,
				weightKg = a.weightKg,
				mutation = a.mutation,
				locked = a.locked,
				acquiredAt = a.acquiredAt,
				originSource = a.originSource,
			}
		end
	end

	-- Whitelist ONLY client-needed profile fields (omits sessionLock, consumedUids, processedReceipts, saveVersion, revokedPasses, lastPendingProductKey, etc.)
	return {
		schemaVersion = profile.schemaVersion,
		coins = profile.coins,
		gems = profile.gems,
		speedStat = profile.speedStat,
		rebirths = profile.rebirths,
		penCapacity = profile.penCapacity,
		penUpgradeLevel = profile.penUpgradeLevel,
		treadmillLevel = profile.treadmillLevel,
		speedLadderTier = profile.speedLadderTier,
		unclaimedPenCoins = profile.unclaimedPenCoins,
		equippedLasso = profile.equippedLasso,
		ownedLassos = profile.ownedLassos,
		equippedTrail = profile.equippedTrail,
		ownedTrails = profile.ownedTrails,
		equippedVehicle = profile.equippedVehicle,
		ownedVehicles = profile.ownedVehicles,
		roamingAnimalUids = profile.roamingAnimalUids,
		inventoryAnimals = safeAnimals,
		crateInventory = safeCrateInv,
		pendingCrates = safePendingCrates,
		discoveredIndex = profile.discoveredIndex,
		zoneIndexBonusesClaimed = profile.zoneIndexBonusesClaimed,
		dailyReward = profile.dailyReward,
		afkRewards = profile.afkRewards,
		activeBoosts = profile.activeBoosts,
		settings = profile.settings,
		analyticsMeta = profile.analyticsMeta,
		giftedPasses = profile.giftedPasses,
		redeemedCodes = profile.redeemedCodes,
		missions = profile.missions,
		pendingOfflineCash = profile.pendingOfflineCash,
	}
end

--- Apply shared Rebirth reset (increments rebirths, dismounts treadmill, resets Cash & Treadmill Lv.1, fires VFX).
function DataService.ApplyRebirthReset(player: Player, profile: Types.PlayerProfileSchema)
	profile.rebirths += 1
	if player:GetAttribute("OnTreadmill") == true then
		player:SetAttribute("OnTreadmill", false)
		Remotes.Get("TreadmillState"):FireClient(player, false, nil)
	end
	profile.coins = 0
	profile.unclaimedPenCoins = 0
	profile.treadmillLevel = 1
	player:SetAttribute("Coins", 0)
	player:SetAttribute("Rebirths", profile.rebirths)
	player:SetAttribute("TreadmillLevel", 1)
	Remotes.Get("PlayWorldVFX"):FireAllClients({
		kind = "RebirthAscend",
		userId = player.UserId,
		rebirths = profile.rebirths,
	})
end

function DataService.SyncProfile(player: Player, skipSanitize: boolean?)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	if not skipSanitize then
		DataService.SanitizeProfileIntegrity(player.UserId, profile)
	end
	local displayedSpeed, baseMult, totalMult, vehMult, trailMult, mountMult = computeSpeedMetricsFallback(player, profile)
	player:SetAttribute("Coins", profile.coins)
	player:SetAttribute("Rebirths", profile.rebirths)
	player:SetAttribute("TreadmillLevel", math.clamp(math.floor(tonumber(profile.treadmillLevel) or 1), 1, GameConfig.TREADMILL.MAX_LEVEL))
	player:SetAttribute("SpeedLadderTier", math.clamp(math.floor(tonumber(profile.speedLadderTier) or 0), 0, 6))
	player:SetAttribute("EquippedTrail", profile.equippedTrail or "")
	player:SetAttribute("EquippedVehicle", profile.equippedVehicle or "StarterATV")
	player:SetAttribute("EffectiveSpeedStat", displayedSpeed)
	player:SetAttribute("BaseSpeedMult", baseMult)
	player:SetAttribute("TotalSpeedMult", totalMult)
	player:SetAttribute("TrailSpeedMult", trailMult)
	player:SetAttribute("VehicleSpeedMult", vehMult)
	player:SetAttribute("MountSpeedMult", mountMult)
	if type(profile.settings) == "table" then
		local st: any = profile.settings
		player:SetAttribute("Setting_compactPetSize", st.compactPetSize == true)
		player:SetAttribute("Setting_disableVFX", st.disableVFX == true)
		player:SetAttribute("Setting_disableShadows", st.disableShadows == true)
		player:SetAttribute("Setting_showPetNames", st.showPetNames ~= false)
		player:SetAttribute("Setting_petOutline", st.petOutline ~= false)
		local resolvedSkyMode = (st :: any).skyMode
		if resolvedSkyMode ~= "Day" and resolvedSkyMode ~= "Sunset" and resolvedSkyMode ~= "Night" then
			resolvedSkyMode = if st.nightMode == true then "Night" else "Sunset"
		end
		player:SetAttribute("Setting_nightMode", resolvedSkyMode == "Night")
		player:SetAttribute("Setting_skyMode", resolvedSkyMode)
		player:SetAttribute("Setting_lowVFX", st.lowVFX == true)
		player:SetAttribute("Setting_hideOwnAnimals", st.hideOwnAnimals == true)
		player:SetAttribute("Setting_hideOtherAnimals", st.hideOtherAnimals == true)
		player:SetAttribute("Setting_hideOwnCrates", st.hideOwnCrates == true)
	end
	player:SetAttribute(
		"ActiveRideMode",
		if player:GetAttribute("IsRidingVehicle") == true
			then "Vehicle"
			elseif tostring(player:GetAttribute("MountedAnimalUid") or "") ~= "" then "Pet"
			else "Foot"
	)

	local ls = player:FindFirstChild("leaderstats")
	local spd = if ls then ls:FindFirstChild("Speed") else nil
	if spd and spd:IsA("StringValue") then
		spd.Value = FormatUtil.Number(displayedSpeed)
	end
	for _, hook in ipairs(profileSyncHooks) do
		local ok, hookErr = pcall(hook, player, profile)
		if not ok then
			warn("[DataService] ProfileSyncHook error:", hookErr)
		end
	end
	Remotes.Get("ProfileSync"):FireClient(player, buildClientProfilePayload(profile))
end

function DataService.StartAutoSaveLoop()
	task.spawn(function()
		while true do
			task.wait(90)
			local list = Players:GetPlayers()
			for idx, player in ipairs(list) do
				local prof = profiles[player.UserId]
				if prof then
					prof.analyticsMeta.totalPlaytimeSeconds += 90
					-- Stagger DataStore writes across players to prevent simultaneous 90s QPS & server latency spikes
					task.delay((idx - 1) * 1.2, function()
						if player.Parent and profiles[player.UserId] then
							DataService.SaveProfile(player)
						end
					end)
				end
			end
		end
	end)
end

return DataService
