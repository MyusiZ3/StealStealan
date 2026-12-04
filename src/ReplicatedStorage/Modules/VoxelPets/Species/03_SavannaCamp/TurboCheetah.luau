--!strict
-- TurboCheetah.luau (Savanna Camp #33 — Epic)
-- Aerodynamic Turbo Cheetah with glowing orange speed-streak stripes, lightning-blade tail, and Epic speed trail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_GOLD = Color3.fromRGB(246, 196, 72)
local C_SPOT = Color3.fromRGB(54, 42, 34)
local C_TURBO = Color3.fromRGB(255, 132, 24)
local C_CREAM = Color3.fromRGB(252, 238, 198)
local C_DARK = Color3.fromRGB(22, 18, 16)

local TurboCheetah = {
	Id = "TurboCheetah",
	DisplayName = "Turbo Cheetah",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.16,
	AccentColor = C_TURBO,
}

function TurboCheetah.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.96, 1.04, 1.72), C_GOLD)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.86, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.80, 0.62, 1.46 }, c = C_GOLD, tint = "primary" },
		{ p = { 0, -0.22, 0 }, sz = { 0.62, 0.22, 1.32 }, c = C_CREAM, tint = "secondary" },
		-- Neon orange turbo speed streaks
		{ p = { -0.41, 0.08, 0.04 }, sz = { 0.06, 0.12, 1.14 }, c = C_TURBO, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.41, 0.08, 0.04 }, sz = { 0.06, 0.12, 1.14 }, c = C_TURBO, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0, 0.34, -0.20 }, sz = { 0.22, 0.14, 0.56 }, c = C_SPOT, tint = "secondary" },
		{ p = { 0, 0.34, 0.34 }, sz = { 0.22, 0.14, 0.34 }, c = C_SPOT, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.04, -0.74), {
		{ p = { 0, 0.04, -0.02 }, sz = { 0.54, 0.48, 0.42 }, c = C_GOLD, r = { 16, 0, 0 }, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.24, -1.06), {
		{ p = { 0, 0, 0 }, sz = { 0.68, 0.52, 0.64 }, c = C_GOLD, tint = "primary" },
		{ p = { 0, -0.08, -0.34 }, sz = { 0.42, 0.26, 0.24 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0, -0.02, -0.47 }, sz = { 0.14, 0.10, 0.08 }, c = C_DARK, tint = "keep" },
		-- Cheetah tear-streak markings & turbo eyes
		{ p = { -0.18, -0.06, -0.34 }, sz = { 0.08, 0.18, 0.08 }, c = C_SPOT, tint = "secondary" },
		{ p = { 0.18, -0.06, -0.34 }, sz = { 0.08, 0.18, 0.08 }, c = C_SPOT, tint = "secondary" },
		{ p = { -0.35, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.18 }, c = C_TURBO, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.35, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.18 }, c = C_TURBO, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.28, 1.50, -0.96), {
		{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.18, 0.14 }, c = C_SPOT, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.28, 1.50, -0.96), {
		{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.18, 0.14 }, c = C_SPOT, tint = "secondary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.22, 0.48, 0.22 }, c = C_GOLD, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_CREAM, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.28, 0.27, -0.52), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.28, 0.27, -0.52), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.28, 0.27, 0.52), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.28, 0.27, 0.52), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.90, 0.76), {
		{ p = { 0, 0.04, 0.28 }, sz = { 0.18, 0.18, 0.62 }, c = C_GOLD, r = { 12, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.02, 1.34), {
		{ p = { 0, 0.08, 0.26 }, sz = { 0.14, 0.16, 0.54 }, c = C_TURBO, m = Enum.Material.Neon, r = { 18, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.86, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.96, -0.66))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.16, -0.92))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.28, 1.48, -0.96))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.28, 1.48, -0.96))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.28, 0.56, -0.52))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.28, 0.56, -0.52))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.28, 0.56, 0.52))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.28, 0.56, 0.52))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.88, 0.72))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.00, 1.30))

		VFXPresets.AttachTailTrail(tail2, s, Vector3.new(0, 0.16, 0.44), Vector3.new(0, 0, 0.44), C_TURBO, C_GOLD, 0.45, "TurboStreakTrail")
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.24, 0), "TurboSparkVFX", { C_TURBO, C_GOLD }, 7, 0.24)
	end

	return session
end

return TurboCheetah
