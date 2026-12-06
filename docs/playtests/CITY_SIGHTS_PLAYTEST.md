# Optimized city and sight cleanup

The **City** vote now prefers the optimized `city1.fbx` import with `SPAWN P1 PAD1` through `SPAWN P4 PAD1`, `BASE CITY 01 | circular foundation`, and `OBJECTIVE ITEM`. It keeps the existing `City1` ballot ID, so the existing voting UI, map preview and match deployment use the new city together. If both versions are in Workspace, the older city moves into ServerStorage during Play and is excluded from selection. If only the older supported city exists, it remains available.

The server installs the optimized export's native collision at startup, or reuses `_City1Collision` if the import was already configured. The 107 visual meshes retain their authored palette and do not provide the collision for hollow buildings. All 1,940 native colliders remain local to the city model as it moves between storage and play. Loot placement uses walkable collision surfaces; walls and the sealed ceiling are excluded. Extraction uses one of four elevated native landings.

M4A1, FAMAS, MP5 and Uzi sights now use thin rectangular reflex housings with a clear center and a small red dot at full ADS. There is no opaque lens disc, front iron in the window, or peripheral blur. The AK uses a lower tangent rear sight and a slimmer protected post. The shotgun has a lower ventilated rib, smaller front bead, and a small middle alignment bead. Pistol, Desert Eagle and sniper sights are preserved.

Bot health remains aim-sensitive, but its billboard is anchored at a fixed point above the bot rather than repositioned from projected screen bounds. It follows moving bots without sliding when the camera moves. Guns on the ground and range stands have a low-intensity rarity-colored base and light. Inventory/hotbar rarity backgrounds are muted grey, blue-grey and burgundy; selection uses a gentle highlight and a thin border rather than a bright white card.

## Studio setup

1. **Stop Play**, sync Rojo, and keep the new city import in Workspace as one complete Model. If it has nested folders, retain the imported top-level `city1` name or the `City1Optimized` attribute from its existing setup.
2. Start a fresh Play session. No reimport or Command Bar setup is required for a complete optimized import. Runtime setup does not edit the saved source model.
3. In the server Explorer, check `Workspace.AvailableMapTypes` includes `City1`. The prepared city is parked in `ServerStorage.CacheOutMapSources.City1` until selected. If both versions were imported, the old city is parked separately in ServerStorage during Play.

## Exact playtest

1. Start a **four-player Studio server test**. Join the normal raid queue with all four players. Choose **City** on each ballot. Confirm the City card has the new city's preview and the match deploys into the new city.
2. While the match runs, check the Workspace attribute `MatchMapOptimized` is `true`, and `CacheOutWorld.ArenaReference.Value` points to the active City model. Each player should begin on a different city spawn.
3. Enter buildings and walk up both flights of their stairs, through doors and onto upper floors. Shoot through an open doorway, then shoot a wall: the opening should stay open, and the wall should block shots. Verify loot lies on floors rather than on wall tops or the sealed arena ceiling.
4. Collect the central objective, climb an extraction staircase and extract on the marked elevated landing. Standing under it must not extract. Vote for City again on a later round and confirm the collision folder still contains 1,940 parts, with no additional duplicate folder.
5. Return to the shooting range. Pick up M4A1, FAMAS, MP5 and Uzi with **F** and hold **right mouse**. Verify a small center dot, thin housing and a clear view of the bot. Release aim: the dot should disappear. Check the AK's lower notch and shotgun bead, then verify the pistols and sniper still look as before. Repeat with **Settings [M] → Left-handed view**.
6. Aim near a stationary bot. Its health should stay anchored above its head as you strafe and look up/down while keeping it targeted. Repeat on a moving bot. Look away, open **inventory [E]**, hide it behind cover, or kill it: its health should disappear. No bot name text should appear.
7. Drop a common, standard and rare gun with **G**. Verify each has a small colored base and faint local light, with no permanent floating name. Aim directly at it to show its pickup prompt, then press **F**: the base and light should disappear with the pickup. Check the range stands also have colored bases.
8. Open **inventory [E]**. Check grey, blue-grey and muted burgundy rarity cards. Change slots and confirm the selected card remains readable without turning bright white. Close the inventory and verify the hotbar uses the same subdued colors. Hover stats must still appear outside the inventory's right edge.

Default keybinds are listed above; use your remapped keys if changed.

## Files created

- `src/server/CityCollision.luau`
- `src/server/CityCollisionData.luau` — native collision from the optimized export's existing manifest.
- `tools/inspect_optimized_city.py`
- `tools/optimized-city-inspection.json` — actual FBX marker/bounds fixture.
- `tools/city_cases.luau`
- `CITY_SIGHTS_PLAYTEST.md`
- Generated sight review images and `sights.json` in `tools/weapon-preview/`, plus validation logs under `tools/`.

## Files modified

- Shared: `MapConfig.luau`, `WeaponSightConfig.luau`, `FirearmGeometry.luau`, `WeaponVisualConfig.luau`, `WeaponModels.luau`, `ItemConfig.luau`.
- Server: `MapRegistry.luau`, `ArenaService.luau`, `CityAppearance.luau`, `MapPreviewService.luau`, `PracticalLighting.luau`, `GroundItemService.luau`, `ShootingRangeDisplay.luau`.
- Client: `ScopeController.luau`, `CombatFeedback.luau`, `UITheme.luau`, `InventoryController.luau`.
- Validation: `tools/test_gameplay.py`, `tools/sight_cases.luau`, `tools/tuning_cases.luau`, `tools/ui_cases.luau`, `tools/preview_firearms.py`.

## Validation

Passed: 898 regression checks, then 25 targeted city checks and 128 targeted sight/presentation checks against the final changes. All 107 Luau source files compile, and the Rojo validation place builds successfully.

The city-specific harness uses the actual optimized FBX's 107 mesh names and bounds and the export's full native collision manifest. It checks discovery, replacement preference, transformed/scaled anchors, collision reuse, walkable surfaces, voting, deployment and elevated extraction. Gameplay tests also cover reflex overlay transitions, sight alignment, fixed bot-health anchors, pickup lighting and inventory colors.

The six revised sight geometries were rendered at their configured ADS positions for visual review. These renders show the physical housing; the reflex dot is drawn by the in-game UI. No live Roblox Studio playtest or join-time measurement was available here; the steps above cover those remaining checks.
