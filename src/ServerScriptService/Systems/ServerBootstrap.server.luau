--!strict
-- ServerBootstrap.server.luau
-- Master Server Entrypoint initializing Remotes, Services, Systems, Player Lifecycle, & Character Trails

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
Remotes.InitServer()

-- Kick off live-session Blender Primordial Void Dragon template build immediately at server boot (runs in parallel with Services.Init)
task.spawn(function()
	local modules = ReplicatedStorage:FindFirstChild("Modules") or ReplicatedStorage:WaitForChild("Modules", 10)
	local dbFolder = if modules then (modules:FindFirstChild("DragonBlender") or modules:WaitForChild("DragonBlender", 10)) else nil
	local builderMod = if dbFolder then (dbFolder:FindFirstChild("BlenderDragonBuilder") or dbFolder:WaitForChild("BlenderDragonBuilder", 10)) else nil
	if builderMod and builderMod:IsA("ModuleScript") then
		local ok, builder = pcall(require, builderMod)
		if ok and type(builder) == "table" and type((builder :: any).PrebuildServerTemplate) == "function" then
			(builder :: any).PrebuildServerTemplate()
		end
	end
end)

task.spawn(function()
	local ok, err = pcall(function()
		local DivineSeraphBuilder = require(ReplicatedStorage.Modules.DivineSeraphBuilder)
		DivineSeraphBuilder.PrebuildServerTemplate()
	end)
	if not ok then
		warn("[ServerBootstrap] DivineSeraphBuilder prebuild skipped:", err)
	end
end)

task.spawn(function()
	local ok, err = pcall(function()
		local ACGBuilder = require(ReplicatedStorage.Modules.AncientCelestialGuardianBuilder)
		ACGBuilder.PrebuildServerTemplate()
	end)
	if not ok then
		warn("[ServerBootstrap] AncientCelestialGuardianBuilder prebuild skipped:", err)
	end
end)

task.spawn(function()
	local ok, err = pcall(function()
		local CosmicNebulaBuilder = require(ReplicatedStorage.Modules.CosmicNebulaBuilder)
		CosmicNebulaBuilder.PrebuildServerTemplate()
	end)
	if not ok then
		warn("[ServerBootstrap] CosmicNebulaBuilder prebuild skipped:", err)
	end
end)

task.spawn(function()
	local ok, err = pcall(function()
		local InfernoBeastBuilder = require(ReplicatedStorage.Modules.InfernoBeastBuilder)
		InfernoBeastBuilder.PrebuildServerTemplate()
	end)
	if not ok then
		warn("[ServerBootstrap] InfernoBeastBuilder prebuild skipped:", err)
	end
end)

task.spawn(function()
	local ok, err = pcall(function()
		local ThunderRacerBuilder = require(ReplicatedStorage.Modules.ThunderRacerBuilder)
		ThunderRacerBuilder.PrebuildServerTemplate()
	end)
	if not ok then
		warn("[ServerBootstrap] ThunderRacerBuilder prebuild skipped:", err)
	end
end)

task.spawn(function()
	local ok, err = pcall(function()
		local CyberSpeedsterBuilder = require(ReplicatedStorage.Modules.CyberSpeedsterBuilder)
		CyberSpeedsterBuilder.PrebuildServerTemplate()
	end)
	if not ok then
		warn("[ServerBootstrap] CyberSpeedsterBuilder prebuild skipped:", err)
	end
end)

task.spawn(function()
	local ok, err = pcall(function()
		local RallySportBuilder = require(ReplicatedStorage.Modules.RallySportBuilder)
		RallySportBuilder.PrebuildServerTemplate()
	end)
	if not ok then
		warn("[ServerBootstrap] RallySportBuilder prebuild skipped:", err)
	end
end)

local Services = script.Parent.Parent.Services
local Systems = script.Parent

local DataService = require(Services.DataService)
local BackpackToolService = require(Services.BackpackToolService)
local PassManager = require(Services.PassManager)
local PlotService = require(Services.PlotService)
local EconomyService = require(Services.EconomyService)
local AdminService = require(Services.AdminService)
local OwnerBalanceService = require(Services.OwnerBalanceService)
local AnalyticsTracker = require(Services.AnalyticsTracker)
local LeaderboardService = require(Services.LeaderboardService)
local PromoCodeService = require(Services.PromoCodeService)
local MissionService = require(Services.MissionService)
local MissionConfig = require(ReplicatedStorage.Config.MissionConfig)

