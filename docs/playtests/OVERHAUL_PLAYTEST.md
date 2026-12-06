# Colorful UI refresh

The latest UI pass replaces neutral menu surfaces with blue, purple, mint, gold and pink. Menus use larger icons and item previews, short captions and colorful cards. Menu backdrops now reach the top of the screen, with the panels scaled to leave room for Roblox controls.

The in-game inventory uses five colored slots, larger item models, plus icons on empty slots, an icon-based ammunition/cache display and four compact stat tiles. Hover an item or select it to inspect it. Details opens the full existing stats; reopening inventory defaults to the icon view. Prices, item names, save errors and transaction outcomes remain visible.

## Studio steps for this refresh

Stop Play, sync Rojo into the existing place, then start a fresh test. No manual asset uploads or GUI construction are needed. Live Studio rendering has not been inspected here.

1. Open Events, Gear, Weapons, Market, Customize and View stats from the lobby. Confirm colored backgrounds, large icons, readable names and no grey/white-only panels. Check the backdrop covers the strip at the top of the game view. Events and Customize still retain their existing coming-soon behavior.
2. In Gear, switch Collection/Notebook, search a known name, search a nonexistent name, and clear search. Check cards, rarity/odds labels, saved status and the red close button.
3. In Weapons, check long names do not overlap the level label or action button. Claim/equip an available weapon. In Market, check prices and Buy/Sell/Cancel actions remain clear.
4. Open M > Sky. Check the larger sky cards and selected checkmark. Choose each preset, toggle Real-time sky on/off, and confirm the option label updates. Test Camera sliders, Controls rebinding, and the red close button.
5. Enter the range and press E. Pick up several weapons. Hover or select a slot: the four stat tiles should update. Click Details, then Icons. Close/reopen inventory: it should start with icons again. Confirm model previews and names fit, an empty slot shows a plus, ammo remains readable, and dragging to slot 5 still equips with key 5.
6. In a raid, check the ammo panel, golden-cache card, timer, minimap, reload/status display and result screen. Check that the colored HUD remains readable against both bright and dark scenery. Finish or lose a raid and press Continue.
7. Repeat at 800x600, 1280x720 and 1920x1080. Check top-edge backdrop coverage, scrolling and close controls. Expand the player list and confirm Settings remains accessible. Watch Output for errors.

## Files changed in this UI refresh

No source files were created.

- Client: src/client/UITheme.luau, UIIcons.luau, LobbyController.luau, InventoryController.luau, SettingsMenu.luau, ResultToast.luau, RoundController.luau, WeaponController.luau, RebirthTestPanel.luau.
- Shared: src/shared/ItemStats.luau (compact display stats sourced from existing configuration).
- Validation: tools/ui_cases.luau (updated time-sync label).
- Documentation: OVERHAUL_PLAYTEST.md.
- Regenerated local validation artifacts: tools/gameplay-test.generated.luau, tools/gameplay-validation.log, tools/CacheOut-validation.rbxlx.

Validation: 94 Luau source files compile; the gameplay harness passes 701 checks with mocked Roblox services; Rojo builds successfully. Use the Studio steps above to check actual rendering.

---

# Camera, lobby UI and local lighting overhaul

This guide supersedes older camera, menu, category-limit and lighting descriptions in PLAYTEST.md.

## Current behavior

- The colorful lobby dock sits 12 pixels above the bottom edge. Its backing is 65% transparent; the buttons are also partly transparent. Play sits above the other six actions. Number keys no longer open lobby pages.
- Events and Customize use feature cards; Weapons uses three-column model previews and claim/equip buttons; Market separates item information, seller details and transaction controls; Stats uses large metric tiles. Gear has light collection cards, a searchable collection/notebook, readable labels and an empty-search state. Events and Customize retain their existing unavailable/coming-soon status.
- Third person is now 12 studs out with a fixed 70-degree field of view. Lobby framing matches the in-game rear third-person view. The lobby pointer is free; hold right mouse to orbit. Scroll cannot change distance. Collision can bring the camera closer near walls.
- Gameplay initially uses first person. T cycles first person, rear third person and front third person in raids and the range. ADS temporarily returns to first person, then restores the selection. T does nothing in the lobby. Roblox's built-in shift-lock remains disabled.
- The lobby crosshair is hidden, including after releasing right mouse. The range and raids retain their crosshair; ADS and menus hide it normally.
- Settings sits in the very top-right device-safe strip, above the normal player-list area. M still opens Settings; E still opens inventory. Only the lobby dock's number shortcuts were removed.
- Sky presets set actual visual clock time and sunlight. Practical lights in both lobby variants, the range and both maps brighten as daylight decreases. Sheltered rooms retain daytime fill lighting. Exposed lamps dim or switch off when there is enough sun.
- Both maps receive up to 24 supplemental path lamps, placed on actual floor surfaces and skipped where obstructed. Their lights start disabled on the server and carry a DarkSkyOnly attribute; only the client enables them for darker skies. Muzzle flashes and item effects are excluded.
- Settings > Sky > Real-time sky uses the device's local time and refreshes every 30 seconds. It chooses clear, golden-hour or night colors. Picking a preset exits sync; turning sync off restores the prior preset. This matches the local clock, not location, season or weather. Settings remain session-local, like the existing camera/sky options.
- The unrestricted five-slot inventory remains intact: any equipment category can occupy any slot, empty destinations preserve their slot number, and a full bag replaces the selected item. Extraction caches retain their separate reward display. Inventory, transactions and rewards remain server-authoritative.

## Required Studio action

Stop the current test, connect/sync Rojo, accept the changes, and start a fresh test. Keep the existing imported lobby, range, forest and castle models. No manual light placement, asset uploads, UI construction or camera-property edits are needed. The standalone Rojo build does not include Studio-owned map imports.

