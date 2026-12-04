--!strict
-- KomodoDrake.luau (Volcanic Jungle #57 — Rare)
-- Muscular Komodo Fire Drake with forked flame tongue and glowing magma dorsal spikes.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_SCALE = Color3.fromRGB(124, 48, 42)
local C_MAGMA = Color3.fromRGB(255, 152, 48)
local C_EMBER = Color3.fromRGB(255, 235, 92)
local C_DARK = Color3.fromRGB(28, 18, 18)

local KomodoDrake = {
	Id = "KomodoDrake",
	DisplayName = "Komodo Fire Drake",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.18,
	AccentColor = C_MAGMA,
}

function KomodoDrake.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.26, 0.96, 2.08), C_SCALE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.68, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.12, 0.62, 1.66 }, c = C_SCALE, tint = "primary" },
		{ p = { 0, 0.40, -0.44 }, sz = { 0.20, 0.26, 0.28 }, c = C_MAGMA, m = Enum.Material.Neon, r = { 16, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.42, 0 }, sz = { 0.22, 0.28, 0.30 }, c = C_MAGMA, m = Enum.Material.Neon, r = { 16, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.40, 0.44 }, sz = { 0.20, 0.26, 0.28 }, c = C_MAGMA, m = Enum.Material.Neon, r = { 16, 0, 0 }, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.72, -0.90), {
		{ p = { 0, 0, 0 }, sz = { 0.82, 0.52, 0.44 }, c = C_SCALE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.78, -1.32), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.50, 0.74 }, c = C_SCALE, tint = "primary" },
		{ p = { 0, -0.04, -0.48 }, sz = { 0.62, 0.32, 0.42 }, c = C_DARK, tint = "keep" },
		-- Forked flame tongue
		{ p = { 0, -0.14, -0.82 }, sz = { 0.14, 0.06, 0.34 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.45, 0.10, -0.18 }, sz = { 0.08, 0.14, 0.16 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.45, 0.10, -0.18 }, sz = { 0.08, 0.14, 0.16 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.34, 0.48, 0.34 }, c = C_SCALE, tint = "primary" },
			{ p = { 0, -0.18, -0.06 }, sz = { 0.38, 0.18, 0.42 }, c = C_MAGMA, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.52, 0.27, -0.52), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.52, 0.27, -0.52), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.52, 0.27, 0.52), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.52, 0.27, 0.52), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.62, 0.88), {
		{ p = { 0, 0, 0.36 }, sz = { 0.66, 0.44, 0.80 }, c = C_SCALE, tint = "primary" },
		{ p = { 0, 0.28, 0.36 }, sz = { 0.16, 0.20, 0.48 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "secondary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.58, 1.62), {
		{ p = { 0, 0, 0.34 }, sz = { 0.40, 0.28, 0.72 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.68, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.70, -0.80))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.76, -1.12))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.52, 0.54, -0.52))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.52, 0.54, -0.52))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.52, 0.54, 0.52))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.52, 0.54, 0.52))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.62, 0.82))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.58, 1.58))
	end

	return session
end

return KomodoDrake
