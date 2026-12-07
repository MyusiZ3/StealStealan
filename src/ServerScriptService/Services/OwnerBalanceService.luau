--!strict
-- OwnerBalanceService.luau
-- Strictly Server-Side Zero-Trust Owner-Only (Rank >= 3) Speed & Biome Balance Tuning Service.
-- Provisions OwnerUI.OwnerBalancePanel LocalScript exclusively to server-verified Owners (never in StarterGui).
-- Persists live tuning to DataStore and relays updates across all servers via MessagingService.

local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AdminService = require(script.Parent.AdminService)
local DataService = require(script.Parent.DataService)

local OwnerBalanceService = {}

local STORE_NAME = "OwnerBalanceTuning_v1"
local STORE_KEY = "SpeedBiomeConfig_v1"
local MESSAGING_TOPIC = "StealStealan_OwnerBalance_v1"

local balanceStore: DataStore? = nil
pcall(function()
	balanceStore = DataStoreService:GetDataStore(STORE_NAME)
end)

export type BiomeBalanceEntry = {
	recommendedSpeed: number,
	speedPenalty: number,
	poacherSpeed: number,
	bossSpeed: number,
	patrolSpeed: number,
	returnSpeed: number,
}

export type OwnerBalanceSnapshot = {
	baseWalkSpeed: number,
	logScale: number,
	maxWalkSpeed: number,
	biomeDragStrength: number?,
	biomeDragMinMult: number?,
	maxTowWeightPenalty: number?,
	useChaseRatioCap: boolean,
	guardChaseRatio: number,
	bossChaseRatio: number,
	petIncomeMult: number,
	treadmillCostMult: number,
	penCostMult: number,
	rebirthBaseCoins: number,
	rebirthGrowth: number,
	rebirthBaseSpeed: number,
	rebirthIncomeBonus: number,
	rebirthCurveVersion: number?,
	biomes: { [string]: BiomeBalanceEntry },
	hatchSeconds: { [string]: number },
	updatedAt: number,
	updatedBy: string,
}

-- Capture immutable factory defaults before any DataStore override is applied
local DEFAULT_CONFIG: OwnerBalanceSnapshot = {
	baseWalkSpeed = GameConfig.SPEED.BASE_WALK_SPEED,
	logScale = GameConfig.SPEED.STAT_TO_WALKSPEED_LOG_SCALE,
	maxWalkSpeed = GameConfig.SPEED.MAX_EFFECTIVE_WALKSPEED,
	biomeDragStrength = GameConfig.SPEED.BIOME_DRAG_STRENGTH,
	biomeDragMinMult = GameConfig.SPEED.BIOME_DRAG_MIN_MULT,
	maxTowWeightPenalty = GameConfig.SPEED.MAX_TOW_WEIGHT_PENALTY,
	useChaseRatioCap = GameConfig.SPEED.USE_CHASE_RATIO_CAP == true,
	guardChaseRatio = tonumber(GameConfig.SPEED.GUARD_CHASE_RATIO) or 0.72,
	bossChaseRatio = tonumber(GameConfig.SPEED.BOSS_CHASE_RATIO) or 0.80,
	petIncomeMult = GameConfig.ECONOMY_TUNING.PET_INCOME_MULT,
	treadmillCostMult = GameConfig.ECONOMY_TUNING.TREADMILL_COST_MULT,
	penCostMult = GameConfig.ECONOMY_TUNING.PEN_COST_MULT,
	rebirthBaseCoins = GameConfig.ECONOMY.REBIRTH_BASE_COINS,
	rebirthGrowth = GameConfig.ECONOMY.REBIRTH_GROWTH,
	rebirthBaseSpeed = GameConfig.ECONOMY.REBIRTH_BASE_SPEED,
	rebirthIncomeBonus = GameConfig.ECONOMY.REBIRTH_INCOME_BONUS,
	rebirthCurveVersion = 2,
	biomes = {},
	updatedAt = 0,
	hatchSeconds = table.clone(GameConfig.UNBOX_SECONDS :: { [string]: number }),
	updatedBy = "Default",
}
for _, b in ipairs(BiomeConfig) do
	DEFAULT_CONFIG.biomes[b.id] = {
		recommendedSpeed = b.recommendedSpeed,
		speedPenalty = b.speedPenalty,
		poacherSpeed = b.poacherSpeed,
		bossSpeed = b.bossSpeed,
		patrolSpeed = tonumber(b.patrolSpeed) or math.max(6, math.floor(b.poacherSpeed * 0.65 + 0.5)),
		returnSpeed = tonumber(b.returnSpeed) or math.max(10, math.floor(b.bossSpeed * 1.55 + 0.5)),
	}
