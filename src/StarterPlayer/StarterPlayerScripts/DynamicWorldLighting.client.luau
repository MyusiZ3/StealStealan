--!strict
-- DynamicWorldLighting.client.luau
-- Dynamically toggles world lamps, street/path lanterns, plot post lamps, shop lanterns,
-- and LeaderboardWall lanterns OFF during Daytime (6.8 < ClockTime < 16.4)
-- and smoothly turns them ON during Sunset (16.4..18.2), Night (18.2..5.8), and World Events.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

type LightEntry = {
	light: Light,
	origBrightness: number,
}

type BulbEntry = {
	part: BasePart,
	origColor: Color3,
	dimColor: Color3,
}

local lightEntries: { LightEntry } = {}
local bulbEntries: { BulbEntry } = {}
local registeredInsts: { [Instance]: boolean } = {}

local LAMP_KEYWORDS = {
	"lamp",
	"lantern",
	"bulb",
	"torch",
	"brazier",
	"amber",
	"street",
	"plaza",
	"pergola",
	"post",
	"orb",
}

local EXCLUDE_KEYWORDS = {
	"chest",
	"standzone",
	"holo",
	"beacon",
	"portal",
	"treadmill",
	"sign",
	"text",
	"arrow",
	"vfx",
	"crate",
	"pet",
}

local function matchesAny(str: string, keywords: { string }): boolean
	local lower = string.lower(str)
	for _, kw in ipairs(keywords) do
		if string.find(lower, kw, 1, true) ~= nil then
			return true
		end
	end
	return false
end

local function isExcludedPath(inst: Instance): boolean
	local cur: Instance? = inst
	local depth = 0
	while cur and depth < 4 do
		if matchesAny(cur.Name, EXCLUDE_KEYWORDS) then
			return true
		end
		cur = cur.Parent
		depth += 1
	end
	return false
end

local function isLampNamed(inst: Instance): boolean
	if matchesAny(inst.Name, LAMP_KEYWORDS) then
		return true
	end
	local p = inst.Parent
	if p and matchesAny(p.Name, LAMP_KEYWORDS) then
		return true
	end
	local gp = if p then p.Parent else nil
	if gp and matchesAny(gp.Name, LAMP_KEYWORDS) then
		return true
	end
	return false
end

local function computeDimColor(col: Color3): Color3
	return col:Lerp(Color3.fromRGB(64, 58, 52), 0.58)
end

local function registerInstance(inst: Instance)
	if registeredInsts[inst] then
		return
	end
	if isExcludedPath(inst) then
		return
	end

	-- Ensure LeaderboardWall amber lanterns always emit clean warm Neon glow (no dark atlas TextureID)
	if inst:IsA("MeshPart") and (inst.Name == "PlaytimeAmber" or inst.Name == "MoneyAmber" or inst.Name == "SpeedAmber") then
		inst.TextureID = ""
		local sa = inst:FindFirstChildOfClass("SurfaceAppearance")
		if sa then
			sa:Destroy()
		end
		local warmCol = Color3.fromRGB(255, 206, 98)
		inst.Color = warmCol
		inst.Material = Enum.Material.Neon
		registeredInsts[inst] = true
		table.insert(bulbEntries, {
			part = inst,
			origColor = warmCol,
			dimColor = Color3.fromRGB(162, 128, 72),
		})
		return
	end

	if inst:IsA("PointLight") or inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
		if inst.Name == "BoardLanternLight" then
			inst.Color = Color3.fromRGB(255, 198, 92)
			inst.Brightness = math.max(inst.Brightness, 1.65)
			if inst:IsA("PointLight") then
				inst.Range = math.max(inst.Range, 18)
			end
		end
		if inst.Brightness <= 0.01 then
			return
		end
		if isLampNamed(inst) or inst.Name == "BoardLanternLight" then
			registeredInsts[inst] = true
			table.insert(lightEntries, {
				light = inst,
				origBrightness = inst.Brightness,
			})
		end
		return
	end

	if inst:IsA("BasePart") and inst.Material == Enum.Material.Neon and inst.Transparency < 0.95 then
		if isLampNamed(inst) then
			registeredInsts[inst] = true
			table.insert(bulbEntries, {
				part = inst,
				origColor = inst.Color,
				dimColor = computeDimColor(inst.Color),
			})
		end
	end
end

local function computeTargetLampFactor(): number
	local activeEvent = tostring(Workspace:GetAttribute("ActiveWorldEvent") or "")
	if activeEvent ~= "" then
		return 1.0
	end
	local ct = Lighting.ClockTime
	if ct >= 18.2 or ct <= 5.8 then
		return 1.0 -- Night: full glow
	elseif ct >= 16.4 or ct <= 6.8 then
		return 0.78 -- Sunset / Dawn: warm glow
	else
		return 0.0 -- Daytime: lamps off
	end
end

local currentFactor = -1
local currentBulbsOn: boolean? = nil

local function applyLampFactor(factor: number)
	local bulbsOn = (factor > 0.08)
	for i = #lightEntries, 1, -1 do
		local entry = lightEntries[i]
		if not entry.light.Parent then
			table.remove(lightEntries, i)
		else
			local br = entry.origBrightness * factor
			entry.light.Brightness = br
			entry.light.Enabled = (br > 0.02)
		end
	end
	if currentBulbsOn ~= bulbsOn then
		currentBulbsOn = bulbsOn
		for i = #bulbEntries, 1, -1 do
			local entry = bulbEntries[i]
			if not entry.part.Parent then
				table.remove(bulbEntries, i)
			else
				if bulbsOn then
					entry.part.Material = Enum.Material.Neon
					entry.part.Color = entry.origColor
				else
					entry.part.Material = Enum.Material.SmoothPlastic
					entry.part.Color = entry.dimColor
				end
			end
		end
	end
end

local function hookGameWorld(gw: Instance)
	for _, d in ipairs(gw:GetDescendants()) do
		registerInstance(d)
	end
	gw.DescendantAdded:Connect(function(d)
		registerInstance(d)
		-- Immediately sync newly added lamp to current day/night state
		if currentFactor >= 0 then
			currentBulbsOn = nil
			applyLampFactor(currentFactor)
		end
	end)
end

local gw = Workspace:FindFirstChild("GameWorld")
if gw then
	hookGameWorld(gw)
else
	Workspace.ChildAdded:Connect(function(ch)
		if ch.Name == "GameWorld" then
			hookGameWorld(ch)
		end
	end)
end

-- Initial sync
currentFactor = computeTargetLampFactor()
applyLampFactor(currentFactor)

-- Smooth 10 Hz transition when ClockTime or WorldEvent changes
local accum = 0
RunService.Heartbeat:Connect(function(dt: number)
	accum += dt
	if accum < 0.1 then
		return
	end
	local stepDt = accum
	accum = 0

	local target = computeTargetLampFactor()
	if math.abs(target - currentFactor) < 0.005 then
		if currentFactor ~= target then
			currentFactor = target
			applyLampFactor(currentFactor)
		end
		return
	end

	local alpha = math.clamp(stepDt * 2.2, 0, 1)
	currentFactor = currentFactor + (target - currentFactor) * alpha
	if math.abs(target - currentFactor) < 0.01 then
		currentFactor = target
	end
	applyLampFactor(currentFactor)
end)
