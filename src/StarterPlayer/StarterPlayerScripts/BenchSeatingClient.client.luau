--!strict
-- BenchSeatingClient.client.luau
-- Locally hides the Bench [E] Sit prompt while the local player is already seated on a Safe Zone bench,
-- and restores it cleanly when standing up (native Jump/Space) or respawning.

local Players = game:GetService("Players")

local localPlayer = Players.LocalPlayer

local hiddenPrompt: ProximityPrompt? = nil

local function restoreHiddenPrompt()
	if hiddenPrompt and hiddenPrompt.Parent then
		local isFull = hiddenPrompt:GetAttribute("IsFull") == true
		hiddenPrompt.Enabled = not isFull
	end
	hiddenPrompt = nil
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
	else
		restoreHiddenPrompt()
	end
end

local function bindCharacter(char: Model)
	restoreHiddenPrompt()
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 8)
	if not hum or not hum:IsA("Humanoid") then
		return
	end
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
