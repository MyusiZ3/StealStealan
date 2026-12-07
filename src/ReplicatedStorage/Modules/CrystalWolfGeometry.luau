--!strict
-- Auto-generated CrystalWolf Gameplay geometry
local chunks = script.Parent:WaitForChild("CrystalWolfChunks")
local parts = {}
parts[1] = require(chunks:WaitForChild("Chunk0"))
parts[2] = require(chunks:WaitForChild("Chunk1"))
return table.concat(parts)
