--!strict
-- CelestialFrostFenrir.luau (AlpinePeaks - Singularity)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)
local StudVoxelModelBuilder = require(ReplicatedStorage.Modules.StudVoxelModelBuilder)

local Builder = StudVoxelModelBuilder.CreateSpeciesBuilder({
	speciesId = "CelestialFrostFenrir",
	topology = "Quadruped",
	mountOffset = Vector3.new(0, 0.42, 0.14),
	rootSize = Vector3.new(2.2, 2.4, 3.2),
	primaryColor = Color3.fromRGB(54, 70, 130),
	accentColor = Color3.fromRGB(60, 245, 255),
	secondaryColor = Color3.fromRGB(255, 104, 214),
})

local CelestialFrostFenrir = {
	Id = "CelestialFrostFenrir",
	DisplayName = "Celestial Frost Fenrir",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	VisualStyle = "BlenderMesh",
	DefaultScale = 1.18,
	AccentColor = Color3.fromRGB(60, 245, 255),
	CameraHeightOffset = 0.62,
	CameraDistMult = 1.32,
	Builder = Builder,
}

function CelestialFrostFenrir.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	return Builder.PopulateVoxelModel(model, s, ctx, isStatic, isStatic)
end

function CelestialFrostFenrir.StepRig(model: Model, mode: RigCore.AnimMode, now: number, phase: number?)
	Builder.StepRig(model, mode, now, phase)
end

return CelestialFrostFenrir