end

local currentSnapshot: OwnerBalanceSnapshot = {
	baseWalkSpeed = DEFAULT_CONFIG.baseWalkSpeed,
	logScale = DEFAULT_CONFIG.logScale,
	maxWalkSpeed = DEFAULT_CONFIG.maxWalkSpeed,
	biomeDragStrength = DEFAULT_CONFIG.biomeDragStrength,
	biomeDragMinMult = DEFAULT_CONFIG.biomeDragMinMult,
	maxTowWeightPenalty = DEFAULT_CONFIG.maxTowWeightPenalty,
	useChaseRatioCap = DEFAULT_CONFIG.useChaseRatioCap,
	guardChaseRatio = DEFAULT_CONFIG.guardChaseRatio,
	bossChaseRatio = DEFAULT_CONFIG.bossChaseRatio,
	petIncomeMult = DEFAULT_CONFIG.petIncomeMult,
	treadmillCostMult = DEFAULT_CONFIG.treadmillCostMult,
	penCostMult = DEFAULT_CONFIG.penCostMult,
	rebirthBaseCoins = DEFAULT_CONFIG.rebirthBaseCoins,
	rebirthGrowth = DEFAULT_CONFIG.rebirthGrowth,
	rebirthBaseSpeed = DEFAULT_CONFIG.rebirthBaseSpeed,
	rebirthIncomeBonus = DEFAULT_CONFIG.rebirthIncomeBonus,
	rebirthCurveVersion = DEFAULT_CONFIG.rebirthCurveVersion,
	biomes = {},
	updatedAt = 0,
	hatchSeconds = table.clone(DEFAULT_CONFIG.hatchSeconds),
	updatedBy = "Default",
}
for id, entry in pairs(DEFAULT_CONFIG.biomes) do
	currentSnapshot.biomes[id] = table.clone(entry)
end

local onBalanceAppliedCallbacks: { () -> () } = {}
local lastCommandAt: { [number]: number } = {}

function OwnerBalanceService.RegisterAppliedCallback(fn: () -> ())
	table.insert(onBalanceAppliedCallbacks, fn)
end

local function clampFinite(raw: any, minV: number, maxV: number, fallback: number): number
	local n: number? = nil
	if type(raw) == "number" then
		n = raw
	elseif type(raw) == "string" then
		n = FormatUtil.ParsePureInteger(raw) or tonumber(raw)
	end
	if not n or n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return math.clamp(n, minV, maxV)
end