local PoacherAISystem = require(Systems.PoacherAISystem)
local LassoRescueSystem = require(Systems.LassoRescueSystem)
local TrainingSystem = require(Systems.TrainingSystem)
local FuseMergeSystem = require(Systems.FuseMergeSystem)

local sessionStartTimes: { [number]: number } = {}
local pendingInitialSync: { [number]: boolean } = {}
local pendingAfkTreadmill: { [number]: boolean } = {}
local lastInitialSyncAt: { [number]: number } = {}
local lastSettingsAt: { [number]: number } = {}
local settingsSaveGen: { [number]: number } = {}
local lastHeldItemAt: { [number]: number } = {}
local lastAfkReconnectAt: { [number]: number } = {}

-- Initialize Services & Systems
PassManager.Init()
PlotService.Init()
BackpackToolService.Init()
PassManager.RegisterRewardCallbacks({
	addCrateToInventory = function(p, biomeId, rarity, speciesId, sizeScale, customStats)
		return PlotService.AddCrateToInventory(p, biomeId, rarity, speciesId, sizeScale, customStats)
	end,
	instantUnboxCrates = PlotService.InstantUnboxPendingCrates,
	spawnCrateRain = function()
		LassoRescueSystem.SpawnCrateRain()
	end,
	syncActiveBuffs = function()
		AdminService.BroadcastActiveBuffs()
	end,
	refreshCharacterTag = function(p)
		AdminService.ApplyCharacterTag(p, p.Character)
	end,
	refreshPlotVisuals = PlotService.RefreshPlotBoardVisuals,
	refreshLeaderboards = LeaderboardService.RefreshGlobalLeaderboards,
})
EconomyService.Init()
AdminService.Init()
PromoCodeService.Init()
MissionService.Init()
PlotService.RegisterOnHatchCallback(function(p)
	MissionService.RecordProgress(p, "hatch", 1)
end)
OwnerBalanceService.Init()
LeaderboardService.Init()
task.spawn(function()
	local ok, err = pcall(PoacherAISystem.Init)
	if not ok then
		warn("[ServerBootstrap] PoacherAISystem.Init error:", err)
	end
end)
OwnerBalanceService.RegisterAppliedCallback(PoacherAISystem.RefreshBiomeBalance)
OwnerBalanceService.RegisterAppliedCallback(function()
	for _, p in ipairs(Players:GetPlayers()) do
		if DataService.GetProfile(p) then
			PlotService.RefreshPlotBoardVisuals(p)
		end
	end
	PlotService.BroadcastAllPlotsSync()
end)
LassoRescueSystem.Init()
TrainingSystem.Init()
FuseMergeSystem.Init()
DataService.StartAutoSaveLoop()

