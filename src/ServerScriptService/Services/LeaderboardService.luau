--!strict
-- LeaderboardService.luau
-- Global OrderedDataStore Leaderboard for Top 100 Money/s ($/s), Top 100 Speed, and Top 100 Playtime.
-- Refreshes every 10 minutes (600 seconds) + initial server startup load & player join/leave sync.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DataService = require(script.Parent.DataService)

local LeaderboardService = {}

local REFRESH_INTERVAL = 600 -- 10 minutes
local MAX_ENTRIES = 100

local moneyStore: OrderedDataStore? = nil
local speedStore: OrderedDataStore? = nil
local playtimeStore: OrderedDataStore? = nil

pcall(function()
	moneyStore = DataStoreService:GetOrderedDataStore("GlobalTopMoneyPerSec_v1")
	speedStore = DataStoreService:GetOrderedDataStore("GlobalTopSpeed_v1")
	playtimeStore = DataStoreService:GetOrderedDataStore("GlobalTopPlaytime_v1")
end)

export type LeaderboardEntry = {
	userId: number,
	username: string,
	value: number,
}

export type LeaderboardPayload = {
	moneyPerSec: { LeaderboardEntry },
	speed: { LeaderboardEntry },
	playtime: { LeaderboardEntry },
	nextRefreshAt: number,
	updatedAt: number,
}

local sessionJoinAt: { [number]: number } = {}
local usernameCache: { [number]: string } = {}
local usernameCacheCount = 0
local MAX_USERNAME_CACHE = 400

local function pruneUsernameCacheIfNeeded()
	if usernameCacheCount < MAX_USERNAME_CACHE then
		return
	end
	for uid in pairs(usernameCache) do
		if not Players:GetPlayerByUserId(uid) then
			usernameCache[uid] = nil
			usernameCacheCount -= 1
			if usernameCacheCount <= math.floor(MAX_USERNAME_CACHE * 0.75) then
				break
			end
		end
	end
end

local function cacheUsername(userId: number, name: string)
	if usernameCache[userId] == nil then
		pruneUsernameCacheIfNeeded()
		usernameCacheCount += 1
	end
	usernameCache[userId] = name
end

local function getServerNow(): number
	return math.floor(Workspace:GetServerTimeNow())
end

local cachedPayload: LeaderboardPayload = {
	moneyPerSec = {},
	speed = {},
	playtime = {},
	nextRefreshAt = getServerNow() + REFRESH_INTERVAL,
	updatedAt = getServerNow(),
}

-- Monotonically-preserving log10 encoding so numbers up to 1e308 fit cleanly in OrderedDataStore signed int64
local LOG_SCALE = 10000000
local function encodeLogValue(val: number): number
	if val <= 0 then
		return 0
	end
	return math.floor(math.log10(val + 1) * LOG_SCALE)
end

local function decodeLogValue(encoded: number): number
	if encoded <= 0 then
		return 0
	end
	return math.max(0, math.pow(10, encoded / LOG_SCALE) - 1)
end

local function resolveUsername(userId: number): string
	if userId <= 0 then
		return "Ranger"
	end
	if usernameCache[userId] then
		return usernameCache[userId]
	end
	local online = Players:GetPlayerByUserId(userId)
	if online then
		cacheUsername(userId, online.Name)
		return online.Name
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local resolved = if ok and type(name) == "string" and name ~= "" then name else ("Player_" .. tostring(userId))
	cacheUsername(userId, resolved)
	return resolved
end

local function getPlayerSessionPlaytime(player: Player, profile: any): number
	local baseTime = (profile.analyticsMeta and profile.analyticsMeta.totalPlaytimeSeconds) or 0
	local joined = sessionJoinAt[player.UserId] or getServerNow()
	return math.max(0, baseTime + math.max(0, getServerNow() - joined))
end

local function computeAuthoritativeIncomePerSec(player: Player, profile: any): number
	local attrInc = tonumber(player:GetAttribute("IncomePerSec"))
	if attrInc and attrInc > 0 then
		return math.floor(attrInc)
	end
	local baseSum = 0
	if type(profile.roamingAnimalUids) == "table" and type(profile.inventoryAnimals) == "table" then
		for _, uid in ipairs(profile.roamingAnimalUids) do
			local animal = profile.inventoryAnimals[uid]
			if animal then
				baseSum += AnimalConfig.ComputeIncomePerSec(animal)
			end
		end
	end
	local cashMultAttr = tonumber(player:GetAttribute("CashMult"))
	local cashMult = if cashMultAttr and cashMultAttr > 0 then cashMultAttr else 1.0
	return math.max(0, math.floor(baseSum * cashMult))
end

local function computeAuthoritativeSpeed(player: Player, profile: any): number
	local rawSpd = math.max(0, tonumber(profile.speedStat) or 0)
	local effSpd = math.max(0, tonumber(player:GetAttribute("EffectiveSpeedStat")) or 0)
	return math.floor(math.max(rawSpd, effSpd))
end

local function writePlayerStatsToStores(player: Player, profile: any): (number, number, number)
	local incomePerSec = computeAuthoritativeIncomePerSec(player, profile)
	local spd = computeAuthoritativeSpeed(player, profile)
	local pTime = getPlayerSessionPlaytime(player, profile)

	local key = tostring(player.UserId)
	if moneyStore then
		pcall(function()
			moneyStore:SetAsync(key, encodeLogValue(incomePerSec))
		end)
	end
	if speedStore then
		pcall(function()
			speedStore:SetAsync(key, encodeLogValue(spd))
		end)
	end
	if playtimeStore then
		pcall(function()
			playtimeStore:SetAsync(key, math.floor(pTime))
		end)
	end
	return incomePerSec, spd, pTime
