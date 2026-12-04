--!strict
-- PassManager.luau
-- Game Pass caching, Shared Price-Tier Dev Product intent routing, Treadmill Speed Ladder (2x->32x),
-- Instant % Cash/Speed packs, Exclusive Cages, Potions, VIP Perks, Friend Boost, & Daily/AFK Rewards

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local AnimalConfig = require(game.ReplicatedStorage.Config.AnimalConfig)
local MonetizationConfig = require(game.ReplicatedStorage.Config.MonetizationConfig)
local GameConfig = require(game.ReplicatedStorage.Config.GameConfig)
local RewardConfig = require(game.ReplicatedStorage.Config.RewardConfig)
local FormatUtil = require(game.ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
local Types = require(game.ReplicatedStorage.Shared.Types)
local DataService = require(script.Parent.DataService)

local PassManager = {}

local ownershipCache: { [number]: { [string]: boolean } } = {}
local serverLuckBoostExpiresAt = 0
local lastBoostActiveFlags: { [number]: { [string]: boolean } } = {}
-- Keyed per-user AND per-productId so a receipt for priceTier A can NEVER grant an item from priceTier B
local pendingPurchaseIntent: { [number]: { [number]: { prodKey: string, at: number } } } = {}
local lastPromptAt: { [number]: number } = {}

local rewardCallbacks: {
	addCrateToInventory: ((Player, string, Types.AnimalRarity, string, number?, { customSizeRatio: number?, customMutation: Types.AnimalMutation?, originSource: Types.ItemOriginSource?, bypassCap: boolean? }?) -> string?)?,
	instantUnboxCrates: ((Player, number?) -> number)?,
	spawnCrateRain: (() -> ())?,
	syncActiveBuffs: (() -> ())?,
	refreshCharacterTag: ((Player) -> ())?,
	refreshPlotVisuals: ((Player) -> ())?,
	refreshLeaderboards: (() -> ())?,
} = {}

function PassManager.RegisterRewardCallbacks(cbs: typeof(rewardCallbacks))
	rewardCallbacks = cbs
end

local CORE_PASS_KEYS = {
	"VIP",
	"DoubleCash",
	"DoublePull",
	"DualTowHook",
	"PersonalLuck",
	"AutoUnboxCollect",
	"ExtraZooCapacity",
	"StealthCloak",
}

local CORE_PASS_SET: { [string]: boolean } = {}
for _, k in ipairs(CORE_PASS_KEYS) do
	CORE_PASS_SET[k] = true
end

local ALL_PASS_KEYS = {
	"VIP",
	"DoubleCash",
	"DoubleSpeed",
	"QuadSpeed",
	"HyperSpeed",
	"DoublePull",
	"DualTowHook",
	"PersonalLuck",
	"AutoUnboxCollect",
	"ExtraZooCapacity",
	"StealthCloak",
}

local PERSONAL_BOOST_KEYS = { "Cash2x", "Speed2x", "RainbowMut" }

local GUARANTEED_MUTATION_WEIGHTS: { { mut: Types.AnimalMutation, w: number } } = {
	{ mut = "Golden", w = 40 },
	{ mut = "Diamond", w = 30 },
	{ mut = "Emerald", w = 15 },
	{ mut = "Void", w = 10 },
	{ mut = "Rainbow", w = 5 },
}

local function rollWeightedRarity(dropTable: { MonetizationConfig.DropEntry }): Types.AnimalRarity
	local total = 0
	for _, entry in ipairs(dropTable) do
		total += math.max(0, entry.weight)
	end
	local roll = math.random() * math.max(1, total)
	local acc = 0
	for _, entry in ipairs(dropTable) do
		acc += math.max(0, entry.weight)
		if roll <= acc then
			return entry.rarity :: Types.AnimalRarity
		end
	end
	return (dropTable[#dropTable] and dropTable[#dropTable].rarity or "Legendary") :: Types.AnimalRarity
end

local function rollGuaranteedMutation(): Types.AnimalMutation
	local total = 0
	for _, entry in ipairs(GUARANTEED_MUTATION_WEIGHTS) do
		total += entry.w
	end
	local roll = math.random() * total
	local acc = 0
	for _, entry in ipairs(GUARANTEED_MUTATION_WEIGHTS) do
		acc += entry.w
		if roll <= acc then
			return entry.mut
		end
	end
	return "Golden"
end

local function ensureActiveBoosts(profile: Types.PlayerProfileSchema): { [string]: number }
	if type(profile.activeBoosts) ~= "table" then
		profile.activeBoosts = {}
	end
	return profile.activeBoosts :: { [string]: number }
end

function PassManager.SyncPersonalBoostAttributes(player: Player)
	local profile = DataService.GetProfile(player)
	local nowUnix = os.time()
	local srvNow = math.floor(Workspace:GetServerTimeNow())
	local boosts = if profile then ensureActiveBoosts(profile) else nil
	local flags = lastBoostActiveFlags[player.UserId]
	if not flags then
		flags = {}
		lastBoostActiveFlags[player.UserId] = flags
	end

	for _, key in ipairs(PERSONAL_BOOST_KEYS) do
		local exp = if boosts then (tonumber(boosts[key]) or 0) else 0
		local rem = math.max(0, exp - nowUnix)
		if rem > 0 then
			player:SetAttribute("PersonalBoost_" .. key, srvNow + rem)
			flags[key] = true
		else
			player:SetAttribute("PersonalBoost_" .. key, 0)
			flags[key] = false
		end
	end
end

local function grantPersonalBoost(player: Player, profile: Types.PlayerProfileSchema, boostKey: string, durationSec: number)
	local boosts = ensureActiveBoosts(profile)
	local nowUnix = os.time()
	local curEnd = math.max(nowUnix, tonumber(boosts[boostKey]) or 0)
	boosts[boostKey] = curEnd + math.max(60, math.floor(durationSec))
	PassManager.SyncPersonalBoostAttributes(player)
	if rewardCallbacks.refreshPlotVisuals then
		rewardCallbacks.refreshPlotVisuals(player)
	end
end

function PassManager.GrantPersonalBoost(player: Player, boostKey: string, durationSec: number)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	grantPersonalBoost(player, profile, boostKey, durationSec)
end

function PassManager.GetSpeedLadderMultiplier(player: Player): number
	local profile = DataService.GetProfile(player)
	local tier = if profile then math.clamp(math.floor(tonumber(profile.speedLadderTier) or 0), 0, #MonetizationConfig.SPEED_LADDER) else 0
	local ladderMult = MonetizationConfig.GetSpeedLadderMultiplier(tier)
	-- Backwards-compatible honor for any legacy speed Game Pass if previously purchased
	local legacyMult = 1
	if PassManager.OwnsPass(player, "HyperSpeed") then
		legacyMult = 16
	elseif PassManager.OwnsPass(player, "QuadSpeed") then
		legacyMult = 4
	elseif PassManager.OwnsPass(player, "DoubleSpeed") then
		legacyMult = 2
	end
	return math.max(ladderMult, legacyMult)
end

function PassManager.GetPersonalCashMultiplier(player: Player): number
	local profile = DataService.GetProfile(player)
	if not profile or type(profile.activeBoosts) ~= "table" then
		return 1.0
	end
	local exp = tonumber(profile.activeBoosts.Cash2x) or 0
	return if os.time() < exp then 2.0 else 1.0
end

function PassManager.GetPersonalSpeedMultiplier(player: Player): number
	local profile = DataService.GetProfile(player)
	if not profile or type(profile.activeBoosts) ~= "table" then
		return 1.0
	end
	local exp = tonumber(profile.activeBoosts.Speed2x) or 0
	return if os.time() < exp then 2.0 else 1.0
end

function PassManager.GetPersonalMutationLuckMultiplier(player: Player): number
	local mult = if PassManager.OwnsPass(player, "PersonalLuck") then 2.0 else 1.0
	local profile = DataService.GetProfile(player)
	if profile and type(profile.activeBoosts) == "table" then
		local exp = tonumber(profile.activeBoosts.RainbowMut) or 0
		if os.time() < exp then
			mult *= 3.0
		end
	end
	return mult
end

function PassManager.GetPersonalRarityLuckMultiplier(player: Player): number
	return if PassManager.OwnsPass(player, "PersonalLuck") then 2.0 else 1.0
end

local function applyVipProfilePerks(player: Player)
	if not PassManager.OwnsPass(player, "VIP") then
		return
	end
	local profile = DataService.GetProfile(player)
	if profile and type(profile.ownedVehicles) == "table" and not profile.ownedVehicles.ArmoredJeep then
		profile.ownedVehicles.ArmoredJeep = true
	end
	if rewardCallbacks.refreshCharacterTag then
		rewardCallbacks.refreshCharacterTag(player)
	end
end

local function syncPassAttributes(player: Player)
	for _, key in ipairs(ALL_PASS_KEYS) do
		player:SetAttribute("OwnsPass_" .. key, PassManager.OwnsPass(player, key))
	end
	applyVipProfilePerks(player)
end

function PassManager.OnProfileLoaded(player: Player)
	syncPassAttributes(player)
	PassManager.SyncPersonalBoostAttributes(player)
	local profile = DataService.GetProfile(player)
	if profile then
		player:SetAttribute("SpeedLadderTier", math.clamp(math.floor(tonumber(profile.speedLadderTier) or 0), 0, #MonetizationConfig.SPEED_LADDER))
	end
end

local function ownsMarketplacePass(player: Player, passKey: string): boolean
	local userId = player.UserId
	if not ownershipCache[userId] then
		ownershipCache[userId] = {}
	end
	if ownershipCache[userId][passKey] ~= nil then
		return ownershipCache[userId][passKey]
	end
	local def = (MonetizationConfig.GAME_PASSES :: any)[passKey]
	if not def or not def.id or def.id == 0 then
		ownershipCache[userId][passKey] = false
		return false
	end
	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, userId, def.id)
	if not ok then
		-- Do not cache transient MarketplaceService lookup errors; allow retry on next check
		return false
	end
	local result = owns == true
	ownershipCache[userId][passKey] = result
	return result
end

function PassManager.OwnsPass(player: Player, passKey: string): boolean
	local profile = DataService.GetProfile(player)
	if profile then
		if type(profile.revokedPasses) == "table" and profile.revokedPasses[passKey] == true then
			return false
		end
		if type(profile.giftedPasses) == "table" and profile.giftedPasses[passKey] == true then
			return true
		end
	end
	return ownsMarketplacePass(player, passKey)
end

function PassManager.GetCorePassKeys(): { string }
	return CORE_PASS_KEYS
end

function PassManager.GetPlayerPassStates(player: Player): { [string]: { owned: boolean, source: string } }
	local profile = DataService.GetProfile(player)
	local gifted = if profile and type(profile.giftedPasses) == "table" then profile.giftedPasses else nil
	local revoked = if profile and type(profile.revokedPasses) == "table" then profile.revokedPasses else nil
	local states: { [string]: { owned: boolean, source: string } } = {}
	for _, key in ipairs(CORE_PASS_KEYS) do
		if revoked and revoked[key] == true then
			states[key] = { owned = false, source = "Revoked" }
		elseif gifted and gifted[key] == true then
			states[key] = { owned = true, source = "Gifted" }
		elseif ownsMarketplacePass(player, key) then
			states[key] = { owned = true, source = "Bought" }
		else
			states[key] = { owned = false, source = "None" }
		end
	end
	return states
end

local function refreshTargetPassSideEffects(target: Player)
	syncPassAttributes(target)
	if rewardCallbacks.refreshCharacterTag then
		rewardCallbacks.refreshCharacterTag(target)
	end
	if rewardCallbacks.refreshPlotVisuals then
		rewardCallbacks.refreshPlotVisuals(target)
	end
	DataService.SyncProfile(target, true)
	task.spawn(DataService.SaveProfile, target, false)
end

-- Owner-only API (called exclusively by verified Rank 3 AdminService commands)
function PassManager.OwnerGiftPass(target: Player, passKey: string): (boolean, string)
	if not CORE_PASS_SET[passKey] then
		return false, "Invalid Game Pass key."
	end
	local def = (MonetizationConfig.GAME_PASSES :: any)[passKey]
	if not def then
		return false, "Game Pass not found."
	end
	local profile = DataService.GetProfile(target)
	if not profile then
		return false, "Target player profile is not loaded yet."
	end
	if type(profile.giftedPasses) ~= "table" then
		profile.giftedPasses = {}
	end
	if type(profile.revokedPasses) ~= "table" then
		profile.revokedPasses = {}
	end
	local gifted = profile.giftedPasses :: { [string]: boolean }
	local revoked = profile.revokedPasses :: { [string]: boolean }
	revoked[passKey] = nil
	gifted[passKey] = true
	refreshTargetPassSideEffects(target)
	return true, def.name
end

function PassManager.OwnerRemovePass(target: Player, passKey: string): (boolean, string)
	if not CORE_PASS_SET[passKey] then
		return false, "Invalid Game Pass key."
	end
	local def = (MonetizationConfig.GAME_PASSES :: any)[passKey]
	if not def then
		return false, "Game Pass not found."
	end
	local profile = DataService.GetProfile(target)
	if not profile then
		return false, "Target player profile is not loaded yet."
	end
	if type(profile.giftedPasses) ~= "table" then
		profile.giftedPasses = {}
	end
	if type(profile.revokedPasses) ~= "table" then
		profile.revokedPasses = {}
	end
	local gifted = profile.giftedPasses :: { [string]: boolean }
	local revoked = profile.revokedPasses :: { [string]: boolean }
	gifted[passKey] = nil
	-- Always mark revoked so Owner removal works reliably for both gifted AND purchased/Roblox-Store passes
	revoked[passKey] = true
	refreshTargetPassSideEffects(target)
	return true, def.name
end

function PassManager.OwnerRestorePass(target: Player, passKey: string): (boolean, string)
	if not CORE_PASS_SET[passKey] then
		return false, "Invalid Game Pass key."
	end
	local def = (MonetizationConfig.GAME_PASSES :: any)[passKey]
	if not def then
		return false, "Game Pass not found."
	end
	local profile = DataService.GetProfile(target)
	if not profile then
		return false, "Target player profile is not loaded yet."
	end
	if type(profile.revokedPasses) ~= "table" then
		profile.revokedPasses = {}
	end
	(profile.revokedPasses :: { [string]: boolean })[passKey] = nil
	if ownershipCache[target.UserId] then
		ownershipCache[target.UserId][passKey] = nil
	end
	refreshTargetPassSideEffects(target)
	return true, def.name
end

function PassManager.OwnerGiftAllPasses(target: Player): (boolean, number)
	local profile = DataService.GetProfile(target)
	if not profile then
		return false, 0
	end
	if type(profile.giftedPasses) ~= "table" then
		profile.giftedPasses = {}
	end
	if type(profile.revokedPasses) ~= "table" then
		profile.revokedPasses = {}
	end
	local gifted = profile.giftedPasses :: { [string]: boolean }
	local revoked = profile.revokedPasses :: { [string]: boolean }
	local count = 0
	for _, key in ipairs(CORE_PASS_KEYS) do
		revoked[key] = nil
		gifted[key] = true
		count += 1
	end
	refreshTargetPassSideEffects(target)
	return true, count
end

function PassManager.OwnerRemoveAllPasses(target: Player): (boolean, number)
	local profile = DataService.GetProfile(target)
	if not profile then
		return false, 0
	end
	if type(profile.giftedPasses) ~= "table" then
		profile.giftedPasses = {}
	end
	if type(profile.revokedPasses) ~= "table" then
		profile.revokedPasses = {}
	end
	local gifted = profile.giftedPasses :: { [string]: boolean }
	local revoked = profile.revokedPasses :: { [string]: boolean }
	local count = 0
	for _, key in ipairs(CORE_PASS_KEYS) do
		local wasOwned = PassManager.OwnsPass(target, key)
		gifted[key] = nil
		revoked[key] = true
		if wasOwned then
			count += 1
		end
	end
	refreshTargetPassSideEffects(target)
	return true, count
end

function PassManager.OwnerRestoreAllPasses(target: Player): (boolean, number)
	local profile = DataService.GetProfile(target)
	if not profile then
		return false, 0
	end
	if type(profile.revokedPasses) ~= "table" then
		profile.revokedPasses = {}
	end
	local revoked = profile.revokedPasses :: { [string]: boolean }
	local count = 0
	for _, key in ipairs(CORE_PASS_KEYS) do
		if revoked[key] == true then
			revoked[key] = nil
			count += 1
		end
		if ownershipCache[target.UserId] then
			ownershipCache[target.UserId][key] = nil
		end
	end
	refreshTargetPassSideEffects(target)
	return true, count
end

local friendBoostCache: { [number]: number } = {}
local friendCountCache: { [number]: number } = {}
local friendPairCache: { [string]: boolean } = {}
local friendRefreshRunning = false
local friendRefreshQueued = false

local function friendPairKey(uidA: number, uidB: number): string
	if uidA < uidB then
		return tostring(uidA) .. ":" .. tostring(uidB)
	end
	return tostring(uidB) .. ":" .. tostring(uidA)
end

local function checkPlayersAreFriends(pA: Player, pB: Player): boolean
	if pA == pB or pA.UserId <= 0 or pB.UserId <= 0 then
		return false
	end
	local key = friendPairKey(pA.UserId, pB.UserId)
	local okA, resA = pcall(pA.IsFriendsWith, pA, pB.UserId)
	if okA then
		friendPairCache[key] = (resA == true)
		return resA == true
	end
	local okB, resB = pcall(pB.IsFriendsWith, pB, pA.UserId)
	if okB then
		friendPairCache[key] = (resB == true)
		return resB == true
	end
	return friendPairCache[key] == true
end

function PassManager.RefreshAllFriendBoosts()
	if friendRefreshRunning then
		friendRefreshQueued = true
		return
	end
	friendRefreshRunning = true
	repeat
		friendRefreshQueued = false
		local online = Players:GetPlayers()
		local counts: { [number]: number } = {}
		for _, p in ipairs(online) do
			counts[p.UserId] = 0
		end
		for i = 1, #online do
			local pA = online[i]
			for j = i + 1, #online do
				local pB = online[j]
				if pA.Parent and pB.Parent and checkPlayersAreFriends(pA, pB) then
					counts[pA.UserId] = (counts[pA.UserId] or 0) + 1
					counts[pB.UserId] = (counts[pB.UserId] or 0) + 1
				end
			end
		end
		for _, p in ipairs(online) do
			if p.Parent then
				local cnt = counts[p.UserId] or 0
				local boost = math.min(GameConfig.ECONOMY.MAX_FRIEND_BOOST, cnt * GameConfig.ECONOMY.FRIEND_BOOST_PER_FRIEND)
				local prevBoost = friendBoostCache[p.UserId]
				local prevCount = friendCountCache[p.UserId]
				friendCountCache[p.UserId] = cnt
				friendBoostCache[p.UserId] = boost
				if p:GetAttribute("FriendCount") ~= cnt then
					p:SetAttribute("FriendCount", cnt)
				end
				if p:GetAttribute("FriendBoost") ~= boost then
					p:SetAttribute("FriendBoost", boost)
				end
				if prevBoost ~= boost or prevCount ~= cnt then
					if rewardCallbacks.refreshPlotVisuals then
						pcall(rewardCallbacks.refreshPlotVisuals, p)
					end
					if DataService.GetProfile(p) then
						DataService.SyncProfile(p, true)
					end
				end
			end
		end
	until not friendRefreshQueued
	friendRefreshRunning = false
end

function PassManager.GetFriendBoost(player: Player): number
	local cached = friendBoostCache[player.UserId]
	if cached ~= nil then
		return cached
	end
	return tonumber(player:GetAttribute("FriendBoost")) or 0
end

function PassManager.GetServerLuckMultiplier(): number
	if os.time() < serverLuckBoostExpiresAt then
		return 10.0
	end
	return 1.0
end

function PassManager.GetServerLuckRemainingSeconds(): number
	return math.max(0, serverLuckBoostExpiresAt - os.time())
end

local function grantShopCrateProduct(
	player: Player,
	count: number,
	biomeId: string,
	dropTable: { MonetizationConfig.DropEntry },
	mutationMult: number?,
	guaranteedMutation: boolean?
): (number, string?)
	if not rewardCallbacks.addCrateToInventory then
		return 0, nil
	end
	local grantedCount = 0
	local lastUid: string? = nil
	local totalMutLuck = (mutationMult or 1.0) * PassManager.GetPersonalMutationLuckMultiplier(player) * PassManager.GetServerLuckMultiplier()
	for _ = 1, math.max(1, count) do
		local rarity = rollWeightedRarity(dropTable)
		-- Roll uniformly across all biomes for this rarity so Shop crates (e.g. PrimordialCage1x)
		-- don't lock to single-species VolcanicJungle slots!
		local spec = AnimalConfig.RollSpeciesForRarity(rarity, nil)
		local sc = GameConfig.ComputeCrateScale(rarity, 1.35)
		local customMut: Types.AnimalMutation? = nil
		if guaranteedMutation then
			customMut = rollGuaranteedMutation()
		elseif totalMutLuck > 1.05 then
			local rolled = AnimalConfig.RollMutation(totalMutLuck)
			if rolled ~= "None" then
				customMut = rolled
			end
		end
		local uid = rewardCallbacks.addCrateToInventory(player, spec.biomeId or biomeId, rarity, spec.id, sc, {
			customSizeRatio = nil,
			customMutation = customMut,
			originSource = "Wild",
			bypassCap = true,
		})
		if uid then
			grantedCount += 1
			lastUid = uid
		end
	end
	if grantedCount > 0 and lastUid then
		Remotes.Get("CrateDelivered"):FireClient(player, grantedCount, lastUid)
	end
	return grantedCount, lastUid
end

local function grantProductByKey(player: Player, profile: Types.PlayerProfileSchema, prodKey: string): boolean
	local DP = MonetizationConfig.DEVELOPER_PRODUCTS
	local trailDef = (MonetizationConfig.TRAIL_PRODUCTS :: any)[prodKey]
	if trailDef then
		profile.ownedTrails[trailDef.trailId] = true
		profile.equippedTrail = trailDef.trailId
		Remotes.Get("NotifyClient"):FireClient(player, "Unlocked Trail: " .. trailDef.trailId .. "!", Color3.fromRGB(0, 224, 255))
		return true
	end

	local def = (DP :: any)[prodKey]
	if not def then
		return false
	end

	-- 1. Progressive Treadmill Speed Ladder (2x -> 4x -> 6x -> 12x -> 20x -> 32x)
	-- Strict anti-skip & anti-cheap-repeat:
	-- - Cannot exceed exact targetTier (prevents repeating Tier_2 to reach Tier 2+)
	-- - Cannot jump past curTier + 1 (prevents client-side direct PromptProductPurchase skipping earlier tiers)
	if type(def.speedLadderTier) == "number" then
		local curTier = math.clamp(math.floor(tonumber(profile.speedLadderTier) or 0), 0, #MonetizationConfig.SPEED_LADDER)
		local targetTier = math.clamp(math.floor(def.speedLadderTier), 1, #MonetizationConfig.SPEED_LADDER)
		if curTier < targetTier then
			local newTier = math.min(targetTier, curTier + 1)
			profile.speedLadderTier = newTier
			player:SetAttribute("SpeedLadderTier", newTier)
			local mult = MonetizationConfig.GetSpeedLadderMultiplier(newTier)
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("⚡ TREADMILL SPEED UPGRADED TO %dx PERMANENTLY!", mult),
				Color3.fromRGB(84, 245, 255)
			)
		else
			-- Player already owned this tier (e.g. duplicate purchase): give fair scaled Cash compensation
			local compCash = MonetizationConfig.ComputeCashPackAmount(15000 * targetTier, profile.rebirths, profile.penUpgradeLevel)
			profile.coins += compCash
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Tier already owned — granted +$%s Cash bonus!", FormatUtil.Number(compCash)),
				Color3.fromRGB(255, 214, 72)
			)
		end
		return true
	end

	-- 2. Instant % Total Cash Now
	if type(def.cashPercent) == "number" then
		local gain = MonetizationConfig.ComputePctCashGain(
			profile.coins,
			def.cashPercent,
			def.minBaseCoins or 50000,
			profile.rebirths,
			profile.penUpgradeLevel
		)
		profile.coins += gain
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("💵 +%d%% Cash Pack! Received +$%s!", math.round(def.cashPercent * 100), FormatUtil.Number(gain)),
			Color3.fromRGB(84, 245, 148)
		)
		return true
	end

	-- 3. Instant % Total Speed Now
	if type(def.speedPercent) == "number" then
		local gain = MonetizationConfig.ComputePctSpeedGain(
			profile.speedStat,
			def.speedPercent,
			def.minBaseSpeed or 1500,
			profile.rebirths
		)
		profile.speedStat += gain
		if rewardCallbacks.refreshLeaderboards then
			task.spawn(rewardCallbacks.refreshLeaderboards)
		end
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("⚡ +%d%% Speed Pack! Received +%s Speed!", math.round(def.speedPercent * 100), FormatUtil.Number(gain)),
			Color3.fromRGB(84, 232, 255)
		)
		return true
	end

	-- 4. Server Events & Special Products
	if prodKey == "ServerLuckBoost" then
		serverLuckBoostExpiresAt = math.max(os.time(), serverLuckBoostExpiresAt) + (def.durationSeconds or 900)
		if rewardCallbacks.syncActiveBuffs then
			rewardCallbacks.syncActiveBuffs()
		end
		Remotes.Get("GlobalEventBanner"):FireAllClients(player.Name .. " activated 10x Server Mutation Luck (15m)!", Color3.fromRGB(224, 92, 255), 8)
		return true
	elseif prodKey == "CosmicCrateRain" then
		if rewardCallbacks.spawnCrateRain then
			task.spawn(rewardCallbacks.spawnCrateRain)
		end
		Remotes.Get("GlobalEventBanner"):FireAllClients("☄️ " .. player.DisplayName .. " summoned a COSMIC CRATE RAIN across all Biomes!", Color3.fromRGB(168, 96, 255), 9)
		return true
	elseif prodKey == "SkipRebirth" then
		DataService.ApplyRebirthReset(player, profile)
		if rewardCallbacks.refreshLeaderboards then
			task.spawn(rewardCallbacks.refreshLeaderboards)
		end
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("SKIPPED REBIRTH #%d! Coins & Treadmill reset — Permanent +%d%% Cash Bonus!", profile.rebirths, profile.rebirths * 75),
			Color3.fromRGB(255, 118, 224)
		)
		return true
	elseif prodKey == "StarterPack" then
		local alreadyOwned = profile.ownedLassos.TaserTether and profile.ownedVehicles.MudBuggy and profile.ownedTrails.SparkTrail
		profile.ownedLassos.TaserTether = true
		profile.equippedLasso = "TaserTether"
		profile.ownedVehicles.MudBuggy = true
		profile.equippedVehicle = "MudBuggy"
		profile.ownedTrails.SparkTrail = true
		profile.equippedTrail = "SparkTrail"
		if not alreadyOwned then
			profile.coins += 100000
		end
		grantShopCrateProduct(player, 1, "SavannaCamp", { { rarity = "Legendary", weight = 100 } }, 1.5, false)
		Remotes.Get("NotifyClient"):FireClient(player, "Unlocked Starter Ranger Pack (+$100K, Gear & Legendary Cage)!", Color3.fromRGB(84, 245, 148))
		return true
	elseif prodKey == "FantasyPack" then
		profile.ownedTrails[def.trailId] = true
		profile.equippedTrail = def.trailId
		local coinsGain = MonetizationConfig.ComputeCashPackAmount(def.baseCoins, profile.rebirths, profile.penUpgradeLevel)
		profile.coins += coinsGain
		grantShopCrateProduct(player, def.crateCount, def.biomeId, def.dropTable, def.mutationMult, false)
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("Unlocked Fantasy Rescue Pack (3x Mythic+ Cages, Starlight Trail & +$%s)!", FormatUtil.Number(coinsGain)),
			Color3.fromRGB(255, 214, 72)
		)
		return true
	elseif prodKey == "DoubleOfflineCash" then
		local claimed, payout = PassManager.ClaimOfflineCash(player, 2)
		if not claimed then
			-- Buyer-protection fallback if player somehow already claimed 1x right before receipt arrived
			local fallbackGain = MonetizationConfig.ComputeCashPackAmount(35000, profile.rebirths, profile.penUpgradeLevel)
			profile.coins += fallbackGain
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("💰 2x Offline Cash Bonus! Received +$%s!", FormatUtil.Number(fallbackGain)),
				Color3.fromRGB(255, 214, 72)
			)
		end
		return true
	elseif prodKey == "InstantUnbox" or prodKey == "InstantUnboxAll" then
		local count = def.unboxCount or 1
		local opened = if rewardCallbacks.instantUnboxCrates then rewardCallbacks.instantUnboxCrates(player, count) else 0
		Remotes.Get("NotifyClient"):FireClient(player, string.format("Instant Unboxed %d Crate(s)!", opened), Color3.fromRGB(84, 245, 148))
		return true
	elseif def.boostKey then
		grantPersonalBoost(player, profile, def.boostKey, def.durationSeconds or 900)
		Remotes.Get("NotifyClient"):FireClient(player, "Activated " .. def.name .. "!", Color3.fromRGB(84, 245, 148))
		return true
	elseif def.dropTable and def.crateCount then
		local cnt = grantShopCrateProduct(
			player,
			def.crateCount,
			def.biomeId or "VolcanicJungle",
			def.dropTable,
			def.mutationMult,
			def.guaranteedMutation
		)
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("Delivered %dx %s to your Backpack!", cnt, def.name),
			Color3.fromRGB(118, 255, 148)
		)
		return true
	elseif def.baseCoins then
		local coinsGain = MonetizationConfig.ComputeCashPackAmount(def.baseCoins, profile.rebirths, profile.penUpgradeLevel)
		profile.coins += coinsGain
		Remotes.Get("NotifyClient"):FireClient(player, string.format("Purchased %s (+$%s)!", def.name, FormatUtil.Number(coinsGain)), Color3.fromRGB(84, 245, 148))
		return true
	end
	return false
