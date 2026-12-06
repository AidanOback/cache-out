local range, display, geometry, registry = modules.ShootingRangeService, modules.ShootingRangeDisplay, modules.MapGeometry, modules.MapRegistry
local targets, inventory = modules.RangeTargets, modules.InventoryStore
local workspace = services.Workspace
local transform = CFrame.new(600, 35, -210) * CFrame.Angles(0, 0.65, 0)
local model = importNewRange(CFrame.new(-200, 90, 800) * CFrame.Angles(0, -0.9, 0), 1.3)
local lobby = object("Model"); lobby.Name = "TestLobby"
local hallway = object("Part"); hallway.Name, hallway.Size, hallway.CFrame, hallway.Parent = "RangeWalkway_Floor", Vector3.new(20, 1, 56), transform * CFrame.new(0, -0.5, -28), lobby
local roof = object("Part"); roof.Name, roof.Size, roof.CFrame, roof.Parent = "RangeWalkwayRoof", Vector3.new(20, 1, 56), transform * CFrame.new(0, 18.5, -28), lobby
local fixture = object("Part"); fixture.Name, fixture.Size, fixture.CFrame, fixture.Parent = "RangeWalkwayRoof_CeilingLight1", Vector3.new(3, 0.4, 1.8), transform * CFrame.new(0, 17, -40), lobby
local lens = object("Part"); lens.Name, lens.Size, lens.CFrame, lens.Parent = "Diffuser", Vector3.new(2.7, 0.12, 1.5), fixture.CFrame + -Vector3.yAxis * 0.25, fixture
local arena = {LobbyModel = lobby, LobbyConfig = modules.MapConfig.Lobby2, LobbyCFrame = transform}
local layout = display.Layout(model)
check(layout.New and math.abs(layout.Scale - 1.3) < 0.001, "Four-floor layout is recognized from earlier FBX markers at an arbitrary rotation and scale")
check(modules.RangeConnection.Build(model, layout, arena), "Earlier four-floor range connects to the lobby hallway")
layout = display.Layout(model)
check(math.abs(geometry.Span(hallway, transform.LookVector) - 24) < 0.001
    and (hallway.Position - transform:PointToWorldSpace(Vector3.new(0, -0.5, -12))).Magnitude < 0.001,
    "Hallway shrinks from 56 to 24 studs while preserving its lobby edge")
check((lens.Position - fixture.Position + Vector3.yAxis * 0.25).Magnitude < 0.001,
    "Shortening the hall moves nested light diffusers with their housings")
local _, entryHigh = geometry.Bounds(layout.Entrance, transform)
check(math.abs(entryHigh.Y) < 0.001 and math.abs(entryHigh.Z + 24) < 0.001
    and math.abs(geometry.Span(layout.Entrance, transform.RightVector) - 17) < 0.001,
    "Range threshold exactly matches hallway floor height, end edge and clear opening width")
check(model:FindFirstChild("LobbyEntranceHeader") ~= nil, "A fitted header closes the height gap beneath the hallway roof")
range.Layout = layout
check(range.Contains(layout.Frame:PointToWorldSpace(Vector3.new(0, 4, 0)))
    and not range.Contains(transform:PointToWorldSpace(Vector3.new(0, 4, -23)))
    and range.Contains(layout.Frame:PointToWorldSpace(Vector3.new(20, 20, 150) * layout.Scale)),
    "Practice includes all floors and exterior stairs but excludes the approach hallway")
for _, child in workspace:GetChildren() do child.Parent = nil end
model.Parent, lobby.Parent = workspace, workspace
local wide = object("Model"); wide.Name, wide.Parent = "ShootingRangeNew_Roblox_WideStairs", workspace
local old = object("Model"); old.Name, old.Parent = "CacheOut_ShootingRange", workspace
check(range.FindModel(workspace) == model, "The prepared earlier design takes priority over the wider-stair import")
arena.World, arena.LobbyCenter, arena.LobbyMaxX, arena.LobbyScale = object("Folder"), transform.Position, 700, 1
arena.GetLobbyCFrame = function() return transform * CFrame.new(0, 4, 0) end
check(range.Initialize(arena, function() end, function() end, function() end), "Full range initialization wires the new geometry and practice systems")
check(wide.Parent == old.Parent and old.Parent.Parent == services.ServerStorage
    and model:GetAttribute("ActiveShootingRange"), "Both obsolete range designs are retired outside Workspace; only the earlier four-floor import is active")