-- Player Lifecycle
local function onPlayerAdded(player: Player)
	if sessionStartTimes[player.UserId] then
		return
	end
	local isBanned, reason = DataService.CheckBan(player.UserId)
	if isBanned then
		player:Kick("Banned: " .. tostring(reason))
		return
	end
	local isLocked, lockReason = AdminService.IsServerLockedFor(player)
	if isLocked then
		player:Kick(lockReason or "Server is currently locked by Owner.")
		return
	end

	local profile, loadErr = DataService.LoadProfile(player)
	if not profile then
		if player.Parent then
			player:Kick(loadErr or "Your save data could not be loaded safely. Please rejoin!")
		end
		return
	end
	if not player.Parent then
		DataService.ReleaseProfile(player)
		return
	end
	sessionStartTimes[player.UserId] = os.time()
	-- Detect server-trusted AFK Auto-Reconnect via DataStore timestamp (never trust spoofable client TeleportData alone!)
	local afkAt = tonumber((profile :: any).afkReconnectAt) or 0
	if afkAt > 0 then
		(profile :: any).afkReconnectAt = nil
	end
	if afkAt > 0 and (os.time() - afkAt) <= 120 then
		pendingAfkTreadmill[player.UserId] = true
	else
		pendingAfkTreadmill[player.UserId] = nil
	end
	PassManager.OnProfileLoaded(player)
	MissionService.EnsureState(player)
	AnalyticsTracker.LogOnboardingStep(player, 1, "JoinedExperience")
	PlotService.AssignPlot(player)
	PoacherAISystem.ResetShieldsForPlayer(player)
	PassManager.EvaluateOfflineCashOnJoin(player, profile, PlotService.ComputePlayerIncomePerSec(player, profile))

	-- Push profile & plots IMMEDIATELY before Admin/Owner/Leaderboard background tasks (never block inventory sync!)
	DataService.SyncProfile(player, true)
	PlotService.BroadcastAllPlotsSync()
	if pendingInitialSync[player.UserId] then
		pendingInitialSync[player.UserId] = nil
		task.defer(function()
			if player.Parent then
				DataService.SyncProfile(player, true)
				PlotService.SendAllPlotsToPlayer(player)
			end
		end)
	end

	-- Non-blocking provisioning for Admin UI, Owner Balance Tuner, and Leaderboard
	task.spawn(function()
		if player.Parent then
			AdminService.OnPlayerJoined(player)
		end
	end)
	OwnerBalanceService.OnPlayerJoined(player)
	LeaderboardService.OnPlayerReady(player)

	-- Safety follow-up sync once slow clients finish initializing LocalScripts
	task.delay(1.5, function()
		if player.Parent and DataService.GetProfile(player) then
			DataService.SyncProfile(player, true)
			PlotService.SendAllPlotsToPlayer(player)
		end
	end)

	local function onCharacterAdded(character: Model)
		PoacherAISystem.ResetShieldsForPlayer(player)
		AdminService.ApplyCharacterTag(player, character)
		BackpackToolService.BindCharacter(player, character)
		local hum = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
		if hum and hum:IsA("Humanoid") then
			hum.Died:Connect(function()
				LassoRescueSystem.CancelPull(player)
				local hrp = character:FindFirstChild("HumanoidRootPart")
				local dropPos = if hrp and hrp:IsA("BasePart") then hrp.Position else Vector3.new(0, 2, 160)
				LassoRescueSystem.DropPlayerCrates(player, dropPos)
			end)
		end
		local prof = DataService.GetProfile(player)
		if prof then
			player:SetAttribute("EquippedTrail", prof.equippedTrail)
		end
		-- Remove any accidental ForceField immediately so character never shimmers/flickers at spawn
		for _, ch in ipairs(character:GetChildren()) do
			if ch:IsA("ForceField") then
				ch:Destroy()
			end
		end
		character.ChildAdded:Connect(function(ch)
			if ch:IsA("ForceField") then
				ch:Destroy()
			end
		end)
		-- Ensure HumanoidRootPart exists cleanly and place at Treadmill (if AFK reconnected) or Base Spawn (normal join)
		if not character:FindFirstChild("HumanoidRootPart") then
			character:WaitForChild("HumanoidRootPart", 5)
		end
		if pendingAfkTreadmill[player.UserId] then
			pendingAfkTreadmill[player.UserId] = nil
			if not TrainingSystem.PlacePlayerOnTreadmill(player) then
				PlotService.TeleportPlayerToPlot(player)
			else
				task.defer(function()
					if character.Parent and player:GetAttribute("OnTreadmill") ~= true then
						TrainingSystem.PlacePlayerOnTreadmill(player)
					end
				end)
			end
		else
			PlotService.TeleportPlayerToPlot(player)
			task.defer(function()
				if character.Parent then
					PlotService.TeleportPlayerToPlot(player)
				end
			end)
		end
	end

	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existingPlayer in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existingPlayer)
end

Remotes.Get("RequestInitialSync").OnServerEvent:Connect(function(player)
	local now = os.clock()
	if now - (lastInitialSyncAt[player.UserId] or 0) < 0.05 then
		return
	end
	lastInitialSyncAt[player.UserId] = now
	if DataService.GetProfile(player) then
		DataService.SyncProfile(player, true)
		PlotService.SendAllPlotsToPlayer(player)
		PassManager.SendOfflineCashOffer(player)
		OwnerBalanceService.SendSyncToPlayer(player)
	else
		pendingInitialSync[player.UserId] = true
	end
end)

