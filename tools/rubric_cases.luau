-- Checks for the title and how-to-play screens, the win/lose headline, kill and assist
-- rewards, the sniper vote and gun attachments.
local savedNow = now
local savedLocalPlayer = services.Players.LocalPlayer

-- A raider with a simple body that can be hurt and healed.
local function raider(id, health)
    local who = player(id)
    who:SetAttribute("InRound", true)
    local body = {Health = health or 150, MaxHealth = 150}
    function body:TakeDamage(amount) self.Health = math.max(0, self.Health - amount) end
    local character = {Player = who, FindFirstChildOfClass = function() return body end, GetAttribute = function() return nil end}
    body.Parent = character
    who.Character = character
    return who, body
end

-- ---------------------------------------------------------------------------------------
-- Kill and assist rewards
-- ---------------------------------------------------------------------------------------
do
    local Buffs, Health, Config = modules.BuffService, modules.HealthService, modules.BuffConfig
    now = 5000
    local killer, killerBody = raider(-9401, 100)
    local helper, helperBody = raider(-9402, 100)
    local grazer, grazerBody = raider(-9403, 100)
    local victim, victimBody = raider(-9404, 150)
    Health.Damage(grazer, victimBody, 10)
    Health.Damage(helper, victimBody, 40)
    check(helper:GetAttribute("BuffEndsAt") == nil and helperBody.Health == 100 and victimBody.Health == 100,
        "Hurting an enemy gives no reward until that enemy goes down")
    now += 2
    Health.Damage(killer, victimBody, 100)
    check(victimBody.Health == 0 and killerBody.Health == 100 + Config.Kill.Heal and killer:GetAttribute("BuffKind") == "Kill"
        and killer:GetAttribute("BuffSpeed") == Config.Kill.SpeedMultiplier and killer:GetAttribute("BuffEndsAt") == now + Config.Kill.Seconds,
        "The player who lands the final hit is healed and gets the kill speed boost from the server")
    check(helperBody.Health == 100 + Config.Assist.Heal and helper:GetAttribute("BuffKind") == "Assist"
        and helper:GetAttribute("BuffSpeed") == Config.Assist.SpeedMultiplier and helper:GetAttribute("BuffEndsAt") == now + Config.Assist.Seconds,
        "A player who did enough damage to the same enemy gets the smaller assist reward")
    check(grazer:GetAttribute("BuffEndsAt") == nil and grazerBody.Health == 100, "Too little damage earns no assist")
    check(victim:GetAttribute("BuffEndsAt") == nil and Buffs.Hits[victimBody] == nil, "The player who went down gets nothing and their damage record is cleared")

    -- What the player's device does with the boost.
    local Input, Hud = modules.InputController, modules.HUDController
    check(Input.BuffSpeed(killer, now) == Config.Kill.SpeedMultiplier and Input.BuffSpeed(killer, now + Config.Kill.Seconds) == 1,
        "The speed boost applies while it lasts and ends on time")
    check(Hud.BuffText(killer, now) == "KILL RUSH  +20% speed  8s" and Hud.BuffText(killer, now + 9) == nil and Hud.BuffText(grazer, now) == nil,
        "The HUD names the active reward with its strength and time left, and hides it afterwards")
    killer:SetAttribute("InRound", false)
    check(Input.BuffSpeed(killer, now) == 1 and Hud.BuffText(killer, now) == nil, "A boost never applies outside a raid")
    killer:SetAttribute("InRound", true)
    killer:SetAttribute("BuffSpeed", 99)
    check(Input.BuffSpeed(killer, now) == Config.MaxSpeedMultiplier, "A player's device never applies more than the configured top boost")
    killer:SetAttribute("BuffSpeed", Config.Kill.SpeedMultiplier)

    -- A weaker reward tops up health but does not replace a stronger boost that is still running.
    killerBody.Health = 50
    check(Buffs.Grant(killer, "Assist", now + 1) and killerBody.Health == 50 + Config.Assist.Heal and killer:GetAttribute("BuffKind") == "Kill"
        and killer:GetAttribute("BuffEndsAt") == now + Config.Kill.Seconds, "An assist during a kill boost heals but keeps the stronger boost")
    killerBody.Health = 140
    Buffs.Grant(killer, "Kill", now + 2)
    check(killerBody.Health == 150, "Reward healing never goes above full health")

    -- Old damage does not count.
    local late, lateBody = raider(-9405, 100)
    local second, secondBody = raider(-9406, 150)
    Health.Damage(late, secondBody, 40)
    now += Config.AssistWindow + 1
    Health.Damage(killer, secondBody, 200)
    check(late:GetAttribute("BuffEndsAt") == nil and lateBody.Health == 100, "Damage dealt too long before the kill earns no assist")

    -- Bots: a player is rewarded for killing one, and gets an assist when a bot finishes one off.
    local botBody = {Health = 150, MaxHealth = 150}
    function botBody:TakeDamage(amount) self.Health = math.max(0, self.Health - amount) end
    botBody.Parent = {GetAttribute = function(_, key) return key == "RaidBot" end, SetAttribute = function() end}
    local hunter, hunterBody = raider(-9407, 60)
    Health.Damage(hunter, botBody, 60)
    Health.Damage(nil, botBody, 500)
    check(hunterBody.Health == 60 + Config.Assist.Heal and hunter:GetAttribute("BuffKind") == "Assist",
        "A player who hurt a bot gets the assist when another bot finishes it")
    local botBody2 = {Health = 150, MaxHealth = 150, TakeDamage = botBody.TakeDamage, Parent = botBody.Parent}
    Buffs.Clear(hunter)
    check(hunter:GetAttribute("BuffKind") == nil and hunter:GetAttribute("BuffEndsAt") == nil, "Entering a new raid clears any leftover boost")
    hunterBody.Health = 60
    Health.Damage(hunter, botBody2, 500)
    check(hunterBody.Health == 60 + Config.Kill.Heal and hunter:GetAttribute("BuffKind") == "Kill", "Killing a raid bot gives the kill reward")

    -- No rewards outside a raid, or for a dead player.
    local visitor, visitorBody = raider(-9408, 100)
    visitor:SetAttribute("InRound", false)
    local third, thirdBody = raider(-9409, 150)
    Health.Damage(visitor, thirdBody, 500)
    check(visitorBody.Health == 100 and visitor:GetAttribute("BuffEndsAt") == nil, "A player who is not in the raid cannot earn a reward")
    local ghost, ghostBody = raider(-9410, 0)
    check(not Buffs.Grant(ghost, "Kill", now) and ghostBody.Health == 0, "A dead player is not healed back by a late reward")
    Config.Enabled = false
    local off, offBody = raider(-9411, 100)
    local fourth, fourthBody = raider(-9412, 150)
    Health.Damage(off, fourthBody, 500)
    check(offBody.Health == 100 and off:GetAttribute("BuffEndsAt") == nil, "Rewards can be switched off in the settings")
    Config.Enabled = true
