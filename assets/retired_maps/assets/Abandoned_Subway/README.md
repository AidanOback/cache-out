> Updated runtime: the game now prepares the current Pompeii Vast and Subway FBX imports automatically. No Command Bar helper is required. See [automatic setup and playtest](../../IMPORTED_MAPS_PLAYTEST.md). Older manual-helper/native-template instructions below are retained for standalone asset history.

# Abandoned Subway — Last Light, Line 09

A complete two-storey station for Cache Out. Four protected spawn anchors and the empty cache pedestal are on the upper concourse. Four matching stairways descend 30 studs to the lower platforms. Extraction takes place inside the middle carriage of the three-car train, with two wide doors on each side and connecting gangways to the adjoining carriages.

The 300 × 224 stud footprint combines open concourses and platform lanes with tile columns, ticket-machine banks, maintenance carts, service chests, benches and train partitions. The upper cross-shaped walkway connects the objective from four directions; guarded light wells reveal the train below. Closed service shutters mark boundaries. Stair undersides are filled and their sides enclosed. Decorative paper, chipped tiles, signs and cables do not block movement.

## Files

- `Abandoned_Subway_Editable.blend`: editable source with individual named objects, grouped architecture, lights, cameras and packed texture.
- `Abandoned_Subway.blend`: consolidated scene matching the FBX.
- `Abandoned_Subway.fbx`: **import this file** into Roblox Studio.
- `Subway_WeatheredAtlas.png`: the single 1024 × 1024 texture, also embedded in the FBX and packed into Blender.
- `Abandoned_Subway_ImportSetup.luau`: optional standalone Studio setup. The current game automatically creates collision, lights and correct scale; this helper is no longer required in the game.
- `Preview_Upper.png`, `Preview_Platform.png`, `Preview_Train.png`, `Preview_Stair.png`, `Preview_Cutaway.png`: rendered views. The roof is hidden only for the cutaway render; it remains in both saved Blender scenes and the FBX.
- `Abandoned_Subway_Manifest.json`, `Abandoned_Subway_Collision.json`: authored routes, markers and collision data.
- `Validation.json`, `Coplanar_Audit.json`: validation reports.

## Import into the game

1. Stop Play. Keep this import in its own Model, separate from the lobby, Pompeii and other maps. Avoid leaving a duplicate Subway import in the same position.
2. Import `Abandoned_Subway.fbx` with **Merge Meshes off**, **Import Only As Model on**, and **Anchored on**. Include the embedded texture and every `SUBWAY_` marker. Upload under the game's owner when preparing shared assets.
3. Select only the imported top-level Model. In Studio **edit mode**, paste the entire contents of `Abandoned_Subway_ImportSetup.luau` into the Command Bar and execute it.
4. The helper calibrates one authored unit to one stud, names the Model `Abandoned_Subway`, hides the eight markers, disables collision on visual meshes, and creates `_SubwayNativeCollision` with simple Parts/WedgeParts and shadowless light anchors. It can safely replace its own generated folder when rerun. Keep this folder inside the Model. Do not enable collision on the visual batches.
5. Sync Rojo, including the updated `src/shared/MapConfig.luau` and `src/client/MapVoteController.luau`, then restart Play. The existing map system discovers this map only when its four spawns, upper floor, cache marker, extraction marker and train support are all present. The vote card is named **Subway**; the round name is **Abandoned Subway**.

The helper does not create active SpawnLocations or change lobby spawning, global Lighting, streaming or the game's server-authoritative pickup/extraction systems. The server spawns the cache item above the empty upper pedestal. Extraction uses the actual native middle-car floor, not the train roof or the concourse directly above it.

## Exact playtest

1. Start one Studio client and verify you appear in the lobby with the Play/queue UI. Queue, select **Subway**, and verify deployment places you on the upper concourse.
2. Walk from each of `SUBWAY_SPAWN_A`, `B`, `C`, and `D` to the central cache pedestal. Use the wide passages around the stairwell ends. Inspect floor joins and try the alternate side of each cover island.
3. Pick up the cache using the existing game interaction. Check that guide arrows switch toward the lower extraction location when enabled. The pedestal must not contain an extra decorative item.
4. Descend and climb each of the four stairways. Walk against both cheeks and across both landings. Check for invisible walls, foot snags, floor gaps and places that incorrectly allow entry underneath the steps.
5. Enter the middle train car through all four side doors. With the cache, stand in its clear aisle and verify extraction progresses. Without the cache, extraction must not succeed. Walk out onto the platform and confirm progress stops. Stand on the upper concourse above the car and on the car roof: neither should count as extraction.
6. Traverse both connecting gangways and all carriage doors. Shoot into the columns, cart bodies and carriage walls to verify cover. Window security bars are physical; visible gaps between them allow shots through.
7. Run four Studio clients, confirm four distinct upper spawns, and contest the objective and extraction from both platforms. Judge sightlines and cover using the real movement and weapon settings. Check the roof, platform tactile strips, signs, wall bands and stair edges from shallow camera angles for flickering.
8. Record import duration and in-game frame time/memory separately, then test a representative lower-end device. Import speed alone does not measure rendering performance.

## Validation and budgets

| Measure | Result |
| --- | ---: |
| Exported meshes, including markers | 83 |
| Triangles | 75,960 |
| Largest mesh | 4,020 triangles |
| FBX size | 2,174,476 bytes |
| Native collision Parts/WedgeParts | 541 |
| Texture atlases | 1 |
| Shadowless runtime point lights | 61 |
| Precise mesh collision dependencies | 0 |

- **7,019 asset checks pass:** sampled walking support and headroom along all four upper approaches, stairs and lower routes; source geometry clearance; twelve train door openings; spawn-to-spawn sightline blocking; closed floor meshes; filled staircase sides; extraction floor identity; mesh budgets; and FBX round-trip names, transforms, triangle counts, UVs and embedded texture.
- **Zero near-coplanar pairs found** among **18,906 sampled source face centers**, at a 0.018-stud threshold. This is a sampled separate-object audit, not proof against every possible device/view artifact.
- **2,404 gameplay regression checks pass**, including incomplete-import rejection, prepared Subway discovery, upper-objective/lower-extraction separation and compatibility with the existing circular arena boundary.
- Generated setup and changed Luau modules compile successfully.

The source and collision are checked locally in Blender. Actual Roblox importing, character physics, weapon interactions, extraction membership and device performance still require the playtest above. Blender preview lighting is an art reference; Studio uses the supplied light anchors and the game's Lighting settings.

## Created and modified files

Created: this asset folder and `tools/subway/build_subway.py`, `tools/subway/validate_subway.py`, `tools/subway/render_subway.py`, and `tools/subway/ImportSetup.luau`.

Modified: `src/shared/MapConfig.luau` (Subway discovery and extraction support), `src/client/MapVoteController.luau` (availability-controlled Subway card), and `tools/map_cases.luau` (Subway discovery regression cases). Existing map assets and server gameplay systems were preserved.

Rebuild using Blender in background mode with `--python tools/subway/build_subway.py`. For a faster geometry-only build, append `-- --skip-render`. Validate with `--python tools/subway/validate_subway.py`, then render with `--python tools/subway/render_subway.py`. Run gameplay checks using `python tools/test_gameplay.py tools/luau/luau.exe`.
