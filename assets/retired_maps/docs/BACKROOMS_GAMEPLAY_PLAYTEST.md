# Playable Backrooms

Backrooms now uses the existing server-controlled raid, item pickup, inventory, extraction, and map-vote systems. It supports the complete original `Backrooms.fbx` import and the new `Backrooms_Optimized.fbx` import.

The textured edition, `assets/Backrooms_Textured/Backrooms_Textured.fbx`, uses the same named chunks and fitted collision. See [textures and pathfinding guide setup](BACKROOMS_TEXTURES_AND_GUIDES_PLAYTEST.md) for its import steps and the new routed arrows.

## Studio steps

1. Stop Play. Keep the complete imported Backrooms map together in one Model in Workspace. Do not merge it into a single MeshPart or rename its individual meshes. Keep just the intended edition in Workspace; move an older copy into ServerStorage if needed.
2. Sync this project's latest files through Rojo. **You do not need to reimport a complete matching map or run the optimized Command Bar kit.** The existing lobby must remain available as before.
3. Start Play. Startup recognizes the map from its authored geometry, calibrates its scale, creates four hidden raid spawn markers, restores practical lights, and builds fitted native collision before adding **Backrooms** to the vote. Collision construction yields periodically and happens in ServerStorage; lobby joining remains available. The map does not create active SpawnLocations.
4. Enter the existing raid queue, vote **Backrooms**, and play. If the card is absent, check Output and the imported model's `ImportedMapPreparationError` attribute. A missing or misaligned import is excluded instead of starting an invalid round.
5. For the optimized import, keep its palette PNG alongside the FBX during import. Use Scale Unit **Studs**, Merge Meshes **off**, and Anchored **on**. The new export contains 215 mesh assets instead of 5,440. The original file remains available, but the optimized export is the recommended choice for a new import.

Studio was not connected to this session, so these files need a Rojo sync before the open place receives the changes.

## Gameplay locations

These are authored **Roblox coordinates before the game relocates the arena**. The map is calibrated even if its imported Model was uniformly scaled, moved, or rotated.

| Role | Position / region |
| --- | --- |
| Spawn 1 | X -77, ground floor, Z 45 |
| Spawn 2 | X -41, ground floor, Z -73 |
| Spawn 3 | X 75, ground floor, Z 17 |
| Spawn 4 | X 51, ground floor, Z 65 |
| Extraction item | X -2, Y 4.05, Z 0, clear of the decorative case on the courtyard pedestal |
| Extraction | Upstairs Dispatch: X 29–41, Z -45–-35; support surface Y 16.12 |

The round service creates the real extraction collectible and controls pickup, death drops, possession, progress, and rewards. The item must be carried onto the Dispatch floor. Standing on the ground floor below it does not count. Existing solo/multiplayer capture and extraction durations apply.

## Collision and loading

Visible mesh chunks do not collide or block weapon queries with their bounding boxes. Native geometry follows walls, floors, all stair treads, roofs, and individual furniture components, preserving chair and shelf gaps and the angled door room. Tapered legs and lamps use short native cylinder sections, with a calculated maximum surface deviation below **0.025 studs** from the authored faceted shape. Thin decorative trim remains cosmetic.

The automatic runtime edition uses **15,807** native collision parts and **216** light anchors. This avoids server mesh downloads and plugin-only collision-fidelity changes. The performance pass enables streaming with a **64-stud minimum / 192-stud target**, replaces detailed Backrooms voting/minimap copies with primitive layout geometry, and limits locally active practical lights to the nearest **32**. Backrooms lights use brightness **0.45**, range **26**, and no shadows. See [BACKROOMS_PERFORMANCE_PLAYTEST.md](BACKROOMS_PERFORMANCE_PLAYTEST.md) for the required Rojo sync, Workspace settings, validation limits and exact tests.

An existing editor-kit `FittedCollision` is replaced during Play after the native collision is ready. It is not stacked with a second collision model. The map's appearance and authored layout remain intact.

## Exact playtest

1. Start a four-client Studio server. Verify everyone initially spawns in the lobby, including a player who resets during startup.
2. Queue all four players, vote Backrooms, and verify four separate ground-floor starts around the original central area. Confirm that distant annex rooms remain inside the playable arena bounds.
3. Walk to the central pedestal and capture the extraction item using the normal prompt/hold flow. Verify only one player owns it, its carrier indicator updates, and another player cannot claim it simultaneously.
4. Carry it upstairs to the green Dispatch pad. Stay on the pad until extraction completes; verify the existing result/reward flow returns the player to the lobby. Step off before completion and confirm the normal reset behavior. Without the item, standing there must not award extraction.
5. Stand directly below Dispatch on the ground floor while carrying the item: progress must remain inactive. Check its roof and nearby corridor too.
6. Die while carrying the item, recover the dropped item with another player, and extract. Test a second round to ensure markers, lights, and collision do not accumulate.
7. Walk both directions on all six stairs, visit E07's tiny box and both door rooms, and shoot through furniture gaps and at adjacent solid components. Sweep the camera across ceilings and walls for flicker. Under streaming, travel between far corners and check for missing floor collision or effects.
8. In a duplicate test place, temporarily move a calibration object individually or remove a required chunk. The map must stay off the ballot with an error. Undo, restart Play, and verify it returns.

## Files

Local verification: **667 native-geometry checks** and **2,899 gameplay regression checks** pass. These include all spawn supports, 426 stair/entrance clearance rays, 192 stair-support rays, and the Dispatch support surface. The map modules compile and the Rojo project builds. Gameplay regressions cover both import editions, moved/scaled imports, repeat preparation, rejection/recovery of misaligned geometry, vote selection, four spawns, and extraction on the correct storey. Actual Studio movement and multiplayer play still need the checks above.

Created: `src/server/BackroomsMap.luau`, generated `src/server/BackroomsRuntimeData.luau`, `tools/build_backrooms_runtime_data.py`, `tools/backrooms_cases.luau`, this guide, and runtime collision/validation reports in `assets/Backrooms_Optimized/`.

Modified: `src/shared/MapConfig.luau`, `src/server/ImportedMapPreparation.luau`, `src/client/MapVoteController.luau`, the existing gameplay test harness/cases, and Backrooms import/playtest documentation. Rojo project configuration and the existing combat/inventory/reward implementations are unchanged.
