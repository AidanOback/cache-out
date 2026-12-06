-- The inventory on the player's screen: the hotbar, the bag you can drag items around in,
-- the collection of extracted items, and the "pick up" prompt when looking at loot.
-- It only shows things and sends requests. The server decides what the player really has.
local Theme = require(script.Parent.UITheme)
local C = Theme.Colors
local Menu = require(script.Parent.MenuState)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local ItemConfig = require(ReplicatedStorage.Shared.ItemConfig)
local RoundConfig = require(ReplicatedStorage.Shared.RoundConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)
local Attachments = require(ReplicatedStorage.Shared.WeaponAttachments)
local ItemStats = require(ReplicatedStorage.Shared.ItemStats)
local Catalog = require(ReplicatedStorage.Shared.ExtractionCatalog)
local Cosmetics = require(ReplicatedStorage.Shared.CosmeticConfig)
local RebirthTestPanel = require(script.Parent.RebirthTestPanel)
local HOTBAR_WIDTH, HOTBAR_HEIGHT, HOTBAR_GAP = 72, 72, 8

-- Counts the filled slots.
local function itemCount(items)
	local count = 0
	for _, item in items do if item then count += 1 end end
	return count
end

local InventoryController = {}
InventoryController.__index = InventoryController

-- Turns off Roblox's built-in backpack bar, since the game has its own.
local function disableRobloxBackpack()
	for _ = 1, 10 do
		local success = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		end)
		if success then
			return
		end
		task.wait(0.1)
	end
	warn("Cache Out could not disable the Roblox backpack UI")
end

-- True if a screen point is inside a screen element.
local function pointInside(guiObject, point)
	local position = guiObject.AbsolutePosition
	local size = guiObject.AbsoluteSize
	return point.X >= position.X
		and point.X <= position.X + size.X
		and point.Y >= position.Y
		and point.Y <= position.Y + size.Y
end

-- Builds the inventory screens and connects them to the server.
function InventoryController.new(inputController, cameraController)
	disableRobloxBackpack()

	local self = setmetatable({}, InventoryController)
	self._inputController = inputController
	self._cameraController = cameraController
	self._items = {}
	self._ammo = { Light = 0, Medium = 0, Heavy = 0, Explosive = 0 }
	self._equippedSlot = nil
	self._isOpen = false
	self._inRound = false
	self._draggedSlot = nil
	self._dragPreview = nil
	self._hoveredSlot = nil
	self._aimedGroundItem = nil
	self._holdItem = nil
	self._holdStartedAt = 0
	self._slotButtons = {}
	self._stateChangedEvent = Instance.new("BindableEvent")
	self.StateChanged = self._stateChangedEvent.Event
	self._inventoryRequest = ReplicatedStorage:WaitForChild("InventoryRequest", 10)

	Menu.Opening.Event:Connect(function(name) if name ~= "Inventory" then self:SetOpen(false) end end)
	self:_createInterface()
	self:_connectInputs()

	if self._inventoryRequest then
		self:_request("Get")
	else
		warn("Cache Out inventory remote was not created by the server")
	end

	return self
end

local roundCorners = Theme.Corner

-- Makes one text label.
local function textLabel(parent, text, position, size, fontSize, color)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Font = Enum.Font.BuilderSansMedium
	label.Text = text
	label.TextSize = fontSize
	label.TextColor3 = color or C.Text
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.ZIndex = 5
	label.Parent = parent
	return label
end

-- Makes a small 3D picture of an item.
local function itemPreview(parent, itemId, compact)
    return Theme.ItemPreview(parent, itemId, UDim2.new(1, compact and -14 or -10, 0, compact and 36 or 94),
        UDim2.fromOffset(compact and 7 or 5, compact and 17 or 22))
end

