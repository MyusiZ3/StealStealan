--!strict
-- EconomyService.luau
-- Handles 10 Lasso Shop, 10 Trail Shop, 6 Vehicle Garage, Treadmill Upgrades, Sell/Lock Animal, Index Rewards, & Rebirth

local Players = game:GetService("Players")

local GameConfig = require(game.ReplicatedStorage.Config.GameConfig)
local LassoConfig = require(game.ReplicatedStorage.Config.LassoConfig)
local TrailConfig = require(game.ReplicatedStorage.Config.TrailConfig)
local VehicleConfig = require(game.ReplicatedStorage.Config.VehicleConfig)
local AnimalConfig = require(game.ReplicatedStorage.Config.AnimalConfig)
local FormatUtil = require(game.ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)

local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local AnalyticsTracker = require(script.Parent.AnalyticsTracker)

local EconomyService = {}

local rebirthLocks: { [number]: number } = {}
local lastEcoActionAt: { [number]: number } = {}

local function checkEcoRateLimit(player: Player, minInterval: number): boolean
	local uid = player.UserId
	local now = os.clock()
	if now - (lastEcoActionAt[uid] or 0) < minInterval then
		return false
	end
	lastEcoActionAt[uid] = now
	return true
end

local function findById(list: { any }, id: string): any?
	for _, item in ipairs(list) do
		if item.id == id then
			return item
		end
	end
	return nil
end

function EconomyService.GetRebirthRequirements(rebirths: number): (number, number)
	local reqSpeed = math.floor(GameConfig.ECONOMY.REBIRTH_BASE_SPEED * math.pow(2.1, rebirths))
	local reqCoins = math.floor(GameConfig.ECONOMY.REBIRTH_BASE_COINS * math.pow(GameConfig.ECONOMY.REBIRTH_GROWTH, rebirths))
	return reqSpeed, reqCoins
end

