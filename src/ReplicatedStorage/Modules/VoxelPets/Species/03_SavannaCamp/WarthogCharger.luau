--!strict
-- WarthogCharger.luau (Savanna Camp #25 — Common)
-- Stocky Tusk Warthog with 4 curved ivory tusks and blazing orange mohawk mane.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_HIDE = Color3.fromRGB(128, 86, 68)
local C_BELLY = Color3.fromRGB(98, 64, 50)
local C_IVORY = Color3.fromRGB(242, 232, 204)
local C_FLAME = Color3.fromRGB(255, 168, 58)
local C_DARK = Color3.fromRGB(26, 20, 18)

local WarthogCharger = {
	Id = "WarthogCharger",
	DisplayName = "Tusk Warthog",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.08,
	AccentColor = C_FLAME,
}

function WarthogCharger.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.16, 0.96, 1.62), C_HIDE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.84, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.06, 0.78, 1.38 }, c = C_HIDE, tint = "primary" },
		{ p = { 0, -0.26, 0 }, sz = { 0.86, 0.28, 1.22 }, c = C_BELLY, tint = "secondary" },
		-- Fiery mohawk ridge
		{ p = { 0, 0.48, -0.34 }, sz = { 0.20, 0.26, 0.34 }, c = C_FLAME, r = { 14, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.46, 0.08 }, sz = { 0.18, 0.22, 0.34 }, c = C_FLAME, r = { 14, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.42, 0.46 }, sz = { 0.14, 0.18, 0.28 }, c = C_FLAME, r = { 14, 0, 0 }, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.92, -0.70), {
		{ p = { 0, 0, 0 }, sz = { 0.78, 0.62, 0.44 }, c = C_HIDE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.96, -1.08), {
		{ p = { 0, 0.04, 0 }, sz = { 0.90, 0.64, 0.72 }, c = C_HIDE, tint = "primary" },
		{ p = { 0, -0.06, -0.44 }, sz = { 0.64, 0.36, 0.32 }, c = C_BELLY, tint = "secondary" },
		-- 4 Curved ivory tusks
		{ p = { -0.34, -0.02, -0.44 }, sz = { 0.14, 0.34, 0.14 }, c = C_IVORY, r = { 18, 0, -24 }, tint = "keep" },
		{ p = { 0.34, -0.02, -0.44 }, sz = { 0.14, 0.34, 0.14 }, c = C_IVORY, r = { 18, 0, 24 }, tint = "keep" },
		{ p = { -0.26, -0.18, -0.48 }, sz = { 0.10, 0.20, 0.10 }, c = C_IVORY, r = { 12, 0, -18 }, tint = "keep" },
		{ p = { 0.26, -0.18, -0.48 }, sz = { 0.10, 0.20, 0.10 }, c = C_IVORY, r = { 12, 0, 18 }, tint = "keep" },
		-- Crest & eyes
		{ p = { 0, 0.40, 0.06 }, sz = { 0.22, 0.22, 0.44 }, c = C_FLAME, tint = "keep" },
		{ p = { -0.46, 0.12, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_FLAME, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.46, 0.12, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_FLAME, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.46, 1.24, -0.92), {
		{ p = { -0.08, 0.12, 0 }, sz = { 0.16, 0.26, 0.14 }, c = C_HIDE, r = { 0, 0, 22 }, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.46, 1.24, -0.92), {
		{ p = { 0.08, 0.12, 0 }, sz = { 0.16, 0.26, 0.14 }, c = C_HIDE, r = { 0, 0, -22 }, tint = "primary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.28, 0.48, 0.28 }, c = C_HIDE, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.30, 0.18, 0.34 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.36, 0.27, -0.48), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.36, 0.27, -0.48), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.36, 0.27, 0.48), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.36, 0.27, 0.48), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.94, 0.72), {
		{ p = { 0, 0.14, 0.14 }, sz = { 0.12, 0.34, 0.12 }, c = C_HIDE, r = { 28, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.32, 0.24 }, sz = { 0.18, 0.18, 0.18 }, c = C_FLAME, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.84, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.88, -0.62))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.94, -0.90))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.42, 1.22, -0.92))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.42, 1.22, -0.92))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.36, 0.56, -0.48))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.36, 0.56, -0.48))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.36, 0.56, 0.48))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.36, 0.56, 0.48))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.92, 0.68))
	end

	return session
end

return WarthogCharger
