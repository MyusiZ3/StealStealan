--!strict
-- PromoCodeService.luau
-- Server-authoritative Promo Code redemption (Built-In + Live Owner DataStore codes synced cross-server via MessagingService)

local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonetizationConfig = require(ReplicatedStorage.Config.MonetizationConfig)
local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local DataService = require(script.Parent.DataService)
local PassManager = require(script.Parent.PassManager)
local PlotService = require(script.Parent.PlotService)

local PromoCodeService = {}

export type PromoRewardType =
	"Cash"
	| "Speed"
	| "LuckyCage"
	| "UltraLuckyCage"
	| "MythicCage"
	| "CashPotion15m"
	| "SpeedPotion15m"
	| "RainbowPotion15m"
	| "GamePass"

export type PromoCodeEntry = {
	code: string,
	rewardType: PromoRewardType,
	amount: number,
	passKey: string?,
	expiresAt: number, -- 0 = never expires
	description: string,
	createdBy: string,
	createdAt: number,
	isBuiltIn: boolean?,
}

local STORE_NAME = "PromoCodes_v1"
local STORE_KEY = "GlobalCodesMap"
local SYNC_TOPIC = "StealStealan_PromoCodes_v1"

local codeStore: DataStore? = nil
pcall(function()
	codeStore = DataStoreService:GetDataStore(STORE_NAME)
end)

local BUILTIN_CODES: { [string]: PromoCodeEntry } = {
	RELEASE = {
		code = "RELEASE",
		rewardType = "LuckyCage",
		amount = 1,
		expiresAt = 0,
		description = "1x Lucky Cage + Starter Cash Bonus!",
		createdBy = "System",
		createdAt = 0,
		isBuiltIn = true,
	},
	WILDRESCUE = {
		code = "WILDRESCUE",
		rewardType = "CashPotion15m",
		amount = 1,
		expiresAt = 0,
		description = "2x Cash Potion (15m)!",
		createdBy = "System",
		createdAt = 0,
		isBuiltIn = true,
	},
	RANGER100 = {
		code = "RANGER100",
		rewardType = "SpeedPotion15m",
		amount = 1,
		expiresAt = 0,
		description = "2x Speed Potion (15m) + Speed Boost!",
		createdBy = "System",
		createdAt = 0,
		isBuiltIn = true,
	},
}

local liveCodes: { [string]: PromoCodeEntry } = {}
local lastRedeemAt: { [number]: number } = {}

local VALID_REWARD_TYPES: { [string]: boolean } = {
	Cash = true,
	Speed = true,
	LuckyCage = true,
	UltraLuckyCage = true,
	MythicCage = true,
	CashPotion15m = true,
	SpeedPotion15m = true,
	RainbowPotion15m = true,
	GamePass = true,
}

local function normalizeCode(raw: string): string
	local trimmed = string.gsub(string.upper(raw), "%s+", "")
	return string.gsub(trimmed, "[^%w_%-]", "")
end

local function loadLiveCodesFromStore()
	if not codeStore then
		return
	end
	local ok, data = pcall(function()
		return (codeStore :: DataStore):GetAsync(STORE_KEY)
	end)
	if ok and type(data) == "table" then
		table.clear(liveCodes)
		for k, entry in pairs(data) do
			if type(k) == "string" and type(entry) == "table" and VALID_REWARD_TYPES[tostring(entry.rewardType)] then
				local norm = normalizeCode(k)
				if #norm >= 2 then
					liveCodes[norm] = {
						code = norm,
						rewardType = entry.rewardType,
						amount = math.max(1, tonumber(entry.amount) or 1),
						passKey = if type(entry.passKey) == "string" then entry.passKey else nil,
						expiresAt = math.max(0, tonumber(entry.expiresAt) or 0),
						description = tostring(entry.description or ""),
						createdBy = tostring(entry.createdBy or "Owner"),
						createdAt = tonumber(entry.createdAt) or 0,
						isBuiltIn = false,
					}
				end
			end
		end
	end
