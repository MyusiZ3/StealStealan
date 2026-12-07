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
	| "CustomPet"
	| "CustomCrate"
	| "LuckyCage"
	| "UltraLuckyCage"
	| "MythicCage"
	| "CashPotion15m"
	| "SpeedPotion15m"
	| "RainbowPotion15m"
	| "GamePass"

export type PromoCustomMeta = {
	flatCash: boolean?,
	speciesId: string?,
	mutation: string?,
	sizeRatio: number?,
	biomeId: string?,
	rarity: string?,
	boostMinutes: number?,
}

export type PromoCodeEntry = {
	code: string,
	rewardType: PromoRewardType,
	amount: number,
	passKey: string?,
	customMeta: PromoCustomMeta?,
	expiresAt: number, -- 0 = never expires
	maxUses: number?, -- 0/nil = unlimited redemptions
	redeemCount: number?, -- global cross-server redeem count
	enabled: boolean?, -- false = paused by owner
	description: string,
	createdBy: string,
	createdAt: number,
	isBuiltIn: boolean?,
}

local STORE_NAME = "PromoCodes_v1"
local STORE_KEY = "GlobalCodesMap"
local STATS_KEY = "GlobalCodeStats"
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
local codeRedeemCounts: { [string]: number } = {}
local lastRedeemAt: { [number]: number } = {}
local onCodesChangedHook: (() -> ())? = nil

function PromoCodeService.SetOnCodesChangedHook(cb: () -> ())
	onCodesChangedHook = cb
end

local VALID_REWARD_TYPES: { [string]: boolean } = {
	Cash = true,
	Speed = true,
	CustomPet = true,
	CustomCrate = true,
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
						customMeta = if type(entry.customMeta) == "table" then entry.customMeta else nil,
						expiresAt = math.max(0, tonumber(entry.expiresAt) or 0),
						maxUses = math.max(0, math.floor(tonumber(entry.maxUses) or 0)),
						enabled = (entry.enabled ~= false),
						description = tostring(entry.description or ""),
						createdBy = tostring(entry.createdBy or "Owner"),
						createdAt = tonumber(entry.createdAt) or 0,
						isBuiltIn = false,
					}
				end
			end
		end
	end
	local okStats, statsData = pcall(function()
		return (codeStore :: DataStore):GetAsync(STATS_KEY)
	end)
	if okStats and type(statsData) == "table" then
		for k, cnt in pairs(statsData) do
			if type(k) == "string" and type(cnt) == "number" then
				local norm = normalizeCode(k)
				if norm ~= "" then
					codeRedeemCounts[norm] = math.max(codeRedeemCounts[norm] or 0, math.floor(cnt))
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
					kind = "codes",
					codes = liveCodes,
				})
			end)
		end)
	end
end

