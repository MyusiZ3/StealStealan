--!strict
-- BadgeAwardService.luau
-- Server-authoritative Roblox Badge & Achievement Manager for Wild Rescue.
-- Persists unlocked badges in player profile DataStore, notifies the player on unlock,
-- and awards real Roblox Badges via BadgeService:AwardBadge whenever BadgeConfig.badgeId > 0.

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local BadgeConfig = require(ReplicatedStorage.Config.BadgeConfig)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DataService = require(script.Parent.DataService)

local BadgeAwardService = {}

-- Per-session award cache to avoid redundant BadgeService HTTP calls
local sessionAwardedRoblox: { [number]: { [string]: boolean } } = {}
local sessionPendingRoblox: { [number]: { [string]: boolean } } = {}

local function ensureBadgeTables(profile: any): ({ [string]: boolean }, { [string]: number })
	if type(profile.unlockedBadges) ~= "table" then
		profile.unlockedBadges = {}
	end
	if type(profile.badgeStats) ~= "table" then
		profile.badgeStats = { totalRescues = 0, totalCratesOpened = 0 }
	end
	return profile.unlockedBadges, profile.badgeStats
end

local function awardRobloxBadgeAsync(player: Player, def: BadgeConfig.BadgeDefinition)
	if def.badgeId <= 0 then
		return
	end
	if RunService:IsStudio() then
		-- Avoid unnecessary Studio API noise when testing offline; still allow if PlaceId > 0
		if game.PlaceId == 0 then
			return
		end
	end

	local uid = player.UserId
	sessionAwardedRoblox[uid] = sessionAwardedRoblox[uid] or {}
	sessionPendingRoblox[uid] = sessionPendingRoblox[uid] or {}
	if sessionAwardedRoblox[uid][def.key] or sessionPendingRoblox[uid][def.key] then
		return
	end
	sessionPendingRoblox[uid][def.key] = true

	task.spawn(function()
		local okHas, hasBadge = pcall(function()
			return BadgeService:UserHasBadgeAsync(uid, def.badgeId)
		end)
		if not player.Parent then
			if sessionPendingRoblox[uid] then
				sessionPendingRoblox[uid][def.key] = nil
			end
			return
		end
		if okHas and hasBadge then
			sessionAwardedRoblox[uid][def.key] = true
			sessionPendingRoblox[uid][def.key] = nil
			return
		end
		local okAward, err = pcall(function()
			BadgeService:AwardBadge(uid, def.badgeId)
		end)
		if okAward then
			sessionAwardedRoblox[uid][def.key] = true
		else
			warn(string.format("[BadgeAwardService] Failed to award '%s' (%d) to %s: %s", def.key, def.badgeId, player.Name, tostring(err)))
		end
		if sessionPendingRoblox[uid] then
			sessionPendingRoblox[uid][def.key] = nil
		end
	end)
end

function BadgeAwardService.Unlock(player: Player, badgeKey: string, silent: boolean?)
	if not player or not player.Parent then
		return
	end
	local def = BadgeConfig.BY_KEY[badgeKey]
	if not def then
		return
	end
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end

	local unlocked, _ = ensureBadgeTables(profile)
	local isFirstUnlock = (unlocked[badgeKey] ~= true)
	if isFirstUnlock then
		unlocked[badgeKey] = true
		if not silent then
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Badge Unlocked: %s!", def.name),
				Color3.fromRGB(255, 214, 72)
			)
		end
	end

	awardRobloxBadgeAsync(player, def)
end

