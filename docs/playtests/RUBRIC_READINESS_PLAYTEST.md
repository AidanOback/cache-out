# Rubric readiness playtest

This batch checks the game against the capstone rubric, adds the pieces the rubric and the proposal call for that were missing, and removes maps and files the game no longer uses.

Before testing: make sure Rojo is connected (see the [README](../../README.md)), then stop and restart Play so Studio picks up the new code.

## Where the game stands against the rubric

| Rubric line | What it asks for | Status |
| --- | --- | --- |
| Compiles and Runs (10) | Runs without errors | Every script compiles and the test harness passes. One warning that fired every session (the broken Castle map) is gone. **Not yet run in Studio with this batch.** |
| Adherence (30) | Mechanics and AI match the proposal | The three proposal mechanics that were missing are now built: kill and assist buffs, the sniper vote, and gun attachments. Full list below. |
| 70/30 Rule (15) | No description was given | Not checked. You asked for this line to be left out. |
| Menus (15) | Title screen, win screen, lose screen, in-game instructions | Title screen and How To Play screen added. The result screen now says YOU WIN or YOU LOSE in large letters. |
| Completeness (30) | A complete game, nothing obviously missing | Broken Castle map removed from the vote. No "coming soon" text anywhere. A bug that could leave the map vote invisible is fixed. |

### Proposal mechanics, one by one

| From the proposal | In the game |
| --- | --- |
| Extraction and looting | Golden Cache, chests, extraction zone, saved cosmetics |
| Tactical gunplay: aim with right click, recoil control, perspective toggle | Yes (right mouse, per-gun recoil patterns, T) |
| Advanced movement: WASD, C to slide, Space to jump | Yes |
| Progression: unlock guns over time | Yes (Weapons page, by level) |
| Progression: unlock gun attachments | **New in this batch** |
| Leaderboard showing your rarest extraction | Yes (player list) |
| Buffs from kills and assists, depending on damage done | **New in this batch** |
| Health regeneration | Yes |
| Sniping takes more skill (follow-up circle) | Yes |
| Weekly events | Yes |
| Sniping votes (allow or ban snipers) | **New in this batch** |
| AI | Bots with three plans that fill empty places |

## 1. Title screen and How To Play

- **Title screen.** Shown when you join: the name of the game, PLAY and HOW TO PLAY. Nothing else works until you press PLAY.
- **How To Play.** The goal in five steps (with the real capture and extraction times), five tips, and the controls. The controls list shows your own keys, so it stays right if you rebind something.
- It opens three ways: from the title screen, from a **How to play** button under the game's name in the lobby, and with **P** at any time, including during a raid. P is a normal key binding and can be changed in Settings > Controls. The raid does not pause while it is open.
- **Win and lose.** The result screen now has a large green **YOU WIN** or red **YOU LOSE** above the existing line ("Victory!", "Eliminated", "Time's up", "Raid lost").

### Playtest

1. Press Play in Studio. The title screen should cover the lobby. The lobby buttons should not be usable behind it.
2. Press **HOW TO PLAY**. Read through it. Check the keys shown match yours. Press **Got it**. You should be back on the title screen.
3. Press **PLAY**. The lobby appears as before, with a new **How to play** button on the left under "Cache Out".
4. Press that button, close it with the red X, then press **P** to open it and **P** again to close it.
5. Start a raid. During the countdown and during the raid, press **P**. The screen should open, free the mouse, and close again with P.
6. Extract with the cache: the result screen should say **YOU WIN**.
7. Start another raid and get killed (or let the clock run out): it should say **YOU LOSE**.
8. Open Settings (M) > Controls. "How To Play" should be in the list with P next to it.

## 2. Kill and assist buffs

- Landing the final hit on a raider (player or bot) gives **Kill rush**: 40 health back at once, and 20% faster movement for 8 seconds.
- If you did at least 30 damage to a raider in the 12 seconds before someone else finished them, you get **Assist boost**: 20 health and 10% faster for 5 seconds. This also applies when a bot gets the last hit on a bot you had hurt.
- A gold label above your health bar shows the active boost and the seconds left.
- The server decides who gets a reward and does the healing. Your device only applies the speed it is told, and never more than 50%.
- Bots do not get buffs.

