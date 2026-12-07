--!strict
-- PermafrostTortoise.luau (AlpinePeaks - Omega)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)
local StudVoxelModelBuilder = require(ReplicatedStorage.Modules.StudVoxelModelBuilder)

local Builder = StudVoxelModelBuilder.CreateSpeciesBuilder({
	speciesId = "PermafrostTortoise",
	topology = "Quadruped",
	mountOffset = Vector3.new(0, 1.45, 0.0),
	rootSize = Vector3.new(2.6, 2.2, 3.0),
	primaryColor = Color3.fromRGB(54, 67, 92),
	accentColor = Color3.fromRGB(56, 244, 255),
	secondaryColor = Color3.fromRGB(200, 237, 255),
})

local PermafrostTortoise = {
	Id = "PermafrostTortoise",
	DisplayName = "Permafrost Frost-Shell",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	VisualStyle = "BlenderMesh",
	DefaultScale = 1.15,
	AccentColor = Color3.fromRGB(56, 244, 255),
	CameraHeightOffset = 0.65,
	CameraDistMult = 1.32,
	Builder = Builder,
}

function PermafrostTortoise.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	return Builder.PopulateVoxelModel(model, s, ctx, isStatic, isStatic)
end

function PermafrostTortoise.StepRig(model: Model, mode: RigCore.AnimMode, now: number, phase: number?)
	Builder.StepRig(model, mode, now, phase)
end

return PermafrostTortoise