local function sanitizeSnapshot(raw: any, actorName: string): OwnerBalanceSnapshot
	local src = if type(raw) == "table" then raw else {}
	local useCap = if type(src.useChaseRatioCap) == "boolean" then src.useChaseRatioCap else currentSnapshot.useChaseRatioCap
	local out: OwnerBalanceSnapshot = {
		baseWalkSpeed = math.floor(clampFinite(src.baseWalkSpeed, 10, 60, currentSnapshot.baseWalkSpeed) * 10 + 0.5) / 10,
		logScale = math.floor(clampFinite(src.logScale, 2.0, 25.0, currentSnapshot.logScale) * 100 + 0.5) / 100,
		maxWalkSpeed = math.floor(clampFinite(src.maxWalkSpeed, 60, 450, currentSnapshot.maxWalkSpeed) + 0.5),
		biomeDragStrength = math.floor(clampFinite(src.biomeDragStrength, 0.1, 1.5, currentSnapshot.biomeDragStrength or GameConfig.SPEED.BIOME_DRAG_STRENGTH) * 100 + 0.5) / 100,
		biomeDragMinMult = math.floor(clampFinite(src.biomeDragMinMult, 0.10, 0.80, currentSnapshot.biomeDragMinMult or GameConfig.SPEED.BIOME_DRAG_MIN_MULT) * 100 + 0.5) / 100,
		maxTowWeightPenalty = math.floor(clampFinite(src.maxTowWeightPenalty, 0.15, 0.80, currentSnapshot.maxTowWeightPenalty or GameConfig.SPEED.MAX_TOW_WEIGHT_PENALTY) * 100 + 0.5) / 100,
		useChaseRatioCap = useCap,
		guardChaseRatio = math.floor(clampFinite(src.guardChaseRatio, 0.25, 1.50, currentSnapshot.guardChaseRatio) * 100 + 0.5) / 100,
		bossChaseRatio = math.floor(clampFinite(src.bossChaseRatio, 0.25, 1.60, currentSnapshot.bossChaseRatio) * 100 + 0.5) / 100,
		petIncomeMult = math.floor(clampFinite(src.petIncomeMult, 0.0001, 1000, currentSnapshot.petIncomeMult) * 10000 + 0.5) / 10000,
		treadmillCostMult = clampFinite(src.treadmillCostMult, 0.01, 1e15, currentSnapshot.treadmillCostMult),
		penCostMult = clampFinite(src.penCostMult, 0.01, 1e15, currentSnapshot.penCostMult),
		rebirthBaseCoins = math.floor(clampFinite(src.rebirthBaseCoins, 100, 1e27, currentSnapshot.rebirthBaseCoins) + 0.5),
		rebirthGrowth = math.floor(clampFinite(src.rebirthGrowth, 1.2, 100, currentSnapshot.rebirthGrowth) * 100 + 0.5) / 100,
		rebirthBaseSpeed = math.floor(clampFinite(src.rebirthBaseSpeed, 50, 1e12, currentSnapshot.rebirthBaseSpeed) + 0.5),
		rebirthIncomeBonus = math.floor(clampFinite(src.rebirthIncomeBonus, 0.05, 20, currentSnapshot.rebirthIncomeBonus) * 100 + 0.5) / 100,
		rebirthCurveVersion = 2,
		biomes = {},
		hatchSeconds = {},
		updatedAt = os.time(),
		updatedBy = actorName,
	}

	local rawHatch = if type(src.hatchSeconds) == "table" then src.hatchSeconds else {}
	for _, rarity in ipairs(GameConfig.RARITY_ORDER) do
		out.hatchSeconds[rarity] = math.round(clampFinite(rawHatch[rarity], 2, 604800, currentSnapshot.hatchSeconds[rarity]))
	end

	local rawBiomes = if type(src.biomes) == "table" then src.biomes else {}
	for _, b in ipairs(BiomeConfig) do
		local def = DEFAULT_CONFIG.biomes[b.id]
		local cur = currentSnapshot.biomes[b.id] or def
		local rb = if type(rawBiomes[b.id]) == "table" then rawBiomes[b.id] else {}
		local poacherSpd = math.floor(clampFinite(rb.poacherSpeed, 6, 350, cur.poacherSpeed) + 0.5)
		local bossSpd = math.floor(clampFinite(rb.bossSpeed, 6, 380, cur.bossSpeed) + 0.5)
		local patrolFallback = cur.patrolSpeed or def.patrolSpeed
		local returnFallback = cur.returnSpeed or def.returnSpeed
		out.biomes[b.id] = {
			recommendedSpeed = math.floor(clampFinite(rb.recommendedSpeed, 1, 1e30, cur.recommendedSpeed) + 0.5),
			speedPenalty = math.floor(clampFinite(rb.speedPenalty, 0, 0.75, cur.speedPenalty) * 100 + 0.5) / 100,
			poacherSpeed = poacherSpd,
			bossSpeed = bossSpd,
			patrolSpeed = math.floor(clampFinite(rb.patrolSpeed, 4, 250, patrolFallback) + 0.5),
			returnSpeed = math.floor(clampFinite(rb.returnSpeed, 8, 450, returnFallback) + 0.5),
		}
	end
	return out
