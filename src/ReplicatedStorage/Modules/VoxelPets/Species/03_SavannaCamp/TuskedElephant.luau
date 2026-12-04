--!strict
-- TuskedElephant.luau (Savanna Camp #30 — Rare)
-- Baby Savanna Elephant with wide floppy ears, curled trunk, gold-banded ivory tusks, and tribal crown.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_GREY = Color3.fromRGB(142, 152, 166)
local C_BELLY = Color3.fromRGB(172, 182, 196)
local C_IVORY = Color3.fromRGB(245, 242, 224)
local C_GOLD = Color3.fromRGB(255, 204, 62)
local C_DARK = Color3.fromRGB(28, 28, 32)

local TuskedElephant = {
	Id = "TuskedElephant",
	DisplayName = "Baby Savanna Elephant",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.18,
	AccentColor = C_GOLD,
}

function TuskedElephant.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.58, 1.16, 1.72), C_GREY)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.92, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.24, 0.88, 1.44 }, c = C_GREY, tint = "primary" },
		{ p = { 0, -0.32, 0 }, sz = { 1.02, 0.28, 1.26 }, c = C_BELLY, tint = "secondary" },
		-- Tribal gold saddle cloth
		{ p = { 0, 0.42, 0.04 }, sz = { 1.04, 0.14, 0.72 }, c = C_GOLD, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.02, -0.74), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.72, 0.42 }, c = C_GREY, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.12, -1.14), {
		{ p = { 0, 0.04, 0 }, sz = { 0.98, 0.82, 0.80 }, c = C_GREY, tint = "primary" },
		-- Curled elephant trunk
		{ p = { 0, -0.06, -0.52 }, sz = { 0.28, 0.42, 0.34 }, c = C_GREY, r = { 12, 0, 0 }, tint = "primary" },
		{ p = { 0, -0.34, -0.66 }, sz = { 0.24, 0.38, 0.24 }, c = C_GREY, r = { -18, 0, 0 }, tint = "primary" },
		{ p = { 0, -0.46, -0.78 }, sz = { 0.26, 0.16, 0.22 }, c = C_BELLY, tint = "secondary" },
		-- Gold-banded ivory tusks
		{ p = { -0.28, -0.22, -0.48 }, sz = { 0.14, 0.14, 0.42 }, c = C_IVORY, r = { -20, 10, 0 }, tint = "keep" },
		{ p = { 0.28, -0.22, -0.48 }, sz = { 0.14, 0.14, 0.42 }, c = C_IVORY, r = { -20, -10, 0 }, tint = "keep" },
		{ p = { -0.28, -0.20, -0.42 }, sz = { 0.17, 0.17, 0.10 }, c = C_GOLD, r = { -20, 10, 0 }, tint = "keep" },
		{ p = { 0.28, -0.20, -0.42 }, sz = { 0.17, 0.17, 0.10 }, c = C_GOLD, r = { -20, -10, 0 }, tint = "keep" },
		-- Tribal forehead gem crown
		{ p = { 0, 0.48, -0.14 }, sz = { 0.36, 0.14, 0.26 }, c = C_GOLD, tint = "keep" },
		{ p = { -0.50, 0.12, -0.18 }, sz = { 0.08, 0.16, 0.16 }, c = C_DARK, tint = "keep" },
		{ p = { 0.50, 0.12, -0.18 }, sz = { 0.08, 0.16, 0.16 }, c = C_DARK, tint = "keep" },
	})

	local function makeBigEar(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.28, -0.04, 0.08 }, sz = { 0.58, 0.72, 0.16 }, c = C_GREY, r = { 0, side * -18, 0 }, tint = "primary" },
			{ p = { side * 0.28, -0.06, 0.02 }, sz = { 0.42, 0.52, 0.08 }, c = C_BELLY, r = { 0, side * -18, 0 }, tint = "secondary" },
		}
	end

	local earL = session:AddBone("EarL", Vector3.new(-0.52, 1.18, -0.96), makeBigEar(-1))
	local earR = session:AddBone("EarR", Vector3.new(0.52, 1.18, -0.96), makeBigEar(1))

	local function makeStompLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.12, 0 }, sz = { 0.36, 0.52, 0.36 }, c = C_GREY, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.40, 0.18, 0.40 }, c = C_IVORY, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.42, 0.27, -0.48), makeStompLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.42, 0.27, -0.48), makeStompLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.42, 0.27, 0.48), makeStompLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.42, 0.27, 0.48), makeStompLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.96, 0.74), {
		{ p = { 0, -0.12, 0.12 }, sz = { 0.12, 0.36, 0.12 }, c = C_GREY, r = { 18, 0, 0 }, tint = "primary" },
		{ p = { 0, -0.28, 0.18 }, sz = { 0.16, 0.16, 0.16 }, c = C_DARK, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.92, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.98, -0.66))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.08, -0.96))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.48, 1.18, -0.96))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.48, 1.18, -0.96))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.42, 0.56, -0.48))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.42, 0.56, -0.48))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.42, 0.56, 0.48))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.42, 0.56, 0.48))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.94, 0.70))
	end

	return session
end

return TuskedElephant