All numbers are in [BuffConfig.luau](../../src/shared/BuffConfig.luau). Set `Enabled = false` to turn the system off.

### Playtest

1. Start a solo raid with bots. Take some damage first so the heal is visible.
2. Kill a bot. Your health should jump by 40, a gold **KILL RUSH +20% speed** label should appear above the health bar and count down from 8, and you should move noticeably faster.
3. When the label disappears, your speed should be back to normal.
4. Assist: shoot a bot two or three times (30 damage or more) while another bot is hunting it (easiest when a bot is carrying the cache). If the other bot finishes it within 12 seconds you should get **ASSIST BOOST +10% speed**.
5. Check sprint, slide and crouch still feel right while boosted.

## 3. Sniper vote

- The map vote screen has a new row at the bottom: **Sniper rifles this raid?** with **Allow** and **Ban** buttons and a count on each. Your own choice gets a gold outline.
- Sniper rifles are banned only if more players vote Ban than Allow. A tie, or nobody voting, leaves them allowed.
- When they are banned for a raid:
  - all chest rolls exclude the AWP, and the other guns remain equally likely;
  - a player whose starting gun is the AWP starts with the Glock instead (their saved choice is not changed);
  - everyone sees the notice "Sniper rifles are banned this raid (voted)." as they deploy.
- Bots never carry sniper rifles, with or without the vote.

Settings are in `SniperVote` in [RoundConfig.luau](../../src/shared/RoundConfig.luau).

### Playtest

1. Queue for a raid. On the vote screen, check the new row sits below the map cards and inside the panel.
2. Press **Ban**. The button should show `Ban (1)` with a gold outline. Press **Allow**: the count moves across.
3. Finish the vote on **Ban**. As you deploy you should see the banned notice.
4. Open chests of either tier. The AWP should never appear while snipers are banned.
5. Play another raid and leave the vote alone (or vote Allow). The AWP can drop from either tier at the same rate as any other gun.
6. If you have the AWP unlocked (level 7) and equipped: vote Ban and check you start with the Glock, and still have the AWP equipped in the lobby afterwards.

## 4. Gun attachments

- The **Weapons** page in the lobby has a new section at the bottom, **Gun attachments**, with three cards:

| Attachment | Unlocks at | Effect |
| --- | --- | --- |
| Extended Magazine | Level 1 | 25% more rounds per magazine |
| Compensator | Level 3 | 20% less recoil |
| Long Barrel | Level 5 | 25% more range, and damage holds up further out |

- One attachment can be fitted at a time. It goes on the gun you start each raid with (and the gun you take to the range).
- In a raid the ammo counter shows the attachment next to the round count, for example `15 / ∞   [EXT MAG]`.
- If you drop that gun, the attachment stays on it. Whoever picks it up gets it.
- The server checks your level, saves the choice, and works out the gun's real numbers. Your device uses the same numbers so the ammo counter and recoil match.

Settings are in [AttachmentConfig.luau](../../src/shared/AttachmentConfig.luau).

### Playtest

1. Open **Weapons** and scroll to the bottom. At level 0 all three cards say **Locked**.
2. Win one raid (one extraction is enough for level 1). Extended Magazine should now say **Fit**.
3. Press **Fit**. The message should say it was fitted and the button should turn green: **Fitted (press to remove)**.
4. Start a raid with the Glock. The counter should read `15 / ∞   [EXT MAG]` instead of 12. Fire all 15 and reload: it should fill to 15.
5. Drop the gun (G) and pick it up again: still 15 and still marked.
6. Back in the lobby, press the green button to remove it. The next raid should start with 12 rounds.
7. Stop and restart Play. If Studio API access is on (see below), the fitted attachment should still be fitted.

## 5. Cleanup

