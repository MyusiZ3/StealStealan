--!strict
-- ArcticHare.luau (Alpine Peaks #39 — Uncommon)
-- Snow-white HopperCritter Arctic Hare with translucent cyan crystal ears.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_WHITE = Color3.fromRGB(240, 248, 255)
local C_FROST = Color3.fromRGB(162, 214, 248)
local C_CRYSTAL = Color3.fromRGB(82, 182, 255)
local C_DARK = Color3.fromRGB(20, 32, 48)

local ArcticHare = {
	Id = "ArcticHare",
	DisplayName = "Arctic Snow Hare",
	Archetype = "HopperCritter" :: RigCore.ArchetypeId,
	DefaultScale = 1.02,
	AccentColor = C_CRYSTAL,
}

function ArcticHare.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.96, 0.96, 1.28), C_WHITE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.78, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.66, 1.12 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.20, -0.04 }, sz = { 0.70, 0.28, 0.96 }, c = C_FROST, tint = "secondary" },
		{ p = { 0, 0.08, 0.60 }, sz = { 0.34, 0.34, 0.30 }, c = C_WHITE, tint = "primary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.94, -0.50), {
		{ p = { 0, 0, 0 }, sz = { 0.56, 0.42, 0.38 }, c = C_WHITE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.22, -0.62), {
		{ p = { 0, 0, 0 }, sz = { 0.74, 0.56, 0.66 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.06, -0.36 }, sz = { 0.16, 0.12, 0.12 }, c = C_CRYSTAL, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.38, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
		{ p = { 0.38, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
	})

	local function makeCrystalEar(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.04, 0.30, 0.04 }, sz = { 0.18, 0.64, 0.14 }, c = C_CRYSTAL, m = Enum.Material.Neon, tr = 0.25, r = { -10, 0, side * -8 }, tint = "keep" },
		}
	end

	local earL = session:AddBone("EarL", Vector3.new(-0.22, 1.48, -0.50), makeCrystalEar(-1))
	local earR = session:AddBone("EarR", Vector3.new(0.22, 1.48, -0.50), makeCrystalEar(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.30, 0.27, -0.36), {
		{ p = { 0, 0.10, 0 }, sz = { 0.22, 0.44, 0.22 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.18, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_FROST, tint = "secondary" },
	})
	local legFR = session:AddBone("LegFR", Vector3.new(0.30, 0.27, -0.36), {
		{ p = { 0, 0.10, 0 }, sz = { 0.22, 0.44, 0.22 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.18, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_FROST, tint = "secondary" },
	})
	local legBL = session:AddBone("LegBL", Vector3.new(-0.34, 0.27, 0.38), {
		{ p = { 0, 0.14, 0.04 }, sz = { 0.30, 0.50, 0.38 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.18, -0.08 }, sz = { 0.34, 0.18, 0.50 }, c = C_FROST, tint = "secondary" },
	})
	local legBR = session:AddBone("LegBR", Vector3.new(0.34, 0.27, 0.38), {
		{ p = { 0, 0.14, 0.04 }, sz = { 0.30, 0.50, 0.38 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.18, -0.08 }, sz = { 0.34, 0.18, 0.50 }, c = C_FROST, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.78, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.90, -0.44))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.14, -0.56))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.22, 1.46, -0.50))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.22, 1.46, -0.50))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.30, 0.54, -0.36))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.30, 0.54, -0.36))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.34, 0.56, 0.38))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.34, 0.56, 0.38))
	end

	return session
end

return ArcticHare
