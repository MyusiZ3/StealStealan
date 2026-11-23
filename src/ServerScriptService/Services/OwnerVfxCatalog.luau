--!strict
-- OwnerVfxCatalog.luau (SERVER-ONLY)
-- Faithful PetLab VFX1 Player Auras & Eye VFX with R6/R15 support & Live Custom/Rainbow Color Override.

local CollectionService = game:GetService("CollectionService")

export type OwnerCosmeticsConfig = {
	auraId: string,
	eyeId: string,
	colorMode: string, -- "Default" | "Custom" | "Rainbow"
	primaryHex: string,
	secondaryHex: string,
	intensity: number?,
}

local OwnerVfxCatalog = {}

OwnerVfxCatalog.AURA_PRESETS = {
	{ id = "None", name = "Off (No Aura)", icon = "🚫", defaultHex = "#94A3B8", desc = "Disable character aura VFX" },
	{ id = "RNG-Aura-02", name = "Celestial Starlight", icon = "✨", defaultHex = "#FFDD54", desc = "Orbiting golden starlight orbs, vortex & 4 beams" },
	{ id = "RNG-Aura-01", name = "Void Chains", icon = "⛓️", defaultHex = "#D174FF", desc = "Glowing floor rune circle with 6 rising energy chains" },
	{ id = "RNG-Aura-03", name = "Storm Cyclone", icon = "🌪️", defaultHex = "#6EFF54", desc = "Swirling energy cyclone vortex around your feet" },
	{ id = "Fire-Aura-01", name = "Inferno Body", icon = "🔥", defaultHex = "#FF5015", desc = "Blazing flame aura across your full body" },
	{ id = "Water-Aura-01", name = "Hydro Body", icon = "💧", defaultHex = "#157EFF", desc = "Flowing elemental aura across your full body" },
}

OwnerVfxCatalog.EYE_PRESETS = {
	{ id = "None", name = "Off (No Eyes)", icon = "🚫", defaultHex = "#94A3B8" },
	{ id = "Flamming-Eyes-01", name = "Flaming Eyes", icon = "🔥", defaultHex = "#FF2200" },
	{ id = "Glowing-Eyes-01", name = "Glowing Eyes", icon = "👁️", defaultHex = "#FF2A2A" },
}

OwnerVfxCatalog.COLOR_PRESETS = {
	{ name = "Imperial Gold", primary = "#FFD54F", secondary = "#FF6B35" },
	{ name = "Crimson Flame", primary = "#FF3B30", secondary = "#FF9500" },
	{ name = "Void Amethyst", primary = "#C084FC", secondary = "#6D28D9" },
	{ name = "Cyber Cyan", primary = "#00F5D4", secondary = "#0EA5E9" },
	{ name = "Emerald Storm", primary = "#4ADE80", secondary = "#059669" },
	{ name = "Sakura Rose", primary = "#FF5EA8", secondary = "#F43F5E" },
	{ name = "Pure Angelic", primary = "#FFFFFF", secondary = "#BAE6FD" },
	{ name = "Abyssal Dark", primary = "#312E81", secondary = "#0F172A" },
}

local VALID_AURAS: { [string]: boolean } = {}
for _, a in ipairs(OwnerVfxCatalog.AURA_PRESETS) do VALID_AURAS[a.id] = true end
local VALID_EYES: { [string]: boolean } = {}
for _, e in ipairs(OwnerVfxCatalog.EYE_PRESETS) do VALID_EYES[e.id] = true end

local R15_PART_FALLBACKS: { [string]: { string } } = {
	["HumanoidRootPart"] = { "HumanoidRootPart" },
	["Head"] = { "Head" },
	["Torso"] = { "Torso", "UpperTorso" },
	["Left Arm"] = { "Left Arm", "LeftUpperArm" },
	["Right Arm"] = { "Right Arm", "RightUpperArm" },
	["Left Leg"] = { "Left Leg", "LeftUpperLeg" },
	["Right Leg"] = { "Right Leg", "RightUpperLeg" },
}