local function recordCodeRedemption(norm: string, maxUses: number): (boolean, number)
	-- Enforce cap atomically cross-server when DataStore is available and maxUses > 0
	if codeStore and maxUses > 0 then
		local cappedOut = false
		local newCount = (codeRedeemCounts[norm] or 0) + 1
		local ok = pcall(function()
			(codeStore :: DataStore):UpdateAsync(STATS_KEY, function(oldData: any)
				local tbl = if type(oldData) == "table" then table.clone(oldData) else {}
				local cur = math.max(0, math.floor(tonumber(tbl[norm]) or 0))
				if cur >= maxUses then
					cappedOut = true
					newCount = cur
					return nil
				end
				cur += 1
				newCount = cur
				tbl[norm] = cur
				return tbl
			end)
		end)
		if ok then
			codeRedeemCounts[norm] = newCount
			if cappedOut then
				return false, newCount
			end
		else
			if (codeRedeemCounts[norm] or 0) >= maxUses then
				return false, codeRedeemCounts[norm] or maxUses
			end
			codeRedeemCounts[norm] = (codeRedeemCounts[norm] or 0) + 1
			newCount = codeRedeemCounts[norm]
		end
	else
		local nextLocal = (codeRedeemCounts[norm] or 0) + 1
		if maxUses > 0 and nextLocal > maxUses then
			return false, codeRedeemCounts[norm] or maxUses
		end
		codeRedeemCounts[norm] = nextLocal
		if codeStore then
			task.spawn(function()
				local latestCount = nextLocal
				local ok = pcall(function()
					(codeStore :: DataStore):UpdateAsync(STATS_KEY, function(oldData: any)
						local tbl = if type(oldData) == "table" then table.clone(oldData) else {}
						local cur = math.max(0, math.floor(tonumber(tbl[norm]) or 0)) + 1
						latestCount = cur
						tbl[norm] = cur
						return tbl
					end)
				end)
				if ok then
					codeRedeemCounts[norm] = math.max(codeRedeemCounts[norm] or 0, latestCount)
				end
			end)
		end
	end

	local finalCnt = codeRedeemCounts[norm] or 1
	task.spawn(function()
		pcall(function()
			MessagingService:PublishAsync(SYNC_TOPIC, {
				originJobId = game.JobId,
				kind = "stat",
				code = norm,
				count = finalCnt,
			})
		end)
	end)
	return true, finalCnt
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
	local maxCount = math.clamp(math.floor(count), 1, 25)
	for _ = 1, maxCount do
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
	local meta: PromoCustomMeta = if type(entry.customMeta) == "table" then entry.customMeta :: PromoCustomMeta else {}

	if rType == "Cash" then
		local clampedAmt = math.min(amt, 1e15)
		local gain = if meta.flatCash
			then clampedAmt
			else MonetizationConfig.ComputeCashPackAmount(clampedAmt, profile.rebirths, profile.penUpgradeLevel)
		profile.coins += gain
		return true, "+$" .. FormatUtil.Number(gain) .. " Cash"
	elseif rType == "Speed" then
		local gain = math.min(amt, 1e12)
		profile.speedStat += gain
		return true, "+" .. FormatUtil.Number(gain) .. " Speed"
	elseif rType == "CustomPet" then
		local spId = tostring(meta.speciesId or "RustyFox")
		local spec = AnimalConfig.GetById(spId) or AnimalConfig.ALL[1]
		local mut = tostring(meta.mutation or "None")
		local sz = math.clamp(tonumber(meta.sizeRatio) or 1.0, 0.5, 50.0)
		local cnt = math.clamp(amt, 1, 5)
		local minted = 0
		for _ = 1, cnt do
			local a = PlotService.GrantAnimalToPlayer(player, spec.id, sz, mut :: any, { originSource = "Admin" })
			if a then
				minted += 1
			end
		end
		if minted <= 0 then
			return false, "Could not grant custom pet reward!"
		end
		local mutPfx = if mut ~= "None" then (mut .. " ") else ""
		return true, string.format("%dx %s%s (%.1fx)", minted, mutPfx, spec.name, sz)
	elseif rType == "CustomCrate" then
		local biomeId = tostring(meta.biomeId or "PineWoods")
		local rarity = tostring(meta.rarity or "Legendary") :: Types.AnimalRarity
		local cnt = math.clamp(amt, 1, 25)
		local delivered = 0
		local lastUid: string? = nil
		for _ = 1, cnt do
			local spec = AnimalConfig.RollSpeciesForRarity(rarity, biomeId)
			local uid = PlotService.AddCrateToInventory(player, biomeId, rarity, spec.id, nil, {
				originSource = "Admin",
				bypassCap = true,
			})
			if uid then
				delivered += 1
				lastUid = uid
			end
		end
		if delivered <= 0 then
			return false, "Could not deliver custom crate reward!"
		end
		Remotes.Get("CrateDelivered"):FireClient(player, delivered, lastUid)
		return true, string.format("%dx %s %s Crate", delivered, rarity, biomeId)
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
		local mins = math.clamp(math.floor(tonumber(meta.boostMinutes) or (15 * math.clamp(amt, 1, 24))), 1, 480)
		PassManager.GrantPersonalBoost(player, "Cash2x", mins * 60)
		return true, string.format("2x Cash Potion (%dm)", mins)
	elseif rType == "SpeedPotion15m" then
		local mins = math.clamp(math.floor(tonumber(meta.boostMinutes) or (15 * math.clamp(amt, 1, 24))), 1, 480)
		PassManager.GrantPersonalBoost(player, "Speed2x", mins * 60)
		if entry.code == "RANGER100" then
			profile.speedStat += 500
			return true, string.format("2x Speed Potion (%dm) + 500 Speed", mins)
		end
		return true, string.format("2x Speed Potion (%dm)", mins)
	elseif rType == "RainbowPotion15m" then
		local mins = math.clamp(math.floor(tonumber(meta.boostMinutes) or (15 * math.clamp(amt, 1, 24))), 1, 480)
		PassManager.GrantPersonalBoost(player, "RainbowMut", mins * 60)
		return true, string.format("3x Rainbow Mutation Potion (%dm)", mins)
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
	createdBy: string,
	maxUses: number?,
	customMeta: PromoCustomMeta?,
	customDescription: string?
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
	if rewardType == "LuckyCage" or rewardType == "UltraLuckyCage" or rewardType == "MythicCage" or rewardType == "CustomCrate" then
		cleanAmt = math.clamp(cleanAmt, 1, 25)
	elseif rewardType == "CustomPet" then
		cleanAmt = math.clamp(cleanAmt, 1, 5)
	elseif rewardType == "CashPotion15m" or rewardType == "SpeedPotion15m" or rewardType == "RainbowPotion15m" then
		cleanAmt = math.clamp(cleanAmt, 1, 24)
	end
	local cleanPassKey: string? = nil
	if rewardType == "GamePass" then
		local pk = tostring(passKey or "VIP")
		if not (MonetizationConfig.GAME_PASSES :: any)[pk] then
			return false, "Invalid Game Pass key!"
		end
		cleanPassKey = pk
	end
	local cleanMeta: PromoCustomMeta? = nil
	if type(customMeta) == "table" then
		cleanMeta = {}
		local m = cleanMeta :: PromoCustomMeta
		if customMeta.flatCash == true then
			m.flatCash = true
		end
		if type(customMeta.speciesId) == "string" and AnimalConfig.GetById(customMeta.speciesId) then
			m.speciesId = customMeta.speciesId
		end
		if type(customMeta.mutation) == "string" and customMeta.mutation ~= "" then
			m.mutation = customMeta.mutation
		end
		if type(customMeta.sizeRatio) == "number" then
			m.sizeRatio = math.clamp(customMeta.sizeRatio, 0.5, 50.0)
		end
		if type(customMeta.biomeId) == "string" and customMeta.biomeId ~= "" then
			m.biomeId = customMeta.biomeId
		end
		if type(customMeta.rarity) == "string" and customMeta.rarity ~= "" then
			m.rarity = customMeta.rarity
		end
		if type(customMeta.boostMinutes) == "number" and customMeta.boostMinutes > 0 then
			m.boostMinutes = math.clamp(math.floor(customMeta.boostMinutes), 1, 480)
		end
	end
	local hrs = math.max(0, tonumber(durationHours) or 0)
	local expiresAt = if hrs > 0 then (os.time() + math.floor(hrs * 3600)) else 0
	local cleanMaxUses = math.clamp(math.floor(tonumber(maxUses) or 0), 0, 10000000)

	local trimmedCustomDesc = if type(customDescription) == "string"
		then string.sub(string.gsub(customDescription, "^%s*(.-)%s*$", "%1"), 1, 80)
		else ""

	local desc: string
	if trimmedCustomDesc ~= "" then
		desc = trimmedCustomDesc
	elseif rewardType == "Cash" then
		local modeTxt = if cleanMeta and cleanMeta.flatCash then "Exact Cash" else "Scaled Cash"
		desc = "$" .. FormatUtil.Number(cleanAmt) .. " " .. modeTxt
	elseif rewardType == "Speed" then
		desc = "+" .. FormatUtil.Number(cleanAmt) .. " Speed"
	elseif rewardType == "CustomPet" then
		local sp = AnimalConfig.GetById(tostring(cleanMeta and cleanMeta.speciesId or "RustyFox")) or AnimalConfig.ALL[1]
		local mut = tostring(cleanMeta and cleanMeta.mutation or "None")
		local sz = tonumber(cleanMeta and cleanMeta.sizeRatio) or 1.0
		local mPfx = if mut ~= "None" then (mut .. " ") else ""
		desc = string.format("%dx %s%s (%.1fx)", cleanAmt, mPfx, sp.name, sz)
	elseif rewardType == "CustomCrate" then
		local rar = tostring(cleanMeta and cleanMeta.rarity or "Legendary")
		local bio = tostring(cleanMeta and cleanMeta.biomeId or "PineWoods")
		desc = string.format("%dx %s %s Crate", cleanAmt, rar, bio)
	elseif rewardType == "CashPotion15m" or rewardType == "SpeedPotion15m" or rewardType == "RainbowPotion15m" then
		local mins = tonumber(cleanMeta and cleanMeta.boostMinutes) or (cleanAmt * 15)
		local bName = if rewardType == "CashPotion15m" then "2x Cash" elseif rewardType == "SpeedPotion15m" then "2x Speed" else "3x Rainbow"
		desc = string.format("%s Boost (%dm)", bName, mins)
	elseif rewardType == "GamePass" then
		desc = "FREE GamePass: " .. tostring(cleanPassKey)
	else
		desc = string.format("%dx %s", cleanAmt, rewardType)
	end

	local prev = liveCodes[norm]
	liveCodes[norm] = {
		code = norm,
		rewardType = rewardType :: PromoRewardType,
		amount = cleanAmt,
		passKey = cleanPassKey,
		customMeta = cleanMeta,
		expiresAt = expiresAt,
		maxUses = cleanMaxUses,
		enabled = true,
		description = desc,
		createdBy = createdBy,
		createdAt = if prev then prev.createdAt else os.time(),
		isBuiltIn = false,
	}
	saveLiveCodesToStore(true)
	local verb = if prev then "Saved" else "Created"
	return true, string.format("%s Live Code [%s] -> %s!", verb, norm, desc)
