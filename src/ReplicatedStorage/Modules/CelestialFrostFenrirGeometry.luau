--!strict
-- Auto-generated CelestialFrostFenrir Stud-Voxel Gameplay geometry
local chunks = script.Parent:WaitForChild("CelestialFrostFenrirChunks")
local parts = {}
parts[1] = require(chunks:WaitForChild("Chunk0"))
parts[2] = require(chunks:WaitForChild("Chunk1"))
parts[3] = require(chunks:WaitForChild("Chunk2"))
parts[4] = require(chunks:WaitForChild("Chunk3"))
return table.concat(parts)