end

local MAX_OFFLINE_CASH_SECONDS = 86400 -- 24 Hours (1 Day max cap)
local MIN_OFFLINE_CASH_SECONDS = 60 -- At least 1 minute offline before showing welcome-back popup

function PassManager.SendOfflineCashOffer(player: Player)
	local prof = DataService.GetProfile(player)
	if not prof or type(prof.pendingOfflineCash) ~= "table" then
		return
	end
	local offer = prof.pendingOfflineCash
	local amt = math.floor(tonumber(offer.amount) or 0)
	if amt <= 0 then
		prof.pendingOfflineCash = nil
		return
	end
	local dpDef = (MonetizationConfig.DEVELOPER_PRODUCTS :: any).DoubleOfflineCash
	Remotes.Get("OfflineCashOffer"):FireClient(player, {
		amount = amt,
		offlineSeconds = math.floor(tonumber(offer.offlineSeconds) or 0),
		rawOfflineSeconds = math.floor(tonumber(offer.rawOfflineSeconds) or 0),
		ratePerSec = tonumber(offer.ratePerSec) or 0,
		maxSeconds = MAX_OFFLINE_CASH_SECONDS,
		doubleRobuxPrice = if dpDef then (dpDef.priceRobux or 12) else 12,
	})
end

function PassManager.EvaluateOfflineCashOnJoin(player: Player, profile: Types.PlayerProfileSchema, ratePerSec: number)
	local now = os.time()
	local prevLogout = tonumber(profile.lastLogoutAt) or 0
	-- Always reset the offline accumulation clock upon every login!
	profile.lastLogoutAt = now

	local cleanRate = math.max(0, tonumber(ratePerSec) or 0)
	if prevLogout > 0 and now > prevLogout and cleanRate > 0 then
		local rawOffline = now - prevLogout
		local cappedOffline = math.min(rawOffline, MAX_OFFLINE_CASH_SECONDS)
		if cappedOffline >= MIN_OFFLINE_CASH_SECONDS then
			local newlyEarned = math.floor(cleanRate * cappedOffline)
			if newlyEarned >= 1 then
				local max24hCash = math.floor(cleanRate * MAX_OFFLINE_CASH_SECONDS)
				local prevPending = if type(profile.pendingOfflineCash) == "table"
					then math.floor(tonumber(profile.pendingOfflineCash.amount) or 0)
					else 0
				local totalAmt = math.min(max24hCash, prevPending + newlyEarned)
				local prevSec = if type(profile.pendingOfflineCash) == "table"
					then math.floor(tonumber(profile.pendingOfflineCash.offlineSeconds) or 0)
					else 0
				profile.pendingOfflineCash = {
					amount = totalAmt,
					offlineSeconds = math.min(MAX_OFFLINE_CASH_SECONDS, prevSec + cappedOffline),
					rawOfflineSeconds = rawOffline,
					ratePerSec = cleanRate,
					calculatedAt = now,
				}
			end
		end
	end

	if type(profile.pendingOfflineCash) == "table" and (tonumber(profile.pendingOfflineCash.amount) or 0) > 0 then
		PassManager.SendOfflineCashOffer(player)
	end
