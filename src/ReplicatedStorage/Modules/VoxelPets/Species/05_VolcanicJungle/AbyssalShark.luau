--!strict
-- AbyssalShark.luau
-- Singularity-rarity Abyssal Shark species (Blender Stud-Voxel EditableMesh + bioluminescent Neon glow & 7-state swimming animation).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)
local Builder = require(ReplicatedStorage.Modules.AbyssalSharkBuilder)

local AbyssalShark = {
	Id = "AbyssalShark",
	DisplayName = "Abyssal Shark",
	Archetype = "AquaticPlesiosaur" :: RigCore.ArchetypeId,
	VisualStyle = "BlenderMesh",
	DefaultScale = 1.18,
	AccentColor = Color3.fromRGB(46, 242, 255),
	CameraHeightOffset = 0.25,
	CameraDistMult = 1.15,
}

function AbyssalShark.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	return Builder.PopulateVoxelModel(model, s, ctx, isStatic, isStatic)
end

function AbyssalShark.StepRig(model: Model, mode: RigCore.AnimMode, now: number, phase: number?)
	Builder.StepRig(model, mode, now, phase)
end

return AbyssalShark
