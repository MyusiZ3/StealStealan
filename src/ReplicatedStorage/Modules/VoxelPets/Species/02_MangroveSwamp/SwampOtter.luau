--!strict
-- SwampOtter.luau (Mangrove Swamp #14 — Common)
-- Sleek Fantasy Voxel Otter clutching a glowing pearl clam on its chest.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_BROWN = Color3.fromRGB(108, 76, 54)
local C_BELLY = Color3.fromRGB(218, 194, 162)
local C_SHELL = Color3.fromRGB(224, 210, 236)
local C_PEARL = Color3.fromRGB(168, 248, 255)
local C_DARK = Color3.fromRGB(24, 24, 28)

local SwampOtter = {
	Id = "SwampOtter",
	DisplayName = "Swamp River Otter",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.06,
	AccentColor = C_PEARL,
}

function SwampOtter.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.10, 0.84, 1.76), C_BROWN)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.82, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.02, 0.72, 1.72 }, c = C_BROWN, tint = "primary" },
		{ p = { 0, -0.24, -0.04 }, sz = { 0.80, 0.26, 1.48 }, c = C_BELLY, tint = "secondary" },
		-- Pearl clam charm on chest
		{ p = { 0, -0.02, -0.92 }, sz = { 0.42, 0.32, 0.20 }, c = C_SHELL, tint = "keep" },
		{ p = { 0, 0.04, -1.00 }, sz = { 0.18, 0.18, 0.12 }, c = C_PEARL, m = Enum.Material.Neon, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.08, -0.78), {
		{ p = { 0, 0.10, 0 }, sz = { 0.62, 0.44, 0.50 }, c = C_BROWN, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.44, -1.02), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.64, 0.82 }, c = C_BROWN, tint = "primary" },
		{ p = { 0, -0.10, -0.44 }, sz = { 0.58, 0.34, 0.24 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, -0.02, -0.58 }, sz = { 0.18, 0.14, 0.10 }, c = C_DARK, tint = "keep" },
		{ p = { -0.45, 0.08, -0.22 }, sz = { 0.08, 0.18, 0.18 }, c = C_DARK, tint = "keep" },
		{ p = { 0.45, 0.08, -0.22 }, sz = { 0.08, 0.18, 0.18 }, c = C_DARK, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.36, 1.76, -0.84), {
		{ p = { 0, 0.06, 0 }, sz = { 0.18, 0.18, 0.14 }, c = C_BROWN, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.36, 1.76, -0.84), {
		{ p = { 0, 0.06, 0 }, sz = { 0.18, 0.18, 0.14 }, c = C_BROWN, tint = "primary" },
	})

	local function otterLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.08, 0 }, sz = { 0.28, 0.40, 0.28 }, c = C_BROWN, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.34, 0.18, 0.38 }, c = C_BELLY, tint = "secondary" },
		}
	end
	local legFL = session:AddBone("LegFL", Vector3.new(-0.38, 0.27, -0.56), otterLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.38, 0.27, -0.56), otterLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.38, 0.27, 0.56), otterLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.38, 0.27, 0.56), otterLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.78, 0.90), {
		{ p = { 0, 0, 0.26 }, sz = { 0.42, 0.26, 0.56 }, c = C_BROWN, r = { 6, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.80, 1.44), {
		{ p = { 0, 0.02, 0.24 }, sz = { 0.28, 0.18, 0.52 }, c = C_BELLY, r = { 10, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.82, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.04, -0.72))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.34, -0.94))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.36, 1.72, -0.84))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.36, 1.72, -0.84))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.38, 0.56, -0.56))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.38, 0.56, -0.56))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.38, 0.56, 0.56))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.38, 0.56, 0.56))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.78, 0.82))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.80, 1.38))
	end

	return session
end

return SwampOtter
