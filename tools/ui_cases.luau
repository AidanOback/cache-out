-- Instantiate the actual UI builders, then drive their native button callbacks.
local oldPlayer, oldCamera = services.Players.LocalPlayer, services.Workspace.CurrentCamera
local menu = modules.MenuState
table.clear(menu.Active)
local user = object("Player"); user.Name, user.DisplayName, user.UserId = "UITester", "UI Tester", -9200
user.CharacterAdded = signal()
user:SetAttribute("InRound", false); user:SetAttribute("InShootingRange", false)
local playerGui = object("PlayerGui"); playerGui.Parent = user
services.Players.LocalPlayer = user
local camera = object("Camera"); camera.ViewportSize = Vector2.new(1280, 720)
services.Workspace.CurrentCamera = camera
local profile = {Level = 3, Coins = 240, LevelXP = 40, NextLevelXP = 100, Wins = 2, Losses = 3,
    Kills = 8, Deaths = 3, Games = 5, Claimed = {}, Loadout = {}, Status = "Saved"}
local requests = {}
services.ReplicatedStorage.WaitForChild = function(_, name)
    return {InvokeServer = function(_, action)
        table.insert(requests, {Name = name, Action = action})
        if name == "LobbyTravelRequest" then return action ~= "Customize", "Coming soon" end
        return {Stats = profile, Items = {}, Market = {Listings = {}, More = false}}
    end}
end
local input = {
    GetActionDefinitions = function() return {{name = "Jump", label = "Jump"}, {name = "Inventory", label = "Inventory"}} end,
    GetKeybind = function() return Enum.KeyCode.E end, GetToggleSprint = function() return false end,
}
local cameraSettings = {GetSensitivity = function() return 1 end, GetFieldOfView = function() return 90 end,
    GetAdvancedSensitivity = function() return false end, GetSensitivityX = function() return 1 end,
    GetSensitivityY = function() return 1 end, GetLeftHanded = function() return false end}
local function findButton(root, text)
    for _, child in root:GetDescendants() do if child:IsA("TextButton") and child.Text == text then return child end end
    error("UI button missing: " .. text)
end

local inventory = setmetatable({_items = {}, _slotButtons = {}, _ammoLabels = {}, _isOpen = false, _inRound = false,
    _inputController = input, _securedItems = {}, _saveStatus = "Saved", _request = function() end}, modules.InventoryController)
inventory:_createInterface()
inventory:OpenGear()
check(inventory._overlay.Visible and inventory._title.Text == "Gear" and #inventory._storageRows == 1,
    "Actual Gear builder opens its redesigned empty collection")
inventory._gearTabButtons.Notebook.Activated:Fire()
check(inventory._notebookMode and #inventory._storageRows == #modules.ExtractionCatalog.Items,
    "Notebook button renders all collection entries through the real UI callback")
inventory._securedItems = {record("one", 2), record("two", 2), record("three", 2)}
inventory._gearTabButtons.Collection.Activated:Fire()
check(not inventory._notebookMode and #inventory._storageRows == 1,
    "Collection arranges three saved items into one three-column card row without dropping an item")
inventory._search.Text = "no-such-item"
inventory._search:GetPropertyChangedSignal("Text"):Fire()
check(#inventory._storageRows == 1 and inventory._storageRows[1].Text:find("No items match"),
    "Typing a search updates the real collection and explains an empty result")
check(inventory._search.ZIndex > inventory._modal.ZIndex,
    "The Gear search box renders above its opaque modal under global Z ordering")
inventory._search.Text = ""
inventory._search:GetPropertyChangedSignal("Text"):Fire()
check(#inventory._storageRows == 1 and #inventory._securedItems == 3,
    "Clearing search restores all three saved items without mutating the collection")
local gearClose = inventory._modal:FindFirstChild("Close")
check(gearClose:FindFirstChild("IconClose").ZIndex > gearClose.ZIndex, "The Gear close icon is above its button surface")
inventory._modal:FindFirstChild("Close").Activated:Fire()
check(not inventory._isOpen and menu.Panel() == nil, "Gear's close icon releases the menu owner")

