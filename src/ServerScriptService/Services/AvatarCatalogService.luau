--!strict
-- AvatarCatalogService.luau
-- Server-side handler for In-Game Avatar Catalog Shop:
-- - Non-stacking replacement for Hair, Classic Clothing, Layered Tops/Bottoms, & Faces
-- - Stacking allowed ONLY for Accessories (Hat, FaceAcc, Neck, Shoulder, Front, Back, Waist)
-- - Per-object removal for BOTH tried-on items AND original avatar items (like Catalog Avatar Creator)
-- - Original HumanoidDescription backup & 1-click Reset Avatar
-- - MarketplaceService:PromptPurchase / PromptBundlePurchase (40% Experience Commission)

local AssetService = game:GetService("AssetService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AvatarCatalogService = {}

type WornEntry = {
	id: number,
	itemType: string, -- "Asset" | "Bundle"
	name: string,
	assetTypeId: number,
	price: number,
}

type CurrentOutfitItem = {
	id: number,
	itemType: string,
	name: string,
	assetTypeId: number,
	price: number,
	isOriginal: boolean,
}

local originalDescriptions: { [number]: HumanoidDescription } = {}
local wornItemsByUser: { [number]: { WornEntry } } = {}
local removedOrigIdsByUser: { [number]: { [number]: boolean } } = {}
local lastActionAt: { [number]: number } = {}
local assetTypeCache: { [number]: number } = {}
local assetNameCache: { [number]: string } = {}

local ACCESSORY_TYPE_MAP: { [number]: { accType: Enum.AccessoryType, isLayered: boolean, slotGroup: string } } = {
	[8] = { accType = Enum.AccessoryType.Hat, isLayered = false, slotGroup = "Accessory" },
	[41] = { accType = Enum.AccessoryType.Hair, isLayered = false, slotGroup = "Hair" },
	[42] = { accType = Enum.AccessoryType.Face, isLayered = false, slotGroup = "Accessory" },
	[43] = { accType = Enum.AccessoryType.Neck, isLayered = false, slotGroup = "Accessory" },
	[44] = { accType = Enum.AccessoryType.Shoulder, isLayered = false, slotGroup = "Accessory" },
	[45] = { accType = Enum.AccessoryType.Front, isLayered = false, slotGroup = "Accessory" },
	[46] = { accType = Enum.AccessoryType.Back, isLayered = false, slotGroup = "Accessory" },
	[47] = { accType = Enum.AccessoryType.Waist, isLayered = false, slotGroup = "Accessory" },
	[64] = { accType = Enum.AccessoryType.TShirt, isLayered = true, slotGroup = "LayeredTop" },
	[65] = { accType = Enum.AccessoryType.Shirt, isLayered = true, slotGroup = "LayeredTop" },
	[66] = { accType = Enum.AccessoryType.Pants, isLayered = true, slotGroup = "LayeredBottom" },
	[67] = { accType = Enum.AccessoryType.Jacket, isLayered = true, slotGroup = "LayeredTop" },
	[68] = { accType = Enum.AccessoryType.Sweater, isLayered = true, slotGroup = "LayeredTop" },
	[69] = { accType = Enum.AccessoryType.Shorts, isLayered = true, slotGroup = "LayeredBottom" },
	[70] = { accType = Enum.AccessoryType.LeftShoe, isLayered = true, slotGroup = "LeftShoe" },
	[71] = { accType = Enum.AccessoryType.RightShoe, isLayered = true, slotGroup = "RightShoe" },
	[72] = { accType = Enum.AccessoryType.DressSkirt, isLayered = true, slotGroup = "LayeredBottom" },
	[76] = { accType = Enum.AccessoryType.Eyebrow, isLayered = true, slotGroup = "Eyebrow" },
	[77] = { accType = Enum.AccessoryType.Eyelash, isLayered = true, slotGroup = "Eyelash" },
}

local ACC_ENUM_TO_SLOT_GROUP: { [Enum.AccessoryType]: string } = {
	[Enum.AccessoryType.Hair] = "Hair",
	[Enum.AccessoryType.TShirt] = "LayeredTop",
	[Enum.AccessoryType.Shirt] = "LayeredTop",
	[Enum.AccessoryType.Jacket] = "LayeredTop",
	[Enum.AccessoryType.Sweater] = "LayeredTop",
	[Enum.AccessoryType.Pants] = "LayeredBottom",
	[Enum.AccessoryType.Shorts] = "LayeredBottom",
	[Enum.AccessoryType.DressSkirt] = "LayeredBottom",
	[Enum.AccessoryType.LeftShoe] = "LeftShoe",
	[Enum.AccessoryType.RightShoe] = "RightShoe",
	[Enum.AccessoryType.Eyebrow] = "Eyebrow",
	[Enum.AccessoryType.Eyelash] = "Eyelash",
}

local ACC_ENUM_TO_ASSET_TYPE_ID: { [Enum.AccessoryType]: number } = {
	[Enum.AccessoryType.Hat] = 8,
	[Enum.AccessoryType.Hair] = 41,
	[Enum.AccessoryType.Face] = 42,
	[Enum.AccessoryType.Neck] = 43,
	[Enum.AccessoryType.Shoulder] = 44,
	[Enum.AccessoryType.Front] = 45,
	[Enum.AccessoryType.Back] = 46,
	[Enum.AccessoryType.Waist] = 47,
	[Enum.AccessoryType.TShirt] = 64,
	[Enum.AccessoryType.Shirt] = 65,
	[Enum.AccessoryType.Pants] = 66,
	[Enum.AccessoryType.Jacket] = 67,
	[Enum.AccessoryType.Sweater] = 68,
	[Enum.AccessoryType.Shorts] = 69,
	[Enum.AccessoryType.LeftShoe] = 70,
	[Enum.AccessoryType.RightShoe] = 71,
	[Enum.AccessoryType.DressSkirt] = 72,
	[Enum.AccessoryType.Eyebrow] = 76,
	[Enum.AccessoryType.Eyelash] = 77,
}

local function getSlotGroupForAssetTypeId(tId: number): string
	if tId == 11 then return "ClassicShirt" end
	if tId == 12 then return "ClassicPants" end
	if tId == 2 then return "ClassicTShirt" end
	if tId == 18 then return "Face" end
	if tId == 17 then return "Head" end
	local mapped = ACCESSORY_TYPE_MAP[tId]
	return if mapped then mapped.slotGroup else "Accessory"
end

local function resolveServerAssetInfo(assetId: number, clientHint: number): (number, string)
	local cachedType = assetTypeCache[assetId]
	local cachedName = assetNameCache[assetId]
	if cachedType and cachedName then
		return cachedType, cachedName
	end
	if
		clientHint == 2
		or clientHint == 11
		or clientHint == 12
		or clientHint == 17
		or clientHint == 18
		or ACCESSORY_TYPE_MAP[clientHint] ~= nil
	then
		assetTypeCache[assetId] = clientHint
		return clientHint, cachedName or ("Item #" .. tostring(assetId))
	end
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfo(assetId, Enum.InfoType.Asset)
	end)
	if ok and type(info) == "table" then
		local tId = math.floor(tonumber(info.AssetTypeId) or 0)
		local nm = tostring(info.Name or ("Item #" .. tostring(assetId)))
		if tId > 0 then
			assetTypeCache[assetId] = tId
			assetNameCache[assetId] = nm
			return tId, nm
		end
	end
	return 0, cachedName or ("Item #" .. tostring(assetId))