end

local function saveLiveCodesToStore(broadcast: boolean)
	if codeStore then
		pcall(function()
			(codeStore :: DataStore):SetAsync(STORE_KEY, liveCodes)
		end)
	end
	if broadcast then
		task.spawn(function()
			pcall(function()
				MessagingService:PublishAsync(SYNC_TOPIC, {
					originJobId = game.JobId,
					codes = liveCodes,
				})
			end)
		end)
	end
end

local function rollWeightedRarity(dropTable: { MonetizationConfig.DropEntry }): Types.AnimalRarity
	local total = 0
	for _, e in ipairs(dropTable) do
		total += math.max(0, e.weight)
	end
	local r = math.random() * math.max(1, total)
	local acc = 0
	for _, e in ipairs(dropTable) do
		acc += math.max(0, e.weight)
		if r <= acc then
			return e.rarity :: Types.AnimalRarity
		end
	end
	return "Legendary"
end

local function deliverShopCrate(player: Player, productKey: string, count: number): number
	local def = (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[productKey]
	if not def or type(def.dropTable) ~= "table" then
		return 0
	end
	local biomeId = tostring(def.biomeId or "SavannaCamp")
	local delivered = 0
	local lastUid: string? = nil
	for _ = 1, math.clamp(math.floor(count), 1, 5) do
		local rar = rollWeightedRarity(def.dropTable)
		local spec = AnimalConfig.RollSpeciesForRarity(rar, biomeId)
		local uid = PlotService.AddCrateToInventory(player, biomeId, rar, spec.id, nil, {
			originSource = "Wild",
			bypassCap = true,
		})
		if uid then
			delivered += 1
			lastUid = uid
		end
	end
	if delivered > 0 then
		Remotes.Get("CrateDelivered"):FireClient(player, delivered, lastUid)
	end
	return delivered
end

local function grantCodeReward(player: Player, profile: Types.PlayerProfileSchema, entry: PromoCodeEntry): (boolean, string)
	local rType = entry.rewardType
	local amt = math.max(1, math.floor(tonumber(entry.amount) or 1))

	if rType == "Cash" then
		local gain = MonetizationConfig.ComputeCashPackAmount(math.min(amt, 1e15), profile.rebirths, profile.penUpgradeLevel)
		profile.coins += gain
		return true, "+$" .. FormatUtil.Number(gain) .. " Cash"
	elseif rType == "Speed" then
		local gain = math.min(amt, 1e12)
		profile.speedStat += gain
		return true, "+" .. FormatUtil.Number(gain) .. " Speed"
	elseif rType == "LuckyCage" then
		local cnt = deliverShopCrate(player, "LuckyCage1x", amt)
		if cnt <= 0 then
			return false, "Could not deliver Lucky Cage reward!"
		end
		if entry.code == "RELEASE" then
			local bonus = MonetizationConfig.ComputeCashPackAmount(50000, profile.rebirths, profile.penUpgradeLevel)
			profile.coins += bonus
			return true, string.format("%dx Lucky Cage + $%s Cash", cnt, FormatUtil.Number(bonus))
		end
		return true, string.format("%dx Lucky Cage", cnt)
	elseif rType == "UltraLuckyCage" then
		local cnt = deliverShopCrate(player, "UltraLuckyCage1x", amt)
		return cnt > 0, string.format("%dx Ultra Lucky Cage", cnt)
	elseif rType == "MythicCage" then
		local cnt = deliverShopCrate(player, "MythicCage1x", amt)
		return cnt > 0, string.format("%dx Mythic Sovereign Cage", cnt)
	elseif rType == "CashPotion15m" then
		PassManager.GrantPersonalBoost(player, "Cash2x", 900 * math.clamp(amt, 1, 4))
		return true, string.format("2x Cash Potion (%dm)", 15 * math.clamp(amt, 1, 4))
	elseif rType == "SpeedPotion15m" then
		PassManager.GrantPersonalBoost(player, "Speed2x", 900 * math.clamp(amt, 1, 4))
		if entry.code == "RANGER100" then
			profile.speedStat += 500
			return true, "2x Speed Potion (15m) + 500 Speed"
		end
		return true, string.format("2x Speed Potion (%dm)", 15 * math.clamp(amt, 1, 4))
	elseif rType == "RainbowPotion15m" then
		PassManager.GrantPersonalBoost(player, "RainbowMut", 900 * math.clamp(amt, 1, 4))
		return true, string.format("3x Rainbow Mutation Potion (%dm)", 15 * math.clamp(amt, 1, 4))
	elseif rType == "GamePass" then
		local pk = tostring(entry.passKey or "VIP")
		local ok, name = PassManager.OwnerGiftPass(player, pk)
		return ok, if ok then ("FREE Game Pass: " .. name) else name
	end
	return false, "Invalid code reward configuration."
end

-- Owner-only API (called exclusively by verified Rank 3 AdminService commands)
function PromoCodeService.CreateLiveCode(
	rawCode: string,
	rewardType: string,
	amount: number,
	durationHours: number,
	passKey: string?,
	createdBy: string
): (boolean, string)
	if #rawCode > 64 then
		return false, "Code must be 2–24 letters/numbers!"
	end
	local norm = normalizeCode(rawCode)
	if #norm < 2 or #norm > 24 then
		return false, "Code must be 2–24 letters/numbers!"
	end
	if not VALID_REWARD_TYPES[rewardType] then
		return false, "Invalid reward type!"
	end
	local cleanAmt = math.clamp(math.floor(tonumber(amount) or 1), 1, 1e12)
	if rewardType == "LuckyCage" or rewardType == "UltraLuckyCage" or rewardType == "MythicCage" then
		cleanAmt = math.clamp(cleanAmt, 1, 5)
	elseif rewardType == "CashPotion15m" or rewardType == "SpeedPotion15m" or rewardType == "RainbowPotion15m" then
		cleanAmt = math.clamp(cleanAmt, 1, 4)
	end
	local cleanPassKey: string? = nil
	if rewardType == "GamePass" then
		local pk = tostring(passKey or "VIP")
		if not (MonetizationConfig.GAME_PASSES :: any)[pk] then
			return false, "Invalid Game Pass key!"
		end
		cleanPassKey = pk
	end
	local hrs = math.max(0, tonumber(durationHours) or 0)
	local expiresAt = if hrs > 0 then (os.time() + math.floor(hrs * 3600)) else 0

	local desc: string
	if rewardType == "Cash" then
		desc = "$" .. FormatUtil.Number(cleanAmt) .. " Scaled Cash"
	elseif rewardType == "Speed" then
		desc = "+" .. FormatUtil.Number(cleanAmt) .. " Speed"
	elseif rewardType == "GamePass" then
		desc = "FREE GamePass: " .. tostring(cleanPassKey)
	else
		desc = string.format("%dx %s", cleanAmt, rewardType)
	end

	liveCodes[norm] = {
		code = norm,
		rewardType = rewardType :: PromoRewardType,
		amount = cleanAmt,
		passKey = cleanPassKey,
		expiresAt = expiresAt,
		description = desc,
		createdBy = createdBy,
		createdAt = os.time(),
		isBuiltIn = false,
	}
	saveLiveCodesToStore(true)
	return true, string.format("Created Live Code [%s] -> %s!", norm, desc)
end

function PromoCodeService.DeleteLiveCode(rawCode: string): (boolean, string)
	if #rawCode > 64 then
		return false, "Invalid promo code!"
	end
	local norm = normalizeCode(rawCode)
	if not liveCodes[norm] then
		if BUILTIN_CODES[norm] then
			return false, "Built-in starter codes cannot be deleted (you can override them by creating a live code with the same name)."
		end
		return false, "Live code not found: " .. norm
	end
	liveCodes[norm] = nil
	saveLiveCodesToStore(true)
	return true, "Deleted Live Code: " .. norm
end

function PromoCodeService.GetAllCodesForOwner(): { PromoCodeEntry }
	local out: { PromoCodeEntry } = {}
	local seen: { [string]: boolean } = {}
	for code, entry in pairs(liveCodes) do
		seen[code] = true
		table.insert(out, entry)
	end
	for code, entry in pairs(BUILTIN_CODES) do
		if not seen[code] then
			table.insert(out, entry)
		end
	end
	table.sort(out, function(a, b)
		if (a.isBuiltIn == true) ~= (b.isBuiltIn == true) then
			return not (a.isBuiltIn == true)
		end
		return a.code < b.code
	end)
	return out
end

function PromoCodeService.Redeem(player: Player, rawCode: string)
	local nowClk = os.clock()
	if nowClk - (lastRedeemAt[player.UserId] or 0) < 0.85 then
		return
	end
	lastRedeemAt[player.UserId] = nowClk

	if #rawCode > 64 then
		Remotes.Get("NotifyClient"):FireClient(player, "Invalid promo code!", Color3.fromRGB(255, 96, 96))
		return
	end
	local norm = normalizeCode(rawCode)
	if #norm < 2 or #norm > 24 then
		Remotes.Get("NotifyClient"):FireClient(player, "Invalid promo code!", Color3.fromRGB(255, 96, 96))
		return
	end
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	if type(profile.redeemedCodes) ~= "table" then
		profile.redeemedCodes = {}
	end
	local redeemed = profile.redeemedCodes :: { [string]: number }
	if redeemed[norm] then
		Remotes.Get("NotifyClient"):FireClient(player, "You already redeemed code: " .. norm, Color3.fromRGB(255, 196, 62))
		return
	end

	local entry = liveCodes[norm] or BUILTIN_CODES[norm]
	if not entry then
		Remotes.Get("NotifyClient"):FireClient(player, "Promo code not found: " .. norm, Color3.fromRGB(255, 96, 96))
		return
	end
	if entry.expiresAt > 0 and os.time() > entry.expiresAt then
		Remotes.Get("NotifyClient"):FireClient(player, "Promo code has expired: " .. norm, Color3.fromRGB(255, 132, 92))
		return
	end

	-- Mark redeemed atomically BEFORE granting rewards (rollback only on grant failure)
	redeemed[norm] = os.time()
	local ok, summary = grantCodeReward(player, profile, entry)
	if not ok then
		redeemed[norm] = nil
		Remotes.Get("NotifyClient"):FireClient(player, tostring(summary), Color3.fromRGB(255, 96, 96))
		return
	end

	PlotService.RefreshPlotBoardVisuals(player)
	DataService.SyncProfile(player, true)
	task.spawn(DataService.SaveProfile, player, false)
	Remotes.Get("NotifyClient"):FireClient(
		player,
		string.format("🎁 Code [%s] Redeemed! Received: %s!", norm, summary),
		Color3.fromRGB(84, 245, 148)
	)
end

function PromoCodeService.Init()
	task.spawn(loadLiveCodesFromStore)

	task.spawn(function()
		pcall(function()
			MessagingService:SubscribeAsync(SYNC_TOPIC, function(msg)
				local data = msg and msg.Data
				if type(data) ~= "table" or (game.JobId ~= "" and data.originJobId == game.JobId) then
					return
				end
				if type(data.codes) == "table" then
					table.clear(liveCodes)
					for k, entry in pairs(data.codes) do
						if type(k) == "string" and type(entry) == "table" then
							liveCodes[k] = entry
						end
					end
				end
			end)
		end)
	end)

	Remotes.Get("RedeemCode").OnServerEvent:Connect(function(player, rawCode)
		if typeof(rawCode) ~= "string" then
			return
		end
		PromoCodeService.Redeem(player, rawCode)
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastRedeemAt[player.UserId] = nil
	end)
end

return PromoCodeService
