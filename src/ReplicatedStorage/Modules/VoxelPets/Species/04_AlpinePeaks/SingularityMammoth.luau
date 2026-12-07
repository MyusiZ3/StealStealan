--!strict
-- SingularityMammoth.luau (AlpinePeaks - Singularity)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)
local StudVoxelModelBuilder = require(ReplicatedStorage.Modules.StudVoxelModelBuilder)

local Builder = StudVoxelModelBuilder.CreateSpeciesBuilder({
	speciesId = "SingularityMammoth",
	topology = "Mammoth",
	mountOffset = Vector3.new(0, 0.85, 0.25),
	rootSize = Vector3.new(2.4, 2.8, 3.4),
	primaryColor = Color3.fromRGB(39, 48, 77),
	accentColor = Color3.fromRGB(54, 244, 255),
	secondaryColor = Color3.fromRGB(181, 100, 255),
})

local SingularityMammoth = {
	Id = "SingularityMammoth",
	DisplayName = "Glacial Void Mammoth",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	VisualStyle = "BlenderMesh",
	DefaultScale = 1.18,
	AccentColor = Color3.fromRGB(181, 100, 255),
	CameraHeightOffset = 0.75,
	CameraDistMult = 1.35,
	Builder = Builder,
}

function SingularityMammoth.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	return Builder.PopulateVoxelModel(model, s, ctx, isStatic, isStatic)
end

function SingularityMammoth.StepRig(model: Model, mode: RigCore.AnimMode, now: number, phase: number?)
	Builder.StepRig(model, mode, now, phase)
end

return SingularityMammoth
