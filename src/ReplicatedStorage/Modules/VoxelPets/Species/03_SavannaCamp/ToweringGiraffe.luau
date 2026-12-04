--!strict
-- ToweringGiraffe.luau (Savanna Camp #32 — Rare)
-- Towering Golden Giraffe with hexagonal chestnut spots, sky-reaching neck, and glowing gold ossicones.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_GOLD = Color3.fromRGB(242, 192, 82)
local C_SPOT = Color3.fromRGB(136, 78, 42)
local C_CREAM = Color3.fromRGB(252, 240, 210)
local C_GLOW = Color3.fromRGB(255, 224, 96)
local C_DARK = Color3.fromRGB(22, 20, 20)

local ToweringGiraffe = {
	Id = "ToweringGiraffe",
	DisplayName = "Towering Giraffe",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.18,
	AccentColor = C_GOLD,
}

function ToweringGiraffe.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.02, 1.98, 1.62), C_GOLD)

	local torso = session:AddBone("Torso", Vector3.new(0, 1.12, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.86, 0.70, 1.38 }, c = C_GOLD, tint = "primary" },
		{ p = { -0.44, 0.08, -0.26 }, sz = { 0.06, 0.24, 0.26 }, c = C_SPOT, tint = "secondary" },
		{ p = { 0.44, 0.08, -0.26 }, sz = { 0.06, 0.24, 0.26 }, c = C_SPOT, tint = "secondary" },
		{ p = { -0.44, -0.06, 0.24 }, sz = { 0.06, 0.24, 0.26 }, c = C_SPOT, tint = "secondary" },
		{ p = { 0.44, -0.06, 0.24 }, sz = { 0.06, 0.24, 0.26 }, c = C_SPOT, tint = "secondary" },
		{ p = { 0, 0.36, 0.06 }, sz = { 0.42, 0.08, 0.56 }, c = C_SPOT, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.78, -0.62), {
		{ p = { 0, 0.20, 0 }, sz = { 0.38, 1.24, 0.38 }, c = C_GOLD, r = { 10, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.22, 0.20 }, sz = { 0.14, 1.06, 0.14 }, c = C_SPOT, r = { 10, 0, 0 }, tint = "secondary" },
		{ p = { -0.20, 0.30, -0.02 }, sz = { 0.06, 0.20, 0.20 }, c = C_SPOT, r = { 10, 0, 0 }, tint = "secondary" },
		{ p = { 0.20, 0.04, 0.02 }, sz = { 0.06, 0.20, 0.20 }, c = C_SPOT, r = { 10, 0, 0 }, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 2.52, -0.78), {
		{ p = { 0, 0, 0 }, sz = { 0.54, 0.44, 0.56 }, c = C_GOLD, tint = "primary" },
		{ p = { 0, -0.08, -0.34 }, sz = { 0.38, 0.26, 0.32 }, c = C_CREAM, tint = "secondary" },
		-- Glowing gold ossicones
		{ p = { -0.14, 0.34, 0.08 }, sz = { 0.10, 0.26, 0.10 }, c = C_SPOT, tint = "secondary" },
		{ p = { 0.14, 0.34, 0.08 }, sz = { 0.10, 0.26, 0.10 }, c = C_SPOT, tint = "secondary" },
		{ p = { -0.14, 0.49, 0.08 }, sz = { 0.14, 0.14, 0.14 }, c = C_GLOW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.14, 0.49, 0.08 }, sz = { 0.14, 0.14, 0.14 }, c = C_GLOW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.28, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
		{ p = { 0.28, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.32, 2.62, -0.68), {
		{ p = { -0.08, 0.04, 0 }, sz = { 0.18, 0.12, 0.14 }, c = C_GOLD, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.32, 2.62, -0.68), {
		{ p = { 0.08, 0.04, 0 }, sz = { 0.18, 0.12, 0.14 }, c = C_GOLD, tint = "primary" },
	})

	-- Tall giraffe legs: hub Y = 0.40; sole relY = -0.31, szY = 0.18 -> 0.40 - 0.31 - 0.09 = 0.00
	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.16, 0 }, sz = { 0.22, 0.78, 0.22 }, c = C_GOLD, tint = "primary" },
			{ p = { 0, -0.31, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.28, 0.40, -0.50), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.28, 0.40, -0.50), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.28, 0.40, 0.50), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.28, 0.40, 0.50), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.14, 0.72), {
		{ p = { 0, -0.18, 0.10 }, sz = { 0.10, 0.44, 0.10 }, c = C_GOLD, r = { 16, 0, 0 }, tint = "primary" },
		{ p = { 0, -0.40, 0.16 }, sz = { 0.16, 0.18, 0.16 }, c = C_SPOT, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.12, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.34, -0.56))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 2.38, -0.70))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.28, 2.60, -0.68))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.28, 2.60, -0.68))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.28, 0.80, -0.50))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.28, 0.80, -0.50))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.28, 0.80, 0.50))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.28, 0.80, 0.50))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.12, 0.68))
	end

	return session
end

return ToweringGiraffe