end

-- ---------------------------------------------------------------------------------------
-- Sniper vote
-- ---------------------------------------------------------------------------------------
do
    local vote = modules.MapVote.new(8)
    vote:Start({1, 2, 3}, {"Random", "Forest2"}, 0)
    local revision = vote.Revision
    check(vote:SnipersAllowed(), "Sniper rifles are allowed when nobody votes on them")
    check(vote:CastSnipers(1, false, revision, 1) and not vote:SnipersAllowed(), "One vote to ban with none to allow bans sniper rifles")
    check(vote:CastSnipers(2, true, revision, 1) and vote:SnipersAllowed(), "A tied sniper vote leaves them allowed")
    check(vote:CastSnipers(3, false, revision, 1) and not vote:SnipersAllowed(), "More bans than allows bans sniper rifles")
    check(not vote:CastSnipers(9, false, revision, 1) and not vote:CastSnipers(1, true, revision - 1, 2)
        and not vote:CastSnipers(1, "yes", revision, 2) and not vote:CastSnipers(1, false, revision, 2),
        "The server rejects sniper votes from outsiders, old ballots, bad values and repeats")
    local snapshot = vote:Snapshot(1)
    check(snapshot.Snipers.Allow == 1 and snapshot.Snipers.Ban == 2 and snapshot.Snipers.Selected == false and vote:Snapshot(2).Snipers.Selected == true,
        "Each player's screen is sent the sniper vote counts and their own choice")
    check(vote:CastSnipers(1, true, revision, 3) and vote:SnipersAllowed(), "A player can change their sniper vote before time runs out")
    check(not vote:CastSnipers(1, false, revision, 3.05) and vote:SnipersAllowed(), "Sniper votes are rate-limited per player like map votes")
    check(vote.EndsAt == 8 and vote:Cast(1, "Forest2", revision, 4) and vote:Result(function() return 1 end) == "Forest2",
        "The sniper vote does not shorten or disturb the map vote")
    check(not vote:CastSnipers(3, true, revision, 8), "Sniper votes close when the vote ends")
    vote:Clear()
    check(vote.Snipers == nil and vote:SnipersAllowed(), "Clearing the vote forgets the sniper choices")

    local Rules, Chests, Inventory = modules.RaidRules, modules.ChestService, modules.InventoryStore
    local sniperConfig = modules.RoundConfig.SniperVote
    Rules.SetSnipersAllowed(false)
    check(services.Workspace:GetAttribute("MatchSnipersAllowed") == false and Rules.Banned("Sniper") and not Rules.Banned("Pistol"),
        "A ban covers the sniper rifle and nothing else")
    check(Rules.ChestItem("Sniper") == sniperConfig.ChestReplacement and Rules.LoadoutItem("Sniper") == sniperConfig.LoadoutReplacement
        and Rules.ChestItem("Scythe") == "Scythe" and Rules.LoadoutItem("BalancedAR") == "BalancedAR",
        "Banned guns are swapped for their stand-ins and other gear is untouched")
    check(Chests.RollContents(true, "Sniper")[1] == sniperConfig.ChestReplacement, "A chest that would hold a sniper rifle holds the stand-in while they are banned")
    for _ = 1, 40 do check(Chests.RollContents(true)[1] ~= "Sniper", "No gold chest roll produces a sniper rifle while they are banned") end
    local loadout = player(-9420)
    modules.StorageService.SetupPlayer(loadout)
    Inventory.ResetForRound(loadout, function(id) return id == "Pistol" and "Deagle" or id end)
    check(Inventory.GetData(loadout).Inventory[1].Id == "Deagle", "Starting gear is passed through the raid's rules before it is handed out")
    Inventory.ResetForRound(loadout, Rules.LoadoutItem)
    check(Inventory.GetData(loadout).Inventory[1].Id == "Pistol", "A gun that is not banned is handed out unchanged")
    Rules.SetSnipersAllowed(true)
    check(Rules.SnipersAllowed() and not Rules.Banned("Sniper") and Chests.RollContents(true, "Sniper")[1] == "Sniper",
        "Sniper rifles return as soon as a raid allows them")
    services.Workspace:SetAttribute("MatchSnipersAllowed", nil)
    check(Rules.SnipersAllowed(), "Sniper rifles are allowed before any vote has been held")