-- Builds every part of the inventory screen.
function InventoryController:_createInterface()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "InventoryGui"
	gui.DisplayOrder = 5
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	gui.Parent = playerGui
	self._playerGui = playerGui
	self._screenGui = gui

	local overlay = Instance.new("Frame")
	overlay.BackgroundColor3 = C.Background
	overlay.BackgroundTransparency = 0.15
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.Visible = false
	overlay.ZIndex = 1
	overlay.Parent = gui
	self._overlay = overlay

	local modal = Instance.new("Frame")
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromOffset(820, 600)
	modal.BackgroundColor3 = C.Panel
	modal.BorderSizePixel = 0
	modal.ZIndex = 2
	modal.Parent = overlay
	Theme.Surface(modal)
	self._modal = modal
	self._modalScale = Instance.new("UIScale")
	self._modalScale.Parent = modal
	self._title = textLabel(modal, "Inventory", UDim2.fromOffset(78, 22), UDim2.fromOffset(650, 36), 28)
	self._title.Font = Enum.Font.BuilderSansBold
	Theme.Icon(modal, "Gear", 44, UDim2.fromOffset(20, 16), C.Gold)
	self._subtitle = textLabel(modal, "Drag occupied slots to swap gear.", UDim2.fromOffset(28, 65), UDim2.fromOffset(730, 34), 14, C.Muted)
	Theme.Close(modal, function() self:SetOpen(false) end)

	local hotbar = Instance.new("Frame")
	hotbar.AnchorPoint = Vector2.new(0.5, 1)
	hotbar.BackgroundTransparency = 1
	hotbar.Position = UDim2.new(0.5, 0, 1, -10)
	hotbar.Size = UDim2.fromOffset(820, 92)
	hotbar.ZIndex = 3
	hotbar.Parent = gui
	self._hotbar = hotbar
	self._hotbarScale = Instance.new("UIScale")
	self._hotbarScale.Parent = hotbar
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = hotbar
	self._layout = layout
	local equipment = Instance.new("Frame")
	equipment.BackgroundColor3 = Theme.Inventory.Card
	equipment.BorderSizePixel = 0
	equipment.Position = UDim2.fromOffset(840, 0)
	equipment.Size = UDim2.fromOffset(300, 342)
	equipment.Visible = false
	equipment.ZIndex = 6
	equipment.Parent = modal
	roundCorners(equipment, 12)
	self._equipmentPanel = equipment
	self._equipmentName = textLabel(equipment, "", UDim2.fromOffset(18, 14), UDim2.new(1, -36, 0, 48), 20)
	self._equipmentName.Font = Enum.Font.BuilderSansBold
	self._equipmentInfo = textLabel(equipment, "", UDim2.fromOffset(18, 78), UDim2.new(1, -36, 1, -94), 14, C.Muted)
	self._equipmentInfo.TextYAlignment = Enum.TextYAlignment.Top
	self._equipmentInfo.LineHeight = 1.25
	self._equipmentName.ZIndex, self._equipmentInfo.ZIndex = 7, 7

	local extractionPanel = Instance.new("Frame")
	extractionPanel.BackgroundColor3 = Color3.fromRGB(125, 77, 20)
	extractionPanel.BorderSizePixel = 0
	extractionPanel.Position = UDim2.fromOffset(28, 332)
	extractionPanel.Size = UDim2.fromOffset(764, 60)
	extractionPanel.ZIndex = 3
	extractionPanel.Parent = modal
	roundCorners(extractionPanel)
	self._extractionPanel = extractionPanel
	Theme.Icon(extractionPanel, "Collection", 32, UDim2.fromOffset(16, 14), C.Gold)
	self._extractionLabel = textLabel(extractionPanel, "Find the golden cache", UDim2.fromOffset(82, 8), UDim2.new(1, -98, 1, -16), 18, C.Gold)

	local storage = Instance.new("ScrollingFrame")
	storage.BackgroundTransparency = 1
	storage.BorderSizePixel = 0
	storage.Position = UDim2.fromOffset(28, 158)
	storage.Size = UDim2.fromOffset(764, 352)
	storage.CanvasSize = UDim2.new()
	storage.AutomaticCanvasSize = Enum.AutomaticSize.Y
	storage.ScrollBarThickness = 5
	storage.ScrollBarImageColor3 = C.Muted
	storage.ZIndex = 3
	storage.Parent = modal
	local storageLayout = Instance.new("UIListLayout")
	storageLayout.Padding = UDim.new(0, 10)
	storageLayout.SortOrder = Enum.SortOrder.LayoutOrder
	storageLayout.Parent = storage
	self._storagePanel = storage
	self._storageRows = {}
	self._storageStatus = textLabel(modal, "", UDim2.fromOffset(28, 526), UDim2.fromOffset(764, 46), 14, Color3.fromRGB(143, 180, 169))
	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency, tabs.Position, tabs.Size = 1, UDim2.fromOffset(28, 112), UDim2.fromOffset(764, 34)
	tabs.Visible, tabs.Parent = false, modal
	tabs.ZIndex = 3
	self._gearTabs, self._gearTabButtons = tabs, {}
    local search = Instance.new("TextBox")
    search.Name, search.Text, search.PlaceholderText = "SearchCollection", "", "Search your collection"
    search.Size, search.Position = UDim2.fromOffset(348, 34), UDim2.fromOffset(416, 0)
    search.ClearTextOnFocus, search.TextSize, search.Font = false, 15, Enum.Font.BuilderSans
    Theme.Surface(search, Theme.Catalog.Card)
    search.TextColor3, search.PlaceholderColor3 = Theme.Catalog.Text, Theme.Catalog.Muted
    search.Parent, self._search = tabs, search
    search.ZIndex = 4
    search:GetPropertyChangedSignal("Text"):Connect(function()
        self._storagePanel.CanvasPosition = Vector2.zero
        self:_rebuildStorage(self._securedItems or {}, self._saveStatus)
    end)
	for index, name in { "Collection", "Notebook" } do
		local button = Instance.new("TextButton")
		button.Name, button.Text = "Gear" .. name, name
		Theme.ButtonStyle(button)
		button.Position, button.Size = UDim2.fromOffset((index - 1) * 194, 0), UDim2.fromOffset(182, 32)
		button.Font, button.TextSize, button.TextColor3 = Enum.Font.BuilderSansBold, 14, Color3.fromRGB(229, 236, 245)
		button.BorderSizePixel, button.ZIndex, button.Parent = 0, 5, tabs
		roundCorners(button, 8)
		Theme.Icon(button, name, 20, UDim2.fromOffset(10, 6), C.Muted)
		button.Activated:Connect(function() self:SetGearTab(name) end)
		self._gearTabButtons[name] = button
	end

	local prompt = textLabel(gui, "", UDim2.new(0.5, 0, 0.5, 65), UDim2.fromOffset(360, 66), 15)
	prompt.AnchorPoint = Vector2.new(0.5, 0.5)
	prompt.BackgroundColor3 = C.Panel
	prompt.BackgroundTransparency = 0.06
	prompt.TextXAlignment = Enum.TextXAlignment.Center
	prompt.Visible = false
	roundCorners(prompt)
	self._interactionPrompt = prompt
	self:_updateHotbarScale()
	local camera = Workspace.CurrentCamera
	if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(function() self:_updateHotbarScale() end) end
	Players.LocalPlayer:GetAttributeChangedSignal("StorageRevision"):Connect(function()
		if not self._inRound then self:_request("Get") end
	end)

end