end

local function fetchTop100FromStore(
	store: OrderedDataStore?,
	isLogEncoded: boolean,
	liveMap: { [number]: { username: string, value: number } }
): { LeaderboardEntry }
	local byUser: { [number]: LeaderboardEntry } = {}

	if store then
		local ok, pages = pcall(function()
			return store:GetSortedAsync(false, MAX_ENTRIES)
		end)
		if ok and pages then
			local curOk, pageItems = pcall(function()
				return pages:GetCurrentPage()
			end)
			if curOk and type(pageItems) == "table" then
				for _, item in ipairs(pageItems) do
					local uid = tonumber(item.key)
					local rawVal = tonumber(item.value) or 0
					if uid and uid > 0 then
						local val = if isLogEncoded then decodeLogValue(rawVal) else rawVal
						byUser[uid] = {
							userId = uid,
							username = resolveUsername(uid),
							value = val,
						}
					end
				end
			end
		end
	end

	-- Merge live online players authoritatively so Top Money & Top Speed always match live server stats
	for uid, info in pairs(liveMap) do
		byUser[uid] = {
			userId = uid,
			username = info.username,
			value = info.value,
		}
	end

	local list: { LeaderboardEntry } = {}
	for _, entry in pairs(byUser) do
		table.insert(list, entry)
	end
	table.sort(list, function(a, b)
		if a.value == b.value then
			return a.userId < b.userId
		end
		return a.value > b.value
	end)
	if #list > MAX_ENTRIES then
		for i = #list, MAX_ENTRIES + 1, -1 do
			table.remove(list, i)
		end
	end
	return list
end

local refreshInProgress = false

function LeaderboardService.RefreshGlobalLeaderboards()
	if refreshInProgress then
		return
	end
	refreshInProgress = true

	local ok, err = pcall(function()
		local liveMoney: { [number]: { username: string, value: number } } = {}
		local liveSpeed: { [number]: { username: string, value: number } } = {}
		local livePlaytime: { [number]: { username: string, value: number } } = {}

		for _, player in ipairs(Players:GetPlayers()) do
			local profile = DataService.GetProfile(player)
			if profile then
				cacheUsername(player.UserId, player.Name)
				local incomePerSec, spd, pTime = writePlayerStatsToStores(player, profile)
				liveMoney[player.UserId] = { username = player.Name, value = incomePerSec }
				liveSpeed[player.UserId] = { username = player.Name, value = spd }
				livePlaytime[player.UserId] = { username = player.Name, value = pTime }
			end
		end

		local moneyList = fetchTop100FromStore(moneyStore, true, liveMoney)
		local speedList = fetchTop100FromStore(speedStore, true, liveSpeed)
		local playList = fetchTop100FromStore(playtimeStore, false, livePlaytime)

		local now = getServerNow()
		cachedPayload = {
			moneyPerSec = moneyList,
			speed = speedList,
			playtime = playList,
			nextRefreshAt = now + REFRESH_INTERVAL,
			updatedAt = now,
		}

		Remotes.Get("LeaderboardSync"):FireAllClients(cachedPayload)
	end)

	refreshInProgress = false
	if not ok then
		warn("[LeaderboardService] Refresh failed:", err)
	end
end

function LeaderboardService.SendToPlayer(player: Player)
	Remotes.Get("LeaderboardSync"):FireClient(player, cachedPayload)
end

function LeaderboardService.OnPlayerReady(player: Player)
	sessionJoinAt[player.UserId] = getServerNow()
	cacheUsername(player.UserId, player.Name)
	-- Send current cache immediately if non-empty, then ensure live stats are synced once Plot & Speed attributes settle
	if #cachedPayload.moneyPerSec > 0 or #cachedPayload.speed > 0 then
		LeaderboardService.SendToPlayer(player)
	end
	task.delay(2.0, function()
		if not player.Parent then
			return
		end
		local hasMoney = false
		for _, e in ipairs(cachedPayload.moneyPerSec) do
			if e.userId == player.UserId then
				hasMoney = true
				break
			end
		end
		local hasSpeed = false
		for _, e in ipairs(cachedPayload.speed) do
			if e.userId == player.UserId then
				hasSpeed = true
				break
			end
		end
		if #cachedPayload.moneyPerSec == 0 or #cachedPayload.speed == 0 or not hasMoney or not hasSpeed then
			LeaderboardService.RefreshGlobalLeaderboards()
		else
			LeaderboardService.SendToPlayer(player)
		end
	end)
end

function LeaderboardService.Init()
	Players.PlayerAdded:Connect(function(player)
		sessionJoinAt[player.UserId] = getServerNow()
		cacheUsername(player.UserId, player.Name)
	end)

	Players.PlayerRemoving:Connect(function(player)
		local profile = DataService.GetProfile(player)
		if profile and not game:GetService("RunService"):IsStudio() and ReplicatedStorage:GetAttribute("ServerShuttingDown") ~= true then
			task.spawn(function()
				writePlayerStatsToStores(player, profile)
				sessionJoinAt[player.UserId] = nil
			end)
		else
			sessionJoinAt[player.UserId] = nil
		end
	end)

	-- Initial global fetch on startup + sync every 10 minutes (600s)
	task.spawn(function()
		task.wait(3)
		LeaderboardService.RefreshGlobalLeaderboards()
		while true do
			task.wait(REFRESH_INTERVAL)
			LeaderboardService.RefreshGlobalLeaderboards()
		end
	end)
end

return LeaderboardService
