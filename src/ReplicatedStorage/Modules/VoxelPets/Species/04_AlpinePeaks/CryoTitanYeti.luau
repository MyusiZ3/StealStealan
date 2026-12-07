--!strict
-- CryoTitanYeti.luau (AlpinePeaks - Omega)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)
local StudVoxelModelBuilder = require(ReplicatedStorage.Modules.StudVoxelModelBuilder)

local Builder = StudVoxelModelBuilder.CreateSpeciesBuilder({
	speciesId = "CryoTitanYeti",
	topology = "Biped",
	mountOffset = Vector3.new(0, 1.35, 0.35),
	rootSize = Vector3.new(2.4, 3.2, 2.2),
	primaryColor = Color3.fromRGB(143, 182, 222),
	accentColor = Color3.fromRGB(56, 244, 255),
	secondaryColor = Color3.fromRGB(238, 246, 255),
})

local CryoTitanYeti = {
	Id = "CryoTitanYeti",
	DisplayName = "Absolute Zero Yeti",
	Archetype = "CataclysmColossus" :: RigCore.ArchetypeId,
	VisualStyle = "BlenderMesh",
	DefaultScale = 1.15,
	AccentColor = Color3.fromRGB(56, 244, 255),
	CameraHeightOffset = 0.85,
	CameraDistMult = 1.32,
	Builder = Builder,
}

function CryoTitanYeti.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	return Builder.PopulateVoxelModel(model, s, ctx, isStatic, isStatic)
end

function CryoTitanYeti.StepRig(model: Model, mode: RigCore.AnimMode, now: number, phase: number?)
	Builder.StepRig(model, mode, now, phase)
end

return CryoTitanYeti
