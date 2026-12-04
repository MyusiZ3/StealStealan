--!strict
-- TimberLynx.luau (Pine Woods #09 — Rare)
-- Fantasy Voxel Lynx with tufted ears, cheek ruffs, runic spots, and glowing emerald eyes.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_TAN = Color3.fromRGB(198, 154, 108)
local C_RUFF = Color3.fromRGB(238, 224, 198)
local C_DARK = Color3.fromRGB(64, 48, 38)
local C_EYE = Color3.fromRGB(122, 245, 162)

local TimberLynx = {
	Id = "TimberLynx",
	DisplayName = "Timber Lynx",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.16,
	AccentColor = C_EYE,
}

function TimberLynx.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.22, 1.02, 1.72), C_TAN)

	local torso = session:AddBone("Torso", Vector3.new(0, 1.02, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.16, 0.90, 1.68 }, c = C_TAN, tint = "primary" },
		{ p = { 0, -0.30, 0 }, sz = { 0.88, 0.28, 1.42 }, c = C_RUFF, tint = "secondary" },
		-- Runic spots along flanks
		{ p = { -0.58, 0.14, -0.34 }, sz = { 0.10, 0.22, 0.22 }, c = C_DARK, tint = "keep" },
		{ p = { 0.58, 0.14, -0.34 }, sz = { 0.10, 0.22, 0.22 }, c = C_DARK, tint = "keep" },
		{ p = { -0.58, 0.06, 0.26 }, sz = { 0.10, 0.26, 0.26 }, c = C_DARK, tint = "keep" },
		{ p = { 0.58, 0.06, 0.26 }, sz = { 0.10, 0.26, 0.26 }, c = C_DARK, tint = "keep" },
		{ p = { 0, 0.44, 0 }, sz = { 0.24, 0.12, 1.32 }, c = C_DARK, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.40, -0.78), {
		{ p = { 0, 0.16, 0 }, sz = { 0.68, 0.58, 0.64 }, c = C_TAN, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 2.00, -1.00), {
		{ p = { 0, 0.02, 0 }, sz = { 1.02, 0.80, 0.88 }, c = C_TAN, tint = "primary" },
		-- Cheek ruffs
		{ p = { -0.56, -0.14, -0.06 }, sz = { 0.24, 0.36, 0.42 }, c = C_RUFF, r = { 0, 0, 14 }, tint = "secondary" },
		{ p = { 0.56, -0.14, -0.06 }, sz = { 0.24, 0.36, 0.42 }, c = C_RUFF, r = { 0, 0, -14 }, tint = "secondary" },
		{ p = { 0, -0.12, -0.48 }, sz = { 0.52, 0.32, 0.28 }, c = C_RUFF, tint = "secondary" },
		{ p = { 0, -0.04, -0.62 }, sz = { 0.16, 0.12, 0.10 }, c = C_DARK, tint = "keep" },
		-- Glowing emerald eyes
		{ p = { -0.52, 0.08, -0.24 }, sz = { 0.08, 0.22, 0.22 }, c = C_EYE, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.52, 0.08, -0.24 }, sz = { 0.08, 0.22, 0.22 }, c = C_EYE, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0, 0.28, -0.44 }, sz = { 0.14, 0.18, 0.08 }, c = C_EYE, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.36, 2.44, -0.88), {
		{ p = { 0, 0.16, 0 }, sz = { 0.26, 0.38, 0.20 }, c = C_TAN, r = { 0, 0, 12 }, tint = "primary" },
		{ p = { 0, 0.40, 0 }, sz = { 0.12, 0.24, 0.12 }, c = C_DARK, r = { 0, 0, 12 }, tint = "keep" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.36, 2.44, -0.88), {
		{ p = { 0, 0.16, 0 }, sz = { 0.26, 0.38, 0.20 }, c = C_TAN, r = { 0, 0, -12 }, tint = "primary" },
		{ p = { 0, 0.40, 0 }, sz = { 0.12, 0.24, 0.12 }, c = C_DARK, r = { 0, 0, -12 }, tint = "keep" },
	})

	local function lynxLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.12, 0 }, sz = { 0.34, 0.50, 0.34 }, c = C_TAN, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.38, 0.18, 0.40 }, c = C_RUFF, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.42, 0.27, -0.58), lynxLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.42, 0.27, -0.58), lynxLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.44, 0.27, 0.58), lynxLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.44, 0.27, 0.58), lynxLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.06, 0.88), {
		{ p = { 0, 0.08, 0.20 }, sz = { 0.32, 0.32, 0.44 }, c = C_TAN, r = { 18, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.16, 0.40 }, sz = { 0.30, 0.30, 0.20 }, c = C_DARK, r = { 18, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.02, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.30, -0.72))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.80, -0.92))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.36, 2.34, -0.88))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.36, 2.34, -0.88))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.42, 0.66, -0.58))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.42, 0.66, -0.58))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.44, 0.66, 0.58))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.44, 0.66, 0.58))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.04, 0.80))
	end

	return session
end

return TimberLynx
