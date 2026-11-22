--!strict
-- BlizzardGriffin.luau
-- Reference 3: Glacier Crest Whale — Deep-Ocean Cerulean Leviathan Whale with Ribbed Lavender Belly,
-- Pale Ivory Branching Head Horns, Crimson Eyes, Dark Slate Dorsal Fins & Swept Pectoral Flippers.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_OCEAN = Color3.fromRGB(36, 138, 214)
local C_DEEP_BLUE = Color3.fromRGB(20, 76, 152)
local C_SKY_HI = Color3.fromRGB(82, 182, 242)
local C_FIN_SLATE = Color3.fromRGB(48, 66, 94)
local C_FIN_LIGHT = Color3.fromRGB(118, 138, 166)
local C_BELLY = Color3.fromRGB(232, 224, 242)
local C_BELLY_RIB = Color3.fromRGB(182, 174, 206)
local C_BONE = Color3.fromRGB(234, 230, 222)
local C_CRIMSON = Color3.fromRGB(224, 48, 76)
local C_EYE_DARK = Color3.fromRGB(22, 14, 26)
local C_AQUA = Color3.fromRGB(96, 228, 255)

local BlizzardGriffin = {
	Id = "BlizzardGriffin",
	DisplayName = "Glacier Crest Whale",
	Archetype = "EasternSerpent" :: RigCore.ArchetypeId,
	VisualStyle = "Voxel" :: "Voxel",
	DefaultScale = 1.34,
	AccentColor = C_OCEAN,
}

