local Rules, Storage, Progression, Market, Backend = modules.ProgressionRules, modules.StorageService, modules.ProgressionService, modules.MarketService, modules.MarketBackend
for _, boundary in {{"0", 0, "0", "5"}, {"4", 0, "4", "5"}, {"5", 1, "0", "10"}, {"14", 1, "9", "10"}, {"15", 2, "0", "20"}, {"35", 3, "0", "40"}} do
	local level, remaining, cost = Rules.Level(boundary[1])
	check(level == boundary[2] and remaining == boundary[3] and cost == boundary[4], "Exponential level threshold is exact at " .. boundary[1] .. " XP")
end
local hugeXP = "5"
for _ = 1, 1100 do hugeXP = Rules.Add(hugeXP, hugeXP) end
check(Rules.Level(hugeXP) == 1100 and Rules.Add("99999999999999999999", "6") == "100000000000000000005",
	"XP remains exact beyond floating-point range with no artificial level cap")
local savedStudio = services.RunService.IsStudio
services.RunService.IsStudio = function() return true end
local seller, buyer, rival = player(-7101), player(-7102), player(-7103)
for _, who in {seller, buyer, rival} do Storage.SetupPlayer(who) end
check(Progression.State(seller).Level == 0 and Progression.State(seller).Coins == 0, "New players start at level zero with no ordinary coins")
Progression.Begin({seller})
Progression.Finish(seller, true, false); Progression.Finish(seller, true, false)
local state = Progression.State(seller)
check(state.XP == "6" and state.Coins == 60 and state.Wins == 1 and state.Games == 1 and state.Level == 1,
	"One successful raid awards 1+5 XP and 10+50 coins exactly once")
Progression.Begin({buyer, rival})
Progression.Kill(buyer); Progression.Finish(buyer, false, true); Progression.Finish(rival, false, false)
state = Progression.State(buyer)
check(state.XP == "1" and state.Coins == 10 and state.Losses == 1 and state.Kills == 1 and state.Deaths == 1,
	"Server raid results record losses, PvP kills and deaths with ordinary participation rewards")
check(Progression.State(rival).Deaths == 0, "Disconnect losses do not invent combat deaths")
local claimed = Progression.Claim(seller, "Knife", false)
check(claimed and Progression.State(seller).Coins == 60 and Progression.State(seller).Loadout.Melee == "Fist",
	"An eligible weapon claim is free and does not silently change starting gear")
check(not Progression.Claim(seller, "Sniper", true), "Server rejects a weapon claim below its required level")
Progression.Claim(seller, "Knife", true)
modules.InventoryStore.ResetForRound(seller)
check(modules.InventoryStore.GetData(seller).Inventory[2].Id == "Knife", "Claimed selected melee starts after the gun in the next raid")

Storage.Award(seller, modules.ExtractionCatalog.Items[10])
local item = Storage.GetItems(seller)[1]
check(not Market.Create(seller, item.Uid, 0/0) and not Market.Create(seller, item.Uid, -1) and not Market.Create(seller, item.Uid, 1.5),
	"Market rejects nonfinite, negative and fractional prices")
check(not Market.Create(buyer, item.Uid, 10), "A player cannot list another player's extracted item")
check(Market.Create(seller, item.Uid, 8), "Seller can list an owned extraction item for coins")
local rows = Market.Browse(seller, 1).Listings
local listing = rows[1]
check(listing and #Storage.GetItems(seller) == 0 and not Market.Create(seller, item.Uid, 8),
	"A listed item is held in escrow and cannot be listed a second time")
check(not Market.Buy(seller, listing.Id), "Sellers cannot buy their own listing")
local actualListingUpdate = Backend.Update
local raced, rivalPurchase, racingCancel = false, nil, nil
Backend.Update = function(id, temporary, callback)
    local result = actualListingUpdate(id, temporary, callback)
    if id == listing.Id and result and result.Status == "Reserved" and not raced then
        raced = true
        rivalPurchase = Market.Buy(rival, id)
        racingCancel = Market.Cancel(seller, id)
    end
    return result
end
check(Market.Buy(buyer, listing.Id), "Buyer pays coins and receives the listed item")
Backend.Update = actualListingUpdate
check(raced and not rivalPurchase and not racingCancel and Progression.State(rival).Coins == 10,
    "A competing purchase and seller cancellation cannot steal an in-flight reservation")
