--!strict
-- VoxelPets/init.luau
-- Registry & public entry point for modular 1-file-per-pet Voxel 3D Rigs,
-- KeyframeSequence AnimSaves, 60 FPS procedural animation, and geometry validation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)

local RigCore = require(script.RigCore)
local AnimArchetypes = require(script.AnimArchetypes)
local VFXPresets = require(script.VFXPresets)
local Validator = require(script.Validator)

local VoxelPets = {}

export type AnimMode = RigCore.AnimMode
export type ArchetypeId = RigCore.ArchetypeId
export type SpeciesModule = RigCore.SpeciesModule
export type InspectResult = Validator.InspectResult

type MotorCacheEntry = {
	motor: Motor6D,
	baseC0: CFrame,
}

local BIOME_ORDER_MAP: { [string]: number } = {}
for _, b in ipairs(BiomeConfig) do
	BIOME_ORDER_MAP[b.id] = b.order or 99
end

local registry: { [string]: SpeciesModule } = {}
local orderedIds: { string } = {}

local function loadSpeciesRegistry()
	local speciesFolder = script:FindFirstChild("Species")
	if not speciesFolder then
		return
	end

	for _, desc in ipairs(speciesFolder:GetDescendants()) do
		if desc:IsA("ModuleScript") and string.sub(desc.Name, 1, 1) ~= "_" then
			local ok, mod = pcall(require, desc)
			if ok and type(mod) == "table" and type(mod.Id) == "string" and type(mod.Build) == "function" then
				registry[mod.Id] = mod :: SpeciesModule
			else
				warn("[VoxelPets] Failed to load species module:", desc.Name, mod)
			end
		end
	end

	for id in pairs(registry) do
		table.insert(orderedIds, id)
	end

	table.sort(orderedIds, function(a, b)
		local ma = registry[a]
		local mb = registry[b]
		local stA = if ma and ma.StagingSlot then ma.StagingSlot else 0
		local stB = if mb and mb.StagingSlot then mb.StagingSlot else 0
		if (stA > 0) ~= (stB > 0) then
			return stA == 0 -- Assigned biome species first, staging candidates after
		end
		if stA > 0 and stB > 0 then
			if stA ~= stB then
				return stA < stB
			end
			local styA = if ma and ma.VisualStyle == "Realistic" then 2 else 1
			local styB = if mb and mb.VisualStyle == "Realistic" then 2 else 1
			if styA ~= styB then
				return styA < styB
			end
			return a < b
		end

		local sa = AnimalConfig.GetById(a)
		local sb = AnimalConfig.GetById(b)
		local ba = if sa then (BIOME_ORDER_MAP[sa.biomeId] or 99) else 99
		local bb = if sb then (BIOME_ORDER_MAP[sb.biomeId] or 99) else 99
		if ba ~= bb then
			return ba < bb
		end
		local ra = if sa then GameConfig.GetRarityTier(sa.rarity) else 99
		local rb = if sb then GameConfig.GetRarityTier(sb.rarity) else 99
		if ra ~= rb then
			return ra < rb
		end
		local ia = if sa then sa.indexNumber else 999
		local ib = if sb then sb.indexNumber else 999
		if ia ~= ib then
			return ia < ib
		end
		return a < b
	end)

	-- Register legacy staging/alias IDs after building orderedIds so aliases resolve without duplicating UI/lineup entries
	local loadedMods: { SpeciesModule } = {}
	for _, id in ipairs(orderedIds) do
		local m = registry[id]
		if m then
			table.insert(loadedMods, m)
		end
	end
	for _, m in ipairs(loadedMods) do
		if m.Aliases then
			for _, aliasId in ipairs(m.Aliases) do
				if not registry[aliasId] then
					registry[aliasId] = m
				end
			end
		end
	end
end

loadSpeciesRegistry()

export type StagingPair = {
	slot: number,
	baseId: string,
	voxelId: string?,
	realisticId: string?,
}

function VoxelPets.GetSpeciesIds(): { string }
	return table.clone(orderedIds)
end

