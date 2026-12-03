--!strict
-- AncientCelestialGuardian.luau
-- Primordial-rarity Ancient Celestial Guardian dragon species (Blender EditableMesh + custom 7-state animation & VFX).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)
local Builder = require(ReplicatedStorage.Modules.AncientCelestialGuardianBuilder)

local AncientCelestialGuardian = {
	Id = "AncientCelestialGuardian",
	DisplayName = "Ancient Celestial Guardian",
	Archetype = "WingedDrake" :: RigCore.ArchetypeId,
	VisualStyle = "BlenderMesh",
	DefaultScale = 1.05,
	AccentColor = Color3.fromRGB(224, 72, 255),
}

function AncientCelestialGuardian.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	return Builder.PopulateVoxelModel(model, s, ctx, isStatic, isStatic)
end

function AncientCelestialGuardian.StepRig(model: Model, mode: RigCore.AnimMode, now: number, phase: number?)
	Builder.StepRig(model, mode, now, phase)
end

return AncientCelestialGuardian