inventory._inRound = true
inventory._items = {{Id = "Knife"}, false, {Id = "Pistol", LoadedAmmo = 7}, false, false}
inventory._equippedSlot = 3
inventory:SetOpen(true)
check(#inventory._slotButtons == 5 and inventory._slotVisuals[3].Ammo.Text == ""
    and not inventory._slotVisuals[5].Magazine.Visible,
    "Field inventory renders five slots without redundant ammunition counts")
check(inventory._subtitle.Text:find("2 of 5") and not inventory._subtitle.Text:find("1 melee"),
    "Inventory reports occupied slots without advertising removed category restrictions")
check(inventory._modal.BackgroundTransparency == 0.25 and inventory._equipmentPanel.BackgroundTransparency == 0.25,
    "Expanded inventory panels use 75 percent opacity")
check(not inventory._equipmentPanel.Visible and not inventory._slotVisuals[3].Name.Visible,
    "Equipped gear does not expose stats or a gun name before hover")
inventory._slotButtons[3].MouseEnter:Fire()
check(inventory._equipmentPanel.Visible and inventory._equipmentName.Text == "Glock 17"
    and inventory._equipmentInfo.Text:find("DAMAGE    16", 1, true) and inventory._equipmentPanel.Position.X.Offset > inventory._modal.Size.X.Offset,
    "Hover reveals current weapon stats outside the inventory's right edge")
inventory._slotButtons[3].MouseLeave:Fire()
inventory._slotButtons[2].MouseEnter:Fire()
check(not inventory._equipmentPanel.Visible and not inventory._slotVisuals[3].Name.Visible,
    "Leaving a gun or hovering an empty slot hides its name and stats")
inventory._slotButtons[2].MouseLeave:Fire()
for _, viewport in {Vector2.new(800, 600), Vector2.new(1280, 720), Vector2.new(2560, 1080)} do
    camera.ViewportSize = viewport; inventory:_updateHotbarScale()
    local scale = inventory._modalScale.Scale
    local left = viewport.X / 2 + inventory._modal.Position.X.Offset - 410 * scale
    check(inventory._modal.Position.X.Scale == 0.5 and inventory._modal.Position.X.Offset == 0,
        "Field inventory is horizontally centered at width " .. viewport.X)
    check(left >= 15 and left + 1140 * scale <= viewport.X - 15,
        "Inventory and external hover stats fit together at width " .. viewport.X)
end
camera.ViewportSize = Vector2.new(1280, 720); inventory:_updateHotbarScale()
local common, standard, rare = modules.ItemConfig.EquipmentRarities.Common.Color, modules.ItemConfig.EquipmentRarities.Standard.Color, modules.ItemConfig.EquipmentRarities.Rare.Color
check(inventory:_getSlotColor(1) == standard and inventory:_getSlotColor(2) == common
    and inventory:_getSlotColor(3)[1] ~= common[1] and inventory._slotVisuals[3].Button.BackgroundTransparency == 0,
    "Rarity cards use subdued tints and selection uses a gentle highlight")
for _, id in {"Scythe", "Deagle", "Sniper"} do
    inventory._items[4] = {Id = id}
    check(inventory:_getSlotColor(4) == rare, id .. " uses the red rare hotbar color")
end
inventory._items[4] = false
inventory._equippedSlot = 5; inventory:_refreshHotbar()
check(inventory:GetEquippedItem() == modules.ItemConfig.Unarmed and inventory._slotVisuals[5].Button.BackgroundColor3[1] ~= common[1]
    and inventory:_getSlotColor(3) == common, "Selecting an empty card supplies fists and moves the subtle selection highlight off the grey pistol")
inventory._equippedSlot = 3; inventory:_refreshHotbar()
local preview = inventory._slotButtons[3]:FindFirstChildOfClass("ViewportFrame")
preview.AbsoluteSize = Vector2.new(36, 94); preview:GetPropertyChangedSignal("AbsoluteSize"):Fire()
local bounds, extent = preview:FindFirstChildOfClass("Model"):GetBoundingBox()
local fitCamera = preview.CurrentCamera
local halfVertical = math.rad(fitCamera.FieldOfView / 2)
local halfHorizontal = math.atan(math.tan(halfVertical) * 36 / 94)
check((fitCamera.CFrame.Position - bounds.Position).Magnitude * math.sin(halfHorizontal) > extent.Magnitude / 2
    and preview.ClipsDescendants and inventory._slotButtons[3].ClipsDescendants,
    "Even a narrow inventory viewport contains the complete weapon bounds and clips its contents to the card")
