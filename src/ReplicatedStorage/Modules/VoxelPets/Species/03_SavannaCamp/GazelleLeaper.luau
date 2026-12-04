--!strict
-- GazelleLeaper.luau (Savanna Camp #29 — Uncommon)
-- Slender Golden Gazelle with cream belly, long swept spiral horns, and glowing light rings.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_GOLD = Color3.fromRGB(224, 164, 84)
local C_CREAM = Color3.fromRGB(250, 244, 232)
local C_HORN = Color3.fromRGB(54, 42, 34)
local C_RING = Color3.fromRGB(255, 232, 118)
local C_DARK = Color3.fromRGB(24, 24, 28)

local GazelleLeaper = {
	Id = "GazelleLeaper",
	DisplayName = "Golden Gazelle",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.06,
	AccentColor = C_GOLD,
}

function GazelleLeaper.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.88, 1.18, 1.54), C_GOLD)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.94, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.72, 0.62, 1.32 }, c = C_GOLD, tint = "primary" },
		{ p = { 0, -0.22, 0 }, sz = { 0.56, 0.22, 1.18 }, c = C_CREAM, tint = "secondary" },
		{ p = { -0.37, -0.02, 0 }, sz = { 0.06, 0.12, 0.94 }, c = C_HORN, tint = "keep" },
		{ p = { 0.37, -0.02, 0 }, sz = { 0.06, 0.12, 0.94 }, c = C_HORN, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.24, -0.62), {
		{ p = { 0, 0.10, -0.02 }, sz = { 0.38, 0.66, 0.34 }, c = C_GOLD, r = { 16, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.08, -0.16 }, sz = { 0.26, 0.56, 0.12 }, c = C_CREAM, r = { 16, 0, 0 }, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.62, -0.82), {
		{ p = { 0, 0, 0 }, sz = { 0.50, 0.44, 0.54 }, c = C_GOLD, tint = "primary" },
		{ p = { 0, -0.08, -0.34 }, sz = { 0.34, 0.24, 0.30 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0, -0.04, -0.50 }, sz = { 0.12, 0.10, 0.08 }, c = C_DARK, tint = "keep" },
		-- Swept-back gazelle horns with glowing rings
		{ p = { -0.14, 0.42, 0.16 }, sz = { 0.10, 0.58, 0.10 }, c = C_HORN, r = { -28, 0, 10 }, tint = "keep" },
		{ p = { 0.14, 0.42, 0.16 }, sz = { 0.10, 0.58, 0.10 }, c = C_HORN, r = { -28, 0, -10 }, tint = "keep" },
		{ p = { -0.16, 0.48, 0.20 }, sz = { 0.14, 0.10, 0.14 }, c = C_RING, m = Enum.Material.Neon, r = { -28, 0, 10 }, tint = "keep" },
		{ p = { 0.16, 0.48, 0.20 }, sz = { 0.14, 0.10, 0.14 }, c = C_RING, m = Enum.Material.Neon, r = { -28, 0, -10 }, tint = "keep" },
		{ p = { -0.26, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
		{ p = { 0.26, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.26, 1.78, -0.68), {
		{ p = { -0.08, 0.06, 0 }, sz = { 0.16, 0.14, 0.20 }, c = C_GOLD, r = { 0, 0, 26 }, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.26, 1.78, -0.68), {
		{ p = { 0.08, 0.06, 0 }, sz = { 0.16, 0.14, 0.20 }, c = C_GOLD, r = { 0, 0, -26 }, tint = "primary" },
	})

	-- Leg hub Y = 0.34; sole relY = -0.25, szY = 0.18 -> 0.34 - 0.25 - 0.09 = 0.00
	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.12, 0 }, sz = { 0.18, 0.62, 0.18 }, c = C_GOLD, tint = "primary" },
			{ p = { 0, -0.25, -0.04 }, sz = { 0.22, 0.18, 0.24 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.24, 0.34, -0.48), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.24, 0.34, -0.48), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.24, 0.34, 0.48), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.24, 0.34, 0.48), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.00, 0.68), {
		{ p = { 0, 0.08, 0.12 }, sz = { 0.18, 0.24, 0.20 }, c = C_CREAM, r = { 24, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.94, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.12, -0.56))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.52, -0.74))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.24, 1.76, -0.68))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.24, 1.76, -0.68))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.24, 0.68, -0.48))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.24, 0.68, -0.48))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.24, 0.68, 0.48))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.24, 0.68, 0.48))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.98, 0.64))
	end

	return session
end

return GazelleLeaper
