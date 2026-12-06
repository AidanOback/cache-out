# Records Annex — Backrooms map

**Current expanded version:** the map now spans 720 × 612 studs, with 33 new ground-floor rooms, 21 new upstairs rooms, and four additional stairs. Use [BACKROOMS_EXPANSION_PLAYTEST.md](BACKROOMS_EXPANSION_PLAYTEST.md) for current geometry checks, the surface audit, room locations, import notes, and exact playtests. The sections below document the original central map and its unchanged objective/spawn positions.

The current Blender document is saved as `assets/Backrooms.blend`. The pre-build scene is preserved in `assets/Backrooms_before_build.blend`; the first office layout is preserved in `assets/Backrooms_before_courtyard.blend`. One Blender unit represents one Roblox stud; the ground footprint is approximately 160 × 152 studs. The central item area now follows the supplied enclosed courtyard reference: an 80 × 68-stud chamber, a 68-stud ceiling, six rows of sealed dark windows, four green plots, crossing stone paths, and a circular item plaza. The surrounding corridors retain 15-stud ceilings. Dispatch is 16 studs above the ground floor.

## Review in Blender

The scene opens through `CAM_02 Combat hall`, an elevated courtyard composition matching the reference. `CAM_05 Courtyard eye level` provides the player-height view; `CAM_03 Dispatch` shows extraction. For a cutaway, hide `05 Ceiling - toggle for cutaway` and inspect from above. The overview PNG additionally hides the upper east and south facades to reveal the layout; the Blender model and FBX retain all four facades.

Collections separate structure, panels, tactical cover, the upper floor, ceilings, fixtures, office details, wayfinding, gameplay markers, and cameras. The amber case in the middle is the item location. The green outlined pad in Dispatch is the extraction location. Neither prop implements gameplay logic.

## Validation already performed

- Four routes to the central item approach: 89.74–92.08 studs, approximately 4.99–5.12 seconds at the project's normal speed of 18 studs/second. These are geometric estimates on a two-stud navigation grid, with a 1.25-stud player radius and no diagonal corner cutting; they are not timed Roblox runs.
- All sampled ground and upstairs walk cells connect to their respective objectives.
- Scene ray checks cover stair passage, overhead clearance, upper thresholds, all four courtyard entrances, and the raised courtyard ceiling. See `assets/Backrooms_validation.json` for the current result.
- Both stairs have 32 half-stud risers, 1.125-stud treads, and 10-stud clear width.
- Item-to-extraction routes are approximately 217 studs via the east stairs and 282 via the west stairs: roughly 12 and 16 seconds walking. The longer western route provides an alternate approach to the room.
- The navigation and ray checks do not simulate jumping, sliding, collision fidelity, combat visibility, or networked play. Validate those in Studio.

Detailed results are in `assets/Backrooms_validation.json`. `assets/Backrooms_layout.json` contains floor rectangles, solid boxes, rotations, and marker positions in Blender coordinates.

## Roblox Studio work required

This task authors the Blender environment and an FBX export. It does not register a new playable map, change the current city, or implement item pickup/extraction rules.

1. Import `assets/Backrooms.fbx` into a separate test place/model. Preserve individual objects instead of joining the whole maze into one collision mesh. Check that the courtyard measures 80 × 68 studs, its ceiling is 68 studs high, and a riser measures 0.5 studs; adjust import scale if necessary.
2. Anchor the geometry. Floors, walls, stairs, cover, and columns need collision. Ceiling panels need collision to prevent jumping out. Cosmetic floor tiles, lettering, trim, lights, and drawer details should not collide. Prefer simple box collision for box-shaped solids; check the individual stairs and doorway openings after import. Do not use one convex collision hull for the entire map.
3. Add Roblox lighting at the corridor fluorescent fixtures and broad, soft lighting near the courtyard ceiling. FBX contains geometry and diffuse material colors; it does not reproduce Blender area lights, emission, or procedural grain. The courtyard's dark windows are sealed cosmetic panels; keep their backing walls collidable. Grass and the circular paving are walkable visual surfaces, not obstacles.
4. Create four temporary spawn points at the colored entry mats. Authoring marker positions below are Blender X/Y/Z, not Roblox X/Y/Z; use the imported mat locations to avoid axis-conversion mistakes. Use the amber case and upstairs green pad as the temporary item and extraction locations.
5. Before adding this map to the live game, connect these locations through the existing map registration and server-controlled round/objective systems. Imported Empty objects/custom properties may not become gameplay markers automatically. Item ownership and extraction success must stay server-authoritative.