end

function PassManager.ClaimOfflineCash(player: Player, multiplier: number): (boolean, number)
	local profile = DataService.GetProfile(player)
	if not profile or type(profile.pendingOfflineCash) ~= "table" then
		Remotes.Get("OfflineCashOffer"):FireClient(player, nil)
		return false, 0
	end
	local baseAmt = math.floor(tonumber(profile.pendingOfflineCash.amount) or 0)
	-- Atomically clear pendingOfflineCash BEFORE granting coins (zero double-claim race!)
	profile.pendingOfflineCash = nil
	if baseAmt <= 0 then
		Remotes.Get("OfflineCashOffer"):FireClient(player, nil)
		return false, 0
	end
	local mult = if multiplier == 2 then 2 else 1
	local payout = baseAmt * mult
	profile.coins += payout
	Remotes.Get("OfflineCashOffer"):FireClient(player, nil)
	if rewardCallbacks.refreshPlotVisuals then
		rewardCallbacks.refreshPlotVisuals(player)
	end
	DataService.SyncProfile(player, true)
	task.spawn(DataService.SaveProfile, player, false)
	Remotes.Get("NotifyClient"):FireClient(
		player,
		if mult == 2
			then string.format("⚡ 2x OFFLINE AFK CASH CLAIMED! +$%s!", FormatUtil.Number(payout))
			else string.format("💰 Claimed Offline AFK Cash: +$%s!", FormatUtil.Number(payout)),
		if mult == 2 then Color3.fromRGB(255, 214, 72) else Color3.fromRGB(84, 245, 148)
	)
	return true, payout
