# Records Annex — expanded labyrinth

The live Blender document is saved in `assets/Backrooms.blend`. The main courtyard retains its shape, location, materials, four entrances, and item position. Its surrounding labyrinth now spans **720 × 612 studs**, from Blender X -360 to 360 and Y -310 to 302. That extends 320 studs beyond each east/west courtyard edge and 272 beyond each north/south edge.

The expansion adds **33 ground-floor rooms, 21 upstairs rooms, and four stairs**, for six stair routes in total. Main new corridors are 24 studs wide, upstairs corridors 20, and room links 16. The upper network has its own inner and outer loops, side branches, offices, storage areas, and connections back to Dispatch. Upper floors remain at Z 16.

There are **738 furniture props**, including cabinets, wardrobes, desks, chairs, sofas, shelving, lamps, and ordinary paneled doors. Sixteen new rooms contain no furniture. The two door rooms contain 54 and 38 door props respectively. The one-box room contains exactly one small box. Some furniture intersects the floor, ceiling, walls, or other props deliberately; walking routes are kept clear of the dense piles.

For current Roblox setup, see [playable Backrooms](BACKROOMS_GAMEPLAY_PLAYTEST.md) and [the smaller optimized import](BACKROOMS_OPTIMIZED_IMPORT.md). These supersede the manual integration steps below.

## Checked

- All 54 new rooms are connected to their floor's main circulation. All four new stairs have reachable endpoints on both levels.
- All **426** stair and entrance ray-clearance checks pass.
- Four unchanged spawn positions have geometric item-approach estimates of **4.99–5.12 seconds**, at 18 studs/second.
- No furniture bounds intrude into the empty or single-box rooms.
- The final surface audit examined **157,736 mesh faces** and found **zero overlapping, similarly facing coplanar polygons** above its area threshold of 0.001 square studs, using plane grouping rounded to 0.001 studs and exact convex polygon clipping within each group.
- Ceiling cleanup retained 414,351 of 414,528 square studs of downward-facing ceiling surface; the difference was duplicate coverage. All 35 ceiling ray checks in the single-box room pass.
- Coincident surface coverage was removed; ceiling grids have non-overlapping crossings. Closed-component face normals were corrected. Noncoplanar phasing intersections remain intentional.
- The two-stud navigation grid uses a 1.25-stud player radius and 5.4-stud body height. Small inaccessible pockets inside/between furniture remain in the conservative bounding-box model: 29 samples downstairs and four upstairs. All rooms and required routes are reachable. This is not a Roblox runtime movement or collision test.

Reports: `assets/Backrooms_expansion_validation.json`, `assets/Backrooms_expansion_clearance.json`, `assets/Backrooms_surface_cleanup.json`, `assets/Backrooms_ceiling_coverage.json`, and `tools/backrooms-surface-audit.json`.

## Find the rooms

These are **Blender X/Y/Z coordinates**, not Roblox axis coordinates. Floor plans label every department.

| Room | Center | Contents |
| --- | --- | --- |
| E02 / Door interference | 186, 108, 0 | 54 tilted, overlapping, embedded doors |
| E03 / Furniture repository | 276, 56, 0 | Mixed wooden furniture pile |
| E07 / One small box | 320, 260, 0 | One 0.6-stud box in an 80 × 64 room |
| W02 / Large vacancy | -320, 54, 0 | Empty 80 × 80 room |
| W03 / Furniture compression | -238, -22, 0 | Second dense furniture pile |
| N07 / Repeating cubicles | -116, 132, 0 | Irregular office workstations |
| U02 / Upper workstations | 166, -100, 16 | Office linked westward to the upper loop |
| U06 / Document mountain | 140, -260, 16 | Upstairs furniture accumulation |
| U11 / Misplaced doors | -264, 112, 16 | 38 more intersecting doors |
| U13 / Empty north office | -112, 268, 16 | Empty upstairs room |

New stair bases: east `(188, -96, 0)`, west `(-212, 84, 0)`, north `(84, 188, 0)`, south `(-100, -252, 0)`. Each rises northward 36 studs to the upper floor, using 32 half-stud risers and 12-stud tread width.

## Blender review

The file opens on the large map camera. Collections `20` through `29` contain the new architecture, ceilings, furniture, fixtures, signs, and trim. Toggle ceiling collections `05`, `22`, and `23` for cutaways. The ground overview PNG hides the added upper floor to expose downstairs; the full model and export retain both floors.

Use cameras `CAM_06 Furniture repository`, `CAM_07 Door interference`, `CAM_08 One small box`, `CAM_09 Empty room`, and `CAM_10 Upper labyrinth` for room views. The original courtyard cameras remain available.