-- Resizes the hotbar to fit the screen.
function InventoryController:_updateHotbarScale()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local field = self._inRound == true
	local height = field and (self._extractionItem and not self._inShootingRange and 410 or 342) or 600
	local width = field and 1460 or 820
	local scale = math.max(0.1, math.min((camera.ViewportSize.X - 32) / width, (camera.ViewportSize.Y - 80) / height, 1))
	self._modalScale.Scale = scale
	self._modal.Size = UDim2.fromOffset(820, height)
	self._modal.Position = UDim2.new(0.5, 0, 0.5, 0)
	local rowWidth = ItemConfig.MaxInventorySlots * HOTBAR_WIDTH + (ItemConfig.MaxInventorySlots - 1) * HOTBAR_GAP
	self._hotbarScale.Scale = self._isOpen and 1 or math.min((camera.ViewportSize.X - 24) / rowWidth, 1)
end

-- Redraws the collection of extracted items.
function InventoryController:_rebuildStorage(items, saveStatus)
    -- Makes one text label in the collection's colours.
    local function textLabel(parent, text, position, size, fontSize, color)
        if not color or color == C.Text then color = Theme.Catalog.Text end
        if color == C.Muted then color = Theme.Catalog.Muted end
        return Theme.CatalogLabel(parent, text, size, position, fontSize, color)
    end
    local query = self._search and self._search.Text:lower() or ""
	self._title.Text = "Gear"
	self._subtitle.Text = string.format("%d collected", #items)
	for _, row in self._storageRows do row:Destroy() end
	table.clear(self._storageRows)
	if RunService:IsStudio() and self._notebookMode and not self._testPanel then
		self._testPanel = RebirthTestPanel.Create(self._storagePanel)
	end
	if self._testPanel then self._testPanel.Visible = self._notebookMode == true end
	local statusText = {
        Testing = "Test mode / Not saved", Loading = "Loading...", Saving = "Saving...",
        Saved = "Saved", Retrying = "Save failed / Retrying...", SessionOnly = "Test session / Not saved",
    }
	self._storageStatus.Text = statusText[saveStatus] or statusText.Loading
	if self._notebookMode then
		local discovered = {}
		for _, item in items do if item.ItemIndex and item.ItemIndex > 0 then discovered[item.ItemIndex] = (discovered[item.ItemIndex] or 0) + 1 end end
		for index, item in Catalog.Items do
			local unlocked = discovered[index] ~= nil
			local rarity = Cosmetics.RarityOf(item)
			local text = (item.Secret and not unlocked) and "SECRET ENTRY"
				or string.format("%s  /  %s  /  %s", item.DisplayName, rarity.Name, Catalog.OddsText(item))
			if query ~= "" and not text:lower():find(query, 1, true) then continue end
            local row = Theme.CatalogCard(self._storagePanel, UDim2.new(1, -16, 0, 64), UDim2.new())
			row.ZIndex, row.LayoutOrder = 3, index
			Theme.Icon(row, "Notebook", 26, UDim2.fromOffset(12, 19), unlocked and rarity.Color or Theme.Catalog.Muted)
			textLabel(row, string.format("#%03d  /  %s", index, text), UDim2.fromOffset(54, 8), UDim2.new(0.72, -60, 0, 48), 15, C.Text)
			local badge = textLabel(row, unlocked and ("Collected x" .. discovered[index]) or "Undiscovered", UDim2.new(0.72, 0, 0, 14), UDim2.new(0.28, -14, 0, 36), 13, unlocked and C.Green or Theme.Catalog.Muted)
			badge.TextXAlignment = Enum.TextXAlignment.Right
			table.insert(self._storageRows, row)
		end
        if #self._storageRows == 0 then
            local empty = textLabel(self._storagePanel, "No matches",
                UDim2.new(), UDim2.new(1, -14, 0, 130), 18, C.Muted)
            empty.TextXAlignment = Enum.TextXAlignment.Center
            table.insert(self._storageRows, empty)
        end
        self._subtitle.Text = string.format("%d rebirth coins", self._rebirths or 0)
		if Players.LocalPlayer:GetAttribute("RebirthTesting") then self._storageStatus.Text = "Test mode / Not saved" end
		return
	end
	-- Copies of the same item share one card. Old caches with no item number each get their own.
	local filtered, stacks = {}, {}
    for _, item in items do
		local name = Catalog.Name(item)
		local rarity = Cosmetics.RarityOf(item)
		if query ~= "" and not (name .. " " .. rarity.Name):lower():find(query, 1, true) then continue end
		local key = (item.Kind == "RebirthCoin" and "Coin") or (item.ItemIndex and item.ItemIndex > 0 and item.ItemIndex) or nil
		local stack = key and stacks[key]
		if stack then stack.Count += 1; continue end
		stack = { Item = item, Name = name, Rarity = rarity, Count = 1 }
		if key then stacks[key] = stack end
		table.insert(filtered, stack)
    end
    items = filtered
    if #items == 0 then
        local empty = textLabel(self._storagePanel, query ~= "" and "No items match" or "Extract a cache to start!",
			UDim2.new(), UDim2.new(1, -14, 0, 130), 18, Theme.Catalog.Muted)
		empty.TextXAlignment = Enum.TextXAlignment.Center
		table.insert(self._storageRows, empty)
		return
	end
	local row
	for index, stack in items do
		local item, rarity = stack.Item, stack.Rarity
		local cosmetic = Cosmetics.Describe(item.ItemIndex)
		if (index - 1) % 3 == 0 then
			row = Instance.new("Frame")
			row.Size, row.BackgroundTransparency, row.LayoutOrder = UDim2.new(1, -12, 0, 172), 1, index
			row.ZIndex, row.Parent = 3, self._storagePanel
			table.insert(self._storageRows, row)
		end
		local card = Theme.CatalogCard(row, UDim2.new(1 / 3, -8, 1, 0), UDim2.new((index - 1) % 3 / 3, 0, 0, 0), Theme.TileColors[(index - 1) % #Theme.TileColors + 1])
		card.ZIndex = 3
		local badge = Theme.Panel(card, UDim2.fromOffset(62, 62), UDim2.fromOffset(14, 10), Theme.Catalog.Preview)
		if cosmetic then Theme.CosmeticPreview(badge, cosmetic.Index, UDim2.fromScale(1, 1), UDim2.new())
		else Theme.Icon(badge, "Collection", 44, UDim2.fromOffset(9, 9), rarity.Color) end
		local name = textLabel(card, stack.Name, UDim2.fromOffset(14, 74), UDim2.new(1, -28, 0, 40), 16)
		name.Font = Enum.Font.BuilderSansBold
		textLabel(card, rarity.Name, UDim2.fromOffset(86, 14), UDim2.new(1, -100, 0, 24), 13, rarity.Color).Font = Enum.Font.BuilderSansBold
		textLabel(card, cosmetic and Cosmetics.SlotLabels[cosmetic.Slot] .. " cosmetic" or "Collectible", UDim2.fromOffset(86, 38), UDim2.new(1, -100, 0, 24), 12, C.Muted)
		textLabel(card, Catalog.OddsText(item) .. (stack.Count > 1 and "  /  x" .. stack.Count or ""), UDim2.fromOffset(14, 114), UDim2.new(1, -28, 0, 24), 13, C.Muted)
		if cosmetic then textLabel(card, "Wear it in Customize", UDim2.fromOffset(14, 138), UDim2.new(1, -28, 0, 24), 12, C.Muted) end
	end
end

-- The server sent the latest inventory: remember it and redraw.
function InventoryController:ApplyState(state)
	if typeof(state) ~= "table" or typeof(state.Items) ~= "table" then return end
	if state.CaptureHold ~= nil then
		local hold = state.CaptureHold
		if hold and self._inputController:_isActionPressed("Interact") and self._inRound and not self._isOpen then
			self._holdItem = hold.Item
			self._holdStartedAt = hold.StartedAt
		else
			self._holdItem = nil
		end
	end
	local inRound = state.InRound == true or state.InShootingRange == true
	self._inShootingRange = state.InShootingRange == true
	if self._inRound ~= inRound then
		self:SetOpen(false)
		self._inputController:_resetStance()
	end
	self._inRound = inRound
	self._items = state.Items
	self._securedItems = state.SecuredCosmetics or {}
	self._rebirths = state.Rebirths or 0
	self._saveStatus = state.StorageStatus
	self._ammo = typeof(state.Ammo) == "table" and state.Ammo or self._ammo
	self._equippedSlot = state.EquippedSlot
	self._inputController:SetEquippedItemId(self:GetEquippedItem() and self:GetEquippedItem().Id)
	self._extractionItem = state.ExtractionItem
	self._hotbar.Visible = inRound
	self:_rebuildHotbar()
	self._extractionLabel.Text = self._extractionItem
		and (self._extractionItem.DisplayName .. "\nExtract to keep!")
		or "Find the golden cache"
	if not inRound then self:_rebuildStorage(state.SecuredCosmetics or {}, state.StorageStatus) end
	self._extractionPanel.Visible = self._isOpen and self._inRound and not self._inShootingRange and self._extractionItem ~= nil
	self:_updateHotbarScale()
	self._stateChangedEvent:Fire(state)
end

-- The item in the player's hands.
function InventoryController:GetEquippedItem()
	return self._equippedSlot and (self._items[self._equippedSlot] or ItemConfig.Unarmed) or nil
end

-- True if the inventory is open.
function InventoryController:IsOpen()
	return self._isOpen
end

-- Opens the lobby gear screen on its Notebook tab.
function InventoryController:OpenNotebook()
	self:OpenGear()
	self:SetGearTab("Notebook")
end

-- Opens the lobby gear screen.
function InventoryController:OpenGear()
	if self._inRound then return end
	self._gearMode, self._notebookMode = true, false
	self:SetOpen(true)
	self:SetGearTab("Collection")
end

-- Switches the gear screen between Collection and Notebook.
function InventoryController:SetGearTab(name)
	if not self._gearMode or self._inRound or (name ~= "Collection" and name ~= "Notebook") then return end
	self._notebookMode = name == "Notebook"
	self._search.PlaceholderText = self._notebookMode and "Search discoveries" or "Search your collection"
	for tab, button in self._gearTabButtons do
		button.BackgroundColor3 = tab == name and C.Blue or Theme.Catalog.Preview
        button.TextColor3 = tab == name and C.Text or Theme.Catalog.Text
	end
	self._storagePanel.CanvasPosition = Vector2.zero
	self:_rebuildStorage(self._securedItems or {}, self._saveStatus)
end

-- Opens or closes the bag during a raid.
function InventoryController:ToggleFieldInventory()
	if self._inRound then self:SetOpen(not self._isOpen) end
end

-- Sends an inventory request to the server and applies the answer.
function InventoryController:_request(actionName, firstValue, secondValue)
	if not self._inventoryRequest then
		return
	end

	local success, state = pcall(function()
		return self._inventoryRequest:InvokeServer(actionName, firstValue, secondValue)
	end)
	if not success then
		if actionName == "BeginHold" then self._holdItem = nil end
		warn("Inventory request failed: " .. tostring(state))
		return
	end

	self:ApplyState(state)
end

-- The key names shown on a hotbar slot.
function InventoryController:_formatSlotKeys(slot)
	local actionName = "ItemSlot" .. slot
	local primary = self._inputController:GetKeybind(actionName, 1)
	local secondary = self._inputController:GetKeybind(actionName, 2)
	local digits = { One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9" }
	local text = primary ~= Enum.KeyCode.Unknown and (digits[primary.Name] or primary.Name) or "-"
	if secondary ~= Enum.KeyCode.Unknown then
		text ..= " / " .. (digits[secondary.Name] or secondary.Name)
	end
	return text
end

-- The colour of a slot, from the rarity of the item in it.
function InventoryController:_getSlotColor(slot)
    local item = self._items[slot]
    local rarity = item and ItemConfig.Items[item.Id].Rarity or "Common"
    local color = ItemConfig.EquipmentRarities[rarity].Color
    return slot == self._equippedSlot and color:Lerp(Color3.new(1, 1, 1), 0.12) or color
end

-- Which slot is under a screen point, for dragging items.
function InventoryController:_getDropTarget(point)
	for _, guiObject in self._playerGui:GetGuiObjectsAtPosition(math.round(point.X), math.round(point.Y)) do
		for targetSlot, button in self._slotButtons do
			if targetSlot ~= self._draggedSlot
				and (guiObject == button or guiObject:IsDescendantOf(button)) then
				return targetSlot
			end
		end
	end

	-- A second check by position is kept, for devices where the first check is a frame behind.
	for targetSlot, button in self._slotButtons do
		if targetSlot ~= self._draggedSlot and pointInside(button, point) then
			return targetSlot
		end
	end
	return nil
end

-- Moves the dragged item's picture with the mouse.
function InventoryController:_updateDrag(point)
	if not self._draggedSlot or not self._dragPreview then
		return
	end

	if not self._dragMoved and (point - self._dragStart).Magnitude < 6 then return end
    self._dragMoved = true
    self._dragPreview.Visible = true
    local position = point - self._dragOffset
    self._dragPreview.Position = UDim2.fromOffset(position.X, position.Y)
	local dropTarget = self:_getDropTarget(point)
	for slot, button in self._slotButtons do
		if slot == self._draggedSlot then
			button.BackgroundColor3 = C.Background
		elseif slot == dropTarget then
			button.BackgroundColor3 = Color3.fromRGB(85, 145, 225)
		else
			button.BackgroundColor3 = self:_getSlotColor(slot)
		end
	end
end

-- Starts dragging an item out of a slot.
function InventoryController:_beginDrag(slot, button)
	if not self._isOpen or not self._items[slot] then
		return
	end

	if self._dragPreview then
		self._dragPreview:Destroy()
	end
	self._draggedSlot = slot
	self:_updateHoveredStats()
    self._dragStart = UserInputService:GetMouseLocation()
    self._dragOffset = self._dragStart - button.AbsolutePosition
    self._dragMoved = false

	local preview = button:Clone()
	preview.Name = "DragPreview"
	preview.Active = false
	preview.AnchorPoint = Vector2.zero
    preview.Visible = false
    preview.ClipsDescendants = true
	preview.BackgroundTransparency = 0.1
	preview.LayoutOrder = 0
	preview.Rotation = 0
    preview.Size = button.Size
    local scale = Instance.new("UIScale")
    scale.Scale = button.AbsoluteSize.X / math.max(1, button.Size.X.Offset)
    scale.Parent = preview
	preview.ZIndex = 20
	for _, descendant in preview:GetDescendants() do
		if descendant:IsA("GuiObject") then
			descendant.ZIndex = 21
		end
	end
	preview.Parent = self._screenGui
	self._dragPreview = preview
	self:_updateDrag(UserInputService:GetMouseLocation())
end

-- Drops the dragged item: onto another slot to swap, or outside the bag to drop it on the ground.
function InventoryController:_finishDrag(point)
	if not self._draggedSlot then
		return
	end

	local draggedSlot = self._draggedSlot
	local targetSlot = point and self._dragMoved and self:_getDropTarget(point) or nil
    local moved = self._dragMoved
    self._suppressClickUntil = os.clock() + 0.2
	self._draggedSlot = nil
	self._hoveredSlot = nil
	if self._dragPreview then
		self._dragPreview:Destroy()
		self._dragPreview = nil
	end
	self:_updateHoveredStats()

	if targetSlot then
		self:_request("Swap", draggedSlot, targetSlot)
	elseif point and not moved then
		self:_request("Equip", draggedSlot)
	else
		self:_rebuildHotbar()
	end
end

-- Updates the hotbar's text and highlights.
function InventoryController:_refreshHotbar()
	local count = itemCount(self._items)
	if self._inRound then
		self._subtitle.Text = string.format("%d of %d / Drag to move", count, ItemConfig.MaxInventorySlots)
	end
	for slot, visual in self._slotVisuals or {} do
		local item = self._items[slot]
        local equipped = self._equippedSlot == slot
        visual.Button.BackgroundColor3 = self:_getSlotColor(slot)
        visual.Button.BackgroundTransparency = equipped and 0 or (self._isOpen and 0.25 or 0.08)
        if visual.Name then visual.Name.Visible = self._hoveredSlot == slot; visual.Name.TextColor3 = C.Text end
		if not item then
			visual.Ammo.Text, visual.Magazine.Visible, visual.Accent.Visible = "", false, false
			visual.Stroke.Color, visual.Stroke.Thickness = equipped and Theme.Inventory.SelectedBorder or Theme.Inventory.Border, equipped and 2 or 1
			continue
		end
		local weapon = Attachments.Apply(item.Id, item.Attachment)
		visual.Stroke.Color = equipped and Theme.Inventory.SelectedBorder or Theme.Inventory.Border
		visual.Stroke.Thickness = equipped and 2 or 1
		visual.Accent.BackgroundTransparency = equipped and 0.15 or 0.5
		visual.Ammo.Text = ""
		visual.Ammo.TextColor3 = weapon and (item.LoadedAmmo or 0) == 0 and Color3.fromRGB(255, 124, 111) or (equipped and Color3.fromRGB(52, 66, 86) or C.Text)
		visual.Magazine.Visible = false
		visual.Fill.Size = UDim2.fromScale(weapon and math.clamp((item.LoadedAmmo or 0) / weapon.MagazineSize, 0, 1) or 0, 1)
	end
	self:_updateHoveredStats()
end

-- Shows the stats of the item under the mouse.
function InventoryController:_updateHoveredStats()
	local slot = self._hoveredSlot
	local item = self._isOpen and self._inRound and not self._draggedSlot and slot and self._items[slot]
	self._equipmentPanel.Visible = item ~= nil and item ~= false
	self._equipmentName.Text = item and ItemConfig.Items[item.Id].DisplayName or ""
	self._equipmentInfo.Text = item and ItemStats.Describe(item.Id) or ""
end

-- Rebuilds the hotbar when its contents have changed.
function InventoryController:_rebuildHotbar()
	local signature = { self._isOpen and "open" or "closed" }
	for slot = 1, ItemConfig.MaxInventorySlots do
		local item = self._items[slot]
		table.insert(signature, (item and item.Id or "empty") .. ":" .. self:_formatSlotKeys(slot))
	end
	local key = table.concat(signature, "|")
	if key == self._hotbarSignature then self:_refreshHotbar(); return end
	self._hotbarSignature = key
	self._hoveredSlot = nil
	self._draggedSlot = nil
	if self._dragPreview then self._dragPreview:Destroy(); self._dragPreview = nil end
	for _, button in self._slotButtons do button:Destroy() end
	table.clear(self._slotButtons)
	self._slotVisuals = {}
	local count = ItemConfig.MaxInventorySlots
	local cardWidth = self._isOpen and math.min(140, math.floor((764 - math.max(0, count - 1) * 8) / math.max(1, count))) or HOTBAR_WIDTH
	local cardHeight = self._isOpen and 192 or HOTBAR_HEIGHT
	self._layout.Padding = UDim.new(0, self._isOpen and 8 or HOTBAR_GAP)
	self._hotbar.Size = UDim2.fromOffset(self._isOpen and 764 or math.max(1, count * HOTBAR_WIDTH + math.max(0, count - 1) * HOTBAR_GAP), cardHeight)
	self:_updateHotbarScale()
	for slot = 1, ItemConfig.MaxInventorySlots do
		local item = self._items[slot]
		local definition = item and ItemConfig.Items[item.Id]
		local weapon = item and Attachments.Apply(item.Id, item.Attachment)
		local button = Instance.new("TextButton")
		button.AutoButtonColor = false
        button.ClipsDescendants = true
		button.BackgroundColor3 = self:_getSlotColor(slot)
		button.BorderSizePixel = 0
		button.Size = UDim2.fromOffset(cardWidth, cardHeight)
		button.LayoutOrder = slot
		button.Text = ""
		button.ZIndex = 3
		button.Parent = self._hotbar
		roundCorners(button, 10)
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = button
		local accent = Instance.new("Frame")
		accent.BackgroundColor3 = ItemConfig.EquipmentRarities[definition and definition.Rarity or "Common"].Accent
		accent.BorderSizePixel = 0
		accent.Position = UDim2.new(0, 8, 1, -4)
		accent.Size = UDim2.new(1, -16, 0, 2)
		accent.ZIndex = 4
		accent.Parent = button
		local badge = textLabel(button, self:_formatSlotKeys(slot), UDim2.fromOffset(6, 6),
			UDim2.fromOffset(self._isOpen and 30 or 17, self._isOpen and 20 or 16), 11)
		badge.BackgroundColor3 = C.Background
		badge.BackgroundTransparency = 0.15
		badge.TextXAlignment = Enum.TextXAlignment.Center
		badge.TextScaled = true
		badge.TextWrapped = false
		roundCorners(badge, 5)
		local name
		if self._isOpen then
			name = textLabel(button, definition and definition.DisplayName or "", UDim2.fromOffset(7, 120), UDim2.new(1, -14, 0, 36), 16)
			name.Visible = false
			name.Font = Enum.Font.BuilderSansBold
			name.TextXAlignment = Enum.TextXAlignment.Center
			if item then itemPreview(button, item.Id) end
			if not item then Theme.Icon(button, "Add", 54, UDim2.fromOffset((cardWidth - 54) / 2, 54), C.Muted) end
		else
			if item then itemPreview(button, item.Id, true) end
		end
		local ammo = textLabel(button, "", UDim2.fromOffset(6, self._isOpen and 159 or 53),
			UDim2.new(1, -12, 0, self._isOpen and 20 or 12), self._isOpen and 15 or 10)
		ammo.TextXAlignment = Enum.TextXAlignment.Center
		local magazine = Instance.new("Frame")
		magazine.BackgroundColor3 = C.Background
		magazine.BorderSizePixel = 0
		magazine.Position = UDim2.new(0, 8, 1, self._isOpen and -9 or -6)
		magazine.Size = UDim2.new(1, -16, 0, 2)
		magazine.ZIndex = 4
		magazine.Parent = button
		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = C.Blue
		fill.BorderSizePixel = 0
		fill.ZIndex = 5
		fill.Size = UDim2.fromScale(0, 1)
		fill.Parent = magazine
		button.Activated:Connect(function() if not self._draggedSlot and os.clock() >= (self._suppressClickUntil or 0) then self:_request("Equip", slot) end end)
		button.MouseButton1Down:Connect(function() self:_beginDrag(slot, button) end)
		button.MouseEnter:Connect(function()
			self._hoveredSlot = slot
			if name then name.Visible = true end
			self:_updateHoveredStats()
			if not self._draggedSlot then
				TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = self:_getSlotColor(slot):Lerp(Color3.new(1, 1, 1), 0.08) }):Play()
			end
		end)
		button.MouseLeave:Connect(function()
			if name then name.Visible = false end
			if self._hoveredSlot == slot then self._hoveredSlot = nil end
			self:_updateHoveredStats()
			if not self._draggedSlot then TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = self:_getSlotColor(slot) }):Play() end
		end)
		self._slotButtons[slot] = button
		self._slotVisuals[slot] = { Button = button, Name = name, Stroke = stroke, Accent = accent, Ammo = ammo, Magazine = magazine, Fill = fill }
		if self._isOpen and self._inRound then
			for _, label in button:GetDescendants() do
				if label:IsA("TextLabel") then
					label.TextStrokeColor3 = Color3.fromRGB(6, 10, 12)
					label.TextStrokeTransparency = 1
				end
			end
		end
	end
	self:_refreshHotbar()