end

function PromoCodeService.ToggleLiveCode(rawCode: string): (boolean, string)
	if #rawCode > 64 then
		return false, "Invalid promo code!"
	end
	local norm = normalizeCode(rawCode)
	local entry = liveCodes[norm]
	if not entry then
		return false, "Only custom Live Codes can be paused/resumed!"
	end
	entry.enabled = not (entry.enabled ~= false)
	saveLiveCodesToStore(true)
	return true, string.format("[%s] is now %s!", norm, if entry.enabled then "ACTIVE" else "PAUSED")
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
		local copy = table.clone(entry)
		copy.redeemCount = codeRedeemCounts[code] or 0
		copy.maxUses = entry.maxUses or 0
		copy.enabled = (entry.enabled ~= false)
		table.insert(out, copy)
	end
	for code, entry in pairs(BUILTIN_CODES) do
		if not seen[code] then
			local copy = table.clone(entry)
			copy.redeemCount = codeRedeemCounts[code] or 0
			copy.maxUses = 0
			copy.enabled = true
			table.insert(out, copy)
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
	if entry.enabled == false then
		Remotes.Get("NotifyClient"):FireClient(player, "Promo code is currently paused: " .. norm, Color3.fromRGB(255, 168, 82))
		return
	end
	if entry.expiresAt > 0 and os.time() > entry.expiresAt then
		Remotes.Get("NotifyClient"):FireClient(player, "Promo code has expired: " .. norm, Color3.fromRGB(255, 132, 92))
		return
	end
	local maxUses = math.max(0, math.floor(tonumber(entry.maxUses) or 0))
	if maxUses > 0 and (codeRedeemCounts[norm] or 0) >= maxUses then
		Remotes.Get("NotifyClient"):FireClient(player, "Promo code reached its max redemptions: " .. norm, Color3.fromRGB(255, 132, 92))
		return
	end

	-- Claim slot & increment global redeem counter BEFORE granting reward
	local slotOk = recordCodeRedemption(norm, maxUses)
	if not slotOk then
		Remotes.Get("NotifyClient"):FireClient(player, "Promo code reached its max redemptions: " .. norm, Color3.fromRGB(255, 132, 92))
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

	if onCodesChangedHook then
		task.defer(onCodesChangedHook)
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
				if data.kind == "stat" and type(data.code) == "string" and type(data.count) == "number" then
					codeRedeemCounts[data.code] = math.max(codeRedeemCounts[data.code] or 0, math.floor(data.count))
					if onCodesChangedHook then
						task.defer(onCodesChangedHook)
					end
				elseif type(data.codes) == "table" then
					table.clear(liveCodes)
					for k, entry in pairs(data.codes) do
						if type(k) == "string" and type(entry) == "table" then
							liveCodes[k] = entry
						end
					end
					if onCodesChangedHook then
						task.defer(onCodesChangedHook)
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
