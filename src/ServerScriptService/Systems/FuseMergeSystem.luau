--!strict
-- FuseMergeSystem.luau
-- 3-in-1 Mutation Evolution Merge (Normal -> Albino -> Golden -> Diamond -> Neon -> Rainbow -> Celestial)
-- & Cross-Fuse Machine (3 random animals -> bonus chance for higher mutation/size)

local Types = require(game.ReplicatedStorage.Shared.Types)
local GameConfig = require(game.ReplicatedStorage.Config.GameConfig)
local AnimalConfig = require(game.ReplicatedStorage.Config.AnimalConfig)
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)

local DataService = require(script.Parent.Parent.Services.DataService)
local PlotService = require(script.Parent.Parent.Services.PlotService)
local MissionService = require(script.Parent.Parent.Services.MissionService)
local AdminService = require(script.Parent.Parent.Services.AdminService)

local FuseMergeSystem = {}
local Players = game:GetService("Players")
local nextMerge: { [Player]: number } = {}

local function removeAnimalFromPenAndInventory(profile: Types.PlayerProfileSchema, uid: string)
	profile.inventoryAnimals[uid] = nil
	for i, rUid in ipairs(profile.roamingAnimalUids) do
		if rUid == uid then
			table.remove(profile.roamingAnimalUids, i)
			break
		end
	end
end

local function rollForecastMutation(chances: { { mutation: string, chance: number } }): Types.AnimalMutation
	local total = 0
	for _, entry in ipairs(chances) do
		total += math.max(0, entry.chance)
	end
	if total <= 0 then
		return "None"
	end
	local roll = math.random() * total
	local acc = 0
	for _, entry in ipairs(chances) do
		acc += math.max(0, entry.chance)
		if roll <= acc then
			return entry.mutation :: Types.AnimalMutation
		end
	end
	return "None"
end

