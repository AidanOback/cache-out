# Bots, loot pickup and map surface fixes playtest

This batch: the game is playable alone (bots fill the raid), chest loot and drops are easy to pick up, and the Customize page confusion is explained.

**Second pass (same day), after the first Studio playtest:**

- Fixed being stuck on "DEPLOYING" at your spawn in bot raids (section 1, "The Deploying freeze").
- The 20 second bot timer is now per player (section 1, "Rules").
- The Golden Cache shows the real reward spinning instead of a cube (section 4).
- The floor arrow trail is replaced by one on-screen arrow to extraction (section 5).
- The Abandoned Subway and Backrooms maps are removed (section 3).

## Read this first: why Customize said "coming soon"

The Customize page and all 200 wearable cosmetics were already built. Studio was showing old code because **Rojo was not connected**, so nothing written today had reached Studio.

1. Rojo is serving the project on port **34872** (started from this session). If it is not running, start it:
   `rojo serve default.project.json --port 34872`
2. In Studio: **Plugins > Rojo > Connect** (address `localhost`, port `34872`). Accept the sync.
3. Press Play. The lobby's **Customize** button (and the purple pad) now opens the real page.

Every other change below also needs this connection before it shows up in Studio.

## 1. AI bots and queue fill

### Rules

- The queue still starts immediately with 4 players.
- **Every player has their own 20 second timer**, started when that player joins the queue. Leaving the queue and joining again starts it from zero.
- When any queued player's 20 seconds run out and the queue is still short, the raid starts with everyone queued at that moment and **bots take the empty spawns, up to 4 total**. So 1 player gets 3 bots, 2 get 2, 3 get 1. Players who queued later go into that same raid rather than being left behind for a whole raid (there is one arena).
- Only the players going into that raid see **"Bots join in Ns"** in their lobby status. Players who are not queued see nothing, and the queue sign no longer shows a countdown.
- A raid filled by bots is not cancelled if a player leaves during the countdown. When no player is left in the raid, the bots are removed.

### The Deploying freeze (fixed)

Studio's log showed `Unable to assign property C0. Property is read only` in `BotRig`, line 93, each time a bot raid started. Current Roblox avatar rigs do not let a script change the shoulder joint, so posing the bot's arm raised an error. That error stopped the raid setup after you had already been locked at your spawn, so the countdown never started.

- Bots on those rigs now carry their weapon in front of the chest instead of in a raised hand.
- A bot that fails to spawn for any reason is skipped with a warning in the Output. It can no longer stop the countdown.
- A bot whose AI raises an error no longer stops the other bots; the error is printed once.

### What bots do

> **Updated since this guide was written.** Bots no longer fight each other, each bot now follows its own plan, and they all hunt whoever holds the cache. See [BOT_STRATEGY_CLEANUP_PLAYTEST.md](BOT_STRATEGY_CLEANUP_PLAYTEST.md). The points below about shooting, health and extracting still apply.

- ~~Free-for-all: they fight players and each other.~~
- They react after 0.45-0.9 s, fire in short bursts, miss on purpose (about 3 degrees of aim error, more against moving targets), reload, strafe inside their preferred range, close in when far and back off when too close.
- They lose you behind cover, search where they last saw you for 3 s, then wander between chests, spawns and the objective.
- After a wait that depends on its plan (6 to 70 s), each bot starts going for the Golden Cache. It needs the same 5 s hold as a player, and extraction is revealed to everyone when it takes it.
- A bot carrying the cache walks to extraction and needs the same 20 s hold. **If a bot extracts, every player loses the raid** ("Name (Bot) extracted. Raid lost."). You see the same extraction alert as for a player carrier.
- Killing a bot drops its weapon (and the cache if it was carrying) and counts toward your saved **Kills**.
- Bots have 150 health, deal 60% weapon damage and fire at 65% of the weapon's rate.

### Server authority

Bots run entirely on the server ([BotService.luau](../../src/server/BotService.luau)). Their shots are server raycasts and their damage goes through the existing `HealthService.Damage`. Clients only draw the tracers. Player damage to bots goes through the existing server weapon checks; nothing new is trusted from the client.