end

local function ensureOriginalDescription(player: Player, hum: Humanoid): HumanoidDescription?
	local existing = originalDescriptions[player.UserId]
	if existing then
		return existing
	end
	local ok, desc = pcall(function()
		return hum:GetAppliedDescription():Clone()
	end)
	if ok and desc then
		originalDescriptions[player.UserId] = desc
		return desc
	end
	local ok2, desc2 = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(player.UserId)
	end)
	if ok2 and desc2 then
		originalDescriptions[player.UserId] = desc2
		return desc2
	end
	return nil
end

local function buildCurrentOutfitList(player: Player, activeDesc: HumanoidDescription?): { CurrentOutfitItem }
	local out: { CurrentOutfitItem } = {}
	local worn = wornItemsByUser[player.UserId] or {}
	local wornById: { [number]: WornEntry } = {}
	for _, w in ipairs(worn) do
		wornById[w.id] = w
	end

	local seen: { [string]: boolean } = {}
	local function pushItem(id: number, itemType: string, fallbackName: string, assetTypeId: number)
		if id <= 0 then
			return
		end
		local k = itemType .. ":" .. tostring(id)
		if seen[k] then
			return
		end
		seen[k] = true
		local w = wornById[id]
		table.insert(out, {
			id = id,
			itemType = itemType,
			name = if w then w.name else (assetNameCache[id] or fallbackName),
			assetTypeId = if w and w.assetTypeId > 0 then w.assetTypeId else assetTypeId,
			price = if w then w.price else 0,
			isOriginal = (w == nil),
		})
	end

	-- Include tried-on bundles first
	for _, w in ipairs(worn) do
		if w.itemType == "Bundle" then
			pushItem(w.id, "Bundle", w.name, 0)
		end
	end

	if activeDesc then
		if activeDesc.Shirt > 0 then pushItem(activeDesc.Shirt, "Asset", "Shirt", 11) end
		if activeDesc.Pants > 0 then pushItem(activeDesc.Pants, "Asset", "Pants", 12) end
		if activeDesc.GraphicTShirt > 0 then pushItem(activeDesc.GraphicTShirt, "Asset", "T-Shirt", 2) end
		if activeDesc.Face > 0 then pushItem(activeDesc.Face, "Asset", "Face", 18) end
		local ok, accs = pcall(function()
			return activeDesc:GetAccessories(true)
		end)
		if ok and type(accs) == "table" then
			for _, a in ipairs(accs) do
				local aid = math.floor(tonumber(a.AssetId) or 0)
				if aid > 0 then
					local tId = ACC_ENUM_TO_ASSET_TYPE_ID[a.AccessoryType] or 8
					local label = if typeof(a.AccessoryType) == "EnumItem" then a.AccessoryType.Name else "Accessory"
					pushItem(aid, "Asset", label, tId)
				end
			end
		end
	end

	return out