end

-- ---------------------------------------------------------------------------------------
-- Gun attachments
-- ---------------------------------------------------------------------------------------
do
    local Attachments, Weapons, Config = modules.WeaponAttachments, modules.WeaponConfig.Weapons, modules.AttachmentConfig
    local pistol = Weapons.Pistol
    local extended = Attachments.Apply("Pistol", "ExtendedMag")
    check(extended ~= pistol and extended.MagazineSize == 15 and pistol.MagazineSize == 12 and extended.Damage == pistol.Damage and extended.Base == pistol,
        "An extended magazine adds 25% more rounds without changing the gun's own settings")
    check(Attachments.Apply("Pistol", "ExtendedMag") == extended, "A fitted gun is worked out once and reused")
    check(Attachments.Apply("Pistol", nil) == pistol and Attachments.Apply("Pistol", "Nope") == pistol and Attachments.Apply("Pistol", 5) == pistol,
        "No attachment, or an unknown one, leaves the gun as it is")
    check(Attachments.Apply("Knife", "ExtendedMag") == nil and Attachments.Apply("Medkit", nil) == nil, "Only guns have gun numbers")
    local compensated, barrel = Attachments.Apply("HeavyAR", "Compensator"), Attachments.Apply("HeavyAR", "LongBarrel")
    check(math.abs(compensated.Recoil - Weapons.HeavyAR.Recoil * 0.8) < 1e-9 and compensated.MagazineSize == Weapons.HeavyAR.MagazineSize,
        "A compensator cuts recoil by a fifth and nothing else")
    check(barrel.Range == Weapons.HeavyAR.Range * 1.25 and barrel.FalloffStart == Weapons.HeavyAR.FalloffStart * 1.25 and barrel.Recoil == Weapons.HeavyAR.Recoil,
        "A long barrel extends range and the distance damage holds up")
    check(modules.RecoilProfile.Pattern(compensated) == modules.RecoilProfile.Pattern(Weapons.HeavyAR)
        and modules.RecoilProfile.Step(compensated, 1, false).Y == modules.RecoilProfile.Step(Weapons.HeavyAR, 1, false).Y * 0.8,
        "A fitted gun keeps its own recoil pattern, scaled by the attachment")
    check(#Config.Order == 3 and Attachments.Unlocked("ExtendedMag", 1) and not Attachments.Unlocked("ExtendedMag", 0) and not Attachments.Unlocked("Nope", 99),
        "Attachments unlock by level")
    for _, id in Config.Order do
        local attachment = Config.Attachments[id]
        check(type(attachment.DisplayName) == "string" and type(attachment.Description) == "string" and type(attachment.ShortName) == "string" and attachment.Level >= 0,
            "Attachment " .. id .. " has a name, a description and an unlock level")
    end

    local Storage, Progression, Inventory = modules.StorageService, modules.ProgressionService, modules.InventoryStore
    local savedStudio = services.RunService.IsStudio
    services.RunService.IsStudio = function() return true end
    local owner = player(-9430)
    Storage.SetupPlayer(owner)
    local accepted, message = Progression.SetAttachment(owner, "ExtendedMag")
    check(not accepted and message == "Reach the required level first." and Progression.State(owner).Loadout.Attachment == nil,
        "The server refuses an attachment the player's level has not unlocked")
    Progression.Begin({owner}); Progression.Finish(owner, true, false)
    check(Progression.State(owner).Level == 1, "One extraction reaches level one")
    accepted = Progression.SetAttachment(owner, "ExtendedMag")
    check(accepted and Progression.State(owner).Loadout.Attachment == "ExtendedMag", "An unlocked attachment is fitted and saved with the loadout")
    check(not Progression.SetAttachment(owner, "Compensator") and not Progression.SetAttachment(owner, "Nope") and not Progression.SetAttachment(owner, nil)
        and Progression.State(owner).Loadout.Attachment == "ExtendedMag", "Locked or made-up attachments are refused and the fitted one stays")
    check(Progression.State(owner).Loadout.Gun == "Pistol" and Progression.State(owner).Loadout.Melee == "Fist", "Fitting an attachment does not change the chosen weapons")
    check(modules.ProgressionRules.Decode(modules.ProgressionRules.Copy(Storage.GetProgression(owner))).Loadout.Attachment == "ExtendedMag",
        "A saved profile with an attachment loads back unchanged")

    Inventory.ResetForRound(owner)
    local data = Inventory.GetData(owner)
    local item, weapon = Inventory.GetEquippedWeapon(owner)
    check(item == data.Inventory[1] and item.Id == "Pistol" and item.Attachment == "ExtendedMag" and item.LoadedAmmo == 15 and weapon.MagazineSize == 15,
        "The starting gun enters the raid with the attachment fitted and its larger magazine full")
    owner:SetAttribute("InRound", true)
    check(Inventory.GetState(owner).Items[1].Attachment == "ExtendedMag", "The player's screen is told which attachment is fitted")
    owner:SetAttribute("InRound", false)
    Inventory.AddPickup(owner, "BalancedAR", 99, "ExtendedMag")
    Inventory.AddPickup(owner, "FastAR", 99, "Nope")
    Inventory.AddPickup(owner, "Knife", nil, "ExtendedMag")
    check(data.Inventory[2].Attachment == "ExtendedMag" and data.Inventory[2].LoadedAmmo == 38, "A dropped gun keeps its attachment when it is picked up again")
    check(data.Inventory[3].Attachment == nil and data.Inventory[3].LoadedAmmo == Weapons.FastAR.MagazineSize, "A made-up attachment on a pickup is ignored")
    check(data.Inventory[4].Attachment == nil, "Melee items never carry a gun attachment")
    local removed, removedMessage = Progression.SetAttachment(owner, "None")
    check(removed and removedMessage == "Attachment removed." and Progression.State(owner).Loadout.Attachment == nil, "An attachment can be taken off again")
    Inventory.ResetForRound(owner)
    check(Inventory.GetData(owner).Inventory[1].Attachment == nil and Inventory.GetData(owner).Inventory[1].LoadedAmmo == 12, "Without an attachment the starting gun is standard")
    services.RunService.IsStudio = savedStudio