local function parseHexColor(hexStr: any, fallback: Color3): Color3
	if typeof(hexStr) ~= "string" then return fallback end
	local clean = string.gsub(string.upper(hexStr), "^#", "")
	if #clean ~= 6 or not string.match(clean, "^[0-9A-F]+$") then
		return fallback
	end
	local r = tonumber(string.sub(clean, 1, 2), 16) or 255
	local g = tonumber(string.sub(clean, 3, 4), 16) or 213
	local b = tonumber(string.sub(clean, 5, 6), 16) or 79
	return Color3.fromRGB(r, g, b)
end

function OwnerVfxCatalog.NormalizeHex(hexStr: any, fallback: string): string
	if typeof(hexStr) ~= "string" then return fallback end
	local clean = string.gsub(string.upper(string.gsub(hexStr, "%s+", "")), "^#", "")
	if #clean == 6 and string.match(clean, "^[0-9A-F]+$") then
		return "#" .. clean
	end
	return fallback
end

function OwnerVfxCatalog.DefaultConfig(): OwnerCosmeticsConfig
	return {
		auraId = "RNG-Aura-02",
		eyeId = "None",
		colorMode = "Default",
		primaryHex = "#FFD54F",
		secondaryHex = "#FF6B35",
		intensity = 1.0,
	}
end

function OwnerVfxCatalog.SanitizeConfig(raw: any): OwnerCosmeticsConfig
	local def = OwnerVfxCatalog.DefaultConfig()
	if type(raw) ~= "table" then return def end
	local auraId = tostring(raw.auraId or def.auraId)
	if not VALID_AURAS[auraId] then auraId = "None" end
	local eyeId = tostring(raw.eyeId or def.eyeId)
	if not VALID_EYES[eyeId] then eyeId = "None" end
	local mode = tostring(raw.colorMode or "Default")
	if mode ~= "Default" and mode ~= "Custom" and mode ~= "Rainbow" then mode = "Default" end
	local inten = tonumber(raw.intensity) or 1.0
	if inten ~= inten then inten = 1.0 end
	return {
		auraId = auraId,
		eyeId = eyeId,
		colorMode = mode,
		primaryHex = OwnerVfxCatalog.NormalizeHex(raw.primaryHex, def.primaryHex),
		secondaryHex = OwnerVfxCatalog.NormalizeHex(raw.secondaryHex, def.secondaryHex),
		intensity = math.clamp(inten, 0.35, 1.8),
	}
end