end

local function ensureAfkState(profile: Types.PlayerProfileSchema): { elapsedSeconds: number, claimedTiers: { [string]: boolean } }
	if type(profile.afkRewards) ~= "table" then
		profile.afkRewards = { elapsedSeconds = 0, claimedTiers = {} }
	end
	local state = profile.afkRewards :: { elapsedSeconds: number, claimedTiers: { [string]: boolean } }
	if type(state.claimedTiers) ~= "table" then
		state.claimedTiers = {}
	end
	state.elapsedSeconds = math.max(0, tonumber(state.elapsedSeconds) or 0)
	return state
end

local function grantRewardBundle(player: Player, profile: Types.PlayerProfileSchema, entry: any): (string, string?)
	local ctx: RewardConfig.RewardScaleContext = {
		incomePerSec = tonumber(player:GetAttribute("IncomePerSec")) or 0,
		speedStat = tonumber(profile.speedStat) or 0,
		effectiveSpeed = tonumber(player:GetAttribute("EffectiveSpeedStat")) or (tonumber(profile.speedStat) or 0),
		stepGainPerPulse = tonumber(player:GetAttribute("StepGainPerPulse")) or GameConfig.GetTreadmillBaseStep(profile.treadmillLevel),
		rebirths = profile.rebirths or 0,
	}
	local coinsGain, speedGain, hasCrate = RewardConfig.ComputeScaledBundle(entry, ctx)
	local parts: { string } = {}
	local grantedCrateUid: string? = nil
	if coinsGain > 0 then
		profile.coins += coinsGain
		table.insert(parts, "+$" .. FormatUtil.Number(coinsGain))
	end
	if speedGain > 0 then
		profile.speedStat += speedGain
		table.insert(parts, "+" .. FormatUtil.Number(speedGain) .. " Spd")
	end
	if hasCrate and rewardCallbacks.addCrateToInventory then
		local bId = entry.biomeId
		local rar = entry.rarity
		local spId = entry.speciesId
		if not (bId and rar and spId) then
			bId, rar, spId = RewardConfig.RollReachableCrate(ctx.effectiveSpeed, entry.minRarityTier, entry.preferHighestBiome)
		end
		local bonusSize = if entry.isOP then 1.85 else 1.25
		local sc = GameConfig.ComputeCrateScale(rar, bonusSize)
		grantedCrateUid = rewardCallbacks.addCrateToInventory(player, bId, rar, spId, sc, {
			customSizeRatio = bonusSize,
			originSource = "Wild",
			bypassCap = true,
		})
		table.insert(parts, tostring(rar) .. " Crate")
	end
	return table.concat(parts, " & "), grantedCrateUid