Remotes.Get("UpdateSettings").OnServerEvent:Connect(function(player, newSettings)
	if type(newSettings) ~= "table" then return end
	local now = os.clock()
	if now - (lastSettingsAt[player.UserId] or 0) < 0.2 then return end
	lastSettingsAt[player.UserId] = now
	local profile = DataService.GetProfile(player)
	if not profile then return end
	if type(newSettings.musicEnabled) == "boolean" then profile.settings.musicEnabled = newSettings.musicEnabled end
	if type(newSettings.musicVolume) == "number" and newSettings.musicVolume == newSettings.musicVolume and math.abs(newSettings.musicVolume) ~= math.huge then
		profile.settings.musicVolume = math.clamp(newSettings.musicVolume, 0, 1)
	end
	if type(newSettings.sfxEnabled) == "boolean" then profile.settings.sfxEnabled = newSettings.sfxEnabled end
	if type(newSettings.sfxVolume) == "number" and newSettings.sfxVolume == newSettings.sfxVolume and math.abs(newSettings.sfxVolume) ~= math.huge then
		profile.settings.sfxVolume = math.clamp(newSettings.sfxVolume, 0, 1)
	end
	if type(newSettings.hideOtherAnimals) == "boolean" then profile.settings.hideOtherAnimals = newSettings.hideOtherAnimals end
	if type(newSettings.hideOwnAnimals) == "boolean" then profile.settings.hideOwnAnimals = newSettings.hideOwnAnimals end
	if type(newSettings.lowVFX) == "boolean" then profile.settings.lowVFX = newSettings.lowVFX end
	if type(newSettings.compactPetSize) == "boolean" then (profile.settings :: any).compactPetSize = newSettings.compactPetSize end
	if type(newSettings.disableVFX) == "boolean" then (profile.settings :: any).disableVFX = newSettings.disableVFX end
	if type(newSettings.showPetNames) == "boolean" then (profile.settings :: any).showPetNames = newSettings.showPetNames end
	if type(newSettings.nightMode) == "boolean" then (profile.settings :: any).nightMode = newSettings.nightMode end
	if type(newSettings.hatchCutsceneEnabled) == "boolean" then profile.settings.hatchCutsceneEnabled = newSettings.hatchCutsceneEnabled end
	if type(newSettings.depthOfFieldEnabled) == "boolean" then profile.settings.depthOfFieldEnabled = newSettings.depthOfFieldEnabled end
	if type(newSettings.autoUnboxEnabled) == "boolean" then profile.settings.autoUnboxEnabled = newSettings.autoUnboxEnabled end
	if type(newSettings.autoCollectEnabled) == "boolean" then profile.settings.autoCollectEnabled = newSettings.autoCollectEnabled end
	if newSettings.graphicsQuality == "Low" or newSettings.graphicsQuality == "Medium" or newSettings.graphicsQuality == "High" then
		profile.settings.graphicsQuality = newSettings.graphicsQuality
	end
	if type(newSettings.autoSellRarities) == "table" then
		if type(profile.settings.autoSellRarities) ~= "table" then
			profile.settings.autoSellRarities = {}
		end
		local map = profile.settings.autoSellRarities :: { [string]: boolean }
		for rar, enabled in pairs(newSettings.autoSellRarities) do
			if typeof(rar) == "string" and MissionConfig.IsAutoSellAllowedRarity(rar) and type(enabled) == "boolean" then
				map[rar] = enabled
			end
		end
	end
	DataService.SyncProfile(player)
	local uid = player.UserId
	local gen = (settingsSaveGen[uid] or 0) + 1
	settingsSaveGen[uid] = gen
	task.delay(1.5, function()
		if settingsSaveGen[uid] == gen and player.Parent and DataService.GetProfile(player) then
			DataService.SaveProfile(player, false)
		end
	end)
end)

