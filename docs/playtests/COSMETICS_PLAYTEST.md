# Cosmetics playtest

Every one of the 200 odds-denominated catalog entries is now a named, wearable cosmetic. Extract a Golden Cache, open **Customize** in the lobby, and wear what you own. Other players see it in the lobby and in raids.

## What exists

- **200 items = 20 finishes x 10 styles.** Catalog entry `i` uses finish `ceil(i / 10)` and style `((i - 1) mod 10) + 1`, so rarer odds always mean a rarer finish. Odds, the Rebirth Coin roll, the Void tail and the secret entries (183-200) are unchanged.
- **Styles and slots:** Visor and Mask (Face); Helm, Horns, Halo and Crown (Headwear); Cape, Jetpack, Blades and Wings (Back). One item per slot, three worn at once.
- **Finishes, common to rare:** Scrap, Canvas, Timber, Slate, Iron, Copper, Cobalt, Jade, Crimson, Chrome, Amethyst, Golden, Frost, Ember, Toxic, Plasma, Prism, Solar, Void, Singularity. Amethyst and above glow; Golden and above add particles; Solar, Void and Singularity back items leave a trail.
- **Rarity bands** by finish tier: Common 1-4, Uncommon 5-8, Rare 9-11, Epic 12-14, Legendary 15-17, Mythic 18-20.
- Items are built from native parts (`src/shared/CosmeticModels.luau`), like the weapon models. There is nothing to upload or import.

Tuning lives in `src/shared/CosmeticConfig.luau` (names, colors, materials, glow, particles, rarity bands) and `src/shared/CosmeticModels.luau` (shapes).

## Rules the server enforces

- The client only sends `LobbyRequest` actions `EquipCosmetic` (catalog index) and `UnequipCosmetic` (slot). `CosmeticService` checks ownership against server storage and rejects malformed input.
- The saved selection is `Progression.Cosmetics = { Head, Face, Back }` inside the existing version 3 account. Older accounts load with nothing equipped. No store name or version changed.
- What a player wears is the part of their selection they still own. Listing or selling the only copy takes it off; getting it back puts it on again. Duplicates keep it equipped.
- Equipping is lobby only (the existing `LobbyRequest` guard). Worn parts are welded to the head or upper torso, are massless, and have `CanCollide`, `CanTouch` and `CanQuery` off, so they never block movement, bullets or melee.
- Cosmetics come off on death and return on the next character.

## Manual Studio steps

None beyond a normal Rojo sync. No new assets, models or markers.

1. Stop Play. Run `rojo serve default.project.json --port 34872`, connect the Studio Rojo plugin, sync.
2. Confirm these exist after sync: `ReplicatedStorage.Shared.CosmeticConfig`, `ReplicatedStorage.Shared.CosmeticModels`, `ServerScriptService.Server.CosmeticService`, `ServerScriptService.Server.PlayerListStats`.

## Single-client test (about five minutes)

1. Press Play. In the lobby click **Customize**. With no items you should see three empty slots and "No cosmetics yet".
2. Close it. Click **Gear**, then the **Notebook** tab. Entries now read `#001 / Scrap Visor / Common / 1 in 2`. Secret entries still read `SECRET ENTRY`.
3. In the Studio-only test row at the top of the Notebook, leave the box blank and click **Grant cosmetics**. The message names three test items (one per slot). These are temporary test rewards and are not saved.
4. Type a catalog number in the box and click **Grant cosmetics** again to get a specific item. Good ones to look at: `140` Ember Wings, `137` Ember Halo, `189` Void Crown, `200` Singularity Wings, `176` Solar Jetpack, `1` Scrap Visor.
5. Close Gear. Open **Customize**. Each owned item has a 3D preview, rarity, odds and a **Wear** button. Click **Wear** on one item per slot.
6. Close the menu. Hold right mouse and orbit the lobby camera. Check that:
   - headwear sits on the head, face items on the front of the face, back items on the back;
   - nothing floats at the map origin or falls through the floor;
   - glowing finishes glow and high tiers emit particles.
7. Open Customize again. The top row shows what you are wearing. Click **Take off** on one slot and confirm it disappears from your character.
8. Walk onto the purple **CUSTOMIZE** pad in the lobby. The menu opens once. Close it while still standing there; it must not reopen until you walk away and come back.
9. Click **Range**. In first person your own cosmetics must be invisible, including glow and particles. Press **T** for third person and confirm they reappear. Shoot a bot to confirm nothing changed in combat.
10. Reset your character (Esc > Reset). The cosmetics vanish with the body and are back after respawn.
11. Check the player list (top right): Level, Wins and Rarest columns. Rarest shows the best odds you own, for example `1 in 19740`.
12. Gear > Notebook > **Reset test**. The test items and their cosmetics are removed.

## Four-client test

Start a local server with four players.

1. Give each client different test cosmetics (steps 3-5). Each player must see everyone else's cosmetics in the lobby.
2. Queue all four, vote, deploy. Cosmetics stay on through the countdown and the raid.
3. Shoot a player through their wings, cape or halo. Hits must register on the body exactly as before, and shots that only pass through a cosmetic must not count.
4. Kill a player. Their cosmetics disappear with the body; no loose parts are left on the ground.
5. Extract the cache. The result screen names the item, for example `You extracted Scrap Visor (1 in 2)`, and says to wear it from Customize. The ground cache label and the pickup prompt show the same name and odds.
6. Back in the lobby the winner opens Customize and wears the new item.
7. Market: the winner lists the item they are wearing (Market > Sell). It comes off their character. Cancel the listing; it goes back on without another click.
8. AWP scope and Heartbeat Sensor: other players still render correctly through both.

## Published test place

Session-only Studio accounts do not exercise DataStores. In a published **test** experience with ordinary accounts:

1. Extract an item, wear it, leave, rejoin. The look must still be equipped.
2. Sell a worn item to a second account. It leaves the seller's character and the buyer can wear it.

## Verification that was actually run

- `python tools/test_gameplay.py tools/luau/luau.exe`: all 3,000 mocked checks pass (2,954 existing plus 46 in `tools/cosmetic_cases.luau`).
- Luau compile of every changed script, and `rojo build default.project.json`.
- An offline render of all ten shapes from the real part data, to confirm placement on the head and torso.

Not run: anything in Roblox Studio. Rendering, welding on a live R15 rig, particles, replication to other clients, the player list and DataStore persistence all need the steps above.