end

local function buildPublicBalanceSnapshot(snap: OwnerBalanceSnapshot): { [string]: any }
	-- Public read-only subset for regular clients (omits admin updatedBy & internal poacher/AI tuning)
	local publicBiomes: { [string]: { recommendedSpeed: number, speedPenalty: number } } = {}
	for id, entry in pairs(snap.biomes) do
		publicBiomes[id] = {
			recommendedSpeed = entry.recommendedSpeed,
			speedPenalty = entry.speedPenalty,
		}
	end
	return {
		baseWalkSpeed = snap.baseWalkSpeed,
		logScale = snap.logScale,
		maxWalkSpeed = snap.maxWalkSpeed,
		biomeDragStrength = snap.biomeDragStrength,
		biomeDragMinMult = snap.biomeDragMinMult,
		maxTowWeightPenalty = snap.maxTowWeightPenalty,
		petIncomeMult = snap.petIncomeMult,
		treadmillCostMult = snap.treadmillCostMult,
		penCostMult = snap.penCostMult,
		rebirthBaseCoins = snap.rebirthBaseCoins,
		rebirthGrowth = snap.rebirthGrowth,
		rebirthBaseSpeed = snap.rebirthBaseSpeed,
		rebirthIncomeBonus = snap.rebirthIncomeBonus,
		biomes = publicBiomes,
	}
end

function OwnerBalanceService.SendSyncToPlayer(player: Player)
	if not player or not player.Parent then
		return
	end
	if AdminService.GetVerifiedRank(player) >= 3 then
		Remotes.Get("OwnerBalanceSync"):FireClient(player, currentSnapshot)
	else
		Remotes.Get("OwnerBalanceSync"):FireClient(player, buildPublicBalanceSnapshot(currentSnapshot))
	end
end

local function broadcastBalanceSync()
	local publicSnap = buildPublicBalanceSnapshot(currentSnapshot)
	local remote = Remotes.Get("OwnerBalanceSync")
	for _, p in ipairs(Players:GetPlayers()) do
		if AdminService.GetVerifiedRank(p) >= 3 then
			remote:FireClient(p, currentSnapshot)
		else
			remote:FireClient(p, publicSnap)
		end
	end
end

