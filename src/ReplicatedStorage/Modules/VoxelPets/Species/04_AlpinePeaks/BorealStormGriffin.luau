--!strict
-- BorealStormGriffin.luau (AlpinePeaks - Omega)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)
local StudVoxelModelBuilder = require(ReplicatedStorage.Modules.StudVoxelModelBuilder)

local Builder = StudVoxelModelBuilder.CreateSpeciesBuilder({
	speciesId = "BorealStormGriffin",
	topology = "Winged",
	mountOffset = Vector3.new(0, 0.55, 0.12),
	rootSize = Vector3.new(2.2, 2.4, 2.8),
	primaryColor = Color3.fromRGB(106, 166, 224),
	accentColor = Color3.fromRGB(66, 245, 255),
	secondaryColor = Color3.fromRGB(237, 246, 255),
})

local BorealStormGriffin = {
	Id = "BorealStormGriffin",
	DisplayName = "Boreal Storm Griffin",
	Archetype = "WingedDrake" :: RigCore.ArchetypeId,
	VisualStyle = "BlenderMesh",
	DefaultScale = 1.15,
	AccentColor = Color3.fromRGB(66, 245, 255),
	CameraHeightOffset = 0.65,
	CameraDistMult = 1.35,
	Builder = Builder,
}

function BorealStormGriffin.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	return Builder.PopulateVoxelModel(model, s, ctx, isStatic, isStatic)
end

function BorealStormGriffin.StepRig(model: Model, mode: RigCore.AnimMode, now: number, phase: number?)
	Builder.StepRig(model, mode, now, phase)
end

return BorealStormGriffin