local botFloors, glass, boards, lights, buttons = {0, 0}, 0, 0, 0, {}
for _, part in model:GetDescendants() do
    if part:GetAttribute("PracticeFloor") then botFloors[part:GetAttribute("PracticeFloor")] += 1 end
    if part:IsA("BasePart") and part.Material == Enum.Material.Glass then
        glass += 1
        check(part.Transparency == 0.72 and part.CanCollide, "Glass remains transparent and physically solid")
    end
    if part:GetAttribute("RangeRecoilBoard") then boards += 1 end
    if part:IsA("Light") then lights += 1 end
    if part:GetAttribute("RangeSpawnButton") then table.insert(buttons, part) end
end
check(botFloors[1] == 24 and botFloors[2] == 8 and model:GetAttribute("PracticeBots") == 32,
    "All 24 floor-one pads and eight floor-two lane endpoints receive bots")
check(glass > 0 and boards == 4 and lights == 32 and #buttons == 4,
    "Range has transparent glass, four recoil boards, 32 ceiling lights and four shootable stations")
local visitor = player(9960); inventory.SetupPlayer(visitor)
local character = object("Model"); visitor.Character = character
local root = object("Part"); root.Name, root.Parent = "HumanoidRootPart", character
local head = object("Part"); head.Name, head.Parent = "Head", character
local body = object("Humanoid"); body.Health, body.Parent = 150, character
local station = targets.Buttons[buttons[1]]
root.CFrame = station.Frame * CFrame.new(110 * station.Scale, 3, 0); head.CFrame = root.CFrame + Vector3.yAxis
now += 100
check(not targets.HitButton(visitor, buttons[1], now), "A lobby player cannot remotely activate a target station")
visitor:SetAttribute("InShootingRange", true)
check(targets.HitButton(visitor, buttons[1], now) and #targets.Sessions[visitor] == 10,
    "A legitimate third-floor station hit creates ten targets owned by that player")
check(not targets.HitButton(visitor, buttons[2], now + 0.1), "Shooting another station cannot bypass the spawn cooldown")
local flying = targets.Sessions[visitor][1]
local start = flying:GetPivot().Position
targets.NextMotionAt = 0; targets.Update(now + 0.1)
local frame = flying:GetPivot()
check((frame.Position - start).Magnitude > 0
    and frame.LookVector:Dot((head.Position - frame.Position).Unit) > 0.999
    and flying:GetAttribute("RangeTargetOwner") == visitor.UserId,
    "Air targets move under server control and keep their broad faces pointed toward their shooter")
check(not targets.HitButton(visitor, buttons[2], now + 2) and buttons[2].Transparency == 1 and not buttons[2].CanQuery,
    "Active drill hides all start buttons and rejects a second session")
local activeTargets = table.clone(targets.Sessions[visitor])
for _, model in activeTargets do
    check(model.PrimaryPart.Size.X >= 5.6, "Flying targets use four-times larger dimensions")
    local state = targets.States[model]
    check(state.Body.MaxHealth == 150 and state.Body.Health == 150, "Each flying target starts with 150 health")
    state.Body:TakeDamage(149)
    check(model.Parent ~= nil and state.Body.Health == 1, "A target survives until all 150 health has been depleted")
    state.Body:TakeDamage(1)
end
check(targets.Sessions[visitor] == nil and buttons[2].Transparency == 0 and buttons[2].CanQuery,
    "Destroying all targets restores the start buttons without respawning targets")
