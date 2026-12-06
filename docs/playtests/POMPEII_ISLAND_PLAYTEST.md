> Updated runtime: the game now prepares the current Pompeii Vast and Subway FBX imports automatically. No Command Bar helper is required. See [automatic setup and playtest](IMPORTED_MAPS_PLAYTEST.md). Older manual-helper/native-template instructions below are retained for standalone asset history.

# Pompeii revision 3 and lobby guides

## Play it in Studio

1. Stop Play and sync the updated Rojo project. Confirm `ServerStorage.PompeiiNativeTemplate` appears. Start a fresh server with **four clients**. No FBX re-import or Command Bar setup is needed for this version.
2. Every player should arrive visibly in the lobby with Play and the other menu buttons. Reset one client twice, and check that all clients can still see that avatar. Open and close Events and Settings. Join and leave the queue with Play.
3. Open **Settings (M) > Controls > Tips / guides**. It starts On. Toggle Off and On. This setting lasts for the current client session and survives character resets.
4. Queue all four players. The vote shows Random and **only available maps**, including Pompeii. Select Pompeii and confirm one player spawns at each of its four ruined shore shelters.
5. With tips On, the translucent arrow trail points from your character toward the item. After any player picks it up, all raiders' trails point toward extraction, including the carrier's. The trail hides within 14 studs and returns beyond 19 studs; being directly beneath extraction in the lower cavern must not hide it. Toggle tips Off to remove the arrows immediately on the next 0.1-second update. No arrows should appear in the lobby or range.
6. Try all four ascents and descents. Climb to the rim, jump into the upper extraction chamber, take a covered descent, then drop 18 studs into the lower item chamber. The four routes have the same rotated dimensions. Try jumping back up: there should be no normal reverse route. Check crouching, sprinting and slide-jumping around the lips.
7. Pick up the real item from the bare pedestal. Leave via a **lower** cavern exit, drop to the island, climb the volcano again and jump into the upper extraction chamber. Verify extraction works on the upper dais and fails in the lower cavern or exterior tunnels. The four old exits from the upper chamber are gone.
8. Inspect the ascent surfaces and rim while moving the camera. The floating gold circles, loose refuge boxes, old spawn blocks and decorative duplicate relic are removed. Inspect native and FBX versions separately if you use both. Return to the lobby and verify avatars and UI remain visible.

## What changed

- The lobby starts before map loading. Its remote, queue and respawn handlers survive a delayed or failed map load. Four queued players cannot vote or deploy until maps are ready.
- Pompeii has a prebuilt Roblox-native map in ServerStorage. Startup clones it; there are **no uploaded mesh collision requests**. Old complete Workspace imports are moved to ServerStorage as backups during Play. Stopping Play restores the edit-time place.
- Avatar appearance setup is guarded against repeated and overlapping application. Disabling the custom camera restores local avatar visibility. These address code paths that could contribute to disappearing avatars; the intermittent live Studio report still requires the multiplayer check above.
- The minimap skips invisible geometry and water and caps its copies at 400 parts. Map vote previews are created only for displayed cards.
- Tips and guides are cosmetic client effects. The server publishes the objective and extraction destinations and whether the item has been taken. The trail indicates direction; it does not calculate a navigable route through walls. Item ownership, combat and extraction remain server-authoritative.
- Four identical covered descents end in one-way drops. Four lower exits replace the upper exits. Roman shelter walls make spawn cover legible. The pedestal is empty in the authored map; the existing server creates the actual pickup.
- Continuous ascent meshes replace overlapping short pieces. The rim surface is raised above the volcano cap, masonry faces have small reveals, and native curved surfaces use fitted wedges instead of overlapping rectangular tiles.

## Deliverables

- `assets/Pompeii_Island/Pompeii_Island_Revision3.blend`
- `assets/Pompeii_Island/Pompeii_Island_Revision3.fbx` ? 79 meshes, 2,394,188 bytes, one material per mesh.
- `assets/Pompeii_Island/Pompeii_Native.rbxmx` ? the version automatically synced by Rojo. Built from the same Blender scene with native Parts and WedgeParts; it approximates fine mesh details and uses no uploaded asset IDs.
- `assets/Pompeii_Island/Preview_NativeOverview.png` and `Preview_NativeCrater.png` show the native geometry. Other `Preview_*.png` files show the Blender export.

An external save replaced the unversioned Blender file with an older 16-spawn scene after generation. That file was preserved. Use the explicitly named **Revision3** files above for this update.

For a separate FBX-only place, import Revision3 with Merge Meshes Off, preserve names and the palette texture, and run the generated `Pompeii_ImportSetup.luau` with the imported model selected. The main game's default remains the automatic native template.

## Verification

**2,398 gameplay checks passed.** All changed Luau sources compile and Rojo builds successfully. Blender checks pass: 187 source geometry checks, 354 native collision/route checks, and 35 FBX round-trip checks. Coverage includes four rotated descents, drop heights, lower exit clearance, map availability without AssetService, delayed startup, avatar re-entry, tips settings, destination selection and available-only voting.

Actual Roblox physics, multiplayer visibility and device frame rate cannot be verified without a live Studio session. Use the playtest above to confirm the remaining runtime behavior.

## Files

Created production modules: `src/shared/GuideConfig.luau`, `src/client/GuideController.luau`.

Modified production/project files: `default.project.json`; `src/server/ArenaService.luau`, `RoundService.server.luau`, `AvatarController.server.luau`, `PompeiiMap.luau`, `PompeiiCollisionData.luau`; `src/client/FirstPersonCamera.client.luau`, `LobbyController.luau`, `MapVoteController.luau`, `RoundController.luau`, `CameraController.luau`, `SettingsMenu.luau`.

Created asset/tool files: both Revision3 exports, `Pompeii_Native.rbxmx`, `Pompeii_NativeGeometry.json`, native previews; `tools/pompeii/revise_layout.py`, `native_export.py`, `preview_native.py`, `refresh_previews.py`; revision3 build, test and validation logs.

Modified/regenerated supporting files: this guide; `tools/gameplay_cases.luau`, `tools/ui_cases.luau`, `tools/map_cases.luau`, `tools/test_gameplay.py`; `tools/pompeii/build_pompeii.py`, `optimize_import.py`, `StudioImportSetup.luau`, `validate_export.py`, `validate_native_collision.py`; palette, source previews, manifest, optimization/validation reports and generated import helper; `tools/gameplay-test.generated.luau` and `tools/Pompeii-vote-validation.rbxlx`. The previous lobby-spawn regression also updated `tools/lobby2_cases.luau`.
