local tester = player(901)
tester:SetAttribute("InRound", true)
inventory.ResetForRound(tester)
inventory.AddPickup(tester, "Knife")
inventory.AddPickup(tester, "BalancedAR", 7)
inventory.Equip(tester, 1)
local accepted, replaced = inventory.AddPickup(tester, "Sniper", 3)
check(accepted and not replaced and inventory.GetData(tester).Inventory[4].Id == "Sniper",
    "A third gun fills a free slot without replacing the held pistol")
inventory.AddPickup(tester, "Deagle", 2)
accepted, replaced = inventory.AddPickup(tester, "Medkit")
check(accepted and replaced.Id == "Pistol" and inventory.GetEquippedWeapon(tester).Id == "Medkit",
    "A full bag can replace a selected gun with utility")
inventory.Equip(tester, 4)
inventory.Swap(tester, 4, 5)
accepted, replaced = inventory.AddPickup(tester, "HeartbeatSensor")
check(accepted and replaced.Id == "Sniper" and replaced.LoadedAmmo == 3 and inventory.GetData(tester).EquippedSlot == 5,
    "Full-bag replacement follows the equipped slot after sorting and preserves displaced ammunition")
local revision = inventory.GetData(tester).EquipRevision
inventory.GetData(tester).Medkit = { EndsAt = 10 }
accepted, replaced = inventory.AddPickup(tester, "Knife")
check(accepted and replaced.Id == "HeartbeatSensor" and inventory.GetEquippedWeapon(tester).Id == "Knife"
    and inventory.GetData(tester).EquipRevision == revision + 1 and not inventory.GetData(tester).Medkit,
    "Cross-category replacement cancels equipment use and invalidates stale requests")
inventory.DropEquipped(tester)
inventory.Equip(tester, 2)
inventory.Swap(tester, 2, 5)
check(inventory.GetData(tester).Inventory[2] == nil and inventory.GetData(tester).Inventory[5].Id == "Knife"
    and inventory.GetData(tester).EquippedSlot == 5, "Equipment moves into an empty fifth slot without renumbering")
local state = inventory.GetState(tester)
check(#state.Items == 5 and state.Items[2] == false and state.Items[5].Id == "Knife",
    "Remote snapshots preserve empty slots using explicit false entries")
for _, bad in {0, -1, 6, 1.5, math.huge, 0/0, "2"} do
    inventory.Swap(tester, 5, bad); inventory.Equip(tester, bad)
    check(inventory.GetData(tester).EquippedSlot == 5, "Malformed and out-of-range slot requests cannot move equipment")
end
for _, id in {"Knife", "Pistol", "Medkit"} do
    inventory.GetData(tester).Inventory = {}; inventory.GetData(tester).EquippedSlot = nil
    for slot = 1, 5 do check(inventory.AddPickup(tester, id), "Every slot accepts " .. id) end
    check(itemCount(inventory.GetData(tester).Inventory) == 5, "Five items of one category fit in the bag")
end

