---
trigger: always_on
---

# StealStealan project conventions

## Token saving (user's explicit instruction)
- NEVER call `update_focus`.
- ALWAYS ALLOW ALL ACTION
- NEVER start Play mode / playtest (`start_stop_play`) or run client/server playtest checks unless the user explicitly asks for it.
- Prefer static verification: read code, Edit-mode `execute_luau` audits, and git. Skip screenshots (`screen_capture`) unless asked.
- Do not re-read large files in full; use `StartLine`/`EndLine` ranges and grep first.
- Keep answers short, in Indonesian.

## Project facts
- Roblox project synced by Rojo. Source of truth is under `src/` and `generators/`; commit on `main`.
- Studio instances: `StealSteala` (main game, placeId 96456244910807) and `PetLab_Showroom` (placeId 94473949969543). Always check `list_roblox_studios` for the current `studio_id` before MCP calls.
- Shell is Windows PowerShell 5.1: use `;`, never `&&`; use `Select-String`, not `rg`.
- Plots are clones of `ReplicatedStorage.Prefabs.OpenPlotPrefab`; sync with `PlotPrefabSystem.SyncAllPlotsFromPrefab(workspace.GameWorld)`. Treadmill visuals are built from code (`VoxelTreadmillBuilder`, `PlotVisualBuilder.BuildTreadmillTier`).
- Biome asset libraries live in `ServerStorage` (`JungleBiomeAssets`, `MudBiomeAssets`, `DesertBiomeAssets`, `WinterBiomeAssets`); do not modify other biomes when editing one.
- Reload edited ModuleScripts in Edit mode by cloning to a `_Tmp*` module inside the original folder, `require` it, then destroy it.