- **Castle map removed.** Its model in the place failed to load every session ("Map unavailable: Castle Arena"). It is no longer in the map list or on the vote screen, and the server deletes the leftover model at startup, the same way it does for Backrooms and Subway.
- **Old Pompeii code removed.** `PompeiiMap.luau` and its 1.2 MB collision file were not used by anything. They moved to `assets/retired_code/`.
- **Misleading warning removed.** "Greybox checker missing from the castle import" fired on the Forest map and was not a real problem.
- **Unused settings removed:** `RoundConfig.LobbyGap` and `WeaponConfig.RecoilPattern`.
- **Source files for removed maps** (Backrooms, Subway, the first Pompeii island) moved from `assets/` to `assets/retired_maps/assets/`. Nothing in the game or the tools reads them. You can delete `assets/retired_maps` and `assets/retired_code` entirely if you want the space back.
- **Bug fixed:** a screen that had been switched off while another menu was open could stay invisible when it opened. In practice the map vote could fail to appear if a lobby page (Weapons, Market and so on) was open when the vote started.

### Playtest

1. Start Play and look at the Output window. There should be no "Map unavailable" warning and no "Greybox checker" warning.
2. The map vote should offer Random, Forest, City and Pompeii only.
3. Queue, then open the **Weapons** page and wait there for the vote. The vote screen should appear on top.

## Manual steps in Studio

1. **Restart Play** so the new code is running. Rojo must be connected.
2. **Saving (recommended before you present).** Game Settings > Security > turn on **Enable Studio Access to API Services**. Without it the game runs, but levels and attachments reset each session and the Output shows a DataStore warning.
3. **Broken image `203785492` (optional).** Studio's log shows a failed image load for this id when the place opens. It is not in any project file, so it is either saved inside the place or comes from a Studio plugin. To find it, paste this in the Command Bar (View > Command Bar) with the game stopped:

   ```lua
   for _, d in game:GetDescendants() do pcall(function() for _, p in {"Image", "Texture", "TextureID", "TextureId", "Graphic"} do if tostring(d[p]):find("203785492") then print(d:GetFullName(), p) end end end) end
   ```

   If it prints something, select that object and clear the property (or delete the object). If it prints nothing, the image belongs to a plugin and can be ignored.
4. **Optional.** Delete the `CastleArena_SymmetricExpanded`, `Backrooms` and `Abandoned_Subway` models from Workspace and save the place. The game already removes them at startup, but deleting them makes the place smaller and faster to open.

## Files

**Created**

- `src/client/TitleScreen.luau`, `src/client/HelpScreen.luau`
- `src/shared/BuffConfig.luau`, `src/server/BuffService.luau`
- `src/server/RaidRules.luau`
- `src/shared/AttachmentConfig.luau`, `src/shared/WeaponAttachments.luau`
- `tools/rubric_cases.luau` (tests)
- this guide

**Modified (game)**

- Client: `FirstPersonCamera.client.luau`, `MenuState.luau`, `InterfaceVisibility.luau`, `InputController.luau`, `HUDController.luau`, `LobbyController.luau`, `ResultToast.luau`, `MapVoteController.luau`, `WeaponController.luau`, `InventoryController.luau`
- Server: `HealthService.luau`, `RoundService.server.luau`, `MapVote.luau`, `ChestService.luau`, `InventoryStore.luau`, `InventoryService.server.luau`, `ProgressionService.luau`, `LobbyService.server.luau`, `ArenaAppearance.luau`
- Shared: `MapConfig.luau`, `RoundConfig.luau`, `WeaponConfig.luau`, `RecoilProfile.luau`

**Modified (tests and docs):** `tools/test_gameplay.py`, `tools/map_cases.luau`, `tools/ui_cases.luau`, `tools/cosmetic_cases.luau`, `README.md`

**Moved:** `src/server/PompeiiMap.luau` and `PompeiiCollisionData.luau` to `assets/retired_code/`. Backrooms, Subway and first-Pompeii source files to `assets/retired_maps/assets/`.

## What was checked, and how

| Check | Result |
| --- | --- |
| Test harness (`python tools/test_gameplay.py tools/luau/luau.exe`) | All 2899 checks passed (130 new) |
| Every script in `src` compiles (142 files) | Yes |
| `rojo build` | Succeeds |
| Every function has a plain-language comment | Yes (740 functions, 142 files) |
| Any of this in a real Studio session | **Not checked. Needs your playtest above.** |

The harness tests the rules: who gets a buff and how much, how the sniper vote is counted, what a banned raid hands out, the attachment numbers and level checks, and that the menus open, close and hand over to each other. It cannot show how the screens look, whether text fits, or how the speed boost feels. Those need the playtest.