end

local function syncWornState(player: Player, activeDesc: HumanoidDescription?)
	local list = wornItemsByUser[player.UserId] or {}
	local desc = activeDesc
	if not desc then
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum then
			local ok, d = pcall(function()
				return hum:GetAppliedDescription()
			end)
			if ok then
				desc = d
			end
		end
	end
	local currentOutfit = buildCurrentOutfitList(player, desc)
	Remotes.Get("AvatarCatalogAction"):FireClient(player, {
		kind = "WornSync",
		worn = list,
		currentOutfit = currentOutfit,
	})
end

local ANIM_ASSET_PROP_MAP: { [number]: string } = {
	[48] = "ClimbAnimation",
	[50] = "FallAnimation",
	[51] = "IdleAnimation",
	[52] = "JumpAnimation",
	[53] = "RunAnimation",
	[54] = "SwimAnimation",
	[55] = "WalkAnimation",
	[78] = "MoodAnimation",
}

local function applyBundleToDescription(desc: HumanoidDescription, bundleId: number): boolean
	local ok, details = pcall(function()
		return AssetService:GetBundleDetailsAsync(bundleId)
	end)
	if not ok or type(details) ~= "table" or type(details.Items) ~= "table" then
		return false
	end
	local appliedAny = false
	local outfitId: number? = nil
	for _, item in ipairs(details.Items) do
		if item.Type == "UserOutfit" and tonumber(item.Id) then
			outfitId = tonumber(item.Id)
			break
		end
	end
	if outfitId then
		local ok2, bDesc = pcall(function()
			return Players:GetHumanoidDescriptionFromOutfitId(outfitId :: number)
		end)
		if ok2 and bDesc then
			if bDesc.Head ~= 0 then desc.Head = bDesc.Head end
			if bDesc.Torso ~= 0 then desc.Torso = bDesc.Torso end
			if bDesc.LeftArm ~= 0 then desc.LeftArm = bDesc.LeftArm end
			if bDesc.RightArm ~= 0 then desc.RightArm = bDesc.RightArm end
			if bDesc.LeftLeg ~= 0 then desc.LeftLeg = bDesc.LeftLeg end
			if bDesc.RightLeg ~= 0 then desc.RightLeg = bDesc.RightLeg end
			if bDesc.Shirt ~= 0 then desc.Shirt = bDesc.Shirt end
			if bDesc.Pants ~= 0 then desc.Pants = bDesc.Pants end
			if bDesc.GraphicTShirt ~= 0 then desc.GraphicTShirt = bDesc.GraphicTShirt end
			if bDesc.Face ~= 0 then desc.Face = bDesc.Face end
			if bDesc.ClimbAnimation ~= 0 then desc.ClimbAnimation = bDesc.ClimbAnimation end
			if bDesc.FallAnimation ~= 0 then desc.FallAnimation = bDesc.FallAnimation end
			if bDesc.IdleAnimation ~= 0 then desc.IdleAnimation = bDesc.IdleAnimation end
			if bDesc.JumpAnimation ~= 0 then desc.JumpAnimation = bDesc.JumpAnimation end
			if bDesc.RunAnimation ~= 0 then desc.RunAnimation = bDesc.RunAnimation end
			if bDesc.SwimAnimation ~= 0 then desc.SwimAnimation = bDesc.SwimAnimation end
			if bDesc.WalkAnimation ~= 0 then desc.WalkAnimation = bDesc.WalkAnimation end
			if bDesc.MoodAnimation ~= 0 then desc.MoodAnimation = bDesc.MoodAnimation end
			local bAccs = bDesc:GetAccessories(true)
			if #bAccs > 0 then
				local curAccs = desc:GetAccessories(true)
				for _, a in ipairs(bAccs) do
					table.insert(curAccs, a)
				end
				desc:SetAccessories(curAccs, true)
			end
			appliedAny = true
		end
	end

	-- Animation Packs (BundleType == "AvatarAnimations") store individual animation Assets without a UserOutfit!
	for _, item in ipairs(details.Items) do
		if item.Type == "Asset" and tonumber(item.Id) then
			local aid = math.floor(tonumber(item.Id) :: number)
			local aTypeId = resolveServerAssetInfo(aid, 0)
			local animProp = ANIM_ASSET_PROP_MAP[aTypeId]
			if animProp then
				(desc :: any)[animProp] = aid
				appliedAny = true
			end
		end
	end

	return appliedAny
