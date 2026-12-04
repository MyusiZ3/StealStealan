--!strict
-- BighornRam.luau (Alpine Peaks #42 — Uncommon)
-- Frost Bighorn Ram with massive curled cyan-crystal spiral horns.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_WOOL = Color3.fromRGB(168, 184, 206)
local C_SNOW = Color3.fromRGB(238, 246, 255)
local C_CRYSTAL = Color3.fromRGB(92, 224, 255)
local C_DARK = Color3.fromRGB(24, 28, 36)

local BighornRam = {
	Id = "BighornRam",
	DisplayName = "Frost Bighorn Ram",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.12,
	AccentColor = C_CRYSTAL,
}

function BighornRam.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.18, 1.14, 1.56), C_WOOL)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.88, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.94, 0.72, 1.34 }, c = C_WOOL, tint = "primary" },
		{ p = { 0, 0.24, -0.14 }, sz = { 1.02, 0.34, 0.88 }, c = C_SNOW, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.04, -0.66), {
		{ p = { 0, 0, 0 }, sz = { 0.68, 0.58, 0.44 }, c = C_SNOW, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.24, -1.00), {
		{ p = { 0, 0, 0 }, sz = { 0.72, 0.56, 0.64 }, c = C_WOOL, tint = "primary" },
		{ p = { 0, -0.08, -0.34 }, sz = { 0.46, 0.28, 0.26 }, c = C_SNOW, tint = "secondary" },
		-- Giant curled cyan-crystal bighorn spirals
		{ p = { -0.44, 0.34, 0.04 }, sz = { 0.24, 0.38, 0.44 }, c = C_CRYSTAL, m = Enum.Material.Neon, tr = 0.2, tint = "keep" },
		{ p = { 0.44, 0.34, 0.04 }, sz = { 0.24, 0.38, 0.44 }, c = C_CRYSTAL, m = Enum.Material.Neon, tr = 0.2, tint = "keep" },
		{ p = { -0.50, 0.08, 0.14 }, sz = { 0.20, 0.34, 0.34 }, c = C_SNOW, tint = "secondary" },
		{ p = { 0.50, 0.08, 0.14 }, sz = { 0.20, 0.34, 0.34 }, c = C_SNOW, tint = "secondary" },
		{ p = { -0.46, -0.04, -0.14 }, sz = { 0.18, 0.20, 0.24 }, c = C_CRYSTAL, m = Enum.Material.Neon, tr = 0.2, tint = "keep" },
		{ p = { 0.46, -0.04, -0.14 }, sz = { 0.18, 0.20, 0.24 }, c = C_CRYSTAL, m = Enum.Material.Neon, tr = 0.2, tint = "keep" },
		{ p = { -0.37, 0.06, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_CRYSTAL, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.37, 0.06, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_CRYSTAL, m = Enum.Material.Neon, tint = "keep" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.26, 0.48, 0.26 }, c = C_WOOL, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.28, 0.18, 0.30 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.32, 0.27, -0.48), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.32, 0.27, -0.48), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.32, 0.27, 0.48), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.32, 0.27, 0.48), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.94, 0.68), {
		{ p = { 0, 0.06, 0.10 }, sz = { 0.18, 0.20, 0.20 }, c = C_SNOW, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.88, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.98, -0.60))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.18, -0.88))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.32, 0.56, -0.48))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.32, 0.56, -0.48))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.32, 0.56, 0.48))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.32, 0.56, 0.48))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.92, 0.64))
	end

	return session
end

return BighornRam
