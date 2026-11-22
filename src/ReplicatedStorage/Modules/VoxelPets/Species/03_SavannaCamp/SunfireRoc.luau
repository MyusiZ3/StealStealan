--!strict
-- SunfireRoc.luau
-- Reference 4: Coral Sky Manta — Vibrant Turquoise Reef Manta Ray with Branching Coral Antlers,
-- Scallop Shell Dorsal Crest, Curved Cephalic Lobes, Sweeping Translucent Aqua Wings & Sunset Fan Tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_TURQ = Color3.fromRGB(36, 194, 212)
local C_TEAL = Color3.fromRGB(22, 134, 164)
local C_AQUA_TIP = Color3.fromRGB(142, 240, 238)
local C_BELLY = Color3.fromRGB(238, 248, 254)
local C_CORAL_PINK = Color3.fromRGB(234, 88, 118)
local C_CORAL_ORANGE = Color3.fromRGB(248, 162, 74)
local C_CORAL_PLUM = Color3.fromRGB(168, 72, 122)
local C_SHELL_BLUE = Color3.fromRGB(166, 218, 236)
local C_SHELL_CREAM = Color3.fromRGB(248, 232, 186)
local C_EYE_GOLD = Color3.fromRGB(255, 232, 98)
local C_EYE_DARK = Color3.fromRGB(22, 42, 52)

local SunfireRoc = {
	Id = "SunfireRoc",
	DisplayName = "Coral Sky Manta",
	Archetype = "WingedDrake" :: RigCore.ArchetypeId,
	VisualStyle = "Voxel" :: "Voxel",
	DefaultScale = 1.34,
	AccentColor = C_TURQ,
}