check(Progression.State(buyer).Coins == 2 and Progression.State(seller).Coins == 68
	and #Storage.GetItems(buyer) == 1 and #Storage.GetItems(seller) == 0, "Trade conserves coins and transfers exactly one item")
check(not Market.Buy(rival, listing.Id) and not Market.Buy(buyer, listing.Id), "A second buyer and duplicate purchase request cannot buy a sold listing")
Market.Settle(listing.Id, true); Market.Settle(listing.Id, true)
check(Progression.State(seller).Coins == 68 and #Storage.GetItems(buyer) == 1, "Settlement retries cannot duplicate coins or items")
check(Market.Create(buyer, item.Uid, 500), "Purchased items can be relisted by their new owner")
listing = Market.Browse(buyer, 1).Listings[1]
check(not Market.Buy(rival, listing.Id) and Progression.State(rival).Coins == 10 and #Storage.GetItems(rival) == 0,
	"Insufficient balance produces neither an item nor a negative balance")
check(Backend.Local[listing.Id].Status == "Open", "Rejected payment releases the reservation for another buyer")
check(not Market.Cancel(seller, listing.Id) and Market.Cancel(buyer, listing.Id), "Only the owner can cancel a listing")
Market.Cancel(buyer, listing.Id)
check(#Storage.GetItems(buyer) == 1 and #Market.Browse(buyer, 1).Listings == 0, "Cancel retries return exactly one item and remove the public listing")

-- Inject a failure after buyer debit/delivery but before seller credit.
Market.Create(buyer, item.Uid, 7)
listing = Market.Browse(buyer, 1).Listings[1]
local actualUpdate = Storage.UpdateAccount
local failSeller = true
Storage.UpdateAccount = function(id, callback)
	if failSeller and id == buyer.UserId then return false, "simulated seller outage" end
	return actualUpdate(id, callback)
end
local ok = pcall(Market.Buy, rival, listing.Id)
check(not ok and Progression.State(rival).Coins == 3 and #Storage.GetItems(rival) == 1,
	"A seller save outage leaves a durable reservation after atomic buyer payment and delivery")
failSeller = false; Storage.UpdateAccount = actualUpdate
Market.Recover(rival); Market.Recover(buyer)
check(Progression.State(buyer).Coins == 9 and Progression.State(rival).Coins == 3 and #Storage.GetItems(rival) == 1
	and Backend.Local[listing.Id].Status == "Sold", "Recovery completes seller payment without charging the buyer again")

-- Publishing failure after escrow must remain discoverable through the seller account.
Storage.Award(seller, modules.ExtractionCatalog.Items[20])
item = Storage.GetItems(seller)[1]
local actualIndex = Backend.Index
Backend.Index = function() error("simulated index outage") end
ok = pcall(Market.Create, seller, item.Uid, 2)
Backend.Index = actualIndex
check(not ok and #Storage.GetItems(seller) == 0, "An index outage keeps the item safely in persistent escrow")
Market.Recover(seller)
rows = Market.Browse(seller, 1).Listings
check(#rows == 1 and rows[1].Item.Uid == item.Uid, "Recovery publishes an escrowed listing after an index outage")

-- Persistent profile migration and a lost acknowledgement of a committed reward.
services.RunService.IsStudio = function() return false end
local permanent = player(7201)
database.Player_7201 = {Version = 2, Items = {record("legacy-item", 43)}}
Storage.SetupPlayer(permanent); Storage.Save(permanent)
local savedDefer = task.defer; task.defer = function() end
Storage.Record(permanent, "fixed-raid-id", {Kind = "Raid", Won = true, Died = false})
failAfterWrite = true; Storage.Save(permanent); failAfterWrite = false; Storage.Save(permanent)
check(database.Player_7201.Version == 3 and #database.Player_7201.Items == 1 and database.Player_7201.Progression.XP == "6"
	and database.Player_7201.Progression.Coins == 60, "Version-two storage migrates without losing items, and save retries do not duplicate XP/coins")
Progression.Claim(permanent, "Knife", true)
services.Players.PlayerRemoving:Fire(permanent); permanent.Parent = nil
local returning = player(7201); Storage.SetupPlayer(returning); Storage.Save(returning)
check(Progression.State(returning).Loadout.Melee == "Knife" and Progression.State(returning).Coins == 60,
	"Coins, stats, claimed weapons and selected starting gear persist across sessions")
permanent = returning
-- A lost acknowledgement of the very first escrow write must recover without rejoining.
Storage.Award(permanent, modules.ExtractionCatalog.Items[30]); Storage.Save(permanent)
local freshItem
for _, saved in Storage.GetItems(permanent) do if saved.ItemIndex == 30 then freshItem = saved end end
failAfterWrite = true
local listedOk = pcall(Market.Create, permanent, freshItem.Uid, 15)
failAfterWrite = false
check(not listedOk and permanent:GetAttribute("StorageStatus") == "Retrying", "Lost escrow acknowledgement leaves a retryable account state")
local realIndex = Backend.Index
Backend.Index = function(id, _, createdAt, remove) realIndex(id, true, createdAt, remove) end
Market.Recover(permanent)
Backend.Index = realIndex
local recoveredOffer = next(Storage.GetProgression(permanent).Offers)
check(recoveredOffer and database[recoveredOffer].Status == "Open" and #Storage.GetItems(permanent) == 1,
    "Market recovery reloads committed escrow and publishes it even when its initial acknowledgement was lost")
task.defer = savedDefer
services.RunService.IsStudio = savedStudio

local menu, movementOpen = modules.MenuState, false
local menuCamera = setmetatable({_lookEnabled = true, _windowFocused = true}, modules.CameraController)
local oldMenuPlayer = services.Players.LocalPlayer
services.Players.LocalPlayer = player(-7510)
services.Players.LocalPlayer:SetAttribute("InRound", true)
menu.Bind({SetInventoryOpen = function(_, value) movementOpen = value end}, menuCamera)
menu.ToggleCursor()
check(not movementOpen and services.UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter,
    "Right Shift leaves aim locked until manual cursor release is enabled")
menu.CursorEnabled = true
menu.ToggleCursor()
check(movementOpen and not menuCamera._lookEnabled and services.UserInputService.MouseIconEnabled, "Cursor unlock exposes the pointer using inventory-style input")
menu.Set("Settings", true); menu.Set("Cursor", false)
services.GuiService.MenuOpened:Fire()
services.GuiService.MenuClosed:Fire()
check(not menuCamera._lookEnabled, "Closing Roblox's menu cannot relock the mouse over an in-game menu")
menu.Set("Settings", false)
check(menuCamera._lookEnabled and not movementOpen and not services.UserInputService.MouseIconEnabled, "Closing the last menu restores normal look and input")
menu.CursorEnabled = false

services.Players.LocalPlayer = oldMenuPlayer
local uiPlayer = player(-7500)
local lobbyGui, inventoryGui, settingsGui, roundGui, alreadyDisabled = object("ScreenGui"), object("ScreenGui"), object("ScreenGui"), object("ScreenGui"), object("ScreenGui")
lobbyGui.Name, inventoryGui.Name, settingsGui.Name, roundGui.Name = "LobbyGui", "InventoryGui", "SettingsGui", "RoundGui"
lobbyGui.Enabled, inventoryGui.Enabled, settingsGui.Enabled, roundGui.Enabled, alreadyDisabled.Enabled = true, true, true, true, false
local screens, suppressed = {lobbyGui, inventoryGui, settingsGui, roundGui, alreadyDisabled}, {}
menu.Set("Inventory", true); modules.InterfaceVisibility.Refresh(uiPlayer, screens, suppressed)
check(inventoryGui.Enabled and not lobbyGui.Enabled and not settingsGui.Enabled and not roundGui.Enabled,
    "Opening lobby gear/storage hides navigation, stats, settings and the queue HUD")
menu.Set("Inventory", false); modules.InterfaceVisibility.Refresh(uiPlayer, screens, suppressed)
check(lobbyGui.Enabled and roundGui.Enabled and settingsGui.Enabled and not alreadyDisabled.Enabled,
    "Closing a lobby menu restores only the GUIs that were previously enabled")

local calls = 0
local navigation = setmetatable({Selected = 1, Held = {}, Actions = {}, RefreshChrome = function() end}, {__index = modules.LobbyController})
for index = 1, 7 do navigation.Actions[index] = {tostring(index), function() calls += 1 end} end
navigation:Select(6)
check(navigation.Selected == 6 and calls == 0, "Lobby navigation resolves the requested menu before activation")
navigation:ActivateSelection()
check(calls == 1, "A lobby button activates its resolved action once")
menu.Set("Inventory", true); navigation:ActivateSelection(); navigation:Select(1)
check(calls == 1 and navigation.Selected == 6, "An open menu blocks lobby actions and shortcut changes")
menu.Set("Inventory", false)
for index = 1, 7 do
    local prop = modules.LobbyHeldItem.Build(index, false, false)
    local safe, pieces = true, 0
    for _, piece in prop:GetDescendants() do
        if piece:IsA("BasePart") then pieces += 1; safe = safe and not piece.CanQuery and not piece.CanCollide and not piece.CanTouch end
    end
    check(pieces > 0 and safe, "Lobby action " .. index .. " has a held model that cannot collide or intercept bullets")
    prop:Destroy()
end
local joining, leaving = modules.LobbyHeldItem.Build(1, false, false), modules.LobbyHeldItem.Build(1, true, false)
check(joining:FindFirstChild("ActionButton").Color[2] > leaving:FindFirstChild("ActionButton").Color[2],
    "The queue item changes from a green play button to a red leave button")
joining:Destroy(); leaving:Destroy()
check(modules.CustomizeService.Destination() == nil, "Customize does not invent a room or teleport destination before one is authored")
