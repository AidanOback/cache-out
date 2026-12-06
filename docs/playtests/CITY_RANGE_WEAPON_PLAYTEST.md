# City details, range drills, and weapon handling

## Current update: detached skyline, clear street props, higher extraction

**The latest complete city is `assets/city1_spaced.fbx`.** Import this version for the detached exterior buildings and bench cleanup. It includes the earlier floor, glass, crane, and pavement fixes. The previous `city1_refined.fbx` still has the connected skyline. This section supersedes all older import instructions below.

### Import and playtest

1. Stop Play, sync Rojo, and import `assets/city1_spaced.fbx` into Workspace as one complete Model. Preserve its mesh names and `CITY GAMEPLAY SPACED READY` marker. Keep only one copy of this version. If rescaling, scale the whole model uniformly. The map selector automatically prefers this version over earlier city exports.
2. Start a fresh server, queue, and vote **City**. On the server, select Workspace and confirm `CityGlassVersion = SpacedCity`.
3. Inspect the exterior from the streets and upper floors around the arena. Buildings should stand separately with varied gaps and setbacks. Farther buildings should fill most views through the nearer gaps; neighboring roofs must not touch. The backdrop remains decorative and lit.
4. Walk around the street trees and lamp bases in all four districts. The eight benches that intersected those props are removed in full, including legs and collision. Check those locations have no invisible blockers. The four clear benches remain.
5. Trigger extraction and repeatedly slide-jump while staying horizontally over the circular extraction floor. Progress should continue through the jump. Jump sideways outside the platform or go beneath it: extraction must stop. Check this with a normal multiplayer extraction timer; solo Studio extraction is intentionally much shorter.

### Changes and validation

The background now contains **140 detached buildings** across three staggered depth layers, with varied dimensions, orientation, height, and setbacks. A placement check includes roof overhangs and enforces separation: the generated minimum gap is **5.84 source studs**. Buildings cover **98.5% of horizontal viewing directions from the map center**, while real spaces remain between them. Exterior lights and ground are preserved.

The street-prop cleanup treats each tree/planter, lamp, car, shelter, and bench as a complete assembly. It checks assemblies against buildings and one another, preserving intentional connections within a prop. The remaining **60 assemblies have zero intersecting bounds**. This update removes eight overlapping benches; it also preserves the previously removed orange cars and building-clipping lamps.

`RoundConfig.ExfilJumpTolerance` increased from **8 to 18 studs**, extending the existing server-authoritative floor check. Extraction still requires the actual extraction floor to be the first surface directly beneath the player; adjacent areas, obstructions, and the space below the platform do not qualify.

All **2,345 gameplay checks pass**. The FBX passes **972 ground-floor coverage samples, 2,010 restored floor probes, 480 stair/headroom checks, and 348 window-opening checks**. An independent export audit found no coplanar overlap across **2,295 tested axis-aligned planes**. The detached skyline overview was rendered and visually reviewed. All **118 Luau source files compile**, and the Rojo place build succeeds. Live extraction feel and rendering still need the Studio checks above.

Asset size: approximately **2.8 MB**, **110 meshes**, **130,383 triangles**. The skyline remains consolidated into the existing background mesh groups.

### Files for this update

Created: `assets/city1_spaced.fbx`, `tools/city_prop_cleanup.py`, `tools/city-spaced-overview.png`.

Modified: `src/shared/RoundConfig.luau`; `src/server/ArenaService.luau`, `MapRegistry.luau`, `CityCollision.luau`, generated `CityDetailData.luau`; `tools/city_expansion.py`, `prepare_city_details.py`, `preview_city_cleanup.py`, `audit_city_surfaces.py`, `gameplay_cases.luau`, `city_cases.luau`; this guide. Regenerated validation reports/logs, test harness, and `tools/CacheOut-validation.rbxlx`.

## Previous refined-city update (superseded import instructions)

## Current update: refined city, independent bots, crane access, glass momentum

**Import `assets/city1_refined.fbx`.** This is the complete replacement city for the latest fixes. Earlier `city1_detailed.fbx`, `city1_repaired.fbx`, and `city1_urban.fbx` do not contain these geometry changes. The instructions in this section supersede all older import instructions below.

### Required Studio steps

