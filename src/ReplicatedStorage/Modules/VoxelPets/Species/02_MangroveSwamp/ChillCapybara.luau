--!strict
-- ChillCapybara.luau (Mangrove Swamp #11 — Common)
-- Relaxed Fantasy Voxel Capybara with a glowing golden yuzu fruit & lotus leaf balanced on its head.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_BROWN = Color3.fromRGB(148, 104, 68)
local C_DARK = Color3.fromRGB(98, 68, 44)
local C_YUZU = Color3.fromRGB(255, 198, 42)
local C_LEAF = Color3.fromRGB(76, 198, 92)
local C_EYE = Color3.fromRGB(22, 20, 20)

local ChillCapybara = {
	Id = "ChillCapybara",
	DisplayName = "Chill Capybara",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.14,
	AccentColor = C_YUZU,
}

function ChillCapybara.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.28, 1.02, 1.72), C_BROWN)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.96, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.24, 0.92, 1.66 }, c = C_BROWN, tint = "primary" },
		{ p = { 0, -0.32, 0 }, sz = { 1.00, 0.24, 1.44 }, c = C_DARK, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.24, -0.78), {
		{ p = { 0, 0.10, 0 }, sz = { 0.84, 0.62, 0.50 }, c = C_BROWN, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.54, -1.10), {
		-- Iconic boxy rounded capybara snout
		{ p = { 0, 0, 0 }, sz = { 0.92, 0.72, 1.06 }, c = C_BROWN, tint = "primary" },
		{ p = { 0, -0.10, -0.54 }, sz = { 0.72, 0.44, 0.26 }, c = C_DARK, tint = "secondary" },
		{ p = { -0.16, -0.02, -0.68 }, sz = { 0.10, 0.08, 0.06 }, c = C_EYE, tint = "keep" },
		{ p = { 0.16, -0.02, -0.68 }, sz = { 0.10, 0.08, 0.06 }, c = C_EYE, tint = "keep" },
		-- Relaxed half-closed eyes
		{ p = { -0.47, 0.10, -0.22 }, sz = { 0.08, 0.10, 0.24 }, c = C_EYE, tint = "keep" },
		{ p = { 0.47, 0.10, -0.22 }, sz = { 0.08, 0.10, 0.24 }, c = C_EYE, tint = "keep" },
		-- Lotus leaf + Yuzu on head
		{ p = { 0, 0.42, -0.04 }, sz = { 0.56, 0.08, 0.56 }, c = C_LEAF, tint = "keep" },
		{ p = { 0, 0.60, -0.04 }, sz = { 0.34, 0.30, 0.34 }, c = C_YUZU, tint = "keep" },
		{ p = { 0.06, 0.78, -0.04 }, sz = { 0.16, 0.08, 0.10 }, c = C_LEAF, r = { 0, 0, -18 }, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.38, 1.92, -0.78), {
		{ p = { 0, 0.08, 0 }, sz = { 0.18, 0.20, 0.14 }, c = C_DARK, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.38, 1.92, -0.78), {
		{ p = { 0, 0.08, 0 }, sz = { 0.18, 0.20, 0.14 }, c = C_DARK, tint = "secondary" },
	})

	local function legVoxels(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.34, 0.46, 0.34 }, c = C_BROWN, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.36, 0.18, 0.38 }, c = C_DARK, tint = "secondary" },
		}
	end
	local legFL = session:AddBone("LegFL", Vector3.new(-0.44, 0.27, -0.56), legVoxels())
	local legFR = session:AddBone("LegFR", Vector3.new(0.44, 0.27, -0.56), legVoxels())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.44, 0.27, 0.56), legVoxels())
	local legBR = session:AddBone("LegBR", Vector3.new(0.44, 0.27, 0.56), legVoxels())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.90, 0.84), {
		{ p = { 0, 0, 0.10 }, sz = { 0.24, 0.20, 0.20 }, c = C_DARK, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.96, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.20, -0.72))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.48, -1.00))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.38, 1.86, -0.78))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.38, 1.86, -0.78))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.44, 0.62, -0.56))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.44, 0.62, -0.56))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.44, 0.62, 0.56))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.44, 0.62, 0.56))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.90, 0.78))
	end

	return session
end

return ChillCapybara
