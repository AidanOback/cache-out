# Bot route finding, hunting and Hard difficulty playtest

This batch changes only the bots: how they find their way on big maps (Pompeii above all), how they hunt players and get a clear shot, and how good they are. Player weapons, movement, loot, menus and saving were not touched.

Before testing: make sure Rojo is connected (see the [README](../../README.md)), then stop and restart Play so Studio picks up the new code.

## 1. What changed

### Finding the way on big maps

Before, a bot asked Roblox for one route to the exact spot it wanted. If Roblox had no route (the spot was on a pedestal, the trip was very long, the target was standing somewhere odd), the bot walked in a straight line into whatever was in the way and hopped every 1.6 seconds. On Pompeii that happened a lot.

Now:

- **Second tries.** If there is no route to the exact spot, the bot tries the floor under it, then a point 160 studs along the way (and carries on from there), then the floor a few steps to each side of it.
- **Feeling its way.** With no route at all, the bot checks a few steps ahead for walls and drops and turns by the smallest angle that is clear. It keeps going round an obstacle the same way instead of dithering.
- **Stuck.** A bot that stops moving still jumps and re-plans, and now also steps to one side for about a second first, so it does not snag on the same corner again.
- **Stale routes.** A route takes a moment to work out and the bot keeps moving meanwhile. It used to walk back to the start of the new route. It now joins the route at the point nearest to it.
- **Chasing across a big map.** A bot chasing someone far away asks for a new route less often (a far target's small moves change little), so routes are not thrown away half-finished.
- **Running.** Bots run (25, against a walk of 18) when they have more than 60 studs to cover, and when closing in on a player. You walk at 18 and sprint at 28.
- **Wandering.** A bot with nothing to do picks one of the three nearest points, not a random one across the whole map.

### Hunting and getting a clear shot

- **New job: Pursue.** A bot goes after a player it cannot see when:
  - the player is within 120 studs (whatever the bot was doing),
  - the player shot it (for 8 seconds, at any distance),
  - it saw the player a moment ago (it keeps knowing where they really are for 6 seconds, then heads for where it last saw them for a few seconds more).
- **Stepping out for a view.** When the player it is after is within 90 studs but hidden, the bot looks for a spot 8 or 16 studs away that it can walk straight to and see the player from, and goes there. If there is no such spot it takes the route to the player. Bots do the same when chasing the cache carrier.
- **Low cover.** A bot now also checks whether it can see your head, not only your body. If only your head shows, it shoots at your head.
- **In a fight** a bot sidesteps toward open ground instead of into a wall or off an edge, and does not back off into a wall.
- A bot within 25 studs of the Golden Cache still grabs it first. Stopping the cache carrier still comes before everything else.

### Hard difficulty

[BotConfig.luau](../../src/shared/BotConfig.luau) now has `Difficulty = "Hard"` and a table with both levels. Set it to `"Normal"` to get the old bots back.

| Setting | Normal | Hard |
| --- | --- | --- |
| `WalkSpeed` (walking and fighting) | 16 | 18 |
| `TravelWalkSpeed` (running to a far goal or after a player) | 20 | 25 |
| `HuntWalkSpeed` (chasing the carrier) | 21 | 26 |
| `SightRange` | 120 | 180 |
| `MemorySeconds` (heads for where it last saw you) | 3 | 10 |
| `TrackSeconds` (still knows where you are after losing sight) | 0 | 6 |
| `AlertDistance` (hunts a player this close) | 0 | 120 |
| `AlertSeconds` (hunts the player who shot it) | 4 | 8 |
| `ReactionSeconds` | 0.45 to 0.9 | 0.2 to 0.45 |
| `AimErrorDegrees` / moving target extra | 3.2 / 2.4 | 1.9 / 1.6 |
| `HeadAimChance` | 0.12 | 0.25 |
| `DamageScale` / `FireRateScale` | 0.6 / 0.65 | 0.85 / 0.85 |
| `BurstShots` | 3 to 6 | 4 to 8 |
| `BurstPauseSeconds` | 0.4 to 0.9 | 0.25 to 0.6 |
| `ReloadSeconds` | 1.8 | 1.4 |

If Hard is too much, the first numbers to soften are `DamageScale`, `AimErrorDegrees` and `AlertDistance`.

### Two things to help the next round of testing

- **Route report.** When a raid ends, the server prints one line in the Output window, for example:
  `Cache Out bot routes this raid: 41 found, 6 found on a second try, 2 not found, 3 times stuck`
  If bots still struggle on a map, send me that line. A high "not found" or "stuck" number tells me where to look.
- **BotMode.** Select a bot under `Workspace > RaidBots` in the Explorer. Its `BotMode` attribute shows its current job (`Pursue`, `Fight`, `Hunt`, `Capture`, `Loot`, `Stalk`, `Search`, `Extract`, `Roam`) next to `BotStrategy`.

### Server authority

Everything is still decided on the server in [BotService.luau](../../src/server/BotService.luau) and [BotBrain.luau](../../src/server/BotBrain.luau). The only change outside the bot files is one line in [HealthService.luau](../../src/server/HealthService.luau): when a player's shot hurts a bot, the server leaves a note on that bot saying who shot it. Nothing new is trusted from a player's device.

## 2. Playtest

1. Play solo. Queue, wait 20 seconds, vote **Pompeii**.
2. **They come to you.** Stand still near your spawn for about 30 seconds. At least one bot (the hunter) should arrive, running, without long stops against walls on the way.
3. **They reach the cache.** In another Pompeii raid, go to the Golden Cache but do not take it. A bot should arrive and start capturing it. If it stands next to the pedestal doing nothing, tell me.
4. **Pursue.** Get a bot to see you, then go behind a building or wall and keep moving. The bot should keep coming to where you are now, not where you were. Its `BotMode` should read `Pursue`.
5. **Clear shot.** Stand behind a pillar or a short wall with a bot about 30 to 60 studs away on the other side. It should step sideways until it can see you and then open fire, instead of standing still or walking a long loop.
6. **Low cover.** Crouch behind something that hides your body but not your head. The bot should still shoot at you.
7. **Shot from far away.** Shoot a bot from well over 120 studs and then hide. It should turn and come for you.
8. **Carrier.** Take the cache and head for extraction. All bots should come after you at a run (26). Break line of sight: they should close in or step out to see you.
9. **Difficulty.** Fights should be clearly harder than last time: bots shoot sooner, miss less and hit harder. A straight one-on-one fight in the open should be losable.
10. Repeat steps 2, 4 and 5 once on **City** and once on **Forest** to check nothing got worse there.
11. After each raid, copy the `Cache Out bot routes this raid: ...` line from the Output window.
12. Check the Output window for red errors. There should be none from `BotService` or `BotBrain`. A yellow `Cache Out bot AI error (shown once)` line would mean a bug: send it to me.

## 3. Not verified in Studio

- **Whether Pompeii is actually fixed.** I could not watch bots on the real map. The causes above are what the code pointed to, and the route report will show whether routes are found now. If "not found" stays high, the map's walkable surfaces need looking at next.
- **Feeling the way round walls.** It only looks at chest height, a few steps ahead. A bot may still bump into a low crate or railing, and then relies on the jump and side step.
- **Hard balance.** The numbers are a first setting. Three Hard bots that all come for you inside 120 studs may be too much on the smaller maps. Lower `AlertDistance` first if so.

## What was checked, and how

| Check | Result |
| --- | --- |
| Test harness (`python tools/test_gameplay.py tools/luau/luau.exe`) | All 2939 checks passed (40 new ones for this batch) |
| Every script in `src` compiles | Yes, 142 files |
| `rojo build` | Succeeds |
| Bot behaviour in a real raid in Studio | **Not checked. Needs your playtest above.** |