function SunfireRoc.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.70, 1.06, 2.04), C_TURQ)

	-- 1. BROAD STREAMLINED MANTA DISC BODY (Hub Y = 0.62 -> white belly keel bottom = 0.62 - 0.48 - 0.14 = 0.00)
	local torsoVoxels: { VoxelSpec } = {
		{ p = { 0, 0.06, 0.00 }, sz = { 1.56, 0.76, 1.72 }, c = C_TURQ, tint = "primary" },
		{ p = { 0, 0.34, -0.06 }, sz = { 1.24, 0.28, 1.38 }, c = C_TEAL, tint = "primary" },
		{ p = { 0, -0.48, -0.04 }, sz = { 1.10, 0.28, 1.46 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, -0.26, -0.08 }, sz = { 1.34, 0.22, 1.58 }, c = C_BELLY, tint = "secondary" },
		-- Coral reef stripe patterns on dorsal disc
		{ p = { 0, 0.50, -0.18 }, sz = { 0.84, 0.08, 0.22 }, c = C_CORAL_PINK, tint = "secondary" },
		{ p = { 0, 0.50, 0.28 }, sz = { 0.68, 0.08, 0.20 }, c = C_CORAL_ORANGE, tint = "secondary" },
		-- Iconic row of pastel sea-blue & cream scallop shells along the spine!
		{ p = { 0, 0.62, -0.44 }, sz = { 0.38, 0.34, 0.34 }, c = C_SHELL_CREAM, r = { 10, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.66, -0.08 }, sz = { 0.46, 0.42, 0.42 }, c = C_SHELL_BLUE, r = { 6, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.62, 0.30 }, sz = { 0.40, 0.36, 0.36 }, c = C_SHELL_BLUE, r = { -4, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.54, 0.62 }, sz = { 0.32, 0.28, 0.28 }, c = C_SHELL_CREAM, r = { -10, 0, 0 }, tint = "keep" },
	}

	-- 2. SHORT STREAMLINED NECK TRANSITION
	local neckVoxels: { VoxelSpec } = {
		{ p = { 0, 0.04, 0.00 }, sz = { 1.24, 0.56, 0.58 }, c = C_TURQ, tint = "primary" },
		{ p = { 0, -0.22, -0.02 }, sz = { 1.02, 0.22, 0.52 }, c = C_BELLY, tint = "secondary" },
	}

	-- 3. WIDE SMILING MANTA HEAD, GOLDEN EYES, CEPHALIC HORNS & BRANCHING CORAL ANTLERS
	local headVoxels: { VoxelSpec } = {
		{ p = { 0, 0.06, -0.06 }, sz = { 1.32, 0.54, 0.84 }, c = C_TURQ, tint = "primary" },
		{ p = { 0, -0.18, -0.14 }, sz = { 1.12, 0.22, 0.72 }, c = C_BELLY, tint = "secondary" },
		-- Bright coral-orange & pink flame streaks on brow
		{ p = { 0, 0.35, -0.20 }, sz = { 0.66, 0.08, 0.42 }, c = C_CORAL_PINK, tint = "secondary" },
		{ p = { 0, 0.38, -0.34 }, sz = { 0.44, 0.07, 0.24 }, c = C_CORAL_ORANGE, tint = "keep" },
	}
	for _, side in ipairs({ -1, 1 }) do
		-- Big expressive glowing golden eyes
		table.insert(headVoxels, { p = { side * 0.60, 0.02, -0.34 }, sz = { 0.14, 0.24, 0.24 }, c = C_EYE_DARK, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.65, 0.02, -0.35 }, sz = { 0.10, 0.18, 0.18 }, c = C_EYE_GOLD, m = Enum.Material.Neon, tint = "keep" })
		-- Curved cephalic horn lobes framing the face + golden-orange coral edges
		table.insert(headVoxels, { p = { side * 0.68, -0.08, -0.64 }, sz = { 0.22, 0.22, 0.54 }, c = C_TURQ, r = { 8, side * 22, 0 }, tint = "primary" })
		table.insert(headVoxels, { p = { side * 0.58, -0.14, -0.92 }, sz = { 0.16, 0.16, 0.32 }, c = C_AQUA_TIP, r = { 12, side * 42, 0 }, tint = "secondary" })
		table.insert(headVoxels, { p = { side * 0.84, -0.04, -0.44 }, sz = { 0.22, 0.14, 0.34 }, c = C_CORAL_ORANGE, r = { 0, side * 26, side * 14 }, tint = "keep" })
		-- Tall branching pink-coral antlers rising gracefully behind brow!
		table.insert(headVoxels, { p = { side * 0.36, 0.56, 0.04 }, sz = { 0.14, 0.64, 0.14 }, c = C_CORAL_PINK, r = { -22, 0, side * -18 }, tint = "secondary" })
		table.insert(headVoxels, { p = { side * 0.50, 0.92, 0.18 }, sz = { 0.12, 0.46, 0.12 }, c = C_CORAL_ORANGE, r = { -28, 0, side * -24 }, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.60, 0.74, 0.06 }, sz = { 0.10, 0.30, 0.10 }, c = C_CORAL_PINK, r = { -16, 0, side * -48 }, tint = "secondary" })
	end

	-- 4. MASSIVE SWEEPING CORAL MANTA WINGS (WingL/WingTipL & WingR/WingTipR)
	local function makeMantaWings(side: number): ({ VoxelSpec }, { VoxelSpec })
		local inner: { VoxelSpec } = {
			-- Thick turquoise inner manta wing
			{ p = { side * 0.54, 0.04, 0.04 }, sz = { 1.18, 0.22, 1.32 }, c = C_TURQ, r = { 0, side * -14, side * 6 }, tint = "primary" },
			-- Trailing crimson-pink & plum coral vein fronds
			{ p = { side * 0.56, 0.14, 0.36 }, sz = { 0.92, 0.10, 0.42 }, c = C_CORAL_PINK, r = { 0, side * -18, side * 6 }, tint = "secondary" },
			{ p = { side * 0.48, 0.06, 0.68 }, sz = { 0.74, 0.12, 0.26 }, c = C_CORAL_PLUM, r = { 0, side * -24, side * 6 }, tint = "secondary" },
			{ p = { side * 0.52, -0.08, -0.14 }, sz = { 0.96, 0.12, 0.72 }, c = C_BELLY, r = { 0, side * -14, side * 6 }, tint = "secondary" },
		}
		local outer: { VoxelSpec } = {
			-- Sweeping translucent sea-aqua outer manta blade
			{ p = { side * 0.56, 0.14, 0.12 }, sz = { 1.18, 0.16, 0.92 }, c = C_AQUA_TIP, tr = 0.16, r = { 0, side * -22, side * 14 }, tint = "secondary" },
			{ p = { side * 1.16, 0.32, 0.26 }, sz = { 0.62, 0.12, 0.48 }, c = C_AQUA_TIP, tr = 0.22, r = { 0, side * -28, side * 22 }, tint = "secondary" },
			-- Coral-orange & pink reef veins stretching toward wingtip
			{ p = { side * 0.52, 0.22, 0.34 }, sz = { 0.88, 0.08, 0.26 }, c = C_CORAL_ORANGE, r = { 0, side * -24, side * 14 }, tint = "keep" },
			{ p = { side * 0.48, 0.18, -0.24 }, sz = { 0.98, 0.12, 0.18 }, c = C_TURQ, r = { 0, side * -22, side * 14 }, tint = "primary" },
		}
		return inner, outer
	end

	-- 5. SUBTLE VENTRAL STABILIZER & PELVIC FINS (LegFL/FR/BL/BR)
	local function makeVentralFin(side: number, isBack: boolean): { VoxelSpec }
		return {
			{
				p = { side * 0.14, 0.00, 0.10 },
				sz = { if isBack then 0.38 else 0.28, 0.12, if isBack then 0.46 else 0.30 },
				c = if isBack then C_CORAL_PINK else C_TEAL,
				r = { 0, side * -24, side * -14 },
				tint = "secondary",
			},
		}
	end

	-- 6. STREAMLINED TAIL ENDING IN VIBRANT SUNSET-CORAL FAN FIN
	local tail1Voxels: { VoxelSpec } = {
		{ p = { 0, 0.02, 0.34 }, sz = { 0.58, 0.40, 0.78 }, c = C_TURQ, tint = "primary" },
		{ p = { 0, 0.24, 0.38 }, sz = { 0.16, 0.24, 0.36 }, c = C_CORAL_ORANGE, r = { -20, 0, 0 }, tint = "keep" },
	}
	local tail2Voxels: { VoxelSpec } = {
		{ p = { 0, 0.00, 0.36 }, sz = { 0.32, 0.26, 0.82 }, c = C_TEAL, tint = "primary" },
	}
	local tail3Voxels: { VoxelSpec } = {
		{ p = { 0, 0.00, 0.24 }, sz = { 0.22, 0.18, 0.56 }, c = C_TURQ, tint = "primary" },
		-- Broad fan-shaped coral-pink & sunset-orange tail fin!
		{ p = { 0, 0.02, 0.68 }, sz = { 0.88, 0.12, 0.58 }, c = C_CORAL_PINK, tint = "secondary" },
		{ p = { 0, 0.04, 0.96 }, sz = { 1.06, 0.10, 0.34 }, c = C_CORAL_ORANGE, tint = "keep" },
		{ p = { -0.26, 0.08, 0.72 }, sz = { 0.12, 0.08, 0.54 }, c = C_TURQ, r = { 0, -18, 0 }, tint = "primary" },
		{ p = { 0.26, 0.08, 0.72 }, sz = { 0.12, 0.08, 0.54 }, c = C_TURQ, r = { 0, 18, 0 }, tint = "primary" },
	}

	local torso = session:AddBone("Torso", Vector3.new(0, 0.62, 0), torsoVoxels)
	local neck = session:AddBone("Neck", Vector3.new(0, 0.68, -0.94), neckVoxels)
	local head = session:AddBone("Head", Vector3.new(0, 0.70, -1.42), headVoxels)

	local wLIn, wLOut = makeMantaWings(-1)
	local wRIn, wROut = makeMantaWings(1)
	local wingL = session:AddBone("WingL", Vector3.new(-0.74, 0.72, -0.10), wLIn)
	local wingTipL = session:AddBone("WingTipL", Vector3.new(-1.82, 0.78, 0.08), wLOut)
	local wingR = session:AddBone("WingR", Vector3.new(0.74, 0.72, -0.10), wRIn)
	local wingTipR = session:AddBone("WingTipR", Vector3.new(1.82, 0.78, 0.08), wROut)

	local legFL = session:AddBone("LegFL", Vector3.new(-0.56, 0.34, -0.34), makeVentralFin(-1, false))
	local legFR = session:AddBone("LegFR", Vector3.new(0.56, 0.34, -0.34), makeVentralFin(1, false))
	local legBL = session:AddBone("LegBL", Vector3.new(-0.46, 0.38, 0.58), makeVentralFin(-1, true))
	local legBR = session:AddBone("LegBR", Vector3.new(0.46, 0.38, 0.58), makeVentralFin(1, true))

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.62, 0.88), tail1Voxels)
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.62, 1.60), tail2Voxels)
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 0.62, 2.34), tail3Voxels)

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.62, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.66, -0.84))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.70, -1.22))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.72, 0.72, -0.10))
		session:AttachMotor("WingTipLJoint", wingL, wingTipL, Vector3.new(-1.76, 0.78, 0.06))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.72, 0.72, -0.10))
		session:AttachMotor("WingTipRJoint", wingR, wingTipR, Vector3.new(1.76, 0.78, 0.06))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.52, 0.36, -0.34))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.52, 0.36, -0.34))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.44, 0.40, 0.58))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.44, 0.40, 0.58))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.62, 0.84))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.62, 1.56))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 0.62, 2.30))

		VFXPresets.AttachWingTrails(wingTipL, wingTipR, s, Vector3.new(-1.35, 0.36, 0.28), Vector3.new(1.35, 0.36, 0.28), 0.14, C_AQUA_TIP, C_CORAL_PINK, 0.62, "CoralMantaWingTrail")
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.32, 0), "CoralReefMistVFX", { C_AQUA_TIP, C_CORAL_ORANGE, C_CORAL_PINK }, 10, 0.30)
	end

	return session
end

return SunfireRoc
