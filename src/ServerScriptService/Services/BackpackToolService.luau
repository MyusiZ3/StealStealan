--!strict
-- BackpackToolService.luau
-- Syncs player Lassos, Vehicles, Crates, and Pets into native Roblox Tools inside player.Backpack
-- so Roblox's default CoreGui Backpack & Hotbar handle all equipping natively.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local LassoConfig = require(ReplicatedStorage.Config.LassoConfig)
local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local AnimalVisualBuilder = require(ReplicatedStorage.Modules.AnimalVisualBuilder)

local DataService = require(script.Parent.DataService)

local BackpackToolService = {}

type DesiredToolSpec = {
	key: string,
	name: string,
	tooltip: string,
	itemType: string,
	itemId: string,
	species: string,
	mutation: string,
	biome: string,
	rarity: string,
	scale: number,
	merged: boolean,
}

local function findLassoDef(id: string): Types.LassoDefinition
	for _, l in ipairs(LassoConfig) do
		if l.id == id then
			return l
		end
	end
	return LassoConfig[1]
end

local function findVehicleDef(id: string): Types.VehicleDefinition
	for _, v in ipairs(VehicleConfig) do
		if v.id == id then
			return v
		end
	end
	return VehicleConfig[1]
end

local function truncateName(s: string, maxLen: number): string
	if #s <= maxLen then
		return s
	end
	return string.sub(s, 1, maxLen - 1) .. "…"
end

local function setHeldAttributesFromTool(player: Player, tool: Tool?)
	if tool and tool:IsA("Tool") then
		local iType = tostring(tool:GetAttribute("ItemType") or "")
		if iType ~= "" then
			player:SetAttribute("HeldItemType", iType)
			player:SetAttribute("HeldItemId", tostring(tool:GetAttribute("ItemId") or ""))
			player:SetAttribute("HeldItemSpecies", tostring(tool:GetAttribute("ItemSpecies") or ""))
			player:SetAttribute("HeldItemMutation", tostring(tool:GetAttribute("ItemMutation") or ""))
			player:SetAttribute("HeldItemBiome", tostring(tool:GetAttribute("ItemBiome") or ""))
			player:SetAttribute("HeldItemRarity", tostring(tool:GetAttribute("ItemRarity") or ""))
			player:SetAttribute("HeldItemScale", tonumber(tool:GetAttribute("ItemScale")) or 1)
			player:SetAttribute("HeldItemMerged", tool:GetAttribute("ItemMerged") == true)
			return
		end
	end

	player:SetAttribute("HeldItemType", "")
	player:SetAttribute("HeldItemId", "")
	player:SetAttribute("HeldItemSpecies", "")
	player:SetAttribute("HeldItemMutation", "")
	player:SetAttribute("HeldItemBiome", "")
	player:SetAttribute("HeldItemRarity", "")
	player:SetAttribute("HeldItemScale", 1)
	player:SetAttribute("HeldItemMerged", false)
end

local function findActiveManagedTool(character: Model): Tool?
	for _, ch in ipairs(character:GetChildren()) do
		if ch:IsA("Tool") and tostring(ch:GetAttribute("ItemType") or "") ~= "" then
			return ch
		end
	end
	return nil
end