check(targets.HitButton(visitor, buttons[2], now + 3), "A completed drill can be started again")
root.CFrame += -Vector3.yAxis * 20
check(not targets.HitButton(visitor, buttons[3], now + 4), "Station activation rejects a player on the wrong floor")
root.CFrame += Vector3.yAxis * 20
visitor:SetAttribute("InShootingRange", false)
targets.Update(now + 5)
local remaining = 0
for _, target in targets.Sessions[visitor] or {} do if target.Parent then remaining += 1 end end
check(remaining == 0, "Leaving practice removes the player's flying targets")
visitor:SetAttribute("InShootingRange", true)
check(targets.HitButton(visitor, buttons[4], now + 6), "All four sides can start a target session")
targets.Update(now + 187)
check(targets.Sessions[visitor] == nil, "Larger target sessions expire after three minutes")
targets.RemovePlayer(visitor)
check(targets.Sessions[visitor] == nil and targets.ButtonTimes[visitor] == nil, "Disconnect cleanup releases target ownership and cooldown records")
local strafe = registry.FindPart(model, "BotStrafeButton")
check(strafe and strafe.CanCollide == false, "First floor has a shootable strafe switch without blocking movement")
check(not targets.HitButton(visitor, strafe, now + 200), "Strafe switch rejects shots initiated from another floor")
root.CFrame = layout.Frame * CFrame.new(0, 3, 24 * layout.Scale)
check(targets.HitButton(visitor, strafe, now + 201), "First-floor switch enables bot strafing through the existing shot handler")
check(not targets.HitButton(visitor, strafe, now + 201), "Shotgun pellets cannot toggle strafing repeatedly on one shot")
local moving, upper, chosen, trajectories = 0, 0, nil, {}
for bot, state in targets.States do
    if not bot:IsDescendantOf(model) then continue end
    if bot:GetAttribute("PracticeFloor") == 1 and state.Motion then moving += 1; chosen = state end
    if bot:GetAttribute("PracticeFloor") == 2 and state.Motion then upper += 1 end
    if state.Motion then
        local offset = targets.MotionOffset(state.Motion, state.Motion.StartedAt + 1):Dot(state.Motion.Axis)
        for _, prior in trajectories do check(math.abs(offset-prior) > 0.0001, "Bots follow independent strafing trajectories") end
        table.insert(trajectories, offset)
    end
end
check(moving == 24 and upper == 8, "Strafing affects all 32 bots, with smaller travel in the upper lanes")
targets.NextMotionAt = 0; targets.Update(chosen.Motion.StartedAt + chosen.Motion.Period / 4)
check((chosen.Model:GetPivot().Position - chosen.Motion.Home.Position).Magnitude > 0, "Enabled bots actually move away from their home positions")
targets.Break(chosen); targets.Respawn(chosen)
check(chosen.Motion and chosen.Body.Health == 150, "Bot strafing persists after it is killed and respawned")
local home = chosen.Motion.Home.Position
check(targets.HitButton(visitor, strafe, now + 203) and not chosen.Motion and (chosen.Model:GetPivot().Position-home).Magnitude < .001,
    "Shooting the switch again returns bots to their home positions and stops strafing")
local reset = registry.FindPart(model, "BotResetButton")
check(reset and reset ~= strafe and not reset.CanCollide, "A separate shootable reset control is available on floor one")
targets.HitButton(visitor, strafe, now + 205)
targets.Break(chosen)
check(targets.HitButton(visitor, reset, now + 207), "The reset button stops an active strafe session")
local resetCount = 0
for bot, state in targets.States do
    if bot:IsDescendantOf(model) and state.StrafePattern and not state.Motion and not state.Broken
        and state.Body.Health == state.Health and (bot:GetPivot().Position-state.Home.Position).Magnitude < .001 then resetCount += 1 end
end
check(resetCount == 32, "Reset restores every bot's home position, health and stationary state, including a killed bot")
check(targets.HitButton(visitor, reset, now + 209) and not chosen.Motion, "Resetting again never enables movement")
visitor:SetAttribute("InRound", true)
check(not targets.HitButton(visitor, strafe, now + 205), "Raid participants cannot control practice bots")
visitor:SetAttribute("InRound", false)

inventory.ResetForRound(visitor)
inventory.Equip(visitor, 2)
check(not inventory.AddPickup(visitor, "Fist") and inventory.GetData(visitor).Inventory[2] == nil
    and inventory.GetEquippedWeapon(visitor) == modules.ItemConfig.Unarmed and inventory.DropEquipped(visitor) == nil,
    "Default fists cannot be picked up, carried, dropped or duplicated")
check(not table.find(modules.ChestConfig.NormalUtilities, "Fist") and not table.find(modules.ItemConfig.MeleeLoot, "Fist")
    and not modules.ProgressionRules.Weapon("Fist"), "Fists are absent from chests, melee loot and the unlock catalog")
inventory.Equip(visitor, 5)
check(inventory.GetEquippedWeapon(visitor).Id == "Fist" and inventory.GetState(visitor).Items[5] == false,
    "Any empty numbered slot equips unarmed combat while remaining empty in the inventory snapshot")