end

-- Finds the loot the player is looking at.
function InventoryController:_findGroundItemFromCrosshair()
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	local character = Players.LocalPlayer.Character
	raycastParams.FilterDescendantsInstances = character and { character } or {}

	local result = Workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * ItemConfig.PickupDistance, raycastParams)
	local instance = result and result.Instance
	-- An opened chest is just scenery. Looking at it must still reach the loot lying on top.
	if instance and instance:IsA("BasePart") and (typeof(instance:GetAttribute("ItemId")) == "string"
		or (instance:GetAttribute("LootChest") and not instance:GetAttribute("Opened"))) then
		return instance
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local closest, score = nil, -math.huge
	for _, folderName in { "GroundItems", "LootChests", "ShootingRangeWeapons" } do
		local folder = Workspace:FindFirstChild(folderName)
		for _, candidate in folder and folder:GetChildren() or {} do
			if not candidate:IsA("BasePart") or candidate:GetAttribute("Opened") then continue end
			local offset = candidate.Position - camera.CFrame.Position
			local distance = offset.Magnitude
			if distance < 0.01 or distance > ItemConfig.PickupDistance then continue end
			local alignment = camera.CFrame.LookVector:Dot(offset.Unit)
			local priority = alignment - distance * 0.001
			local screen, onScreen = camera:WorldToViewportPoint(candidate.Position)
			local focus = Vector2.new(screen.X, screen.Y) - camera.ViewportSize / 2
			-- Loot close by only has to be in front of the player. Loot further away must be near the crosshair.
			local nearby = root ~= nil and alignment > 0.5
				and (candidate.Position - root.Position).Magnitude <= ItemConfig.PickupAssistDistance
			if not onScreen or (focus.Magnitude > ItemConfig.PickupFocusPixels and not nearby) or priority <= score then continue end
			local obstruction = Workspace:Raycast(camera.CFrame.Position, offset, raycastParams)
			if not obstruction or obstruction.Instance == candidate or obstruction.Instance:IsDescendantOf(candidate)
				or (obstruction.Position ~= nil and (obstruction.Position - candidate.Position).Magnitude <= ItemConfig.PickupOcclusionTolerance) then
				closest, score = candidate, priority
			end
		end
	end
	return closest
