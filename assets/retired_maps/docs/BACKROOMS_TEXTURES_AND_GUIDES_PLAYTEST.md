# Backrooms textures and navigated guides

The guide changes sync through Rojo. The textured map needs a new FBX import because the earlier palette export did not have usable surface UVs. The original files remain available.

## Textured asset

Use `assets/Backrooms_Textured/Backrooms_Textured.fbx`, or open `Backrooms_Textured.blend` in that folder to inspect the finished materials. The export keeps the 210 named spatial visual chunks and five collision templates. Mesh origins and bounds retain the existing gameplay calibration, so the automatic spawns, fitted collisions, item and Dispatch extraction continue to work.

The shared PBR set covers all 45 authored material colors: patterned yellow wallpaper, carpet fibers, acoustic ceilings, vinyl seams, wood grain, upholstery and lampshade fabric, paper/cardboard, worn plaster/concrete/paving, courtyard grass, glass, and metal. Color is 2048 square, normal 1024, roughness 512, and metalness 256. Four shared texture assets avoid individual texture downloads for every room. The PNGs contain surface detail without baked scene lighting.

Texture tiling introduces some extra visual triangles. `texture_validation.json` records the final triangle/asset/file counts, and `surface_validation.json` checks the new surfaces against the previous optimized map in both directions. The fitted collision dataset is unchanged. Actual import speed, texture memory and FPS must be profiled in Studio.

Final export: **215 mesh assets**, **712,382 visual triangles** (palette edition: 407,328), **15.59 MB FBX**, and **6.32 MB total PBR PNGs**. The extra triangles split long surfaces at texture tile boundaries; no extra collision Parts are created. This is a texture-quality tradeoff, not a measured speed improvement over the palette edition.

Validation passed **1,120,932** surface/bounds checks, with all compared positions within **0.001 studs** of the previous surfaces. The largest chunk has **13,160 triangles**, below the 20,000 import limit. **2,954** mocked gameplay checks, Luau compilation and the Rojo build passed. The routing regressions exercise real service logic with a mocked pathfinder; a live Studio navigation-mesh test is still required. Preview renders are `doors_preview.png` and `furniture_preview.png` in the asset folder.

## Studio steps

1. Stop Play and save the place. Move the old Backrooms model into ServerStorage so the two editions do not overlap or both enter the map pool.
2. Import `assets/Backrooms_Textured/Backrooms_Textured.fbx` with its PNGs available alongside it. Use Studs, Anchored on, Merge Meshes off, Insert Using Scene Position on, and Set Pivot to Scene Origin on. Keep all 215 meshes together in one Model; retain the `BR_` and `CO_` names.
3. Check a `BR_` MeshPart's SurfaceAppearance. Its maps should be `Backrooms_Color.png`, `Backrooms_Normal.png`, `Backrooms_Roughness.png`, and `Backrooms_Metalness.png`. If Studio imports only the color texture, add a SurfaceAppearance to one BR_ MeshPart and upload/select the four supplied PNGs in the corresponding properties. Select the full imported map Model and paste `tools/apply_backrooms_textures.luau` into the **edit-mode Command Bar**. It copies that complete appearance to all 210 visual chunks. No invented or placeholder Roblox asset IDs are used.
4. Sync Rojo. The new server guide script creates `GuidePathRequest` automatically; do not create remotes manually. Save the place. Keep the streaming settings from the previous performance pass.

The open Studio/Blender document was not connected to this session, so importing/applying these assets and syncing the code are manual steps.

## Guide behavior

- Gold arrows mark a fixed route through the navigation mesh. Their positions are spaced from the destination, so walking forward does not drag the main trail with the player.
- Pale blue arrows connect an off-route player back to the main route. This connection also uses pathfinding, including when the main route is nearby but behind a wall.
- Main paths change when the objective switches, the character/map changes, a blockage appears ahead, or a newly computed route is meaningfully shorter. A six-second/movement check and small improvement threshold avoid constant jitter.
- The server chooses the player's origin and the objective/extraction destination from existing game state. Clients cannot request arbitrary destinations or spam concurrent computations. Server pathfinding sees rooms that have not streamed to the client.
- Missing/failed paths hide the arrows and retry. There is no straight-line fallback. Arrows wait for visible floor collision to stream in, stay above the surface, and do not affect physics, combat or extraction authority.
- If the item pedestal itself cannot be walked onto, the pathfinder tries a visible pickup approach within six studs on the same floor. Extraction still requires a path to its actual floor. Blocked connecting paths also update while standing still.
- Guides still obey **Settings → Tips / guides**. They only appear during raids while the player is alive. Path distance, rather than direct proximity through a wall, controls when they hide near the goal.

## Exact playtest

1. Start a four-client server, queue everyone, and vote Backrooms. Inspect wallpaper at a hallway corner and across a chunk boundary; inspect carpet, ceiling tile seams, desks, angled doors, lampshades, courtyard grass and concrete. Confirm the material stays textured without excessive gloss or black normal-map patches.
2. Stand still and then walk along the gold arrows toward the central extraction item. They should lead through actual openings and remain at the same world locations as you pass them. Observe from both sides of a wall: no arrow should be drawn as a direct connector through it.
3. Enter an adjacent room or circle a furniture pile. Blue connecting arrows should lead around its walls back to the gold route. Rejoin the route; the blue connector should disappear without shifting the gold trail.
4. Capture the item, then follow the new route to upstairs Dispatch. It should use an accessible staircase and upper corridors. Standing on the lower floor directly below extraction must not hide the guide as though you arrived.
5. Turn Tips off/on, die/respawn, leave the raid, and play a second round. Old trails must disappear and any late pathfinding response must not restore them in the lobby.
6. In a disposable playtest, obstruct a corridor ahead with a collidable anchored Part. Wait for navigation to update: the route should change or hide/retry if no route exists. Remove the obstruction and confirm recovery. Enable Studio's Navigation mesh visualization to diagnose an unwalkable opening; the guide will not fabricate a route through it.
7. Travel to the far wings and return under streaming. Floors and guides should reappear safely. Compare FPS, client memory and cold join time on the same route and graphics quality against the palette edition; no measured FPS claim is made from the offline checks.

## Files

Created gameplay: `src/shared/GuideRoute.luau`, `src/server/GuidePathService.luau`, `src/server/GuidePaths.server.luau`.

Modified gameplay: `src/client/GuideController.luau`, `src/shared/GuideConfig.luau`.

Created assets/tools/docs: `assets/Backrooms_Textured/` (FBX, Blender file, four PBR maps, wallpaper source, previews and validation/provenance reports); `tools/texture_backrooms.py`, `tools/inspect_backrooms_textures.py`, `tools/validate_backrooms_textured.py`, `tools/render_backrooms_textured.py`, `tools/apply_backrooms_textures.luau`, `tools/guide_path_cases.luau`, and this guide. Modified `tools/test_gameplay.py` to run the navigation regressions and `BACKROOMS_GAMEPLAY_PLAYTEST.md` to link this setup. Build/test outputs are under `tools/`.

Wallpaper was generated with the built-in imagegen tool; its saved source and full generation prompt are in this asset folder. The remaining material patterns and PBR maps were authored and baked in Blender.

Reference behavior: [Roblox pathfinding and streaming](https://create.roblox.com/docs/characters/pathfinding), [Roblox PBR texture maps](https://create.roblox.com/docs/art/modeling/surface-appearance).
