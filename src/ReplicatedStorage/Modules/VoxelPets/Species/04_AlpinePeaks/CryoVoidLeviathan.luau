--!strict
-- CryoVoidLeviathan.luau (AlpinePeaks - Singularity)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)
local StudVoxelModelBuilder = require(ReplicatedStorage.Modules.StudVoxelModelBuilder)

local Builder = StudVoxelModelBuilder.CreateSpeciesBuilder({
	speciesId = "CryoVoidLeviathan",
	topology = "Leviathan",
	mountOffset = Vector3.new(0, 0.65, 0.15),
	rootSize = Vector3.new(2.0, 2.2, 3.4),
	primaryColor = Color3.fromRGB(30, 58, 110),
	accentColor = Color3.fromRGB(54, 244, 255),
	secondaryColor = Color3.fromRGB(192, 104, 255),
})

local CryoVoidLeviathan = {
	Id = "CryoVoidLeviathan",
	DisplayName = "Cryo Void Leviathan",
	Archetype = "AquaticPlesiosaur" :: RigCore.ArchetypeId,
	VisualStyle = "BlenderMesh",
	DefaultScale = 1.18,
	AccentColor = Color3.fromRGB(54, 244, 255),
	CameraHeightOffset = 0.45,
	CameraDistMult = 1.32,
	Builder = Builder,
}

function CryoVoidLeviathan.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	return Builder.PopulateVoxelModel(model, s, ctx, isStatic, isStatic)
end

function CryoVoidLeviathan.StepRig(model: Model, mode: RigCore.AnimMode, now: number, phase: number?)
	Builder.StepRig(model, mode, now, phase)
end

return CryoVoidLeviathan
