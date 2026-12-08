--!strict
-- Blender geometry for Wild Rescue | Cash Collect. Keep the live UI and interaction in VoxelCashStorageBuilder.
local RunService = game:GetService("RunService")
local Decoder = require(script.Parent.DragonBlender.BlenderDragonBuilder)
local chunks = script.Parent.CashStationGeometry

local groups = {
	{ "Foundation", "Body", { chunks.Foundation1, chunks.Foundation2 } },
	{ "Chest", "Body", { chunks.Chest1 } },
	{ "Sign", "Body", { chunks.Sign1, chunks.Sign2 } },
	{ "LanternPanes", "Neon", { chunks.LanternPanes1 } },
	{ "Coins", "Body", { chunks.Coins1, chunks.Coins2 } },
}

local Mesh = {}
local template: Model? = nil
local building = false
local failed = false

function Mesh.GetTemplate(): Model?
	-- Object-backed content must be created again in each server session.
	if not RunService:IsRunning() or not RunService:IsServer() then return nil end
	while building do task.wait() end
	if template or failed then return template end
	building = true
	local model = Instance.new("Model")
	local ok, err = pcall(function()
		for _, group in ipairs(groups) do
			local name = group[1] :: string
			local bucket = group[2] :: string
			local payload = {}
			for _, chunk in ipairs(group[3] :: { ModuleScript }) do
				table.insert(payload, require(chunk))
			end
			local part = assert(Decoder.BuildMeshPart(name, bucket, table.concat(payload)))
			part.Name = name
			part.Parent = model
		end
	end)
	if ok then
		template = model
	else
		model:Destroy()
		failed = true
		warn("[CashStationMesh] Keeping existing cash collector geometry:", err)
	end
	building = false
	return template
end

return Mesh
