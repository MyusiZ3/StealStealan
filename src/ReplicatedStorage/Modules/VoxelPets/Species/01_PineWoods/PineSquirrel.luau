--!strict
-- PineSquirrel.luau (Pine Woods #02 — Common)
-- Fantasy Voxel Squirrel with oversized curled spiral tail, golden acorn crown, and HopperCritter bounce.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_BARK = Color3.fromRGB(168, 98, 54)
local C_BELLY = Color3.fromRGB(238, 198, 148)
local C_GOLD = Color3.fromRGB(246, 198, 64)
local C_CAP = Color3.fromRGB(108, 64, 38)
local C_DARK = Color3.fromRGB(20, 20, 24)

local PineSquirrel = {
	Id = "PineSquirrel",
	DisplayName = "Pine Squirrel",
	Archetype = "HopperCritter" :: RigCore.ArchetypeId,
	DefaultScale = 0.98,
	AccentColor = C_BARK,
}

function PineSquirrel.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.06, 0.96, 1.38), C_BARK)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.88, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.96, 0.82, 1.24 }, c = C_BARK, tint = "primary" },
		{ p = { 0, -0.24, -0.06 }, sz = { 0.72, 0.30, 1.04 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, 0.34, 0 }, sz = { 0.62, 0.16, 0.96 }, c = C_BELLY, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.24, -0.52), {
		{ p = { 0, 0.12, 0 }, sz = { 0.56, 0.44, 0.52 }, c = C_BARK, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.72, -0.72), {
		{ p = { 0, 0.02, 0 }, sz = { 0.88, 0.72, 0.82 }, c = C_BARK, tint = "primary" },
		{ p = { -0.40, -0.12, -0.16 }, sz = { 0.24, 0.28, 0.36 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0.40, -0.12, -0.16 }, sz = { 0.24, 0.28, 0.36 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, -0.12, -0.44 }, sz = { 0.38, 0.26, 0.28 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, -0.04, -0.58 }, sz = { 0.14, 0.12, 0.10 }, c = C_DARK, tint = "keep" },
		-- Golden acorn crown
		{ p = { 0, 0.44, -0.04 }, sz = { 0.32, 0.24, 0.32 }, c = C_GOLD, tint = "keep" },
		{ p = { 0, 0.58, -0.04 }, sz = { 0.38, 0.12, 0.38 }, c = C_CAP, tint = "keep" },
		{ p = { 0, 0.68, -0.04 }, sz = { 0.10, 0.14, 0.10 }, c = C_CAP, tint = "keep" },
		-- Eyes
		{ p = { -0.45, 0.08, -0.18 }, sz = { 0.08, 0.22, 0.22 }, c = C_DARK, tint = "keep" },
		{ p = { 0.45, 0.08, -0.18 }, sz = { 0.08, 0.22, 0.22 }, c = C_DARK, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.30, 2.16, -0.62), {
		{ p = { 0, 0.14, 0 }, sz = { 0.20, 0.34, 0.18 }, c = C_BARK, r = { 0, 0, 10 }, tint = "primary" },
		{ p = { 0, 0.32, 0 }, sz = { 0.12, 0.16, 0.12 }, c = C_BELLY, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.30, 2.16, -0.62), {
		{ p = { 0, 0.14, 0 }, sz = { 0.20, 0.34, 0.18 }, c = C_BARK, r = { 0, 0, -10 }, tint = "primary" },
		{ p = { 0, 0.32, 0 }, sz = { 0.12, 0.16, 0.12 }, c = C_BELLY, tint = "secondary" },
	})

	local legFL = session:AddBone("LegFL", Vector3.new(-0.34, 0.27, -0.42), {
		{ p = { 0, 0.08, 0 }, sz = { 0.24, 0.42, 0.24 }, c = C_BARK, tint = "primary" },
		{ p = { 0, -0.18, -0.03 }, sz = { 0.28, 0.18, 0.30 }, c = C_BELLY, tint = "secondary" },
	})
	local legFR = session:AddBone("LegFR", Vector3.new(0.34, 0.27, -0.42), {
		{ p = { 0, 0.08, 0 }, sz = { 0.24, 0.42, 0.24 }, c = C_BARK, tint = "primary" },
		{ p = { 0, -0.18, -0.03 }, sz = { 0.28, 0.18, 0.30 }, c = C_BELLY, tint = "secondary" },
	})
	local legBL = session:AddBone("LegBL", Vector3.new(-0.38, 0.27, 0.40), {
		{ p = { 0, 0.10, 0 }, sz = { 0.30, 0.46, 0.34 }, c = C_BARK, tint = "primary" },
		{ p = { 0, -0.18, -0.06 }, sz = { 0.32, 0.18, 0.42 }, c = C_BELLY, tint = "secondary" },
	})
	local legBR = session:AddBone("LegBR", Vector3.new(0.38, 0.27, 0.40), {
		{ p = { 0, 0.10, 0 }, sz = { 0.30, 0.46, 0.34 }, c = C_BARK, tint = "primary" },
		{ p = { 0, -0.18, -0.06 }, sz = { 0.32, 0.18, 0.42 }, c = C_BELLY, tint = "secondary" },
	})

	-- Giant curled spiral tail
	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.96, 0.66), {
		{ p = { 0, 0.24, 0.20 }, sz = { 0.48, 0.56, 0.52 }, c = C_BARK, r = { 34, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.50, 0.88), {
		{ p = { 0, 0.26, 0.04 }, sz = { 0.64, 0.66, 0.56 }, c = C_BARK, r = { -18, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.30, -0.18 }, sz = { 0.48, 0.48, 0.32 }, c = C_BELLY, r = { -18, 0, 0 }, tint = "secondary" },
	})
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 1.96, 0.72), {
		{ p = { 0, 0.12, -0.18 }, sz = { 0.54, 0.48, 0.52 }, c = C_BELLY, r = { -45, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.88, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.16, -0.48))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.56, -0.66))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.30, 2.08, -0.62))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.30, 2.08, -0.62))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.34, 0.58, -0.42))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.34, 0.58, -0.42))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.38, 0.60, 0.40))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.38, 0.60, 0.40))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.94, 0.58))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.44, 0.86))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 1.90, 0.76))
	end

	return session
end

return PineSquirrel
