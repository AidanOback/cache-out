# Weekly events playtest

The lobby **Events** page is no longer a placeholder. One event runs every weekend and makes Golden Caches roll luckier; two of the three also double coins or XP. This is the proposal's "weekly events will give much greater tiered extraction items".

## What exists

- **Schedule:** every Friday 00:00 UTC to Monday 00:00 UTC (three days), then four days with no event. Every server computes the same schedule from the clock, so there is nothing to switch on each week.
- **Rotation**, one per week, repeating:

  | Event | Golden Cache luck | Raid rewards |
  | --- | --- | --- |
  | Lucky Cache Weekend | +25 Rebirth Coins | normal |
  | Payday Weekend | +10 Rebirth Coins | 2x coins |
  | Fast Track Weekend | +10 Rebirth Coins | 2x XP |

- **Calendar right now:** Lucky Cache Weekend is live 4-6 December 2026 (UTC), Payday is 11-13 December, Fast Track is 18-20 December. **If you playtest before Monday 00:00 UTC, the Lucky Cache bonus is on in every raid**, including Studio.
- **What "+N Rebirth Coins of luck" means:** the cache roll uses the raid's best Rebirth Coin count plus N. It uses the existing rebirth luck curve, so nothing about the odds table changed. For a lobby with no Rebirth Coins:

  | Luck used | Chance of entry #1 (1 in 2) | Chance of anything past the first finish tier |
  | --- | --- | --- |
  | 0 (no event) | 49.5% | 9% |
  | +10 | 5.7% | 32% |
  | +25 | 1.6% | 43% |

  The curve flattens as counts grow, so events help new players most: a 100-coin lobby goes from 64% to 68% with +25.
- **Lobby UI:** the Events page shows a "LIVE NOW" card with the bonuses, time left and a Play button, or "No event right now" with a countdown, plus the next three events. The Events nav button reads "Event live" while one is running.
- **Result screen:** after a raid played under an event, the summary adds "<Event name> bonuses applied."

Tuning lives in `src/shared/EventConfig.luau`: start weekday and hour, length in days, the rotation and each event's numbers. The page text is generated from those numbers. Set `Enabled = false` to turn events off entirely. `MaxEventMultiplier` in `src/shared/ProgressionConfig.luau` caps any multiplier at 10.

## Rules the server enforces

- `EventService` (server) decides which event is running. Clients only read the `ActiveEventId` and `ActiveEventEndsAt` attributes on `Workspace` to draw the page; they send nothing.
- A raid takes the event that is live when it is prepared and keeps it to the end, so an event that ends mid-raid still pays out and one that starts mid-raid does not.
- The coin and XP multipliers are stored on the saved raid operation, so a retried save pays the same amount once.
- `MatchRebirths` (the real best count) is unchanged. `MatchRebirthPower` and the roll use the boosted count, and `MatchEventId` records the event on `Workspace` during the raid.
- The context document's statement that nothing but Rebirth Coins changes cache odds is now only true between events.

## Manual Studio steps

None beyond a normal Rojo sync.

1. Stop Play. Run `rojo serve default.project.json --port 34872`, connect the Studio Rojo plugin, sync.
2. Confirm these exist after sync: `ReplicatedStorage.Shared.EventConfig`, `ReplicatedStorage.Shared.EventSchedule`, `ServerScriptService.Server.EventService`.

## Single-client test (about five minutes)

1. Press Play. In the lobby click **Events**.
   - Friday to Sunday UTC: a "LIVE NOW" card names the event, lists its bonuses and shows the time left. The nav button reads "Event live".
   - Monday to Thursday UTC: "No event right now" with a countdown to Friday.
   - Either way, "Coming up" lists the next three events with start times.
2. At the bottom of the page click **Studio test: force next event**. Each click steps Lucky Cache -> Payday -> Fast Track -> off (back to the real schedule). The card updates within a moment. This button only exists in Studio and the server ignores the request outside Studio.
3. Force **Payday Weekend**. Note your coins (Gear, or the result screen from an earlier raid). Click Play, pick a map and extract the cache.
   - While the raid runs, select `Workspace` in the Explorer: `MatchEventId` is `Payday`, and `MatchRebirthPower` is higher than it is with no event.
   - The result screen ends with "Payday Weekend bonuses applied." and coins went up by twice the usual raid amount.
4. Force **Fast Track Weekend** and extract again. XP gain is doubled; coins are back to normal.
5. Click the force button until the page shows the real schedule again, or use **Reset test** in the Gear > Notebook test row, which also clears the forced event.
6. Optional: in the Explorer set the `Workspace` attribute `TestEventId` to `LuckyCache`, `Payday` or `FastTrack` on the server view. It does the same as the button.

## Four-client test

1. Start a 4-player local server. Every client's Events page shows the same event and the same time left.
2. Force an event from one client. All four pages update, because the server publishes it.
3. Play a raid. The winner and the losers all see the event line on the result screen; only the multipliers that apply to their rewards change their totals.

## Published-game checks

- The "Studio test" button is absent and forcing an event is impossible.
- On a Friday after 00:00 UTC the page flips to live without restarting servers (it re-checks every 15 seconds).

## What was actually verified

- Lua harness: `python tools/test_gameplay.py tools/luau/luau.exe` reports all 3,026 checks passing. Event checks cover the Friday and Monday boundaries, the three-week rotation, the upcoming list, disabled config, generated bonus text, the Studio override, multiplier validation and capping, raid rewards with and without an event, and the Events page in live, idle and Studio states.
- Every changed script compiles with `luau-compile`, and `rojo build default.project.json` succeeds.
- **Not run in Roblox Studio.** The on-screen layout of the Events page, the live flip at Friday 00:00 UTC, and multi-client replication have only been exercised against mocked Roblox services.
