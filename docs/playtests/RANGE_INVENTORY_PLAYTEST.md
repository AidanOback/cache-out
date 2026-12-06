# Earlier four-floor range and inventory update

The range source is `ShootingRangeNew_Roblox.fbx`, the earlier four-floor design from before the wider staircase. The prepared copy preserves that geometry and separates mixed glass/solid surfaces. The external source files were not changed.

## Required Studio setup

**Connection fix for your existing `ShootingRangeNew_Roblox_WideStairs` import:** it is now supported directly. The previous code rejected that name, which prevented both the hallway and Range button from working. You do not need to reimport it or restore the deleted range. Stop Play, sync Rojo, keep the complete model in Workspace, and start a fresh Play session. Connection happens when Play starts; it does not move the model in the editor beforehand. The prepared earlier design is still preferred if both versions are installed.

To test this fix: walk from the lobby through the shortened hallway, verify it joins the four-floor entrance, then return to the lobby and click **Range**. Confirm you arrive inside that same range with the crosshair and hotbar enabled. Click **Back to lobby** and verify normal lobby controls return. If the model cannot initialize, the button now displays an error rather than doing nothing.

Modified for this fix: `src/server/ShootingRangeService.luau`, `src/client/LobbyController.luau`, `tools/inspect_new_range.py`, `tools/test_gameplay.py`, `tools/new_range_cases.luau`, `tools/ui_cases.luau`, and this guide. Created `tools/wide-range-inspection.json` to test against the actual wider-stairs FBX marker bounds. No new gameplay system was added.

The steps below are only for installing the alternate prepared earlier design:

1. Stop Play and sync this project with Rojo.
2. Use **File > Import** to import `assets/ShootingRangeNew_Prepared.fbx`. Enable **Import Only As Model**, **Add to Workspace**, and **Anchored**. Preserve mesh names and hierarchy; use the experience's creator. Do not import the `WideStairs` file. These settings are described in the [Roblox Importer documentation](https://create.roblox.com/docs/studio/importer).
3. Select the single top-level imported model in Explorer. Copy the contents of `tools/InstallPreparedRange.studio.luau` into Studio's Command Bar and run it once in edit mode. It validates the prepared model, sets mesh collision fidelity, applies materials, names it `ShootingRangeNew_Prepared`, and moves older range models into `ServerStorage/RetiredShootingRanges`.
4. Save the place. Start Play. The server shortens and aligns the lobby hallway, fits the entrance header, and creates the practice equipment. No manual positioning, scripts inside the FBX, or remote creation is required.