| Marker | Blender position | Landmark |
| --- | --- | --- |
| SPAWN_01 | -77, -45, 3 | Amber western entry |
| SPAWN_02 | -41, 73, 3 | Blue northern entry |
| SPAWN_03 | 75, -17, 3 | Green eastern entry |
| SPAWN_04 | 51, -65, 3 | Red southern entry |
| OBJECTIVE_Records | -2, 0, 3.5 | Amber case inside the cover ring |
| EXTRACT_Dispatch | 35, 40, 19 | Green pad on level 01 |

## Exact playtest sequence

1. Start one server with four clients in Studio. Assign one client to each entry mat. Use identical movement speed and equipment for the first timing test; disable sprint/slide for this measurement.
2. Start together and walk the shortest route to within seven studs of the item. Repeat five times, rotating players through all four spawns. Record each route's median time. Investigate a spread above 0.5 seconds. Verify that players cannot shoot another spawn directly from their own spawn.
3. Walk through each courtyard entrance and around the low garden walls in both directions. Cross all four grass plots and the circular item plaza. Check each angled wall for snagging and test crouch-height and standing-height protection; cover usability depends on the final avatar/camera dimensions. Confirm the tall window grid cannot be entered or used to reach Dispatch.
4. From the case, take the east route: east hub entrance, south through the perimeter circulation, enter the east stairwell from its southern end, climb to level 01, then move north to Dispatch's eastern doorway. Repeat via the west route: west hub entrance, outer western corridor, west stairwell, upstairs northern corridor, Dispatch's northern doorway. Both should take materially longer than reaching the item from the hall.
5. Walk up and down all 32 steps on each stair. Test both Dispatch entrances simultaneously with two players. Check for invisible collision across thresholds, low ceilings, floor gaps, and camera clipping.
6. Enable the project's sprint, jump, slide, and slide-jump behavior. Try crossing partitions, bypassing stairwells, reaching the upstairs slab from ground-level props, and escaping the perimeter. Correct collision or geometry before enabling the map in matchmaking.
7. Run at least eight four-player rounds, rotating spawns. Record first-item arrival, fights at each entrance, extraction approach used, and repeated camping positions. Test two defenders in Dispatch against players approaching from both doors.
8. Once the existing server objective system is connected, verify that pickup transfers the item correctly, only the carrier can satisfy extraction requirements, death drops/clears the item according to existing rules, and clients cannot award themselves success.

## File changes

Modified: `assets/Backrooms.blend`.

Created: `assets/Backrooms_before_build.blend`, `assets/Backrooms.fbx`, `assets/Backrooms_layout.json`, `assets/Backrooms_validation.json`, the three `assets/Backrooms_*.png` previews, this guide, and `tools/backrooms_blender_bridge.py`, `tools/inspect_backrooms_scene.py`, `tools/build_backrooms.py`, `tools/validate_backrooms.py`, `tools/render_backrooms.py`. Blender also maintains its automatic `.blend1` save backup; preview logs are in `tools/backrooms-*.log`.

No gameplay scripts or Rojo project settings were changed for this map.

Courtyard revision: modified `assets/Backrooms.blend`, `assets/Backrooms.fbx`, the overview/interior previews, layout/validation JSON, `tools/build_backrooms.py` (protects the revised scene from an old-layout rebuild), `tools/render_backrooms.py`, `tools/validate_backrooms.py`, and this guide. Created `assets/Backrooms_before_courtyard.blend`, `tools/inspect_backrooms_courtyard.py`, `tools/revise_backrooms_courtyard.py`, and `tools/tune_backrooms_courtyard.py`. The extraction geometry and spawn marker positions remain unchanged.