end

-- ---------------------------------------------------------------------------------------
-- Title screen, how-to-play screen and the win/lose headline
-- ---------------------------------------------------------------------------------------
do
    local menu = modules.MenuState
    table.clear(menu.Active)
    local user = object("Player"); user.Name, user.DisplayName, user.UserId = "RubricTester", "Rubric Tester", -9440
    user.CharacterAdded = signal()
    user:SetAttribute("InRound", false); user:SetAttribute("InShootingRange", false)
    local playerGui = object("PlayerGui"); playerGui.Parent = user
    services.Players.LocalPlayer = user
    local function findButton(root, text)
        for _, child in root:GetDescendants() do if child:IsA("TextButton") and child.Text == text then return child end end
        error("UI button missing: " .. text)
    end
    local function hasText(root, fragment)
        for _, child in root:GetDescendants() do
            if child:IsA("TextLabel") and string.find(child.Text, fragment, 1, true) then return true end
        end
        return false
    end
    local keys = {Forward = {Name = "W"}, Left = {Name = "A"}, Backward = {Name = "S"}, Right = {Name = "D"}, Jump = {Name = "Space"},
        Sprint = {Name = "LeftControl"}, Slide = {Name = "C"}, Fire = {Name = "MouseButton1"}, Aim = {Name = "MouseButton2"},
        Reload = {Name = "R"}, Interact = {Name = "F"}, Inventory = {Name = "E"}, Drop = {Name = "G"}, ItemSlot1 = {Name = "One"},
        ItemSlot5 = {Name = "Five"}, Perspective = {Name = "T"}, Inspect = {Name = "V"}, Help = {Name = "P"}}
    local input = {ActionBegan = signal(), GetKeybind = function(_, action, slot) return slot == 1 and keys[action] or {Name = "Unknown"} end}

    local Help, Title = modules.HelpScreen, modules.TitleScreen
    local help = Help.new(input)
    check(playerGui:FindFirstChild("HelpGui") == help.Gui and not help.Overlay.Visible and menu.Panel() == nil, "The how-to-play screen is built hidden")
    local title = Title.new(help)
    check(playerGui:FindFirstChild("TitleGui") == title.Gui and title.Gui.Enabled and title.Backdrop.Visible and menu.Panel() == "Title" and title.Title.Text == "CACHE OUT",
        "Joining the game shows the title screen first, and it owns the controls")
    local other = object("ScreenGui"); other.Name, other.Parent = "LobbyGui", playerGui
    local saved = {}
    modules.InterfaceVisibility.Refresh(user, playerGui:GetChildren(), saved)
    check(title.Gui.Enabled and not other.Enabled, "The title screen hides the lobby behind it")

    findButton(title.Root, "HOW TO PLAY").Activated:Fire()
    modules.InterfaceVisibility.Refresh(user, playerGui:GetChildren(), saved)
    check(help.IsOpen and help.Gui.Enabled and help.Overlay.Visible and menu.Panel() == "Help" and not title.Gui.Enabled and not other.Enabled,
        "How To Play opens over the title screen")
    local steps = Help.Steps(input)
    check(#steps == 5 and steps[3][2]:find("Hold F", 1, true) and steps[3][2]:find(tostring(modules.RoundConfig.GoldenHoldDuration) .. " seconds", 1, true)
        and steps[4][2]:find(tostring(modules.RoundConfig.ExfilDuration) .. " seconds", 1, true) and steps[5][2]:find("WIN", 1, true) and steps[5][2]:find("LOSE", 1, true),
        "The instructions give the goal in five steps with the real timings, and say how to win and lose")
    local rows, byLabel = Help.Controls(input), {}
    for _, row in rows do byLabel[row[1]] = row[2] end
    check(byLabel.Move == "W A S D" and byLabel.Fire == "Left mouse" and byLabel["Aim down sights"] == "Right mouse" and byLabel.Sprint == "Left Ctrl"
        and byLabel["Switch item"] == "1 to 5" and byLabel["This screen"] == "P" and byLabel["Settings and key bindings"] == "M",
        "The controls list shows the player's own keys in readable words")
    check(#help.Rows == #rows and hasText(help.Root, "Take the Golden Cache") and hasText(help.Root, "Left mouse") and hasText(help.Root, "A kill heals you"),
        "The screen itself shows the steps, the controls and the tips")
    keys.Fire = {Name = "K"}
    help:Close(); help:Open()
    check(hasText(help.Root, "Reload") and Help.Controls(input)[5][2] == "K", "Reopening the screen picks up a changed key binding")
    keys.Fire = {Name = "MouseButton1"}
    check(Help.KeyName(nil) == "Not set" and Help.KeyName({Name = "Unknown"}) == "Not set" and Help.KeyName({Name = "WheelUp"}) == "Wheel up",
        "Unbound keys and the mouse wheel are named sensibly")

    findButton(help.Root, "Got it").Activated:Fire()
    modules.InterfaceVisibility.Refresh(user, playerGui:GetChildren(), saved)
    check(not help.IsOpen and not help.Overlay.Visible and menu.Panel() == "Title" and title.Gui.Enabled and title.Backdrop.Visible, "Closing How To Play returns to the title screen")
    findButton(title.Root, "PLAY").Activated:Fire()
    modules.InterfaceVisibility.Refresh(user, playerGui:GetChildren(), saved)
    check(not title.Backdrop.Visible and menu.Panel() == nil and other.Enabled, "PLAY leaves the title screen and gives the lobby back")
    title:Close()
    check(menu.Panel() == nil, "Closing the title screen twice does nothing")

    do
        -- A screen that was switched off while another menu was open must still appear when it opens itself.
        local vote = object("ScreenGui"); vote.Name, vote.Enabled, vote.Parent = "MapVoteGui", false, playerGui
        menu.Set("Lobby", true)
        modules.InterfaceVisibility.Refresh(user, playerGui:GetChildren(), saved)
        vote.Enabled = true
        menu.Set("Lobby", false); menu.Set("MapVote", true)
        modules.InterfaceVisibility.Refresh(user, playerGui:GetChildren(), saved)
        check(vote.Enabled and not other.Enabled, "A vote that starts while a lobby page is open is not left hidden")
        menu.Set("MapVote", false)
        modules.InterfaceVisibility.Refresh(user, playerGui:GetChildren(), saved)
        check(other.Enabled, "Closing the vote brings the other screens back")
        vote:Destroy()
    end
    input.ActionBegan:Fire("Help")
    check(help.IsOpen and menu.Panel() == "Help", "The help key opens the instructions at any time")
    input.ActionBegan:Fire("Fire")
    check(help.IsOpen, "Other keys do not close the instructions")
    input.ActionBegan:Fire("Help")
    check(not help.IsOpen and menu.Panel() == nil, "The same key closes them again")
    help:Open()
    menu.Set("MapVote", true)
    check(not help.IsOpen and menu.Panel() == "MapVote", "A map vote starting takes over from the instructions")
    menu.Set("MapVote", false)

    local found = false
    for _, definition in modules.InputController.GetActionDefinitions() do
        if definition.name == "Help" and definition.label == "How To Play" then found = true end
    end
    check(found, "How To Play has its own key that can be changed in Settings")

    local Toast = modules.ResultToast
    local win, winColor = Toast.Outcome({Won = true})
    local lose, loseColor = Toast.Outcome({Won = false, Reason = "Eliminated"})
    check(win == "YOU WIN" and lose == "YOU LOSE" and winColor ~= loseColor and Toast.Outcome({Won = false, Reason = "Timeout"}) == "YOU LOSE"
        and Toast.Outcome({Won = false, Reason = "OpponentExtracted"}) == "YOU LOSE", "Every raid result is plainly a win or a loss")
    local results = Toast.new()
    results:Show({Won = true})
    check(results.Outcome.Text == "YOU WIN" and results.Title.Text == "Victory!" and menu.Panel() == "Results", "The success screen says YOU WIN")
    results:Show({Won = false, Reason = "Eliminated"})
    check(results.Outcome.Text == "YOU LOSE" and results.Title.Text == "Eliminated", "The failure screen says YOU LOSE and why")
    results:Close()
    table.clear(menu.Active)
end

services.Players.LocalPlayer = savedLocalPlayer
now = savedNow