The setup script uses Studio permissions because [CollisionFidelity is a plugin-security property](https://create.roblox.com/docs/reference/engine/classes/TriangleMeshPart#CollisionFidelity). Its precise mesh decomposition helps preserve holes and stairs, but actual walking and bullet collision still require the playtest below.

The FBX contains meshes that must be imported through Studio; Rojo cannot upload those assets from this repository. The generated `tools/CacheOut-validation.rbxlx` validates the code and existing Rojo assets and does not include the newly uploaded range meshes. No live Studio playtest was available in this session.

## Exact playtest

1. Start with **Play**. In the lobby, confirm the cursor is free, right-drag rotates the fixed 12-stud third-person camera, and the crosshair is absent. Walk down the range hallway. Its length should be 24 studs at normal lobby scale, and the floor should meet the earlier range entrance without a step, crack, or overhead opening.
2. Cross the threshold. Confirm first person, crosshair and equipment return. Press **T** to cycle perspectives; the third-person distance should match the lobby. Walk back into the hallway and verify practice equipment/UI clears.
3. Inside the range, press **1**, **3**, **4**, and **5** with those slots empty. Each should select plain block fists while leaving the slot empty. Press **2** for the starter pistol. Punch a bot, drop the pistol, and verify the newly empty slot supplies fists. Fists should never appear on weapon racks, in chests, in the unlock catalog, or as a dropped pickup.
4. Take weapons from the entrance rack. Confirm **Scythe/Deagle/Sniper = red**, **Pistol/empty = grey**, and **everything else = blue** when unselected. The selected card should be white with readable labels and a rarity accent. Guns, knives and utility models should float without gloves, sleeves or holding hands. Check left-handed mode and ADS too.
5. Press **E** to open the field inventory. Confirm translucent purple panels, large weapon previews and five unrestricted slots. Drag between occupied and empty slots, grab cards at their corners, release outside the hotbar, and click without dragging. Repeat with a narrow window and at different UI sizes. Models must stay inside their rectangles; drops outside cards should cancel. Ammo updates should not reset a drag.
6. Check **24 bots on floor 1** and **8 on floor 2**, aligned with their authored pads/lane endpoints. Shoot body/head and confirm damage and respawn. Walk every staircase and landing, including outside stair sections. Inspect transparent glass floors, railings and canopy; solid frames and walls should remain opaque.
7. On **floor 3**, shoot each of the four green station buttons. Each starts four moving air targets that face you. Move around and shoot them. A new activation replaces your previous set; rapid hits should not accumulate targets. Leave the range or wait 60 seconds and confirm your set disappears.
8. On **floor 4**, approach each of the four recoil boards while holding different guns. Confirm the weapon title and the red **Kick** / green **Mouse pull** paths change. ADS should show the ADS pattern. Empty-slot fists should show **Equip a gun**. Fire at the boards and verify temporary impact marks.
9. Press **B** in the range. Confirm the small side hint says **Infinite ammo ON**, magazines refill, and sustained fire does not empty them. Press **B** again and confirm magazines drain and reload normally. Rebind **Range Infinite Ammo** in Settings and verify the hint updates. The toggle must be unavailable in the lobby and must not carry into a raid. Existing infinite reserve ammunition is unchanged.
10. Run a **two-player local server**. Use a dark sky on one client and daylight on the other; also test real-time sky sync. Confirm each client's lighting remains readable without changing the other's sky. Spawn targets on both clients, verify separate ownership and cleanup, and confirm practice gunfire cannot hurt the other player. Enter a raid to verify normal damage and magazine consumption still work.

## Files in this change

Created:

- `src/shared/RecoilProfile.luau` — shared camera/board recoil calculations.
- `src/shared/NewRangeAppearanceConfig.luau` — generated material assignments.
- `src/client/RangePracticeController.luau` — local recoil boards and ammo hint.
- `assets/ShootingRangeNew_Prepared.fbx` — prepared earlier four-floor model.
- `tools/inspect_new_range.py`, `tools/new-range-inspection.json`, `tools/prepare_new_range.py` — reproducible inspection/export tools and source geometry bounds.
- `tools/verify_prepared_range.py`, `tools/prepared-range-inspection.json` — exported asset checks and the actual split-mesh bounds used by the test fixture.
- `tools/InstallPreparedRange.studio.luau` — one-time Studio installation script.
- `tools/new_range_cases.luau` — new range, unarmed and recoil regression checks.
- `RANGE_INVENTORY_PLAYTEST.md` — this guide.

Modified:

- Shared: `ItemConfig.luau`, `ChestConfig.luau`, `ProgressionConfig.luau`, `WeaponModels.luau`, `WeaponVisualConfig.luau`, `ShootingRangeConfig.luau`.
- Server: `InventoryStore.luau`, `InventoryService.server.luau`, `GroundItemService.luau`, `WeaponService.server.luau`, `RangeConnection.luau`, `RangeTargets.luau`, `ShootingRangeAppearance.luau`, `ShootingRangeDisplay.luau`, `ShootingRangeService.luau`.
- Client: `InventoryController.luau`, `UITheme.luau`, `InputController.luau`, `WeaponController.luau`, `FirstPersonCamera.client.luau`.
- Validation: `tools/test_gameplay.py`, `gameplay_cases.luau`, `feedback_cases.luau`, `tuning_cases.luau`, `sight_cases.luau`, `range_cases.luau`, `lobby2_cases.luau`, `ui_cases.luau`.
- Documentation: `OVERHAUL_PLAYTEST.md` links to this follow-up.

Regenerated local validation artifacts: `tools/gameplay-test.generated.luau`, `tools/gameplay-validation.log`, `tools/CacheOut-validation.rbxlx`.

## Automated validation

Completed: 815 gameplay checks pass; all 97 source Luau files and the Studio setup script compile; Rojo builds successfully.

Run from the repository root:

```powershell
python tools/test_gameplay.py tools/luau/luau.exe
rojo build default.project.json -o tools/CacheOut-validation.rbxlx
```

The harness executes the actual Luau modules with mocked Roblox services and an FBX-derived bounds fixture. It validates state transitions, geometry alignment, target ownership, UI callbacks and recoil math. It does not simulate the Roblox importer, mesh collision decomposition, GPU rendering, or live multiplayer latency.

Asset verification re-imported the prepared FBX in Blender: 466 single-material meshes, each below 20,000 triangles, with the combined bounds of all 459 original meshes preserved within 0.005 source units.
