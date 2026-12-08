--!strict
-- ShopStandZoneAnimatorClient.client.luau
-- Smoothly animates the premium Shop StandZone pads (rotating inner neon dash ring,
-- floating corner gems, and reactive speed-up when the player steps inside a pad).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer

type DashEntry = { part: BasePart, baseAngle: number, radius: number, y: number }
type GemEntry = { part: BasePart, basePos: Vector3, phase: number }
type ZoneEntry = {
	model: Model,
	center: Vector3,
	radius: number,
	dashes: { DashEntry },
	gems: { GemEntry },
	light: PointLight?,
	spinPhase: number,
}

local zones: { ZoneEntry } = {}

local function registerVisual(model: Instance)
	if not model:IsA("Model") or model:GetAttribute("ShopZoneVisual") ~= true then
		return
	end
	for _, z in ipairs(zones) do
		if z.model == model then
			return
		end
	end
	local center = model:GetAttribute("ShopZoneCenter")
	local radius = tonumber(model:GetAttribute("ShopZoneRadius")) or 5.5
	if typeof(center) ~= "Vector3" then
		return
	end

	local dashes: { DashEntry } = {}
	local spinFolder = model:FindFirstChild("SpinRing")
	if spinFolder then
		for _, ch in ipairs(spinFolder:GetChildren()) do
			if ch:IsA("BasePart") then
				local ang = tonumber(ch:GetAttribute("RingAngle")) or 0
				local r = tonumber(ch:GetAttribute("RingRadius")) or (radius * 0.74)
				local y = tonumber(ch:GetAttribute("RingY")) or (center.Y + 0.06)
				table.insert(dashes, { part = ch, baseAngle = ang, radius = r, y = y })
			end
		end
	end

	local gems: { GemEntry } = {}
	local gemFolder = model:FindFirstChild("FloatGems")
	if gemFolder then
		for _, ch in ipairs(gemFolder:GetChildren()) do
			if ch:IsA("BasePart") then
				local bp = ch:GetAttribute("BasePos")
				local ph = tonumber(ch:GetAttribute("Phase")) or 0
				if typeof(bp) == "Vector3" then
					table.insert(gems, { part = ch, basePos = bp, phase = ph })
				end
			end
		end
	end

	local beamHost = model:FindFirstChild("HoloBeamHost")
	local light = if beamHost then beamHost:FindFirstChildOfClass("PointLight") else nil

	table.insert(zones, {
		model = model,
		center = center,
		radius = radius,
		dashes = dashes,
		gems = gems,
		light = light,
		spinPhase = 0,
	})
end

local function bindHub()
	local gw = Workspace:WaitForChild("GameWorld", 15)
	if not gw then return end
	local hub = gw:WaitForChild("SanctuaryHub", 15)
	if not hub then return end
	for _, ch in ipairs(hub:GetChildren()) do
		registerVisual(ch)
	end
	hub.ChildAdded:Connect(registerVisual)
end

task.spawn(bindHub)

local clock = 0
local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}

RunService.Heartbeat:Connect(function(dt: number)
	if #zones == 0 then
		return
	end
	local safeDt = math.min(dt, 0.08)
	clock += safeDt

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local pPos = if hrp then hrp.Position else nil

	table.clear(bulkParts)
	table.clear(bulkCFs)

	for i = #zones, 1, -1 do
		local z = zones[i]
		if not z.model.Parent then
			table.remove(zones, i)
		else
			local dist = if pPos then (pPos - z.center).Magnitude else 999
			if dist <= 130 then
				local inside = dist <= (z.radius + 0.6)
				local spinSpeed = if inside then 1.35 else 0.45
				z.spinPhase += safeDt * spinSpeed

				for _, d in ipairs(z.dashes) do
					local ang = d.baseAngle + z.spinPhase
					local px = z.center.X + math.cos(ang) * d.radius
					local pz = z.center.Z + math.sin(ang) * d.radius
					table.insert(bulkParts, d.part)
					table.insert(bulkCFs, CFrame.new(px, d.y, pz) * CFrame.Angles(0, -ang + math.pi * 0.5, 0))
				end

				local bobAmp = if inside then 0.24 else 0.14
				local bobSpeed = if inside then 3.6 else 2.2
				for _, g in ipairs(z.gems) do
					local yOff = math.sin(clock * bobSpeed + g.phase) * bobAmp
					table.insert(bulkParts, g.part)
					table.insert(bulkCFs, CFrame.new(g.basePos + Vector3.new(0, yOff, 0)) * CFrame.Angles(math.rad(45), clock * 1.4 + g.phase, math.rad(45)))
				end

				if z.light then
					local pulse = 0.5 + 0.5 * math.sin(clock * (if inside then 5.0 else 2.0))
					z.light.Brightness = (if inside then 2.1 else 1.2) + pulse * 0.45
				end
			end
		end
	end

	if #bulkParts > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
