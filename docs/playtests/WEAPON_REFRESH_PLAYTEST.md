# Weapon models and interface cleanup

All nine guns now have individual Roblox-native geometry, shared by first-person views, pickups, range stands, lobby weapon previews, and inventory previews. Stable item IDs, remotes, ownership, saved data, and server-authoritative combat are preserved.

| Existing ID | Display name / model reference | Sight picture |
| --- | --- | --- |
| Pistol | Glock 17 | Low pistol notch and white front index |
| Deagle | Desert Eagle | Broad silver slide, black rear notch, fixed barrel rib |
| ReliableSMG | MP5 | Drum-style rear aperture and hooded front post |
| CloseSMG | Uzi | Rear aperture and front post |
| BalancedAR | M4A1 | Carry-handle aperture and protected front post |
| FastAR | FAMAS | Bullpup body and raised carry-handle aperture |
| HeavyAR | AK-47 | Wood furniture, curved magazine, open rear notch |
| Shotgun | Remington 870 | Supported barrel rib and bead |
| Sniper | AWP | Thumbhole stock, telescopic sight, mil-dot crosshair |

The Desert Eagle uses the familiar iron-sight ADS view. No magnifying accessory has been added. Its visual reference is the [manufacturer's brushed-chrome Desert Eagle](https://shopkahrfirearmsgroup.com/copy-of-desert-eagle-50-ae-brushed-chrome/). These are stylized native-part models, not dimensionally exact scanned replicas.

Pistol damage rises from **12 to 13**. Magazine size, 240 RPM, recoil, range, falloff, and headshot multiplier remain unchanged. At full damage, its magazine-and-reload sustained output stays below every other gun. Against a 150-health bot inside the full-damage distance, twelve torso hits kill instead of thirteen.

Inventory and hotbar cards no longer show ammunition counts or magazine bars. The equipped magazine/reload HUD remains, because magazines still empty during ordinary play. Inventory stats appear only while hovering an occupied card, outside the inventory's right edge; the equipped item alone does not open the panel. Gun names on inventory cards also appear only on hover. The objective strip appears only when carrying an extraction item. Range stands and dropped guns have no persistent name labels. A tightly aimed, reachable pickup shows its existing interaction prompt. Ground corner marks are removed and ordinary loot outlines appear only on focus.

Training bots and targets have no native humanoid name or health labels. One small health bar with current/max health appears when your crosshair is on or within 12 pixels of a visible living range target, and hides when you look away, open a menu, or the target dies. The health display uses line-of-sight raycasts. Fists use one large 1 × 1 × 2 block arm, positioned on the selected hand's side with a forward punch.

## Roblox Studio setup

1. Stop the current Play session.
2. Connect/sync this workspace using your existing Rojo workflow. Accept the source updates, including the new `ReplicatedStorage.Shared.FirearmGeometry` ModuleScript.
3. Keep your existing range model in Workspace. No asset upload, mesh import, manual remote creation, or map editing is required.
4. Start a fresh **Play** session and enter the range through the lobby's **Range** button or hallway.

## Exact playtest

1. Walk past the weapon stands without aiming at them. No gun name or “TEST WEAPON” label should float above them. Aim directly at a gun within pickup range: only that gun's pickup prompt should appear. Move the crosshair away and confirm the prompt disappears. Press **F** to pick it up. Repeat with an item dropped using **G**, including with a wall between you and the item.
2. Equip every gun and compare its silhouette with [the generated geometry preview](tools/weapon-preview/firearms.png). Check the AK's wood furniture and curved magazine, the silver Desert Eagle and black grip, the FAMAS magazine behind its grip, and the AWP thumbhole stock. Inventory/range/held versions should depict the same gun.
3. Hold **right mouse** with each gun. The front aiming tip should align with the rear sight and screen center. The Desert Eagle should use its low black notch over the silver slide. The MP5 front hood should remain open. The AWP should show a clear lens with mil dots and blurred surroundings. Release aim and verify the model returns smoothly.
4. Fire, reload with **R**, and switch between guns while aiming. Check that magazines move together and return correctly. In the range, press **B** to disable the infinite-magazine toggle if needed to test reloads. The HUD should still show the equipped magazine and reload progress.
5. Press **E** to open the field inventory. Confirm there are five cards, no ammunition totals/counts, no permanent bottom-right stats block, and no stats before hovering. Hover a gun: its name and stats should appear in the external right panel. Move to another gun, an empty card, and outside the inventory. Stats must update or disappear immediately. Drag between slots and confirm no stale stats remain. Repeat with a narrower Studio window; both panels should fit.
6. Select an empty slot using **1–5**. Confirm exactly one large yellow block arm appears on the right. Left-click to punch. Open **Settings [M]**, enable left-handed view, close settings, and verify the arm and punch move to the left. Check gun ADS in both handedness settings too.
7. Look away from stationary and moving bots: no text or health should remain above them. Aim at a bot's head or torso and confirm only its health appears. Aim just off its silhouette, then farther away; the bar should disappear beyond the small tolerance. Test behind cover, while the inventory is open, and through a kill/respawn cycle. No “Stationary bot” or “Moving bot” text should appear.
8. With a fresh 150-health bot less than 30 studs away, fire the Glock into its torso without headshots. Verify 13 damage per hit and twelve hits to kill. Compare with the other guns; the Glock should still feel weakest overall.
9. In a two-player Studio session, have the players aim at different bots. Each should see only their own focused health display. Verify gun damage, pickups, replacing items in a full inventory, and raid reloads still follow server decisions. In a raid, collect an extraction item and check that its compact objective strip appears in the inventory only while carried.

## Files

Created:

- `src/shared/FirearmGeometry.luau`
- `tools/preview_firearms.py`
- `WEAPON_REFRESH_PLAYTEST.md`
- Generated review artifacts under `tools/weapon-preview/` (parts JSON, Blender scene, PNG), plus a generated preview Luau harness and validation log under `tools/`.

Modified:

- Shared: `WeaponConfig.luau`, `WeaponVisualConfig.luau`, `WeaponSightConfig.luau`, `WeaponModels.luau`, `ItemConfig.luau`, `CombatConfig.luau`.
- Client: `WeaponController.luau`, `InventoryController.luau`, `CombatFeedback.luau`, `ScopeController.luau`.
- Server: `RangeTargets.luau`, `ShootingRangeDisplay.luau`, `GroundItemService.luau`.
- Validation: `tools/test_gameplay.py`, `tools/sight_cases.luau`, `tools/tuning_cases.luau`, `tools/ui_cases.luau`, `tools/new_range_cases.luau`.

Validation passed: **844 gameplay checks**, **105 Luau source files compiled**, and **Rojo place build**. The actual generated parts were also rendered in Blender and visually reviewed. It does not replace the Studio camera/UI/multiplayer playtest above. The standalone Rojo validation place does not include externally imported range assets from your live Studio place.