### Tuning

> The aim, reaction and damage numbers below are from this batch. They are now set by the difficulty level: see [BOT_HARD_NAVIGATION_PLAYTEST.md](BOT_HARD_NAVIGATION_PLAYTEST.md).

Everything is in [BotConfig.luau](../../src/shared/BotConfig.luau). The ones you are most likely to touch:

| Setting | Default | Effect |
| --- | --- | --- |
| `Enabled` | `true` | `false` turns bots off and restores "wait for 4 players" |
| `FillAfterSeconds` | `20` | Queue wait before bots fill |
| `AimErrorDegrees` | `3.2` | Higher = worse aim |
| `ReactionSeconds` | `{0.45, 0.9}` | Delay before the first shot |
| `DamageScale` / `FireRateScale` | `0.6` / `0.65` | How hard bots hit |
| `MaxHealth` | `150` | Bot health |
| `Strategies` | Rusher, Hunter, Looter | Each plan's wait before the bot goes for the cache |
| `CanCapture` | `true` | `false` = bots only fight, never take the cache |
| `KillsCount` | `true` | Whether bot kills add to the Kills stat |

### Playtest

1. Play solo in Studio. Walk onto a queue pad. Expect "Bots join in 20s" counting down. Leave the queue and rejoin: the count restarts at 20.
2. At 0 the map vote / deployment starts as normal with you and three bots named like "Pike (Bot)".
3. Expect "RAID STARTS IN 5" and then to be released. You must not stay on "DEPLOYING". During the countdown, bots stand frozen at their spawns and cannot be hurt.
4. When the raid starts, check the alive count shows 4.
5. Find a bot. Expect it to turn toward you, pause briefly, then fire bursts with visible tracers. You should take damage, but not instantly die.
6. Break line of sight. Expect it to come to where it last saw you, then wander off.
7. Kill a bot. Expect: alive count drops, its weapon lies on the ground and can be picked up, your Kills stat goes up by one.
8. Wait near the Golden Cache for about a minute without taking it. Expect a bot to come and hold it, then the extraction alert with the bot's name.
9. Kill the carrier. Expect the cache to drop where it died; you can take it.
10. Let a bot finish extracting once. Expect to be returned to the lobby with "... extracted. Raid lost."
11. Two-player test (Studio "Test > Start" with 2 players): player 1 queues, player 2 queues about 10 s later. Before player 2 queues, player 2 sees no bot countdown. Both go into the raid when player 1's 20 s end, with 2 bots.
12. Heartbeat sensor: bots should show up on it like players.

### Things to watch for in Studio (not verified here)

- **Bot bodies.** Bots use a plain blocky R15 body built by Roblox. If Roblox cannot build it (offline Studio), the Output shows a warning and bots use a simple block body instead. They still work.
- **Pathfinding on imported maps.** Bots use Roblox pathfinding over each map's own collision. If a bot gets stuck on a specific spot, it hops and re-plans after 1.6 s; tell me the map and spot if one stays stuck.
- **Gun position** in the bot's hand may need a small offset tweak (`Rig.Arm` in [BotRig.luau](../../src/server/BotRig.luau)).

## 2. Chest loot and pickups

- **Chest loot sits on top of the opened chest**, spread in a row, instead of being placed on the ground around it. It can no longer end up inside the floor, a wall or a neighbouring prop.
- **Death drops are scattered in a ring** around the body, each spot checked against walls and floor, instead of stacked on one point.
- **Picking up is more forgiving:**
  - the crosshair only has to be near an item (48 px instead of 18 px);
  - if you are standing within 8 studs and roughly facing an item, it is selected even when the crosshair is off;
  - an opened chest no longer blocks the crosshair from the loot on it;
  - an item slightly sunk into a surface (within 1.5 studs) can still be picked up. The server applies the same tolerance, so the client and server agree.
- Item name cards are always visible on ground items.