1. Stop Play and connect/sync Rojo to this project.
2. Use Studio's 3D Importer to import `assets/city1_refined.fbx` into Workspace as **one complete Model**. Keep the imported mesh names, including `CITY GAMEPLAY REFINED READY`. Do not merge separate city versions inside the same imported model. The root model name is not significant. Keep only one copy of the refined import; older versions are automatically excluded from the active map selection.
3. If rescaling, scale the entire model uniformly, including its markers. Do not resize individual meshes or delete the tiny version/spawn markers; scripts make them invisible during play.
4. Start a fresh server, queue normally, and vote **City**. In the server Explorer, select Workspace and confirm its `CityGlassVersion` attribute is **`RefinedCity`**. `MatchMapSource` identifies the deployed import. No new vote option is needed.

The FBX supplies the revised visible geometry. Rojo supplies native collision, bot controls, exterior lights, and glass prediction. Both the import and script sync are needed. No manual placement of ladders, glass, lights, or bot buttons is required.

### Completed changes

- All 32 humanoid range bots have separate strafe phases, speeds, and travel distances. Upstairs travel is shorter to fit the lanes. The floor-one amber **BOT STRAFE** target toggles movement. The separate blue **RESET BOTS / STOP** target returns every bot home, stops movement, restores health, and clears bullet marks, including bots waiting to respawn. Reset never turns movement on.
- Invisible native Roblox trusses cover all four mast faces and their corners. Upper turntable/boom collision leaves headroom along the ascent paths, with walking support on the boom beyond the mast.
- Fast glass impacts are predicted before local physics, preserving incoming velocity. The server validates sprint-speed motion and the first obstacle before opening a pane for everyone. Walking still collides; rejected or unanswered predictions restore glass. Shards scatter, rotate, and fade without collision.
- Four streetlamps whose assemblies crossed building footprints are removed, including their collision. Sixteen raised sidewalk/block-pavement boxes are replaced with flat surfaces clipped away from interiors and the circular traffic lane.
- Inward-facing source surfaces are corrected. Ground floors have visible upward-facing surfaces, and the four new towers have complete ground-floor slabs beneath their stairs. Existing stairwell openings on upper floors remain usable.
- Exterior ground extends beneath the glass edge with a vertical separation from the arena foundation, closing the scenery gap without coplanar overlap. The background now has 94 buildings in two dense rings and 32 warm exterior lights. Background geometry has no gameplay collision; lights cast no shadows.

### Exact playtest

1. **Spawn and map:** Join before queueing and reset your character; both should place you in the lobby. Queue and vote City, then verify `CityGlassVersion = RefinedCity` on the server. Confirm old city versions are not active alongside it.
2. **Bots:** Enter range floor one and shoot the amber BOT STRAFE sphere. Watch multiple bots: they should reverse direction at different times. Check the eight upstairs bots too. Damage one and kill another, then shoot the blue RESET sphere. All 32 must stop at home with full health. Shoot RESET again; none should start moving. Toggle strafing again to confirm repeat use.
3. **Crane:** Approach the mast from all four sides and each corner. Climb from the bottom through the turntable to the top; check that your head does not hit an invisible horizontal support. Step from the truss tops onto both directions of the boom. Repeat after any whole-map rescale.
4. **Glass:** In a City round, walk into an intact pane: it should block you. Sprint, slide, and slide-jump through separate panes where the opening clears the solid sill. Momentum should continue without an initial stop, and shards should rotate and fade. Shoot another pane. With a second client, verify the same panes break for both players and that nearby walls do not break glass behind them. Repeat with simulated network latency; inspect for correction or a restored pane after rejection. Start another raid and verify glass resets.
5. **Floors and pavement:** Inspect all twelve ground floors from inside, including beneath the new towers' stairs, at low and high camera angles. No road should show through. Walk the circular road and inspect the former grey raised-strip locations, building thresholds, and former crate footprints. Check for flicker or new holes while moving the camera.
6. **Streetlights and exterior:** Walk around every building perimeter and check no streetlight pole/arm enters a building. View the glass boundary from street and upper floors on every side: the exterior ground should meet it, dense buildings should surround it, and the exterior lamps should illuminate the boulevard. Compare frame rate with the previous city on the target device.
7. **Regression:** Confirm indoor chests, extraction, stair rail collision, and the wrecking ball still work. Floor-three practice should still generate ten targets with 150 health; clearing them should restore the start spheres.

### Files created and modified for this update