-- Exact PetLab VFX1 data definitions
local VFX_DATA: { [string]: any } = {
	["Water-Aura-01"] = {
		["Left Leg"] = {
			atts = {
			},
			emitters = {
				{ name = "LL", att = nil, tex = "rbxassetid://16664715772", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(21, 126, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(21, 126, 255)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 1, zOff = -1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
		["Right Arm"] = {
			atts = {
			},
			emitters = {
				{ name = "RA", att = nil, tex = "rbxassetid://16664715772", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(21, 126, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(21, 126, 255)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 1, zOff = -1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
		["Head"] = {
			atts = {
			},
			emitters = {
				{ name = "H", att = nil, tex = "rbxassetid://16664715772", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(21, 126, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(21, 126, 255)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 1, zOff = -2, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
		["Right Leg"] = {
			atts = {
			},
			emitters = {
				{ name = "RL", att = nil, tex = "rbxassetid://16664715772", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(21, 126, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(21, 126, 255)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 1, zOff = -1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
		["Torso"] = {
			atts = {
			},
			emitters = {
				{ name = "T", att = nil, tex = "rbxassetid://16664715772", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(21, 126, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(21, 126, 255)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 1, zOff = -2, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
		["Left Arm"] = {
			atts = {
			},
			emitters = {
				{ name = "LA", att = nil, tex = "rbxassetid://16664715772", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(21, 126, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(21, 126, 255)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 1, zOff = -1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
	},
	["RNG-Aura-03"] = {
		["HumanoidRootPart"] = {
			atts = {
				{ id = "A13", name = "Top", cf = CFrame.new(0, 3, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A15", name = "Bottom", cf = CFrame.new(0, -3, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
			},
			emitters = {
				{ name = "idk", att = "A13", tex = "rbxassetid://17087733793", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 255, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 255, 84)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6, 0), NumberSequenceKeypoint.new(1, 6, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.293, 0, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(500, 500), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.VelocityPerpendicular, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 1, zOff = 0, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
				{ name = "idk", att = "A13", tex = "rbxassetid://17087507236", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 255, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 255, 84)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7, 0), NumberSequenceKeypoint.new(1, 7, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.293, 0, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(500, 500), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.VelocityPerpendicular, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 1, zOff = 0, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
				{ name = "idk", att = "A15", tex = "rbxassetid://17087448166", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 255, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 255, 84)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7, 0), NumberSequenceKeypoint.new(1, 7, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.499, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 2, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.VelocityPerpendicular, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
				{ name = "idk", att = "A15", tex = "rbxassetid://17087712772", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 255, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 255, 84)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(1, 3.981, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.499, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(0.5, 0.5), rate = 25, spd = NumberRange.new(15, 15), rot = NumberRange.new(-90, -90), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 360), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Front, orient = Enum.ParticleOrientation.VelocityParallel, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
				{ name = "Beam", a0 = "A13", a1 = "A15", tex = "rbxassetid://17087518099", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 255, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 255, 84)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.099, 0.501, 0), NumberSequenceKeypoint.new(0.897, 0.499, 0), NumberSequenceKeypoint.new(1, 1, 0) }), w0 = 7, w1 = 7, c0 = 0, c1 = 0, tSpd = 3, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 10, faceCam = true, lightEm = 1, lightInf = 0, bright = 5, zOff = -1 },
				{ name = "Beam", a0 = "A13", a1 = "A15", tex = "rbxassetid://1851669703", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 255, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 255, 84)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.099, 0.501, 0), NumberSequenceKeypoint.new(0.897, 0.499, 0), NumberSequenceKeypoint.new(1, 1, 0) }), w0 = 8, w1 = 8, c0 = 0, c1 = 0, tSpd = 3, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 10, faceCam = true, lightEm = 1, lightInf = 0, bright = 5, zOff = -1 },
			},
		},
	},
	["Fire-Aura-01"] = {
		["Left Leg"] = {
			atts = {
			},
			emitters = {
				{ name = "LL", att = nil, tex = "rbxassetid://16676455805", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 21)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 21)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 2, zOff = -1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
		["Right Leg"] = {
			atts = {
			},
			emitters = {
				{ name = "RL", att = nil, tex = "rbxassetid://16676455805", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 21)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 21)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 2, zOff = -1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
		["Left Arm"] = {
			atts = {
			},
			emitters = {
				{ name = "LA", att = nil, tex = "rbxassetid://16676455805", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 21)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 21)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 2, zOff = -1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
		["Right Arm"] = {
			atts = {
			},
			emitters = {
				{ name = "RA", att = nil, tex = "rbxassetid://16676455805", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 21)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 21)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 2, zOff = -1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
		["Torso"] = {
			atts = {
			},
			emitters = {
				{ name = "T", att = nil, tex = "rbxassetid://16676455805", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 21)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 21)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 2, zOff = -2, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
		["Head"] = {
			atts = {
			},
			emitters = {
				{ name = "H", att = nil, tex = "rbxassetid://16676455805", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 21)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 21)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1, 0), NumberSequenceKeypoint.new(1, 1.1, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.5, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 20, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.5, lightInf = 0, bright = 2, zOff = -2, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
	},
	["Flamming-Eyes-01"] = {
		["Head"] = {
			atts = {
				{ id = "A1", name = "EyeR", cf = CFrame.new(0.16, 0.14, -0.56, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A2", name = "EyeL", cf = CFrame.new(-0.16, 0.14, -0.56, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
			},
			emitters = {
				{ name = "RedGlow1", att = "A1", tex = "rbxassetid://14163162698", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 17, 0)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 17, 0)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4, 0), NumberSequenceKeypoint.new(1, 0.4, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0.1), NumberSequenceKeypoint.new(1, 0, 0.1) }), life = NumberRange.new(1, 1), rate = 1.5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Front, orient = Enum.ParticleOrientation.VelocityPerpendicular, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.1, lightInf = 0, bright = 5, zOff = 0.1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
				{ name = "RedGlow1", att = "A2", tex = "rbxassetid://14163162698", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 17, 0)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 17, 0)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4, 0), NumberSequenceKeypoint.new(1, 0.4, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0.1), NumberSequenceKeypoint.new(1, 0, 0.1) }), life = NumberRange.new(1, 1), rate = 1.5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Front, orient = Enum.ParticleOrientation.VelocityPerpendicular, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0.1, lightInf = 0, bright = 5, zOff = 0.1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.Grid4x4, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
			},
		},
	},
	["Glowing-Eyes-01"] = {
		["Head"] = {
			atts = {
				{ id = "A1", name = "EyeL", cf = CFrame.new(-0.16, 0.14, -0.56, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A2", name = "EyeR", cf = CFrame.new(0.16, 0.14, -0.56, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
			},
			emitters = {
				{ name = "RedGlow1", att = "A1", tex = "rbxassetid://16956515291", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(217, 18, 18)), ColorSequenceKeypoint.new(1, Color3.fromRGB(217, 18, 18)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4, 0), NumberSequenceKeypoint.new(1, 0.4, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.499, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0.1), NumberSequenceKeypoint.new(1, 0, 0.1) }), life = NumberRange.new(0.5, 0.5), rate = 6, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Front, orient = Enum.ParticleOrientation.VelocityPerpendicular, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0, lightInf = 0, bright = 5, zOff = 0.1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.Loop, flipFps = 1 },
				{ name = "RedGlow1", att = "A2", tex = "rbxassetid://16956515291", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(217, 18, 18)), ColorSequenceKeypoint.new(1, Color3.fromRGB(217, 18, 18)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4, 0), NumberSequenceKeypoint.new(1, 0.4, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.499, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0.1), NumberSequenceKeypoint.new(1, 0, 0.1) }), life = NumberRange.new(0.5, 0.5), rate = 6, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Front, orient = Enum.ParticleOrientation.VelocityPerpendicular, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 0, lightInf = 0, bright = 5, zOff = 0.1, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.Loop, flipFps = 1 },
			},
			beams = {
			},
		},
	},
	["RNG-Aura-01"] = {
		["HumanoidRootPart"] = {
			atts = {
				{ id = "A14", name = "BeamAttachment", cf = CFrame.new(-1.5, 0, -2.251, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A15", name = "BeamAttachment", cf = CFrame.new(-1.5, -3, -2.251, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A16", name = "BeamAttachment", cf = CFrame.new(1, -3, 1.749, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A17", name = "BeamAttachment", cf = CFrame.new(1, 1.5, 1.749, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A18", name = "BeamAttachment", cf = CFrame.new(0, -2.5, 3.749, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A19", name = "BeamAttachment", cf = CFrame.new(2, -3, -1.251, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A20", name = "BeamAttachment", cf = CFrame.new(0, -2.5, -3.751, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A21", name = "BeamAttachment", cf = CFrame.new(-2, -3, 0.749, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A22", name = "BeamAttachment", cf = CFrame.new(2, 2, -1.251, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A23", name = "BeamAttachment", cf = CFrame.new(-2, 0.5, 0.749, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A24", name = "Main", cf = CFrame.new(0, -3, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
			},
			emitters = {
				{ name = "Floor1", att = "A24", tex = "rbxassetid://16956569427", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(209, 116, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(209, 116, 255)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 3.155, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.293, 0, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 1.5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.VelocityPerpendicular, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 0, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.Loop, flipFps = 1 },
				{ name = "Floor3", att = "A24", tex = "rbxassetid://16956497860", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(209, 116, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(209, 116, 255)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.5, 0), NumberSequenceKeypoint.new(1, 3.5, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 1.5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.VelocityPerpendicular, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 0, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.Loop, flipFps = 1 },
				{ name = "Floor2", att = "A24", tex = "rbxassetid://14591895021", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(209, 116, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(209, 116, 255)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4.2, 0), NumberSequenceKeypoint.new(1, 4.2, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 1.5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.VelocityPerpendicular, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 0, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.Loop, flipFps = 1 },
			},
			beams = {
				{ name = "Beam", a0 = "A15", a1 = "A14", tex = "rbxassetid://3029306948", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(209, 116, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(209, 116, 255)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), w0 = 2, w1 = 2, c0 = 0, c1 = 0, tSpd = 1, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 50, faceCam = true, lightEm = 1, lightInf = 0, bright = 5, zOff = 0 },
				{ name = "Beam", a0 = "A16", a1 = "A17", tex = "rbxassetid://3029306948", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(209, 116, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(209, 116, 255)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), w0 = 2, w1 = 2, c0 = 0, c1 = 0, tSpd = 1, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 50, faceCam = true, lightEm = 1, lightInf = 0, bright = 5, zOff = 0 },
				{ name = "Beam", a0 = "A19", a1 = "A22", tex = "rbxassetid://3029306948", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(209, 116, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(209, 116, 255)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), w0 = 2, w1 = 2, c0 = 0, c1 = 0, tSpd = 1, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 50, faceCam = true, lightEm = 1, lightInf = 0, bright = 5, zOff = 0 },
				{ name = "Beam", a0 = "A20", a1 = "A18", tex = "rbxassetid://12781812529", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(209, 116, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(209, 116, 255)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5, 0), NumberSequenceKeypoint.new(1, 0.5, 0) }), w0 = 7.5, w1 = 7.5, c0 = -5, c1 = 5, tSpd = 1, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 50, faceCam = false, lightEm = 1, lightInf = 0, bright = 5, zOff = 0 },
				{ name = "Beam", a0 = "A18", a1 = "A20", tex = "rbxassetid://12781812529", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(209, 116, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(209, 116, 255)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5, 0), NumberSequenceKeypoint.new(1, 0.5, 0) }), w0 = 7.5, w1 = 7.5, c0 = 5, c1 = -5, tSpd = 1, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 50, faceCam = false, lightEm = 1, lightInf = 0, bright = 5, zOff = 0 },
				{ name = "Beam", a0 = "A21", a1 = "A23", tex = "rbxassetid://3029306948", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(209, 116, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(209, 116, 255)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), w0 = 2, w1 = 2, c0 = 0, c1 = 0, tSpd = 1, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 50, faceCam = true, lightEm = 1, lightInf = 0, bright = 5, zOff = 0 },
			},
		},
	},
	["RNG-Aura-02"] = {
		["HumanoidRootPart"] = {
			atts = {
				{ id = "A1", name = "Left", cf = CFrame.new(4.5, 0.5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A3", name = "Right", cf = CFrame.new(-4.5, 0.5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
				{ id = "A4", name = "Top", cf = CFrame.new(0, 5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
			},
			emitters = {
				{ name = "Circle", att = "A1", tex = "rbxassetid://17086075673", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 221, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 221, 84)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 2.5, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.293, 0, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 1.5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 2, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
				{ name = "Star", att = "A1", tex = "rbxassetid://14006783533", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 221, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 221, 84)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2, 0), NumberSequenceKeypoint.new(1, 2, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.293, 0, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 1.5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 2, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
				{ name = "Circle", att = "A3", tex = "rbxassetid://17086075673", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 221, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 221, 84)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 2.5, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.293, 0, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 1.5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 2, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
				{ name = "Star", att = "A3", tex = "rbxassetid://14006783533", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 221, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 221, 84)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2, 0), NumberSequenceKeypoint.new(1, 2, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.293, 0, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 1.5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(0, 0), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 2, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
				{ name = "Stars", att = "A4", tex = "rbxassetid://17087151546", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 221, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 221, 84)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0.874, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.293, 0, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 15, spd = NumberRange.new(4, 4), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(0, 0), spread = Vector2.new(360, 360), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 2, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
				{ name = "Collide", att = "A4", tex = "rbxassetid://17086022111", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 221, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 221, 84)) }), sz = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3, 0), NumberSequenceKeypoint.new(0.007, 0, 0), NumberSequenceKeypoint.new(1, 3.981, 0) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0), NumberSequenceKeypoint.new(0.293, 0, 0), NumberSequenceKeypoint.new(0.497, 0, 0), NumberSequenceKeypoint.new(0.701, 0, 0), NumberSequenceKeypoint.new(1, 1, 0) }), sq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), life = NumberRange.new(1, 1), rate = 5, spd = NumberRange.new(0.001, 0.001), rot = NumberRange.new(-360, 360), rotSpd = NumberRange.new(-500, -500), spread = Vector2.new(0, 0), drag = 0, acc = Vector3.new(0, 0, 0), emDir = Enum.NormalId.Top, orient = Enum.ParticleOrientation.FacingCamera, shape = Enum.ParticleEmitterShape.Box, shapeInOut = Enum.ParticleEmitterShapeInOut.Outward, shapeStyle = Enum.ParticleEmitterShapeStyle.Volume, lightEm = 1, lightInf = 0, bright = 5, zOff = 2, locked = true, velInh = 0, flipLayout = Enum.ParticleFlipbookLayout.None, flipMode = Enum.ParticleFlipbookMode.OneShot, flipFps = 1 },
			},
			beams = {
				{ name = "Beam", a0 = "A1", a1 = "A4", tex = "rbxassetid://17087331428", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 93)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 93)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), w0 = 0.5, w1 = 3, c0 = 0, c1 = 0, tSpd = 3, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 10, faceCam = true, lightEm = 1, lightInf = 0, bright = 10, zOff = 0 },
				{ name = "Beam", a0 = "A1", a1 = "A4", tex = "rbxassetid://12781800668", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 93)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 93)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), w0 = 0.5, w1 = 5, c0 = 0, c1 = 0, tSpd = 3, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 10, faceCam = true, lightEm = 1, lightInf = 0, bright = 10, zOff = 0 },
				{ name = "Beam", a0 = "A3", a1 = "A4", tex = "rbxassetid://12781800668", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 93)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 93)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), w0 = 0.5, w1 = 5, c0 = 0, c1 = 0, tSpd = 3, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 10, faceCam = true, lightEm = 1, lightInf = 0, bright = 10, zOff = 0 },
				{ name = "Beam", a0 = "A3", a1 = "A4", tex = "rbxassetid://17087331428", col = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 93)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 93)) }), tr = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0, 0), NumberSequenceKeypoint.new(1, 0, 0) }), w0 = 0.5, w1 = 3, c0 = 0, c1 = 0, tSpd = 3, tLen = 1, tMode = Enum.TextureMode.Stretch, segs = 10, faceCam = true, lightEm = 1, lightInf = 0, bright = 10, zOff = 0 },
			},
		},
	},
}