end

local function formatWaitTime(secs: number): string
	local s = math.max(1, math.ceil(secs))
	if s >= 3600 then
		local h = math.floor(s / 3600)
		local m = math.floor((s % 3600) / 60)
		return string.format("%dh %dm", h, m)
	elseif s >= 60 then
		local m = math.floor(s / 60)
		local r = s % 60
		return string.format("%dm %ds", m, r)
	end
	return string.format("%ds", s)
end

function PassManager.ClaimDailyReward(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local now = os.time()
	local elapsed = now - profile.dailyReward.lastClaimTime
	if elapsed < 86400 and profile.dailyReward.lastClaimTime > 0 then
		local rem = 86400 - elapsed
		Remotes.Get("NotifyClient"):FireClient(player, "Daily Reward locked! Ready in " .. formatWaitTime(rem) .. ".", Color3.fromRGB(255, 196, 62))
		return
	end
	if elapsed > 86400 * 2 then
		profile.dailyReward.streak = 0
	end
	profile.dailyReward.streak = (profile.dailyReward.streak % #RewardConfig.DAILY) + 1
	profile.dailyReward.lastClaimTime = now

	local reward = RewardConfig.DAILY[profile.dailyReward.streak]
	local summary, crateUid = grantRewardBundle(player, profile, reward)
	local vipBonusText = ""
	if PassManager.OwnsPass(player, "VIP") then
		local luckyDef = MonetizationConfig.DEVELOPER_PRODUCTS.LuckyCage1x
		local cnt, vipUid = grantShopCrateProduct(player, 1, luckyDef.biomeId, luckyDef.dropTable, luckyDef.mutationMult, false)
		if cnt > 0 then
			crateUid = vipUid or crateUid
			vipBonusText = " + VIP Bonus Lucky Cage!"
		end
	end

	if rewardCallbacks.refreshPlotVisuals then
		rewardCallbacks.refreshPlotVisuals(player)
	end
	DataService.SyncProfile(player)
	task.spawn(DataService.SaveProfile, player)
	if crateUid then
		Remotes.Get("CrateDelivered"):FireClient(player, 1, crateUid)
	end
	Remotes.Get("NotifyClient"):FireClient(
		player,
		string.format("Day %d Reward Claimed! %s%s", profile.dailyReward.streak, summary, vipBonusText),
		Color3.fromRGB(84, 245, 148)
	)
end

function PassManager.ClaimAfkGift(player: Player, tierIdx: number)
	if typeof(tierIdx) ~= "number" or tierIdx < 1 or tierIdx > #RewardConfig.AFK_GIFTS then
		Remotes.Get("NotifyClient"):FireClient(player, "Invalid AFK Gift selection!", Color3.fromRGB(255, 86, 86))
		return
	end
	local idx = math.floor(tierIdx)
	local def = RewardConfig.AFK_GIFTS[idx]
	local profile = DataService.GetProfile(player)
	if not def or not profile then
		return
	end
	local afk = ensureAfkState(profile)
	local key = tostring(idx)
	if afk.claimedTiers[key] then
		Remotes.Get("NotifyClient"):FireClient(player, "AFK Gift (" .. def.timeLabel .. ") already claimed!", Color3.fromRGB(255, 196, 62))
		return
	end
	if afk.elapsedSeconds < def.requiredSeconds then
		local rem = math.ceil(def.requiredSeconds - afk.elapsedSeconds)
		Remotes.Get("NotifyClient"):FireClient(player, "AFK Gift locked! Play " .. formatWaitTime(rem) .. " more to claim.", Color3.fromRGB(255, 112, 92))
		return
	end
	afk.claimedTiers[key] = true
	local summary, crateUid = grantRewardBundle(player, profile, def)
	if rewardCallbacks.refreshPlotVisuals then
		rewardCallbacks.refreshPlotVisuals(player)
	end
	DataService.SyncProfile(player)
	task.spawn(DataService.SaveProfile, player)
	if crateUid then
		Remotes.Get("CrateDelivered"):FireClient(player, 1, crateUid)
	end
	Remotes.Get("NotifyClient"):FireClient(player, string.format("AFK Gift (%s) Claimed: %s!", def.timeLabel, summary), Color3.fromRGB(118, 255, 148))
end

function PassManager.ClaimAllAfkGifts(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local afk = ensureAfkState(profile)
	local claimed = 0
	local allAlreadyClaimed = true
	local lastCrateUid: string? = nil
	local crateCount = 0
	for idx, def in ipairs(RewardConfig.AFK_GIFTS) do
		local key = tostring(idx)
		if not afk.claimedTiers[key] then
			allAlreadyClaimed = false
			if afk.elapsedSeconds >= def.requiredSeconds then
				afk.claimedTiers[key] = true
				local _, cUid = grantRewardBundle(player, profile, def)
				if cUid then
					lastCrateUid = cUid
					crateCount += 1
				end
				claimed += 1
			end
		end
	end
	if claimed > 0 then
		if rewardCallbacks.refreshPlotVisuals then
			rewardCallbacks.refreshPlotVisuals(player)
		end
		DataService.SyncProfile(player)
		task.spawn(DataService.SaveProfile, player)
		if lastCrateUid then
			Remotes.Get("CrateDelivered"):FireClient(player, crateCount, lastCrateUid)
		end
		Remotes.Get("NotifyClient"):FireClient(player, string.format("Claimed %d AFK Gifts!", claimed), Color3.fromRGB(118, 255, 148))
	elseif allAlreadyClaimed then
		Remotes.Get("NotifyClient"):FireClient(player, "All AFK Gifts claimed! Click NEW 2H CYCLE to restart.", Color3.fromRGB(255, 196, 62))
	else
		Remotes.Get("NotifyClient"):FireClient(player, "No AFK Gifts ready yet — wait for the timer!", Color3.fromRGB(255, 196, 62))
	end
end

function PassManager.ResetAfkCycle(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local afk = ensureAfkState(profile)
	for idx = 1, #RewardConfig.AFK_GIFTS do
		if not afk.claimedTiers[tostring(idx)] then
			Remotes.Get("NotifyClient"):FireClient(player, "Claim all 9 AFK Gifts before starting a new 2H cycle!", Color3.fromRGB(255, 196, 62))
			return
		end
	end
	afk.elapsedSeconds = 0
	afk.claimedTiers = {}
	player:SetAttribute("AfkSeconds", 0)
	DataService.SyncProfile(player)
	task.spawn(DataService.SaveProfile, player)
	Remotes.Get("NotifyClient"):FireClient(player, "Started a fresh 2-Hour AFK Gift cycle!", Color3.fromRGB(118, 224, 255))
end

function PassManager.Init()
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("FriendCount", 0)
		player:SetAttribute("FriendBoost", 0)
		task.spawn(syncPassAttributes, player)
		task.spawn(PassManager.RefreshAllFriendBoosts)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		player:SetAttribute("FriendCount", friendCountCache[player.UserId] or 0)
		player:SetAttribute("FriendBoost", friendBoostCache[player.UserId] or 0)
		task.spawn(syncPassAttributes, player)
	end
	task.spawn(PassManager.RefreshAllFriendBoosts)
	task.spawn(function()
		while true do
			task.wait(25)
			if #Players:GetPlayers() >= 2 then
				PassManager.RefreshAllFriendBoosts()
			end
		end
	end)

	local lastRewardRemoteAt: { [number]: number } = {}
	local function checkRewardRateLimit(player: Player, cooldown: number): boolean
		local nowClk = os.clock()
		if nowClk - (lastRewardRemoteAt[player.UserId] or 0) < cooldown then
			return false
		end
		lastRewardRemoteAt[player.UserId] = nowClk
		return true
	end
	Players.PlayerRemoving:Connect(function(p)
		lastRewardRemoteAt[p.UserId] = nil
	end)

	Remotes.Get("ClaimDailyReward").OnServerEvent:Connect(function(player)
		if not checkRewardRateLimit(player, 0.35) then return end
		PassManager.ClaimDailyReward(player)
	end)
	Remotes.Get("ClaimAfkGift").OnServerEvent:Connect(function(player, tierIdx)
		if not checkRewardRateLimit(player, 0.25) then return end
		PassManager.ClaimAfkGift(player, tonumber(tierIdx) or 0)
	end)
	Remotes.Get("ClaimAllAfkGifts").OnServerEvent:Connect(function(player)
		if not checkRewardRateLimit(player, 0.40) then return end
		PassManager.ClaimAllAfkGifts(player)
	end)
	Remotes.Get("ResetAfkCycle").OnServerEvent:Connect(function(player)
		if not checkRewardRateLimit(player, 0.45) then return end
		PassManager.ResetAfkCycle(player)
	end)

	local lastOfflineClaimAt: { [number]: number } = {}
	Remotes.Get("ClaimOfflineCash").OnServerEvent:Connect(function(player)
		local nowClk = os.clock()
		if nowClk - (lastOfflineClaimAt[player.UserId] or 0) < 0.5 then
			return
		end
		lastOfflineClaimAt[player.UserId] = nowClk
		-- Server strictly forces multiplier = 1 on free claim remote (2x ONLY via ProcessReceipt!)
		PassManager.ClaimOfflineCash(player, 1)
	end)

	-- In-game Cash Potion purchase (F2P sink for 2x Cash & 2x Speed 15m potions)
	local lastCashBoostAt: { [number]: number } = {}
	Remotes.Get("BuyCashBoost").OnServerEvent:Connect(function(player, prodKey)
		if typeof(prodKey) ~= "string" then
			return
		end
		local nowClk = os.clock()
		if nowClk - (lastCashBoostAt[player.UserId] or 0) < 0.35 then
			return
		end
		lastCashBoostAt[player.UserId] = nowClk
		local def = (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[prodKey]
		if not def or not def.cashCostBase or not def.boostKey then
			Remotes.Get("NotifyClient"):FireClient(player, "This boost cannot be purchased with Cash!", Color3.fromRGB(255, 86, 86))
			return
		end
		local profile = DataService.GetProfile(player)
		if not profile then
			return
		end
		local cost = MonetizationConfig.ComputeCashPotionCost(def.cashCostBase, profile.rebirths)
		local curCoins = tonumber(profile.coins) or 0
		if curCoins ~= curCoins or curCoins < cost then
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Need $%s Cash for %s!", FormatUtil.Number(cost), def.name),
				Color3.fromRGB(255, 86, 86)
			)
			return
		end
		profile.coins = math.max(0, curCoins - cost)
		grantPersonalBoost(player, profile, def.boostKey, def.durationSeconds or 900)
		DataService.SyncProfile(player, true)
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("Activated %s (-$%s)!", def.name, FormatUtil.Number(cost)),
			Color3.fromRGB(84, 245, 148)
		)
	end)

	-- Playtime / AFK timer & personal potion expiry ticker (1s lightweight updates)
	task.spawn(function()
		while true do
			task.wait(1)
			local nowUnix = os.time()
			for _, p in ipairs(Players:GetPlayers()) do
				local prof = DataService.GetProfile(p)
				if prof then
					local afk = ensureAfkState(prof)
					afk.elapsedSeconds += 1
					p:SetAttribute("AfkSeconds", afk.elapsedSeconds)

					local flags = lastBoostActiveFlags[p.UserId]
					if flags and type(prof.activeBoosts) == "table" then
						local expiredAny = false
						for _, bKey in ipairs(PERSONAL_BOOST_KEYS) do
							if flags[bKey] and nowUnix >= (tonumber(prof.activeBoosts[bKey]) or 0) then
								flags[bKey] = false
								p:SetAttribute("PersonalBoost_" .. bKey, 0)
								expiredAny = true
							end
						end
						if expiredAny and rewardCallbacks.refreshPlotVisuals then
							rewardCallbacks.refreshPlotVisuals(p)
						end
					end
				end
			end
		end
	end)

	local function recordPurchaseIntent(userId: number, prodId: number, prodKey: string, prof: Types.PlayerProfileSchema?)
		if not pendingPurchaseIntent[userId] then
			pendingPurchaseIntent[userId] = {}
		end
		pendingPurchaseIntent[userId][prodId] = { prodKey = prodKey, at = os.clock() }
		if prof then
			prof.lastPendingProductKey = prodKey
		end
	end

	local function checkPromptDebounce(player: Player): boolean
		local nowClk = os.clock()
		if nowClk - (lastPromptAt[player.UserId] or 0) < 0.45 then
			return false
		end
		lastPromptAt[player.UserId] = nowClk
		return true
	end

	Remotes.Get("PromptGamePass").OnServerEvent:Connect(function(player, passKey)
		if typeof(passKey) ~= "string" or not checkPromptDebounce(player) then
			return
		end
		local def = (MonetizationConfig.GAME_PASSES :: any)[passKey]
		if not def then
			Remotes.Get("NotifyClient"):FireClient(player, "Unknown Game Pass!", Color3.fromRGB(255, 86, 86))
			return
		end
		if type(def.id) ~= "number" or def.id <= 0 then
			Remotes.Get("NotifyClient"):FireClient(player, string.format("Purchase Unavailable: %s (Robux Pass ID not configured yet)", def.name), Color3.fromRGB(255, 112, 92))
			return
		end
		if PassManager.OwnsPass(player, passKey) then
			Remotes.Get("NotifyClient"):FireClient(player, string.format("You already own %s!", def.name), Color3.fromRGB(255, 198, 62))
			return
		end
		local ok = pcall(function()
			MarketplaceService:PromptGamePassPurchase(player, def.id)
		end)
		if not ok then
			Remotes.Get("NotifyClient"):FireClient(player, "Could not open Robux purchase prompt — please try again!", Color3.fromRGB(255, 86, 86))
		end
	end)

	Remotes.Get("PromptProduct").OnServerEvent:Connect(function(player, prodKey)
		if typeof(prodKey) ~= "string" or not checkPromptDebounce(player) then
			return
		end
		local prof = DataService.GetProfile(player)
		local trailDef = (MonetizationConfig.TRAIL_PRODUCTS :: any)[prodKey]
		if trailDef then
			if prof and prof.ownedTrails[trailDef.trailId] then
				Remotes.Get("NotifyClient"):FireClient(player, "You already own this Trail!", Color3.fromRGB(255, 198, 62))
				return
			end
			if (trailDef.passId or 0) > 0 then
				local ok = pcall(function()
					MarketplaceService:PromptGamePassPurchase(player, trailDef.passId)
				end)
				if not ok then
					Remotes.Get("NotifyClient"):FireClient(player, "Could not open Robux purchase prompt — please try again!", Color3.fromRGB(255, 86, 86))
				end
				return
			end
			local resolvedId = MonetizationConfig.ResolveProductId(prodKey)
			if resolvedId <= 0 then
				Remotes.Get("NotifyClient"):FireClient(player, string.format("Purchase Unavailable: %s (Configure %s ID in MonetizationConfig)", prodKey, tostring(trailDef.priceTier or prodKey)), Color3.fromRGB(255, 112, 92))
				return
			end
			recordPurchaseIntent(player.UserId, resolvedId, prodKey, prof)
			local ok = pcall(function()
				MarketplaceService:PromptProductPurchase(player, resolvedId)
			end)
			if not ok then
				Remotes.Get("NotifyClient"):FireClient(player, "Could not open Robux purchase prompt — please try again!", Color3.fromRGB(255, 86, 86))
			end
			return
		end

		local def = (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[prodKey]
		if not def then
			Remotes.Get("NotifyClient"):FireClient(player, "Purchase Unavailable: Item not found!", Color3.fromRGB(255, 86, 86))
			return
		end
		if type(def.speedLadderTier) == "number" and prof then
			local curTier = math.clamp(math.floor(tonumber(prof.speedLadderTier) or 0), 0, #MonetizationConfig.SPEED_LADDER)
			if curTier >= def.speedLadderTier then
				Remotes.Get("NotifyClient"):FireClient(player, "You already unlocked this Speed Multiplier tier!", Color3.fromRGB(255, 198, 62))
				return
			end
			if def.speedLadderTier > curTier + 1 then
				local nextDef = MonetizationConfig.SPEED_LADDER[curTier + 1]
				Remotes.Get("NotifyClient"):FireClient(
					player,
					string.format("Unlock %s (%d R$) first!", nextDef.name, nextDef.priceRobux),
					Color3.fromRGB(255, 198, 62)
				)
				return
			end
		end
		if def.oneTime and prodKey == "StarterPack" and prof then
			if prof.ownedLassos.TaserTether and prof.ownedVehicles.MudBuggy and prof.ownedTrails.SparkTrail then
				Remotes.Get("NotifyClient"):FireClient(player, "You already own the Starter Ranger Pack!", Color3.fromRGB(255, 198, 62))
				return
			end
		end
		if prodKey == "DoubleOfflineCash" then
			local amt = if prof and type(prof.pendingOfflineCash) == "table" then math.floor(tonumber(prof.pendingOfflineCash.amount) or 0) else 0
			if amt <= 0 then
				Remotes.Get("NotifyClient"):FireClient(player, "No Offline AFK Cash available to double right now!", Color3.fromRGB(255, 198, 62))
				return
			end
		end
		if (prodKey == "InstantUnbox" or prodKey == "InstantUnboxAll") and prof then
			local pendingCnt = 0
			if type(prof.pendingCrates) == "table" then
				for _ in pairs(prof.pendingCrates) do
					pendingCnt += 1
				end
			end
			if pendingCnt == 0 then
				Remotes.Get("NotifyClient"):FireClient(player, "No pending crates in your Pen to instant-unbox!", Color3.fromRGB(255, 198, 62))
				return
			end
		end
		local resolvedId = MonetizationConfig.ResolveProductId(prodKey)
		if resolvedId <= 0 then
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Purchase Unavailable: %s (Set %s Robux ID in MonetizationConfig)", def.name, tostring(def.priceTier or prodKey)),
				Color3.fromRGB(255, 112, 92)
			)
			return
		end
		recordPurchaseIntent(player.UserId, resolvedId, prodKey, prof)
		local ok = pcall(function()
			MarketplaceService:PromptProductPurchase(player, resolvedId)
		end)
		if not ok then
			Remotes.Get("NotifyClient"):FireClient(player, "Could not open Robux purchase prompt — please try again!", Color3.fromRGB(255, 86, 86))
		end
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased or type(passId) ~= "number" or passId <= 0 then
			if not purchased then
				Remotes.Get("NotifyClient"):FireClient(player, "Robux purchase cancelled or not completed.", Color3.fromRGB(255, 168, 82))
			end
			return
		end
		ownershipCache[player.UserId] = ownershipCache[player.UserId] or {}
		local prof = DataService.GetProfile(player)
		local matchedAny = false
		for key, def in pairs(MonetizationConfig.GAME_PASSES) do
			if type(def.id) == "number" and def.id > 0 and def.id == passId then
				ownershipCache[player.UserId][key] = true
				if prof and type(prof.revokedPasses) == "table" then
					prof.revokedPasses[key] = nil
				end
				matchedAny = true
				syncPassAttributes(player)
				if rewardCallbacks.refreshPlotVisuals then
					rewardCallbacks.refreshPlotVisuals(player)
				end
				Remotes.Get("NotifyClient"):FireClient(player, "Unlocked Game Pass: " .. def.name .. "!", Color3.fromRGB(84, 245, 148))
			end
		end
		if prof and MonetizationConfig.TRAIL_PRODUCTS then
			for _, tDef in pairs(MonetizationConfig.TRAIL_PRODUCTS :: any) do
				if type(tDef.passId) == "number" and tDef.passId > 0 and tDef.passId == passId then
					prof.ownedTrails[tDef.trailId] = true
					prof.equippedTrail = tDef.trailId
					matchedAny = true
					Remotes.Get("NotifyClient"):FireClient(player, "Unlocked Trail: " .. tDef.trailId .. "!", Color3.fromRGB(0, 224, 255))
				end
			end
		end
		if matchedAny then
			DataService.SyncProfile(player)
		end
	end)

	pcall(function()
		MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, isPurchased)
			if not isPurchased then
				if pendingPurchaseIntent[userId] then
					pendingPurchaseIntent[userId][productId] = nil
				end
				local p = Players:GetPlayerByUserId(userId)
				if p then
					Remotes.Get("NotifyClient"):FireClient(p, "Robux purchase cancelled or not completed.", Color3.fromRGB(255, 168, 82))
				end
			end
		end)
	end)

	MarketplaceService.ProcessReceipt = function(receiptInfo)
		local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local profile = DataService.GetProfile(player)
		if not profile then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local prodId = receiptInfo.ProductId
		if type(prodId) ~= "number" or prodId <= 0 then
			warn("[PassManager] Rejected invalid ProductId in receipt:", tostring(prodId))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local purchaseId = tostring(receiptInfo.PurchaseId or "")
		-- Idempotency guard: never grant the same PurchaseId twice across retries/crashes
		if purchaseId ~= "" and DataService.HasProcessedReceipt(profile, purchaseId) then
			local persisted = DataService.SaveProfile(player, false)
			return if persisted then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local targetKey: string? = nil

		-- Step 1: Check dedicated per-product IDs first (if developer assigned custom IDs)
		for key, def in pairs(MonetizationConfig.DEVELOPER_PRODUCTS :: any) do
			if type(def.id) == "number" and def.id > 0 and def.id == prodId then
				targetKey = key
				break
			end
		end
		if not targetKey and MonetizationConfig.TRAIL_PRODUCTS then
			for key, tDef in pairs(MonetizationConfig.TRAIL_PRODUCTS :: any) do
				if type(tDef.id) == "number" and tDef.id > 0 and tDef.id == prodId then
					targetKey = key
					break
				end
			end
		end

		-- Step 2: Check Shared Price-Tier Developer Products with STRICT priceTier verification
		if not targetKey then
			local matchedTierKey: string? = nil
			local matchedTierDef: any = nil
			for tierKey, tierDef in pairs(MonetizationConfig.PRICE_TIER_PRODUCTS :: any) do
				if type(tierDef.id) == "number" and tierDef.id > 0 and tierDef.id == prodId then
					matchedTierKey = tierKey
					matchedTierDef = tierDef
					break
				end
			end
			if matchedTierKey and matchedTierDef then
				local userIntents = pendingPurchaseIntent[player.UserId]
				local intent = if userIntents then userIntents[prodId] else nil
				if intent and (os.clock() - intent.at) < 300 then
					-- Strict cross-tier check: intent key MUST belong to THIS exact priceTier!
					local intentDef = (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[intent.prodKey]
						or (MonetizationConfig.TRAIL_PRODUCTS :: any)[intent.prodKey]
					if intentDef and intentDef.priceTier == matchedTierKey then
						targetKey = intent.prodKey
					end
					if userIntents then
						userIntents[prodId] = nil
					end
				end
				if not targetKey and type(profile.lastPendingProductKey) == "string" and profile.lastPendingProductKey ~= "" then
					local savedDef = (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[profile.lastPendingProductKey]
						or (MonetizationConfig.TRAIL_PRODUCTS :: any)[profile.lastPendingProductKey]
					if savedDef and savedDef.priceTier == matchedTierKey then
						targetKey = profile.lastPendingProductKey
					end
				end
				if not targetKey then
					targetKey = matchedTierDef.fallbackKey
				end
			end
		end

		if not targetKey then
			warn(string.format("[PassManager] Unrecognized ProductId=%d for userId=%d — returning NotProcessedYet to protect buyer!", prodId, receiptInfo.PlayerId))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local granted = grantProductByKey(player, profile, targetKey)
		if not granted then
			warn(string.format("[PassManager] Failed to grant prodKey=%s for userId=%d — returning NotProcessedYet!", targetKey, receiptInfo.PlayerId))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		profile.lastPendingProductKey = nil

		if purchaseId ~= "" then
			DataService.MarkReceiptProcessed(profile, purchaseId)
		end
		if rewardCallbacks.refreshPlotVisuals then
			rewardCallbacks.refreshPlotVisuals(player)
		end
		DataService.SyncProfile(player)
		local saved = DataService.SaveProfile(player, false)
		return if saved then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
	end

	Players.PlayerRemoving:Connect(function(player)
		ownershipCache[player.UserId] = nil
		lastBoostActiveFlags[player.UserId] = nil
		pendingPurchaseIntent[player.UserId] = nil
		lastPromptAt[player.UserId] = nil
		lastCashBoostAt[player.UserId] = nil
		lastOfflineClaimAt[player.UserId] = nil
		friendBoostCache[player.UserId] = nil
		friendCountCache[player.UserId] = nil
		local uidStr = tostring(player.UserId)
		for k in pairs(friendPairCache) do
			if string.find(k, uidStr, 1, true) then
				friendPairCache[k] = nil
			end
		end
		task.defer(PassManager.RefreshAllFriendBoosts)
	end)
end

return PassManager