Remotes.Get("SetHeldItem").OnServerEvent:Connect(function(player, itemType, itemId)
	if typeof(itemType) ~= "string" then return end
	local now = os.clock()
	if now - (lastHeldItemAt[player.UserId] or 0) < 0.08 then return end
	lastHeldItemAt[player.UserId] = now
	local profile = DataService.GetProfile(player)
	if not profile then return end

	if itemType == "Pet" and typeof(itemId) == "string" then
		local animal = profile.inventoryAnimals[itemId]
		if animal then
			player:SetAttribute("HeldItemType", "Pet")
			player:SetAttribute("HeldItemId", itemId)
			player:SetAttribute("HeldItemSpecies", animal.speciesId)
			player:SetAttribute("HeldItemMutation", animal.mutation)
			player:SetAttribute("HeldItemBiome", "")
			player:SetAttribute("HeldItemRarity", "")
			player:SetAttribute("HeldItemScale", 1)
			player:SetAttribute("HeldItemMerged", false)
			return
		end
	elseif itemType == "Crate" and typeof(itemId) == "string" then
		local crate = if type(profile.crateInventory) == "table" then profile.crateInventory[itemId] else nil
		if crate then
			player:SetAttribute("HeldItemType", "Crate")
			player:SetAttribute("HeldItemId", itemId)
			-- Do NOT replicate hidden crate speciesId or customMutation before unboxing!
			player:SetAttribute("HeldItemSpecies", "")
			player:SetAttribute("HeldItemMutation", "")
			player:SetAttribute("HeldItemBiome", crate.biomeId)
			player:SetAttribute("HeldItemRarity", crate.rarity)
			player:SetAttribute("HeldItemScale", crate.sizeScale or 1)
			player:SetAttribute("HeldItemMerged", crate.originSource == "Merge")
			return
		end
	elseif itemType == "Vehicle" then
		player:SetAttribute("HeldItemType", "Vehicle")
		player:SetAttribute("HeldItemId", profile.equippedVehicle)
		player:SetAttribute("HeldItemSpecies", "")
		player:SetAttribute("HeldItemMutation", "")
		player:SetAttribute("HeldItemBiome", "")
		player:SetAttribute("HeldItemRarity", "")
		player:SetAttribute("HeldItemScale", 1)
		player:SetAttribute("HeldItemMerged", false)
		return
	elseif itemType == "Lasso" then
		player:SetAttribute("HeldItemType", "Lasso")
		player:SetAttribute("HeldItemId", profile.equippedLasso)
		player:SetAttribute("HeldItemSpecies", "")
		player:SetAttribute("HeldItemMutation", "")
		player:SetAttribute("HeldItemBiome", "")
		player:SetAttribute("HeldItemRarity", "")
		player:SetAttribute("HeldItemScale", 1)
		player:SetAttribute("HeldItemMerged", false)
		return
	end

	player:SetAttribute("HeldItemType", "")
	player:SetAttribute("HeldItemId", "")
	player:SetAttribute("HeldItemSpecies", "")
	player:SetAttribute("HeldItemMutation", "")
	player:SetAttribute("HeldItemBiome", "")
	player:SetAttribute("HeldItemRarity", "")
	player:SetAttribute("HeldItemScale", 1)
	player:SetAttribute("HeldItemMerged", false)
end)

Remotes.Get("AfkReconnect").OnServerEvent:Connect(function(player)
	local now = os.clock()
	if now - (lastAfkReconnectAt[player.UserId] or 0) < 30 then
		return
	end
	lastAfkReconnectAt[player.UserId] = now
	if RunService:IsStudio() then
		TrainingSystem.PlacePlayerOnTreadmill(player)
		return
	end
	local prof = DataService.GetProfile(player)
	if prof then
		(prof :: any).afkReconnectAt = os.time()
	end
	DataService.SaveProfile(player, false)
	local opts = Instance.new("TeleportOptions")
	opts:SetTeleportData({
		afkReconnect = true,
		ts = os.time(),
	})
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, opts)
	end)
	if not ok then
		warn("[ServerBootstrap] AFK reconnect teleport failed:", err)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	pendingInitialSync[player.UserId] = nil
	pendingAfkTreadmill[player.UserId] = nil
	lastInitialSyncAt[player.UserId] = nil
	lastSettingsAt[player.UserId] = nil
	settingsSaveGen[player.UserId] = nil
	lastHeldItemAt[player.UserId] = nil
	lastAfkReconnectAt[player.UserId] = nil
	local started = sessionStartTimes[player.UserId]
	if started then
		AnalyticsTracker.LogCustom(player, "SessionEnd", os.time() - started)
		sessionStartTimes[player.UserId] = nil
	end
	PlotService.ReleasePlot(player)
	DataService.ReleaseProfile(player)
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		DataService.SaveProfile(player, true)
	end
end)
