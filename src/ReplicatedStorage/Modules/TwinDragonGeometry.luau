--!strict
-- Auto-generated TwinDragon gameplay EditableMesh geometry
local chunks = game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("TwinDragonChunks")
local parts = {}
parts[1] = require(chunks:WaitForChild("Chunk0"))
parts[2] = require(chunks:WaitForChild("Chunk1"))
parts[3] = require(chunks:WaitForChild("Chunk2"))
return table.concat(parts)
