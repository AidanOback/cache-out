> Updated runtime: the game now prepares the current Pompeii Vast and Subway FBX imports automatically. No Command Bar helper is required. See [automatic setup and playtest](../../IMPORTED_MAPS_PLAYTEST.md). Older manual-helper/native-template instructions below are retained for standalone asset history.

# Pompeii Vast — optimized edition

Use **Pompeii_Vast_Optimized.fbx** for the next import. The 1,110-stud island, detailed cavern, four spawn anchors, stone-spire cover, and symmetrical routes remain. This revision is now the game's Pompeii vote entry; startup prepares it automatically. Follow `../../IMPORTED_MAPS_PLAYTEST.md` for the current game workflow.

| Export measure | Previous Vast | Optimized Vast |
| --- | ---: | ---: |
| Mesh objects | 745 | **145** (81% fewer) |
| Triangles | 333,024 | **304,612** |
| FBX bytes | 11,992,124 | **10,048,092** |
| Maximum triangles per mesh | 7,000 | 9,000 |
| Precise collision meshes after setup | All solid batches | **4** |

The remaining physical environment uses 4,141 invisible anchored primitive colliders and 32 small convex-hull meshes. Decorative meshes have collision/query/touch disabled and cheap Box fidelity; visible objects use Automatic render fidelity. Ore lights have shadows disabled. Spatial chunks allow separate districts to be culled, instead of making the entire island one mesh. This reduces upload objects and expensive mesh collision; it is not a measured FPS claim. Roblox recommends simpler custom collision for complex environments in its [performance guidance](https://create.roblox.com/docs/performance-optimization/improve).

## Cleanup

- Revision 6 closes the unused spaces below all four exterior ascent paths with solid rock retaining bases and matching collision.
- Widened all four curved descent floors and all four lower exit floors into their cave walls, closing exposed edge gaps.
- Joined each descent entrance into its curved floor as one watertight mesh; matched its narrower entrance collision to avoid an invisible shelf.
- Replaced the volcano's oversized rectangular exit cutouts with fitted arch cuts following the winding tunnels, closing the unused openings beside the cave mouths.
- Rebuilt the four spawn shelters with correct transforms.
- Separated overlapping terrace/ramp and lower-floor/exit surfaces.
- Added actual side entrances to the four curved cave descents.
- Fixed gaps between hidden curved-floor colliders.
- Trimmed overlapping ascent parapets and recessed crystal bases.
- Moved villas out of the temple, baths and theatre footprints.
- Relocated 31 tree/prop assemblies away from building footprints.
- Replaced overlapping ash polygons with one baked ground texture.
- Gave lower tunnel mouths grounded rock cliffs and brought the mouths inward so the cliffs do not block the starts of the ascent paths.
- Preserved the detailed central cave and its stone-spire cover; simplified small vegetation and redundant roof trim.

## Files

- **Pompeii_Vast_Optimized.blend** — consolidated scene matching the FBX.
- **Pompeii_Vast_Optimized_Editable.blend** — cleaned scene with individual objects.
- **Pompeii_Vast_Optimized.fbx** — import this file.
- **Pompeii_Vast_Optimized_ImportSetup.luau** — generated, self-contained Studio setup; required for the intended collision behavior.
- **Pompeii_Palette.png**, **Vast_AshGround.png** — portable textures, also embedded in the FBX and packed into Blender.
- **Preview_*.png** — final rendered views.
- **Pompeii_Vast_Optimized_Validation.json**, **Pompeii_Vast_NativeValidation.json**, **Pompeii_Vast_SealsValidation.json**, **Coplanar_Audit_After.json** — validation results.
- **Pompeii_Vast_Optimized_Manifest.json**, **Pompeii_Vast_Optimized_Collision.json** — dimensions, routes and generated collision data.

## Import and setup in Studio

1. Stop any running playtest. Open a separate test place so the previous Vast map is not also rendering or colliding in the same location.
2. Use **File → Import**, select `Pompeii_Vast_Optimized.fbx`, and name the result `Pompeii_Vast_Optimized`.
3. Set **Merge Meshes off**, **Import Only As Model on**, **Anchored on**, **Add to Workspace on**, and **Set Pivot to Scene Origin on**. Import both embedded textures and retain the marker objects. For a local iteration you can turn **Upload to Roblox off**; enable it under the game's owner when preparing shared game assets. See the [Roblox importer settings](https://create.roblox.com/docs/studio/importer).
4. Select only the imported top-level Model in Explorer. In **edit mode**, paste the complete contents of `Pompeii_Vast_Optimized_ImportSetup.luau` into Studio's Command Bar and execute it. Use this updated revision 6 helper. It rejects older imported models: re-importing the new FBX is required, as running the helper alone cannot replace the visible geometry.
5. The helper calibrates the model using its 20-stud ruler, hides markers, configures visual meshes, creates invisible collision and adds shadowless ore lights. It is safe to rerun on the same model: it replaces only its own generated collision folder. It does not add active SpawnLocations or change game scripts, lighting globals, map voting or Workspace streaming settings.
6. If Studio reports that collision fidelity could not be assigned, set the four **PHYS_** meshes to **PreciseConvexDecomposition**, the 32 **HULL_** meshes to **Hull**, and all other meshes to **Box** in Properties. Keep collision off on the visual batches; their invisible native colliders provide movement and bullet blocking. These choices follow Roblox's [collision documentation](https://create.roblox.com/docs/workspace/collisions).
7. Confirm `SCALE_20_STUDS` measures 20 studs along its largest dimension. The main island foundation should be about 1,110 studs across. Leave hidden spawn/objective/extraction anchors attached for later game integration.

## Exact playtest

1. Focus `SPAWN_E_01` in Explorer, move the camera above its ruined shelter, and use **Play Here**. Walk along both sides of the exterior ascent base and confirm you cannot enter underneath it, then climb to the rim. Repeat from `SPAWN_N_01`, `SPAWN_W_01`, and `SPAWN_S_01`.
2. Jump from the rim into the extraction terrace. Enter the curved descent through its side opening. Walk across the entrance join and along both floor/wall joints, then drop into the lower item chamber. Repeat all four descents and all four lower exit tunnels. Check for floor holes, invisible walls, foot snags and overhead obstructions; the intentional drop at the end of each descent should remain open.
3. Strafe around the pedestal and all large cover spires. Verify that small gravel and crystals do not block movement. Test shooting into stone cover after integrating the existing server-authoritative weapon system.
4. Leave through each lower exit and drop outside. Check that its cliff is solid, the nearby ascent is accessible, and a normal jump cannot reverse the drop. Re-climb to the extraction terrace using the game's real movement settings.
5. Walk through both doorways of every villa near the temple, baths and theatre. Inspect the spawn shelters, moved prop clusters, boats and cave entrances from close range. Move the camera across the terrace and cave floors at shallow angles to look for flicker.
6. Run the same route with two Studio test clients, then on a representative low-end device. Record import duration separately from in-game frame time, memory and physics cost. Compare in separate test places with matching graphics settings and no duplicate map loaded. This export has not been profiled in Roblox, so target-device performance remains a required check.

## Validation scope

- **2,606 checks passed:** FBX round-trip, preserved mesh names/positions/UVs, dimensions, four-way route symmetry, authored floor/head clearance, continuous passages and drop landings.
- **10,865 checks passed:** generated native collider transforms, supported walking lanes and floor/wall seams, blocked underpath access, complete passages, building doorways, spawn clearance and one-way drop landings. Convex-hull meshes are tested as actual computed convex hulls; the four precise meshes are tested against their authored triangles.
- **5,046 sealing checks passed:** watertight topology for four ascent banks, eight cave floors and the volcano shell; dense floor support samples to both wall joints; blocked underpath access; and sealed unused gaps beside the lower exits.
- **0 near-coplanar overlaps found** among **50,127 sampled source face centers**, using a 0.018-stud proximity threshold. This specifically checks separate-object surfaces, rather than proving every possible view is artifact-free.
- The generated setup compiles with Luau.

Roblox's four generated precise mesh colliders, actual character jump/slope behavior, asset-service import time, frame rate and device-specific visual artifacts still require the Studio/device test above. FBX art alone does not implement pickups, extraction or map voting.

## Rebuild tools

Run `tools/pompeii/optimize_vast.py` in background Blender. It reads the previous Vast editable scene and writes this separate edition. Run `validate_vast.py -- --optimized`, `validate_vast_native.py`, `validate_vast_seals.py`, and `audit_vast.py -- --optimized` afterward. The existing live map and production scripts are not modified.

Created for revision 6: `tools/pompeii/seal_vast_routes.py`, `tools/pompeii/validate_vast_seals.py`, and `Pompeii_Vast_SealsValidation.json`. Modified for revision 6: `optimize_vast.py`, `vast_collision.py`, `VastOptimizedSetup.luau`, `validate_vast_native.py`, this README, and the regenerated Blender/FBX files, setup helper, collision/manifest data, validation reports and preview images in this folder.

Created for this optimization: this asset folder, `optimize_vast.py`, `vast_collision.py`, `VastOptimizedSetup.luau`, `validate_vast_native.py`, and `audit_vast.py`. Updated: `build_vast.py` (transform refresh and proper side portals), and `validate_vast.py` (optimized-edition and continuous-passage checks).
