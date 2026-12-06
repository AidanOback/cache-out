-- The lobby menu: the row of buttons (Play, Events, Range, Gear, Weapons, Market, Customize)
-- and the pages they open. It asks the server for everything. Nothing is decided here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(script.Parent.UITheme)
local C = Theme.Colors
local Workspace = game:GetService("Workspace")
local Menu = require(script.Parent.MenuState)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.ProgressionConfig)
local Rules = require(Shared.ProgressionRules)
local Weapons = require(Shared.WeaponConfig)
local AttachmentConfig = require(Shared.AttachmentConfig)
local Catalog = require(Shared.ExtractionCatalog)
local Cosmetics = require(Shared.CosmeticConfig)
local EventSchedule = require(Shared.EventSchedule)
local RunService = game:GetService("RunService")
local Lobby = {}
Lobby.__index = Lobby
local panel, label, button = Theme.Panel, Theme.Label, Theme.Button

-- Builds the lobby menu.
function Lobby.new(inventory, camera)
	local self = setmetatable({Inventory = inventory, PageNumber = 1, Rows = {}, Selected = 1}, Lobby)
	self.Remote = ReplicatedStorage:WaitForChild("LobbyRequest")
	self.Travel = ReplicatedStorage:FindFirstChild("LobbyTravelRequest")
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn, gui.Parent = "LobbyGui", 6, false, Players.LocalPlayer:WaitForChild("PlayerGui")
	self.Gui = gui
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local nav = panel(gui, UDim2.fromOffset(648, 172), UDim2.new(0.5, 0, 1, -12))
	nav.AnchorPoint = Vector2.new(0.5, 1)
	nav.BackgroundTransparency = 0.65
	local navScale = Instance.new("UIScale"); navScale.Parent = nav
	self.Nav = nav
	local brand = panel(gui, UDim2.fromOffset(232, 76), UDim2.fromOffset(20, 76))
	self.Brand = brand
	label(brand, "Cache Out", UDim2.fromOffset(200, 32), UDim2.fromOffset(16, 8), 26).Font = Enum.Font.BuilderSansBold
	label(brand, "Extract. Collect. Repeat.", UDim2.fromOffset(200, 22), UDim2.fromOffset(16, 42), 14, C.Muted)
	self.HelpButton = button(gui, "How to play", UDim2.fromOffset(232, 40), UDim2.fromOffset(20, 160), function()
		if self.Help then self.Help:Open() end
	end, C.Blue)
	self.HelpButton.TextSize = 16
	self.RangeBack = button(gui, "Back to lobby", UDim2.fromOffset(162, 40), UDim2.new(1, -182, 0, 86), function() self:TravelTo("Lobby") end)
	local actions = {
		{"Play", function() self:TravelTo("Queue") end}, {"Events", function() self:Open("Events") end},
		{"Range", function() self:TravelTo("Range") end},
		{"Gear", function() self:Open(nil); self.Inventory:SetOpen(false); self.Inventory:OpenGear() end},
		{"Weapons", function() self:Open("Weapons") end}, {"Market", function() self:Open("Market") end},
		{"Customize", function() self:Open("Customize") end},
	}
	self.Actions, self.NavButtons = actions, {}
	self.NavColors = {Color3.fromRGB(35, 173, 82), Color3.fromRGB(143, 76, 203),
        Color3.fromRGB(16, 137, 165), Color3.fromRGB(44, 104, 223), Color3.fromRGB(210, 72, 74),
        Color3.fromRGB(177, 112, 18), Color3.fromRGB(192, 65, 145)}
	for index, entry in actions do
		local play = index == 1
        local control = button(nav, "", play and UDim2.fromOffset(288, 52) or UDim2.fromOffset(96, 78),
            play and UDim2.fromOffset(180, 12) or UDim2.fromOffset(12 + (index - 2) * 105, 82), function()
			self:Select(index); self:ActivateSelection()
		end, self.NavColors[index])
        control.BackgroundTransparency = play and 0.12 or 0.28
		Theme.Icon(control, entry[1], play and 32 or 38, play and UDim2.fromOffset(16, 10) or UDim2.fromOffset(29, 5), C.Text)
		local caption = label(control, entry[1], play and UDim2.fromOffset(218, 34) or UDim2.fromOffset(92, 28),
            play and UDim2.fromOffset(52, 9) or UDim2.fromOffset(2, 43), play and 23 or 15)
		caption.Name, caption.Font = "Caption", Enum.Font.BuilderSansBold
		caption.TextXAlignment = Enum.TextXAlignment.Center
		self.NavButtons[index] = control
	end
	local hints = Instance.new("ScreenGui")
	hints.Name, hints.DisplayOrder, hints.ResetOnSpawn, hints.Parent = "CursorHintGui", 20, false, gui.Parent
	self.CursorHint = label(hints, "", UDim2.fromOffset(660, 24), UDim2.new(0.5, -235, 1, -14), 12, C.Text)
	self.CursorHint.TextXAlignment = Enum.TextXAlignment.Center
	self.StatsPanel = panel(gui, UDim2.fromOffset(238, 180), UDim2.new(1, -258, 0, 86))
	Theme.Icon(self.StatsPanel, "Stats", 26, UDim2.fromOffset(14, 15), C.Gold)
	label(self.StatsPanel, Players.LocalPlayer.DisplayName, UDim2.fromOffset(176, 28), UDim2.fromOffset(48, 14), 16).Font = Enum.Font.BuilderSansBold
	self.StatsText = label(self.StatsPanel, "Loading progress...", UDim2.fromOffset(210, 50), UDim2.fromOffset(14, 50), 15)
	self.XPTrack = panel(self.StatsPanel, UDim2.fromOffset(210, 8), UDim2.fromOffset(14, 106), C.Background)
	self.XPFill = panel(self.XPTrack, UDim2.fromScale(0, 1), UDim2.new(), C.Blue)
	button(self.StatsPanel, "View stats", UDim2.fromOffset(210, 38), UDim2.fromOffset(14, 126), function() self:Open("Stats") end)
	local overlay = Instance.new("Frame")
	overlay.Name, overlay.Size, overlay.BackgroundColor3 = "MenuBackdrop", UDim2.fromScale(1, 1), C.Background
	overlay.BackgroundTransparency, overlay.BorderSizePixel, overlay.Visible, overlay.Parent = 0.25, 0, false, gui
	self.Overlay = overlay
	local modal = Theme.CatalogCard(overlay, UDim2.fromOffset(800, 600), UDim2.fromScale(0.5, 0.5))
	modal.BackgroundColor3 = Theme.Catalog.Background
	modal.AnchorPoint, modal.Visible = Vector2.new(0.5, 0.5), false
	local modalScale = Instance.new("UIScale"); modalScale.Parent = modal
	self.Modal = modal
	self.TitleIcon = Theme.Icon(modal, "Collection", 44, UDim2.fromOffset(18, 16), C.Cyan)
	self.Title = label(modal, "", UDim2.fromOffset(610, 38), UDim2.fromOffset(76, 18), 28)
	self.Title.Font, self.Title.TextColor3 = Enum.Font.BuilderSansBold, Theme.Catalog.Text
	Theme.Close(modal, function() self:Open(nil) end)
	self.Description = label(modal, "", UDim2.new(1, -44, 0, 38), UDim2.fromOffset(22, 65), 14, Theme.Catalog.Muted)
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency, scroll.BorderSizePixel, scroll.ScrollBarThickness = 1, 0, 5
	scroll.ScrollBarImageColor3 = C.Border
	scroll.Size, scroll.Position, scroll.Parent = UDim2.new(1, -40, 1, -158), UDim2.fromOffset(20, 94), modal
	scroll.CanvasSize, scroll.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
	local layout = Instance.new("UIListLayout"); layout.Padding, layout.SortOrder, layout.Parent = UDim.new(0, 10), Enum.SortOrder.LayoutOrder, scroll
	self.Scroll = scroll
	self.Message = label(modal, "", UDim2.new(1, -44, 0, 44), UDim2.new(0, 22, 1, -54), 13, Theme.Catalog.Muted)
	-- Shrinks the menu to fit small screens.
	local function resize()
		local camera = Workspace.CurrentCamera
		if not camera then return end
		local viewport = camera.ViewportSize
		navScale.Scale = math.max(0.4, math.min(1, (viewport.Y - 100) / 400, (viewport.X - 32) / 648))
		modalScale.Scale = math.max(0.1, math.min(1, (viewport.X - 32) / 800, (viewport.Y - 144) / 600))
	end
	if Workspace.CurrentCamera then Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
	resize()
	Menu.Opening.Event:Connect(function(name) if name ~= "Lobby" then self:Open(nil) end end)
    Menu.Changed.Event:Connect(function() self:RefreshChrome() end)

	for _, attribute in {"InRound", "InShootingRange", "Queued", "TipsEnabled"} do
		Players.LocalPlayer:GetAttributeChangedSignal(attribute):Connect(function() self:UpdateVisibility() end)
	end
	Players.LocalPlayer:GetAttributeChangedSignal("StorageRevision"):Connect(function()
		if self.RefreshPending then return end
		self.RefreshPending = true
		task.delay(0.7, function() self.RefreshPending = false; self:Request("Get") end)
	end)
	Workspace:GetAttributeChangedSignal("ActiveEventId"):Connect(function()
		self:RefreshChrome()
		if self.Page == "Events" then self:Render() end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("CustomizeRequest"):Connect(function()
		if not Menu.Panel() then self:Open("Customize") end
	end)
	self:UpdateVisibility()
	task.spawn(function() self:Request("Get") end)
	return self
end

-- Shows the player's level, coins and XP.
function Lobby:UpdateStats(state)
	self.Stats = state
	self.StatsText.Text = string.format("Level %d  /  %s coins\n%s / %s XP", state.Level, Rules.Format(state.Coins), Rules.Format(state.LevelXP), Rules.Format(state.NextLevelXP))
	self.XPFill.Size = UDim2.fromScale(math.clamp(state.LevelXP / math.max(1, state.NextLevelXP), 0, 1), 1)
end

-- Sends a menu request to the server and shows the answer. Only one request runs at a time.
function Lobby:Request(action, first, second)
	if self.Busy or Players.LocalPlayer:GetAttribute("InRound") or Players.LocalPlayer:GetAttribute("InShootingRange") then return end
	self.Busy = true
	local ok, result = pcall(function() return self.Remote:InvokeServer(action, first, second) end)
	self.Busy = false
	if not ok or type(result) ~= "table" then self.Message.Text = "Connection unavailable. Please retry."; return end
	if result.Stats then self:UpdateStats(result.Stats) end
	if result.Items then self.Items = result.Items end
	if result.Market then self.Market = result.Market end
	if result.Message then self.Message.Text = result.Message end
	if self.Page and action ~= "Get" then
		local scrolled = self.Scroll.CanvasPosition
		self:Render()
		task.defer(function() if self.Page then self.Scroll.CanvasPosition = scrolled end end)
	end
	if action == "List" or action == "Buy" or action == "Cancel" then
		task.delay(0.4, function() if self.Page == "Market" then self:Request("Market", self.PageNumber) end end)
	end
	return result
end

-- Asks the server to move the player: into the queue, to the range, or back to the lobby.
function Lobby:TravelTo(action)
	if self.TravelBusy then return end
	self.Travel = self.Travel or ReplicatedStorage:FindFirstChild("LobbyTravelRequest")
	if not self.Travel then
		self.CursorHint.Text = "Lobby is starting. Please try again in a moment."
		return
	end
	self.TravelBusy = true
	self:Open(nil)
	local ok, result, message = pcall(function() return self.Travel:InvokeServer(action) end)
	self.TravelBusy = false
	if not ok then self.CursorHint.Text = "Travel unavailable. Please retry."
	elseif action == "Customize" and not result then self:Open("Customize"); self.Message.Text = message or ""
	elseif not result then self.CursorHint.Text = message or "Travel unavailable. Please retry."
	elseif result then self.CursorHint.Text = "" end
end

-- Tells the lobby which How To Play screen its button opens.
function Lobby:SetHelp(help)
	self.Help = help
end

-- Shows or hides the menu bar and its hints, and updates the button captions.
function Lobby:RefreshChrome()
    local player = Players.LocalPlayer
    local field = player:GetAttribute("InRound") == true or player:GetAttribute("InShootingRange") == true
    local panelOpen = Menu.Panel() ~= nil
    self.Nav.Visible = not field and not panelOpen
    self.Brand.Visible = self.Nav.Visible
    self.HelpButton.Visible = self.Nav.Visible
    self.StatsPanel.Visible = not field and not panelOpen
    self.RangeBack.Visible = player:GetAttribute("InShootingRange") == true and not panelOpen
    self.CursorHint.Visible = player:GetAttribute("TipsEnabled") ~= false and (Menu.Active.Cursor == true or (not field and not panelOpen))
    self.CursorHint.Text = field and "Right Shift: return to aiming"
        or "Hold right mouse to look around"
    self.CursorHint.Position = field and UDim2.fromOffset(16, 8) or UDim2.new(0.5, -330, 1, -204)
    self.CursorHint.TextXAlignment = field and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
    for index, control in self.NavButtons do
        local name = index == 1 and (player:GetAttribute("Queued") and "Leave queue" or "Play") or self.Actions[index][1]
        -- The Events button changes its caption while a weekly event is running.
        if index == 2 and Workspace:GetAttribute("ActiveEventId") then name = "Event live" end
        control.Caption.Text = name
        control.BackgroundColor3 = index == 1 and player:GetAttribute("Queued") and C.Red or self.NavColors[index]
    end
end

-- Highlights one of the menu buttons.
function Lobby:Select(index)
    if not index or not self.Actions[index] or Menu.Panel() or Players.LocalPlayer:GetAttribute("InRound") or Players.LocalPlayer:GetAttribute("InShootingRange") then return end
    self.Selected = index
    self:RefreshChrome()
end

-- Does whatever the highlighted button does.
function Lobby:ActivateSelection()
    if Menu.Panel() or Players.LocalPlayer:GetAttribute("InRound") or Players.LocalPlayer:GetAttribute("InShootingRange") then return end
    self.Actions[self.Selected][2]()
end

-- Closes the menu pages when the player enters a raid or the range.
function Lobby:UpdateVisibility()
    local player = Players.LocalPlayer
    local field = player:GetAttribute("InRound") == true or player:GetAttribute("InShootingRange") == true
    if field ~= self.WasField then Menu.Set("Cursor", false) end
    self.WasField = field
    if field then self:Open(nil) end
    self:RefreshChrome()
end

-- Opens a page (or closes the pages if none is given) and loads its contents from the server.
function Lobby:Open(page)
	if page and (Players.LocalPlayer:GetAttribute("InRound") or Players.LocalPlayer:GetAttribute("InShootingRange")) then return end
	self.Page, self.Modal.Visible = page, page ~= nil
	self.Overlay.Visible = page ~= nil
	if page then self.Scroll.CanvasPosition = Vector2.zero end
	Menu.Set("Lobby", page ~= nil)
	self:RefreshChrome()
	if not page then return end
	self.Message.Text = ""
	self:Render()
	task.spawn(function() self:Request(page == "Market" and "Market" or "Get", self.PageNumber); if self.Page then self:Render() end end)
end

-- Adds one card to the open page.
function Lobby:Row(height)
	local row = Theme.CatalogCard(self.Scroll, UDim2.new(1, -8, 0, height), UDim2.new(), Theme.TileColors[(#self.Rows % #Theme.TileColors) + 1])
	row.LayoutOrder = #self.Rows + 1
	table.insert(self.Rows, row)
	return row
end

-- Adds the gun attachment cards to the Weapons page: what each one does, the level it needs,
-- and a button to fit it or take it off. The server checks the level and saves the choice.
function Lobby:RenderAttachments()
    local ink, muted = Theme.Catalog.Text, Theme.Catalog.Muted
    local heading = self:Row(70)
    label(heading, "Gun attachments", UDim2.new(1, -32, 0, 30), UDim2.fromOffset(16, 8), 22, ink).Font = Enum.Font.BuilderSansBold
    label(heading, "One attachment goes on the gun you start each raid with. It stays on that gun if you drop it.",
        UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 40), 14, muted)
    local row = self:Row(196)
    row.BackgroundTransparency = 1; row:FindFirstChildOfClass("UIStroke").Transparency = 1
    local fitted = self.Stats and self.Stats.Loadout.Attachment
    for index, id in AttachmentConfig.Order do
        local attachment = AttachmentConfig.Attachments[id]
        local card = Theme.CatalogCard(row, UDim2.new(1/3, -8, 1, 0), UDim2.new((index-1)/3, 0, 0, 0), Theme.TileColors[(index-1)%#Theme.TileColors+1])
        Theme.Icon(card, "Gear", 34, UDim2.fromOffset(12, 12), C.Blue)
        label(card, attachment.DisplayName, UDim2.new(1, -66, 0, 34), UDim2.fromOffset(54, 12), 18, ink).Font = Enum.Font.BuilderSansBold
        label(card, attachment.Description, UDim2.new(1, -24, 0, 44), UDim2.fromOffset(12, 54), 14, muted)
        label(card, "Level " .. attachment.Level, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 104), 14, muted)
        local available = self.Stats and self.Stats.Level >= attachment.Level
        local selected = fitted == id
        local action = button(card, selected and "Fitted (press to remove)" or available and "Fit" or "Locked",
            UDim2.new(1, -24, 0, 38), UDim2.fromOffset(12, 142), function()
                if available then self:Request("Attachment", selected and "None" or id) end
            end, selected and C.Green or available and C.Blue or Theme.Catalog.Preview)
        if not available then action.TextColor3 = muted end
    end
end

-- Adds a large card with an icon, a title and a description.
function Lobby:FeatureCard(icon, title, description, accent)
    local row = self:Row(248)
    local badge = panel(row, UDim2.fromOffset(110, 110), UDim2.new(0.5, -55, 0, 16), accent)
    Theme.Icon(badge, icon, 76, UDim2.fromOffset(17, 17))
    Theme.CatalogLabel(row, title, UDim2.new(1, -48, 0, 42), UDim2.fromOffset(24, 138), 28).TextXAlignment = Enum.TextXAlignment.Center
    Theme.CatalogLabel(row, description, UDim2.new(1, -80, 0, 42), UDim2.fromOffset(40, 188), 18, Theme.Catalog.Muted).TextXAlignment = Enum.TextXAlignment.Center
end

-- The cosmetics a player owns, one entry per item, rarest first.
function Lobby:OwnedCosmetics()
	local owned, order = {}, {}
	for _, item in self.Items or {} do
		local info = Cosmetics.Describe(item.ItemIndex)
		if info then
			if not owned[info.Index] then
				owned[info.Index] = { Info = info, Count = 0, Odds = Catalog.OddsText(item) }
				table.insert(order, owned[info.Index])
			end
			owned[info.Index].Count += 1
		end
	end
	table.sort(order, function(a, b) return a.Info.Index > b.Info.Index end)
	return order
end

-- Draws the Customize page: what is being worn and what else the player owns.
function Lobby:RenderCustomize()
	local label, muted = Theme.CatalogLabel, Theme.Catalog.Muted
	local equipped = self.Stats and self.Stats.Cosmetics or {}
	-- Adds a see-through row used for spacing and headings.
	local function clearRow(height)
		local row = self:Row(height)
		row.BackgroundTransparency = 1
		row:FindFirstChildOfClass("UIStroke").Transparency = 1
		return row
	end
	local wearing = clearRow(190)
	for position, slot in Cosmetics.Slots do
		local card = Theme.CatalogCard(wearing, UDim2.new(1 / 3, -8, 1, 0), UDim2.new((position - 1) / 3, 0, 0, 0),
			Theme.TileColors[(position - 1) % #Theme.TileColors + 1])
		card.Name = "Wearing" .. slot
		label(card, Cosmetics.SlotLabels[slot], UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 6), 13, muted)
		local info = Cosmetics.Describe(equipped[slot])
		local preview = Theme.Panel(card, UDim2.new(1, -24, 0, 84), UDim2.fromOffset(12, 30), Theme.Catalog.Preview)
		if info then
			Theme.CosmeticPreview(preview, info.Index, UDim2.fromScale(1, 1), UDim2.new())
			label(card, info.Name, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 116), 16).Font = Enum.Font.BuilderSansBold
			button(card, "Take off", UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 146), function()
				self:Request("UnequipCosmetic", slot)
			end, C.Red)
		else
			label(preview, "Empty", UDim2.fromScale(1, 1), UDim2.new(), 16, muted).TextXAlignment = Enum.TextXAlignment.Center
			label(card, "Nothing equipped", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 116), 14, muted)
		end
	end
	if not self.Items then
		label(self:Row(60), "Loading your cosmetics...", UDim2.new(1, -32, 1, 0), UDim2.fromOffset(16, 0), 16)
		return
	end
	local owned = self:OwnedCosmetics()
	if #owned == 0 then
		self:FeatureCard("Customize", "No cosmetics yet", "Extract a Golden Cache to earn something to wear.", C.Purple)
		button(self:Row(66), "Play a raid", UDim2.fromOffset(220, 42), UDim2.fromOffset(16, 12), function() self:TravelTo("Queue") end, C.Green)
		return
	end
	for _, slot in Cosmetics.Slots do
		local shown, row = 0, nil
		for _, entry in owned do
			local info = entry.Info
			if info.Slot ~= slot then continue end
			if shown == 0 then
				label(self:Row(40), Cosmetics.SlotLabels[slot], UDim2.new(1, -24, 1, 0), UDim2.fromOffset(12, 0), 17).Font = Enum.Font.BuilderSansBold
			end
			if shown % 3 == 0 then row = clearRow(254) end
			local card = Theme.CatalogCard(row, UDim2.new(1 / 3, -8, 1, 0), UDim2.new(shown % 3 / 3, 0, 0, 0), Theme.TileColors[shown % #Theme.TileColors + 1])
			card.Name = "Cosmetic" .. info.Index
			shown += 1
			local preview = Theme.Panel(card, UDim2.new(1, -20, 0, 110), UDim2.fromOffset(10, 10), Theme.Catalog.Preview)
			Theme.CosmeticPreview(preview, info.Index, UDim2.fromScale(1, 1), UDim2.new())
			label(card, info.Name, UDim2.new(1, -24, 0, 26), UDim2.fromOffset(12, 122), 17).Font = Enum.Font.BuilderSansBold
			label(card, info.Rarity.Name .. "  /  " .. entry.Odds, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 148), 13, info.Rarity.Color)
			label(card, entry.Count > 1 and "Owned x" .. entry.Count or "Owned", UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 170), 13, muted)
			local worn = equipped[slot] == info.Index
			button(card, worn and "Wearing" or "Wear", UDim2.new(1, -24, 0, 38), UDim2.fromOffset(12, 200), function()
				if worn then self:Request("UnequipCosmetic", slot) else self:Request("EquipCosmetic", info.Index) end
			end, worn and C.Green or C.Blue)
		end
	end
end

-- Draws the Events page: the event running now and the ones coming up.
function Lobby:RenderEvents()
	local label, muted = Theme.CatalogLabel, Theme.Catalog.Muted
	local now = Workspace:GetServerTimeNow()
	local active = EventSchedule.Find(Workspace:GetAttribute("ActiveEventId"))
	local upcoming = EventSchedule.Upcoming(now, 3)
	-- Lists an event's bonuses.
	local function perks(row, event, y)
		for index, perk in EventSchedule.Perks(event) do
			label(row, "+  " .. perk, UDim2.new(1, -48, 0, 24), UDim2.fromOffset(24, y + (index - 1) * 26), 16)
		end
	end
	if active then
		local row = self:Row(238)
		row.Name = "ActiveEvent"
		local badge = panel(row, UDim2.fromOffset(104, 30), UDim2.fromOffset(24, 18), C.Green)
		Theme.Label(badge, "LIVE NOW", UDim2.fromScale(1, 1), UDim2.new(), 14).TextXAlignment = Enum.TextXAlignment.Center
		local remaining = (Workspace:GetAttribute("ActiveEventEndsAt") or now) - now
		label(row, "Ends in " .. EventSchedule.Duration(remaining), UDim2.new(1, -170, 0, 30), UDim2.fromOffset(140, 18), 14, muted)
		label(row, active.Name, UDim2.new(1, -48, 0, 40), UDim2.fromOffset(24, 56), 28).Font = Enum.Font.BuilderSansBold
		perks(row, active, 100)
		button(row, "Play a raid", UDim2.fromOffset(220, 42), UDim2.new(0, 24, 1, -56), function() self:TravelTo("Queue") end, C.Green)
	elseif upcoming[1] then
		self:FeatureCard("Events", "No event right now", upcoming[1].Event.Name .. " starts in "
			.. EventSchedule.Duration(upcoming[1].StartsAt - now) .. ".", C.Purple)
	else
		self:FeatureCard("Events", "No events scheduled", "Jump into a raid!", C.Purple)
	end
	if upcoming[1] then
		label(self:Row(40), "Coming up", UDim2.new(1, -24, 1, 0), UDim2.fromOffset(12, 0), 17).Font = Enum.Font.BuilderSansBold
	end
	for _, entry in upcoming do
		local lines = EventSchedule.Perks(entry.Event)
		local row = self:Row(54 + #lines * 26)
		label(row, entry.Event.Name, UDim2.new(1, -230, 0, 30), UDim2.fromOffset(24, 10), 18).Font = Enum.Font.BuilderSansBold
		local starts = label(row, "Starts in " .. EventSchedule.Duration(entry.StartsAt - now), UDim2.fromOffset(190, 30), UDim2.new(1, -206, 0, 10), 14, muted)
		starts.TextXAlignment = Enum.TextXAlignment.Right
		perks(row, entry.Event, 42)
	end
	if RunService:IsStudio() then
		-- This uses the test controls that only exist in Studio. They are not in the live game.
		button(self:Row(58), "Studio test: force next event", UDim2.fromOffset(280, 38), UDim2.fromOffset(12, 10), function()
			local remote = ReplicatedStorage:FindFirstChild("RebirthTestRequest")
			local ok, reply = pcall(function() return remote:InvokeServer("Event") end)
			self.Message.Text = ok and tostring(reply) or "Studio test service is not ready."
		end)
	end
end

-- Draws whichever page is open.
function Lobby:Render()
	local label = Theme.CatalogLabel
	local ink, muted = Theme.Catalog.Text, Theme.Catalog.Muted
	for _, row in self.Rows do row:Destroy() end
	table.clear(self.Rows)
	self.Title.Text = self.Page
	self.TitleIcon:Destroy()
	self.TitleIcon = Theme.Icon(self.Modal, self.Page, 44, UDim2.fromOffset(18, 16), C.Blue)
	if self.Page == "Stats" then
		self.Description.Text = "Your raid record"
		if not self.Stats then label(self:Row(60), "Loading your stats...", UDim2.new(1, -32, 1, 0), UDim2.fromOffset(16, 0), 16); return end
		local stats = self.Stats
		local values = {{"Level", stats.Level}, {"Coins", Rules.Format(stats.Coins)}, {"Wins", stats.Wins}, {"Losses", stats.Losses}, {"Kills", stats.Kills}, {"Deaths", stats.Deaths}, {"K / D", string.format("%.2f", stats.Kills / math.max(1, stats.Deaths))}, {"Raids played", stats.Games}}
        local row
        for index, entry in values do
            if (index - 1) % 3 == 0 then row = self:Row(114); row.BackgroundTransparency = 1; row:FindFirstChildOfClass("UIStroke").Transparency = 1 end
            local card = Theme.CatalogCard(row, UDim2.new(1/3, -8, 1, 0), UDim2.new((index-1)%3/3, 0, 0, 0), Theme.TileColors[(index-1)%#Theme.TileColors+1])
            local icons = {"Stats", "Market", "Win", "Back", "Damage", "Health", "Range", "Play"}
            Theme.Icon(card, icons[index], 38, UDim2.new(1, -54, 0, 16), C.Blue)
            label(card, entry[1], UDim2.new(1, -32, 0, 24), UDim2.fromOffset(16, 14), 14, muted)
            label(card, tostring(entry[2]), UDim2.new(1, -32, 0, 54), UDim2.fromOffset(16, 44), 34, C.Blue).Font = Enum.Font.BuilderSansBold
        end
	elseif self.Page == "Customize" then
		self.Description.Text = "Wear what you extract. Everyone in the lobby and your raids can see it."
		self:RenderCustomize()
    elseif self.Page == "Events" then
        self.Description.Text = "A new event every week. Bonuses apply to every raid that starts while it is live."
        self:RenderEvents()
	elseif self.Page == "Weapons" then
		self.Description.Text = "Level up to unlock. Pick your starters and a gun attachment."
        local row
        for index, definition in Config.Weapons do
            local id = definition.Id
            local weapon = Weapons.Weapons[id] or Weapons.Melee[id]
            if (index - 1) % 3 == 0 then row = self:Row(254); row.BackgroundTransparency = 1; row:FindFirstChildOfClass("UIStroke").Transparency = 1 end
            local card = Theme.CatalogCard(row, UDim2.new(1/3, -8, 1, 0), UDim2.new((index-1)%3/3, 0, 0, 0), Theme.TileColors[(index-1)%#Theme.TileColors+1])
            local preview = Theme.Panel(card, UDim2.new(1, -20, 0, 110), UDim2.fromOffset(10, 10), Theme.Catalog.Preview)
            Theme.ItemPreview(preview, id, UDim2.fromScale(1, 1), UDim2.new())
            label(card, weapon and weapon.DisplayName or id, UDim2.new(1, -24, 0, 42), UDim2.fromOffset(12, 122), 18).Font = Enum.Font.BuilderSansBold
            label(card, "Level " .. definition.Level, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 170), 14, muted)
            local claimed = self.Stats and self.Stats.Claimed[id]
            local selected = self.Stats and self.Stats.Loadout[definition.Category] == id
            local available = self.Stats and self.Stats.Level >= definition.Level
            local action = button(card, selected and "Equipped" or claimed and "Equip" or available and "Claim free" or "Locked",
                UDim2.new(1, -24, 0, 38), UDim2.fromOffset(12, 200), function()
                    if available and not selected then self:Request(claimed and "Select" or "Claim", id) end
                end, selected and C.Green or available and C.Blue or Theme.Catalog.Preview)
            if not available then action.TextColor3 = muted end
        end
        self:RenderAttachments()
	elseif self.Page == "Market" then
		self.Description.Text = "Buy & sell your finds"
		local navigation = self:Row(42)
		label(navigation, "Page " .. self.PageNumber .. (self.Market and self.Market.Temporary and " / Test" or ""), UDim2.new(1, -244, 1, 0), UDim2.fromOffset(12, 0), 12)
		button(navigation, "Previous", UDim2.fromOffset(74, 28), UDim2.new(1, -238, 0, 7), function() self.PageNumber = math.max(1, self.PageNumber - 1); self:Request("Market", self.PageNumber) end)
		button(navigation, "Refresh", UDim2.fromOffset(70, 28), UDim2.new(1, -158, 0, 7), function() self:Request("Market", self.PageNumber) end)
		button(navigation, "Next", UDim2.fromOffset(66, 28), UDim2.new(1, -82, 0, 7), function() if self.Market and self.Market.More then self.PageNumber += 1; self:Request("Market", self.PageNumber) end end)
		for _, listing in self.Market and self.Market.Listings or {} do
			local row, own = self:Row(100), listing.Seller == Players.LocalPlayer.UserId
            Theme.Icon(row, "Collection", 40, UDim2.fromOffset(16, 28), C.Gold)
            local rarity = Cosmetics.RarityOf(listing.Item)
            label(row, Catalog.Name(listing.Item), UDim2.new(1, -250, 0, 30), UDim2.fromOffset(72, 12), 18).Font = Enum.Font.BuilderSansBold
            label(row, rarity.Name .. "  /  " .. Catalog.OddsText(listing.Item), UDim2.new(1, -250, 0, 22), UDim2.fromOffset(72, 44), 13, rarity.Color)
            label(row, own and "Your listing" or "Seller #" .. listing.Seller, UDim2.new(1, -250, 0, 20), UDim2.fromOffset(72, 70), 12, muted)
			button(row, own and "Cancel listing" or "Buy: " .. listing.Price, UDim2.fromOffset(132, 36), UDim2.new(1, -146, 0, 32), function()
				self:Request(own and "Cancel" or "Buy", listing.Id)
			end, own and C.Red or C.Green)
		end
		if not self.Market or #self.Market.Listings == 0 then label(self:Row(48), "No listings yet", UDim2.new(1, -24, 1, 0), UDim2.fromOffset(12, 0), 13) end
		label(self:Row(40), "Sell your finds", UDim2.new(1, -24, 1, 0), UDim2.fromOffset(12, 0), 17, ink).Font = Enum.Font.BuilderSansBold
		for _, item in self.Items or {} do
			local row = self:Row(78)
			local rarity = Cosmetics.RarityOf(item)
			label(row, Catalog.Name(item), UDim2.new(1, -280, 0, 32), UDim2.fromOffset(14, 8), 16).Font = Enum.Font.BuilderSansBold
			local info = Cosmetics.Describe(item.ItemIndex)
			local worn = info and self.Stats and self.Stats.Cosmetics and self.Stats.Cosmetics[info.Slot] == info.Index
			label(row, rarity.Name .. "  /  " .. Catalog.OddsText(item) .. (worn and "  /  Wearing" or ""),
				UDim2.new(1, -280, 0, 26), UDim2.fromOffset(14, 42), 13, rarity.Color)
			local price = Instance.new("TextBox")
			price.Size, price.Position, price.Parent = UDim2.fromOffset(102, 34), UDim2.new(1, -250, 0, 22), row
			price.Text, price.PlaceholderText, price.ClearTextOnFocus = "", "Coin price", false
			Theme.Surface(price, Theme.Catalog.Preview)
			price.TextColor3, price.PlaceholderColor3, price.TextSize, price.Font = ink, muted, 14, Enum.Font.BuilderSans
			button(row, "Sell", UDim2.fromOffset(124, 34), UDim2.new(1, -136, 0, 22), function() self:Request("List", item.Uid, tonumber(price.Text)) end, C.Blue)
		end
		if not self.Items or #self.Items == 0 then label(self:Row(50), "Extract a cache to start selling.", UDim2.new(1, -24, 1, 0), UDim2.fromOffset(12, 0), 13) end
	end
end

return Lobby
