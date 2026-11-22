--!strict
-- BackpackToolService.luau
-- Server-side held-item validator & cleanup service for the custom Thumbnail Hotbar & Inventory UI.
-- Removes any legacy CoreGui Backpack Tools and validates HeldItem* attributes against player profile data.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local DataService = require(script.Parent.DataService)

local BackpackToolService = {}

local function clearHeldAttributes(player: Player)
	player:SetAttribute("HeldItemType", "")
	player:SetAttribute("HeldItemId", "")
	player:SetAttribute("HeldItemSpecies", "")
	player:SetAttribute("HeldItemMutation", "")
	player:SetAttribute("HeldItemBiome", "")
	player:SetAttribute("HeldItemRarity", "")
	player:SetAttribute("HeldItemScale", 1)
	player:SetAttribute("HeldItemMerged", false)
end

local function purgeLegacyTools(container: Instance?)
	if not container then
		return
	end
	for _, ch in ipairs(container:GetChildren()) do
		if ch:IsA("Tool") and tostring(ch:GetAttribute("ToolKey") or "") ~= "" then
			ch:Destroy()
		end
	end
end

function BackpackToolService.SyncPlayerTools(player: Player, profileOverride: Types.PlayerProfileSchema?)
	local profile = profileOverride or DataService.GetProfile(player)
	if not profile then
		return
	end

	-- Remove any legacy text-only CoreGui Tools so Roblox Backpack never re-populates
	purgeLegacyTools(player:FindFirstChildOfClass("Backpack"))
	purgeLegacyTools(player.Character)

	local hType = tostring(player:GetAttribute("HeldItemType") or "")
	local hId = tostring(player:GetAttribute("HeldItemId") or "")
	if hType == "" then
		return
	end

	if hType == "Crate" then
		local crate = if type(profile.crateInventory) == "table" then profile.crateInventory[hId] else nil
		if not crate then
			clearHeldAttributes(player)
		end
	elseif hType == "Pet" then
		local animal = if type(profile.inventoryAnimals) == "table" then profile.inventoryAnimals[hId] else nil
		if not animal then
			clearHeldAttributes(player)
		end
	elseif hType == "Lasso" then
		if hId ~= profile.equippedLasso then
			player:SetAttribute("HeldItemId", profile.equippedLasso)
		end
	elseif hType == "Vehicle" then
		if hId ~= profile.equippedVehicle then
			player:SetAttribute("HeldItemId", profile.equippedVehicle)
		end
	else
		clearHeldAttributes(player)
	end
end

function BackpackToolService.BindCharacter(player: Player, character: Model)
	clearHeldAttributes(player)
	purgeLegacyTools(character)
	purgeLegacyTools(player:FindFirstChildOfClass("Backpack"))
	BackpackToolService.SyncPlayerTools(player)
end

function BackpackToolService.Init()
	DataService.RegisterProfileSyncHook(BackpackToolService.SyncPlayerTools)
end

return BackpackToolService