end

local function rebuildAndApplyWorn(player: Player): (boolean, HumanoidDescription?)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not hum then
		return false, nil
	end
	local orig = ensureOriginalDescription(player, hum)
	if not orig then
		return false, nil
	end
	local desc = orig:Clone()
	local removedOrig = removedOrigIdsByUser[player.UserId] or {}

	-- Strip any original avatar items explicitly removed by the player
	if desc.Shirt > 0 and removedOrig[desc.Shirt] then desc.Shirt = 0 end
	if desc.Pants > 0 and removedOrig[desc.Pants] then desc.Pants = 0 end
	if desc.GraphicTShirt > 0 and removedOrig[desc.GraphicTShirt] then desc.GraphicTShirt = 0 end
	if desc.Face > 0 and removedOrig[desc.Face] then desc.Face = 0 end

	local rawOrigAccs = desc:GetAccessories(true)
	local accs = {}
	for _, a in ipairs(rawOrigAccs) do
		local aid = math.floor(tonumber(a.AssetId) or 0)
		if aid > 0 and not removedOrig[aid] then
			table.insert(accs, a)
		end
	end

	local isR6 = (hum.RigType == Enum.HumanoidRigType.R6)
	local worn = wornItemsByUser[player.UserId] or {}
	for _, entry in ipairs(worn) do
		if entry.itemType == "Bundle" then
			desc:SetAccessories(accs, true)
			applyBundleToDescription(desc, entry.id)
			accs = desc:GetAccessories(true)
		else
			local tId = entry.assetTypeId
			if tId == 11 then
				desc.Shirt = entry.id
			elseif tId == 12 then
				desc.Pants = entry.id
			elseif tId == 2 then
				desc.GraphicTShirt = entry.id
			elseif tId == 18 then
				desc.Face = entry.id
			elseif tId == 17 then
				desc.Head = entry.id
			elseif ANIM_ASSET_PROP_MAP[tId] then
				if not isR6 then
					(desc :: any)[ANIM_ASSET_PROP_MAP[tId]] = entry.id
				end
			else
				local mapped = ACCESSORY_TYPE_MAP[tId]
				if mapped and (not isR6 or not mapped.isLayered) then
					-- Only Accessories may stack; Hair, Layered Tops, Layered Bottoms, Shoes replace existing items in that slot!
					if mapped.slotGroup ~= "Accessory" then
						for i = #accs, 1, -1 do
							local existingGroup = ACC_ENUM_TO_SLOT_GROUP[accs[i].AccessoryType]
							if existingGroup == mapped.slotGroup then
								table.remove(accs, i)
							end
						end
					end
					-- IMPORTANT: Roblox silently drops rigid accessories if `Order` is provided on IsLayered = false!
					if mapped.isLayered then
						table.insert(accs, {
							AssetId = entry.id,
							AccessoryType = mapped.accType,
							IsLayered = true,
							Order = 10,
						})
					else
						table.insert(accs, {
							AssetId = entry.id,
							AccessoryType = mapped.accType,
							IsLayered = false,
						})
					end
				end
			end
		end
	end

	pcall(function()
		desc:SetAccessories(accs, true)
	end)
	local ok, err = pcall(function()
		hum:ApplyDescription(desc)
	end)
	if not ok then
		warn("[AvatarCatalogService] ApplyDescription failed:", err)
		return false, nil
	end
	return true, desc