The running Studio scene has not been visually inspected here. The checks below cover actual rendering, player-list placement and multi-client lighting isolation.

## Exact playtest

1. **Lobby view:** Start Play. Confirm the avatar is visible, the dock is low and translucent, Play is above its six neighbors, and there is no crosshair. Move the mouse, then hold/release right mouse: only the held gesture should orbit. Scroll both ways, press T and Shift, and change M > Camera > FOV: lobby zoom must remain fixed. Walk toward a wall to check camera collision.
2. **Lobby pages:** Click Events, Gear, Weapons, Market and Customize, then View stats. In Gear, switch Collection/Notebook, type a known item name, type a nonexistent name and clear the search. Results should update without removing saved items; the search and close icon must remain visible. Check weapon previews and claim/equip behavior. Try 1-7 in the lobby: they must not open these pages. Click Play and Leave queue; the queue banner should sit above the dock.
3. **Window sizes:** Repeat at 800x600, 1280x720 and 1920x1080. Check cards, long labels, scrolling, close buttons and search. Expand Roblox's player list with Tab; Settings should stay accessible in the strip above it. Open Settings using both its button and M.
4. **Range camera/crosshair:** Enter the range. Initially, confirm first person and a visible crosshair. Press T for rear third person: framing and distance should match the lobby. Press T for front third person, then again for first person. From third person, hold/release ADS: first person should be temporary. Open E or M, close it, and check pointer locking resumes. Return to the lobby: the avatar/free pointer return and the crosshair disappears. Repeat using Back to lobby and a character reset.
5. **Equipment regression:** Take at least three guns and multiple melee weapons in the range. Open E, drag an item into empty slot 5, close E and press 5: that exact item must equip. Drop it with G: only slot 5 should empty. Fill all slots and pick up a different category: it should replace the selected slot. Wheel selection should skip gaps. Fire, reload and ADS after swapping. In a raid, check displaced guns retain ammunition and utility use still works.
6. **Lighting tour:** Inspect arrival, lobby hub, queue/side rooms, range walkway, displays and both ends of the range. Choose Clear, Golden, Overcast, Starlight and Nebula in M > Sky. Wait two seconds after each switch. Sun direction/time should change, enclosed rooms should remain readable, and lamps should brighten under darker skies and dim with daylight. Compare graphics quality 1 and 10 for dark gaps and washed-out hotspots.
7. **Time sync:** Choose Nebula, then enable local-time sync. In the client Explorer, Lighting.ClockTime should approximately equal your device's local hour + minute/60 and advance within 30 seconds. Disable sync: Nebula returns. Enable again, then choose Clear: sync should show Off. If testing late in the evening, check that sync produces night lighting.
8. **Both maps and local isolation:** Start four clients using Studio's Server & Clients test. Before queueing, restrict the test session to one map using this server Command Bar code. Use Forest2, then restart and use CastleExpanded:

   ```luau
   local arena = require(game.ServerScriptService.Server.ArenaService)
   local wanted = "Forest2"
   local records = {}
   for _, record in arena.Maps do
       if record.Definition.Id == wanted then table.insert(records, record) end
   end
   assert(#records > 0, "Requested map import was not discovered")
   arena.Maps = records
   ```

   Click Play on all clients. On A choose Clear; on B choose Starlight or Nebula. In each client's Explorer inspect lights under the map's ArenaLighting folder with DarkSkyOnly = true: after two seconds A's should be disabled and B's enabled. The server's copies must remain disabled. Swap the sky choices and verify the behavior reverses without affecting others. Inspect spawns, paths, forest outposts/treehouses, castle galleries/stairs and extraction areas. Fixtures must not block movement or shots. Repeat a raid to check light groups do not accumulate. Restarting restores normal map selection.
9. **Return and rewards:** Finish or lose a raid, dismiss results and verify lobby controls. Capture/extract a cache, then check Gear for the reward. Check Studio Output throughout for new errors.

## Validation

- See [the range and inventory follow-up](RANGE_INVENTORY_PLAYTEST.md) for the latest changes, Studio import requirement, and exact playtesting steps. The validation counts below describe the preceding UI/lighting overhaul.
- All 94 source Luau files compile.
- All 701 gameplay checks pass, exercising real UI callbacks, camera rendering, equipment transactions, fixture placement, local daylight activation and time sync using mocked Roblox services.
- Rojo successfully builds tools/CacheOut-validation.rbxlx.

```powershell
python tools/test_gameplay.py tools/luau/luau.exe
rojo build default.project.json -o tools/CacheOut-validation.rbxlx
```

Implementation references: [Roblox global lighting](https://create.roblox.com/docs/environment/lighting), [DateTime local time](https://create.roblox.com/docs/reference/engine/datatypes/DateTime), and [ScreenInsets](https://create.roblox.com/docs/reference/engine/enums/ScreenInsets).

## Files changed in this follow-up

No new source files were created. Existing modules were extended.

- Project: default.project.json.
- Client: src/client/CameraController.luau, InputController.luau, LobbyController.luau, RoundController.luau, UITheme.luau, InventoryController.luau, HUDController.luau, WeaponController.luau, SettingsMenu.luau, FirstPersonCamera.client.luau.
- Shared: src/shared/LightingPresets.luau, EnvironmentLighting.luau.
- Server: src/server/PracticalLighting.luau, ArenaAppearance.luau.
- Validation: tools/test_gameplay.py, environment_cases.luau, overhaul_cases.luau, gear_cases.luau, ui_cases.luau.
- Documentation: OVERHAUL_PLAYTEST.md.
- Regenerated ignored local artifacts: tools/gameplay-test.generated.luau, tools/gameplay-validation.log, tools/CacheOut-validation.rbxlx.