function EconomyService.Init()
	Remotes.Get("BuyLasso").OnServerEvent:Connect(function(player, lassoId)
		if not checkEcoRateLimit(player, 0.15) then return end
		if typeof(lassoId) ~= "string" then
			Remotes.Get("NotifyClient"):FireClient(player, "Invalid Lasso selection!", Color3.fromRGB(255, 86, 86))
			return
		end
		local def = findById(LassoConfig, lassoId)
		local profile = DataService.GetProfile(player)
		if not def or not profile then
			Remotes.Get("NotifyClient"):FireClient(player, "Shop unavailable right now — please try again!", Color3.fromRGB(255, 86, 86))
			return
		end
		if profile.ownedLassos[lassoId] then
			if profile.equippedLasso == lassoId then
				return
			end
			profile.equippedLasso = lassoId
			DataService.SyncProfile(player)
			Remotes.Get("NotifyClient"):FireClient(player, "Equipped " .. def.name .. "!", Color3.fromRGB(84, 245, 148))
			return
		end
		local curCoins = tonumber(profile.coins) or 0
		if curCoins ~= curCoins or curCoins < def.cost then
			local short = math.max(0, def.cost - (if curCoins == curCoins then curCoins else 0))
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Not enough Cash! Need $%s more for %s ($%s)", FormatUtil.Number(short), def.name, FormatUtil.Number(def.cost)),
				Color3.fromRGB(255, 86, 86)
			)
			return
		end
		profile.coins = math.max(0, curCoins - def.cost)
		profile.ownedLassos[lassoId] = true
		profile.equippedLasso = lassoId
		AnalyticsTracker.LogEconomy(player, false, "Coins", def.cost, profile.coins, "Shop", "Lasso_" .. lassoId)
		DataService.SyncProfile(player)
		Remotes.Get("NotifyClient"):FireClient(player, "Equipped " .. def.name .. "!", Color3.fromRGB(84, 245, 148))
	end)

	Remotes.Get("EquipLasso").OnServerEvent:Connect(function(player, lassoId)
		if not checkEcoRateLimit(player, 0.15) then return end
		if typeof(lassoId) ~= "string" then return end
		local def = findById(LassoConfig, lassoId)
		local profile = DataService.GetProfile(player)
		if not profile then
			Remotes.Get("NotifyClient"):FireClient(player, "Profile not loaded — please wait!", Color3.fromRGB(255, 86, 86))
			return
		end
		if not profile.ownedLassos[lassoId] then
			Remotes.Get("NotifyClient"):FireClient(player, "You don't own that Lasso yet — buy it first!", Color3.fromRGB(255, 86, 86))
			return
		end
		if profile.equippedLasso == lassoId then
			Remotes.Get("NotifyClient"):FireClient(player, "Already equipped " .. (def and def.name or lassoId) .. "!", Color3.fromRGB(255, 198, 62))
			return
		end
		profile.equippedLasso = lassoId
		DataService.SyncProfile(player)
		Remotes.Get("NotifyClient"):FireClient(player, "Equipped " .. (def and def.name or lassoId) .. "!", Color3.fromRGB(84, 245, 148))
	end)

	Remotes.Get("BuyTrail").OnServerEvent:Connect(function(player, trailId)
		if not checkEcoRateLimit(player, 0.15) then return end
		if typeof(trailId) ~= "string" then
			Remotes.Get("NotifyClient"):FireClient(player, "Invalid Trail selection!", Color3.fromRGB(255, 86, 86))
			return
		end
		local def = findById(TrailConfig, trailId)
		local profile = DataService.GetProfile(player)
		if not def or not profile then
			Remotes.Get("NotifyClient"):FireClient(player, "Shop unavailable right now — please try again!", Color3.fromRGB(255, 86, 86))
			return
		end
		if profile.ownedTrails[trailId] then
			if profile.equippedTrail == trailId then
				return
			end
			profile.equippedTrail = trailId
			DataService.SyncProfile(player)
			PlotService.RefreshPlotBoardVisuals(player)
			Remotes.Get("NotifyClient"):FireClient(player, "Equipped " .. def.name .. "!", Color3.fromRGB(0, 224, 255))
			return
		end
		local curCoins = tonumber(profile.coins) or 0
		if curCoins ~= curCoins or curCoins < def.cost then
			local short = math.max(0, def.cost - (if curCoins == curCoins then curCoins else 0))
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Not enough Cash! Need $%s more for %s ($%s)", FormatUtil.Number(short), def.name, FormatUtil.Number(def.cost)),
				Color3.fromRGB(255, 86, 86)
			)
			return
		end
		profile.coins = math.max(0, curCoins - def.cost)
		profile.ownedTrails[trailId] = true
		profile.equippedTrail = trailId
		AnalyticsTracker.LogEconomy(player, false, "Coins", def.cost, profile.coins, "Shop", "Trail_" .. trailId)
		DataService.SyncProfile(player)
		PlotService.RefreshPlotBoardVisuals(player)
		local msg = if def.cashBonus > 0
			then string.format("Purchased & Equipped %s (%sx Speed, +%d%% Cash)!", def.name, FormatUtil.Multiplier(def.speedMultiplier), math.round(def.cashBonus * 100))
			else string.format("Purchased & Equipped %s (%sx Speed)!", def.name, FormatUtil.Multiplier(def.speedMultiplier))
		Remotes.Get("NotifyClient"):FireClient(player, msg, Color3.fromRGB(0, 224, 255))
	end)

	Remotes.Get("EquipTrail").OnServerEvent:Connect(function(player, trailId)
		if not checkEcoRateLimit(player, 0.15) then return end
		if typeof(trailId) ~= "string" then return end
		local profile = DataService.GetProfile(player)
		if not profile then
			Remotes.Get("NotifyClient"):FireClient(player, "Profile not loaded — please wait!", Color3.fromRGB(255, 86, 86))
			return
		end
		if trailId == "" then
			profile.equippedTrail = ""
			DataService.SyncProfile(player)
			PlotService.RefreshPlotBoardVisuals(player)
			Remotes.Get("NotifyClient"):FireClient(player, "Unequipped Trail.", Color3.fromRGB(200, 212, 230))
		elseif profile.ownedTrails[trailId] then
			local def = findById(TrailConfig, trailId)
			profile.equippedTrail = trailId
			DataService.SyncProfile(player)
			PlotService.RefreshPlotBoardVisuals(player)
			Remotes.Get("NotifyClient"):FireClient(player, "Equipped " .. (def and def.name or trailId) .. "!", Color3.fromRGB(0, 224, 255))
		else
			Remotes.Get("NotifyClient"):FireClient(player, "You don't own that Trail yet — buy it first!", Color3.fromRGB(255, 86, 86))
		end
	end)

	Remotes.Get("BuyVehicle").OnServerEvent:Connect(function(player, vehicleId)
		if not checkEcoRateLimit(player, 0.15) then return end
		if typeof(vehicleId) ~= "string" then
			Remotes.Get("NotifyClient"):FireClient(player, "Invalid Vehicle selection!", Color3.fromRGB(255, 86, 86))
			return
		end
		local def = findById(VehicleConfig, vehicleId)
		local profile = DataService.GetProfile(player)
		if not def or not profile then
			Remotes.Get("NotifyClient"):FireClient(player, "Garage unavailable right now — please try again!", Color3.fromRGB(255, 86, 86))
			return
		end
		if type(profile.ownedVehicles) ~= "table" then
			profile.ownedVehicles = { StarterATV = true }
		end
		if profile.ownedVehicles[vehicleId] then
			if profile.equippedVehicle == vehicleId then
				return
			end
			profile.equippedVehicle = vehicleId
			DataService.SyncProfile(player)
			PlotService.RefreshPlotBoardVisuals(player)
			Remotes.Get("NotifyClient"):FireClient(player, "Equipped " .. def.name .. "!", Color3.fromRGB(84, 245, 148))
			return
		end
		local curCoins = tonumber(profile.coins) or 0
		if curCoins ~= curCoins or curCoins < def.cost then
			local short = math.max(0, def.cost - (if curCoins == curCoins then curCoins else 0))
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Not enough Cash! Need $%s more for %s ($%s)", FormatUtil.Number(short), def.name, FormatUtil.Number(def.cost)),
				Color3.fromRGB(255, 86, 86)
			)
			return
		end
		profile.coins = math.max(0, curCoins - def.cost)
		profile.ownedVehicles[vehicleId] = true
		profile.equippedVehicle = vehicleId
		AnalyticsTracker.LogEconomy(player, false, "Coins", def.cost, profile.coins, "Shop", "Vehicle_" .. vehicleId)
		DataService.SyncProfile(player)
		PlotService.RefreshPlotBoardVisuals(player)
		task.spawn(DataService.SaveProfile, player)
		Remotes.Get("NotifyClient"):FireClient(player, "Unlocked " .. def.name .. "!", Color3.fromRGB(84, 245, 148))
	end)

	Remotes.Get("EquipVehicle").OnServerEvent:Connect(function(player, vehicleId)
		if not checkEcoRateLimit(player, 0.15) then return end
		if typeof(vehicleId) ~= "string" then return end
		local def = findById(VehicleConfig, vehicleId)
		local profile = DataService.GetProfile(player)
		if not def or not profile then
			Remotes.Get("NotifyClient"):FireClient(player, "Profile not loaded — please wait!", Color3.fromRGB(255, 86, 86))
			return
		end
		if type(profile.ownedVehicles) ~= "table" or not profile.ownedVehicles[vehicleId] then
			Remotes.Get("NotifyClient"):FireClient(player, "You don't own that Vehicle yet — buy it first!", Color3.fromRGB(255, 86, 86))
			return
		end
		if profile.equippedVehicle == vehicleId then
			Remotes.Get("NotifyClient"):FireClient(player, "Already equipped " .. def.name .. "!", Color3.fromRGB(255, 198, 62))
			return
		end
		profile.equippedVehicle = vehicleId
		DataService.SyncProfile(player)
		PlotService.RefreshPlotBoardVisuals(player)
		Remotes.Get("NotifyClient"):FireClient(player, "Equipped " .. def.name .. "!", Color3.fromRGB(84, 245, 148))
	end)

	Remotes.Get("UpgradeTreadmill").OnServerEvent:Connect(function(player)
		if not checkEcoRateLimit(player, 0.25) then return end
		PlotService.UpgradeTreadmill(player)
	end)

	Remotes.Get("ToggleLockAnimal").OnServerEvent:Connect(function(player, animalUid)
		if not checkEcoRateLimit(player, 0.15) then return end
		if typeof(animalUid) ~= "string" then return end
		local profile = DataService.GetProfile(player)
		if not profile then return end
		local animal = profile.inventoryAnimals[animalUid]
		if animal then
			animal.locked = not animal.locked
			DataService.SyncProfile(player)
			local spec = AnimalConfig.GetById(animal.speciesId)
			local nameStr = if spec then spec.name else "Pet"
			if animal.locked then
				Remotes.Get("NotifyClient"):FireClient(player, string.format("🔒 Locked %s! Protected from selling.", nameStr), Color3.fromRGB(255, 120, 120))
			else
				Remotes.Get("NotifyClient"):FireClient(player, string.format("🔓 Unlocked %s! Can now be sold or fused.", nameStr), Color3.fromRGB(120, 245, 160))
			end
		end
	end)

	Remotes.Get("SellAnimal").OnServerEvent:Connect(function(player, animalUid)
		if not checkEcoRateLimit(player, 0.15) then return end
		if typeof(animalUid) ~= "string" or animalUid == "" then return end
		local profile = DataService.GetProfile(player)
		if not profile then return end
		if DataService.IsUidConsumed(profile, animalUid) then
			profile.inventoryAnimals[animalUid] = nil
			return
		end
		if not DataService.AcquireTransactionLock(player.UserId, { animalUid }) then
			Remotes.Get("NotifyClient"):FireClient(player, "Transaction busy — try again in a moment!", Color3.fromRGB(255, 198, 62))
			return
		end
		local animal = profile.inventoryAnimals[animalUid]
		if not animal then
			DataService.ReleaseTransactionLock(player.UserId, { animalUid })
			Remotes.Get("NotifyClient"):FireClient(player, "Pet is no longer in your Backpack!", Color3.fromRGB(255, 86, 86))
			return
		end
		if animal.locked then
			DataService.ReleaseTransactionLock(player.UserId, { animalUid })
			Remotes.Get("NotifyClient"):FireClient(player, "Animal is locked! Unlock it before selling.", Color3.fromRGB(255, 196, 62))
			return
		end
		local sellValue = math.floor(AnimalConfig.ComputeIncomePerSec(animal) * 35)
		-- Consume pet, dismount if ridden, & record tombstone FIRST before granting coins
		DataService.ForceDismountIfMatches(player, animalUid)
		profile.inventoryAnimals[animalUid] = nil
		for i = #profile.roamingAnimalUids, 1, -1 do
			if profile.roamingAnimalUids[i] == animalUid then
				table.remove(profile.roamingAnimalUids, i)
			end
		end
		DataService.MarkUidConsumed(profile, animalUid)
		profile.coins += sellValue
		DataService.ReleaseTransactionLock(player.UserId, { animalUid })

		PlotService.RefreshPlotBoardVisuals(player)
		PlotService.BroadcastAllPlotsSync()
		DataService.SyncProfile(player)
		task.spawn(DataService.SaveProfile, player)
		Remotes.Get("NotifyClient"):FireClient(player, "Sold animal for $" .. FormatUtil.Number(sellValue), Color3.fromRGB(84, 245, 148))
	end)

	local function checkZoneIndexCompletions(player: Player, profile: Types.PlayerProfileSchema)
		for _, biomeId in ipairs({ "PineWoods", "MangroveSwamp", "SavannaCamp", "AlpinePeaks", "VolcanicJungle" }) do
			if not profile.zoneIndexBonusesClaimed[biomeId] then
				local pool = AnimalConfig.GetByBiome(biomeId)
				local allFound = #pool > 0
				for _, s in ipairs(pool) do
					if not profile.discoveredIndex[s.id] then
						allFound = false
						break
					end
				end
				if allFound then
					profile.zoneIndexBonusesClaimed[biomeId] = true
					if biomeId == "SavannaCamp" then
						profile.penCapacity = math.min(PlotService.GetMaxPenCapacity(player, profile), profile.penCapacity + 1)
					end
					Remotes.Get("NotifyClient"):FireClient(player, "ZONE INDEX 100% COMPLETE: " .. biomeId .. " Permanent Bonus Unlocked!", Color3.fromRGB(255, 112, 245))
				end
			end
		end
	end

	Remotes.Get("ClaimIndexReward").OnServerEvent:Connect(function(player, speciesId)
		if not checkEcoRateLimit(player, 0.20) then return end
		if typeof(speciesId) ~= "string" then return end
		local profile = DataService.GetProfile(player)
		local spec = AnimalConfig.GetById(speciesId)
		if not profile or not spec then
			Remotes.Get("NotifyClient"):FireClient(player, "Index unavailable right now — try again!", Color3.fromRGB(255, 86, 86))
			return
		end
		local entry = profile.discoveredIndex[speciesId]
		if not entry then
			Remotes.Get("NotifyClient"):FireClient(player, "Not discovered yet! Rescue " .. spec.name .. " first.", Color3.fromRGB(255, 112, 92))
			return
		end
		if entry.rewardClaimed then
			Remotes.Get("NotifyClient"):FireClient(player, "Index reward for " .. spec.name .. " already claimed!", Color3.fromRGB(255, 198, 62))
			return
		end
		entry.rewardClaimed = true
		local rewardCoins, rewardSpeed = AnimalConfig.ComputeIndexRewards(spec)
		profile.coins += rewardCoins
		profile.speedStat += rewardSpeed
		checkZoneIndexCompletions(player, profile)
		DataService.SyncProfile(player)
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("Index Claimed (#%02d %s): +$%s & +%s Speed!", spec.indexNumber, spec.name, FormatUtil.Number(rewardCoins), FormatUtil.Number(rewardSpeed)),
			Color3.fromRGB(255, 214, 72)
		)
	end)

	Remotes.Get("ClaimAllIndexRewards").OnServerEvent:Connect(function(player)
		if not checkEcoRateLimit(player, 0.45) then return end
		local profile = DataService.GetProfile(player)
		if not profile then return end
		local totalCoins = 0
		local totalSpeed = 0
		local claimed = 0
		for speciesId, entry in pairs(profile.discoveredIndex) do
			if not entry.rewardClaimed then
				local spec = AnimalConfig.GetById(speciesId)
				if spec then
					entry.rewardClaimed = true
					local rc, rs = AnimalConfig.ComputeIndexRewards(spec)
					totalCoins += rc
					totalSpeed += rs
					claimed += 1
				end
			end
		end
		checkZoneIndexCompletions(player, profile)
		if claimed > 0 then
			profile.coins += totalCoins
			profile.speedStat += totalSpeed
			DataService.SyncProfile(player)
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Claimed %d Index Rewards (+$%s & +%s Speed)!", claimed, FormatUtil.Number(totalCoins), FormatUtil.Number(totalSpeed)),
				Color3.fromRGB(255, 214, 72)
			)
		else
			Remotes.Get("NotifyClient"):FireClient(player, "No unclaimed Index rewards! Discover new pets first.", Color3.fromRGB(255, 198, 62))
		end
	end)

	Remotes.Get("RequestRebirth").OnServerEvent:Connect(function(player)
		local now = os.clock()
		if (rebirthLocks[player.UserId] or 0) > now then
			return
		end
		rebirthLocks[player.UserId] = now + 1.0

		local profile = DataService.GetProfile(player)
		if not profile then
			rebirthLocks[player.UserId] = nil
			return
		end
		local reqSpeed, reqCoins = EconomyService.GetRebirthRequirements(profile.rebirths)
		local curSpd = tonumber(profile.speedStat) or 0
		local curCoins = tonumber(profile.coins) or 0
		if curSpd ~= curSpd or curCoins ~= curCoins then
			rebirthLocks[player.UserId] = nil
			return
		end
		if curSpd < reqSpeed and curCoins < reqCoins then
			rebirthLocks[player.UserId] = nil
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Rebirth Failed! Need +%s Speed & +$%s Cash!", FormatUtil.Number(reqSpeed - profile.speedStat), FormatUtil.Number(reqCoins - profile.coins)),
				Color3.fromRGB(255, 86, 86)
			)
			return
		elseif profile.speedStat < reqSpeed then
			rebirthLocks[player.UserId] = nil
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Not enough Speed! Need +%s more Speed (%s / %s)!", FormatUtil.Number(reqSpeed - profile.speedStat), FormatUtil.Number(profile.speedStat), FormatUtil.Number(reqSpeed)),
				Color3.fromRGB(255, 86, 86)
			)
			return
		elseif profile.coins < reqCoins then
			rebirthLocks[player.UserId] = nil
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Not enough Cash! Need +$%s more Cash ($%s / $%s)!", FormatUtil.Number(reqCoins - profile.coins), FormatUtil.Number(profile.coins), FormatUtil.Number(reqCoins)),
				Color3.fromRGB(255, 86, 86)
			)
			return
		end
		DataService.ApplyRebirthReset(player, profile)
		PlotService.RefreshPlotBoardVisuals(player)
		DataService.SyncProfile(player)
		task.spawn(DataService.SaveProfile, player)
		task.spawn(LeaderboardService.RefreshGlobalLeaderboards)
		Remotes.Get("NotifyClient"):FireClient(
			player,
			string.format("REBIRTH %d COMPLETE! Coins & Treadmill reset — Permanent +%d%% Cash Bonus!", profile.rebirths, profile.rebirths * 75),
			Color3.fromRGB(255, 86, 178)
		)
	end)

	Players.PlayerRemoving:Connect(function(player)
		rebirthLocks[player.UserId] = nil
		lastEcoActionAt[player.UserId] = nil
	end)
end

return EconomyService
