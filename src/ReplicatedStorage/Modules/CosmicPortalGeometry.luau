--!strict
-- Auto-generated CosmicPortal gameplay EditableMesh geometry
local chunks = game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("CosmicPortalChunks")
local parts = {}
parts[1] = require(chunks:WaitForChild("Chunk0"))
parts[2] = require(chunks:WaitForChild("Chunk1"))
parts[3] = require(chunks:WaitForChild("Chunk2"))
return table.concat(parts)