function VoxelPets.GetStagingPairs(): { StagingPair }
	local bySlot: { [number]: StagingPair } = {}
	local slots: { number } = {}
	for _, id in ipairs(orderedIds) do
		local m = registry[id]
		if m and m.StagingSlot and m.StagingSlot > 0 then
			local sl = m.StagingSlot
			local entry = bySlot[sl]
			if not entry then
				entry = {
					slot = sl,
					baseId = m.BaseConceptId or id,
					voxelId = nil,
					realisticId = nil,
				}
				bySlot[sl] = entry
				table.insert(slots, sl)
			end
			if m.VisualStyle == "Realistic" then
				entry.realisticId = id
			else
				entry.voxelId = id
			end
		end
	end
	table.sort(slots)
	local out: { StagingPair } = {}
	for _, sl in ipairs(slots) do
		table.insert(out, bySlot[sl])
	end
	return out
end

local normalizedSpeciesScales: { [string]: number } = {}

function VoxelPets.GetSpeciesModule(speciesId: string): SpeciesModule?
	return registry[speciesId]
end

-- Returns an effective 1.0x species scale so tiny critters at Normal size still read as a proper pet (~2.25u+ tall).
function VoxelPets.GetNormalizedSpeciesScale(speciesId: string): number
	local cached = normalizedSpeciesScales[speciesId]
	if cached then
		return cached
	end
	local mod = registry[speciesId]
	local baseScale = if mod and mod.DefaultScale then mod.DefaultScale else 1.0
	if mod and (RunService:IsClient() or not RunService:IsRunning()) then
		local ok, normScale = pcall(function()
			local probe = VoxelPets.Build(mod.Id, baseScale, "None", true, false)
			local _, sz = probe:GetBoundingBox()
			probe:Destroy()
			local minPresence = math.max(sz.Y, math.max(sz.X, sz.Z) * 0.52)
			local boost = 1.0
			if sz.Y > 0.05 and sz.Y < 2.25 then
				boost = math.max(boost, 2.25 / sz.Y)
			end
			if minPresence > 0.05 and minPresence < 2.85 then
				boost = math.max(boost, 2.85 / minPresence)
			end
			boost = math.clamp(boost, 1.0, 2.35)
			return baseScale * boost
		end)
		if ok and type(normScale) == "number" and normScale > 0 then
			normalizedSpeciesScales[speciesId] = normScale
			return normScale
		end
	end
	normalizedSpeciesScales[speciesId] = baseScale
	return baseScale
end

function VoxelPets.IsVoxelRigSpecies(speciesId: string): boolean
	return registry[speciesId] ~= nil
end

function VoxelPets.IsFantasyVoxelSpecies(speciesId: string): boolean
	return registry[speciesId] ~= nil
end

function VoxelPets.EnsureMeshTemplatesLoaded()
	for _, id in ipairs(orderedIds) do
		local mod = registry[id]
		if mod and mod.MeshParts and #mod.MeshParts > 0 then
			RigCore.EnsureSpeciesMeshTemplates(mod)
		end
	end
end

local BAKED_TEMPLATE_CAP = 96
local bakedWorldTemplates: { [string]: Model } = {}
local bakedTemplateOrder: { string } = {}

local function storeBakedTemplate(key: string, tpl: Model)
	if bakedWorldTemplates[key] then
		return
	end
	if #bakedTemplateOrder >= BAKED_TEMPLATE_CAP then
		local oldest = table.remove(bakedTemplateOrder, 1)
		if oldest and bakedWorldTemplates[oldest] then
			bakedWorldTemplates[oldest]:Destroy()
			bakedWorldTemplates[oldest] = nil
		end
	end
	bakedWorldTemplates[key] = tpl
	table.insert(bakedTemplateOrder, key)
end

