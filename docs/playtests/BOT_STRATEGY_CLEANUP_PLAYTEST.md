# Bot strategy, comments and cleanup playtest

This batch changes how bots behave, adds plain-language comments to all game code, and tidies the project. Nothing about player weapons, movement, loot or saving was changed.

Before testing: make sure Rojo is connected (see the [README](../../README.md)), then stop and restart Play so Studio picks up the new code.

## 1. What bots do now

### Each bot has its own plan

Every bot in a raid gets a different plan, so three bots do three different things:

| Plan | What it does | Goes for the cache after |
| --- | --- | --- |
| **Rusher** | Heads for the Golden Cache almost straight away. | 6 to 12 seconds |
| **Hunter** | Walks toward the nearest player and fights them. | 45 to 70 seconds, if it is still there |
| **Looter** | Opens up to 3 chests. If a chest has a better gun, it takes it and leaves its old one. | 35 to 55 seconds |

You can see which plan a bot has in Studio: select the bot under `Workspace > RaidBots` and look at its `BotStrategy` attribute.

### Bots do not fight each other

Bots ignore other bots and do not hurt them, even with a stray shot. The one exception is the Golden Cache: a bot that is carrying it is hunted by the other bots, and it shoots back.

To go back to a free-for-all, set `BotsFightEachOther = true` in [BotConfig.luau](../../src/shared/BotConfig.luau).

### Everyone hunts the carrier

The moment anyone picks up the Golden Cache (you or a bot), every other bot drops its plan and goes after the carrier:

- They move faster while hunting (21, against a normal 16. You walk at 18 and sprint at 28).
- They know where the carrier is, even out of sight. This matches the radar that players get once the cache is taken.
- If they see other enemies on the way, they still prefer to shoot the carrier.
- A bot that can reach extraction clearly sooner than the carrier goes there and waits, instead of chasing from behind.
- When the carrier is killed and the cache drops, bots go back to their own plans.

### Getting around

- When the place a bot wants to reach is close, on the same level and has nothing in the way, it runs straight there instead of following a winding route.
- For longer trips it still uses Roblox pathfinding, and it asks for a new route often while chasing something that moves.
- A bot that stops moving for 1.6 seconds hops and plans a new route.

Shooting is unchanged from the last batch.

### Server authority

All of this runs on the server in [BotService.luau](../../src/server/BotService.luau) and [BotBrain.luau](../../src/server/BotBrain.luau). Bots open chests through the same `ChestService` that players use, and their damage still goes through `HealthService.Damage`. Nothing new is trusted from a player's device.

### Tuning

> The speeds and skill numbers below are from this batch. They are now set by the difficulty level: see [BOT_HARD_NAVIGATION_PLAYTEST.md](BOT_HARD_NAVIGATION_PLAYTEST.md).

All in [BotConfig.luau](../../src/shared/BotConfig.luau):

| Setting | Default | Effect |
| --- | --- | --- |
| `BotsFightEachOther` | `false` | `true` brings back bots shooting each other |
| `Strategies` | Rusher, Hunter, Looter | Each plan's wait before going for the cache, and the looter's chest limit |
| `HuntWalkSpeed` | `21` | How fast bots move while chasing the carrier |
| `HuntRange` | `{6, 22}` | How close they push in once they can see the carrier |
| `InterceptLead` | `30` | How big a head start (in studs) a bot needs before it waits at extraction |
| `LootableWeapons` | most guns | Which guns a looter may swap to |
| `DirectRunDistance` | `45` | How close a goal must be for a straight run |

If the hunt feels too hard, lower `HuntWalkSpeed` first. If it feels too easy, raise it toward 26.

### Playtest

1. Play solo. Queue, wait 20 seconds, and go into a raid with three bots.
2. **Plans.** Do not touch the cache. Watch the bots for the first 15 seconds:
   - one should go more or less straight to the Golden Cache and start capturing it;
   - one should come toward you;
   - one should walk to a chest, stand at it for about a second, and open it. Its loot appears on the lid. If the chest had a better gun, the bot's old gun is left on the chest in its place.
3. **No bot-on-bot fighting.** Find two bots near each other before the cache is taken. They should not shoot each other. The alive count should only drop when you kill a bot or a carrier bot is killed.
4. **Bots hunt a bot carrier.** Let the rusher take the cache. The other two bots should turn and go after it, and you should hear and see them shooting it. It shoots back.
5. **Bots hunt you.** Start a new raid and take the cache yourself. Within a second or two, every bot should stop what it is doing and come for you, clearly faster than before. Break line of sight: they should keep coming, not wander off.
6. **Cut-off.** Take the cache while a bot is much closer to extraction than you are. That bot should head to extraction and meet you there.
7. **Reset.** Drop out of sight and get killed while carrying (or drop the cache by dying). Once nobody holds it, bots should go back to their own plans.
8. **Straight runs.** In an open area, a bot going for something nearby should run straight at it, not zigzag.
9. Check the Output window for red errors during the raid. There should be none from `BotService`, `BotBrain` or `BotRig`.

### Things to watch for (not verified in Studio)

- **Straight runs on uneven ground.** The straight-line check needs clear space and floor along the way. On stairs or ramps a bot should fall back to pathfinding. Tell me if one walks into a railing or off a ledge.
- **Chest opening on the city map.** Indoor chests are reached by pathfinding. A bot gives up on a chest it cannot reach after 25 seconds and tries another.
- **Hunt speed.** 21 is a first guess. It should feel like pressure, not like being run down.

## 2. Comments on all code

Every file in `src` now starts with a short description of what it does, and each function has a one-line description in plain words. Older comments that used technical shorthand were rewritten to be readable by someone who does not program.

Only comments changed in this step. A check that strips the comments out of every file and compares the remaining code against a copy taken beforehand passed for all 137 files.

Nothing to playtest here.

## 3. Cleanup

- The old floor-arrow route code (replaced by the on-screen arrow) moved out of the game to `assets/retired_code/`.
- Build scripts and logs for the removed Backrooms and Subway maps moved from `tools/` to `assets/retired_maps/tools/`.
- All playtest guides moved from the project root to `docs/playtests/`.
- A [README](../../README.md) at the project root explains the layout, how to run the game and the tests, and where each kind of setting lives.
- `.gitignore` now skips Blender autosave copies (`*.blend1`), Python caches and tool logs.

### Manual Studio step (optional, unchanged from last time)

Delete the `Backrooms` and `Abandoned_Subway` models from Workspace in the Explorer and save the place. The game already removes them when it starts, but deleting them makes the place file smaller.

## What was checked, and how

| Check | Result |
| --- | --- |
| Test harness (`python tools/test_gameplay.py tools/luau/luau.exe`) | All 2769 checks passed |
| Every script in `src` compiles | Yes |
| `rojo build` | Succeeds |
| Comment pass changed code | No (137 files compared) |
| Bot behaviour in a real raid in Studio | **Not checked. Needs your playtest above.** |