Created: `assets/city1_refined.fbx`; `src/client/GlassController.luau`; `tools/inspect_city_normals.py`; `tools/city-refined-overview.png`; supporting inspection/test logs.

Modified gameplay files: `src/client/FirstPersonCamera.client.luau`; `src/shared/GlassConfig.luau`; `src/server/RangeTargets.luau`, `CityCrane.luau`, `BreakableGlass.luau`, `CityDetails.luau`, `CityDetailData.luau`, `CityCollision.luau`, `MapRegistry.luau`, `ArenaService.luau`.

Modified tooling/documentation: `tools/prepare_city_details.py`, `city_expansion.py`, `inspect_city_cleanup.py`, `audit_city_surfaces.py`, `preview_city_cleanup.py`, `test_gameplay.py`, `city_cases.luau`, `new_range_cases.luau`; this guide. Regenerated geometry validation reports, test logs/harness, and `tools/CacheOut-validation.rbxlx`.

### Validation and remaining manual work

All **2,340 gameplay checks pass**; all **118 Luau source files compile**; the Rojo place build succeeds. Geometry checks pass for **972 ground-floor samples**, **2,010 restored floor probes**, **480 stair tread/headroom positions**, and **348 window openings**. The independent FBX audit found **zero coplanar overlaps** across 2,363 tested axis-aligned surface planes. The exterior overview was rendered and reviewed.

The refined FBX is about **2.7 MB**, with **109 meshes and 116,227 triangles**. The only remaining work is importing it and performing the live Studio checks above: automated mocks and Blender checks do not establish Roblox multiplayer latency behavior, Humanoid climb transitions, or frame rate.

## Previous update notes (superseded import instructions)

## Current update: lobby spawning, surfaces, playable towers, exterior city

**The current asset is `assets/city1_urban.fbx`.** Stop Play, import it as one complete Model in Workspace, sync Rojo, then start a fresh server. Preserve its mesh names and `CITY GAMEPLAY URBAN READY` marker. The game prefers this version over the older detailed/repaired imports. During a City round, Workspace's `CityGlassVersion` must be `UrbanCity`; `MatchMapSource` identifies the deployed import. Resize the complete model uniformly if desired. These instructions supersede the earlier asset filenames below.

The lobby spawn fix requires only a Rojo sync and restart, independent of the FBX import. Lobby SpawnLocations and character placement now initialize before expensive city preparation. Other automatic SpawnLocations are disabled. Existing characters get moved into the lobby, new characters receive the lobby RespawnLocation, and players already in a raid or practice are left in place. Round deployment still controls when players enter the city.

The orange object in the supplied screenshot was a worksite barricade. Those barricades and their feet are removed, along with the grey floor cornices. The foundation now sits below the asphalt rather than nearly coinciding with it. A source-aware geometry pass subtracts duplicate coplanar faces while preserving their combined coverage. The four closed construction blocks have been replaced by six-floor buildings with entrances, 284 transparent breakable panes, 480 stair treads, railings, protected rail gaps, and native server collision. Main-room floors participate in indoor loot placement.

Beyond the glass are 48 decorative buildings in two rings. They use nine consolidated background meshes, opaque window detailing, no gameplay collision/query/touch events, and no shadows. The arena moves far enough from the lobby to accommodate the background. Map previews omit the scenery so the playable map remains readable.

### Current exact Studio checks

1. **Lobby spawn:** Stop Play, sync Rojo, and start a new server. Join before queueing; you must arrive on the lobby arrival floor. Reset your character and join a second client: both should also arrive in the lobby. Queue normally and confirm the round still deploys you to a city spawn. Returning from a round or death should restore lobby spawning.
2. **Import selection:** Import `city1_urban.fbx` as a complete model. Start four clients, queue, vote City, and confirm server Workspace `CityGlassVersion = UrbanCity`. Older exports must not remain active in Workspace during the match. If it reports an older version, check the marker and Rojo connection.
3. **Z-fighting and grey strips:** Slowly move and rotate the camera across the roads, each building floor, wall/floor junctions, and extraction landings. No grey cornice strips or flickering floor patches should remain. Check the locations shown in the supplied screenshots at both close and distant viewing angles. Confirm former prop locations still have visible floor surfaces.
4. **Orange barricades:** Check all four outer districts and construction-site locations. No orange worksite barricades or their separate feet should remain. Walk through those former positions to verify collision was removed as well.
5. **Functional towers:** Enter each of the four former construction buildings through its ground-floor doorway. Climb through all six floors using the switchback stairs. Check every landing, headroom, and both rail edges; sliding should not pass underneath railings. Walk through the main rooms, look through panes, shoot them, and sprint through them. Both clients must see the same broken panes.
6. **Exterior city:** Look through the arena glass from the street and upper floors on all sides. Background buildings should surround the arena without overlapping the lobby. They are scenery and should not add loot, objectives, or collision. The glass boundary remains the playable limit.
7. **Regression:** Check extraction, indoor chests, the crane, and floor-3 range targets. The range remains ten targets at 150 health, and the first-floor strafe switch still controls all 24 bottom-floor bots.