function BadgeAwardService.OnProfileLoaded(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local unlocked, stats = ensureBadgeTables(profile)

	-- 1. Welcome to the Wild! (always granted on first join)
	BadgeAwardService.Unlock(player, "WelcomeToTheWild", unlocked.WelcomeToTheWild == true)

	-- 2. Retroactively check existing player progress & sync real Roblox Badges once IDs are configured
	if (tonumber(stats.totalRescues) or 0) >= (BadgeConfig.BY_KEY.FirstRescue.target or 1) then
		BadgeAwardService.Unlock(player, "FirstRescue", true)
	end
	if (tonumber(stats.totalRescues) or 0) >= (BadgeConfig.BY_KEY.MasterRescuer.target or 100) then
		BadgeAwardService.Unlock(player, "MasterRescuer", true)
	end
	if (tonumber(profile.penUpgradeLevel) or 1) > 1 then
		BadgeAwardService.Unlock(player, "SanctuaryBuilder", true)
	end
	if (tonumber(profile.treadmillLevel) or 1) > 1 then
		BadgeAwardService.Unlock(player, "PowerTrainer", true)
	end
	if (tonumber(profile.rebirths) or 0) >= 1 then
		BadgeAwardService.Unlock(player, "BornAgain", true)
	end
	if type(profile.inventoryAnimals) == "table" then
		local mythicTier = GameConfig.GetRarityTier("Mythic")
		for _, anim in pairs(profile.inventoryAnimals) do
			local spec = AnimalConfig.GetById(anim.speciesId)
			if spec then
				if GameConfig.GetRarityTier(spec.rarity) >= mythicTier then
					BadgeAwardService.Unlock(player, "MythicHunter", true)
				end
				if spec.rarity == "Primordial" then
					BadgeAwardService.Unlock(player, "PrimordialLegend", true)
				end
			end
		end
	end

	-- Re-sync any already-unlocked badges with Roblox BadgeService (useful after pasting real badgeIds)
	for key, isUnlocked in pairs(unlocked) do
		if isUnlocked == true then
			local def = BadgeConfig.BY_KEY[key]
			if def then
				awardRobloxBadgeAsync(player, def)
			end
		end
	end
end

function BadgeAwardService.OnRescued(player: Player, count: number, escapedPoacher: boolean)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local _, stats = ensureBadgeTables(profile)
	local added = math.max(1, math.floor(tonumber(count) or 1))
	stats.totalRescues = (tonumber(stats.totalRescues) or 0) + added

	if stats.totalRescues >= (BadgeConfig.BY_KEY.FirstRescue.target or 1) then
		BadgeAwardService.Unlock(player, "FirstRescue")
	end
	if stats.totalRescues >= (BadgeConfig.BY_KEY.MasterRescuer.target or 100) then
		BadgeAwardService.Unlock(player, "MasterRescuer")
	end
	if escapedPoacher then
		BadgeAwardService.Unlock(player, "EscapeArtist")
	end
end

function BadgeAwardService.OnCrateOpened(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local _, stats = ensureBadgeTables(profile)
	stats.totalCratesOpened = (tonumber(stats.totalCratesOpened) or 0) + 1
	if stats.totalCratesOpened >= (BadgeConfig.BY_KEY.LuckyDiscovery.target or 1) then
		BadgeAwardService.Unlock(player, "LuckyDiscovery")
	end
end

function BadgeAwardService.OnAnimalObtained(player: Player, rarity: string)
	if type(rarity) ~= "string" or rarity == "" then
		return
	end
	if GameConfig.GetRarityTier(rarity) >= GameConfig.GetRarityTier("Mythic") then
		BadgeAwardService.Unlock(player, "MythicHunter")
	end
	if rarity == "Primordial" then
		BadgeAwardService.Unlock(player, "PrimordialLegend")
	end
end

function BadgeAwardService.OnPenUpgraded(player: Player)
	BadgeAwardService.Unlock(player, "SanctuaryBuilder")
end

function BadgeAwardService.OnTreadmillUpgraded(player: Player)
	BadgeAwardService.Unlock(player, "PowerTrainer")
end

function BadgeAwardService.OnPetMounted(player: Player)
	BadgeAwardService.Unlock(player, "WildRider")
end

function BadgeAwardService.OnRebirth(player: Player)
	BadgeAwardService.Unlock(player, "BornAgain")
end

function BadgeAwardService.OnWeatherCompleted(weatherId: string)
	if weatherId ~= "BloodMoon" then
		return
	end
	for _, player in ipairs(Players:GetPlayers()) do
		if DataService.GetProfile(player) then
			BadgeAwardService.Unlock(player, "BloodMoonSurvivor")
		end
	end
end

function BadgeAwardService.Init()
	Players.PlayerRemoving:Connect(function(player)
		sessionAwardedRoblox[player.UserId] = nil
		sessionPendingRoblox[player.UserId] = nil
	end)
end

return BadgeAwardService
