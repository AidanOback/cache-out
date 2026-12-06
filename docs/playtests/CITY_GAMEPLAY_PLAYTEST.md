# City gameplay update

The full elevated extraction ring is valid, including all 64 walkway segments and four stair landings. Its inner and outer edges are outlined; the opening and ground underneath remain outside extraction. Geometry follows the imported city's position, rotation, and uniform scale.

City chests target **24 indoor sites and 6 outdoor sites**. Placement checks individual floors, clearance, spawn distance, and separation from other loot. If one area runs out of clear sites, the other can fill the remaining slots. Every chest drops **one item**. Medkits can drop from normal chests. All 16 city spawn markers remain available to deployment but are invisible and noncolliding.

The range receives native collision along the actual curved stair and balcony rails, preserving entrances and landings. Both supported range exports are covered. The city receives 112 stair handrail colliders.

M4A1, FAMAS, MP5 and Uzi use wide, open iron notches with a narrow front post, no upper frame, and no circular aperture or projected reticle. ADS magnification is 1.22x / 1.18x for those ARs and 1.06x / 1.03x for those SMGs, relative to the chosen camera FOV. AK, shotgun, pistols and sniper keep their existing sight geometry.

The 80 building windows use transparent native glass. Validated gunshots break the first pane they hit; that shot stops there. Movement breaks glass at sprint speed (28 studs/second) or faster, including retained slide-jump momentum. A server body sweep checks movement and intervening walls; no client break request is accepted. Shards are temporary, noncolliding visual effects. Windows restore at the next city raid.

## Required Studio setup

The old optimized FBX baked opaque window triangles into the floor meshes. Code cannot remove those triangles from its uploaded MeshParts. **One replacement import is required for the glass visuals.**

1. Stop Play and sync the project with Rojo.
2. Move the existing city model from Workspace into ServerStorage as a backup. Do not leave two optimized city imports in Workspace.
3. Use Studio's 3D Importer to import `assets/city1_gameplay.fbx`. Keep the hierarchy, object names and vertex colors. Put the complete imported model in Workspace and name its root `city1`.
4. Use the Model Scale tool on the **whole city model** to set your preferred larger size. Keep scale uniform; include every spawn marker. Position and yaw rotation can be changed normally. Do not remove or independently move the `SPAWN P...` markers: code hides them during Play and uses them to align collision and deployment.
5. Do not copy the old `_City1Collision` or `RailCollision` folders onto the replacement import. They are generated in Play at the correct scale. The range needs no re-import.
6. The new FBX includes `CITY GAMEPLAY GLASS READY`, a tiny hidden marker. Preserve it. Native window panes appear during Play; the edited FBX itself has open window spaces.

The replacement is about 1.2 MB and retains the optimized building meshes and palette. It removes 838 remaining baked glass triangles and adds one tiny marker mesh. The original source FBX is unchanged.

## Exact playtests

1. Start a Studio server with four clients. Queue all four, vote **City**, and enter the raid. Confirm the replacement city loads, spawn areas remain usable, and no spawn pads are visible. Repeat after uniformly enlarging the model in edit mode.
2. Search building interiors across several floors and check outdoor spaces. In the server Explorer, `Workspace.LootChests` should contain 30 chests, typically 24 indoors and 6 outdoors. Check that chest sites clear stairs, walls, and other loot. Open normal and premium chests and verify that each creates one pickup on the same floor. Have two players attempt the same chest and verify that only one pickup appears.
3. Reveal extraction through the normal objective flow. Traverse the entire elevated circular walkway and all four landings. Each position should advance extraction. The center opening, ground underneath, stairs below the top, and rooftops must not. Check the red outline follows both circular edges after resizing.
4. In the range, press against the stair rails on both staircases, all levels, the upper landing and balcony rails. Repeat on city building stairs. Rails should block the player while stair treads and landing entrances remain traversable.
5. Equip M4A1, FAMAS, MP5 and Uzi in turn and hold ADS. Confirm a broad open notch, visible front tip, no circle or upper optic frame, and no dot overlay. SMG zoom should be barely noticeable; AR zoom should be moderate. Repeat in left-hand mode and at low/high FOV settings. Verify the AK, shotgun, pistol and sniper sights still behave as before.
6. At a building window, walk into it at normal speed: it must remain solid. Shoot it: that pane should shatter and become passable for all clients. Shoot through the opening afterward to confirm it no longer blocks bullets. Walk through the broken opening.
7. Approach an intact pane with enough clearance to reach sprint speed. Sprint/jump into the glass, then repeat using a slide jump while carrying momentum. Both should shatter it; a slow crouch or ordinary walking approach must not. Test from both sides and check neighboring walls still block movement.
8. Complete/end the raid, vote City again, and verify glass and chests reset. Check Studio Output for errors. There should be no warning about requiring the prepared glass import.

## Files created

- `src/shared/GlassConfig.luau`
- `src/server/BreakableGlass.luau`
- `src/server/CityLoot.luau`
- `src/server/RailCollision.luau`
- `src/server/RailCollisionData.luau`
- `assets/city1_gameplay.fbx`
- `tools/prepare_city_gameplay.py`
- `tools/build_rail_collision.py`
- `tools/city-gameplay-validation.json`
- `CITY_GAMEPLAY_PLAYTEST.md`

## Files modified

- Server: `ArenaService.luau`, `CityCollision.luau`, `ChestService.luau`, `ExtractionBorder.luau`, `RangeCollision.luau`, `WeaponService.server.luau`.
- Shared: `ChestConfig.luau`, `WeaponSightConfig.luau`, `FirearmGeometry.luau`.
- Client: `CameraController.luau`, `WeaponController.luau`.
- Validation: `tools/test_gameplay.py`, `tools/gameplay_cases.luau`, `tools/city_cases.luau`, `tools/sight_cases.luau`, `tools/tuning_cases.luau`, `tools/preview_firearms.py`.
- Regenerated review artifacts: sight geometry/renders under `tools/weapon-preview/`, validation logs and `tools/CacheOut-validation.rbxlx`.

## Verification

Passed **1,004 regression checks**, **143 targeted sight checks**, and **117 targeted city checks** after the final movement fix. All **112 Luau source files** compile, and the final Rojo validation build succeeds. The asset round-trip preserves all 16 spawn transforms and all 36 building-floor vertex palettes.

Actual-module tests cover full-ring extraction membership, 80 transparent panes, hidden spawn pads, stair rail coverage, walking/sprinting/slide-jump speed thresholds, duplicate breaks, pane reset, and 16 indoor plus 4 outdoor placements using ray intersections against the city collision geometry. Sight tests cover both hands, front/rear alignment, and overlay visibility. All source files compile and Rojo builds the validation place.

The physical sight models were rendered for review. Live Roblox physics, replication, asset import, and the final appearance still require the Studio tests above; Studio was not connected for this run.