services.UserInputService.GetMouseLocation = function() return Vector2.new(500, 300) end
function playerGui:GetGuiObjectsAtPosition() return {} end
local dragRequest
inventory._request = function(_, action, first, second) dragRequest = {action, first, second} end
for slot, button in inventory._slotButtons do
    button.AbsolutePosition = Vector2.new(480 + (slot - 1) * 150, 280)
    button.AbsoluteSize = Vector2.new(140, 192)
end
inventory:_beginDrag(1, inventory._slotButtons[1])
check(not inventory._dragPreview.Visible, "Clicking a card waits for drag movement before showing a clone")
inventory._hoveredSlot = 2
inventory:_updateDrag(Vector2.new(1100, 300))
check(inventory._dragPreview.Rotation == 0 and inventory._dragPreview.Position.X.Offset == 1080,
    "Drag preserves the grab offset without rotating or jumping to the cursor center")
inventory:_finishDrag(Vector2.new(1100, 300))
check(dragRequest[1] == "Swap" and dragRequest[2] == 1 and dragRequest[3] == 5,
    "Dragging onto an empty fifth slot sends its exact slot index to the server")
inventory:SetOpen(false)
inventory._inRound, inventory._items = false, {}

local originalFindRemote = services.ReplicatedStorage.FindFirstChild
local travelAvailable = false
services.ReplicatedStorage.FindFirstChild = function(self, name)
    if name == "LobbyTravelRequest" then
        return travelAvailable and self:WaitForChild(name) or nil
    end
    return originalFindRemote(self, name)
end
local lobby = modules.LobbyController.new(inventory, cameraSettings)
check(lobby.Gui.Parent == playerGui and lobby.Nav.Visible and #lobby.NavButtons == 7 and lobby.Travel == nil,
    "Lobby UI and Play build while the travel remote is unavailable")
lobby.NavButtons[1].Activated:Fire()
check(lobby.CursorHint.Text:find("Lobby is starting") and not lobby.TravelBusy,
    "Play gives startup feedback without hanging when the remote has not arrived")
