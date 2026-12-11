--!strict
-- TutorialService.luau
-- Server-authoritative onboarding progression, dismissal persistence, and one-time completion reward.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TutorialConfig = require(ReplicatedStorage.Config.TutorialConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DataService = require(script.Parent.DataService)
local AnalyticsTracker = require(script.Parent.AnalyticsTracker)

local TutorialService = {}

local actionCooldowns: { [number]: number } = {}

local function checkRateLimit(player: Player): boolean
	local now = os.clock()
	if (actionCooldowns[player.UserId] or 0) > now then
		return false
	end
	actionCooldowns[player.UserId] = now + 0.5
	return true
end

function TutorialService.OnPenCashClaimed(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	if (profile :: any).tutorialCashClaimed ~= true then
		(profile :: any).tutorialCashClaimed = true
		if profile.analyticsMeta and profile.analyticsMeta.onboardingStep < 3 then
			profile.analyticsMeta.onboardingStep = 3
			AnalyticsTracker.LogOnboardingStep(player, 3, "FirstPenCashClaimed")
		end
	end
end

function TutorialService.Init()
	Remotes.Get("DismissTutorial").OnServerEvent:Connect(function(player)
		if not checkRateLimit(player) then
			return
		end
		local profile = DataService.GetProfile(player)
		if not profile then
			return
		end
		if (profile :: any).tutorialDone == true then
			return
		end
		(profile :: any).tutorialDone = true
		AnalyticsTracker.LogOnboardingStep(player, 99, "TutorialDismissed")
		DataService.SyncProfile(player, true)
	end)

	Remotes.Get("CompleteTutorial").OnServerEvent:Connect(function(player)
		if not checkRateLimit(player) then
			return
		end
		local profile = DataService.GetProfile(player)
		if not profile then
			return
		end
		if (profile :: any).tutorialDone == true then
			return
		end

		-- Server-side verification: player must own Uncommon Vine Lasso (or any non-starter lasso) and Treadmill Lv.2+
		local hasUpgradedLasso = false
		if type(profile.ownedLassos) == "table" then
			for id, owned in pairs(profile.ownedLassos) do
				if owned == true and id ~= "RopeLasso" then
					hasUpgradedLasso = true
					break
				end
			end
		end
		if not hasUpgradedLasso or (tonumber(profile.treadmillLevel) or 1) < 2 then
			return
		end

		(profile :: any).tutorialDone = true
		if (profile :: any).tutorialRewardClaimed ~= true then
			(profile :: any).tutorialRewardClaimed = true
			profile.coins = (tonumber(profile.coins) or 0) + TutorialConfig.COMPLETION_BONUS_COINS
			AnalyticsTracker.LogEconomy(
				player,
				true,
				"Coins",
				TutorialConfig.COMPLETION_BONUS_COINS,
				profile.coins,
				"Onboarding",
				"TutorialCompletionBonus"
			)
			Remotes.Get("NotifyClient"):FireClient(
				player,
				string.format("Tutorial complete! Bonus +$%d Cash added to your wallet.", TutorialConfig.COMPLETION_BONUS_COINS),
				Color3.fromRGB(84, 245, 148)
			)
		end

		if profile.analyticsMeta and profile.analyticsMeta.onboardingStep < 6 then
			profile.analyticsMeta.onboardingStep = 6
		end
		AnalyticsTracker.LogOnboardingStep(player, 6, "TutorialCompleted")
		DataService.SyncProfile(player, true)
	end)
end

return TutorialService
