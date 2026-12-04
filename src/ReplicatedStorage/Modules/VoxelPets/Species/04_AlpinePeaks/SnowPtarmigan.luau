--!strict
-- SnowPtarmigan.luau (Alpine Peaks #37 — Common)
-- Pure snow-white WingedAvian Ptarmigan with crimson-orange crystal brows and ice fan tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_WHITE = Color3.fromRGB(248, 250, 255)
local C_ICE = Color3.fromRGB(178, 196, 218)
local C_BROW = Color3.fromRGB(255, 132, 48)
local C_DARK = Color3.fromRGB(22, 24, 30)

local SnowPtarmigan = {
	Id = "SnowPtarmigan",
	DisplayName = "Snow Ptarmigan",
	Archetype = "WingedAvian" :: RigCore.ArchetypeId,
	DefaultScale = 1.0,
	AccentColor = C_BROW,
}

function SnowPtarmigan.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.90, 0.86, 1.04), C_WHITE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.62, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.72, 0.58, 0.84 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.18, 0.02 }, sz = { 0.60, 0.24, 0.72 }, c = C_ICE, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.88, -0.32), {
		{ p = { 0, 0, 0 }, sz = { 0.44, 0.26, 0.38 }, c = C_WHITE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.12, -0.38), {
		{ p = { 0, 0, 0 }, sz = { 0.54, 0.46, 0.52 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.04, -0.34 }, sz = { 0.16, 0.14, 0.20 }, c = C_DARK, tint = "keep" },
		-- Crimson-orange crystal eyebrow combs
		{ p = { -0.22, 0.22, -0.12 }, sz = { 0.14, 0.10, 0.22 }, c = C_BROW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.22, 0.22, -0.12 }, sz = { 0.14, 0.10, 0.22 }, c = C_BROW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.28, 0.06, -0.14 }, sz = { 0.08, 0.12, 0.12 }, c = C_DARK, tint = "keep" },
		{ p = { 0.28, 0.06, -0.14 }, sz = { 0.08, 0.12, 0.12 }, c = C_DARK, tint = "keep" },
	})

	local function makeWing(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.10, -0.04, 0.06 }, sz = { 0.14, 0.36, 0.56 }, c = C_WHITE, r = { -8, 0, side * -10 }, tint = "primary" },
			{ p = { side * 0.14, -0.08, 0.14 }, sz = { 0.10, 0.26, 0.40 }, c = C_ICE, r = { -8, 0, side * -10 }, tint = "secondary" },
		}
	end

	local wingL = session:AddBone("WingL", Vector3.new(-0.38, 0.66, -0.02), makeWing(-1))
	local wingR = session:AddBone("WingR", Vector3.new(0.38, 0.66, -0.02), makeWing(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.18, 0.20, 0), {
		{ p = { 0, 0.06, 0 }, sz = { 0.14, 0.24, 0.14 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.12, -0.06 }, sz = { 0.20, 0.16, 0.26 }, c = C_ICE, tint = "secondary" },
	})
	local legFR = session:AddBone("LegFR", Vector3.new(0.18, 0.20, 0), {
		{ p = { 0, 0.06, 0 }, sz = { 0.14, 0.24, 0.14 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.12, -0.06 }, sz = { 0.20, 0.16, 0.26 }, c = C_ICE, tint = "secondary" },
	})

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.64, 0.44), {
		{ p = { 0, 0.08, 0.18 }, sz = { 0.48, 0.12, 0.40 }, c = C_ICE, r = { 24, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.62, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.82, -0.28))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.04, -0.36))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.36, 0.68, -0.02))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.36, 0.68, -0.02))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.18, 0.36, 0))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.18, 0.36, 0))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.62, 0.40))
	end

	return session
end

return SnowPtarmigan