local function buildFreshSpeciesModel(mod: SpeciesModule, s: number, mut: Types.AnimalMutation, isStatic: boolean, includeAnimSaves: boolean?): Model
	local spec = AnimalConfig.GetById(mod.Id)
	local ctx = RigCore.MakeMutContext(mut)

	local model = Instance.new("Model")
	model.Name = "Animal_" .. mod.Id
	model:SetAttribute("SpeciesId", mod.Id)
	model:SetAttribute("Mutation", mut)
	model:SetAttribute("SizeRatio", s)
	model:SetAttribute("VoxelRig", true)
	model:SetAttribute("Archetype", mod.Archetype)
	model:SetAttribute("VisualStyle", mod.VisualStyle or "Voxel")
	if spec then
		model:SetAttribute("Rarity", spec.rarity)
	end

	local session = mod.Build(s, ctx, isStatic, model)
	model.WorldPivot = CFrame.new(0, 0, 0)

	if mut == "Rainbow" and #session.RainbowParts > 0 then
		for _, rp in ipairs(session.RainbowParts) do
			rp:SetAttribute("RainbowTarget", true)
		end
	end

	if not isStatic then
		VFXPresets.AttachMutationVFX(model, s, mut)

		if includeAnimSaves == true then
			local animCtrl = Instance.new("AnimationController")
			animCtrl.Name = "AnimationController"
			animCtrl.Parent = model
			local animator = Instance.new("Animator")
			animator.Parent = animCtrl
			AnimArchetypes.PopulateAnimSaves(model, session.BoneSet, s, mod.Archetype)
		end
	end

	return model
end

function VoxelPets.Build(speciesId: string, sizeRatio: number, mutation: Types.AnimalMutation?, lowVFX: boolean?, includeAnimSaves: boolean?): Model
	local mod = registry[speciesId] or registry[orderedIds[1]]
	assert(mod, "[VoxelPets] No registered species available for: " .. tostring(speciesId))

	local mut: Types.AnimalMutation = (mutation or "None") :: Types.AnimalMutation
	local s = math.clamp(sizeRatio or 1.0, 0.42, 50.0)
	local isStatic = (lowVFX == true)

	-- Client-side baked template cache: build canonical 1.0x rig once, then fast C++ Clone() + ScaleTo(s)
	-- Skip Blender EditableMesh species (already use their own EditableMesh template) and AnimSaves builds.
	local canBake = RunService:IsClient()
		and mod.VisualStyle ~= "BlenderMesh"
		and mod.Id ~= "AncientCelestialGuardian"
		and mod.Id ~= "AbyssalShark"
		and mod.Id ~= "CrystalWolf"
		and includeAnimSaves ~= true
	if canBake then
		local key = mod.Id .. "|" .. mut .. "|" .. (if isStatic then "S" else "D")
		local tpl = bakedWorldTemplates[key]
		if not tpl then
			tpl = buildFreshSpeciesModel(mod, 1.0, mut, isStatic, false)
			tpl:SetAttribute("BakedTemplate", true)
			storeBakedTemplate(key, tpl)
		end
		local cloned = tpl:Clone()
		cloned:SetAttribute("SizeRatio", s)
		if math.abs(s - 1.0) > 0.001 then
			cloned:ScaleTo(s)
		end
		return cloned
	end

	return buildFreshSpeciesModel(mod, s, mut, isStatic, includeAnimSaves)
end

type CachedRigState = {
	joints: { [string]: MotorCacheEntry },
	sizeRatio: number,
	archetype: ArchetypeId,
	lastAppliedScale: number,
}

local cachedRigStates: { [Model]: CachedRigState } = setmetatable({}, { __mode = "k" }) :: any

local function resolveArchetype(model: Model): ArchetypeId
	local archAttr = model:GetAttribute("Archetype")
	if
		archAttr == "WingedDrake"
		or archAttr == "QuadrupedFeline"
		or archAttr == "QuadrupedBeast"
		or archAttr == "EasternSerpent"
		or archAttr == "ArachnidScorpion"
		or archAttr == "AquaticPlesiosaur"
		or archAttr == "CataclysmColossus"
	then
		return archAttr :: ArchetypeId
	end
	local spId = tostring(model:GetAttribute("SpeciesId") or "")
	local mod = registry[spId]
	return if mod then mod.Archetype elseif spId == "CelestiaStarCat" then "QuadrupedFeline" else "WingedDrake"
end

