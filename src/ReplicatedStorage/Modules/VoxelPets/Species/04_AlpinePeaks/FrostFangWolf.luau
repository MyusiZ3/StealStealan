--!strict
-- FrostFangWolf.luau (Alpine Peaks #43 — Rare)
-- Ice-blue Frost Fang Wolf with glowing cyan crystal fangs and frost spikes on shoulders/tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_ICE_BLUE = Color3.fromRGB(142, 208, 248)
local C_WHITE = Color3.fromRGB(238, 248, 255)
local C_CYAN = Color3.fromRGB(0, 232, 255)
local C_DARK = Color3.fromRGB(18, 28, 42)

local FrostFangWolf = {
	Id = "FrostFangWolf",
	DisplayName = "Frost Fang Wolf",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.16,
	AccentColor = C_CYAN,
}

function FrostFangWolf.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.04, 1.10, 1.66), C_ICE_BLUE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.88, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.86, 0.66, 1.42 }, c = C_ICE_BLUE, tint = "primary" },
		{ p = { 0, -0.22, 0 }, sz = { 0.70, 0.24, 1.28 }, c = C_WHITE, tint = "secondary" },
		-- Shoulder frost crystal spikes
		{ p = { -0.34, 0.40, -0.36 }, sz = { 0.16, 0.34, 0.16 }, c = C_CYAN, m = Enum.Material.Neon, r = { 16, 0, 18 }, tint = "keep" },
		{ p = { 0.34, 0.40, -0.36 }, sz = { 0.16, 0.34, 0.16 }, c = C_CYAN, m = Enum.Material.Neon, r = { 16, 0, -18 }, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.06, -0.70), {
		{ p = { 0, 0.04, -0.02 }, sz = { 0.72, 0.62, 0.48 }, c = C_WHITE, r = { 12, 0, 0 }, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.26, -1.04), {
		{ p = { 0, 0, 0 }, sz = { 0.76, 0.56, 0.68 }, c = C_ICE_BLUE, tint = "primary" },
		{ p = { 0, -0.08, -0.40 }, sz = { 0.46, 0.28, 0.32 }, c = C_WHITE, tint = "secondary" },
		{ p = { 0, -0.02, -0.56 }, sz = { 0.14, 0.10, 0.08 }, c = C_DARK, tint = "keep" },
		-- Long glowing cyan crystal fangs
		{ p = { -0.14, -0.22, -0.48 }, sz = { 0.08, 0.24, 0.08 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.14, -0.22, -0.48 }, sz = { 0.08, 0.24, 0.08 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.39, 0.08, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.39, 0.08, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.28, 1.56, -0.92), {
		{ p = { 0, 0.14, 0 }, sz = { 0.16, 0.32, 0.14 }, c = C_ICE_BLUE, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.28, 1.56, -0.92), {
		{ p = { 0, 0.14, 0 }, sz = { 0.16, 0.32, 0.14 }, c = C_ICE_BLUE, tint = "primary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.24, 0.48, 0.24 }, c = C_ICE_BLUE, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.28, 0.18, 0.30 }, c = C_WHITE, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.30, 0.27, -0.50), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.30, 0.27, -0.50), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.30, 0.27, 0.50), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.30, 0.27, 0.50), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.94, 0.74), {
		{ p = { 0, 0.08, 0.28 }, sz = { 0.28, 0.28, 0.62 }, c = C_ICE_BLUE, r = { 18, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.22, 0.44 }, sz = { 0.16, 0.28, 0.18 }, c = C_CYAN, m = Enum.Material.Neon, r = { 26, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.88, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.98, -0.62))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.18, -0.90))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.28, 1.52, -0.92))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.28, 1.52, -0.92))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.30, 0.56, -0.50))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.30, 0.56, -0.50))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.30, 0.56, 0.50))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.30, 0.56, 0.50))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.92, 0.70))
	end

	return session
end

return FrostFangWolf
