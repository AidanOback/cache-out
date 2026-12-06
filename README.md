# Cache Out

Cache Out is a first-person extraction shooter for Roblox. Four raiders drop into an arena, fight over one Golden Cache, and try to carry it to the extraction zone. Whoever extracts keeps what was inside: one of 200 wearable cosmetics, a Rebirth Coin, or nothing at all.

If fewer than four players are queued, computer-controlled raiders ("bots") fill the empty places, so the game can be played alone.

## What is in the game

- **Menus:** a title screen, a How To Play screen (press P at any time), and a result screen that says YOU WIN or YOU LOSE.
- **Raids:** vote for a map (Forest, City or Pompeii) and on whether sniper rifles are allowed, loot chests, capture the Golden Cache, and hold the extraction zone.
- **Gunplay and movement:** nine guns with their own recoil patterns, aiming down sights, first and third person, sprinting, sliding and crouching.
- **Kill and assist buffs:** a kill or an assist gives health back and a short speed boost.
- **Progression:** levels unlock guns and gun attachments. The player list shows each player's rarest extraction.
- **Bots:** three different plans (rush the cache, hunt players, loot chests). They chase a player who comes close or shoots them, step out to get a clear shot, and all turn on whoever carries the cache. They play on Hard by default.
- **Lobby:** a shooting range, a marketplace, 200 wearable cosmetics and weekly events.

Built with Roblox Studio, Luau and [Rojo](https://rojo.space).

## Folder layout

| Folder | What is in it |
| --- | --- |
| `src/server` | Code that runs on the Roblox server. It decides everything that matters: damage, loot, inventories, extraction, rewards and saved data. |
| `src/client` | Code that runs on each player's device: controls, camera, menus and on-screen effects. |
| `src/shared` | Settings and rules used by both sides. Every tunable number (weapon damage, raid length, bot skill and so on) lives in a `...Config.luau` file here. |
| `src/character` | One empty script that switches off Roblox's default health regeneration. |
| `tools` | The test harness and the scripts that prepare imported 3D maps. |
| `assets` | Source 3D models, plus `retired_maps` and `retired_code` for things that were removed from the game. |
| `docs/playtests` | Step-by-step playtest guides, one per feature batch. |

Every code file starts with a short comment that says what it does, and each function has a one-line description.

## Running the game

1. Install Rojo 7.7.0 (the version is pinned in `aftman.toml`).
2. Start the sync server from this folder:

   ```
   rojo serve default.project.json --port 34872
   ```

3. Open the place in Roblox Studio, then **Plugins > Rojo > Connect** (`localhost`, port `34872`).
4. Press Play.

Studio only shows new code while Rojo is connected. If something looks out of date, check the connection first, then stop and restart Play.

To keep saved data between Studio sessions, turn on **Game Settings > Security > Enable Studio Access to API Services**. Without it the game still runs, but nothing is saved.

## Running the tests

The harness runs the game's rules outside Roblox, with stand-ins for the Roblox services:

```
python tools/test_gameplay.py tools/luau/luau.exe
```

It ends with `All N gameplay checks passed.` when everything is fine. These tests cover the rules and logic. They cannot show how something looks or feels, so changes still need a playtest in Studio.

## Where to change things

| To change | Edit |
| --- | --- |
| Weapon damage, fire rate, magazine size | `src/shared/WeaponConfig.luau` |
| Raid length, capture time, extraction time, the sniper vote | `src/shared/RoundConfig.luau` |
| Kill and assist rewards | `src/shared/BuffConfig.luau` |
| Gun attachments and their unlock levels | `src/shared/AttachmentConfig.luau` |
| Bot difficulty (`Difficulty = "Hard"` or `"Normal"`), bot plans, how soon bots fill a queue | `src/shared/BotConfig.luau` |
| Chest count and contents | `src/shared/ChestConfig.luau` |
| Movement and sliding | `src/shared/MovementConfig.luau` |
| Weekly events | `src/shared/EventConfig.luau` |
| Which maps exist | `src/shared/MapConfig.luau` |
| Cosmetic styles and finishes | `src/shared/CosmeticConfig.luau` |

## Project rules

`AGENTS.md` holds the development rules for this project. The short version: the server is in charge of anything that affects the outcome of a raid or a player's saved data, and the client only handles input, the camera and visuals.