local function getRigState(model: Model): CachedRigState
	local cached = cachedRigStates[model]
	if cached then
		return cached
	end
	local map: { [string]: MotorCacheEntry } = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Motor6D") then
			local baseAttr = desc:GetAttribute("BaseC0")
			local baseCF = if typeof(baseAttr) == "CFrame" then baseAttr else desc.C0
			map[desc.Name] = { motor = desc, baseC0 = baseCF }
		end
	end
	local st: CachedRigState = {
		joints = map,
		sizeRatio = if model:GetAttribute("BakedTemplate") == true then 1.0 else (tonumber(model:GetAttribute("SizeRatio")) or 1.0),
		archetype = resolveArchetype(model),
		lastAppliedScale = -1,
	}
	cachedRigStates[model] = st
	return st
end

local function scaleCFramePos(cf: CFrame, factor: number): CFrame
	if math.abs(factor - 1) < 0.001 then
		return cf
	end
	return CFrame.new(cf.Position * factor) * cf.Rotation
end

local IDENTITY_CF = CFrame.identity

function VoxelPets.ResetRig(model: Model)
	if not model or not model.Parent then
		return
	end
	local modelScale = model:GetScale()
	local st = getRigState(model)
	st.lastAppliedScale = modelScale
	for _, entry in pairs(st.joints) do
		if entry.motor.Parent then
			entry.motor.C0 = scaleCFramePos(entry.baseC0, modelScale)
			entry.motor.Transform = IDENTITY_CF
		end
	end
end

function VoxelPets.StepRig(model: Model, mode: AnimMode, now: number, phase: number?)
	if not model or not model.Parent then
		return
	end
	local spId = model:GetAttribute("SpeciesId")
	if type(spId) == "string" then
		local spMod = registry[spId]
		if spMod and type((spMod :: any).StepRig) == "function" then
			(spMod :: any).StepRig(model, mode, now, phase)
			return
		end
	end
	local st = getRigState(model)
	local modelScale = model:GetScale()
	local effScale = st.sizeRatio * modelScale
	local archetype = st.archetype

	local ph = phase or 0
	local freq: number
	if archetype == "CataclysmColossus" then
		freq = if mode == "Ride"
			then 8.2
			elseif mode == "Walk" then 5.4
			elseif mode == "Fly" then 3.2
			elseif mode == "HappyJump" then 5.2
			elseif mode == "Roar" then 3.0
			elseif mode == "Sit" then 1.6
			elseif mode == "Sleep" then 1.0
			elseif mode == "Dizzy" then 2.4
			elseif mode == "StressTest" then 2.0
			else 1.85
	else
		freq = if mode == "Ride"
			then 11.5
			elseif mode == "Walk" then 7.8
			elseif mode == "Fly" then 4.2
			elseif mode == "HappyJump" then 6.2
			elseif mode == "Roar" then 3.6
			elseif mode == "Sit" then 1.9
			elseif mode == "Sleep" then 1.15
			elseif mode == "Dizzy" then 3.2
			elseif mode == "StressTest" then 2.2
			else 2.6
	end
	local u = now * freq + ph

	local deltas = AnimArchetypes.SamplePoseDeltas(mode, u, effScale, archetype)
	local joints = st.joints

	local heldOverhead = (model:GetAttribute("_HeldOverhead") == true)
	local scaleChanged = math.abs(modelScale - st.lastAppliedScale) >= 0.001
	st.lastAppliedScale = modelScale
	for jName, entry in pairs(joints) do
		local m = entry.motor
		if m.Parent then
			local d = deltas[jName]
			local baseScaled = scaleCFramePos(entry.baseC0, modelScale)
			if heldOverhead then
				if scaleChanged or m.C0 ~= baseScaled then
					m.C0 = baseScaled
				end
				m.Transform = d or IDENTITY_CF
			else
				if d ~= nil or scaleChanged or m.C0 ~= baseScaled then
					m.C0 = if d then (baseScaled * d) else baseScaled
				end
				if m.Transform ~= IDENTITY_CF then
					m.Transform = IDENTITY_CF
				end
			end
		end
	end
end

function VoxelPets.InspectModel(model: Model): InspectResult
	return Validator.InspectModel(model)
end

return VoxelPets
