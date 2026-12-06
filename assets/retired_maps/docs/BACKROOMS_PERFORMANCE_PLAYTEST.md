# Backrooms performance pass

These changes run in Roblox. Keep the existing complete import; no Blender edit or FBX reimport is required.

## What changed

- Rojo enables Workspace streaming: minimum radius 64 studs, target radius 192, Improved model streaming, and PauseOutsideLoadedArea integrity protection. Unknown Workspace instances are preserved. Roblox can now stream nearby geometry instead of requiring the entire arena on every client. Target radius is not a strict memory ceiling.
- Backrooms and its nested Models use Nonatomic streaming so an imported Atomic setting cannot pull the entire facility in at once. The existing detailed mesh, 15,807 fitted collision parts, and server raycasts are preserved.
- The Backrooms voting preview uses at most 48 primitive architecture parts, instead of up to 210 detailed visual chunks. It no longer downloads Backrooms mesh/texture assets just to show the ballot card.
- Its minimap uses primitive walls/floors rather than another copy of the detailed meshes. Minimap copies and appearance connections are released when their source streams out or the selected map is cleared.
- Only the nearest 32 registered practical lights within 120 studs are active locally. Distant lights also skip shelter raycasts. This budget excludes muzzle flashes and extraction effects.
- Backrooms practical brightness is 0.45 (previously 1.35–2); range is 26 (previously 36–50). They retain this brightness across sky presets, with shadows disabled. Map geometry and colors are unchanged.
- Backrooms calibration indexes mesh names once instead of rescanning descendants for every chunk.
- Play and Range now explain when the character is still loading or dead. Leaving the queue is treated as a successful action. The earlier blue-screen symptom needs a live retest: logs showed completed map setup plus Roblox asset-service failures, but did not establish whether the character finished spawning.

No FPS improvement is claimed from mock tests. Actual FPS, download time, streaming transitions and appearance require Studio/client testing.

## Apply in Studio

1. Stop every playtest client and server.
2. Sync `default.project.json` with Rojo and accept the Workspace property changes. Keep your imported map, lobby and range.
3. Select Workspace in Properties. Verify StreamingEnabled = true, StreamingMinRadius = 64, StreamingTargetRadius = 192, ModelStreamingBehavior = Improved, and StreamingIntegrityMode = PauseOutsideLoadedArea. These are edit-time settings, not runtime script assignments. Save the place.
4. Start a one-player Play test. Verify a visible character spawns in the lobby. Click Range, walk its floors, and return to the lobby. Click Play, then Leave queue; a single player should wait for the four-player raid rather than deploy immediately. If a button reports that the character is still loading and never recovers, capture the server Output error and check whether Workspace contains your character/HumanoidRootPart.
5. Start a four-player Server & Clients test. Queue all four, vote Backrooms, and wait for the raid countdown. Some streaming pause on first travel is expected; the world must recover without falling through floors.
6. Visit all six stairs, both floors, the crowded furniture/door rooms, and the far corners. Return to previous rooms: lights and geometry must return, with no invisible blocking boxes across doorways or furniture gaps. Shoot through shelf/chair openings and against their solid parts.
7. Pick up the central item, carry it to upstairs Dispatch and extract. Test death/respawn, return to Range, and a second round. Minimap geometry should follow streamed rooms; the item/extraction dots still use server positions.
8. Compare the same camera route at the same graphics quality using Studio's rendering stats. Record FPS/frame time, client memory and time to a usable lobby separately. Four simultaneous clients compete for your machine's CPU/GPU; also measure one client. Do not infer network download improvements from a warm asset cache alone.

If the original 5,440-mesh FBX is still in use, these runtime improvements apply to it too. For future imports, use the existing 215-mesh `assets/Backrooms_Optimized/Backrooms_Optimized.fbx` and its palette; never keep both editions active in Workspace.

## Files

Created: `BACKROOMS_PERFORMANCE_PLAYTEST.md`.

Modified gameplay/config: `default.project.json`; `src/server/BackroomsMap.luau`, `ImportedMapPreparation.luau`, `MapPreviewService.luau`, `ArenaService.luau`, `RoundService.server.luau`, `ShootingRangeService.luau`; `src/client/RoundController.luau`, `LobbyController.luau`; `src/shared/MapConfig.luau`, `LightingPresets.luau`, `EnvironmentLighting.luau`.

Modified validation/docs: `tools/test_gameplay.py`, `tools/backrooms_cases.luau`, `tools/overhaul_cases.luau`, `tools/new_range_cases.luau`, `tools/ui_cases.luau`, and `BACKROOMS_GAMEPLAY_PLAYTEST.md`. Generated validation output lives in `tools/performance-tests.log` and `tools/performance-validation.rbxlx`; the latter validates the Rojo build and does not contain your Studio-only imports.

Streaming behavior: [Roblox instance streaming documentation](https://create.roblox.com/docs/workspace/streaming).