local function handleUnifiedMerge(player: Player, uidList: any, requestId: any)
	local token = if type(requestId) == "string" and #requestId <= 40 then requestId else nil
	local function reply(success: boolean, rarity: string?, biomeId: string?)
		if token then
			Remotes.Get("PlayWorldVFX"):FireClient(player, {
				kind = "FusionNexusResult", requestId = token, success = success, rarity = rarity, biomeId = biomeId,
			})
		end
	end
	local function reject(message: string)
		reply(false)
		Remotes.Get("NotifyClient"):FireClient(player, message, Color3.fromRGB(255, 196, 62))
	end
	if type(uidList) ~= "table" or #uidList ~= 3 then
		reject("Select 3 of the same pets to Merge!")
		return
	end
	if os.clock() < (nextMerge[player] or 0) then
		reject("The fusion reactor is cooling down.")
		return
	end
	local profile = DataService.GetProfile(player)
	if not profile then
		reject("Your Backpack is still loading.")
		return
	end

	local cleanUids: { string } = {}
	local seen: { [string]: boolean } = {}
	for index = 1, 3 do
		local uid = uidList[index]
		if typeof(uid) ~= "string" or uid == "" or seen[uid] then
			reject("Select three different pets from your Backpack.")
			return
		end
		seen[uid] = true
		table.insert(cleanUids, uid)
	end

	-- Reject any pet currently roaming inside the Open Pen (must be unequipped in Backpack first)
	local roamingSet: { [string]: boolean } = {}
	for _, rUid in ipairs(profile.roamingAnimalUids) do
		roamingSet[rUid] = true
	end
	for _, uid in ipairs(cleanUids) do
		if roamingSet[uid] then
			reject("Cannot merge pets inside your Pen! Unequip them first.")
			return
		end
	end

	-- Acquire per-player + per-UID transaction lock (blocks race-condition / duplicate UID spam)
	if not DataService.AcquireTransactionLock(player.UserId, cleanUids) then
		reject("Merge busy, try again")
		return
	end

	local animals: { Types.AnimalInstance } = {}
	local forecastInputs: { { sizeRatio: number, mutation: string, weightKg: number? } } = {}
	local candidateSpecs: { Types.AnimalSpeciesDefinition } = {}

	for _, uid in ipairs(cleanUids) do
		local a = profile.inventoryAnimals[uid]
		if not a or DataService.IsUidConsumed(profile, uid) then
			DataService.ReleaseTransactionLock(player.UserId, cleanUids)
			reject("One of the selected pets is no longer in your Backpack!")
			return
		end
		if a.locked then
			DataService.ReleaseTransactionLock(player.UserId, cleanUids)
			reject("Cannot merge locked pets! Unlock them first.")
			return
		end
		table.insert(animals, a)
		table.insert(forecastInputs, { sizeRatio = a.sizeRatio, mutation = a.mutation, weightKg = a.weightKg })
		local spec = AnimalConfig.GetById(a.speciesId) or AnimalConfig.ALL[1]
		table.insert(candidateSpecs, spec)
	end

	local firstSpecies = animals[1].speciesId
	for i = 2, #animals do
		if animals[i].speciesId ~= firstSpecies then
			DataService.ReleaseTransactionLock(player.UserId, cleanUids)
			reject("Merge requires 3 of the same pet species!")
			return
		end
	end

	-- Pick species weighted slightly toward higher rarity inputs (or identical if all match)
	local totalRank = 0
	for _, sp in ipairs(candidateSpecs) do
		totalRank += GameConfig.GetRarityTier(sp.rarity)
	end
	local spRoll = math.random() * math.max(1, totalRank)
	local spAcc = 0
	local chosenSpec = candidateSpecs[1]
	for _, sp in ipairs(candidateSpecs) do
		spAcc += GameConfig.GetRarityTier(sp.rarity)
		if spRoll <= spAcc then
			chosenSpec = sp
			break
		end
	end

	local boostedSize, crateScale, chances, fMeta = GameConfig.ComputeMergeForecast(forecastInputs, chosenSpec.baseWeightKg, chosenSpec.rarity, AdminService.GetMaxFuseSize())
	local rolledMut = rollForecastMutation(chances)

	-- Reserve the output before consuming any pet. The crate cap can reject a grant.
	local crateUid: string? = nil
	local txOk, txErr = pcall(function()
		crateUid = PlotService.AddCrateToInventory(player, chosenSpec.biomeId, chosenSpec.rarity, chosenSpec.id, crateScale, {
			customSizeRatio = boostedSize,
			customMutation = rolledMut,
			originSource = "Merge",
			parentUids = cleanUids,
			deferSync = true,
		})
		if not crateUid then return end
		for _, uid in ipairs(cleanUids) do
			removeAnimalFromPenAndInventory(profile, uid)
			DataService.MarkUidConsumed(profile, uid)
		end
	end)
	if crateUid then
		nextMerge[player] = os.clock() + 4
	end
	DataService.ReleaseTransactionLock(player.UserId, cleanUids)
	if not txOk then
		warn("[FuseMergeSystem] Transaction error:", txErr)
		reject("Fusion could not complete.")
		return
	end
	if not crateUid then
		reject("Free a slot in your Crate Backpack first.")
		return
	end
	for _, uid in ipairs(cleanUids) do
		DataService.ForceDismountIfMatches(player, uid)
	end
	reply(true, chosenSpec.rarity, chosenSpec.biomeId)
	PlotService.RefreshPlotBoardVisuals(player)
	PlotService.BroadcastAllPlotsSync()
	MissionService.RecordProgress(player, "fuse", 1, true)
	DataService.SyncProfile(player)
	task.spawn(DataService.SaveProfile, player)

	if crateUid then
		-- Do not auto-hold the merged crate (large crates obstruct the merge animation; player equips manually from Backpack)
		local curHeldType = tostring(player:GetAttribute("HeldItemType") or "")
		local curHeldId = tostring(player:GetAttribute("HeldItemId") or "")
		if curHeldType == "Pet" and curHeldId ~= "" then
			for _, uid in ipairs(cleanUids) do
				if uid == curHeldId then
					player:SetAttribute("HeldItemType", "")
					player:SetAttribute("HeldItemId", "")
					player:SetAttribute("HeldItemSpecies", "")
					player:SetAttribute("HeldItemMutation", "")
					break
				end
			end
		end
		Remotes.Get("CrateDelivered"):FireClient(player, 1, crateUid, true)
		if not token then
			Remotes.Get("PlayWorldVFX"):FireAllClients({
				kind = "MergeBurst", userId = player.UserId, rarity = chosenSpec.rarity, scale = crateScale,
			})
		end

		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("MERGE CRATE SAVED TO BACKPACK! [%s] (+%d%% Size) Equip from Backpack to place in Pen.", chosenSpec.rarity, fMeta.sizeGainPct),
			GameConfig.RARITY_COLORS[chosenSpec.rarity] or Color3.fromRGB(255, 214, 72)
		)
	end
end

function FuseMergeSystem.Init()
	Players.PlayerRemoving:Connect(function(player) nextMerge[player] = nil end)
	Remotes.Get("RequestMergeAnimals").OnServerEvent:Connect(handleUnifiedMerge)
	Remotes.Get("RequestCrossFuse").OnServerEvent:Connect(handleUnifiedMerge)
end

return FuseMergeSystem
