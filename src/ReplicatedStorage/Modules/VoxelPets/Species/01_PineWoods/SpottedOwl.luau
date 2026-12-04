--!strict
-- SpottedOwl.luau (Pine Woods #06 — Uncommon)
-- Mystic WingedAvian Owl with layered speckled feathers, golden horn-tufts, and glowing amber eyes.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_BROWN = Color3.fromRGB(146, 112, 82)
local C_CREAM = Color3.fromRGB(242, 232, 212)
local C_GOLD = Color3.fromRGB(255, 192, 48)
local C_BEAK = Color3.fromRGB(238, 152, 44)
local C_DARK = Color3.fromRGB(36, 26, 22)

local SpottedOwl = {
	Id = "SpottedOwl",
	DisplayName = "Spotted Owl",
	Archetype = "WingedAvian" :: RigCore.ArchetypeId,
	DefaultScale = 1.06,
	AccentColor = C_GOLD,
}

function SpottedOwl.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.16, 1.12, 1.22), C_BROWN)

	local torso = session:AddBone("Torso", Vector3.new(0, 1.04, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.04, 1.02, 0.96 }, c = C_BROWN, tint = "primary" },
		{ p = { 0, -0.06, -0.44 }, sz = { 0.82, 0.82, 0.22 }, c = C_CREAM, tint = "secondary" },
		{ p = { -0.20, -0.10, -0.54 }, sz = { 0.14, 0.14, 0.08 }, c = C_BROWN, tint = "primary" },
		{ p = { 0.20, -0.10, -0.54 }, sz = { 0.14, 0.14, 0.08 }, c = C_BROWN, tint = "primary" },
		{ p = { 0, 0.10, -0.54 }, sz = { 0.16, 0.14, 0.08 }, c = C_BROWN, tint = "primary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.56, -0.04), {
		{ p = { 0, 0.06, 0 }, sz = { 0.72, 0.28, 0.72 }, c = C_BROWN, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.98, -0.08), {
		{ p = { 0, 0, 0 }, sz = { 1.08, 0.82, 0.96 }, c = C_BROWN, tint = "primary" },
		-- Facial disc
		{ p = { -0.24, 0.02, -0.48 }, sz = { 0.42, 0.46, 0.14 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0.24, 0.02, -0.48 }, sz = { 0.42, 0.46, 0.14 }, c = C_CREAM, tint = "secondary" },
		-- Golden horn eyebrows
		{ p = { -0.36, 0.44, -0.30 }, sz = { 0.24, 0.34, 0.18 }, c = C_GOLD, r = { 0, 0, 24 }, tint = "keep" },
		{ p = { 0.36, 0.44, -0.30 }, sz = { 0.24, 0.34, 0.18 }, c = C_GOLD, r = { 0, 0, -24 }, tint = "keep" },
		-- Beak
		{ p = { 0, -0.08, -0.58 }, sz = { 0.20, 0.24, 0.24 }, c = C_BEAK, tint = "keep" },
		-- Glowing amber eyes
		{ p = { -0.24, 0.06, -0.54 }, sz = { 0.22, 0.22, 0.08 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.24, 0.06, -0.54 }, sz = { 0.22, 0.22, 0.08 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.24, 0.06, -0.57 }, sz = { 0.10, 0.12, 0.06 }, c = C_DARK, tint = "keep" },
		{ p = { 0.24, 0.06, -0.57 }, sz = { 0.10, 0.12, 0.06 }, c = C_DARK, tint = "keep" },
	})

	local wingL = session:AddBone("WingL", Vector3.new(-0.56, 1.24, 0.04), {
		{ p = { -0.34, -0.14, 0.06 }, sz = { 0.72, 0.22, 0.68 }, c = C_BROWN, r = { 0, 0, 18 }, tint = "primary" },
		{ p = { -0.34, -0.18, 0.22 }, sz = { 0.62, 0.14, 0.42 }, c = C_CREAM, r = { 0, 0, 18 }, tint = "secondary" },
	})
	local wingTipL = session:AddBone("WingTipL", Vector3.new(-1.18, 1.02, 0.08), {
		{ p = { -0.30, -0.04, 0.10 }, sz = { 0.64, 0.14, 0.50 }, c = C_GOLD, r = { 0, 0, 10 }, tint = "keep" },
	})
	local wingR = session:AddBone("WingR", Vector3.new(0.56, 1.24, 0.04), {
		{ p = { 0.34, -0.14, 0.06 }, sz = { 0.72, 0.22, 0.68 }, c = C_BROWN, r = { 0, 0, -18 }, tint = "primary" },
		{ p = { 0.34, -0.18, 0.22 }, sz = { 0.62, 0.14, 0.42 }, c = C_CREAM, r = { 0, 0, -18 }, tint = "secondary" },
	})
	local wingTipR = session:AddBone("WingTipR", Vector3.new(1.18, 1.02, 0.08), {
		{ p = { 0.30, -0.04, 0.10 }, sz = { 0.64, 0.14, 0.50 }, c = C_GOLD, r = { 0, 0, -10 }, tint = "keep" },
	})

	local function talonLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.20, 0.42, 0.20 }, c = C_BEAK, tint = "keep" },
			{ p = { 0, -0.18, -0.06 }, sz = { 0.30, 0.18, 0.34 }, c = C_GOLD, tint = "keep" },
		}
	end
	local legBL = session:AddBone("LegBL", Vector3.new(-0.28, 0.27, 0.02), talonLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.28, 0.27, 0.02), talonLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.76, 0.52), {
		{ p = { 0, -0.08, 0.24 }, sz = { 0.64, 0.16, 0.52 }, c = C_BROWN, r = { -22, 0, 0 }, tint = "primary" },
		{ p = { 0, -0.14, 0.42 }, sz = { 0.48, 0.12, 0.24 }, c = C_CREAM, r = { -22, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.04, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.48, -0.04))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.68, -0.06))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.50, 1.26, 0.04))
		session:AttachMotor("WingTipLJoint", wingL, wingTipL, Vector3.new(-1.14, 1.06, 0.08))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.50, 1.26, 0.04))
		session:AttachMotor("WingTipRJoint", wingR, wingTipR, Vector3.new(1.14, 1.06, 0.08))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.28, 0.58, 0.02))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.28, 0.58, 0.02))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.80, 0.46))
	end

	return session
end

return SpottedOwl