end

-- Shows the "pick up" or "capture" prompt for the loot being looked at.
function InventoryController:_updateInteractionPrompt()
	if self._focusedLoot and self._focusedLoot.Parent then
		local highlight = self._focusedLoot:FindFirstChild("LootHighlight")
		if highlight then highlight.OutlineTransparency = 1 end
	end
	self._focusedLoot = nil
	if self._isOpen or not self._inRound then
		self._aimedGroundItem = nil
		self._interactionPrompt.Visible = false
		return
	end

	self._aimedGroundItem = self:_findGroundItemFromCrosshair()
	if self._aimedGroundItem then
		local highlight = self._aimedGroundItem:FindFirstChild("LootHighlight")
		if highlight then highlight.OutlineTransparency = 0.12 end
		self._focusedLoot = self._aimedGroundItem
	end
	if self._holdItem then
		-- Stay on the chosen item while it spins or the crosshair drifts. The server keeps
		-- checking distance and line of sight, and it decides when the capture is done.
		if not self._holdItem.Parent then
			self._holdItem = nil
		elseif not self._inputController:_isActionPressed("Interact") then
			self:_request("CancelHold"); self._holdItem = nil
		else
			local elapsed = math.max(0, Workspace:GetServerTimeNow() - self._holdStartedAt)
			self._interactionPrompt.Text = elapsed >= (Players.LocalPlayer:GetAttribute("SoloSurvivor") and RoundConfig.SoloCaptureDuration or RoundConfig.GoldenHoldDuration) and "Securing cache..."
				or string.format("Capturing  %.1f / %.1f", elapsed, (Players.LocalPlayer:GetAttribute("SoloSurvivor") and RoundConfig.SoloCaptureDuration or RoundConfig.GoldenHoldDuration))
			self._interactionPrompt.Visible = true
			return
		end
	end
	if not self._aimedGroundItem then
		self._interactionPrompt.Visible = false
		return
	end

	if self._aimedGroundItem:GetAttribute("LootChest") then
		local key = self._inputController:GetKeybind("Interact", 1)
		if key == Enum.KeyCode.Unknown then key = self._inputController:GetKeybind("Interact", 2) end
		self._interactionPrompt.Text = self._aimedGroundItem:GetAttribute("Opened") and "Chest opened"
			or ((key ~= Enum.KeyCode.Unknown and key.Name or "Interact") .. "  Open "
				.. (self._aimedGroundItem:GetAttribute("HighTier") and "high-tier chest" or "supply chest"))
		self._interactionPrompt.Visible = true
		return
	end
	local itemId = self._aimedGroundItem:GetAttribute("ItemId")
	local definition = ItemConfig.Items[itemId]
	if not definition then
		self._interactionPrompt.Visible = false
		return
	end
	local interactKey = self._inputController:GetKeybind("Interact", 1)
	if interactKey == Enum.KeyCode.Unknown then
		interactKey = self._inputController:GetKeybind("Interact", 2)
	end
	local keyText = interactKey ~= Enum.KeyCode.Unknown and interactKey.Name or "Interact"
	if definition.Type == "Extraction" then
		self._interactionPrompt.Text = keyText .. "  Hold " .. (Players.LocalPlayer:GetAttribute("SoloSurvivor") and RoundConfig.SoloCaptureDuration or RoundConfig.GoldenHoldDuration) .. "s - " .. (self._aimedGroundItem:GetAttribute("DisplayText") or definition.DisplayName)
	else
		local held = self:GetEquippedItem()
		self._interactionPrompt.Text = keyText .. "  Pick up " .. definition.DisplayName
		if itemCount(self._items) >= ItemConfig.MaxInventorySlots and held then
			self._interactionPrompt.Text ..= "\nReplace " .. ItemConfig.Items[held.Id].DisplayName .. " in slot " .. self._equippedSlot
		end
	end
	self._interactionPrompt.Visible = true