### Current created/modified files

Created: `assets/city1_urban.fbx`; `tools/city_surface_cleanup.py`, `tools/city_expansion.py`, `tools/audit_city_surfaces.py`; `tools/city-surface-audit.json`, audit log, and `tools/city-urban-overview.png`. The local ignored `tools/geometry_lib` folder contains the Shapely geometry-build dependency.

Modified: `src/server/ArenaService.luau`, `CityDetails.luau`, `CityDetailData.luau`, `CityCollision.luau`, `MapRegistry.luau`, `MapPreviewService.luau`; `src/shared/MapConfig.luau`; `tools/prepare_city_details.py`, `preview_city_cleanup.py`, `inspect_city_source.py`, `city_cases.luau`, `lobby2_cases.luau`; `.gitignore`; this guide; regenerated validation reports/logs and Rojo test place.

### Current validation

All 1,685 gameplay checks pass and all 117 Luau source files compile; Rojo builds successfully. FBX validation passes 2,042 existing floor probes, 480 new stair tread/headroom checks, all 64 shop-window openings, and 284 tower-window openings. An independent exported-mesh audit checked 2,424 axis-aligned surface planes and found no coplanar overlaps above its tolerance. The skyline overview was rendered and visually reviewed. Live Roblox rendering, climbing/sliding physics, and frame rate still need the Studio checks above.

The FBX is about 2.5 MB with 107 meshes and 100,217 triangles. Geometry build regeneration uses `python -m pip install --target tools/geometry_lib shapely` and Blender's Python runner for `tools/prepare_city_details.py`; the game itself has no Python dependency.

## Previous repair notes (superseded asset instructions)

## Latest floor repair and range changes

The prior source export had removed floor faces underneath props, and the previous cleanup did not restore them. The exporter now removes props by their original object identities and rebuilds 173 floor, pavement, landing, and circulation surfaces from intact source geometry. It preserves the stairwell openings. All four orange/yellow cars, their cabins/roofs/wheels, floating spawn fascia, orphaned yellow barrier caps, authored map text, and the original cache placeholder's dark bands/handle are removed. Matching collision is removed too.

Floor 3 now spawns **ten targets with 150 health each**, retaining their enlarged dimensions. Targets disappear only when killed; the start buttons return when the set is cleared. The cleanup timeout is now three minutes to allow time for the larger drill. Floor 1 has an amber **BOT STRAFE / OFF** shootable sphere near its center. Shoot it to turn all 24 bottom-floor bots' strafing on; shoot it again to stop them and restore their starting positions. Floor-2 bots are unaffected. The server handles the toggle, cooldown, motion, damage, and respawn.

### Playtest the latest changes

1. Import `assets/city1_repaired.fbx`, sync Rojo, start four clients, queue, and vote City. Confirm the server Workspace attribute is `RepairedSurface`.
2. Visit every ground floor and upper floor. Inspect former crate/desk positions from above and at a low viewing angle: floor surfaces must be visible and solid. Also inspect the roads where orange cars stood, spawn areas, and extraction landings. Ascend each building staircase to verify the floor repair has preserved stairwell openings.
3. Confirm orange cars and their wheels/cabins are gone, along with spawn fascia, floating yellow caps, building/construction/street text, and the dark bands around the central cache item. Walk through removed prop positions to check for stale collision. Shoot a shop pane to verify the repaired floor did not close its glass opening.
4. On range floor 3, shoot a start sphere. Count ten enlarged targets and check their health starts at 150. A single pistol hit must leave a target alive. Kill all ten; only then should the start buttons return. Restart and verify another client cannot take ownership of your target set.
5. On floor 1, shoot **BOT STRAFE / OFF**. Check all 24 bots move side to side, including their hitboxes and health anchors. Kill one and confirm it resumes strafing after respawning. Shoot the switch again: all bots should return to their original positions and stop. Test a shotgun shot against the switch to ensure its pellets cause only one toggle. Check that the eight floor-2 bots remain stationary.