function BlizzardGriffin.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.58, 1.32, 2.50), C_OCEAN)

	-- 1. BROAD STREAMLINED WHALE TORSO (Hub Y = 0.72 -> belly keel bottom = 0.72 - 0.56 - 0.16 = 0.00)
	local torsoVoxels: { VoxelSpec } = {
		{ p = { 0, 0.14, -0.06 }, sz = { 1.48, 1.06, 2.26 }, c = C_OCEAN, tint = "primary" },
		{ p = { 0, 0.54, -0.14 }, sz = { 1.18, 0.36, 1.88 }, c = C_SKY_HI, tint = "primary" },
		-- Broad pale lavender-white whale belly keel
		{ p = { 0, -0.56, -0.10 }, sz = { 1.24, 0.32, 1.98 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, -0.34, -0.16 }, sz = { 1.38, 0.24, 2.08 }, c = C_BELLY, tint = "secondary" },
	}
	-- Subtle whale ventral rib grooves along sides of belly
	for i = 0, 3 do
		table.insert(torsoVoxels, {
			p = { 0, -0.46, -0.82 + i * 0.48 },
			sz = { 1.30, 0.08, 0.08 },
			c = C_BELLY_RIB,
			tint = "secondary",
		})
	end
	-- Signature Row of 4 Tall Swept-Back Dark Slate Dorsal Shark-Whale Fins
	for i = 0, 3 do
		local finH = 0.88 - i * 0.10
		local finZ = -0.68 + i * 0.54
		table.insert(torsoVoxels, {
			p = { 0, 0.88 - i * 0.06, finZ },
			sz = { 0.18, finH, 0.42 },
			c = C_FIN_SLATE,
			r = { -32, 0, 0 },
			tint = "secondary",
		})
		table.insert(torsoVoxels, {
			p = { 0, 0.78 - i * 0.06, finZ + 0.14 },
			sz = { 0.20, finH * 0.42, 0.18 },
			c = C_FIN_LIGHT,
			r = { -32, 0, 0 },
			tint = "keep",
		})
	end

	-- 2. STREAMLINED WHALE NECK BRIDGE
	local neckVoxels: { VoxelSpec } = {
		{ p = { 0, 0.08, 0.00 }, sz = { 1.26, 0.94, 0.88 }, c = C_OCEAN, tint = "primary" },
		{ p = { 0, -0.38, -0.06 }, sz = { 1.08, 0.36, 0.82 }, c = C_BELLY, tint = "secondary" },
	}

	-- 3. EXPRESSIVE WHALE-LEVIATHAN HEAD WITH CRIMSON EYES, NOSE HORN & IVORY HORNS
	local headVoxels: { VoxelSpec } = {
		{ p = { 0, 0.12, -0.06 }, sz = { 1.18, 0.78, 1.06 }, c = C_OCEAN, tint = "primary" },
		{ p = { 0, 0.04, -0.76 }, sz = { 0.88, 0.52, 0.62 }, c = C_SKY_HI, tint = "primary" },
		-- Curved pale whale jaw & chin
		{ p = { 0, -0.28, -0.44 }, sz = { 1.02, 0.34, 1.14 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, -0.22, -0.96 }, sz = { 0.72, 0.22, 0.34 }, c = C_BELLY, tint = "secondary" },
		-- Small blue snout horn + crown fin
		{ p = { 0, 0.34, -0.94 }, sz = { 0.16, 0.28, 0.22 }, c = C_OCEAN, r = { 34, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.66, 0.08 }, sz = { 0.16, 0.64, 0.44 }, c = C_OCEAN, r = { -26, 0, 0 }, tint = "primary" },
	}
	for _, side in ipairs({ -1, 1 }) do
		-- Vivid crimson-red eyes + pale cheek spots
		table.insert(headVoxels, { p = { side * 0.58, 0.06, -0.46 }, sz = { 0.10, 0.22, 0.28 }, c = C_EYE_DARK, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.61, 0.06, -0.46 }, sz = { 0.08, 0.16, 0.20 }, c = C_CRIMSON, m = Enum.Material.Neon, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.64, 0.10, -0.51 }, sz = { 0.06, 0.05, 0.05 }, c = C_BONE, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.56, -0.10, -0.14 }, sz = { 0.10, 0.14, 0.24 }, c = C_BONE, tint = "keep" })
		-- Pale ivory branching front & rear head horns (Reference 3 iconic antlers)
		table.insert(headVoxels, { p = { side * 0.34, 0.62, -0.34 }, sz = { 0.14, 0.60, 0.16 }, c = C_BONE, r = { 18, 0, side * -14 }, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.44, 0.72, 0.18 }, sz = { 0.16, 0.84, 0.18 }, c = C_BONE, r = { -26, 0, side * -18 }, tint = "keep" })
	end

	-- 4. ARMORED SLATE EAR/CHEEK FIN PLATES (EarL / EarR)
	local function makeCheekFin(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.14, 0.02, 0.14 }, sz = { 0.20, 0.34, 0.54 }, c = C_FIN_SLATE, r = { 8, side * -20, side * -14 }, tint = "secondary" },
			{ p = { side * 0.18, 0.04, 0.36 }, sz = { 0.12, 0.20, 0.32 }, c = C_DEEP_BLUE, r = { 12, side * -28, side * -18 }, tint = "primary" },
		}
	end

	-- 5. SWEPT LAYERED PECTORAL FLIPPERS (LegFL/FR) & PELVIC FINLETS (LegBL/BR)
	local function makePectoralFlipper(side: number): { VoxelSpec }
		return {
			-- Main sleek blue whale flipper
			{ p = { side * 0.48, 0.02, 0.18 }, sz = { 1.06, 0.20, 0.52 }, c = C_OCEAN, r = { 0, side * -32, side * 12 }, tint = "primary" },
			{ p = { side * 0.82, 0.06, 0.40 }, sz = { 0.56, 0.14, 0.32 }, c = C_SKY_HI, r = { 0, side * -40, side * 10 }, tint = "primary" },
			-- Secondary lower finlet just beneath pectoral flipper
			{ p = { side * 0.34, -0.18, 0.28 }, sz = { 0.62, 0.12, 0.28 }, c = C_DEEP_BLUE, r = { 0, side * -38, side * 18 }, tint = "primary" },
		}
	end

	local function makePelvicFin(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.28, -0.04, 0.16 }, sz = { 0.58, 0.14, 0.36 }, c = C_DEEP_BLUE, r = { 0, side * -34, side * 16 }, tint = "primary" },
		}
	end

	-- 6. CURVING TAPERED LEVIATHAN TAIL & DARK SCALLOPED FLUKE
	local tail1Voxels: { VoxelSpec } = {
		{ p = { 0, 0.02, 0.42 }, sz = { 0.96, 0.78, 1.04 }, c = C_OCEAN, tint = "primary" },
		{ p = { 0, -0.32, 0.42 }, sz = { 0.74, 0.24, 0.96 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, 0.52, 0.48 }, sz = { 0.16, 0.48, 0.34 }, c = C_FIN_SLATE, r = { -34, 0, 0 }, tint = "secondary" },
	}
	local tail2Voxels: { VoxelSpec } = {
		{ p = { 0, 0.00, 0.42 }, sz = { 0.64, 0.54, 0.98 }, c = C_DEEP_BLUE, tint = "primary" },
		{ p = { 0, -0.22, 0.42 }, sz = { 0.46, 0.18, 0.90 }, c = C_BELLY_RIB, tint = "secondary" },
		{ p = { 0, 0.36, 0.44 }, sz = { 0.14, 0.34, 0.28 }, c = C_FIN_SLATE, r = { -32, 0, 0 }, tint = "secondary" },
	}
	local tail3Voxels: { VoxelSpec } = {
		{ p = { 0, 0.00, 0.34 }, sz = { 0.36, 0.32, 0.84 }, c = C_DEEP_BLUE, tint = "primary" },
		-- Wide sweeping whale tail flukes
		{ p = { -0.44, 0.04, 0.86 }, sz = { 0.84, 0.14, 0.54 }, c = C_FIN_SLATE, r = { 0, 26, 8 }, tint = "secondary" },
		{ p = { 0.44, 0.04, 0.86 }, sz = { 0.84, 0.14, 0.54 }, c = C_FIN_SLATE, r = { 0, -26, -8 }, tint = "secondary" },
		{ p = { 0, 0.24, 0.78 }, sz = { 0.14, 0.42, 0.44 }, c = C_OCEAN, r = { -28, 0, 0 }, tint = "primary" },
	}

	local torso = session:AddBone("Torso", Vector3.new(0, 0.72, 0), torsoVoxels)
	local neck = session:AddBone("Neck", Vector3.new(0, 0.82, -1.18), neckVoxels)
	local head = session:AddBone("Head", Vector3.new(0, 0.86, -1.78), headVoxels)
	local earL = session:AddBone("EarL", Vector3.new(-0.56, 0.96, -1.52), makeCheekFin(-1))
	local earR = session:AddBone("EarR", Vector3.new(0.56, 0.96, -1.52), makeCheekFin(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.68, 0.64, -0.58), makePectoralFlipper(-1))
	local legFR = session:AddBone("LegFR", Vector3.new(0.68, 0.64, -0.58), makePectoralFlipper(1))
	local legBL = session:AddBone("LegBL", Vector3.new(-0.56, 0.58, 0.62), makePelvicFin(-1))
	local legBR = session:AddBone("LegBR", Vector3.new(0.56, 0.58, 0.62), makePelvicFin(1))

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.74, 1.08), tail1Voxels)
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.76, 2.02), tail2Voxels)
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 0.78, 2.88), tail3Voxels)

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.72, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.80, -1.04))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.86, -1.56))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.52, 0.94, -1.52))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.52, 0.94, -1.52))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.66, 0.66, -0.58))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.66, 0.66, -0.58))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.54, 0.60, 0.62))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.54, 0.60, 0.62))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.74, 1.04))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.76, 1.98))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 0.78, 2.84))

		VFXPresets.AttachTailTrail(tail3, s, Vector3.new(-0.56, 0.04, 1.02), Vector3.new(0.56, 0.04, 1.02), C_AQUA, C_OCEAN, 0.60, "TidalWhaleTrail")
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.30, 0), "TidalSprayVFX", { C_AQUA, C_SKY_HI, C_BELLY }, 9, 0.30)
	end

	return session
end

return BlizzardGriffin
