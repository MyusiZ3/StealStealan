--!strict
-- EmberBeetle.luau (Volcanic Jungle #51 — Common)
-- Volcanic Pyro Horn Beetle (ArachnidScorpion) with glossy crimson-obsidian shell and forked fire horn.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_CARAPACE = Color3.fromRGB(148, 42, 38)
local C_OBSIDIAN = Color3.fromRGB(36, 26, 28)
local C_FLAME = Color3.fromRGB(255, 168, 48)
local C_SUN = Color3.fromRGB(255, 245, 120)

local EmberBeetle = {
	Id = "EmberBeetle",
	DisplayName = "Pyro Horn Beetle",
	Archetype = "ArachnidScorpion" :: RigCore.ArchetypeId,
	DefaultScale = 1.04,
	AccentColor = C_FLAME,
}

function EmberBeetle.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.38, 0.96, 1.56), C_CARAPACE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.68, 0), {
		{ p = { 0, 0.06, 0 }, sz = { 1.18, 0.62, 1.36 }, c = C_CARAPACE, tint = "primary" },
		{ p = { 0, 0.40, 0.08 }, sz = { 0.88, 0.16, 1.04 }, c = C_OBSIDIAN, tint = "secondary" },
		-- Glowing lava seam down wing-shell
		{ p = { 0, 0.48, 0.08 }, sz = { 0.12, 0.10, 0.96 }, c = C_FLAME, m = Enum.Material.Neon, tint = "keep" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.68, -0.74), {
		{ p = { 0, 0, -0.10 }, sz = { 0.78, 0.44, 0.50 }, c = C_OBSIDIAN, tint = "secondary" },
		-- Forked rhino-beetle fire horn
		{ p = { 0, 0.24, -0.46 }, sz = { 0.18, 0.22, 0.54 }, c = C_FLAME, m = Enum.Material.Neon, r = { 24, 0, 0 }, tint = "keep" },
		{ p = { -0.12, 0.42, -0.72 }, sz = { 0.12, 0.24, 0.14 }, c = C_SUN, m = Enum.Material.Neon, r = { 16, 0, 14 }, tint = "keep" },
		{ p = { 0.12, 0.42, -0.72 }, sz = { 0.12, 0.24, 0.14 }, c = C_SUN, m = Enum.Material.Neon, r = { 16, 0, -14 }, tint = "keep" },
		{ p = { -0.32, 0.08, -0.24 }, sz = { 0.12, 0.12, 0.14 }, c = C_SUN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.32, 0.08, -0.24 }, sz = { 0.12, 0.12, 0.14 }, c = C_SUN, m = Enum.Material.Neon, tint = "keep" },
	})

	local function makeMandible(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.12, -0.04, -0.24 }, sz = { 0.18, 0.18, 0.46 }, c = C_FLAME, r = { 0, side * -18, 0 }, tint = "keep" },
		}
	end
	local function makeLegPair(side: number): { VoxelSpec }
		local out: { VoxelSpec } = {}
		for _, zOff in ipairs({ -0.20, 0.20 }) do
			table.insert(out, { p = { side * 0.26, 0.10, zOff }, sz = { 0.48, 0.18, 0.18 }, c = C_OBSIDIAN, r = { 0, 0, side * 20 }, tint = "secondary" })
			table.insert(out, { p = { side * 0.56, -0.14, zOff }, sz = { 0.18, 0.44, 0.18 }, c = C_CARAPACE, r = { 0, 0, side * -14 }, tint = "primary" })
			table.insert(out, { p = { side * 0.64, -0.40, zOff }, sz = { 0.16, 0.16, 0.16 }, c = C_FLAME, tint = "keep" })
		end
		return out
	end

	local wingL = session:AddBone("WingL", Vector3.new(-0.38, 0.64, -0.70), makeMandible(-1))
	local wingR = session:AddBone("WingR", Vector3.new(0.38, 0.64, -0.70), makeMandible(1))
	local legFL = session:AddBone("LegFL", Vector3.new(-0.50, 0.48, -0.28), makeLegPair(-1))
	local legFR = session:AddBone("LegFR", Vector3.new(0.50, 0.48, -0.28), makeLegPair(1))
	local legBL = session:AddBone("LegBL", Vector3.new(-0.50, 0.48, 0.34), makeLegPair(-1))
	local legBR = session:AddBone("LegBR", Vector3.new(0.50, 0.48, 0.34), makeLegPair(1))

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.68, 0))
		session:AttachMotor("HeadJoint", torso, head, Vector3.new(0, 0.68, -0.68))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.36, 0.64, -0.66))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.36, 0.64, -0.66))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.50, 0.58, -0.28))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.50, 0.58, -0.28))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.50, 0.58, 0.34))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.50, 0.58, 0.34))
	end

	return session
end

return EmberBeetle