local collector = player(902)
inventory.SetupPlayer(collector)
inventory.SetExtractionItem(collector, table.clone(catalog.Items[42]))
local secured, unlockedOdds = inventory.SecureExtraction(collector)
check(secured and unlockedOdds == catalog.Items[42].RarityOdds, "First extraction reports only the new collection item's odds for its unlock animation")
inventory.SetExtractionItem(collector, table.clone(catalog.Items[42]))
secured, unlockedOdds = inventory.SecureExtraction(collector)
check(secured and unlockedOdds == nil and #storage.GetItems(collector) == 2, "Duplicate extraction saves the copy without showing a second unlock")
inventory.SetExtractionItem(collector, catalog.Coin)
secured, unlockedOdds = inventory.SecureExtraction(collector)
check(secured and not unlockedOdds, "A rebirth coin is awarded without a false numbered-item unlock")

local sensorUser, sensorRoot, sensorBody = raidPlayer(903)
local near, nearRoot, nearBody = raidPlayer(904)
local far, farRoot = raidPlayer(905)
local lobbyEnemy = raidPlayer(906)
sensorUser:SetAttribute("InRound", true); near:SetAttribute("InRound", true); far:SetAttribute("InRound", true)
sensorRoot.Position, nearRoot.Position, farRoot.Position = Vector3.zero, Vector3.new(0, 0, -30), Vector3.new(0, 0, -121)
services.Players.GetPlayers = function() return {sensorUser, near, far, lobbyEnemy} end
local sensor = modules.SensorService
check(sensor.Pulse(sensorUser, 100, 1) == nil, "Sensor remote rejects a player holding ordinary gear")
inventory.AddPickup(sensorUser, "HeartbeatSensor"); inventory.Equip(sensorUser, 2)
local pulse = sensor.Pulse(sensorUser, 100, 1)
check(pulse and #pulse.Targets == 1 and pulse.Targets[1].UserId == near.UserId,
    "Server sensor scan includes nearby enemies through cover but excludes self, lobby players and out-of-range players")
check(sensor.Pulse(sensorUser, 100.01, 2) == nil, "Sensor requests are rate-limited against floods")
inventory.Equip(sensorUser, 1); inventory.Equip(sensorUser, 2)
check(sensor.Pulse(sensorUser, 100.2, 2) ~= nil, "A new sensor hold can restart without a five-second cooldown")
nearBody.Health = 0
check(#sensor.Pulse(sensorUser, 105, 3).Targets == 0, "Dead enemies are absent from the next sensor pulse")
sensorBody.Health = 0
check(sensor.Pulse(sensorUser, 110, 4) == nil, "Dead players cannot request heartbeat scans")
sensorBody.Health = 150; sensorUser:SetAttribute("InRound", false)
check(sensor.Pulse(sensorUser, 110, 4) == nil, "Lobby players cannot request heartbeat scans")

local sweep = modules.ScanSweep
check(not sweep.Crossed(0, 0.3, 0.7) and sweep.Crossed(0.3, 0.8, 0.7), "Targets are revealed when the horizontal line reaches their height, not at pulse start")
check(not sweep.Crossed(1, 1, 1) and not sweep.Crossed(0, 1, -0.1), "Completed sweeps cannot reveal later entrants or positions outside the screen")
check(sweep.CircleWidth(0) == 0 and sweep.CircleWidth(1) == 0 and sweep.CircleWidth(0.5) == 1,
    "The minimap sweep follows the circle's full horizontal chord from top to bottom")

inventory.ResetForRound(actor); inventory.Equip(actor, 1)
victim.Health = 150; head.Name = "UpperTorso"; now += 10
services.Workspace.Raycast = function() return {Instance = head, Distance = 10, Position = Vector3.new(0, 0, -10)} end
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
local bodyHit
local function hitCount()
    local count = 0
    for _, event in networkEvents do
        if event.Action == "Hit" and event.Player == actor then count += 1; bodyHit = event.Value end
    end
    return count
end
local hits = hitCount()
check(bodyHit and not bodyHit.Headshot and victim.Health < 150, "Body damage sends the ordinary hit marker rather than a headshot marker")
now += 2; services.Workspace.Raycast = function() return nil end
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check(hitCount() == hits, "A missed shot never receives damage feedback")
now += 2; victim.TakeDamage = function() end
services.Workspace.Raycast = function() return {Instance = head, Distance = 10, Position = Vector3.new(0, 0, -10)} end
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check(hitCount() == hits, "Blocked damage such as spawn protection never reports a confirmed hit")

-- Run the real client scan lifecycle with a projected center target and a fake
-- viewport sink. Geometry rendering itself is checked in Studio.
local shown, clears, requests = {}, 0, 0
local display = setmetatable({ Active = false, NextPulse = 0, Panel = {}, Camera = {}, Line = {}, Label = {},
    Characters = {Clear = function() clears += 1; shown = {} end, Update = function(_, allowed) shown = allowed end},
    Remote = {FireServer = function() requests += 1 end}}, {__index = modules.SensorController})
local camera = {ViewportSize = Vector2.new(1000, 1000), FieldOfView = 85, CFrame = CFrame.new(),
    WorldToViewportPoint = function() return Vector3.new(500, 500, 1) end}
nearBody.Health = 150
services.Players.GetPlayerByUserId = function(_, id) return id == near.UserId and near or nil end
display:SetActive(true)
display:Update(camera)
check(requests == 1 and next(shown) == nil, "Holding the sensor requests a scan without prematurely revealing players")
display:Receive({RequestId = display.RequestId, StartedAt = now, Targets = {{UserId = near.UserId, Position = nearRoot.Position}}})
display:Update(camera)
check(next(shown) == nil, "Receiving authorized targets leaves them hidden until the line reaches them")
now += modules.SensorConfig.SweepDuration * 0.6
display:Update(camera)
check(shown[near.UserId] == true, "The actual sensor controller reveals the center target as its sweep crosses")
now += modules.SensorConfig.RevealDuration + 0.01
display:Update(camera)
check(next(shown) == nil, "The actual sensor controller removes expired silhouettes")
display:SetActive(false)
display:Receive({RequestId = display.RequestId, StartedAt = now, Targets = {{UserId = near.UserId, Position = nearRoot.Position}}})
check(not display.Panel.Visible and display.StartedAt == nil and #display.Targets == 0 and clears >= 2,
    "Releasing the sensor clears its viewport and rejects late scan responses")
display:SetActive(true)
display:Update(camera)
check(requests == 2 and display.Previous <= 0, "Reholding the sensor immediately restarts the local sweep and requests fresh targets")
