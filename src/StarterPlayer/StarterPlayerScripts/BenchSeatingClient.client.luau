--!strict
-- BenchSeatingClient.client.luau
-- Locally hides the Bench [E] Sit prompt while the local player is already seated on a Safe Zone bench,
-- and shows a clean Stand Up button (works on both PC [Space/E/Click] and Mobile [Tap]).

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer

local hiddenPrompt: ProximityPrompt? = nil
local activeHum: Humanoid? = nil
local standGui: ScreenGui? = nil
local standBtn: TextButton? = nil

local function ensureStandUI()
	if standGui and standGui.Parent then
		return
	end
	local pg = localPlayer:FindFirstChildOfClass("PlayerGui") or localPlayer:WaitForChild("PlayerGui", 10)
	if not pg then
		return
	end
	local old = pg:FindFirstChild("BenchStandUpGui")
	if old then
		old:Destroy()
	end

	local g = Instance.new("ScreenGui")
	g.Name = "BenchStandUpGui"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = false
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = 18
	g.Enabled = false
	g.Parent = pg
	standGui = g

	local btn = Instance.new("TextButton")
	btn.Name = "StandUpButton"
	btn.AnchorPoint = Vector2.new(0.5, 1)
	btn.Position = UDim2.new(0.5, 0, 1, -104)
	btn.Size = UDim2.fromOffset(170, 36)
	btn.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
	btn.Text = if UserInputService.TouchEnabled then "Stand Up" else "[Space / E] Stand Up"
	btn.Font = Enum.Font.FredokaOne
	btn.TextSize = 15
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.ZIndex = 10
	btn.Parent = g
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
	local border = Instance.new("UIStroke")
	border.Thickness = 2.4
	border.Color = Color3.fromRGB(12, 14, 22)
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Parent = btn
	local textSt = Instance.new("UIStroke")
	textSt.Thickness = 1.6
	textSt.Color = Color3.fromRGB(12, 14, 22)
	textSt.Parent = btn
	standBtn = btn

	btn.MouseButton1Click:Connect(function()
		if activeHum and activeHum.Parent and activeHum.Sit then
			activeHum.Sit = false
			activeHum.Jump = true
		end
	end)
end

local function restoreHiddenPrompt()
	if hiddenPrompt and hiddenPrompt.Parent then
		local isFull = hiddenPrompt:GetAttribute("IsFull") == true
		hiddenPrompt.Enabled = not isFull
	end
	hiddenPrompt = nil
	if standGui then
		standGui.Enabled = false
	end
end

local function onSeatChanged(hum: Humanoid)
	local seat = hum.SeatPart
	if seat and seat.Parent and seat.Parent.Name == "BenchSeating" then
		local prompt = seat.Parent:FindFirstChild("BenchSitPrompt", true)
		if hiddenPrompt and hiddenPrompt ~= prompt then
			restoreHiddenPrompt()
		end
		if prompt and prompt:IsA("ProximityPrompt") then
			hiddenPrompt = prompt
			prompt.Enabled = false
		end
		ensureStandUI()
		if standGui then
			standGui.Enabled = true
		end
	else
		restoreHiddenPrompt()
	end
end

UserInputService.InputBegan:Connect(function(inp, gp)
	if gp then return end
	if inp.KeyCode == Enum.KeyCode.E and standGui and standGui.Enabled then
		if activeHum and activeHum.Parent and activeHum.Sit then
			activeHum.Sit = false
			activeHum.Jump = true
		end
	end
end)

local function bindCharacter(char: Model)
	restoreHiddenPrompt()
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 8)
	if not hum or not hum:IsA("Humanoid") then
		return
	end
	activeHum = hum
	hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
		onSeatChanged(hum)
	end)
	hum.Died:Connect(restoreHiddenPrompt)
	onSeatChanged(hum)
end

if localPlayer.Character then
	task.spawn(bindCharacter, localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(bindCharacter)
localPlayer.CharacterRemoving:Connect(restoreHiddenPrompt)
