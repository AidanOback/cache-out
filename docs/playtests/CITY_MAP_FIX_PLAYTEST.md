# City selection, extraction railings, and crane climbing

Superseded by [the detailed-city, range, and weapon playtest](CITY_RANGE_WEAPON_PLAYTEST.md). The current import is `city1_detailed.fbx`, the selected version is `DetailedGlass`, and the crane's native climbing helpers are now invisible.

The old optimized city and the prepared glass city previously had equal selection priority. Keeping both imported could therefore deploy the opaque version. The prepared version now wins by its `CITY GAMEPLAY GLASS READY` marker, including Roblox numeric name suffixes. Older versions move to ServerStorage when the arena initializes. Discovery keeps separate imports separate even under a shared `city1` container, and recognizes a renamed complete city Model.

During a match, Workspace's `CityGlassVersion` attribute reports `GlassReady` or `Original`; `MatchMapSource` reports the imported model name. These report which import actually deployed, rather than assuming that the newest-looking model name was selected. Studio was not connected, so the actual import in your running place could not be inspected directly.

All eight authored extraction stair rails now receive exact oriented collision boxes, in addition to the 112 building handrails. Previously they were excluded because their names contain `Extraction stair rail` rather than `handrail`. Previously generated city rail folders are upgraded automatically.

The crane gets a visible metal truss ladder on the outer side of its mast, collision on its upper turntable, and collision along the four boom chords. Truss positioning and length follow uniform city scaling. The custom input controller now releases its airborne momentum constraint while climbing and passes movement and jump input to the native Humanoid.

## Studio steps and exact playtest

1. Stop Play, sync Rojo, and restart Play. If you already imported `assets/city1_gameplay.fbx`, **no additional FBX import or manual collision setup is needed**. Keep its `CITY GAMEPLAY GLASS READY` marker inside the complete import.
2. Queue four test clients, vote City, and enter the raid. On the **server**, select Workspace in Explorer and inspect its attributes. `CityGlassVersion` must read `GlassReady`; `MatchMapSource` identifies the selected import. Older city copies should be in ServerStorage, outside the active map.
3. If it reads `Original`, the running place has not discovered the prepared asset. Check for `CITY GAMEPLAY GLASS READY` inside the imported city and check Output for the prepared-import warning. The intended existing file is `assets/city1_gameplay.fbx`; `city1.fbx` is the older opaque export. If the prepared model is already present, ensure its original spawn, floor, objective and extraction mesh names remain intact and that the updated scripts are synced.
4. With `GlassReady` active, inspect several building windows from both sides. They should be transparent. Shoot one and confirm its pane disappears and becomes passable for both clients. This verifies both the selected visual asset and the generated glass collision.
5. Walk up each of the four extraction staircases and press sideways against both railings. All eight rails must block movement. Check the top and bottom ends of each flight and confirm the stairs and landing openings remain clear.
6. Find the crane's visible yellow metal truss beside the mast. Walk into it while holding Forward to climb. Test reverse input, stopping, and Jump to dismount. Confirm that climbing continues when the character leaves the ground and that normal air movement resumes after jumping off.
7. Climb to the upper turntable and step onto it. Check that the turntable and boom chords support the character. Repeat after uniformly resizing and rotating the whole city in edit mode.
8. Start a second City raid. Verify `GlassReady` remains selected and no duplicate ladders or rail colliders appear. Check Output for runtime errors.

## Files created

- `src/server/CityCrane.luau`
- `tools/inspect_city_crane.py`
- `CITY_MAP_FIX_PLAYTEST.md`

## Files modified

- `src/server/MapRegistry.luau`
- `src/server/CityCollision.luau`
- `src/server/ArenaService.luau`
- `src/server/RailCollision.luau`
- `src/server/RailCollisionData.luau`
- `src/client/InputController.luau`
- `tools/build_rail_collision.py`
- `tools/test_gameplay.py`
- `tools/city_cases.luau`
- `tools/gameplay_cases.luau`
- Regenerated validation logs and `tools/CacheOut-validation.rbxlx`.

## Validation

Passed 1,037 regression checks and 144 targeted city checks. All 113 Luau source files compile; Rojo builds the validation place. Tests cover competing city versions, shared containers, suffixed version markers, extraction railing collision, valid scaled truss dimensions, crane setup reuse, native climbing input, jumping off, and restoring normal airborne movement.

Trusses follow Roblox's documented 2x2 cross-section and even-length constraints; see the [Roblox TrussPart reference](https://create.roblox.com/docs/reference/engine/classes/TrussPart). Live rendering and physics still require the Studio checks above.