travelAvailable = true
lobby.NavButtons[1].Activated:Fire()
check(lobby.Travel ~= nil and requests[#requests].Action == "Queue",
    "The existing Play button recovers when the travel remote arrives")
services.ReplicatedStorage.FindFirstChild = originalFindRemote
local travel = lobby.Travel
lobby.Travel = {InvokeServer = function() return false, "Range model unavailable" end}
lobby:TravelTo("Range")
check(lobby.CursorHint.Text == "Range model unavailable", "The Range button displays a server refusal instead of failing silently")
lobby.Travel = {InvokeServer = function() return false, "Your character is still loading." end}
lobby:TravelTo("Queue")
check(lobby.CursorHint.Text == "Your character is still loading.", "Play reports a missing character instead of silently rejecting the queue")
lobby.Travel = {InvokeServer = function() return true end}
lobby:TravelTo("Queue")
check(lobby.CursorHint.Text == "", "Successful queue travel clears the previous refusal")
lobby.Travel = travel
lobby:UpdateStats(profile)
check(#lobby.NavButtons == 7 and not menu.Active.Cursor and lobby.Held == nil,
    "Lobby starts with seven clickable icon buttons and native lobby pointer behavior, without held menu props")
check(lobby.Nav.Position.Y.Offset == -12 and lobby.Nav.BackgroundTransparency >= 0.5
    and lobby.NavButtons[1].Position.Y.Offset + lobby.NavButtons[1].Size.Y.Offset < lobby.NavButtons[2].Position.Y.Offset,
    "The translucent lobby dock sits at the bottom with Play above the other actions")
lobby.NavButtons[2].Activated:Fire()
check(lobby.Page == "Events" and lobby.Modal.Visible, "A single click opens Events immediately")
lobby:Open(nil)
lobby.NavButtons[1].Activated:Fire()
check(requests[#requests].Action == "Queue", "Play uses the existing server queue action")
for _, page in {"Weapons", "Market", "Customize", "Stats"} do
    lobby:Open(page)
    check(lobby.Title.Text == page and #lobby.Rows > 0, "Actual lobby builder renders the " .. page .. " page")
end
lobby:Open("Weapons")
local previews = 0
for _, child in lobby.Scroll:GetDescendants() do if child:IsA("ViewportFrame") then previews += 1 end end
check(previews == #modules.ProgressionConfig.Weapons, "Every weapon catalog card displays its actual model preview")
do
    local fit, locked, heading = 0, 0, false
    for _, child in lobby.Scroll:GetDescendants() do
        if child:IsA("TextButton") and child.Text == "Fit" then fit += 1 end
        if child:IsA("TextLabel") and child.Text == "Gun attachments" then heading = true end
        if child:IsA("TextLabel") and child.Text == "Long Barrel" then locked += 1 end
    end
    check(heading and fit == 2 and locked == 1, "The Weapons page lists every attachment and offers the ones a level 3 player has unlocked")
    findButton(lobby.Scroll, "Fit").Activated:Fire()
    check(requests[#requests].Name == "LobbyRequest" and requests[#requests].Action == "Attachment", "Fitting an attachment asks the server, which decides")
    profile.Loadout.Attachment = "ExtendedMag"
    lobby:Open("Weapons")
    findButton(lobby.Scroll, "Fitted (press to remove)").Activated:Fire()
    check(requests[#requests].Action == "Attachment", "A fitted attachment can be removed from the same card")
    profile.Loadout.Attachment = nil
end
lobby:Open(nil)
local settings = setmetatable({_inputController = input, _cameraController = cameraSettings,
    _keybindButtons = {}, _isOpen = false}, modules.SettingsMenu)
settings:_createInterface()
local shortcut = playerGui:FindFirstChild("SettingsShortcutGui")
check(shortcut.ScreenInsets == Enum.ScreenInsets.DeviceSafeInsets and shortcut:FindFirstChild("SettingsGear").Position.Y.Offset == 8,
    "Settings uses the top device-safe strip above the player list")
settings:SetOpen(true)
local settingsRoot = settings._overlay:GetChildren()[1]
local cameraPage, skyPage, controlsPage = settingsRoot:FindFirstChild("CameraPage"), settingsRoot:FindFirstChild("SkyPage"), settingsRoot:FindFirstChild("ControlsPage")
check(cameraPage.Visible and not skyPage.Visible and not controlsPage.Visible, "Settings opens a dedicated Camera page")
findButton(settingsRoot, "Sky").Activated:Fire()
check(skyPage.Visible and not cameraPage.Visible, "Sky tab hides the camera controls")
local nebula
for _, child in skyPage:GetChildren() do
    if child:IsA("TextButton") and child.Text:find("Nebula galaxy") then nebula = child end
end
nebula.Activated:Fire()
check(services.Lighting:GetAttribute("SkyPreset") == "Nebula", "Nebula button applies its real sky preset")
findButton(skyPage, "Real-time sky: Off").Activated:Fire()
services.Lighting:GetAttributeChangedSignal("SyncRealTime"):Fire()
services.Lighting:GetAttributeChangedSignal("SkyPreset"):Fire()
check(services.Lighting:GetAttribute("SyncRealTime") and services.Lighting.ClockTime == 21.5,
    "The actual Sky sync button applies the device clock immediately")
findButton(skyPage, "Real-time sky: On").Activated:Fire()
check(not services.Lighting:GetAttribute("SyncRealTime") and services.Lighting:GetAttribute("SkyPreset") == "Nebula",
    "Turning time sync off restores the previous manual sky preset")
findButton(settingsRoot, "Controls").Activated:Fire()
check(controlsPage.Visible and not skyPage.Visible and controlsPage.CanvasSize.Y.Offset > 0,
    "Controls tab keeps the rebind rows in their own scrolling page")
settings:SetOpen(false)

local results = modules.ResultToast.new()
for _, outcome in {{Won = true, UnlockedOdds = 500, Stats = profile}, {Won = false, Reason = "Eliminated"},
    {Won = false, Reason = "Timeout"}, {Won = false, Reason = "OpponentExtracted", Text = "A rival extracted."}} do
    results:Show(outcome)
    local expected = modules.ResultToast.Describe(outcome)
    check(results.Title.Text == expected and results.Overlay.Visible and menu.Panel() == "Results",
        "Server result opens the correct " .. expected .. " screen and owns menu input")
    findButton(results.Root, "Continue").Activated:Fire()
    check(not results.Overlay.Visible and menu.Panel() == nil, "Continue dismisses the result without changing gameplay state")
end

-- The result modal fits within the safe area at common desktop window sizes.
for _, size in {Vector2.new(800, 600), Vector2.new(1280, 720), Vector2.new(1920, 1080)} do
    results.Overlay.AbsoluteSize = size
    results.Overlay:GetPropertyChangedSignal("AbsoluteSize"):Fire()
    local scale = results.Root:FindFirstChildOfClass("UIScale").Scale
    check(560 * scale <= size.X - 32 and 450 * scale <= size.Y - 32, "Results fit within the " .. size.X .. "x" .. size.Y .. " safe area")
end
results:Show({Won = false, Reason = "Timeout"})
local saved = {}
modules.InterfaceVisibility.Refresh(user, playerGui:GetChildren(), saved)
check(not lobby.Gui.Enabled and not inventory._screenGui.Enabled and playerGui:FindFirstChild("ResultsGui").Enabled,
    "Results suppress other game menus and HUD layers while remaining visible")
results:Close()
modules.InterfaceVisibility.Refresh(user, playerGui:GetChildren(), saved)
check(lobby.Gui.Enabled and inventory._screenGui.Enabled, "Closing results restores the other interface layers")
do
    local originalGetPlayers, originalPlayerAdded = services.Players.GetPlayers, services.Players.PlayerAdded
    services.Players.PlayerAdded = signal()
    local avatar = object("Model"); avatar.Name = "Avatar"
    avatar.DescendantAdded = signal()
    local human = object("Humanoid"); human.RigType, human.Parent = Enum.HumanoidRigType.R15, avatar
    local loaded = signal()
    local avatarPlayer = {Character=avatar,CharacterAdded=signal(),CharacterAppearanceLoaded=loaded}
    services.Players.GetPlayers = function() return {avatarPlayer} end
    local applied = 0
    function human:GetAppliedDescription() return {} end
    function human:ApplyDescriptionAsync()
        applied += 1
        loaded:Fire(avatar)
    end
    modules.LoadAvatarController()
    loaded:Fire(avatar)
    check(applied == 1 and avatar:GetAttribute("BlockyAppearanceReady") and not avatar:GetAttribute("BlockyAppearanceApplying"),
        "Repeated or nested appearance events cannot rebuild the same avatar twice")
    services.Players.GetPlayers, services.Players.PlayerAdded = originalGetPlayers, originalPlayerAdded
    local tipsButton = findButton(controlsPage, "Tips / guides: On")
    tipsButton.Activated:Fire()
    check(user:GetAttribute("TipsEnabled") == false and tipsButton.Text == "Tips / guides: Off", "Guides default on and the settings toggle disables them")
    tipsButton.Activated:Fire()
    check(user:GetAttribute("TipsEnabled") == true, "The guide toggle can re-enable tips during the session")
    local guide = modules.GuideController
    local target, extraction = Vector3.new(0, 28, 0), Vector3.new(0, 56, 0)
    check(guide.Target(true,true,false,target,extraction) == nil and guide.Target(true,true,true,target,extraction) == extraction,
        "The pointer only ever leads to extraction, and only once the cache has been taken")
    check(guide.Target(false,true,true,target,extraction) == nil and guide.Target(true,false,true,target,extraction) == nil,
        "No pointer appears in the lobby or when tips are disabled")
    local view = CFrame.new()
    check(math.abs(guide.Bearing(view, Vector3.new(0,12,-50))) < .01 and math.abs(guide.Bearing(view, Vector3.new(50,0,0)) - 90) < .01
        and math.abs(guide.Bearing(view, Vector3.new(-50,0,0)) + 90) < .01 and math.abs(math.abs(guide.Bearing(view, Vector3.new(0,0,50))) - 180) < .01
        and guide.Bearing(view, Vector3.new(0,30,0)) == 0,
        "The pointer measures how far extraction is to the left, right or behind the view, ignoring height")
    check(not guide.LookingAway(0,false) and not guide.LookingAway(30,false) and guide.LookingAway(40,false) and guide.LookingAway(-170,false),
        "The arrow is hidden while the player looks toward extraction and shown when they look away")
    check(guide.LookingAway(-30,true) and not guide.LookingAway(20,true),
        "Once shown, the arrow stays until the player clearly faces extraction again, so it does not flicker")
    check(guide.Near(13,false) and guide.Near(17,true) and not guide.Near(20,true) and not guide.Near((target-extraction).Magnitude,false),
        "Near-target guides hide without flicker and distinguish vertically separated volcano floors")
    local savedWait = services.ReplicatedStorage.WaitForChild
    services.ReplicatedStorage.WaitForChild = function() return {FireServer=function() end,OnClientEvent=signal()} end
    local ballot = modules.MapVoteController.new()
    ballot:Apply({Options={"Random","Pompeii"},Counts={},Selected="Pompeii",Total=1,Players=4,EndsAt=10,Revision=1})
    check(ballot.Cards.Pompeii.Button.Visible and not ballot.Cards.City1.Button.Visible and not ballot.Cards.Forest2.Button.Visible
        and ballot.Panel.Size.X.Offset == 520 and ballot.Cards.Pompeii.Button.Position.X.Offset == 268,
        "Ballot hides unavailable maps and closes the empty card gaps")
    ballot:Apply({Options={"Random","City1"},Counts={},Total=0,Players=4,EndsAt=20,Revision=2})
    check(not ballot.Cards.Pompeii.Button.Visible and ballot.Cards.City1.Button.Visible,
        "Available ballot cards refresh for the next vote")
    do
        -- The sniper vote row on the same screen.
        local sent = {}
        ballot.Remote = {FireServer = function(_, choice, revision) table.insert(sent, {choice, revision}) end}
        ballot:Apply({Options={"Random","City1"},Counts={},Total=0,Players=4,EndsAt=20,Revision=7,Snipers={Allow=1,Ban=2,Selected=false}})
        check(ballot.SniperAllow.Text == "Allow (1)" and ballot.SniperBan.Text == "Ban (2)"
            and ballot.SniperBan:FindFirstChildOfClass("UIStroke").Thickness == 4 and ballot.SniperAllow:FindFirstChildOfClass("UIStroke").Thickness == 1,
            "The ballot shows the sniper vote counts and outlines the player's own choice")
        check(ballot.SniperBan.Position.X.Offset + ballot.SniperBan.Size.X.Offset <= ballot.Panel.Size.X.Offset - 28
            and ballot.SniperAllow.Position.X.Offset >= 28 + 190 and ballot.Panel.Size.Y.Offset == 452,
            "The sniper vote row fits inside the narrowest ballot")
        ballot.SniperAllow.Activated:Fire(); ballot.SniperBan.Activated:Fire()
        check(sent[1][1] == "SnipersAllow" and sent[1][2] == 7 and sent[2][1] == "SnipersBan", "The sniper buttons send the vote to the server with the ballot number")
    end
    ballot:Apply({Options={"Random","Forest2","Pompeii"},Counts={Pompeii=1},Selected="Pompeii",Total=1,Players=4,EndsAt=30,Revision=3})
    check(ballot.Cards.Forest2.Button.Visible and ballot.Cards.Pompeii.Button.Visible
        and not ballot.Cards.City1.Button.Visible and ballot.Cards.Pompeii.Count.Text=="1"
        and ballot.Cards.Forest2.Button.Position.X.Offset==268 and ballot.Cards.Pompeii.Button.Position.X.Offset==508,
        "Forest and Vast Pompeii appear together without unavailable map gaps")
    check(ballot.Cards.Subway == nil and ballot.Cards.Backrooms == nil, "The removed Subway and Backrooms maps have no ballot cards")
    ballot:Apply(nil)
    services.ReplicatedStorage.WaitForChild = savedWait
end
services.Players.LocalPlayer, services.Workspace.CurrentCamera = oldPlayer, oldCamera
table.clear(menu.Active)
