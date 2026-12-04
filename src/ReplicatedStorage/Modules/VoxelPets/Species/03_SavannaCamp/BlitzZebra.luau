--!strict
-- BlitzZebra.luau (Savanna Camp #26 — Uncommon)
-- White & obsidian-striped Blitz Zebra with glowing electric-cyan lightning stripes and spiky mane.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_WHITE = Color3.fromRGB(244, 244, 248)
local C_STRIPE = Color3.fromRGB(36, 36, 42)
local C_BOLT = Color3.fromRGB(72, 198, 255)
local C_DARK = Color3.fromRGB(18, 20, 26)

local BlitzZebra = {
	Id = "BlitzZebra",
	DisplayName = "Blitz Zebra",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.12,
	AccentColor = C_BOLT,
}

function BlitzZebra.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.04, 1.18, 1.66), C_WHITE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.96, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.72, 1.44 }, c = C_WHITE, tint = "primary" },
		-- Zebra stripes + glowing cyan lightning stripes
		{ p = { 0, 0.04, -0.44 }, sz = { 0.92, 0.56, 0.14 }, c = C_STRIPE, tint = "secondary" },
		{ p = { 0, 0.04, -0.14 }, sz = { 0.94, 0.58, 0.12 }, c = C_BOLT, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0, 0.04, 0.16 }, sz = { 0.92, 0.56, 0.14 }, c = C_STRIPE, tint = "secondary" },
		{ p = { 0, 0.04, 0.44 }, sz = { 0.94, 0.58, 0.12 }, c = C_BOLT, m = Enum.Material.Neon, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.24, -0.66), {
		{ p = { 0, 0.08, -0.02 }, sz = { 0.54, 0.64, 0.44 }, c = C_WHITE, r = { 18, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.12, 0.24 }, sz = { 0.16, 0.54, 0.20 }, c = C_STRIPE, r = { 18, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.26, 0.26 }, sz = { 0.18, 0.26, 0.16 }, c = C_BOLT, m = Enum.Material.Neon, r = { 18, 0, 0 }, tint = "keep" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.62, -0.92), {
		{ p = { 0, 0, 0 }, sz = { 0.62, 0.54, 0.64 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.08, -0.42 }, sz = { 0.46, 0.34, 0.36 }, c = C_STRIPE, tint = "secondary" },
		{ p = { 0, 0.34, 0.06 }, sz = { 0.16, 0.22, 0.38 }, c = C_BOLT, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.32, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.16 }, c = C_BOLT, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.32, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.16 }, c = C_BOLT, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.22, 1.92, -0.78), {
		{ p = { 0, 0.12, 0 }, sz = { 0.12, 0.28, 0.12 }, c = C_WHITE, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.22, 1.92, -0.78), {
		{ p = { 0, 0.12, 0 }, sz = { 0.12, 0.28, 0.12 }, c = C_WHITE, tint = "primary" },
	})

	-- Leg hub Y = 0.34; sole relY = -0.25, szY = 0.18 -> 0.34 - 0.25 - 0.09 = 0.00
	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.12, 0 }, sz = { 0.24, 0.62, 0.24 }, c = C_WHITE, tint = "primary" },
			{ p = { 0, -0.25, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.30, 0.34, -0.52), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.30, 0.34, -0.52), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.30, 0.34, 0.52), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.30, 0.34, 0.52), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.02, 0.74), {
		{ p = { 0, -0.14, 0.14 }, sz = { 0.12, 0.44, 0.12 }, c = C_STRIPE, r = { 24, 0, 0 }, tint = "secondary" },
		{ p = { 0, -0.36, 0.24 }, sz = { 0.18, 0.22, 0.18 }, c = C_BOLT, m = Enum.Material.Neon, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.96, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.10, -0.60))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.50, -0.80))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.22, 1.88, -0.78))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.22, 1.88, -0.78))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.30, 0.68, -0.52))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.30, 0.68, -0.52))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.30, 0.68, 0.52))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.30, 0.68, 0.52))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.00, 0.70))
	end

	return session
end

return BlitzZebra
