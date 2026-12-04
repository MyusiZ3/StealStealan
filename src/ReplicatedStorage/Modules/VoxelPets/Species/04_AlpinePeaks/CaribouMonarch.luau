--!strict
-- CaribouMonarch.luau (Alpine Peaks #45 — Rare)
-- Royal Caribou Monarch with glowing cyan ice-crystal crown antlers.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_TAUPE = Color3.fromRGB(158, 146, 138)
local C_ICE = Color3.fromRGB(172, 232, 255)
local C_CYAN = Color3.fromRGB(0, 245, 255)
local C_DARK = Color3.fromRGB(22, 26, 34)

local CaribouMonarch = {
	Id = "CaribouMonarch",
	DisplayName = "Caribou Monarch",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.16,
	AccentColor = C_CYAN,
}

function CaribouMonarch.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.16, 1.48, 1.68), C_TAUPE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.96, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.70, 1.44 }, c = C_TAUPE, tint = "primary" },
		{ p = { 0, 0.08, -0.54 }, sz = { 0.94, 0.56, 0.48 }, c = C_ICE, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.24, -0.68), {
		{ p = { 0, 0.08, -0.02 }, sz = { 0.58, 0.64, 0.44 }, c = C_ICE, r = { 16, 0, 0 }, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.62, -0.92), {
		{ p = { 0, 0, 0 }, sz = { 0.62, 0.52, 0.64 }, c = C_TAUPE, tint = "primary" },
		{ p = { 0, -0.08, -0.40 }, sz = { 0.44, 0.28, 0.34 }, c = C_ICE, tint = "secondary" },
		{ p = { 0, -0.02, -0.58 }, sz = { 0.16, 0.12, 0.08 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		-- Glowing cyan ice-crystal crown antlers
		{ p = { -0.24, 0.48, 0.12 }, sz = { 0.12, 0.68, 0.12 }, c = C_CYAN, m = Enum.Material.Neon, r = { -16, 0, 22 }, tint = "keep" },
		{ p = { 0.24, 0.48, 0.12 }, sz = { 0.12, 0.68, 0.12 }, c = C_CYAN, m = Enum.Material.Neon, r = { -16, 0, -22 }, tint = "keep" },
		{ p = { -0.44, 0.64, 0.06 }, sz = { 0.10, 0.38, 0.10 }, c = C_ICE, m = Enum.Material.Neon, r = { 12, 0, 32 }, tint = "keep" },
		{ p = { 0.44, 0.64, 0.06 }, sz = { 0.10, 0.38, 0.10 }, c = C_ICE, m = Enum.Material.Neon, r = { 12, 0, -32 }, tint = "keep" },
		{ p = { -0.32, 0.06, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.32, 0.06, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.34, 1.78, -0.78), {
		{ p = { -0.08, 0.06, 0 }, sz = { 0.18, 0.14, 0.14 }, c = C_TAUPE, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.34, 1.78, -0.78), {
		{ p = { 0.08, 0.06, 0 }, sz = { 0.18, 0.14, 0.14 }, c = C_TAUPE, tint = "primary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.12, 0 }, sz = { 0.22, 0.62, 0.22 }, c = C_TAUPE, tint = "primary" },
			{ p = { 0, -0.25, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.30, 0.34, -0.50), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.30, 0.34, -0.50), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.30, 0.34, 0.50), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.30, 0.34, 0.50), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.02, 0.72), {
		{ p = { 0, 0.06, 0.12 }, sz = { 0.20, 0.22, 0.22 }, c = C_ICE, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.96, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.12, -0.60))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.50, -0.82))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.32, 1.76, -0.78))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.32, 1.76, -0.78))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.30, 0.68, -0.50))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.30, 0.68, -0.50))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.30, 0.68, 0.50))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.30, 0.68, 0.50))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.00, 0.68))
	end

	return session
end

return CaribouMonarch