### Latest files

Created: `assets/city1_repaired.fbx`; `tools/inspect_city_cleanup.py`, `tools/inspect_city_source.py`, `tools/preview_city_cleanup.py`; inspection JSON/logs and `tools/city-repaired-cutaway.png`.

Modified: `tools/prepare_city_details.py`; `src/server/CityDetailData.luau`, `CityCollision.luau`, `MapRegistry.luau`, `RangeTargets.luau`; `src/shared/ShootingRangeConfig.luau`; `tools/city_cases.luau`, `tools/new_range_cases.luau`; this guide; generated validation JSON/logs, gameplay harness, and Rojo validation place. `city1_detailed.fbx` is retained as the earlier export.

The repaired export has 97 meshes, 62,116 triangles, and a size of about 1.3 MB. Geometry validation passes 2,042 floor-surface probes, including 720 former-prop footprint checks, plus all 64 ground-floor glass openings. The Blender cutaway was visually reviewed. Roblox rendering and Humanoid physics still need the Studio checks above.

## Implemented behavior

- All 64 ground-floor shop windows now have actual openings behind the glass, joining the 80 upper windows. Glass has a visible blue tint, modest reflectance, and two small frosted markings. Every pane breaks from shots or sprint/slide-jump impacts and restores for the next raid.
- Two invisible native Roblox truss runs meet the existing crane mast faces. The turntable supports leave climbing routes open, and the top boom has continuous walking collision. The wrecking ball has spherical collision; the visual cable has none.
- The detailed FBX removes miscellaneous crate/desk/cover cubes, spawn labels and sector signs, extraction cover cubes, deck markings, and dark extraction glass curbs/caps/uprights. Remaining architecture retains its original vertex colors. Spawn marker pads stay usable for deployment but are invisible. Removed props have no leftover invisible collision.
- Invisible panels fill beneath the handrails beside building, extraction, and range stairs. They follow the authored rail slope and uniform map scale.
- Countdown keeps movement and combat locked while allowing mouse look, T perspective changes, E inventory and drag sorting, and inspection. The starting gun occupies slot 1; selected melee follows it. The default pistol is excluded from both chest pools. Chests still drop exactly one item.
- The inventory is horizontally centered; hover stats remain outside its right edge. Both panels scale to fit the viewport.
- Range start spheres float beyond the inner railing. Shooting one hides every start button and launches ten 150-health targets at four times the old dimensions. Clearing the set restores the buttons. Leaving practice, death, disconnect, or expiry also clears the session so the range cannot remain locked.
- Each gun has its own configured recoil steps. The practice board uses the equipped gun's actual pattern and ADS multiplier. Recoil returns to the original aim after fire stops, independently of mouse adjustments; a paused burst or equipment change resets the pattern index.
- Left-clicking an empty gun requests a reload, with a server fallback and request throttling. Existing sniper follow-up shots remain supported. V inspects the held item or unarmed fist, mirrors the left-hand setting, and yields immediately to firing, aiming, or reloading.

## Exact Studio playtest