inventory.Equip(visitor, 1); inventory.ConsumeRound(visitor)
check(inventory.ToggleRangeAmmo(visitor) and inventory.GetState(visitor).RangeInfiniteAmmo,
    "The server accepts the range-only infinite magazine toggle")
local magazine = inventory.GetEquippedWeapon(visitor).LoadedAmmo
for index = 1, 30 do inventory.ConsumeRound(visitor) end
check(inventory.GetEquippedWeapon(visitor).LoadedAmmo == magazine, "Infinite practice ammo never drains a magazine")
inventory.ToggleRangeAmmo(visitor); inventory.ConsumeRound(visitor)
check(inventory.GetEquippedWeapon(visitor).LoadedAmmo == magazine - 1, "Turning infinite ammo off restores magazine consumption")
inventory.ToggleRangeAmmo(visitor)
visitor:SetAttribute("InRound", true)
check(not inventory.ToggleRangeAmmo(visitor) and not inventory.HasInfiniteMagazine(visitor), "Raid state takes priority even if a stale range flag is present")
inventory.ConsumeRound(visitor)
check(inventory.GetEquippedWeapon(visitor).LoadedAmmo == magazine - 1, "A practice setting cannot grant infinite magazines during a raid")
visitor:SetAttribute("InRound", false); visitor:SetAttribute("InShootingRange", false)
check(not inventory.ToggleRangeAmmo(visitor), "The range ammo toggle is unavailable in the lobby")

for id, weapon in modules.WeaponConfig.Weapons do
    local hip, ads = modules.RecoilProfile.Path(id, false), modules.RecoilProfile.Path(id, true)
    local previous, total = 0, Vector2.zero
    for shot = 1, #modules.RecoilProfile.Pattern(weapon) do
        local interval = shot == 1 and 1 or 60 / weapon.Rpm
        total = modules.RecoilProfile.Recover(total, interval, interval)
        previous = modules.RecoilProfile.NextIndex(previous, 0, shot == 1 and 1 or 60 / weapon.Rpm, weapon)
        total += modules.RecoilProfile.Step(weapon, previous, false)
        check((hip[shot].Control - total).Magnitude < 0.00001
            and (hip[shot].Kick + hip[shot].Control).Magnitude < 0.00001
            and (ads[shot].Control - total * (weapon.ScopedRecoilMultiplier or 1)).Magnitude < 0.00001,
            id .. " recoil board matches the actual hip/ADS camera pattern at shot " .. shot)
    end
end
for _, id in {"Pistol", "Knife", "Scythe", "Medkit", "HeartbeatSensor"} do
    local held = modules.WeaponModels.Build(id, true)
    local clean = true
    for _, part in held:GetChildren() do clean = clean and not part.Name:find("Glove") and not part.Name:find("Sleeve") and not part.Name:find("Cuff") end
    check(clean, id .. " floats without modeled hands or sleeves")
end
local fists = modules.WeaponModels.Build("Fist", true)
check(#fists:GetChildren() == 1 and fists:FindFirstChild("BlockyFist").Shape == Enum.PartType.Block,
    "Unarmed view uses one plain Roblox block arm")

local oldPlayer, oldCamera, oldAdded = services.Players.LocalPlayer, workspace.CurrentCamera, workspace.DescendantAdded
local user = object("Player"); user.UserId = 9961
local playerGui = object("PlayerGui"); playerGui.Parent = user
services.Players.LocalPlayer = user
local camera = object("Camera"); camera.CFrame = layout.Frame * CFrame.new(0, 60, 0); workspace.CurrentCamera = camera
workspace.DescendantAdded = signal()
table.clear(modules.MenuState.Active)
local input = {ActionBegan = signal(), KeybindChanged = signal(), GetKeybind = function() return Enum.KeyCode.E end}
local held, requests = {Id = "Pistol"}, 0
local clientInventory = {StateChanged = signal(), GetEquippedItem = function() return held end,
    _request = function(_, action) if action == "RangeAmmo" then requests += 1 end end}
