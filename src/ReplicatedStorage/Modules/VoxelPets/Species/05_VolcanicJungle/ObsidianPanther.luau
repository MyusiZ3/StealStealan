--!strict
-- ObsidianPanther.luau (Volcanic Jungle #54 — Uncommon)
-- Sleek jet-black Obsidian Panther with glowing amethyst-magenta crystal cracks.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_OBSIDIAN = Color3.fromRGB(36, 34, 46)
local C_VIOLET = Color3.fromRGB(168, 72, 255)
local C_MAGENTA = Color3.fromRGB(255, 112, 245)

local ObsidianPanther = {
	Id = "ObsidianPanther",
	DisplayName = "Obsidian Panther",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.12,
	AccentColor = C_VIOLET,
}

function ObsidianPanther.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.98, 1.04, 1.66), C_OBSIDIAN)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.86, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.82, 0.62, 1.42 }, c = C_OBSIDIAN, tint = "primary" },
		{ p = { -0.42, 0.08, -0.22 }, sz = { 0.06, 0.14, 0.64 }, c = C_VIOLET, m = Enum.Material.Neon, tint = "secondary" },
		{ p = { 0.42, 0.08, -0.22 }, sz = { 0.06, 0.14, 0.64 }, c = C_VIOLET, m = Enum.Material.Neon, tint = "secondary" },
		{ p = { 0, 0.33, 0.10 }, sz = { 0.14, 0.08, 0.82 }, c = C_MAGENTA, m = Enum.Material.Neon, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.04, -0.70), {
		{ p = { 0, 0.04, -0.02 }, sz = { 0.56, 0.48, 0.42 }, c = C_OBSIDIAN, r = { 14, 0, 0 }, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.24, -1.02), {
		{ p = { 0, 0, 0 }, sz = { 0.70, 0.52, 0.64 }, c = C_OBSIDIAN, tint = "primary" },
		{ p = { 0, -0.08, -0.34 }, sz = { 0.42, 0.26, 0.24 }, c = C_OBSIDIAN, tint = "primary" },
		{ p = { -0.36, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.16 }, c = C_MAGENTA, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.36, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.16 }, c = C_MAGENTA, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.28, 1.50, -0.92), {
		{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.18, 0.14 }, c = C_VIOLET, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.28, 1.50, -0.92), {
		{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.18, 0.14 }, c = C_VIOLET, tint = "secondary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.24, 0.48, 0.24 }, c = C_OBSIDIAN, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.28, 0.18, 0.30 }, c = C_VIOLET, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.28, 0.27, -0.50), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.28, 0.27, -0.50), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.28, 0.27, 0.50), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.28, 0.27, 0.50), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.90, 0.74), {
		{ p = { 0, 0.04, 0.28 }, sz = { 0.18, 0.18, 0.60 }, c = C_OBSIDIAN, r = { 12, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.02, 1.32), {
		{ p = { 0, 0.08, 0.24 }, sz = { 0.16, 0.16, 0.50 }, c = C_MAGENTA, m = Enum.Material.Neon, r = { 18, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.86, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.98, -0.62))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.18, -0.90))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.28, 1.48, -0.92))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.28, 1.48, -0.92))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.28, 0.56, -0.50))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.28, 0.56, -0.50))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.28, 0.56, 0.50))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.28, 0.56, 0.50))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.88, 0.70))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.00, 1.28))
	end

	return session
end

return ObsidianPanther
