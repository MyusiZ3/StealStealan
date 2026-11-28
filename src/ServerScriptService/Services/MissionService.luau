--!strict
-- MissionService.luau
-- Server-authoritative Daily & Milestone Ranger Missions with UTC 24h reset & automatic progress tracking

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local MissionConfig = require(ReplicatedStorage.Config.MissionConfig)
local MonetizationConfig = require(ReplicatedStorage.Config.MonetizationConfig)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local DataService = require(script.Parent.DataService)
local PassManager = require(script.Parent.PassManager)
local PlotService = require(script.Parent.PlotService)

local MissionService = {}

type MissionState = {
	dayKey: number,
	progress: { [string]: number },
	claimed: { [string]: boolean },
}

local function ensureMissionState(profile: Types.PlayerProfileSchema): MissionState
	local curDay = MissionConfig.GetCurrentDayKey()
	if type(profile.missions) ~= "table" then
		profile.missions = {
			dayKey = curDay,
			progress = {},
			claimed = {},
		}
	end
	local st = profile.missions :: MissionState
	if type(st.progress) ~= "table" then
		st.progress = {}
	end
	if type(st.claimed) ~= "table" then
		st.claimed = {}
	end
	-- Automatic UTC 24h Daily reset (preserves Milestone progress & claims forever!)
	if (tonumber(st.dayKey) or 0) ~= curDay then
		st.dayKey = curDay
		for _, def in ipairs(MissionConfig.ALL) do
			if def.kind == "Daily" then
				st.progress[def.id] = nil
				st.claimed[def.id] = nil
			end
		end
	end
	return st
end

function MissionService.EnsureState(player: Player)
	local profile = DataService.GetProfile(player)
	if profile then
		ensureMissionState(profile)
	end
end

function MissionService.RecordProgress(player: Player, statKey: "rescue" | "treadmill" | "hatch" | "fuse", delta: number, suppressSync: boolean?)
	local inc = math.floor(tonumber(delta) or 0)
	if inc <= 0 then
		return
	end
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local st = ensureMissionState(profile)
	local anyChanged = false
	local newlyCompleted: { MissionConfig.MissionDef } = {}

	for _, def in ipairs(MissionConfig.ALL) do
		if def.statKey == statKey and not st.claimed[def.id] then
			local prev = math.floor(tonumber(st.progress[def.id]) or 0)
			if prev < def.goal then
				local nxt = math.min(def.goal, prev + inc)
				st.progress[def.id] = nxt
				anyChanged = true
				if prev < def.goal and nxt >= def.goal then
					table.insert(newlyCompleted, def)
				end
			end
		end
	end

	for _, doneDef in ipairs(newlyCompleted) do
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("📋 Quest Complete: %s! Open Quests to claim %s!", doneDef.title, doneDef.rewardLabel),
			Color3.fromRGB(255, 224, 78)
		)
	end

	if anyChanged and (not suppressSync or #newlyCompleted > 0) then
		DataService.SyncProfile(player)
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

local function deliverMissionCrates(player: Player, prodKey: string, count: number): number
	local def = (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[prodKey]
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

function MissionService.ClaimMission(player: Player, missionId: string)
	local def = MissionConfig.GetById(missionId)
	if not def then
		Remotes.Get("NotifyClient"):FireClient(player, "Unknown mission!", Color3.fromRGB(255, 96, 96))
		return
	end
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local st = ensureMissionState(profile)
	if st.claimed[def.id] then
		Remotes.Get("NotifyClient"):FireClient(player, "Mission already claimed!", Color3.fromRGB(255, 196, 62))
		return
	end
	local prog = math.floor(tonumber(st.progress[def.id]) or 0)
	if prog < def.goal then
		Remotes.Get("NotifyClient"):FireClient(player, string.format("Progress %d/%d — keep going!", prog, def.goal), Color3.fromRGB(255, 196, 62))
		return
	end

	st.claimed[def.id] = true
	local parts: { string } = {}

	if def.rewardType == "LuckyCage" then
		local cnt = deliverMissionCrates(player, "LuckyCage1x", def.rewardCount)
		table.insert(parts, string.format("%dx Lucky Cage", cnt))
	elseif def.rewardType == "UltraLuckyCage" then
		local cnt = deliverMissionCrates(player, "UltraLuckyCage1x", def.rewardCount)
		table.insert(parts, string.format("%dx Ultra Lucky Cage", cnt))
	elseif def.rewardType == "MythicCage" then
		local cnt = deliverMissionCrates(player, "MythicCage1x", def.rewardCount)
		table.insert(parts, string.format("%dx Mythic Sovereign Cage", cnt))
	elseif def.rewardType == "CashPotion15m" then
		PassManager.GrantPersonalBoost(player, "Cash2x", 900 * def.rewardCount)
		table.insert(parts, "2x Cash Potion (15m)")
	elseif def.rewardType == "SpeedPotion15m" then
		PassManager.GrantPersonalBoost(player, "Speed2x", 900 * def.rewardCount)
		table.insert(parts, "2x Speed Potion (15m)")
	elseif def.rewardType == "RainbowPotion15m" then
		PassManager.GrantPersonalBoost(player, "RainbowMut", 900 * def.rewardCount)
		table.insert(parts, "3x Rainbow Mutation Potion (15m)")
	end

	if def.bonusBaseCoins and def.bonusBaseCoins > 0 then
		local coinsGain = MonetizationConfig.ComputeCashPackAmount(def.bonusBaseCoins, profile.rebirths, profile.penUpgradeLevel)
		profile.coins += coinsGain
		table.insert(parts, "+$" .. FormatUtil.Number(coinsGain))
	end
	if def.bonusBaseSpeed and def.bonusBaseSpeed > 0 then
		local rebMult = 1 + math.max(0, profile.rebirths) * 1.25
		local spdGain = math.floor(def.bonusBaseSpeed * rebMult)
		profile.speedStat += spdGain
		table.insert(parts, "+" .. FormatUtil.Number(spdGain) .. " Speed")
	end

	PlotService.RefreshPlotBoardVisuals(player)
	DataService.SyncProfile(player, true)
	task.spawn(DataService.SaveProfile, player, false)
	Remotes.Get("NotifyClient"):FireClient(
		player,
		string.format("🎉 Claimed [%s]: %s!", def.title, table.concat(parts, " + ")),
		Color3.fromRGB(84, 245, 148)
	)
end

function MissionService.Init()
	local lastClaimAt: { [number]: number } = {}
	Remotes.Get("ClaimMission").OnServerEvent:Connect(function(player, missionId)
		if typeof(missionId) ~= "string" then
			return
		end
		local nowClk = os.clock()
		if nowClk - (lastClaimAt[player.UserId] or 0) < 0.35 then
			return
		end
		lastClaimAt[player.UserId] = nowClk
		MissionService.ClaimMission(player, missionId)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastClaimAt[player.UserId] = nil
	end)
end

return MissionService
