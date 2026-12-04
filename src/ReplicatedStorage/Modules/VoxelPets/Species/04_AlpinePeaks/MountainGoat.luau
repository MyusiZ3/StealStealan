--!strict
-- MountainGoat.luau (Alpine Peaks #38 — Common)
-- Alpine Cliff Goat with long snowy beard and swept-back stone-ice horns.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_WHITE = Color3.fromRGB(238, 240, 244)
local C_SLATE = Color3.fromRGB(118, 112, 108)
local C_AMBER = Color3.fromRGB(255, 214, 72)
local C_DARK = Color3.fromRGB(26, 26, 30)

local MountainGoat = {
	Id = "MountainGoat",
	DisplayName = "Alpine Cliff Goat",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.08,
	AccentColor = C_AMBER,
}

function MountainGoat.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.96, 1.12, 1.50), C_WHITE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.88, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.84, 0.68, 1.30 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.24, 0 }, sz = { 0.70, 0.24, 1.16 }, c = C_SLATE, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.10, -0.62), {
		{ p = { 0, 0.06, -0.02 }, sz = { 0.54, 0.54, 0.42 }, c = C_WHITE, r = { 14, 0, 0 }, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.36, -0.88), {
		{ p = { 0, 0, 0 }, sz = { 0.62, 0.52, 0.58 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.08, -0.34 }, sz = { 0.42, 0.28, 0.30 }, c = C_SLATE, tint = "secondary" },
		-- Long snowy goat beard
		{ p = { 0, -0.32, -0.36 }, sz = { 0.20, 0.34, 0.16 }, c = C_WHITE, r = { 8, 0, 0 }, tint = "primary" },
		-- Swept-back stone horns
		{ p = { -0.18, 0.40, 0.16 }, sz = { 0.14, 0.52, 0.16 }, c = C_SLATE, r = { -34, 0, 8 }, tint = "secondary" },
		{ p = { 0.18, 0.40, 0.16 }, sz = { 0.14, 0.52, 0.16 }, c = C_SLATE, r = { -34, 0, -8 }, tint = "secondary" },
		{ p = { -0.32, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_AMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.32, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_AMBER, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.34, 1.50, -0.78), {
		{ p = { -0.08, 0.04, 0 }, sz = { 0.18, 0.12, 0.14 }, c = C_WHITE, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.34, 1.50, -0.78), {
		{ p = { 0.08, 0.04, 0 }, sz = { 0.18, 0.12, 0.14 }, c = C_WHITE, tint = "primary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.24, 0.48, 0.24 }, c = C_WHITE, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.28, 0.27, -0.46), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.28, 0.27, -0.46), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.28, 0.27, 0.46), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.28, 0.27, 0.46), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.96, 0.66), {
		{ p = { 0, 0.08, 0.10 }, sz = { 0.16, 0.22, 0.18 }, c = C_WHITE, r = { 24, 0, 0 }, tint = "primary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.88, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.02, -0.56))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.28, -0.78))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.32, 1.48, -0.78))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.32, 1.48, -0.78))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.28, 0.56, -0.46))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.28, 0.56, -0.46))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.28, 0.56, 0.46))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.28, 0.56, 0.46))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.94, 0.62))
	end

	return session
end

return MountainGoat