Tunables: `PickupFocusPixels`, `PickupAssistDistance`, `PickupOcclusionTolerance`, `DropScatterRadius` in [ItemConfig.luau](../../src/shared/ItemConfig.luau); `LootDisplayHeight` in [ChestConfig.luau](../../src/shared/ChestConfig.luau).

### Playtest

1. Open several chests on each map, including ones against walls and on slopes. Loot should sit on the chest lid, fully visible.
2. Look roughly at an item from a few studs away and press the pickup key. It should pick up without pixel-perfect aim.
3. Die (or kill a bot) while holding several items. They should land around the body, not inside each other or the floor.

## 3. Abandoned Subway and Backrooms removed

Both maps are out of the game. The map pool is now Forest, City and Pompeii (Castle is listed but its model is not in the place, as before).

- Removed from the map list ([MapConfig.luau](../../src/shared/MapConfig.luau)) and from the vote screen.
- Their server code and collision data (2.5 MB) moved out of the game to `assets/retired_maps/`, in case you ever want them back.
- The imported models are still inside your Studio place file. The server deletes any model whose name starts with `Backrooms` or `Abandoned_Subway` when it starts (`RetiredModels` in MapConfig), so they never load or render in play.

### Manual Studio step (recommended)

In the Explorer, delete the `Backrooms` and `Abandoned_Subway` models from Workspace and save the place. The game works without doing this, but it makes the place smaller and faster to open.

### Playtest

1. Start a raid and check the vote screen: no Subway or Backrooms card.
2. The Output line `Cache Out map pool` should list only `Forest2, City1, Pompeii`.

## 4. Golden Cache shows the real reward

The cache used to be a spinning gold cube. It now shows what is inside it, spinning in place:

- a wearable item: the item's own model, with its glow and particles;
- a Rebirth Coin: a gold coin;
- the Void: a dark orb with a purple core.

The capture rules, hold time and pickup target are unchanged. Size is `ExtractionDisplaySize` in [ItemConfig.luau](../../src/shared/ItemConfig.luau).

### Playtest

1. Go to the cache in a raid. Expect the item named on the HUD, spinning, not a cube.
2. Capture it, die (or kill a bot carrier): the dropped cache shows the same item.
3. Studio: use the force Rebirth Coin test option and check the coin.

## 5. One arrow to extraction

The trail of floor arrows is gone. Instead:

- Nothing is shown until the cache has been taken (that is when extraction gets its outline).
- After that, if you are **not looking toward extraction**, one gold arrow appears on a ring around the crosshair, on the side extraction is on, labelled EXTRACTION. Behind you, it sits at the bottom pointing down.
- It disappears as soon as you turn to within 25 degrees of extraction, and when you are within 14 studs of it.
- The existing "Tips / guides" setting still turns it off.

Before the cache is taken there is no arrow at all now, including toward the cache. Angles and size are in [GuideConfig.luau](../../src/shared/GuideConfig.luau) (`LookAwayDegrees`, `FacingDegrees`, `ArrowRadius`, `ArrowSize`).

### Playtest

1. Start a raid. No arrows anywhere.
2. Take the cache (or let a bot take it). Turn away from extraction: the arrow appears and points back toward it. Turn toward it: the arrow goes away and you see the outline.

## What was verified

- Automated harness: **all 2,776 gameplay checks pass**. The count is lower than before because the Subway and Backrooms checks were removed with the maps. Covered: per-player queue timers, a full bot-filled raid through the real round logic (countdown freeze, kills, drops, bot extraction ending the raid, cleanup), a raid whose bots all fail to spawn (countdown still starts and releases the player), arming a rig with locked joints, bot behaviour against mocked physics, the reward models, the extraction arrow's angle rules, and the retired-map cleanup.
- All 139 scripts compile and `rojo build` succeeds.
- The Deploying freeze was diagnosed from your Studio log, not guessed. The fix itself has **not been run in Roblox Studio**. Bot bodies and animation, real pathfinding on the maps, the spinning reward, the arrow and how loot looks on the chests still need your eyes.