function BackpackToolService.BuildDesiredTools(profile: Types.PlayerProfileSchema): { DesiredToolSpec }
	local list: { DesiredToolSpec } = {}

	-- Slot 1 priority: Equipped Lasso
	local lassoDef = findLassoDef(profile.equippedLasso)
	table.insert(list, {
		key = "Lasso",
		name = truncateName(lassoDef.name, 22),
		tooltip = string.format("Lasso • Power %s • Range %d", FormatUtil.Number(lassoDef.pullPower), lassoDef.maxRange),
		itemType = "Lasso",
		itemId = lassoDef.id,
		species = "",
		mutation = "",
		biome = "",
		rarity = "",
		scale = 1,
		merged = false,
	})

	-- Slot 2 priority: Equipped Vehicle
	local vehDef = findVehicleDef(profile.equippedVehicle)
	table.insert(list, {
		key = "Vehicle",
		name = truncateName(string.gsub(vehDef.name, "Starter ", ""), 22),
		tooltip = string.format("Vehicle • x%s Speed • %d Tow", FormatUtil.Number(vehDef.speedMultiplier), vehDef.towCapacity),
		itemType = "Vehicle",
		itemId = vehDef.id,
		species = "",
		mutation = "",
		biome = "",
		rarity = "",
		scale = 1,
		merged = false,
	})

	-- Backpack Crates sorted by rarity tier descending
	local crates: { Types.CrateInstance } = {}
	if type(profile.crateInventory) == "table" then
		for _, c in pairs(profile.crateInventory) do
			table.insert(crates, c)
		end
	end
	table.sort(crates, function(a, b)
		local ra = GameConfig.GetRarityTier(a.rarity)
		local rb = GameConfig.GetRarityTier(b.rarity)
		if ra ~= rb then
			return ra > rb
		end
		return a.uid < b.uid
	end)
	for _, crate in ipairs(crates) do
		local sp = if crate.speciesId then AnimalConfig.GetById(crate.speciesId) else nil
		local varIdx = if sp then ((sp.indexNumber % 3) + 1) else 1
		local cTitle = AnimalVisualBuilder.GetCrateVariantInfo(crate.biomeId, crate.rarity, varIdx)
		local isMerged = (crate.originSource == "Merge")
		local rawName = if isMerged then ("⚡ " .. crate.rarity .. " Crate") else (crate.rarity .. " " .. cTitle)
		table.insert(list, {
			key = "Crate:" .. crate.uid,
			name = truncateName(rawName, 24),
			tooltip = string.format("Tap your Pen floor to place (%s Crate)", crate.rarity),
			itemType = "Crate",
			itemId = crate.uid,
			species = crate.speciesId or "",
			mutation = crate.customMutation or "",
			biome = crate.biomeId,
			rarity = crate.rarity,
			scale = crate.sizeScale or 1,
			merged = isMerged,
		})
	end

	-- Owned Pets sorted by rarity tier desc, income desc
	local roamingSet: { [string]: boolean } = {}
	if type(profile.roamingAnimalUids) == "table" then
		for _, rUid in ipairs(profile.roamingAnimalUids) do
			roamingSet[rUid] = true
		end
	end
	local animals: { Types.AnimalInstance } = {}
	if type(profile.inventoryAnimals) == "table" then
		for _, a in pairs(profile.inventoryAnimals) do
			table.insert(animals, a)
		end
	end
	table.sort(animals, function(a, b)
		local sa = AnimalConfig.GetById(a.speciesId)
		local sb = AnimalConfig.GetById(b.speciesId)
		local ra = if sa then GameConfig.GetRarityTier(sa.rarity) else 1
		local rb = if sb then GameConfig.GetRarityTier(sb.rarity) else 1
		if ra ~= rb then
			return ra > rb
		end
		local ia = AnimalConfig.ComputeIncomePerSec(a)
		local ib = AnimalConfig.ComputeIncomePerSec(b)
		if math.abs(ia - ib) > 0.01 then
			return ia > ib
		end
		return a.uid < b.uid
	end)
	for _, animal in ipairs(animals) do
		local spec = AnimalConfig.GetById(animal.speciesId)
		local mountMult = AnimalConfig.ComputeMountSpeedStats(animal.speciesId, animal.sizeRatio, animal.mutation)
		local inc = AnimalConfig.ComputeIncomePerSec(animal)
		local prefix = if animal.mutation ~= "None" then (animal.mutation .. " ") else ""
		local rawName = prefix .. (if spec then spec.name else animal.speciesId)
		table.insert(list, {
			key = "Pet:" .. animal.uid,
			name = truncateName(rawName, 24),
			tooltip = string.format(
				"%s • x%s Ride Spd • $%s/s%s",
				if spec then spec.rarity else "Pet",
				FormatUtil.Multiplier(mountMult),
				FormatUtil.Number(inc),
				if roamingSet[animal.uid] then " [Pen]" else ""
			),
			itemType = "Pet",
			itemId = animal.uid,
			species = animal.speciesId,
			mutation = animal.mutation,
			biome = "",
			rarity = if spec then spec.rarity else "Common",
			scale = 1,
			merged = false,
		})
	end

	return list
end