local function applySnapshotToRuntime(snap: OwnerBalanceSnapshot)
	currentSnapshot = snap
	local hatchSeconds = GameConfig.UNBOX_SECONDS :: { [string]: number }
	for rarity, seconds in pairs(snap.hatchSeconds) do
		hatchSeconds[rarity] = seconds
	end
	GameConfig.SPEED.BASE_WALK_SPEED = snap.baseWalkSpeed
	GameConfig.SPEED.STAT_TO_WALKSPEED_LOG_SCALE = snap.logScale
	GameConfig.SPEED.MAX_EFFECTIVE_WALKSPEED = snap.maxWalkSpeed
	if type(snap.biomeDragStrength) == "number" then
		GameConfig.SPEED.BIOME_DRAG_STRENGTH = snap.biomeDragStrength
	end
	if type(snap.biomeDragMinMult) == "number" then
		GameConfig.SPEED.BIOME_DRAG_MIN_MULT = snap.biomeDragMinMult
	end
	if type(snap.maxTowWeightPenalty) == "number" then
		GameConfig.SPEED.MAX_TOW_WEIGHT_PENALTY = snap.maxTowWeightPenalty
	end
	GameConfig.SPEED.USE_CHASE_RATIO_CAP = snap.useChaseRatioCap == true
	GameConfig.SPEED.GUARD_CHASE_RATIO = snap.guardChaseRatio
	GameConfig.SPEED.BOSS_CHASE_RATIO = snap.bossChaseRatio
	GameConfig.ECONOMY_TUNING.PET_INCOME_MULT = snap.petIncomeMult
	GameConfig.ECONOMY_TUNING.TREADMILL_COST_MULT = snap.treadmillCostMult
	GameConfig.ECONOMY_TUNING.PEN_COST_MULT = snap.penCostMult
	GameConfig.ECONOMY.REBIRTH_BASE_COINS = snap.rebirthBaseCoins
	GameConfig.ECONOMY.REBIRTH_GROWTH = snap.rebirthGrowth
	GameConfig.ECONOMY.REBIRTH_BASE_SPEED = snap.rebirthBaseSpeed
	GameConfig.ECONOMY.REBIRTH_INCOME_BONUS = snap.rebirthIncomeBonus

	for _, b in ipairs(BiomeConfig) do
		local entry = snap.biomes[b.id]
		if entry then
			b.recommendedSpeed = entry.recommendedSpeed
			b.speedPenalty = entry.speedPenalty
			b.poacherSpeed = entry.poacherSpeed
			b.bossSpeed = entry.bossSpeed
			b.patrolSpeed = entry.patrolSpeed
			b.returnSpeed = entry.returnSpeed
		end
	end

	for _, cb in ipairs(onBalanceAppliedCallbacks) do
		task.spawn(function()
			local ok, err = pcall(cb)
			if not ok then
				warn("[OwnerBalanceService] AppliedCallback error:", err)
			end
		end)
	end

	-- Broadcast read-only sync (full snapshot ONLY to Rank 3 Owners, sanitized public HUD subset to regular players)
	broadcastBalanceSync()

	-- Re-sync online players' speed metrics so WalkSpeed & EffectiveSpeedStat reflect immediately
	for _, p in ipairs(Players:GetPlayers()) do
		if DataService.GetProfile(p) then
			DataService.SyncProfile(p, true)
		end
	end
end

local function persistSnapshot(snap: OwnerBalanceSnapshot)
	if balanceStore then
		task.spawn(function()
			local ok, err = pcall(function()
				(balanceStore :: DataStore):SetAsync(STORE_KEY, snap)
			end)
			if not ok then
				warn("[OwnerBalanceService] DataStore save failed:", err)
			end
		end)
	end
	task.spawn(function()
		pcall(function()
			MessagingService:PublishAsync(MESSAGING_TOPIC, {
				sourceJobId = game.JobId,
				snapshot = snap,
			})
		end)
	end)
end

local function stripOwnerUI(player: Player)
	local pgui = player:FindFirstChildOfClass("PlayerGui")
	if pgui then
		local existing = pgui:FindFirstChild("OwnerBalanceGui")
		if existing then
			existing:Destroy()
		end
	end
end

local function provisionOwnerUI(player: Player)
	-- STRICT ZERO-TRUST CHECK: Only Rank >= 3 (Owner) ever receives the LocalScript
	if AdminService.GetVerifiedRank(player) < 3 then
		stripOwnerUI(player)
		return
	end
	local pgui = player:WaitForChild("PlayerGui", 10)
	if not pgui or not player.Parent then
		return
	end
	if pgui:FindFirstChild("OwnerBalanceGui") then
		return
	end

	local ownerUiFolder = script.Parent:FindFirstChild("OwnerUI")
	local panelTemplate = if ownerUiFolder then ownerUiFolder:FindFirstChild("OwnerBalancePanel") else nil
	if not panelTemplate or not panelTemplate:IsA("LocalScript") then
		warn("[OwnerBalanceService] ServerScriptService.Services.OwnerUI.OwnerBalancePanel LocalScript missing!")
		return
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "OwnerBalanceGui"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 22

	local cloned = panelTemplate:Clone()
	cloned.Parent = screenGui
	screenGui.Parent = pgui
end

function OwnerBalanceService.GetSnapshot(): OwnerBalanceSnapshot
	return currentSnapshot
end