local coach = modules.RangePracticeController.new(input, clientInventory)
local hint = coach.Gui:FindFirstChildOfClass("TextButton")
check(not hint.Visible, "Practice ammo hint stays hidden in the lobby")
input.ActionBegan:Fire("RangeAmmo")
check(requests == 0, "Range input callback does nothing outside practice")
user:SetAttribute("InShootingRange", true); user:GetAttributeChangedSignal("InShootingRange"):Fire()
input.ActionBegan:Fire("RangeAmmo")
check(hint.Visible and hint.Text:find("E /") and requests == 1, "Range hint displays the rebound key and invokes the existing server action")
local boardCount = 0
for _, record in coach.Boards do
    boardCount += 1
    check(record.Gui.Enabled and record.Gui.Adornee and #record.Gui:GetDescendants() > 20,
        "Each physical recoil panel receives the held gun's two locally drawn practice graphs")
end
check(boardCount == 4, "Client recoil coach tracks all four authored boards")
held = {Id = "Fist"}; clientInventory.StateChanged:Fire()
for _, record in coach.Boards do
    local prompt = false
    for _, child in record.Gui:GetDescendants() do if child:IsA("TextLabel") and child.Text == "Equip a gun" then prompt = true end end
    check(prompt, "Empty-slot fists replace gun recoil instructions with the equip prompt")
end
local thinBoard = object("Part"); thinBoard.Size, thinBoard.CFrame = Vector3.new(40, 12, 0.5), CFrame.new()
check(modules.RangePracticeController.BoardFace(thinBoard, Vector3.new(0, 0, 10)) == Enum.NormalId.Back
    and modules.RangePracticeController.BoardFace(thinBoard, Vector3.new(0, 0, -10)) == Enum.NormalId.Front,
    "Recoil graphics choose the visible broad face from either side")
services.Players.LocalPlayer, workspace.CurrentCamera, workspace.DescendantAdded = oldPlayer, oldCamera, oldAdded

-- Reproduce the user's scene: old range deleted, only the WideStairs import remains.
model.Parent = nil
local installed = importWideRange(CFrame.new(-300, 20, 200), 1)
installed.Parent = workspace
check(range.FindModel(workspace) == installed,
    "The user's ShootingRangeNew_Roblox_WideStairs import is discovered without an older range or prepared replacement")
local moved, pushed = 0, 0
check(range.Initialize(arena, function(_, cf) root.CFrame = cf; moved += 1 end,
    function(who) who:SetAttribute("Queued", false) end, function() pushed += 1 end),
    "The actual wider-stairs FBX markers initialize the existing connection and practice systems")
local _, wideEntry = geometry.Bounds(range.Layout.Entrance, transform)
check(installed:GetAttribute("ConnectedToLobby") and installed:GetAttribute("PracticeBots") == 32
    and math.abs(wideEntry.Y) < 0.001 and math.abs(wideEntry.Z + 24) < 0.001,
    "The installed range meets the shortened hallway at the same height and edge and receives its bots")
local travelRemote
for _, instance in objects do if instance.Name == "LobbyTravelRequest" then travelRemote = instance end end
now += 1000
visitor:SetAttribute("InShootingRange", false); visitor:SetAttribute("Queued", true)
check(travelRemote.OnServerInvoke(visitor, "Range") and moved == 1 and pushed == 1
    and visitor:GetAttribute("InShootingRange") and not visitor:GetAttribute("Queued") and range.Contains(root.Position),
    "The real lobby Range remote teleports into the connected wide-stairs range and activates practice equipment")
now += 1
check(travelRemote.OnServerInvoke(visitor, "Lobby") and moved == 2 and pushed == 2
    and not visitor:GetAttribute("InShootingRange"), "The real Back to lobby action exits the installed range")
local savedLayout = range.Layout
range.Layout = nil; now += 1
local accepted, reason = travelRemote.OnServerInvoke(visitor, "Range")
check(not accepted and reason:find("Range unavailable"), "Missing range initialization gives the Range button a useful error")
range.Layout = savedLayout
local savedCharacter = visitor.Character
visitor.Character = nil; now += 1
local queued, queueReason = travelRemote.OnServerInvoke(visitor, "Queue")
check(not queued and queueReason:find("character is still loading"), "Play explains why an unspawned player cannot queue")
now += 1
local travelled, travelReason = travelRemote.OnServerInvoke(visitor, "Range")
check(not travelled and travelReason:find("character is still loading") and moved == 2,
    "An unspawned range visitor receives the real refusal without teleport or inventory changes")
visitor.Character = savedCharacter
