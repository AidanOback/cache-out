
local storage, inventory = modules.StorageService, modules.InventoryStore
local p = player(1)
database.Player_1 = {Version = 1, Items = {record("old-common", 2), record("old-legendary", 1806)}}
inventory.SetupPlayer(p)
storage.Save(p)
local lobby = inventory.GetState(p)
check(#lobby.Items == 0 and lobby.EquippedSlot == nil and #lobby.SecuredCosmetics == 2, "Lobby exposes storage separately from carried inventory")
check(lobby.SecuredCosmetics[1].RarityOdds == 1806, "Storage sorts rarest first")
p:SetAttribute("InRound", true)
inventory.ResetForRound(p)
local field = inventory.GetState(p)
check(#field.SecuredCosmetics == 0 and itemCount(field.Items) == 1 and #field.Items == 5, "Raid exposes carried gear and hides storage")
check(field.InfiniteAmmo == true,
    "New raid explicitly provides infinite ammunition reserves")
check(field.Items[1].Id == "Pistol" and field.EquippedSlot == 1, "Raid starter pistol spawns equipped in slot one")
inventory.Swap(p, 1, 2); inventory.Equip(p, 1)
inventory.Swap(p, 1, 9)
inventory.Equip(p, 9)
check(itemCount(inventory.GetData(p).Inventory) == 1 and inventory.GetData(p).Inventory[1] == nil
    and inventory.GetData(p).EquippedSlot == 1 and inventory.GetEquippedWeapon(p).Id == "Fist",
    "Invalid slots cannot equip; an empty selected slot supplies fists without carrying an item")
inventory.Equip(p, 2)
inventory.Swap(p, 2, 1)
check(inventory.GetData(p).Inventory[1].Id == "Pistol" and inventory.GetData(p).EquippedSlot == 1,
    "Moving occupied gear to an empty slot preserves its selection")
inventory.Swap(p, 1, 2)
inventory.AddPickup(p, "Knife")
inventory.AddPickup(p, "Pistol")
inventory.Equip(p, 2)
inventory.DropEquipped(p)
check(itemCount(inventory.GetData(p).Inventory) == 2 and inventory.GetData(p).Inventory[3].Id == "Pistol"
    and inventory.GetData(p).Inventory[2] == nil, "Dropping a middle item preserves all other slot positions")
inventory.Swap(p, 3, 2)
inventory.Equip(p, 2)
inventory.ConsumeRound(p)
inventory.Reload(p, now)
inventory.FinishReload(p, now + 1)
check(inventory.GetData(p).Inventory[2].LoadedAmmo == 12 and inventory.GetData(p).Ammo.Light == 48,
    "Reload refills the magazine without consuming infinite reserves")
check(not inventory.AddPickup(p, "LightAmmo"), "Ammo is no longer a collectible item")
inventory.AddPickup(p, "Pistol")
inventory.AddPickup(p, "Medkit")
inventory.AddPickup(p, "Medkit")
check(inventory.AddPickup(p, "Pistol") and inventory.AddPickup(p, "Medkit") and itemCount(inventory.GetData(p).Inventory) == 5,
    "Full inventory pickups replace selected gear without exceeding the five-slot limit")
inventory.SetExtractionItem(p, {DisplayName = "Golden Cache", RarityOdds = 43})
check(inventory.SecureExtraction(p) and not inventory.SecureExtraction(p), "One extraction cannot award the same carried item twice")
p:SetAttribute("InRound", false)
storage.Save(p)
check(#database.Player_1.Items == 3 and inventory.GetState(p).SecuredCosmetics[2].RarityOdds == 43,
    "Extraction appends and persists the cache in rarity order")
storage.Award(p, record("ignored-client-id", 7))
failAfterWrite = true
storage.Save(p)
check(p:GetAttribute("StorageStatus") == "Retrying", "Unconfirmed saves report retrying rather than saved")
failAfterWrite = false
storage.Save(p)
check(#database.Player_1.Items == 4, "Retry after committed write does not duplicate a reward")
table.insert(database.Player_1.Items, record("other-server", 3))
storage.Award(p, record("unused", 2))
storage.Save(p)
check(#database.Player_1.Items == 6, "Concurrent server additions survive UpdateAsync merge")
inventory.ResetForRound(p)
inventory.SetExtractionItem(p, {DisplayName = "Golden Cache", RarityOdds = 1806})
local items, dropped = inventory.DrainOnDeath(p)
check(#items == 1 and dropped.RarityOdds == 1806 and #storage.GetItems(p) == 6,
    "Death drops carried gear/objective without awarding storage")
local reconnect = player(1)
storage.SetupPlayer(reconnect)
storage.Save(reconnect)
check(#storage.GetItems(reconnect) == 6, "A new player session reloads extracted items")
local outage = player(2)
database.Player_2 = {Version = 1, Items = {record("existing", 43)}}
failRead = true
storage.SetupPlayer(outage)
storage.Save(outage)
storage.Award(outage, record("unused", 7))
failRead = false
storage.Save(outage)
check(#database.Player_2.Items == 2, "Award after failed load preserves previously saved items")
local corrupt = player(3)
database.Player_3 = {Version = 99, Items = {}}
storage.SetupPlayer(corrupt)
storage.Award(corrupt, record("unused", 2))
storage.Save(corrupt)
check(database.Player_3.Version == 99 and corrupt:GetAttribute("StorageStatus") == "Retrying",
    "Unknown save format is not silently overwritten")
services.RunService.IsStudio = function() return true end
local studio = player(-1)
storage.SetupPlayer(studio)
storage.Award(studio, record("unused", 2))
storage.Save(studio)
check(studio:GetAttribute("StorageStatus") == "SessionOnly" and database["Player_-1"] == nil,
    "Local multiplayer test accounts never write permanent data")
local function transformedSpawns(tx, ty, tz, angle, scale)
    local result = {}
    for _, pair in {{25.8, 0}, {0, 25.8}, {-25.8, 0}, {0, -25.8}} do
        table.insert(result, Vector3.new(tx + scale * (pair[1] * math.cos(angle) - pair[2] * math.sin(angle)),
            ty, tz + scale * (pair[1] * math.sin(angle) + pair[2] * math.cos(angle))))
    end
    return result
end
local layout = modules.ArenaLayout
local bounds = layout.FromSpawns(transformedSpawns(500, 17, -300, math.pi / 4, 1), modules.RoundConfig.SpawnRadiusFraction)
check(math.abs(bounds.Radius - 33) < 0.001 and math.abs(bounds.Center.X - 500) < 0.001
    and math.abs(bounds.Center.Z + 300) < 0.001, "Rotated and translated arena retains its real radius and center")
local scaled = layout.FromSpawns(transformedSpawns(-80, 200, 91, 1.1, 2.5), modules.RoundConfig.SpawnRadiusFraction)
check(math.abs(scaled.Radius - 82.5) < 0.001 and scaled.Center.Y == 200, "Scaled elevated arena retains correct placement bounds")
check(not layout.Contains(bounds, Vector3.new(538, 17, -300), 0), "Reject inflated bounding-box area outside the actual map")
check(layout.Contains(bounds, Vector3.new(524, 17, -300), 5)
    and not layout.Contains(bounds, Vector3.new(530, 17, -300), 5), "Reserve the complete extraction footprint inside the map edge")
local arena = modules.ArenaService
arena.Layout = bounds
arena.Center = bounds.Center
arena.Radius = bounds.Radius
arena.Spawns = transformedSpawns(500, 17, -300, math.pi / 4, 1)
local raycasts = 0
services.Workspace.Raycast = function(_, origin)
    raycasts += 1
    return {Position = Vector3.new(origin.X, 17, origin.Z), Normal = Vector3.yAxis}
end
check(arena.GroundAt(Vector3.new(540, 17, -300)) == nil and raycasts == 0,
    "Ground probes reject outside-map locations before querying a large floor collider")
local function deck(name, position, size)
    return {Name = name, Position = position, Size = size,
        CFrame = {PointToWorldSpace = function(_, point) return position + point end}}
end
services.Workspace.Raycast = function(_, origin, _, params)
    local surface = params.FilterDescendantsInstances[1]
    assert(params.FilterType == "Include", "Deck probes must include only their floor, never the roof")
    if surface.Blocked then return nil end
    local dx, dz = origin.X - surface.Position.X, origin.Z - surface.Position.Z
    if surface.Rotated then
        if math.abs((dx + dz) / math.sqrt(2)) > 2.4 or math.abs((dz - dx) / math.sqrt(2)) > 2.4 then return nil end
    elseif math.abs(dx) > surface.Size.X / 2 or math.abs(dz) > surface.Size.Z / 2 then return nil end
    return {Instance = surface, Position = Vector3.new(origin.X, surface.Position.Y + surface.Size.Y / 2, origin.Z), Normal = Vector3.yAxis}
end
local baked = deck("BakedDeck", Vector3.new(10, 30, 10), Vector3.new(6.788, 0.18, 6.788))
baked.Rotated = true
local deckPosition = arena.DeckExfilPosition(baked)
check(deckPosition and math.abs(deckPosition.Y - 30.09) < 0.001,
    "Extraction uses the actual rotated deck floor elevation")
arena.TreehouseDecks = {}
for index = 1, 4 do
    local surface = deck("Treehouse" .. index .. "_Deck", Vector3.new(index * 10, 20 + index, 50), Vector3.new(8, 0.2, 8))
    table.insert(arena.TreehouseDecks, {Name = surface.Name, Surface = surface})
end
local visited, previous = {}, nil
local noRepeats, onlyDecks = true, true
for _ = 1, 40 do
    local exit = arena.FindExfilPosition()
    noRepeats = noRepeats and arena.LastExfilDeck ~= previous
    onlyDecks = onlyDecks and exit ~= nil and math.abs(exit.Y - (arena.ExfilSurface.Position.Y + 0.1)) < 0.001
    previous = arena.LastExfilDeck
    visited[previous] = true
end
check(onlyDecks, "Every extraction selection stays on a named treehouse floor")
check(noRepeats, "Consecutive raids select different treehouses when alternatives exist")
local visitedCount = 0
for _ in visited do visitedCount += 1 end
check(visitedCount == 4, "Random selection can reach all four treehouses")
for _, entry in arena.TreehouseDecks do entry.Surface.Blocked = true end
check(arena.FindExfilPosition() == nil, "Missing usable treehouse floors never fall back to a ground-level exit")
arena.TreehouseDecks[1].Surface.Blocked = false
check(arena.FindExfilPosition() ~= nil and arena.FindExfilPosition() ~= nil and arena.LastExfilDeck == "Treehouse1_Deck",
    "A single usable treehouse can still host successive raids")
local floor = arena.ExfilSurface
arena.ExfilPad = {Parent = true, Position = floor.Position}
local root = {Parent = {}, Position = floor.Position, Size = Vector3.new(2, 2, 1)}
local humanoid = {FloorMaterial = "Wood", HipHeight = 2}
services.Workspace.Raycast = function() return {Instance = {Name = "GroundBelowTreehouse"}} end
check(not arena.IsAtExfil(root, humanoid), "Standing beneath the deck cannot start extraction")
services.Workspace.Raycast = function() return {Instance = floor} end
check(arena.IsAtExfil(root, humanoid), "Standing on the selected deck can start extraction")
root.Position = floor.Position + Vector3.new(3.8, 3.1, 3.8)
check(arena.IsAtExfil(root, humanoid), "The far corner of the full floor counts beyond the former circle")
arena.ExfilVisual = {Name = "MatchingVisualDeck"}
services.Workspace.Raycast = function() return {Instance = arena.ExfilVisual} end
check(arena.IsAtExfil(root, humanoid), "Matching visual deck collision also counts when paired with a floor helper")
services.Workspace.Raycast = function() return {Instance = {Name = "RoofOrAdjacentRamp"}} end
check(not arena.IsAtExfil(root, humanoid), "The roof and adjacent ramp do not count as the selected floor")
services.Workspace.Raycast = function() return nil end
check(not arena.IsAtExfil(root, humanoid), "Stepping outside the floor or over a hole is outside the extraction zone")
humanoid.FloorMaterial = Enum.Material.Air
services.Workspace.Raycast = function(_, origin, direction)
    local height = origin.Y - (floor.Position.Y + floor.Size.Y / 2)
    if math.abs(origin.X - floor.Position.X) > 4 or math.abs(origin.Z - floor.Position.Z) > 4
        or height < 0 or height > -direction.Y then return nil end
    return {Instance = floor}
end
root.Position = floor.Position + Vector3.new(0, 10, 0)
check(arena.IsAtExfil(root, humanoid), "A normal jump near its apex preserves extraction progress above the deck")
root.Position = floor.Position + Vector3.new(5, 10, 0)
check(not arena.IsAtExfil(root, humanoid), "Jumping sideways beyond the deck leaves the extraction zone")
root.Position = floor.Position + Vector3.new(0, 15, 0)
check(arena.IsAtExfil(root, humanoid), "Slide-jumping above the old extraction ceiling retains progress")
root.Position = floor.Position + Vector3.new(0, 20, 0)
check(arena.IsAtExfil(root, humanoid), "The expanded extraction column includes high slide-jump arcs")
root.Position = floor.Position + Vector3.new(0, 30, 0)
check(not arena.IsAtExfil(root, humanoid), "Positions above the increased height allowance remain outside extraction")
root.Position = floor.Position + Vector3.new(0, -1, 0)
check(not arena.IsAtExfil(root, humanoid), "The extended jump column does not reach beneath the deck")
arena.ExfilPad = {Parent = true, ExtractionBeacon = {Enabled = false}, ExtractionHighlight = {Enabled = false}}
arena.RevealExfil()
check(arena.ExfilPad.ExtractionBeacon.Enabled and arena.ExfilPad.ExtractionHighlight.Enabled
    and services.Workspace.ExfilRevealed == true, "Server capture reveal enables both extraction beacon and replicated map reveal")
for index = 0, 7 do
    local angle = index * math.pi / 4
    local fx, fz = math.sin(angle), -math.cos(angle)
    local forward = Vector3.new(fx * 0.2, 0.98, fz * 0.2)
    local target = Vector3.new(500 + fx * 20, 800, -300 + fz * 20)
    local offset = layout.MapOffset(target, bounds.Center, forward, 90, 0.46)
    check(math.abs(offset.X) < 0.00001 and math.abs(offset.Y + 20 / 90) < 0.00001,
        "Looking toward target puts it at map top at heading " .. index * 45 .. " degrees, regardless of pitch/height")
end
local farNorth = Vector3.new(500, 17, -1300)
local left = layout.MapOffset(farNorth, bounds.Center, Vector3.new(1, 0, 0), 90, 0.46)
local behind = layout.MapOffset(farNorth, bounds.Center, Vector3.new(0, 0, 1), 90, 0.46)
check(math.abs(left.X + 0.46) < 0.00001 and math.abs(left.Y) < 0.00001
    and math.abs(behind.X) < 0.00001 and math.abs(behind.Y - 0.46) < 0.00001,
    "Distant markers rotate along the edge through left and behind as the view turns")
local awards, changes = 0, 0
local holds = modules.CaptureHold.new(5, function(who, item) return who.Valid and item.Exists end,
    function(_, item) item.Exists = false; awards += 1 end, function() changes += 1 end)
local holder, rival, cache = {Valid = true}, {Valid = true}, {Exists = true}
holds:Begin(holder, cache, 100)
holds:Tick(104.9)
check(awards == 0 and holds.Active[holder] ~= nil, "An early completion/tick preserves the hold without awarding early")
holds:Begin(holder, cache, 104.95)
check(holds.Active[holder].StartedAt == 100, "Repeated begin requests do not restart a valid hold")
holds:Tick(105)
check(awards == 1 and holds.Active[holder] == nil and changes == 1,
    "The server completes the full hold without a client completion request")
holds:Tick(106)
check(awards == 1, "Repeated server ticks cannot duplicate a capture")
cache = {Exists = true}
holds:Begin(holder, cache, 110)
holds:Begin(rival, cache, 110)
holds:Tick(115)
check(awards == 2 and holds.Active[holder] == nil and holds.Active[rival] == nil,
    "Two simultaneous holds award one cache to only one player")
cache = {Exists = true}
holds:Begin(holder, cache, 120)
holds:Cancel(holder)
holds:Tick(126)
check(awards == 2 and cache.Exists, "Releasing interaction before the deadline cancels the award")
holds:Begin(holder, cache, 130)
holder.Valid = false
holds:Tick(131)
holder.Valid = true
holds:Tick(136)
check(awards == 2 and holds.Active[holder] == nil, "Losing range, visibility, health or raid membership invalidates the hold")
holds:Begin(holder, cache, 140)
holds:Tick(145.4)
check(awards == 3, "A delayed server tick still completes a valid five-second capture")

local catalog, rng = modules.ExtractionCatalog, modules.ExtractionRng
check(#catalog.Items == 200 and catalog.Items[182].RarityOdds == 33306 and catalog.Items[200].RarityOdds == 8730968064,
    "Catalog generates all 200 exact integer denominators including the billion-tier tail")
local exactFractions = true
for index, item in catalog.Items do
    local expected = index <= 182 and index * (index + 1) or 33306 * 2 ^ (index - 182)
    exactFractions = exactFractions and item.RarityOdds == expected
end
check(exactFractions and math.abs(catalog.Total - 0.9945655436313368) < 1e-14,
    "Cumulative table sums literal fractions without normalization")
check(math.abs(rng.Power(3000) - 55) < 1e-12 and rng.Power(0) == 1,
    "Rebirth curve reaches exactly 55 power at 3000 rebirths")
local rolls = 0
local coin = rng.Roll(1000, function() rolls += 1; return 0.01 end)
check(coin.Kind == "RebirthCoin" and rolls == 1, "The one-percent coin check exits before the curved item roll")
rolls = 0
local rolled = rng.Roll(0, function() rolls += 1; return rolls == 1 and 0.0100001 or 0.5 end)
check(rolled.ItemIndex == 1 and rolls == 2, "A failed coin roll uses a separate item float at literal boundaries")
check(rng.Map(catalog.Total + 1e-8).Kind == "Void" and rng.Map(catalog.Cumulative[199] + 1e-11).ItemIndex == 200,
    "The last tiny probability interval remains selectable and excess probability maps to Void")
local baseRoll, bentRoll = rng.Map(0.99), rng.Map(0.99 ^ (1 / rng.Power(3000)))
check(baseRoll.ItemIndex > 1 and bentRoll.Kind == "Void", "Curving RNG preserves the deliberately unnormalized Void tail")
local collector = player(101)
storage.SetupPlayer(collector); storage.Save(collector)
storage.Award(collector, catalog.Items[200]); storage.Award(collector, catalog.Coin)
failAfterWrite = true; storage.Save(collector); failAfterWrite = false; storage.Save(collector)
check(storage.GetRebirths(collector) == 1 and database.Player_101.Rebirths == 1 and #database.Player_101.Items == 2,
    "A committed coin write retried after failure increments rebirths only once")
local returning = player(101)
storage.SetupPlayer(returning); storage.Save(returning)
check(storage.GetRebirths(returning) == 1 and storage.GetItems(returning)[1].ItemIndex == 200
    and storage.GetItems(returning)[1].RarityOdds == 8730968064, "Rejoining preserves notebook discovery, base odds and rebirth count")

local actor = player(110)
actor:SetAttribute("InRound", true)
local body = {GetState = function(self) return self.State or Enum.HumanoidStateType.Running end, Health = 100, MaxHealth = 150, FloorMaterial = "Wood", HipHeight = 2, Parent = true,
    Move = function(self, direction) self.LastMove = direction end, TakeDamage = function(self, damage) self.Health -= damage end}
local root = {Position = Vector3.zero, CFrame = CFrame.new(), AssemblyLinearVelocity = Vector3.zero, Parent = true}
actor.Character = {Player = actor, FindFirstChildOfClass = function() return body end, FindFirstChild = function() return root end}
body.Parent = actor.Character
inventory.SetupPlayer(actor)
local accepted, replaced = inventory.AddPickup(actor, "Scythe")
inventory.Swap(actor, 1, 2) -- Arrange this combat fixture as melee/pistol.
check(accepted and replaced == nil and itemCount(inventory.GetData(actor).Inventory) == 2,
    "A melee pickup fills the empty unarmed slot without replacing existing gear")
inventory.AddPickup(actor, "Sniper"); inventory.AddPickup(actor, "Medkit"); inventory.AddPickup(actor, "Medkit")
check(inventory.AddPickup(actor, "Sniper") and inventory.AddPickup(actor, "Medkit") and itemCount(inventory.GetData(actor).Inventory) == 5,
    "Full bags replace the held item regardless of category")
-- Arrange the combat fixture explicitly; pickups no longer enforce category slots.
inventory.ResetForRound(actor)
inventory.AddPickup(actor, "Scythe"); inventory.Swap(actor, 1, 2)
inventory.Equip(actor, 3); inventory.DropEquipped(actor)
inventory.AddPickup(actor, "Sniper"); inventory.AddPickup(actor, "Medkit"); inventory.AddPickup(actor, "Medkit")
local health = modules.HealthService
now = 1000; actor:SetAttribute("LastCombatAt", now)
health.Tick(actor, 1, now + 7.49)
check(body.Health == 100, "Passive healing does not begin before 7.5 seconds out of combat")
now += 8.5; health.Tick(actor, 1, now)
check(body.Health == 105, "Eligible regeneration heals five health per second")
inventory.Equip(actor, 4)
check(health.UseMedkit(actor, now), "A damaged player can start using an equipped medkit")
health.Tick(actor, 0, now + 9.99)
check(body.Health == 105 and itemCount(inventory.GetData(actor).Inventory) == 5, "A medkit cannot complete or disappear before ten seconds")
health.Tick(actor, 0, now + 10)
check(body.Health == 150 and itemCount(inventory.GetData(actor).Inventory) == 4, "A completed medkit heals to full and consumes exactly one utility")
body.Health = 90; now += 20
health.UseMedkit(actor, now)
health.Damage(actor, body, 10)
check(not inventory.GetData(actor).Medkit and body.Health == 80, "Combat damage interrupts medkit consumption")
health.UseMedkit(actor, now)
inventory.Equip(actor, 2)
check(not inventory.GetData(actor).Medkit, "Switching away from a medkit cancels use without consuming it")
inventory.ConsumeRound(actor)
check(inventory.Reload(actor, now) and not inventory.FinishReload(actor, now + 0.99)
    and inventory.FinishReload(actor, now + 1), "Infinite ammunition still requires a full one-second reload")
check(inventory.GetData(actor).Inventory[2].LoadedAmmo == 12, "Reload refills the full magazine from infinite reserves")

local extraction = modules.ExtractionRules
check(extraction.Advance(0, true, false, 10) == 0, "Extraction cannot progress without the extraction item")
check(extraction.Advance(8, false, true, 1) == 3 and extraction.Advance(3, false, true, 1) == 0,
    "Leaving the zone drains progress at five times the gain rate without going negative")
check(extraction.Advance(19.9, true, true, 0.2) == 20, "Extraction progress reaches but never exceeds the completion threshold")

services.Players.LocalPlayer.Character = actor.Character
local camera = {SetCrouching = function() end, SetSliding = function() end, SetSprinting = function() end, SetMotionSpeed = function() end,
    GetAimCFrame = function() return {LookVector = Vector3.new(0, 0, -1)} end,
    GetMovementCFrame = function() return {LookVector = Vector3.new(0, 0, -1), VectorToWorldSpace = function(_, v) return v end} end}
local input = modules.InputController.new(camera)
local function press(action, state) input:_handleAction(action, state, {KeyCode = Enum.KeyCode.Space}) end
root.AssemblyLinearVelocity = Vector3.new(60, 4, 0); body.FloorMaterial = "Air"
input:_updateMovement(1 / 60)
root.AssemblyLinearVelocity = Vector3.new(2, -8, 0); now += 2
input:_updateMovement(1 / 60)
check(root.AssemblyLinearVelocity.X == 60 and root.AssemblyLinearVelocity.Y == -8,
    "Air momentum survives engine braking while gravity remains independent")
press("Slide", "Begin"); press("Slide", "End"); now += 0.1; body.FloorMaterial = "Wood"
input:_updateMovement(1 / 60)
check(input:IsSliding() and input._slideEntrySpeed == 60, "A slide pressed shortly before landing starts immediately and retains entry momentum")
input:_resetStance(); body.FloorMaterial = "Air"; root.AssemblyLinearVelocity = Vector3.new(60, -4, 0)
input:_updateMovement(1 / 60); body.FloorMaterial = "Wood"; input:_updateMovement(1 / 60)
check(not input:IsSliding() and root.AssemblyLinearVelocity.X == 0 and not input._momentumMotor.Force,
    "Landing without a buffered slide promptly brakes momentum and clears the motor")
body.FloorMaterial = "Air"; root.AssemblyLinearVelocity = Vector3.new(30, 12, 0)
input:_updateMovement(1 / 60)
body.State = Enum.HumanoidStateType.Climbing
press("Forward", "Begin"); input:_updateMovement(1 / 60)
check(body.LastMove.Z == -1 and input._airVelocity == nil and input._momentumMotor.Force == nil,
    "Climbing clears airborne forces and preserves native movement input despite having no floor contact")
press("Forward", "End"); press("Backward", "Begin"); input:_updateMovement(1 / 60)
check(body.LastMove.Z == 1, "Backward movement reaches the native truss controller")
press("Backward", "End"); press("Jump", "Begin"); input:_updateMovement(1 / 60)
check(body.Jump, "Jump remains available to dismount a truss")
press("Jump", "End"); body.State = Enum.HumanoidStateType.Freefall
input:_updateMovement(1 / 60)
check(input._momentumMotor.Force ~= nil, "Leaving the truss resumes the usual airborne movement")
body.State = Enum.HumanoidStateType.Running
for _, elapsed in {0.1, 0.425, 0.8} do
    input:_resetStance(); root.AssemblyLinearVelocity = Vector3.new(30, 0, 0); body.FloorMaterial = "Wood"
    press("Slide", "Begin"); press("Slide", "End"); now += elapsed; press("Jump", "Begin"); press("Jump", "End")
    check(math.abs(root.AssemblyLinearVelocity.X - modules.MovementRules.SlideSpeed(elapsed, 58)) < 0.001,
        "Slide jumps preserve speed without a timing bonus at " .. elapsed .. " seconds")
end
input:_resetStance(); input:SetInventoryOpen(true)
press("Forward", "Begin"); press("Jump", "Begin"); input:_updateMovement(1 / 60)
check(body.LastMove.Z == -1 and body.Jump, "Inventory sorting still permits WASD and jump")
press("Forward", "End"); press("Jump", "End"); input:SetInventoryOpen(false)
check(input:GetKeybind("NextSlot", 1) == input:GetWheelBinding(-1)
    and input:GetKeybind("PreviousSlot", 1) == input:GetWheelBinding(1), "Scroll directions default to next/previous item bindings")
input:SetKeybind("NextSlot", 1, Enum.KeyCode.Unknown)
check(input:GetKeybind("NextSlot", 1) == Enum.KeyCode.Unknown, "Scroll cycling can be unbound")

local abilities = modules.AbilityService
inventory.Equip(actor, 1)
now = 2000; root.AssemblyLinearVelocity = Vector3.new(70, 0, 0); abilities.Update(actor)
now += 0.11; root.AssemblyLinearVelocity = Vector3.new(5, 0, 0)
services.Workspace.Blockcast = function() end
local dash = abilities.TryUse(actor, "Dash", Vector3.new(0, 1, 0), now)
check(dash and dash.Velocity.Y == 120 and dash.ExitVelocity.Y == 120,
    "Scythe immediately launches at fixed full speed regardless of past momentum")
check(not abilities.TryUse(actor, "Dash", Vector3.new(1, 0, 0), now + 1), "Momentum redirection respects the scythe cooldown")
now += 5; root.AssemblyLinearVelocity = Vector3.zero; abilities.Update(actor)
now += 0.11
check(abilities.TryUse(actor, "Dash", Vector3.new(1, 0, 0), now).Velocity.X == 120, "Scythe launches at full speed from a standstill")

local chests = modules.ChestService
for _, premium in {false, true} do
    local contents = chests.RollContents(premium, premium and "Sniper" or "Pistol")
    local ammoFound, kitFound = false, false
    for _, id in contents do ammoFound = ammoFound or modules.ItemConfig.Items[id].Type == "Ammo"; kitFound = kitFound or id == "Medkit" end
    check(not ammoFound and not kitFound and #contents == 1, "Every chest tier supplies exactly one item, including guaranteed rolls")
end

do
    local arena, cityLoot, tuning = modules.ArenaService, modules.CityLoot, modules.ChestConfig
    local originalGround, originalDefinition = arena.RandomGround, arena.Definition
    local originalCollect, originalPosition = cityLoot.CollectFloors, cityLoot.Position
    for _, theme in {"Forest", "Pompeii"} do
        arena.Definition = {Theme = theme}
        arena.RandomGround = function(radius, occupied)
            if radius == tuning.PlacementRadius and #occupied >= 20 then return nil end
            return Vector3.new(12 * #occupied, 0, 0)
        end
        local occupied = {}
        chests.Spawn(occupied)
        local gold = 0
        for chest in chests.Chests do if chest:GetAttribute("HighTier") then gold += 1 end end
        check(#occupied == 30 and gold == tuning.HighTierCount, theme .. " fills the larger chest quota with four gold chests")
    end

    arena.Definition = {Theme = "City", Optimized = true}
    local collections, inside, outside = 0, 0, 0
    local floorBatch = {}
    cityLoot.CollectFloors = function() collections += 1; return floorBatch end
    cityLoot.Position = function(_, occupied, indoors, cached)
        assert(cached == floorBatch, "City chest placement should reuse the scanned floor list")
        if indoors then
            if inside == 20 then return nil end
            inside += 1
        else
            outside += 1
        end
        return Vector3.new(12 * #occupied, 0, 0)
    end
    local occupied = {}
    chests.Spawn(occupied)
    check(#occupied == 30 and collections == 1 and inside == 20 and outside == 10,
        "City fills its larger chest quota outdoors if the indoor sites run out")
    chests.Clear()
    arena.RandomGround, arena.Definition = originalGround, originalDefinition
    cityLoot.CollectFloors, cityLoot.Position = originalCollect, originalPosition
end

local victimPlayer = player(111); victimPlayer:SetAttribute("InRound", true)
local victim = {Health = 150, MaxHealth = 150, TakeDamage = function(self, damage) self.Health -= damage end}
local targetCharacter = {Player = victimPlayer, FindFirstChildOfClass = function() return victim end, FindFirstAncestorOfClass = function() end}
victim.Parent = targetCharacter; victimPlayer.Character = targetCharacter
local head = {Name = "Head", GetAttribute = function() end, FindFirstAncestorOfClass = function() return targetCharacter end}
local lastDirection
services.Workspace.Raycast = function(_, origin, delta)
    if delta.Magnitude > 20 then lastDirection = delta.Unit end
    return {Instance = head, Distance = 10, Position = origin + delta.Unit * 10}
end
inventory.Equip(actor, 3); root.Position = Vector3.zero; now = 3000
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check((lastDirection - Vector3.new(0, 0, -1)).Magnitude > 0.001, "Unscoped sniper fire receives server-generated inaccuracy")
victim.Health = 150; now += 2
weaponRemote.OnServerEvent:Fire(actor, "Aim", true)
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check((lastDirection - Vector3.new(0, 0, -1)).Magnitude < 0.000001 and victim.Health == 100,
    "Same-frame quickscopes are exact and apply only 50 initial headshot damage")
local headFeedback
for _, event in networkEvents do if event.Player == actor and event.Action == "Hit" then headFeedback = event.Value end end
check(headFeedback and headFeedback.Headshot and not headFeedback.Killed, "A confirmed headshot sends distinct feedback only to its shooter")
weaponRemote.OnServerEvent:Fire(actor, "Aim", false)
check(actor:GetAttribute("LastCombatAt") == now and victimPlayer:GetAttribute("LastCombatAt") == now,
    "Combat marks both attacker and target for the regeneration delay")
local function latestCircle()
    for index = #objects, 1, -1 do
        local part = objects[index]
        if part.Name == "SniperFollowUp" and part.Parent then return part end
    end
end
local circle = latestCircle()
check(circle ~= nil, "A real-player sniper headshot creates the follow-up circle")
local headRaycast = services.Workspace.Raycast
services.Workspace.Raycast = function() return {Instance = circle, Position = circle.Position, Distance = 10} end
local sniperItem = inventory.GetEquippedWeapon(actor)
sniperItem.LoadedAmmo = 0
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check(victim.Health == 0 and circle.Destroyed and sniperItem.LoadedAmmo == 0,
    "An immediate circle hit adds 100 damage even after the last magazine bullet, then consumes the challenge")
local finalHit, confirmedShot
for _, event in networkEvents do
    if event.Player == actor and event.Action == "Hit" then finalHit = event.Value end
    if event.Action == "Shots" then confirmedShot = event.Value[1] end
end
check(finalHit.Headshot and finalHit.Killed, "A successful sniper follow-up confirms its final damage")
check(confirmedShot.ShooterId == actor.UserId and confirmedShot.EndPosition ~= nil, "Confirmed tracer events identify the shooter and preserve the server hit endpoint")
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check(victim.Health == 0, "Repeated follow-up requests cannot duplicate bonus damage")
services.Workspace.Raycast = headRaycast
sniperItem.LoadedAmmo = 5
now += 2; victim.Health = 150
weaponRemote.OnServerEvent:Fire(actor, "Aim", true); now += 0.2
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
circle = latestCircle()
services.Workspace.Raycast = function() return nil end
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check(victim.Health == 100 and circle.Destroyed, "Missing the circle leaves only the initial 50 damage")
services.Workspace.Raycast = headRaycast
now += 2; victim.Health = 150
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
circle = latestCircle(); now += modules.WeaponConfig.SniperFollowUpWindow + 0.01
services.Workspace.Raycast = function() return {Instance = circle, Position = circle.Position, Distance = 10} end
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check(victim.Health == 100 and circle.Destroyed, "Expired sniper circles cannot award delayed bonus damage")
services.Workspace.Raycast = headRaycast
weaponRemote.OnServerEvent:Fire(actor, "Aim", true); now += 2
inventory.Equip(actor, 2); inventory.Equip(actor, 3)
victim.Health = 150
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check((lastDirection - Vector3.new(0, 0, -1)).Magnitude > 0.001,
    "Switching away and back invalidates server aim even if the client omits its aim release")
now += 2; victim.Health = 150
weaponRemote.OnServerEvent:Fire(actor, "Aim", true)
weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check((lastDirection - Vector3.new(0, 0, -1)).Magnitude < 1e-6,
    "Re-aiming the sniper is immediately accurate after an equipment switch")

for id in modules.WeaponConfig.Weapons do
    inventory.ResetForRound(actor); inventory.AddPickup(actor, id); inventory.Equip(actor, 2)
    victim.Health = 150; now += 3
    weaponRemote.OnServerEvent:Fire(actor, "Aim", true); now += 0.2
    weaponRemote.OnServerEvent:Fire(actor, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
    check(id == "Shotgun" and (lastDirection - Vector3.new(0, 0, -1)).Magnitude > 0
        or id ~= "Shotgun" and (lastDirection - Vector3.new(0, 0, -1)).Magnitude < 1e-6, "Scoped spread matches the weapon profile for " .. id)
end

local function raidPlayer(id)
    local who = player(id)
    who.DisplayName = "Player " .. id
    who.CharacterAdded = signal()
    local body = {Health = 150, MaxHealth = 150, FloorMaterial = "Wood", Died = signal()}
    local root = {Position = Vector3.zero, CFrame = CFrame.new(), AssemblyLinearVelocity = Vector3.zero}
    local character = {Player = who, Attributes = {}}
    function character:GetAttribute(key) return self.Attributes[key] end
    function character:SetAttribute(key, value) self.Attributes[key] = value end
    function character:FindFirstChildOfClass(class) return class == "Humanoid" and body or nil end
    function character:FindFirstChild(name) return (name == "HumanoidRootPart" or name == "Head") and root or nil end
    function character:WaitForChild(name) return name == "Humanoid" and body or root end
    function character:PivotTo(cf) root.CFrame = cf; root.Position = cf.Position end
    body.Parent, root.Parent, root.Anchored, who.Character = character, character, false, character
    inventory.SetupPlayer(who); storage.Save(who)
    return who, root, body
end
local winner, winnerRoot, winnerBody = raidPlayer(201)
local loser, loserRoot = raidPlayer(202)
storage.Award(loser, catalog.Coin); storage.Save(loser)
local third = raidPlayer(203)
local fourth = raidPlayer(204)
local connected = {winner, loser, third}
services.Players.GetPlayers = function() return connected end
modules.GroundItemService.Clear = function() end
modules.GroundItemService.Create = function() end
local arena = modules.ArenaService
local actualArenaFunctions = {Initialize = arena.Initialize, InitializeLobby = arena.InitializeLobby, InitializeMaps = arena.InitializeMaps, SelectMap = arena.SelectMap, FindExfilPosition = arena.FindExfilPosition,
    CreateExfil = arena.CreateExfil, IsAtExfil = arena.IsAtExfil, RandomGround = arena.RandomGround, GroundAt = arena.GroundAt, GroundNear = arena.GroundNear}
arena.Initialize = function() end
arena.InitializeLobby = function() end
arena.InitializeMaps = function() coroutine.yield("Maps loading") end
arena.Maps = {{Definition = modules.MapConfig.Maps[1]}, {Definition = modules.MapConfig.Maps[2]}, {Definition = modules.MapConfig.Maps[3]}}
local selections = 0
arena.SelectMap = function() selections += 1; services.Workspace.MatchMapName = "Selected map " .. selections end
arena.StartPad = object("Part"); arena.StartPad.CFrame = CFrame.new(); arena.StartPad.Size = Vector3.new(10, 0.3, 7); arena.StartPad.Touched = signal()
arena.LobbySpawn = object("Part"); arena.LobbyCFrame = CFrame.new(0, 3, 30)
arena.LobbySpawns, arena.LobbyFrames = {arena.LobbySpawn}, {arena.LobbyCFrame}
arena.LobbyCenter, arena.LobbyScale, arena.World = Vector3.new(0, 3, 30), 1, object("Folder")
arena.Spawns = {CFrame.new(50, 3, 0), CFrame.new(-50, 3, 0), CFrame.new(0, 3, 50), CFrame.new(0, 3, -50)}
for index, frame in arena.Spawns do
    arena.Spawns[index] = CFrame.lookAt(frame.Position, Vector3.new(0, frame.Position.Y, 0))
end
arena.ObjectivePosition = Vector3.zero
arena.FindExfilPosition = function() return Vector3.new(20, 3, 20) end
arena.CreateExfil = function(position) local pad = object("Part"); pad.CFrame = CFrame.new(position); return pad end
arena.IsAtExfil = function(root) return root.Inside == true end
local placement = 0
arena.RandomGround = function() placement += 1; return Vector3.new(placement * 12, 0, 0) end
arena.GroundAt = function(position) return position end
arena.GroundNear = function(position) return position end
task.defer = function(callback, ...) callback(...) end
local startupJobs, previousSpawn = {}, task.spawn
task.spawn = function(callback) table.insert(startupJobs, callback) end
loadRoundService()
task.spawn = previousSpawn
local mapJob = coroutine.create(startupJobs[1])
local started, loading = coroutine.resume(mapJob)
check(started and loading == "Maps loading", "Round startup runs map preparation in a separate task")
local travelRemote
for _, instance in objects do if instance.Name == "LobbyTravelRequest" then travelRemote = instance end end
check(travelRemote and travelRemote.OnServerInvoke and services.Workspace.ArenaReady == false,
    "Lobby travel remote is ready while map preparation is suspended")
check(travelRemote.OnServerInvoke(winner, "Queue") == true and winner:GetAttribute("Queued"),
    "Play can join the queue before map assets finish loading")
for _, who in {loser, third, fourth} do travelRemote.OnServerInvoke(who, "Queue") end
now += 0.1; services.RunService.Heartbeat:Fire(0.1)
check(services.Workspace.RoundPhase == "Loading" and selections == 0 and services.Workspace.QueueCount == 4
    and services.Workspace.MapVoteEndsAt == nil, "Four queued players cannot vote or deploy while maps are still loading")
now += 0.6
for _, who in {winner, loser, third, fourth} do
    travelRemote.OnServerInvoke(who, "Queue")
    who:SetAttribute("QueueTouchSuppressed", false)
end
local finished = coroutine.resume(mapJob)
check(finished and services.Workspace.ArenaReady == true and services.Workspace.ArenaError == nil,
    "Completing map preparation enables raids without restarting lobby services")
-- A failed load keeps the same live lobby remote and reports the failure.
arena.InitializeMaps = function() error("Simulated map failure") end
startupJobs[1]()
check(services.Workspace.ArenaReady == false and services.Workspace.ArenaError:find("Simulated map failure")
    and travelRemote.OnServerInvoke ~= nil, "Map failure leaves lobby travel installed and raids disabled")
arena.InitializeMaps = function() end
startupJobs[1]()
local prompt
for _, instance in objects do if instance:IsA("ProximityPrompt") then prompt = instance end end
now += 0.1; services.RunService.Heartbeat:Fire(0.1)
now += 6; services.RunService.Heartbeat:Fire(6)
check(not winner:GetAttribute("InRound") and services.Workspace.RoundPhase == "Waiting", "Three players cannot start a raid")
table.insert(connected, fourth)
services.Players.PlayerAdded:Fire(fourth)
local idleRich = raidPlayer(205)
for _ = 1, 8 do storage.Award(idleRich, catalog.Coin) end
storage.Save(idleRich); table.insert(connected, idleRich); services.Players.PlayerAdded:Fire(idleRich)
now += 0.1; services.RunService.Heartbeat:Fire(0.1)
check(services.Workspace.QueueCount == 0 and not winner:GetAttribute("InRound"), "Four lobby players do not enter without joining the pad queue")
local function joinAtPad(who)
    who.Character:FindFirstChild("HumanoidRootPart").Position = Vector3.zero
    prompt.Triggered:Fire(who)
end
for _, who in {winner, loser, third} do joinAtPad(who) end
now += 0.1; services.RunService.Heartbeat:Fire(0.1)
check(services.Workspace.QueueCount == 3 and not services.Workspace.CountdownEndsAt, "Three queued players wait in the lobby")
joinAtPad(fourth)
now += 0.1; services.RunService.Heartbeat:Fire(0.1)
check(services.Workspace.RoundPhase == "Voting" and services.Workspace.MapVoteEndsAt == now + 8
    and not winner:GetAttribute("InRound"), "Four queued players receive eight seconds to vote before deployment")
now += 8; services.RunService.Heartbeat:Fire(8)
check(services.Workspace.RoundPhase == "Countdown" and services.Workspace.RaidStartsAt == now + 5
    and services.Workspace.CountdownEndsAt == nil, "The five-second countdown starts in the arena, never in the lobby")
for _, who in {winner, loser, third, fourth} do
    check(who:GetAttribute("InRound") and who:GetAttribute("RaidStartLocked")
        and who.Character:FindFirstChild("HumanoidRootPart").Anchored
        and not inventory.CanUseEquipment(who), "Deployed player is frozen and cannot use equipment during countdown: " .. who.UserId)
end
check(inventory.GetState(winner).InRound, "Countdown retains the in-game inventory context")
do
    local healthBefore = winnerBody.Health
    modules.HealthService.Damage(loser, winnerBody, 150)
    check(winnerBody.Health == healthBefore, "Server rejects combat damage against countdown participants")
    inventory.Equip(winner, 1)
    local gun = inventory.GetEquippedWeapon(winner)
    local ammoBefore = gun and gun.LoadedAmmo
    weaponRemote.OnServerEvent:Fire(winner, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
    check(gun and typeof(ammoBefore) == "number" and gun.LoadedAmmo == ammoBefore, "Firing requests cannot consume ammunition during deployment")
    local firstChest = next(chests.Chests)
    local previousPosition = winnerRoot.Position
    winnerRoot.Position = firstChest.Position
    services.Workspace.Raycast = function() return {Instance = firstChest} end
    check(not chests.Open(winner, firstChest), "Countdown participants cannot open chests even at valid pickup distance")
    winnerRoot.Position = previousPosition
end
now += 4.9; services.RunService.Heartbeat:Fire(4.9)
check(winner:GetAttribute("RaidStartLocked") and winnerRoot.Anchored, "Arena remains locked until all five seconds elapse")
now += 0.1; services.RunService.Heartbeat:Fire(0.1)
check(services.Workspace.RoundPhase == "Active" and not services.Workspace.RaidStartsAt,
    "Arena countdown transitions into an active raid")
for _, who in {winner, loser, third, fourth} do
    check(who:GetAttribute("InRound") and not who:GetAttribute("RaidStartLocked")
        and not who.Character:FindFirstChild("HumanoidRootPart").Anchored
        and inventory.CanUseEquipment(who), "Countdown releases movement and equipment together: " .. who.UserId)
end
check(selections == 1, "The queued group shares one server-selected map rather than choosing separately per player")
for _, who in {winner, loser, third, fourth} do
    local frame = who.Character:FindFirstChild("HumanoidRootPart").CFrame
    local view = who.Character:GetAttribute("SpawnView")
    local camera = setmetatable({_yaw = 1.9, _pitch = 0.7, _aimCFrame = CFrame.new()}, {__index = modules.CameraController})
    camera:ApplySpawnView(view)
    local look = Vector3.new(-math.sin(camera._yaw), 0, -math.cos(camera._yaw))
    check(view.Z >= 2 and look:Dot(frame.LookVector) > 0.999 and camera._pitch == 0 and camera._aimCFrame == nil,
        "Teleport resets camera heading and pitch to the assigned pad on client " .. who.UserId)
end
check(math.abs(services.Workspace.MatchRebirthPower - rng.Power(1)) < 1e-10,
    "Raid odds use the highest of its four players, excluding a richer unqueued spectator")
local chest = next(chests.Chests)
local lootDrops = 0
modules.GroundItemService.Create = function() lootDrops += 1 end
services.Workspace.Raycast = function() return {Instance = chest} end
winnerRoot.Position = chest.Position + Vector3.new(19, 0, 0)
check(not chests.Open(winner, chest), "Chest opening still rejects requests beyond the more lenient range")
winnerRoot.Position = chest.Position + Vector3.new(16, 0, 0)
services.Workspace.Raycast = function() return {Instance = object("Part")} end
check(not chests.Open(winner, chest), "More lenient chest targeting still respects solid walls")
services.Workspace.Raycast = function() return {Instance = chest} end
check(chests.Open(winner, chest) and lootDrops == #chests.Chests[chest].Contents,
    "A chest can be opened at sixteen studs and releases its current gear/medkit contents")
local dropsAfterOpening = lootDrops
check(not chests.Open(loser, chest) and lootDrops == dropsAfterOpening, "Other players cannot reopen a claimed chest for duplicate loot")
winnerRoot.Inside = true
now += 21; services.RunService.Heartbeat:Fire(21)
check(winner:GetAttribute("InRound") and #storage.GetItems(winner) == 0, "Standing in extraction without the objective cannot win the raid")
inventory.SetExtractionItem(winner, table.clone(catalog.Items[200]))
now += 1; services.RunService.Heartbeat:Fire(1)
local lastAlert = networkEvents[#networkEvents]
check(lastAlert.Action == "ExtractionAlert" and lastAlert.Value.Progress == 0.05,
    "Extraction progress is broadcast to all clients by the real round service")
winnerRoot.Inside = false; now += 0.1; services.RunService.Heartbeat:Fire(0.1)
check(math.abs(networkEvents[#networkEvents].Value.Progress - 0.025) < 1e-6,
    "Real round extraction drains at five times gain speed when the carrier leaves")
winnerRoot.Inside = true; now += 19.5; services.RunService.Heartbeat:Fire(19.5)
check(not winner:GetAttribute("InRound") and not loser:GetAttribute("InRound")
    and winnerRoot.Position.Z == 30 and loserRoot.Position.Z == 30, "A successful extraction sends every active player back to the lobby")
check(#storage.GetItems(winner) == 1 and storage.GetItems(winner)[1].ItemIndex == 200
    and #storage.GetItems(loser) == 1, "Only the successful extractor receives a new permanent reward")
local wins, losses = 0, 0
for _, event in networkEvents do
    if event.Action == "Result" then if event.Value.Won then wins += 1 else losses += 1 end end
end
check(wins == 1 and losses == 3 and itemCount(inventory.GetData(winner).Inventory) == 0 and itemCount(inventory.GetData(loser).Inventory) == 0,
    "Round outcomes show one success and three losses and discard all raid gear")
check(services.Players.RespawnTime == 0 and next(chests.Chests) == nil, "Immediate respawn and round-end chest cleanup remain configured")
check(modules.ProgressionService.State(winner).XP == "6" and modules.ProgressionService.State(winner).Coins == 60
    and modules.ProgressionService.State(loser).XP == "1" and modules.ProgressionService.State(loser).Losses == 1,
    "Actual round completion records winner and loser progression from server outcomes")
-- Simulate losing a player after placement but before the countdown completes.
now += 6; services.RunService.Heartbeat:Fire(6)
for _, who in {winner, loser, third, fourth} do joinAtPad(who) end
services.RunService.Heartbeat:Fire(0.1)
now += 8; services.RunService.Heartbeat:Fire(8)
now += 0.1; services.RunService.Heartbeat:Fire(0.1)
check(winner:GetAttribute("RaidStartLocked"), "The next queue group starts a fresh arena countdown")
do
    local fourthBody = fourth.Character:FindFirstChildOfClass("Humanoid")
    fourthBody.Health = 0; fourthBody.Died:Fire()
    now += 0.1; services.RunService.Heartbeat:Fire(0.1)
    check(services.Workspace.RoundPhase == "Waiting" and services.Workspace.RaidStartsAt == nil,
        "Losing the fourth participant cancels deployment and clears its deadline")
    for _, who in {winner, loser, third, fourth} do
        check(not who:GetAttribute("InRound") and not who:GetAttribute("RaidStartLocked")
            and not who.Character:FindFirstChild("HumanoidRootPart").Anchored,
            "Aborted deployment releases every remaining character: " .. who.UserId)
    end
    check(winnerRoot.Position.Z == 30 and #storage.GetItems(winner) == 1,
        "Aborted deployment returns survivors to the lobby without awarding an item")
    check(modules.ProgressionService.State(winner).Games == 1 and modules.ProgressionService.State(fourth).Games == 1,
        "A canceled countdown cannot farm participation XP or coins")
    fourthBody.Health = 150
end
now += 6; services.RunService.Heartbeat:Fire(6)
for _, who in {winner, loser, third, fourth} do joinAtPad(who) end
services.RunService.Heartbeat:Fire(0.1)
now += 8; services.RunService.Heartbeat:Fire(8)
now += 0.1; services.RunService.Heartbeat:Fire(0.1)
now += 5; services.RunService.Heartbeat:Fire(5)
winnerBody.Health = 0; winnerBody.Died:Fire()
local deathResult
for _, event in networkEvents do if event.Action == "Result" and event.Player == winner then deathResult = event.Value end end
check(not winner:GetAttribute("InRound") and #storage.GetItems(winner) == 1 and deathResult and deathResult.Won == false,
    "Death immediately removes a player from the raid with a loss result and no new item")
local odds = modules.ExtractionOdds
for _, power in {1, 55, odds.Power(1000000)} do
    local total = 0.01 + odds.VoidChance(power)
    for index = 1, 200 do total += odds.ItemChance(index, power) end
    check(math.abs(total - 1) < 1e-10, "Displayed item, coin and Void chances sum to one at power " .. power)
end
check(math.abs(odds.ItemChance(1, 1) - 0.495) < 1e-10 and odds.ItemChance(182, 55) > odds.ItemChance(182, 1),
    "Displayed odds include the independent coin check and reflect the actual rebirth curve")
local testPlayer, testRoot = raidPlayer(901)
testRoot.CFrame.LookVector = Vector3.new(0, 0, -1)
local savedItems = #(database.Player_901 and database.Player_901.Items or {})
services.RunService.IsStudio = function() return false end
check(not storage.SetTestRebirths(testPlayer, 3000), "Published servers reject temporary rebirth overrides")
local objectCount = #objects
loadRebirthTesting()
check(#objects == objectCount, "The rebirth testing remote is never created outside Studio")
services.RunService.IsStudio = function() return true end
check(not storage.SetTestRebirths(testPlayer, -1) and not storage.SetTestRebirths(testPlayer, 1.5)
    and not storage.SetTestRebirths(testPlayer, 0/0) and not storage.SetTestRebirths(testPlayer, math.huge),
    "Coin overrides reject negative, fractional and nonfinite values")
loadRebirthTesting()
local testRemote
for _, object in objects do if object.Name == "RebirthTestRequest" then testRemote = object end end
now += 1; testRemote.OnServerInvoke(testPlayer, "Set", 3000)
check(storage.GetRebirths(testPlayer) == 3000 and testPlayer:GetAttribute("RebirthTesting"), "Typing a Studio count sets the effective rebirth total")
table.insert(connected, testPlayer)
now += 0.1; services.RunService.Heartbeat:Fire(0.1)
check(services.Workspace.LobbyHighestRebirths == nil and services.Workspace.MatchRebirths == 1,
    "There is no shared lobby odds state and an active raid retains its snapshotted power")
local coin
modules.GroundItemService.Create = function(_, position)
    coin = object("Part"); coin.Position = position; coin.Parent = services.Workspace; return coin
end
now += 1; testRemote.OnServerInvoke(testPlayer, "Spawn")
local coinPrompt
for _, candidate in objects do if candidate:IsA("ProximityPrompt") and candidate.Parent == coin then coinPrompt = candidate end end
services.Workspace.Raycast = function() return {Instance = coin} end
local oldPosition = testRoot.Position
 testRoot.Position = coin.Position + Vector3.new(20, 0, 0)
coinPrompt.Triggered:Fire(testPlayer)
check(storage.GetRebirths(testPlayer) == 3000, "Test coin collection still rejects remote out-of-range activation")
testRoot.Position = oldPosition
coinPrompt.Triggered:Fire(testPlayer); coinPrompt.Triggered:Fire(testPlayer)
check(storage.GetRebirths(testPlayer) == 3001 and coin.Destroyed, "Collecting a spawned coin increments once and destroys the pickup")
storage.Save(testPlayer)
check(#(database.Player_901 and database.Player_901.Items or {}) == savedItems, "Test coins and overrides never enter permanent storage")
now += 1; testRemote.OnServerInvoke(testPlayer, "Reset")
check(storage.GetRebirths(testPlayer) == 0 and #storage.GetItems(testPlayer) == 0, "Reset restores saved counts and removes the temporary collection")
now += 1; testRemote.OnServerInvoke(testPlayer, "NextCoin")
check(services.Workspace.TestForceRebirthCoin == true, "Studio can request a Rebirth Coin for the next raid objective")
local testObjective
modules.GroundItemService.Create = function(_, _, attributes) testObjective = attributes end
for _, who in {loser, third, fourth} do
    local body = who.Character:FindFirstChildOfClass("Humanoid")
    body.Health = 0; body.Died:Fire(); body.Health = 150
end
winnerBody.Health = 150
now += 6; services.RunService.Heartbeat:Fire(6)
-- A weekly event that is live when the raid is prepared applies to that whole raid.
services.Workspace.TestEventId = "Payday"
-- Stored on the fixture: this chunk is at Luau's 200-local limit.
winner.CoinsBeforeEvent = modules.ProgressionService.State(winner).Coins
for _, who in {winner, loser, third, fourth} do joinAtPad(who) end
services.RunService.Heartbeat:Fire(0.1)
now += 8; services.RunService.Heartbeat:Fire(8)
now += 0.1; services.RunService.Heartbeat:Fire(0.1)
now += 5; services.RunService.Heartbeat:Fire(5)
check(testObjective and testObjective.Kind == "RebirthCoin" and services.Workspace.TestForceRebirthCoin == false,
    "The next-coin control creates exactly one canonical raid objective and clears its override")
check(winner:GetAttribute("RebirthTesting") and loser:GetAttribute("RebirthTesting"),
    "A forced coin raid uses temporary reward storage for every possible winner")
check(services.Workspace.MatchEventId == "Payday"
    and math.abs(services.Workspace.MatchRebirthPower - rng.Power(services.Workspace.MatchRebirths + 10)) < 1e-10,
    "A live weekly event adds its bonus rebirths to the raid's cache roll without changing the recorded leader count")
services.Workspace.TestEventId = nil
local savedWinnerCount = #(database.Player_201 and database.Player_201.Items or {})
inventory.SetExtractionItem(winner, table.clone(catalog.Coin))
winnerRoot.Inside = true
now += 20; services.RunService.Heartbeat:Fire(20)
storage.Save(winner)
check(storage.GetRebirths(winner) == 1 and #(database.Player_201 and database.Player_201.Items or {}) == savedWinnerCount,
    "Extracting a forced coin increments the winner's test rebirths without writing a real reward")
check(modules.ProgressionService.State(winner).Coins - winner.CoinsBeforeEvent == 120,
    "A raid prepared during a double-coin event pays double even after the event is switched off mid-raid")
services.UserInputService.GetFocusedTextBox = function() return {} end
check(input:_handleAction("ItemSlot1", Enum.UserInputState.Begin, {KeyCode = Enum.KeyCode.One}) == Enum.ContextActionResult.Pass,
    "Typing a coin count passes numeric keys to the focused text box")
services.UserInputService.GetFocusedTextBox = function() end


-- Drive the actual round heartbeat at expiry and last-survivor boundaries.
do
local function raidLimits()
    local function deploy()
        winnerRoot.Inside = false
        for _, who in {winner, loser, third, fourth} do who.Character:FindFirstChildOfClass("Humanoid").Health = 150 end
        now += 6; services.RunService.Heartbeat:Fire(6)
        for _, who in {winner, loser, third, fourth} do joinAtPad(who) end
services.RunService.Heartbeat:Fire(0.1)
now += 8; services.RunService.Heartbeat:Fire(8)
        now += 0.1; services.RunService.Heartbeat:Fire(0.1)
        now += 5; services.RunService.Heartbeat:Fire(5)
    end
    deploy()
    local deadline, savedBefore = services.Workspace.RaidEndsAt, #storage.GetItems(winner)
    check(deadline == now + 300, "The active raid starts with exactly five minutes on its server deadline")
    now = deadline - 0.1; services.RunService.Heartbeat:Fire(299.9)
    check(winner:GetAttribute("InRound") and inventory.CanUseEquipment(winner), "Raid remains playable immediately before its five-minute deadline")
    inventory.SetExtractionItem(winner, table.clone(catalog.Items[10]))
    now = deadline
    check(not inventory.CanUseEquipment(winner), "Equipment requests stop at the deadline before the next heartbeat")
    services.RunService.Heartbeat:Fire(0.1)
    check(not winner:GetAttribute("InRound") and not loser:GetAttribute("InRound") and not services.Workspace.RaidEndsAt
        and winnerRoot.Position.Z == 30 and #storage.GetItems(winner) == savedBefore,
        "Timeout returns the group to the lobby and discards the unextracted objective")
    local function beginClutch()
        deploy()
        check(services.Workspace.RaidClutch == false, "A new raid clears clutch state")
        services.Workspace.RaidEndsAt = now + 0.5
        inventory.SetExtractionItem(winner, table.clone(catalog.Items[10]))
        winnerRoot.Inside = true
        now += 0.2; services.RunService.Heartbeat:Fire(0.2)
        now += 0.3; services.RunService.Heartbeat:Fire(0.3)
        check(services.Workspace.RaidClutch == true and services.Workspace.RaidClutchCarrier == winner.UserId
            and winner:GetAttribute("InRound") and loser:GetAttribute("InRound"),
            "An in-progress extraction keeps the raid alive at zero")
        check(inventory.CanUseEquipment(winner) and inventory.CanUseEquipment(loser),
            "Both carrier and opponents can fight during clutch")
    end
    beginClutch()
    local beforeClutchReward = #storage.GetItems(winner)
    now += 19.3; services.RunService.Heartbeat:Fire(19.3)
    check(winner:GetAttribute("InRound"), "Clutch preserves extraction progress without completing early")
    now += 0.3; services.RunService.Heartbeat:Fire(0.3)
    check(not winner:GetAttribute("InRound") and not loser:GetAttribute("InRound")
        and #storage.GetItems(winner) == beforeClutchReward + 1 and services.Workspace.RaidClutch == false,
        "Finishing a clutch awards exactly one extraction and clears overtime")

    beginClutch()
    beforeClutchReward = #storage.GetItems(winner)
    winnerRoot.Inside = false
    now += 0.016; services.RunService.Heartbeat:Fire(0.016)
    check(not winner:GetAttribute("InRound") and not loser:GetAttribute("InRound")
        and #storage.GetItems(winner) == beforeClutchReward and services.Workspace.RaidClutch == false,
        "Leaving extraction during clutch loses the raid on the next server frame without decay grace")

    beginClutch()
    local otherBody = third.Character:FindFirstChildOfClass("Humanoid")
    local expiredDeadline = services.Workspace.RaidEndsAt
    otherBody.Health = 0; otherBody.Died:Fire()
    check(services.Workspace.RaidEndsAt == expiredDeadline and services.Workspace.RaidClutch,
        "A non-carrier death cannot award bonus time")
    -- Simulate InventoryService draining first, before RoundService sees Died.
    local _, droppedCache = inventory.DrainOnDeath(winner)
    winnerBody.Health = 0; winnerBody.Died:Fire()
    local bonusDeadline = services.Workspace.RaidEndsAt
    check(droppedCache and bonusDeadline == now + 20 and services.Workspace.RaidClutch == false
        and loser:GetAttribute("InRound") and inventory.CanUseEquipment(loser),
        "Carrier death grants exactly 20 seconds even when inventory has already dropped the cache")
    winnerBody.Died:Fire()
    check(services.Workspace.RaidEndsAt == bonusDeadline, "Repeated death callbacks cannot stack bonus time")
    inventory.SetExtractionItem(loser, droppedCache)
    loserRoot.Inside = true
    now += 1; services.RunService.Heartbeat:Fire(1)
    now = bonusDeadline; services.RunService.Heartbeat:Fire(0.1)
    check(services.Workspace.RaidClutch == true and services.Workspace.RaidClutchCarrier == loser.UserId,
        "The next carrier can enter another clutch after the 20-second recovery window")
    local loserBody = loser.Character:FindFirstChildOfClass("Humanoid")
    loserBody.Health = 0
    now += 0.016; services.RunService.Heartbeat:Fire(0.016)
    bonusDeadline = services.Workspace.RaidEndsAt
    check(bonusDeadline == now + 20 and not services.Workspace.RaidClutch,
        "Heartbeat detects a dead clutch carrier before Died is delivered")
    inventory.DrainOnDeath(loser); loserBody.Died:Fire()
    check(services.Workspace.RaidEndsAt == bonusDeadline, "Delayed Died does not duplicate Heartbeat's bonus")
    now = bonusDeadline; services.RunService.Heartbeat:Fire(20)
    check(not fourth:GetAttribute("InRound") and not services.Workspace.RaidEndsAt,
        "The recovery window expires normally when nobody begins extracting")
    loserRoot.Inside = false

    deploy()
    services.Workspace.RaidEndsAt = now + 0.3
    inventory.SetExtractionItem(winner, table.clone(catalog.Items[10])); winnerRoot.Inside = true
    now += 0.2; services.RunService.Heartbeat:Fire(0.2)
    now = services.Workspace.RaidEndsAt
    inventory.DrainOnDeath(winner); winnerBody.Health = 0; winnerBody.Died:Fire()
    check(services.Workspace.RaidEndsAt == now + 20 and loser:GetAttribute("InRound"),
        "Death exactly at the deadline grants recovery even before the first clutch heartbeat")
    now += 20; services.RunService.Heartbeat:Fire(20)

    deploy()
    services.Workspace.RaidEndsAt = now + 0.5
    inventory.SetExtractionItem(winner, table.clone(catalog.Items[10])); winnerRoot.Inside = true
    now += 0.2; services.RunService.Heartbeat:Fire(0.2)
    winnerRoot.Inside = false
    now += 0.3; services.RunService.Heartbeat:Fire(0.3)
    check(not winner:GetAttribute("InRound") and not services.Workspace.RaidClutch,
        "Residual extraction progress outside the zone does not qualify for clutch")

    deploy()
    services.Workspace.RaidEndsAt = now + 0.5
    inventory.SetExtractionItem(winner, table.clone(catalog.Items[10])); winnerRoot.Inside = true
    now += 0.2; services.RunService.Heartbeat:Fire(0.2)
    local beforeDeathDeadline = services.Workspace.RaidEndsAt
    winnerBody.Health = 0; inventory.DrainOnDeath(winner); winnerBody.Died:Fire()
    check(services.Workspace.RaidEndsAt == beforeDeathDeadline, "Death before zero does not add clutch time")
    now = beforeDeathDeadline; services.RunService.Heartbeat:Fire(0.3)
    deploy()
    for _, who in {loser, third, fourth} do
        local body = who.Character:FindFirstChildOfClass("Humanoid"); body.Health = 0; body.Died:Fire()
    end
    now += 0.1; services.RunService.Heartbeat:Fire(0.1)
    check(winner:GetAttribute("SoloSurvivor") and services.Workspace.RaidPlayersAlive == 1,
        "Eliminating all opponents enables the sole survivor's fast objective interactions")
    local claimed = false
    local fastHold = modules.CaptureHold.new(function(who) return who:GetAttribute("SoloSurvivor") and 1 or 5 end,
        function() return true end, function() claimed = true end, function() end)
    local start = now
    fastHold:Begin(winner, {}, start); fastHold:Tick(start + 0.99)
    check(not claimed, "Solo objective pickup still requires a full second")
    fastHold:Tick(start + 1)
    check(claimed, "Solo objective pickup completes at one second")
    inventory.SetExtractionItem(winner, table.clone(catalog.Items[10])); winnerRoot.Inside = true
    now += 0.9; services.RunService.Heartbeat:Fire(0.9)
    check(winner:GetAttribute("InRound"), "Solo extraction does not complete before one second on the floor")
    now += 0.1; services.RunService.Heartbeat:Fire(0.1)
    check(not winner:GetAttribute("InRound") and not winner:GetAttribute("SoloSurvivor"),
        "Solo extraction completes after one second and resets the survivor flag in the lobby")
end
raidLimits()
end