local function applyToolSpec(tool: Tool, spec: DesiredToolSpec): boolean
	local idChanged = (tostring(tool:GetAttribute("ItemId") or "") ~= spec.itemId)
	if tool.Name ~= spec.name then
		tool.Name = spec.name
	end
	if tool.ToolTip ~= spec.tooltip then
		tool.ToolTip = spec.tooltip
	end
	if tool:GetAttribute("ToolKey") ~= spec.key then tool:SetAttribute("ToolKey", spec.key) end
	if tool:GetAttribute("ItemType") ~= spec.itemType then tool:SetAttribute("ItemType", spec.itemType) end
	if tool:GetAttribute("ItemId") ~= spec.itemId then tool:SetAttribute("ItemId", spec.itemId) end
	if tool:GetAttribute("ItemSpecies") ~= spec.species then tool:SetAttribute("ItemSpecies", spec.species) end
	if tool:GetAttribute("ItemMutation") ~= spec.mutation then tool:SetAttribute("ItemMutation", spec.mutation) end
	if tool:GetAttribute("ItemBiome") ~= spec.biome then tool:SetAttribute("ItemBiome", spec.biome) end
	if tool:GetAttribute("ItemRarity") ~= spec.rarity then tool:SetAttribute("ItemRarity", spec.rarity) end
	if tool:GetAttribute("ItemScale") ~= spec.scale then tool:SetAttribute("ItemScale", spec.scale) end
	if (tool:GetAttribute("ItemMerged") == true) ~= spec.merged then tool:SetAttribute("ItemMerged", spec.merged) end
	return idChanged
end

function BackpackToolService.SyncPlayerTools(player: Player, profileOverride: Types.PlayerProfileSchema?)
	local profile = profileOverride or DataService.GetProfile(player)
	if not profile then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end

	local desired = BackpackToolService.BuildDesiredTools(profile)
	local desiredMap: { [string]: DesiredToolSpec } = {}
	for _, spec in ipairs(desired) do
		desiredMap[spec.key] = spec
	end

	local existingByKey: { [string]: Tool } = {}
	local char = player.Character
	for _, container in ipairs({ backpack :: Instance, char :: Instance }) do
		if container then
			for _, ch in ipairs(container:GetChildren()) do
				if ch:IsA("Tool") then
					local k = tostring(ch:GetAttribute("ToolKey") or "")
					if k ~= "" then
						if not desiredMap[k] or existingByKey[k] then
							ch:Destroy()
						else
							existingByKey[k] = ch
						end
					end
				end
			end
		end
	end

	for _, spec in ipairs(desired) do
		local tool = existingByKey[spec.key]
		if tool then
			local idChanged = applyToolSpec(tool, spec)
			if idChanged and char and tool.Parent == char then
				setHeldAttributesFromTool(player, tool)
			end
		else
			local newTool = Instance.new("Tool")
			newTool.RequiresHandle = false
			newTool.CanBeDropped = false
			applyToolSpec(newTool, spec)
			newTool.Parent = backpack
		end
	end

	if char then
		setHeldAttributesFromTool(player, findActiveManagedTool(char))
	else
		setHeldAttributesFromTool(player, nil)
	end
end

function BackpackToolService.BindCharacter(player: Player, character: Model)
	character.ChildAdded:Connect(function(ch)
		if ch:IsA("Tool") and tostring(ch:GetAttribute("ItemType") or "") ~= "" then
			setHeldAttributesFromTool(player, ch)
		end
	end)

	character.ChildRemoved:Connect(function(ch)
		if ch:IsA("Tool") and tostring(ch:GetAttribute("ItemType") or "") ~= "" then
			setHeldAttributesFromTool(player, findActiveManagedTool(character))
		end
	end)

	task.spawn(function()
		if not player:FindFirstChildOfClass("Backpack") then
			local ok = pcall(function()
				player:WaitForChild("Backpack", 5)
			end)
			if not ok then
				return
			end
		end
		if player.Parent and character.Parent then
			BackpackToolService.SyncPlayerTools(player)
		end
	end)
end

function BackpackToolService.Init()
	DataService.RegisterProfileSyncHook(BackpackToolService.SyncPlayerTools)
end

return BackpackToolService