function OwnerBalanceService.OnPlayerJoined(player: Player)
	-- Send read-only balance values (full to verified Owner, sanitized HUD subset to regular players)
	OwnerBalanceService.SendSyncToPlayer(player)
	-- Provision Owner Balance Panel EXCLUSIVELY to verified Rank >= 3 Owners
	task.spawn(function()
		provisionOwnerUI(player)
	end)
end

function OwnerBalanceService.Init()
	-- Load persisted Owner tuning from DataStore on server startup
	if balanceStore then
		task.spawn(function()
			local ok, saved = pcall(function()
				return (balanceStore :: DataStore):GetAsync(STORE_KEY)
			end)
			if ok and type(saved) == "table" then
				if (tonumber(saved.rebirthCurveVersion) or 0) < 2 and math.abs((tonumber(saved.rebirthIncomeBonus) or 0.75) - 0.75) < 0.001 then
					saved.rebirthIncomeBonus = DEFAULT_CONFIG.rebirthIncomeBonus
					saved.rebirthCurveVersion = 2
				end
				local clean = sanitizeSnapshot(saved, tostring(saved.updatedBy or "Saved"))
				applySnapshotToRuntime(clean)
			end
		end)
	end

	-- Subscribe to cross-server Owner balance updates
	task.spawn(function()
		pcall(function()
			MessagingService:SubscribeAsync(MESSAGING_TOPIC, function(msg)
				local data = msg and msg.Data
				if type(data) ~= "table" or data.sourceJobId == game.JobId then
					return
				end
				if type(data.snapshot) == "table" then
					local clean = sanitizeSnapshot(data.snapshot, tostring(data.snapshot.updatedBy or "Owner"))
					applySnapshotToRuntime(clean)
				end
			end)
		end)
	end)

	-- Automatically grant or revoke Owner UI if Owner title is granted/revoked at runtime
	AdminService.RegisterRoleChangedCallback(function(player: Player, rank: number)
		if rank >= 3 then
			provisionOwnerUI(player)
			Remotes.Get("OwnerBalanceSync"):FireClient(player, currentSnapshot)
		else
			stripOwnerUI(player)
		end
	end)

	-- Strictly Server-Validated Owner-Only Remote Handler
	Remotes.Get("OwnerBalanceCommand").OnServerEvent:Connect(function(player: Player, action: any, payload: any)
		-- 1. Zero-Trust Server Rank Verification (NEVER trusts client attributes or UI presence)
		local rank = AdminService.GetVerifiedRank(player)
		if rank < 3 then
			stripOwnerUI(player)
			warn(string.format("[OwnerBalanceService] Blocked unauthorized OwnerBalanceCommand from %s (%d, rank=%d)", player.Name, player.UserId, rank))
			AdminService.LogSecurityEvent("Security", player.Name, "Blocked unauthorized OwnerBalanceCommand: " .. tostring(action))
			return
		end

		if typeof(action) ~= "string" then
			return
		end

		-- 2. Rate Limiting
		local now = os.clock()
		if now - (lastCommandAt[player.UserId] or 0) < 0.35 then
			return
		end
		lastCommandAt[player.UserId] = now

		if action == "RequestSync" then
			Remotes.Get("OwnerBalanceSync"):FireClient(player, currentSnapshot)
		elseif action == "SaveConfig" then
			if type(payload) ~= "table" then
				return
			end
			local clean = sanitizeSnapshot(payload, player.Name)
			applySnapshotToRuntime(clean)
			persistSnapshot(clean)
			Remotes.Get("NotifyClient"):FireClient(player, "Speed & Biome Balance saved and synced", Color3.fromRGB(84, 245, 148))
		elseif action == "ResetDefaults" then
			local fresh = sanitizeSnapshot(DEFAULT_CONFIG, player.Name .. " (Default)")
			applySnapshotToRuntime(fresh)
			persistSnapshot(fresh)
			Remotes.Get("NotifyClient"):FireClient(player, "Speed & Biome Balance reset to default", Color3.fromRGB(255, 206, 62))
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastCommandAt[player.UserId] = nil
	end)
end

return OwnerBalanceService