The vector plans are `assets/Backrooms_level_00_plan.svg` and `assets/Backrooms_level_16_plan.svg`; the second filename uses the upper floor's height, and the drawing is labeled Level 01. They show rooms, connecting corridors, stairs, courtyard scale, and department codes.

## Roblox Studio steps and exact playtest

1. Import the refreshed `assets/Backrooms.fbx` into a separate test model. Verify the full footprint is 720 × 612 studs, the courtyard is 80 × 68, and the stairs have 0.5-stud risers. Anchor the architecture and furniture. Keep cosmetic trim, lettering, ceiling-grid strips, and light diffusers noncollidable. Use simple collision for the solid architecture; check door and furniture collision individually rather than merging the whole map into one convex mesh.
2. Restore lighting in Studio: FBX does not recreate Blender area lights, procedural carpet/wallpaper grain, or emission. The fixtures show intended locations. Preserve light and dark variation while keeping routes readable.
3. If an earlier version is already imported, replace that test model with this export; do not stack both versions at the same coordinates. Duplicate whole-map imports would reintroduce overlapping surfaces even though this asset's audit is clean.
4. Start a four-client Studio server with equal movement/equipment. Put one player at each original entry mat. Walk to the central item without sprinting, five runs per spawn; rotate players and compare median times. Investigate a spread above 0.5 seconds. Recheck with sprint, slide, and slide-jump enabled afterward.
5. Take each new annex exit from the old perimeter, then complete one downstairs outer loop. Walk into every room shown on the ground plan. Confirm E07 contains only its small box and the rooms marked empty have no furniture poking through their walls.
6. Climb all six stairs both ways. Check the first and last step and overhead clearance. Upstairs, complete both the inner and outer loops, visit U02 through its western link, then return to Dispatch. Test its original extraction approaches as well.
7. In both door rooms, circle the piles and try every clear route while crouching, jumping, and sliding. Look at doors against walls/floors from shallow angles and while moving the camera; surfaces should not flicker. Test whether tilted furniture permits leaving the playable building or bypassing floor separation.
8. Inspect ceiling-grid crossings, long wall trim, stair roofs, and floor transitions from both close and distant camera positions. There should be no competing coplanar surfaces. Check the imported result specifically, because Studio's import scale and collision settings are separate from Blender verification.
9. Once registered through the existing server map/round system, run four-player rounds with rotated spawns. Verify item ownership, death handling, and extraction remain server-controlled. This Blender task has not added map registration or changed gameplay scripts.

## Reference use

Your supplied furniture heap and reversed-stop-sign corridor images guided the furnishings, lighting, and phasing. Additional visual inspiration came from the yellow maze in [WIRED's Backrooms article](https://www.wired.com/story/what-are-the-backrooms/) and [repeating office cubicles](https://www.pinterest.com/pin/amari-on-instagram-one-of-my-favorite-settings-for-liminal-spaces-would-be-office-cubicles-these-places-might-conjur-up-memories-of-all-the-monotonous-in-2025--705235622935004348/). The modeled assets are procedural original geometry; no images were imported as textures.

## Files

Modified: `assets/Backrooms.blend`, `assets/Backrooms.fbx`, `assets/Backrooms_layout.json`, `assets/Backrooms_overview.png`, `tools/render_backrooms.py`, and `BACKROOMS_PLAYTEST.md`.

Created: this guide; `assets/Backrooms_before_expansion.blend`, `assets/Backrooms_before_expansion_layout.json`, `assets/Backrooms_before_surface_cleanup.blend`; the expansion validation/clearance and surface-cleanup JSON files; both SVG plans; furniture, doors, and tiny-box PNG previews; `tools/backrooms_expansion_layout.py`, `tools/backrooms_furniture.py`, `tools/expand_backrooms_annex.py`, `tools/fix_backrooms_annex_connections.py`, `tools/validate_backrooms_expansion.py`, `tools/check_backrooms_annex_scene.py`, `tools/audit_backrooms_surfaces.py`, `tools/finish_backrooms_surfaces.py`, `tools/finalize_backrooms_grid.py`, and their report/render logs.

No Luau gameplay scripts or Rojo project settings were changed. The original spawn/item/extraction markers retain their positions. Automatic `.blend1` saves are also maintained by Blender; use the explicitly named backups above for prior versions.

Additional created verification helpers: `tools/check_backrooms_ceiling_finish.py`, `tools/check_backrooms_cleanup_stage.py`, and `tools/restore_backrooms_surface_source.py`.
