# Clutch extraction

An extraction already in progress can continue at 0:00. The carrier must remain on the valid extraction floor. Leaving, losing the cache, or disconnecting ends the raid with no winner. Normal extraction progress and rewards still apply; both sides can use their equipment during clutch.

If the carrier dies inside extraction at 0:00, clutch ends and the remaining players receive a fresh 20 seconds to recover the dropped cache. Death before zero, death outside extraction, and non-carrier deaths add no time. Another extraction can enter clutch when that recovery window runs out. The bonus is configured by `ClutchDeathBonus` in `src/shared/RoundConfig.luau`.

## Studio test

Stop Play, sync Rojo, and start a local server with four players. No map reimport, setup script, or new instance configuration is needed. Use Studio's **server** Command Bar for the commands below.

1. Queue all four players, select any available map, and wait for deployment to finish. Keep at least two players alive so extraction takes 20 seconds.
2. Collect the cache and begin extracting. While the extraction bar is filling, run:

   ```lua
   workspace:SetAttribute("RaidEndsAt", workspace:GetServerTimeNow() + 3)
   ```

3. Stay inside. At 0:00, confirm the clutch message appears for the carrier and opponents, the extraction bar continues, and weapons still work. Finish the hold: only the carrier wins and receives the cache; everyone returns to the lobby.
4. Repeat in a new raid. During clutch, walk off the valid extraction floor. Everyone should immediately lose, with no extraction reward and no progress-decay grace period.
5. Repeat again. Have an opponent kill the carrier inside extraction during clutch. For a deterministic death test, run:

   ```lua
   local carrier = game:GetService("Players"):GetPlayerByUserId(workspace:GetAttribute("RaidClutchCarrier"))
   carrier.Character:FindFirstChildOfClass("Humanoid").Health = 0
   ```

   Confirm the dead carrier loses, the cache drops, the clutch message disappears, and surviving players see 0:20 counting down. Recover the cache and try extracting again. If nobody starts extracting before the new deadline, everyone remaining loses.
6. In separate raids, verify ordinary timeout without an active extraction, carrier death before zero, and non-carrier death during clutch. None should add time. Leaving extraction before zero should retain the existing progress-decay behavior.

Automated coverage is in `tools/gameplay_cases.luau`; run `python tools/test_gameplay.py tools/luau/luau.exe`. This uses mocked Roblox services. Real multiplayer movement, death/drop events, and HUD presentation still need the Studio checks above.
