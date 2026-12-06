# Automatic Pompeii Vast and Subway setup

The game now prepares imported maps automatically before map discovery and voting. Do **not** run either Command Bar setup script.

The September 20 startup failure (`cannot write 'RenderFidelity' (lacking capability Plugin)`) is fixed. Server preparation preserves imported rendering fidelity and never writes plugin-only mesh fidelity properties. Existing complete imports need only a Rojo sync and a new Play session; no re-import is needed for this fix.

## What you need in Studio

1. Stop Play and sync the updated Rojo project. The old `PompeiiNativeTemplate` is no longer part of `default.project.json` and is never cloned by startup.
2. If already imported, keep your complete **Pompeii_Vast_Optimized** and **Abandoned_Subway** Models in Workspace. No re-import is required for matching current FBXs, even if their setup scripts were never run. Keep each import in a separate Model with its marker objects and all mesh chunks intact.
3. If either is absent, import `assets/Pompeii_Vast_Optimized/Pompeii_Vast_Optimized.fbx` or `assets/Abandoned_Subway/Abandoned_Subway.fbx` with **Merge Meshes off**, **Import Only As Model on**, and **Anchored on**. Preserve markers and embedded textures. Code cannot manufacture uploaded MeshParts from a local FBX file; this initial import is the only required asset step. Existing older Pompeii imports are preserved in ServerStorage during Play, but are excluded from voting.
4. Start a fresh Play session. Startup calibrates both maps to their authored scale, builds native collision and lights, hides gameplay markers, and disables visual-mesh collision. Previously generated helper collision is replaced. Map preparation occurs after lobby respawns and player handlers are installed, and new collision is built outside Workspace with periodic yields.
5. Queue and vote for **Pompeii** or **Subway**. The Pompeii card now means **Pompeii_Vast_Optimized revision 6** only. No fallback to the old island occurs. A missing, wrong-revision, incomplete or failed import stays off the ballot. Check Output and the model's `ImportedMapPreparationError` attribute for the exact missing mesh or alignment error.

## Exact playtest

1. Start four Studio clients. Join/reset during startup; everyone must remain visible in the lobby with Play and other lobby UI available. Neither map creates active SpawnLocations.
2. Vote Pompeii. Confirm four shore spawns on the **1,110-stud** island. Inspect the sealed ascent bases and climb each route. Jump into the volcano, descend to the lower cache, leave through a lower exit, and climb back to extract. Test shooting the cave spires and exterior rock cover. There should be no invisible box blocking the hollow volcano or cave entrances.
3. With the item, stand on the upper extraction dais: progress should advance. Stand in the item cavern directly below: it must not advance. Return to the lobby after the round.
4. Vote Subway. All four players must spawn on the upper concourse, with the cache upstairs. Walk every stairway and train entrance; collect the cache and extract from the middle carriage aisle. The upper concourse, train roof and outside platform must not count as extraction.
5. Complete another round on each map. Check that collision/light folders do not duplicate. Verify guide arrows switch from cache to extraction and hide only near the correct storey.
6. In a duplicate test place, temporarily remove one visual chunk or the revision marker before starting Play. That map should disappear from the vote and report the missing import component. Restore it and restart; the card should return.
7. Measure startup duration, frame time and memory with the real imports, including on a lower-end device. The visuals are unchanged. Subway uses 541 simple colliders; Pompeii uses 11,801 Parts/WedgeParts, including baked shell and cover collision, avoiding runtime mesh downloads and collision-fidelity permissions. This is more native geometry than the editor helper and needs device profiling.

## Validation

- Pompeii runtime collision: **18,525 checks passed**, including transformations, routes, floors, headroom, drop landings, wall seams, underpath blocking, spawns and building doors.
- **2,627 gameplay checks passed.** Tests exercise server restrictions on plugin-only MeshPart properties, fresh nested imports, unit calibration, generated supports, exact extraction surfaces, repeated preparation, editor-helper replacement, rejected duplicate/missing meshes, recovered imports, old-map retirement, both vote choices and lobby availability while preparation yields. The property-permission regression also reproduces the failure with the previous implementation.
- Rojo project build and map-module Luau compilation pass.
- Studio itself was not connected to this session. Real imports, actual character physics and device performance need the tests above.

## Files

Created: `src/server/ImportedMapPreparation.luau`, generated `PompeiiVastRuntimeData.luau` and `SubwayRuntimeData.luau`, `tools/build_imported_map_data.py`, `tools/imported_map_cases.luau`, and runtime collision/validation reports under both map asset folders.

Modified: `default.project.json`, `src/server/ArenaService.luau`, `src/server/MapRegistry.luau`, `src/shared/MapConfig.luau`, gameplay/UI/lobby test cases, the test harness, Pompeii collision validator, and map import documentation. The existing Subway vote card is reused. Blender scenes and visual FBXs are unchanged.

To regenerate runtime data after changing the authored scenes, run Blender with `--background --factory-startup --python tools/build_imported_map_data.py`; validate Pompeii with `--python tools/pompeii/validate_vast_native.py -- --runtime`. Run `python tools/test_gameplay.py tools/luau/luau.exe` for gameplay regressions.
