--!strict
-- CrystalWolf.luau
-- Singularity-rarity Astral Crystal Wolf species (Blender Stud-Voxel EditableMesh + glowing cyan runes, gold celestial star & 8-bone quadruped animation).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)
local Builder = require(ReplicatedStorage.Modules.CrystalWolfBuilder)

local CrystalWolf = {
	Id = "CrystalWolf",
	DisplayName = "Astral Crystal Wolf",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	VisualStyle = "BlenderMesh",
	DefaultScale = 1.15,
	AccentColor = Color3.fromRGB(132, 108, 255),
	CameraHeightOffset = 0.55,
	CameraDistMult = 1.25,
}

function CrystalWolf.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	return Builder.PopulateVoxelModel(model, s, ctx, isStatic, isStatic)
end

function CrystalWolf.StepRig(model: Model, mode: RigCore.AnimMode, now: number, phase: number?)
	Builder.StepRig(model, mode, now, phase)
end

return CrystalWolf