local function resolveTargetPart(char: Model, specPartName: string): BasePart?
	local candidates = R15_PART_FALLBACKS[specPartName] or { specPartName }
	for _, n in ipairs(candidates) do
		local found = char:FindFirstChild(n)
		if found and found:IsA("BasePart") then
			return found
		end
	end
	return nil
end

function OwnerVfxCatalog.ClearFromCharacter(char: Model)
	for _, d in ipairs(char:GetDescendants()) do
		if d:GetAttribute("_OwnerCosmeticVfx") == true then
			d:Destroy()
		end
	end
end

function OwnerVfxCatalog.SetVisibility(char: Model, visible: boolean)
	for _, d in ipairs(char:GetDescendants()) do
		if d:GetAttribute("_OwnerCosmeticVfx") == true then
			if d:IsA("ParticleEmitter") or d:IsA("Beam") then
				d.Enabled = visible
			end
		end
	end
end

local function spawnPresetOnCharacter(char: Model, presetId: string, customSeq: ColorSequence?, isRainbow: boolean, intensity: number, visible: boolean)
	local spec = VFX_DATA[presetId]
	if not spec then return end

	local createdAtts: { [string]: Attachment } = {}
	local partRefs: { [string]: BasePart } = {}

	-- Pass 1: create Attachments on resolved R6/R15 character parts
	for partName, pSpec in pairs(spec) do
		local bp = resolveTargetPart(char, partName)
		if bp then
			partRefs[partName] = bp
			for _, aSpec in ipairs(pSpec.atts) do
				local att = Instance.new("Attachment")
				att.Name = "OwnerVfx_" .. aSpec.name
				att.CFrame = aSpec.cf
				att:SetAttribute("_OwnerCosmeticVfx", true)
				att.Parent = bp
				createdAtts[aSpec.id] = att
			end
		end
	end

	-- Pass 2: create ParticleEmitters & Beams
	for partName, pSpec in pairs(spec) do
		local bp = partRefs[partName]
		if bp then
			for _, emSpec in ipairs(pSpec.emitters) do
				local parentInst: Instance = if emSpec.att and createdAtts[emSpec.att] then createdAtts[emSpec.att] else bp
				local em = Instance.new("ParticleEmitter")
				em.Name = "OwnerVfx_" .. emSpec.name
				em.Texture = emSpec.tex
				em.Color = customSeq or emSpec.col
				em.Size = emSpec.sz
				em.Transparency = emSpec.tr
				em.Squash = emSpec.sq
				em.Lifetime = emSpec.life
				em.Rate = math.max(1, emSpec.rate * intensity)
				em.Speed = emSpec.spd
				em.Rotation = emSpec.rot
				em.RotSpeed = emSpec.rotSpd
				em.SpreadAngle = emSpec.spread
				em.Drag = emSpec.drag
				em.Acceleration = emSpec.acc
				em.EmissionDirection = emSpec.emDir
				em.Orientation = emSpec.orient
				em.Shape = emSpec.shape
				em.ShapeInOut = emSpec.shapeInOut
				em.ShapeStyle = emSpec.shapeStyle
				em.LightEmission = emSpec.lightEm
				em.LightInfluence = emSpec.lightInf
				em.Brightness = emSpec.bright
				em.ZOffset = emSpec.zOff
				em.LockedToPart = emSpec.locked
				em.VelocityInheritance = emSpec.velInh
				if emSpec.flipLayout ~= Enum.ParticleFlipbookLayout.None then
					em.FlipbookLayout = emSpec.flipLayout
					em.FlipbookMode = emSpec.flipMode
					em.FlipbookFramerate = NumberRange.new(emSpec.flipFps, emSpec.flipFps)
				end
				em.Enabled = visible
				em:SetAttribute("_OwnerCosmeticVfx", true)
				em.Parent = parentInst
				if isRainbow then
					CollectionService:AddTag(em, "OwnerVfxRainbow")
				end
			end

			for _, bmSpec in ipairs(pSpec.beams) do
				local a0 = if bmSpec.a0 then createdAtts[bmSpec.a0] else nil
				local a1 = if bmSpec.a1 then createdAtts[bmSpec.a1] else nil
				if a0 and a1 then
					local bm = Instance.new("Beam")
					bm.Name = "OwnerVfx_" .. bmSpec.name
					bm.Attachment0 = a0
					bm.Attachment1 = a1
					bm.Texture = bmSpec.tex
					bm.Color = customSeq or bmSpec.col
					bm.Transparency = bmSpec.tr
					bm.Width0 = bmSpec.w0
					bm.Width1 = bmSpec.w1
					bm.CurveSize0 = bmSpec.c0
					bm.CurveSize1 = bmSpec.c1
					bm.TextureSpeed = bmSpec.tSpd
					bm.TextureLength = bmSpec.tLen
					bm.TextureMode = bmSpec.tMode
					bm.Segments = bmSpec.segs
					bm.FaceCamera = bmSpec.faceCam
					bm.LightEmission = bmSpec.lightEm
					bm.LightInfluence = bmSpec.lightInf
					bm.Brightness = bmSpec.bright
					bm.ZOffset = bmSpec.zOff
					bm.Enabled = visible
					bm:SetAttribute("_OwnerCosmeticVfx", true)
					bm.Parent = bp
					if isRainbow then
						CollectionService:AddTag(bm, "OwnerVfxRainbow")
					end
				end
			end
		end
	end
end

function OwnerVfxCatalog.ApplyToCharacter(char: Model, cfg: OwnerCosmeticsConfig, isInvisible: boolean?)
	OwnerVfxCatalog.ClearFromCharacter(char)
	local clean = OwnerVfxCatalog.SanitizeConfig(cfg)
	local visible = not (isInvisible == true)
	local customSeq: ColorSequence? = nil
	local isRainbow = (clean.colorMode == "Rainbow")
	if clean.colorMode == "Custom" then
		local c1 = parseHexColor(clean.primaryHex, Color3.fromRGB(255, 213, 79))
		local c2 = parseHexColor(clean.secondaryHex, c1)
		customSeq = ColorSequence.new({
			ColorSequenceKeypoint.new(0, c1),
			ColorSequenceKeypoint.new(1, c2),
		})
	end
	local inten = clean.intensity or 1.0
	if clean.auraId ~= "None" then
		spawnPresetOnCharacter(char, clean.auraId, customSeq, isRainbow, inten, visible)
	end
	if clean.eyeId ~= "None" then
		spawnPresetOnCharacter(char, clean.eyeId, customSeq, isRainbow, inten, visible)
	end
end

return OwnerVfxCatalog