1. Import the repaired city, stop Play and sync Rojo. Start a local server with four players, queue them, and vote City. On the server, select Workspace and confirm `CityGlassVersion = RepairedSurface`. Check `MatchMapSource` to confirm the repaired import deployed. The marker is used for selection, so renaming the root model is optional.
2. During the five-second countdown, move the mouse and press T. Open E and drag the pistol from slot 1 to slot 4, then back. Confirm movement, shooting, dropping, and chest opening remain locked until the countdown ends.
3. Walk through each building's ground floor. Look at glass from indoors and outdoors: the tint and frosted marks should distinguish it from an empty opening. Walk against a pane, then sprint into another and shoot another. Walking should stop at intact glass; sprinting and shooting should shatter it. Verify a second client sees the same changes. Try a fast slide jump through a pane.
4. Inspect every spawn and the extraction platform. Pads, spawn text, miscellaneous cubes, and the dark framing around the extraction item should be absent. Walk through the removed cube locations to check for stale collision. The circular extraction surface must still work.
5. Ascend each extraction staircase and several building/range stairs. Walk and slide diagonally into both sides at the bottom, middle, and top. You should neither pass beneath the rail nor get trapped under it; the normal stair route and landings must remain open.
6. Climb the crane against each of the two mast faces. There should be no separate visible yellow ladder. Test climbing, stopping, reversing, and jumping off. Climb past the turntable and step onto the top boom, then walk along its width and length. Land on the wrecking ball and confirm it supports you; jump through the hanging cable and confirm it does not block you.
7. Open normal and high-tier chests: each produces one item and none produces the default Glock 17. Check that a fresh default loadout starts with the pistol selected in slot 1.
8. Enter the range and go to the flying-target floor. Check that the start spheres float just beyond the inner rail. Shoot one: all four buttons and labels should disappear. Kill the ten enlarged targets; the buttons should return only after the last target. Start another set, leave practice, and confirm another player can start a new set.
9. Take each gun to the recoil board. Check that its guide changes with the held gun and ADS state. Fire a burst without moving the mouse, release, and confirm aim returns to where it began. Repeat while making a mouse adjustment during recovery: your adjustment should remain. Pause between bursts and verify each begins with the first recoil step.
10. Turn off range infinite-magazine mode with B if enabled. Empty the gun and left-click again: one reload should start without pressing R. Verify clicking during reload does not restart it. Test the sniper's successful-hit follow-up shot as well.
11. Press V with a gun, melee weapon, utility item, and empty selected slot. Check the inspection returns smoothly, then interrupt it with fire, ADS, reload, or a weapon change. Repeat with the left-hand setting. Open E at multiple window sizes and verify the inventory is centered and hovering reveals stats outside its right edge.
12. Start a second City round. Confirm the detailed map is still selected, windows restore, and no duplicate rail/crane helpers appear. Check Output for runtime errors.

## Files created for this request

- `assets/city1_detailed.fbx`
- `src/server/CityDetailData.luau`, `src/server/CityDetails.luau`
- `src/shared/WeaponRecoilConfig.luau`
- `src/client/ItemInspect.luau`
- `tools/prepare_city_details.py`, `tools/city-detail-validation.json`, `tools/city-detail-build.log`
- `tools/weapon_handling_cases.luau`
- `CITY_RANGE_WEAPON_PLAYTEST.md`

## Files modified for this request

- Shared: `ChestConfig.luau`, `GlassConfig.luau`, `ItemConfig.luau`, `RecoilProfile.luau`, `ShootingRangeConfig.luau` under `src/shared`.
- Server: `BreakableGlass.luau`, `CityCollision.luau`, `CityCrane.luau`, `InventoryService.server.luau`, `InventoryStore.luau`, `MapRegistry.luau`, `RailCollision.luau`, `RangeTargets.luau`, `WeaponService.server.luau` under `src/server`.
- Client: `CameraController.luau`, `InputController.luau`, `InventoryController.luau`, `RangePracticeController.luau`, `WeaponController.luau` under `src/client`.
- Tests: `tools/test_gameplay.py`, `tools/city_cases.luau`, `tools/feedback_cases.luau`, `tools/gameplay_cases.luau`, `tools/new_range_cases.luau`, `tools/overhaul_cases.luau`, `tools/progression_cases.luau`, `tools/range_cases.luau`, `tools/tuning_cases.luau`, `tools/ui_cases.luau`.
- Previous guide: `CITY_MAP_FIX_PLAYTEST.md` now links here. Generated gameplay test/log and `tools/CacheOut-validation.rbxlx` were refreshed.

## Validation and limits

All 1,393 gameplay checks pass, all 117 Luau source files compile, and Rojo builds `tools/CacheOut-validation.rbxlx`. The gameplay harness covers server rules, client handling, city version priority, collision setup, glass restoration, range sessions, recoil paths, inventory layout, 150-health targets, and the bot-strafing toggle. It uses mocked Roblox services; live rendering and Humanoid physics require the Studio playtest above.

The repaired FBX is approximately 1.3 MB. Export validation preserves all 16 spawn anchors and the building color attributes, checks 2,042 restored floor locations, and confirms clear openings behind all 64 ground-floor windows. Native helpers are anchored, reuse their generated folders, and avoid touch events and shadows where unnecessary. Live frame rate has not been measured.
