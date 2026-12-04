--!strict
-- InfernoPhoenix.luau (Volcanic Jungle #62 — Legendary)
-- Majestic Inferno Phoenix (WingedAvian) with solar crown crest, layered flame wings, and ribbon tail VFX.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_FLAME = Color3.fromRGB(255, 112, 36)
local C_GOLD = Color3.fromRGB(255, 232, 72)
local C_WHITE = Color3.fromRGB(255, 255, 255)
local C_CRIMSON = Color3.fromRGB(214, 46, 36)

local InfernoPhoenix = {
	Id = "InfernoPhoenix",
	DisplayName = "Inferno Phoenix",
	Archetype = "WingedAvian" :: RigCore.ArchetypeId,
	DefaultScale = 1.28,
	AccentColor = C_GOLD,
}

function InfernoPhoenix.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.88, 1.38, 1.88), C_FLAME)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.92, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.84, 0.74, 1.04 }, c = C_FLAME, tint = "primary" },
		{ p = { 0, -0.06, -0.18 }, sz = { 0.68, 0.54, 0.78 }, c = C_GOLD, m = Enum.Material.Neon, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.26, -0.34), {
		{ p = { 0, 0.08, -0.04 }, sz = { 0.44, 0.52, 0.40 }, c = C_FLAME, r = { 16, 0, 0 }, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.62, -0.48), {
		{ p = { 0, 0, 0 }, sz = { 0.58, 0.48, 0.56 }, c = C_FLAME, tint = "primary" },
		{ p = { 0, -0.04, -0.34 }, sz = { 0.24, 0.18, 0.28 }, c = C_GOLD, tint = "secondary" },
		-- Solar feather crown crest
		{ p = { 0, 0.34, 0.14 }, sz = { 0.16, 0.38, 0.44 }, c = C_GOLD, m = Enum.Material.Neon, r = { -26, 0, 0 }, tint = "keep" },
		{ p = { -0.16, 0.30, 0.16 }, sz = { 0.12, 0.28, 0.34 }, c = C_CRIMSON, r = { -22, 0, 14 }, tint = "keep" },
		{ p = { 0.16, 0.30, 0.16 }, sz = { 0.12, 0.28, 0.34 }, c = C_CRIMSON, r = { -22, 0, -14 }, tint = "keep" },
		{ p = { -0.30, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_WHITE, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.30, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_WHITE, m = Enum.Material.Neon, tint = "keep" },
	})

	local function makeFlameWing(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.42, 0.08, 0.08 }, sz = { 0.88, 0.16, 0.58 }, c = C_CRIMSON, r = { 0, 0, side * 14 }, tint = "primary" },
			{ p = { side * 0.68, 0.18, 0.20 }, sz = { 0.72, 0.12, 0.44 }, c = C_FLAME, m = Enum.Material.Neon, r = { 0, 0, side * 20 }, tint = "secondary" },
			{ p = { side * 0.92, 0.28, 0.30 }, sz = { 0.48, 0.10, 0.32 }, c = C_GOLD, m = Enum.Material.Neon, r = { 0, 0, side * 26 }, tint = "keep" },
		}
	end

	local wingL = session:AddBone("WingL", Vector3.new(-0.44, 1.04, -0.02), makeFlameWing(-1))
	local wingR = session:AddBone("WingR", Vector3.new(0.44, 1.04, -0.02), makeFlameWing(1))

	-- Talon legs: hub Y = 0.24; sole relY = -0.16, szY = 0.16 -> 0.24 - 0.16 - 0.08 = 0.00
	local function makeTalon(): { VoxelSpec }
		return {
			{ p = { 0, 0.14, 0 }, sz = { 0.18, 0.42, 0.18 }, c = C_GOLD, tint = "secondary" },
			{ p = { 0, -0.16, -0.06 }, sz = { 0.24, 0.16, 0.30 }, c = C_GOLD, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.22, 0.24, 0), makeTalon())
	local legFR = session:AddBone("LegFR", Vector3.new(0.22, 0.24, 0), makeTalon())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.88, 0.54), {
		{ p = { 0, 0.04, 0.28 }, sz = { 0.44, 0.16, 0.60 }, c = C_CRIMSON, r = { 10, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.94, 1.10), {
		{ p = { 0, 0.06, 0.28 }, sz = { 0.34, 0.14, 0.58 }, c = C_FLAME, m = Enum.Material.Neon, r = { 16, 0, 0 }, tint = "secondary" },
	})
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 1.04, 1.62), {
		{ p = { 0, 0.08, 0.28 }, sz = { 0.24, 0.12, 0.56 }, c = C_GOLD, m = Enum.Material.Neon, r = { 22, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.92, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.14, -0.28))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.50, -0.44))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.40, 1.04, -0.02))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.40, 1.04, -0.02))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.22, 0.54, 0))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.22, 0.54, 0))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.86, 0.50))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.92, 1.06))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 1.02, 1.58))

		VFXPresets.AttachTailTrail(tail3, s, Vector3.new(0, 0.18, 0.42), Vector3.new(0, -0.02, 0.42), C_GOLD, C_FLAME, 0.60, "InfernoPhoenixTrail")
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.30, 0), "InfernoPhoenixAura", { C_GOLD, C_FLAME, C_WHITE }, 12, 0.36)
	end

	return session
end

return InfernoPhoenix
