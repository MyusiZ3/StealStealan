--!strict
-- ElectricEel.luau (Mangrove Swamp #19 — Rare)
-- Sinuous Shock Swamp Eel with glowing cyan/volt-yellow dorsal ridge,
-- cheek fins (EarL/R), pectoral fins (LegFL/FR), and 3-segment lightning tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_CYAN = Color3.fromRGB(72, 204, 255)
local C_DEEP = Color3.fromRGB(32, 92, 138)
local C_YELLOW = Color3.fromRGB(255, 238, 84)
local C_WHITE = Color3.fromRGB(244, 252, 255)
local C_DARK = Color3.fromRGB(18, 28, 42)

local ElectricEel = {
	Id = "ElectricEel",
	DisplayName = "Shock Swamp Eel",
	Archetype = "EasternSerpent" :: RigCore.ArchetypeId,
	DefaultScale = 1.12,
	AccentColor = C_CYAN,
}

function ElectricEel.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.84, 0.78, 2.20), C_CYAN)

	-- Torso hub at Y=0.44; belly fin reaches relY=-0.36, szY=0.16 -> 0.44 - 0.36 - 0.08 = 0.00
	local torso = session:AddBone("Torso", Vector3.new(0, 0.44, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.74, 0.62, 1.72 }, c = C_CYAN, tint = "primary" },
		{ p = { 0, -0.36, 0 }, sz = { 0.56, 0.16, 1.56 }, c = C_DEEP, tint = "secondary" },
		-- Glowing neon lightning dorsal fin
		{ p = { 0, 0.40, 0.04 }, sz = { 0.16, 0.28, 1.54 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.38, 0.04, -0.24 }, sz = { 0.08, 0.14, 0.64 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.38, 0.04, -0.24 }, sz = { 0.08, 0.14, 0.64 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.54, -0.92), {
		{ p = { 0, 0, 0 }, sz = { 0.60, 0.54, 0.52 }, c = C_CYAN, tint = "primary" },
		{ p = { 0, -0.26, 0 }, sz = { 0.46, 0.14, 0.42 }, c = C_DEEP, tint = "secondary" },
		{ p = { 0, 0.34, 0.04 }, sz = { 0.14, 0.22, 0.38 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.66, -1.34), {
		{ p = { 0, 0, 0 }, sz = { 0.70, 0.52, 0.68 }, c = C_CYAN, tint = "primary" },
		{ p = { 0, -0.08, -0.38 }, sz = { 0.54, 0.32, 0.34 }, c = C_DEEP, tint = "secondary" },
		{ p = { 0, 0.30, 0.06 }, sz = { 0.16, 0.20, 0.40 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" },
		-- Electric glowing eyes
		{ p = { -0.36, 0.08, -0.18 }, sz = { 0.08, 0.16, 0.20 }, c = C_WHITE, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.36, 0.08, -0.18 }, sz = { 0.08, 0.16, 0.20 }, c = C_WHITE, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.38, 0.08, -0.20 }, sz = { 0.06, 0.08, 0.08 }, c = C_DARK, tint = "keep" },
		{ p = { 0.38, 0.08, -0.20 }, sz = { 0.06, 0.08, 0.08 }, c = C_DARK, tint = "keep" },
	})

	local function makeFinEar(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.14, 0.02, 0.10 }, sz = { 0.30, 0.16, 0.36 }, c = C_YELLOW, m = Enum.Material.Neon, r = { 0, side * -26, side * 12 }, tint = "keep" },
		}
	end
	local function makeSideFin(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.16, -0.02, 0.04 }, sz = { 0.34, 0.14, 0.32 }, c = C_DEEP, r = { 0, side * -18, side * -14 }, tint = "secondary" },
			{ p = { side * 0.26, -0.04, 0.06 }, sz = { 0.20, 0.10, 0.22 }, c = C_YELLOW, m = Enum.Material.Neon, r = { 0, side * -18, side * -14 }, tint = "keep" },
		}
	end

	local earL = session:AddBone("EarL", Vector3.new(-0.34, 0.68, -1.16), makeFinEar(-1))
	local earR = session:AddBone("EarR", Vector3.new(0.34, 0.68, -1.16), makeFinEar(1))
	local legFL = session:AddBone("LegFL", Vector3.new(-0.38, 0.38, -0.58), makeSideFin(-1))
	local legFR = session:AddBone("LegFR", Vector3.new(0.38, 0.38, -0.58), makeSideFin(1))
	local legBL = session:AddBone("LegBL", Vector3.new(-0.36, 0.38, 0.48), makeSideFin(-1))
	local legBR = session:AddBone("LegBR", Vector3.new(0.36, 0.38, 0.48), makeSideFin(1))

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.44, 0.88), {
		{ p = { 0, 0, 0.34 }, sz = { 0.56, 0.50, 0.78 }, c = C_CYAN, tint = "primary" },
		{ p = { 0, 0.32, 0.34 }, sz = { 0.14, 0.24, 0.66 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.46, 1.62), {
		{ p = { 0, 0, 0.32 }, sz = { 0.40, 0.40, 0.72 }, c = C_DEEP, tint = "secondary" },
		{ p = { 0, 0.26, 0.32 }, sz = { 0.12, 0.22, 0.60 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" },
	})
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 0.48, 2.30), {
		{ p = { 0, 0, 0.34 }, sz = { 0.20, 0.36, 0.76 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0, 0, 0.74 }, sz = { 0.12, 0.52, 0.32 }, c = C_CYAN, tint = "primary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.44, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.50, -0.82))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.62, -1.16))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.32, 0.68, -1.16))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.32, 0.68, -1.16))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.36, 0.40, -0.58))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.36, 0.40, -0.58))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.34, 0.40, 0.48))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.34, 0.40, 0.48))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.44, 0.84))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.46, 1.58))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 0.48, 2.26))
	end

	return session
end

return ElectricEel
