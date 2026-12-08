--!strict
-- BenchSeating.server.luau
-- Makes every Safe Zone bench sittable for 2 characters via Press [E] ProximityPrompt.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local SEAT_SPACING_X = 1.30
local SEAT_FORWARD_Z = -0.14 -- local -Z is forward (away from BackRest) after orientation fix
local PROMPT_DISTANCE = 7.5

local installedSeats: { [BasePart]: boolean } = {}

local function resolveFacingCFrame(seatPart: BasePart): CFrame
	local prefix = string.gsub(seatPart.Name, "_Seat$", "")
	local parent = seatPart.Parent
	local backRest: BasePart? = nil
	if parent then
		for _, sib in ipairs(parent:GetChildren()) do
			if sib:IsA("BasePart") and sib.Name == (prefix .. "_BackRest") and (sib.Position - seatPart.Position).Magnitude < 3.5 then
				backRest = sib
				break
			end
		end
	end
	if backRest then
		local flatForward = Vector3.new(seatPart.Position.X - backRest.Position.X, 0, seatPart.Position.Z - backRest.Position.Z)
		if flatForward.Magnitude > 0.05 and seatPart.CFrame.LookVector:Dot(flatForward.Unit) < 0 then
			return seatPart.CFrame * CFrame.Angles(0, math.pi, 0)
		end
	end
	return seatPart.CFrame
end

local function makeSeat(parent: Instance, name: string, cf: CFrame): Seat
	local seat = Instance.new("Seat")
	seat.Name = name
	seat.Size = Vector3.new(1.85, 0.35, 1.40)
	seat.CFrame = cf
	seat.Transparency = 1
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanQuery = false
	seat.CanTouch = false
	seat.CastShadow = false
	seat.Disabled = true
	seat.Parent = parent
	return seat
end

local function setupBench(seatPart: BasePart)
	if installedSeats[seatPart] then
		return
	end
	installedSeats[seatPart] = true

	local existing = seatPart:FindFirstChild("BenchSeating")
	if existing then
		existing:Destroy()
	end

	local facingCF = resolveFacingCFrame(seatPart)
	-- Seat top sits 0.05 studs above the wooden plank top surface (plank halfY = seatPart.Size.Y / 2)
	local seatYOffset = seatPart.Size.Y * 0.5 - 0.125

	local container = Instance.new("Folder")
	container.Name = "BenchSeating"
	container.Parent = seatPart

	local seatLeft = makeSeat(container, "SeatLeft", facingCF * CFrame.new(-SEAT_SPACING_X, seatYOffset, SEAT_FORWARD_Z))
	local seatRight = makeSeat(container, "SeatRight", facingCF * CFrame.new(SEAT_SPACING_X, seatYOffset, SEAT_FORWARD_Z))

	local promptAnchor = Instance.new("Part")
	promptAnchor.Name = "PromptAnchor"
	promptAnchor.Size = Vector3.one * 0.2
	promptAnchor.CFrame = facingCF * CFrame.new(0, 1.35, SEAT_FORWARD_Z)
	promptAnchor.Transparency = 1
	promptAnchor.Anchored = true
	promptAnchor.CanCollide = false
	promptAnchor.CanQuery = false
	promptAnchor.CanTouch = false
	promptAnchor.CastShadow = false
	promptAnchor.Parent = container

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BenchSitPrompt"
	prompt.ActionText = "Sit (0/2)"
	prompt.ObjectText = "Bench"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptAnchor

	local seats = { seatLeft, seatRight }

	local function refreshPrompt()
		local occupied = 0
		for _, s in ipairs(seats) do
			if s.Occupant ~= nil then
				occupied += 1
			end
		end
		local isFull = (occupied >= #seats)
		prompt:SetAttribute("IsFull", isFull)
		if isFull then
			prompt.Enabled = false
		else
			prompt.ActionText = string.format("Sit (%d/2)", occupied)
			prompt.Enabled = true
		end
	end

	for _, s in ipairs(seats) do
		s:GetPropertyChangedSignal("Occupant"):Connect(function()
			if s.Occupant == nil then
				s.Disabled = true
			end
			refreshPrompt()
		end)
	end

	prompt.Triggered:Connect(function(player: Player)
		local char = player.Character
		if not char then return end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hum or not root or hum.Health <= 0 then return end

		if player:GetAttribute("IsRidingVehicle") == true then
			Remotes.Get("NotifyClient"):FireClient(player, "Exit your vehicle/mount first to sit!", Color3.fromRGB(255, 198, 72))
			return
		end

		for _, s in ipairs(seats) do
			if s.Occupant == hum then
				hum.Sit = false
				return
			end
		end
		if hum.Sit then
			hum.Sit = false
			task.wait()
		end

		local chosen: Seat? = nil
		local bestDist = math.huge
		for _, s in ipairs(seats) do
			if s.Occupant == nil then
				local dist = (s.Position - root.Position).Magnitude
				if dist < bestDist then
					bestDist = dist
					chosen = s
				end
			end
		end

		if chosen then
			chosen.Disabled = false
			chosen:Sit(hum)
			refreshPrompt()
			task.delay(0.2, function()
				if chosen and chosen.Parent and chosen.Occupant == nil then
					chosen.Disabled = true
					refreshPrompt()
				end
			end)
		end
	end)

	refreshPrompt()
end

task.spawn(function()
	local world = Workspace:WaitForChild("GameWorld", 45)
	local hub = if world then world:WaitForChild("SanctuaryHub", 45) else nil
	if not hub then return end

	for _, desc in ipairs(hub:GetDescendants()) do
		if desc:IsA("BasePart") and string.sub(desc.Name, -5) == "_Seat" then
			setupBench(desc)
		end
	end

	hub.DescendantAdded:Connect(function(desc)
		if desc:IsA("BasePart") and string.sub(desc.Name, -5) == "_Seat" then
			task.defer(setupBench, desc)
		end
	end)
end)