end

function AvatarCatalogService.Init()
	Players.PlayerRemoving:Connect(function(p)
		originalDescriptions[p.UserId] = nil
		wornItemsByUser[p.UserId] = nil
		removedOrigIdsByUser[p.UserId] = nil
		lastActionAt[p.UserId] = nil
	end)

	MarketplaceService.PromptPurchaseFinished:Connect(function(player: Player, assetId: number, isPurchased: boolean)
		if isPurchased and player and player.Parent then
			Remotes.Get("NotifyClient"):FireClient(
				player,
				"🎉 Purchase complete! Item added to your Roblox Avatar inventory!",
				Color3.fromRGB(84, 245, 148)
			)
		end
	end)

	MarketplaceService.PromptBundlePurchaseFinished:Connect(function(player: Player, bundleId: number, isPurchased: boolean)
		if isPurchased and player and player.Parent then
			Remotes.Get("NotifyClient"):FireClient(
				player,
				"🎉 Bundle purchased! Added to your Roblox Avatar inventory!",
				Color3.fromRGB(84, 245, 148)
			)
		end
	end)

	Remotes.Get("AvatarCatalogAction").OnServerEvent:Connect(function(player: Player, payload: any)
		if type(payload) ~= "table" then
			return
		end
		local now = os.clock()
		if lastActionAt[player.UserId] and (now - lastActionAt[player.UserId]) < 0.25 then
			return
		end
		lastActionAt[player.UserId] = now

		local action = tostring(payload.action or "")
		if action == "SyncWorn" then
			syncWornState(player, nil)
			return
		elseif action == "Reset" then
			wornItemsByUser[player.UserId] = {}
			removedOrigIdsByUser[player.UserId] = {}
			local _, appliedDesc = rebuildAndApplyWorn(player)
			syncWornState(player, appliedDesc)
			Remotes.Get("NotifyClient"):FireClient(player, "Avatar reset to your original outfit.", Color3.fromRGB(56, 189, 248))
			return
		elseif action == "RemoveCurrent" then
			local id = math.floor(tonumber(payload.id) or 0)
			if id <= 0 then
				return
			end
			local itemType = if tostring(payload.itemType) == "Bundle" then "Bundle" else "Asset"
			local list = wornItemsByUser[player.UserId]
			local removedFromWorn = false
			if list then
				for i = #list, 1, -1 do
					if list[i].id == id and list[i].itemType == itemType then
						table.remove(list, i)
						removedFromWorn = true
						break
					end
				end
			end
			if not removedFromWorn and itemType == "Asset" then
				local remMap = removedOrigIdsByUser[player.UserId]
				if not remMap then
					remMap = {}
					removedOrigIdsByUser[player.UserId] = remMap
				end
				remMap[id] = true
			end
			local ok, appliedDesc = rebuildAndApplyWorn(player)
			syncWornState(player, appliedDesc)
			if ok then
				Remotes.Get("NotifyClient"):FireClient(player, "Removed item from avatar preview", Color3.fromRGB(255, 196, 62))
			end
			return
		elseif action == "TryOn" then
			local id = math.floor(tonumber(payload.id) or 0)
			if id <= 0 then
				return
			end
			local itemType = if tostring(payload.itemType) == "Bundle" then "Bundle" else "Asset"
			local rawHint = math.floor(tonumber(payload.assetTypeId) or 0)
			local assetTypeId = 0
			local resolvedName = string.sub(tostring(payload.name or "Item"), 1, 60)
			if itemType == "Asset" then
				local rType, rName = resolveServerAssetInfo(id, rawHint)
				assetTypeId = rType
				if resolvedName == "Item" or resolvedName == "" then
					resolvedName = string.sub(rName, 1, 60)
				end
			end
			local price = math.max(0, math.floor(tonumber(payload.price) or 0))
			if itemType == "Asset" and assetTypeId == 0 then
				Remotes.Get("NotifyClient"):FireClient(player, "This item type cannot be tried on directly.", Color3.fromRGB(255, 196, 62))
				return
			end
			if itemType == "Asset" then
				local mappedCheck = ACCESSORY_TYPE_MAP[assetTypeId]
				local char = player.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if mappedCheck and mappedCheck.isLayered and hum and hum.RigType == Enum.HumanoidRigType.R6 then
					Remotes.Get("NotifyClient"):FireClient(
						player,
						"3D Layered Clothing only renders on R15 avatars! Classic Shirts, Pants & Accessories work on R6.",
						Color3.fromRGB(255, 196, 62)
					)
					return
				end
			end

			local list = wornItemsByUser[player.UserId]
			if not list then
				list = {}
				wornItemsByUser[player.UserId] = list
			end

			-- Toggle off if already wearing this exact tried-on item
			local removed = false
			for i = #list, 1, -1 do
				if list[i].id == id and list[i].itemType == itemType then
					table.remove(list, i)
					removed = true
					break
				end
			end

			if not removed then
				-- Non-accessory slots replace previous tried-on item in the same slot group (NO stacking for Hair/Clothing!)
				if itemType == "Asset" then
					local slotGroup = getSlotGroupForAssetTypeId(assetTypeId)
					if slotGroup ~= "Accessory" then
						for i = #list, 1, -1 do
							if list[i].itemType == "Asset" and getSlotGroupForAssetTypeId(list[i].assetTypeId) == slotGroup then
								table.remove(list, i)
							end
						end
					end
					-- If player had previously removed this exact original item, un-remove it
					local remMap = removedOrigIdsByUser[player.UserId]
					if remMap then
						remMap[id] = nil
					end
				end
				while #list >= 14 do
					table.remove(list, 1)
				end
				table.insert(list, {
					id = id,
					itemType = itemType,
					name = resolvedName,
					assetTypeId = assetTypeId,
					price = price,
				})
			end

			local ok, appliedDesc = rebuildAndApplyWorn(player)
			syncWornState(player, appliedDesc)
			if ok then
				Remotes.Get("NotifyClient"):FireClient(
					player,
					if removed then ("Removed " .. resolvedName) else ("Trying on: " .. resolvedName),
					if removed then Color3.fromRGB(255, 196, 62) else Color3.fromRGB(84, 245, 148)
				)
			end
		elseif action == "Buy" then
			local id = math.floor(tonumber(payload.id) or 0)
			if id <= 0 then
				return
			end
			local itemType = if tostring(payload.itemType) == "Bundle" then "Bundle" else "Asset"
			if itemType == "Bundle" then
				pcall(function()
					MarketplaceService:PromptBundlePurchase(player, id)
				end)
			else
				pcall(function()
					MarketplaceService:PromptPurchase(player, id)
				end)
			end
		end
	end)
end

return AvatarCatalogService