end

-- Connects keys (inventory, slot numbers, interact, drop) to their actions.
function InventoryController:_connectInputs()
	self._inputController.ActionBegan:Connect(function(actionName)
		if actionName == "Inventory" then
			self:ToggleFieldInventory()
			return
		end

		if self._isOpen then
			return
		end

		if actionName == "Interact" then
			if self._aimedGroundItem then
				if self._aimedGroundItem:GetAttribute("LootChest") then
					self:_request("OpenChest", self._aimedGroundItem)
					return
				end
				local definition = ItemConfig.Items[self._aimedGroundItem:GetAttribute("ItemId")]
				if definition and definition.Type == "Extraction" then
					self._holdItem = self._aimedGroundItem
					self._holdStartedAt = Workspace:GetServerTimeNow()
					self:_request("BeginHold", self._holdItem)
				else self:_request("Pickup", self._aimedGroundItem) end
			end
			return
		end

		if actionName == "Drop" then
			self:_request("Drop")
			return
		end
		if actionName == "NextSlot" or actionName == "PreviousSlot" then
			if self._inRound then
				local direction = actionName == "NextSlot" and 1 or -1
				for offset = 1, ItemConfig.MaxInventorySlots do
					local slot = ((self._equippedSlot or 1) - 1 + offset * direction) % ItemConfig.MaxInventorySlots + 1
					if self._items[slot] then self:_request("Equip", slot); break end
				end
			end
			return
		end

		local slotText = actionName:match("^ItemSlot(%d)$")
		if slotText then
			local slot = tonumber(slotText)
			if slot then
				self:_request("Equip", slot)
			end
		end
	end)
	self._inputController.ActionEnded:Connect(function(actionName)
		if actionName == "Interact" and self._holdItem then self:_request("CancelHold"); self._holdItem = nil end
	end)

	self._inputController.KeybindChanged:Connect(function(actionName)
		if actionName == "Interact" or actionName:match("^ItemSlot%d$") then
			self:_rebuildHotbar()
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 or not self._draggedSlot then
			return
		end
		self:_finishDrag(Vector2.new(input.Position.X, input.Position.Y))
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement and self._draggedSlot then
			self:_updateDrag(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)

	RunService.RenderStepped:Connect(function()
		self:_updateInteractionPrompt()
	end)

	GuiService.MenuOpened:Connect(function()
		self:SetOpen(false)
		self._cameraController:SetEnabled(false)
	end)
	GuiService.MenuClosed:Connect(function()
		if not self._isOpen then
			self._cameraController:SetEnabled(true)
		end
	end)
end

-- Opens or closes the inventory.
function InventoryController:SetOpen(isOpen)
	if isOpen and not self._inRound and not self._gearMode then return end
	if self._isOpen == isOpen then return end
	self:_finishDrag(nil)
	self._isOpen = isOpen
	if isOpen then self._detailsOpen = false end
	if not isOpen then self._gearMode, self._notebookMode = false, false end
	if isOpen and self._holdItem then self:_request("CancelHold"); self._holdItem = nil end
	self._overlay.Visible = isOpen
	local field = self._inRound == true
    self._modal.BackgroundColor3 = field and Theme.Inventory.Panel or Theme.Catalog.Background
    self._title.TextColor3 = field and C.Text or Theme.Catalog.Text
    self._subtitle.TextColor3 = field and C.Muted or Theme.Catalog.Muted
    self._storageStatus.TextColor3 = Theme.Catalog.Muted
    self._search.PlaceholderText = self._notebookMode and "Search discoveries" or "Search your collection"
    self._title.Text = self._inShootingRange and "Range loadout" or field and "Inventory" or "Gear"
	self._subtitle.Text = field and "Drag to move / Click to equip"
		or "Your collection"
	self._equipmentPanel.Visible = false
	self._extractionPanel.Visible = field and not self._inShootingRange and self._extractionItem ~= nil
	self._storagePanel.Visible = not field
	self._storageStatus.Visible = not field
	self._gearTabs.Visible = not field
	self._hotbar.Parent = isOpen and self._modal or self._screenGui
	self._hotbar.Visible = field
	self._hotbar.AnchorPoint = isOpen and Vector2.zero or Vector2.new(0.5, 1)
	self._hotbar.Position = isOpen and UDim2.fromOffset(28, 122) or UDim2.new(0.5, 0, 1, -10)
	self._overlay.BackgroundTransparency = field and 0.55 or 0.25
	self._modal.BackgroundTransparency = field and 0.25 or 0
	self._equipmentPanel.BackgroundTransparency = field and 0.25 or 0
	self._extractionPanel.BackgroundTransparency = field and 0.25 or 0
	for _, label in self._modal:GetDescendants() do
		if label:IsA("TextLabel") then
			label.TextStrokeColor3 = Color3.fromRGB(6, 10, 12)
			label.TextStrokeTransparency = 1
		end
	end
	self:_updateHotbarScale()
	self:_rebuildHotbar()
	Menu.Set("Inventory", isOpen)
	if isOpen then self:_request("Get") end
end

return InventoryController
