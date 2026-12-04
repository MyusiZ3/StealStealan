--!strict
-- HellhoundStalker.luau (Volcanic Jungle #59 — Rare)
-- Dark-ash Blaze Hound with glowing magma ribcage bars and obsidian chain collar.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_ASH = Color3.fromRGB(52, 38, 42)
local C_MAGMA = Color3.fromRGB(255, 86, 32)
local C_GOLD = Color3.fromRGB(255, 214, 64)
local C_CHAIN = Color3.fromRGB(32, 32, 38)

local HellhoundStalker = {
	Id = "HellhoundStalker",
	DisplayName = "Blaze Hound",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.16,
	AccentColor = C_MAGMA,
}

function HellhoundStalker.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.04, 1.10, 1.66), C_ASH)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.88, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.86, 0.66, 1.42 }, c = C_ASH, tint = "primary" },
		-- Glowing magma ribcage bars
		{ p = { 0, 0.02, -0.32 }, sz = { 0.90, 0.42, 0.12 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "secondary" },
		{ p = { 0, 0.02, 0.02 }, sz = { 0.90, 0.42, 0.12 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "secondary" },
		{ p = { 0, 0.02, 0.36 }, sz = { 0.90, 0.42, 0.12 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.06, -0.70), {
		{ p = { 0, 0.04, -0.02 }, sz = { 0.64, 0.56, 0.44 }, c = C_ASH, r = { 14, 0, 0 }, tint = "primary" },
		-- Obsidian chain collar
		{ p = { 0, -0.02, -0.02 }, sz = { 0.72, 0.16, 0.52 }, c = C_CHAIN, r = { 14, 0, 0 }, tint = "keep" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.26, -1.04), {
		{ p = { 0, 0, 0 }, sz = { 0.74, 0.54, 0.68 }, c = C_ASH, tint = "primary" },
		{ p = { 0, -0.08, -0.40 }, sz = { 0.46, 0.28, 0.32 }, c = C_CHAIN, tint = "keep" },
		{ p = { -0.18, 0.34, 0.12 }, sz = { 0.10, 0.30, 0.12 }, c = C_MAGMA, m = Enum.Material.Neon, r = { -24, 0, 10 }, tint = "secondary" },
		{ p = { 0.18, 0.34, 0.12 }, sz = { 0.10, 0.30, 0.12 }, c = C_MAGMA, m = Enum.Material.Neon, r = { -24, 0, -10 }, tint = "secondary" },
		{ p = { -0.38, 0.08, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.38, 0.08, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.28, 1.54, -0.92), {
		{ p = { 0, 0.12, 0 }, sz = { 0.16, 0.28, 0.14 }, c = C_ASH, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.28, 1.54, -0.92), {
		{ p = { 0, 0.12, 0 }, sz = { 0.16, 0.28, 0.14 }, c = C_ASH, tint = "primary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.24, 0.48, 0.24 }, c = C_ASH, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.28, 0.18, 0.30 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.30, 0.27, -0.50), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.30, 0.27, -0.50), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.30, 0.27, 0.50), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.30, 0.27, 0.50), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.94, 0.74), {
		{ p = { 0, 0.08, 0.26 }, sz = { 0.18, 0.18, 0.58 }, c = C_MAGMA, m = Enum.Material.Neon, r = { 22, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.88, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.98, -0.62))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.18, -0.90))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.28, 1.50, -0.92))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.28, 1.50, -0.92))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.30, 0.56, -0.50))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.30, 0.56, -0.50))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.30, 0.56, 0.50))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.30, 0.56, 0.50))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.92, 0.70))
	end

	return session
end

return HellhoundStalker
