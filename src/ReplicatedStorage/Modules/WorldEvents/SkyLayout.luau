--!strict
-- Shared coordinates for both the viewfinder and its subjects.
local Workspace = game:GetService("Workspace")
local SkyLayout = {}
local UP = Vector3.yAxis

function SkyLayout.Frame(origin: Vector3, direction: Vector3): CFrame
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local dir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.zAxis
	return CFrame.lookAt(origin, origin + dir)
end

function SkyLayout.Subject(id: string, origin: Vector3, direction: Vector3): Vector3
	local stage = SkyLayout.Frame(origin, direction)
	local offset = if id == "BloodMoon" then Vector3.new(0, 83, -218)
		elseif id == "Aurora" then Vector3.new(0, 96, -242)
		elseif id == "BlackHole" then Vector3.new(0, 88, -210)
		else Vector3.new(13, 68, -142)
	return stage:PointToWorldSpace(offset)
end

function SkyLayout.GetStrike(origin: Vector3, direction: Vector3, exclusions: { Instance }): (Vector3, Vector3)
	local stage = SkyLayout.Frame(origin, direction)
	local foot = stage:PointToWorldSpace(Vector3.new(14, -5, -142))
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = exclusions
	rp.RespectCanCollide = true
	local hit = Workspace:Raycast(foot + UP * 85, -UP * 155, rp)
	if hit then foot = hit.Position + UP * 0.4 end
	local top = Vector3.new(foot.X, origin.Y + 125, foot.Z) - stage.RightVector * 9
	return top, foot
end

return SkyLayout
