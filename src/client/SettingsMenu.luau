-- The Settings menu: mouse sensitivity, field of view, sky, key bindings and other options.
local Theme = require(script.Parent.UITheme)
local C = Theme.Colors
local Menu = require(script.Parent.MenuState)
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage").Shared
local LightingPresets = require(Shared.LightingPresets)
local EnvironmentLighting = require(Shared.EnvironmentLighting)

local MENU_KEY = Enum.KeyCode.M
local TOGGLE_SETTINGS_ACTION = "CacheOut_ToggleSettings"
local MIN_SENSITIVITY = 0.1
local MAX_SENSITIVITY = 10
local MIN_FOV = 70
local MAX_FOV = 110

local SettingsMenu = {}
SettingsMenu.__index = SettingsMenu

local createTextButton = Theme.Button
local createLabel = Theme.Label

-- The name of a key as shown on a button.
local function formatKeybind(keyCode)
	if keyCode == Enum.KeyCode.Unknown then
		return "Unbound"
	end
	return keyCode.Name
end

-- Shows a number with up to two decimal places and no trailing zeros.
local function formatDecimal(value)
	local text = string.format("%.2f", value)
	text = text:gsub("0+$", "")
	text = text:gsub("%.$", "")
	return text
end

-- Creates the menu.
function SettingsMenu.new(inputController, cameraController, inventoryController)
	local self = setmetatable({}, SettingsMenu)
	self._inputController = inputController
	self._cameraController = cameraController
	self._inventoryController = inventoryController
	self._isOpen = false
	self._waitingForBind = nil
	self._keybindButtons = {}

	Menu.Opening.Event:Connect(function(name) if name ~= "Settings" then self:SetOpen(false) end end)
	self:_createInterface()
	self:_connectInputs()

	return self
end

-- Builds every page of the menu.
function SettingsMenu:_createInterface()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "SettingsGui"
	screenGui.IgnoreGuiInset = true
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 10
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local shortcutGui = Instance.new("ScreenGui")
	shortcutGui.Name, shortcutGui.DisplayOrder, shortcutGui.ResetOnSpawn = "SettingsShortcutGui", 11, false
	shortcutGui.ScreenInsets, shortcutGui.Parent = Enum.ScreenInsets.DeviceSafeInsets, playerGui
	local settingsButton = createTextButton(shortcutGui, "Settings  [M]", UDim2.fromOffset(154, 36), UDim2.new(1, -162, 0, 8))
	settingsButton.TextSize = 15
	settingsButton.TextXAlignment = Enum.TextXAlignment.Right
	local settingsPadding = Instance.new("UIPadding"); settingsPadding.PaddingRight, settingsPadding.Parent = UDim.new(0, 12), settingsButton
	Theme.Icon(settingsButton, "Settings", 22, UDim2.fromOffset(10, 7), C.Muted)
	settingsButton.Name = "SettingsGear"
	settingsButton.Activated:Connect(function()
		self:SetOpen(true)
	end)

	local overlay = Instance.new("Frame")
	overlay.Name = "Overlay"
	overlay.BackgroundColor3 = C.Background
	overlay.BackgroundTransparency = 0.25
	overlay.BorderSizePixel = 0
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.Visible = false
	overlay.Parent = screenGui
	self._overlay = overlay

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.BackgroundColor3 = C.Panel
	panel.BorderSizePixel = 0
	panel.BackgroundTransparency = 0
	Theme.Surface(panel)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(600, 620)
	panel.Parent = overlay

	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 10)
	panelCorner.Parent = panel

	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	-- Shrinks the menu to fit small screens.
	local function updatePanelScale()
		local viewportSize = overlay.AbsoluteSize
		if viewportSize.X <= 0 or viewportSize.Y <= 0 then
			return
		end
		panelScale.Scale = math.min((viewportSize.X - 24) / 600, (viewportSize.Y - 144) / 620, 1)
	end
	overlay:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePanelScale)
	updatePanelScale()

	Theme.Icon(panel, "Settings", 44, UDim2.fromOffset(18, 14), C.Gold)
	local title = createLabel(panel, "Settings", UDim2.fromOffset(380, 44), UDim2.fromOffset(76, 14))
	title.Font, title.TextSize = Enum.Font.BuilderSansBold, 28
	Theme.Close(panel, function() self:SetOpen(false) end)

	local content = Instance.new("ScrollingFrame")
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.CanvasSize = UDim2.fromOffset(0, 690)
	content.Position = UDim2.fromOffset(0, 124)
	content.ScrollBarImageColor3 = C.Cyan
	content.ScrollBarThickness = 6
	content.Size = UDim2.new(1, 0, 1, -142)
	content.Parent = panel

	local lightingY = 390
	local keybindY = lightingY + 34 + math.ceil(#LightingPresets.Order / 2) * 100 + 18
	local keybindTitle = createLabel(content, "Controls", UDim2.fromOffset(180, 28), UDim2.fromOffset(20, keybindY))
	keybindTitle.Font = Enum.Font.BuilderSansBold
	createLabel(content, "Primary", UDim2.fromOffset(115, 24), UDim2.fromOffset(170, keybindY)).TextColor3 = C.Muted
	createLabel(content, "Secondary", UDim2.fromOffset(115, 24), UDim2.fromOffset(365, keybindY)).TextColor3 = C.Muted

	local actionDefinitions = self._inputController:GetActionDefinitions()
	for index, definition in actionDefinitions do
		local y = keybindY + 34 + ((index - 1) * 46)
		createLabel(content, definition.label, UDim2.fromOffset(140, 34), UDim2.fromOffset(20, y))
		self._keybindButtons[definition.name] = {}

		for slot = 1, 2 do
			local x = slot == 1 and 170 or 365
			local button = createTextButton(
				content,
				formatKeybind(self._inputController:GetKeybind(definition.name, slot)),
				UDim2.fromOffset(115, 34),
				UDim2.fromOffset(x, y)
			)
			button.Activated:Connect(function()
				self:_beginRebind(definition.name, slot)
			end)
			self._keybindButtons[definition.name][slot] = button

			local unbindX = slot == 1 and 290 or 485
			local unbindButton = createTextButton(content, "Unbind", UDim2.fromOffset(60, 34), UDim2.fromOffset(unbindX, y))
			unbindButton.TextSize = 12
			unbindButton.Activated:Connect(function()
				self:_unbind(definition.name, slot)
			end)
		end
	end

	local keybindBottom = keybindY + 34 + (#actionDefinitions * 46)
	local clearHint = createLabel(content, "Backspace / Delete: clear key", UDim2.fromOffset(500, 24), UDim2.fromOffset(20, keybindBottom + 2))
	clearHint.TextColor3 = C.Muted
	clearHint.TextSize = 14

	local toggleSprintY = keybindBottom + 36
	content.CanvasSize = UDim2.fromOffset(0, toggleSprintY + 110)
	local cursorButton = createTextButton(content, "Free cursor: On", UDim2.fromOffset(360, 36), UDim2.fromOffset(20, toggleSprintY + 48))
	cursorButton.Activated:Connect(function()
		Menu.CursorEnabled = not Menu.CursorEnabled
		if not Menu.CursorEnabled then Menu.Set("Cursor", false) end
		cursorButton.Text = "Free cursor: " .. (Menu.CursorEnabled and "On" or "Off")
	end)
	local toggleSprintButton = createTextButton(content, "", UDim2.fromOffset(250, 36), UDim2.fromOffset(20, toggleSprintY))
	self._toggleSprintButton = toggleSprintButton
	self:_refreshToggleSprintButton()
	toggleSprintButton.Activated:Connect(function()
		self._inputController:SetToggleSprint(not self._inputController:GetToggleSprint())
		self:_refreshToggleSprintButton()
	end)
	createLabel(content, "Sky", UDim2.fromOffset(240, 28), UDim2.fromOffset(20, lightingY)).Font = Enum.Font.BuilderSansBold
	local presetButtons = {}
	-- Highlights the sky that is in use.
	local function refreshPresets()
		for id, button in presetButtons do
			local selected = (Lighting:GetAttribute("SkyPreset") or LightingPresets.Default) == id
			button.Text = LightingPresets.Presets[id].Name
			button.BackgroundColor3 = selected and C.Green or C.Card
			button:FindFirstChild("IconCheck").Visible = selected
		end
	end
	for index, id in LightingPresets.Order do
		local button = createTextButton(content, "", UDim2.fromOffset(266, 90),
			UDim2.fromOffset(20 + ((index - 1) % 2) * 280, lightingY + 34 + math.floor((index - 1) / 2) * 100))
		Theme.Icon(button, id == "Night" and "Clock" or id == "Nebula" and "Speed" or "Sky", 46, UDim2.fromOffset(14, 22), C.Gold)
		Theme.Icon(button, "Check", 22, UDim2.fromOffset(234, 6), C.Text)
		local padding = Instance.new("UIPadding"); padding.PaddingLeft, padding.PaddingRight, padding.Parent = UDim.new(0, 64), UDim.new(0, 14), button
		presetButtons[id] = button
		button.Activated:Connect(function() EnvironmentLighting.Apply(id); refreshPresets() end)
	end
	refreshPresets()

	local cameraY = 4
	local cameraTitle = createLabel(content, "Camera", UDim2.fromOffset(180, 28), UDim2.fromOffset(20, cameraY))
	cameraTitle.Font = Enum.Font.BuilderSansBold

	self:_createSlider(
		content,
		"Sensitivity",
		cameraY + 38,
		MIN_SENSITIVITY,
		MAX_SENSITIVITY,
		self._cameraController:GetSensitivity(),
		-- Called when the sensitivity slider moves.
		function(value)
			self._cameraController:SetSensitivity(value)
		end,
		formatDecimal,
		0.1
	)

	self:_createSlider(
		content,
		"Field of view",
		cameraY + 114,
		MIN_FOV,
		MAX_FOV,
		self._cameraController:GetFieldOfView(),
		-- Called when the field-of-view slider moves.
		function(value)
			self._cameraController:SetFieldOfView(value)
		end,
		formatDecimal,
		1
	)

	local advancedButton = createTextButton(content, "", UDim2.fromOffset(260, 34), UDim2.fromOffset(20, cameraY + 188))
	local advancedContainer = Instance.new("Frame")
	advancedContainer.BackgroundTransparency = 1; advancedContainer.Position = UDim2.fromOffset(0, cameraY + 228); advancedContainer.Size = UDim2.new(1, 0, 0, 150); advancedContainer.Parent = content
	-- Shows or hides the separate left-right and up-down sensitivity sliders.
	local function refreshAdvanced()
		local enabled = self._cameraController:GetAdvancedSensitivity()
		advancedButton.Text = "X / Y controls: " .. (enabled and "On" or "Off")
		advancedContainer.Visible = enabled
	end
	advancedButton.Activated:Connect(function()
		self._cameraController:SetAdvancedSensitivity(not self._cameraController:GetAdvancedSensitivity()); refreshAdvanced()
	end)
	self:_createSlider(advancedContainer, "X Sensitivity", 0, MIN_SENSITIVITY, MAX_SENSITIVITY, self._cameraController:GetSensitivityX(), function(value) self._cameraController:SetSensitivityX(value) end, formatDecimal, 0.1)
	self:_createSlider(advancedContainer, "Y Sensitivity", 76, MIN_SENSITIVITY, MAX_SENSITIVITY, self._cameraController:GetSensitivityY(), function(value) self._cameraController:SetSensitivityY(value) end, formatDecimal, 0.1)
	refreshAdvanced()
	local handButton = createTextButton(content, "", UDim2.fromOffset(250, 34), UDim2.fromOffset(306, cameraY + 188))
	-- Updates the button that shows which hand holds the weapon.
	local function refreshHand() handButton.Text = "Hand: " .. (self._cameraController:GetLeftHanded() and "LEFT" or "RIGHT") end
	handButton.Activated:Connect(function()
		self._cameraController:SetLeftHanded(not self._cameraController:GetLeftHanded())
		refreshHand()
	end)
	refreshHand()

	-- The menu is split into pages so camera, sky and key settings are each easy to find.
	local pages, tabs = {Camera = content}, {}
	content.Name = "CameraPage"
	for _, name in {"Sky", "Controls"} do
		local page = Instance.new("ScrollingFrame")
		page.Name, page.BackgroundTransparency, page.BorderSizePixel = name .. "Page", 1, 0
		page.Position, page.Size, page.ScrollBarThickness = content.Position, content.Size, 5
		page.ScrollBarImageColor3, page.Parent = C.Border, panel
		pages[name] = page
	end
	for _, child in content:GetChildren() do
		if not child:IsA("GuiObject") then continue end
		local y = child.Position.Y.Offset
		local name = y >= keybindY and "Controls" or y >= lightingY and "Sky" or "Camera"
		if name ~= "Camera" then
			child.Position = UDim2.new(child.Position.X.Scale, child.Position.X.Offset, 0, y - (name == "Sky" and lightingY or keybindY))
			child.Parent = pages[name]
		end
	end
	content.CanvasSize = UDim2.fromOffset(0, 444)
	createLabel(content, "Lobby: hold right mouse to look\nIn-game: T changes view", UDim2.fromOffset(548, 54), UDim2.fromOffset(20, 384), 14, C.Muted)
	pages.Sky.CanvasSize = UDim2.fromOffset(0, 496)
	pages.Controls.CanvasSize = UDim2.fromOffset(0, toggleSprintY + 166 - keybindY)
	local tips = createTextButton(pages.Controls, "", UDim2.fromOffset(360, 36), UDim2.fromOffset(20, toggleSprintY + 96 - keybindY))
	-- Updates the button that turns on-screen tips on or off.
	local function refreshTips()
		tips.Text = "Tips / guides: " .. (Players.LocalPlayer:GetAttribute("TipsEnabled") ~= false and "On" or "Off")
	end
	tips.Activated:Connect(function()
		Players.LocalPlayer:SetAttribute("TipsEnabled", Players.LocalPlayer:GetAttribute("TipsEnabled") == false)
		refreshTips()
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("TipsEnabled"):Connect(refreshTips)
	refreshTips()
	local sync = createTextButton(pages.Sky, "", UDim2.fromOffset(548, 64), UDim2.fromOffset(20, 352), function()
		EnvironmentLighting.SetRealTime(not Lighting:GetAttribute("SyncRealTime"))
	end)
	Theme.Icon(sync, "Clock", 38, UDim2.fromOffset(16, 13), C.Gold)
	-- Updates the button that makes the sky follow the real time of day.
	local function refreshTime()
		local enabled = Lighting:GetAttribute("SyncRealTime") == true
		sync.Text, sync.BackgroundColor3 = "Real-time sky: " .. (enabled and "On" or "Off"), enabled and C.Blue or C.Card
		refreshPresets()
	end
	Lighting:GetAttributeChangedSignal("SyncRealTime"):Connect(refreshTime)
	Lighting:GetAttributeChangedSignal("SkyPreset"):Connect(refreshTime)
	refreshTime()
	createLabel(pages.Sky, "Matches your clock. Only your sky changes.", UDim2.fromOffset(548, 54), UDim2.fromOffset(20, 430), 14, C.Muted)
	-- Switches to one of the menu's pages.
	local function selectPage(name)
		for key, page in pages do page.Visible = key == name; tabs[key].BackgroundColor3 = key == name and C.Blue or C.Card end
	end
	for index, name in {"Camera", "Sky", "Controls"} do
		tabs[name] = createTextButton(panel, name, UDim2.fromOffset(180, 44), UDim2.fromOffset(20 + (index - 1) * 190, 74), function() selectPage(name) end)
		Theme.Icon(tabs[name], name, 30, UDim2.fromOffset(10, 7), C.Gold)
		local padding = Instance.new("UIPadding"); padding.PaddingLeft, padding.Parent = UDim.new(0, 32), tabs[name]
	end
	selectPage("Camera")
end

-- Removes the key from an action.
function SettingsMenu:_unbind(actionName, slot)
	self._inputController:SetKeybind(actionName, slot, Enum.KeyCode.Unknown)
	if self._waitingForBind and self._waitingForBind.actionName == actionName and self._waitingForBind.slot == slot then
		self._waitingForBind = nil
	end
	self:_refreshKeybindButton(actionName, slot)
end

-- Updates the button that chooses between hold-to-sprint and press-to-sprint.
function SettingsMenu:_refreshToggleSprintButton()
	self._toggleSprintButton.Text = "Toggle sprint: " .. (self._inputController:GetToggleSprint() and "On" or "Off")
	self._toggleSprintButton.BackgroundColor3 = self._inputController:GetToggleSprint() and C.Blue or C.Card
end

-- Starts waiting for the player to press the new key for an action.
function SettingsMenu:_beginRebind(actionName, slot)
	if self._waitingForBind then
		self:_refreshKeybindButton(self._waitingForBind.actionName, self._waitingForBind.slot)
	end

	self._waitingForBind = { actionName = actionName, slot = slot }
	self._keybindButtons[actionName][slot].Text = "Press a key..."
end

-- Updates the text on a key binding button.
function SettingsMenu:_refreshKeybindButton(actionName, slot)
	local keyCode = self._inputController:GetKeybind(actionName, slot)
	self._keybindButtons[actionName][slot].Text = formatKeybind(keyCode)
end

-- Shows a short message when a key cannot be used.
function SettingsMenu:_showBindError(message)
	local waiting = self._waitingForBind
	if waiting then
		self._keybindButtons[waiting.actionName][waiting.slot].Text = message
	end
end

-- The player pressed a key while binding: use it if it is allowed and not taken.
function SettingsMenu:_handleRebind(keyCode)
	local waiting = self._waitingForBind
	if not waiting then
		return
	end

	if keyCode == Enum.KeyCode.Backspace or keyCode == Enum.KeyCode.Delete then
		self:_unbind(waiting.actionName, waiting.slot)
		return
	end

	if keyCode == MENU_KEY or keyCode == Enum.KeyCode.Escape or keyCode == Enum.KeyCode.RightShift then
		self:_showBindError("Reserved")
		return
	end

	if not self._inputController:IsAllowedKey(keyCode) then
		self:_showBindError("Not allowed")
		return
	end

	if self._inputController:IsKeyInUse(keyCode, waiting.actionName, waiting.slot) then
		self:_showBindError("Already in use")
		return
	end

	self._inputController:SetKeybind(waiting.actionName, waiting.slot, keyCode)
	self._waitingForBind = nil
	self:_refreshKeybindButton(waiting.actionName, waiting.slot)
end

-- Builds a slider with a number box beside it.
function SettingsMenu:_createSlider(parent, labelText, y, minimum, maximum, initialValue, onChanged, formatValue, step)
	createLabel(parent, labelText, UDim2.fromOffset(240, 26), UDim2.fromOffset(20, y))
	local valueBox = Instance.new("TextBox")
	valueBox.BackgroundColor3 = C.Card
	valueBox.BorderSizePixel = 0
	valueBox.BackgroundTransparency = 0
	Theme.Surface(valueBox, C.Background)
	valueBox.ClearTextOnFocus = false
	valueBox.Font = Enum.Font.BuilderSansMedium
	valueBox.PlaceholderText = formatValue(initialValue)
	valueBox.Position = UDim2.new(1, -130, 0, y)
	valueBox.Size = UDim2.fromOffset(90, 28)
	valueBox.Text = formatValue(initialValue)
	valueBox.TextColor3 = Color3.fromRGB(240, 240, 240)
	valueBox.TextSize = 15
	valueBox.Parent = parent
	local valueCorner = Instance.new("UICorner")
	valueCorner.CornerRadius = UDim.new(0, 5)
	valueCorner.Parent = valueBox

	local track = Instance.new("Frame")
	track.BackgroundColor3 = C.Background
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(20, y + 34)
	track.Size = UDim2.new(1, -60, 0, 8)
	track.Parent = parent

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = C.Cyan
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale((initialValue - minimum) / (maximum - minimum), 1)
	fill.Parent = track

	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = C.Gold
	knob.BorderSizePixel = 0
	knob.Position = UDim2.fromScale(fill.Size.X.Scale, 0.5)
	knob.Size = UDim2.fromOffset(16, 16)
	knob.Parent = track
	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(1, 0)
	knobCorner.Parent = knob

	local hitArea = Instance.new("TextButton")
	hitArea.AutoButtonColor = false
	hitArea.BackgroundTransparency = 1
	hitArea.Position = UDim2.new(0, 0, 0.5, -14)
	hitArea.Size = UDim2.new(1, 0, 0, 28)
	hitArea.Text = ""
	hitArea.ZIndex = knob.ZIndex + 1
	hitArea.Parent = track

	local currentValue = math.clamp(initialValue, minimum, maximum)
	-- Sets the slider to a value, keeping it within its limits.
	local function applyValue(value, snapToStep)
		local clampedValue = math.clamp(value, minimum, maximum)
		if snapToStep then
			clampedValue = minimum + math.round((clampedValue - minimum) / step) * step
		end
		currentValue = math.clamp(clampedValue, minimum, maximum)
		local percent = (currentValue - minimum) / (maximum - minimum)
		fill.Size = UDim2.fromScale(percent, 1)
		knob.Position = UDim2.fromScale(percent, 0.5)
		valueBox.Text = formatValue(currentValue)
		onChanged(currentValue)
	end

	-- Moves the slider to where the mouse is.
	local function updateFromPointer()
		local percent = math.clamp((UserInputService:GetMouseLocation().X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		applyValue(minimum + ((maximum - minimum) * percent), true)
	end

	valueBox.FocusLost:Connect(function()
		local typedValue = tonumber(valueBox.Text)
		if typedValue then
			applyValue(typedValue, false)
		else
			valueBox.Text = formatValue(currentValue)
		end
	end)

	local dragging = false
	hitArea.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			updateFromPointer()
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			updateFromPointer()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end)
end

-- Connects the keys that open the menu and free the mouse cursor.
function SettingsMenu:_connectInputs()
    ContextActionService:BindActionAtPriority("CacheOut_Cursor", function(_, state)
        if state == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() and not self._waitingForBind then Menu.ToggleCursor() end
        return Enum.ContextActionResult.Sink
    end, false, Enum.ContextActionPriority.High.Value + 3, Enum.KeyCode.RightShift)
	ContextActionService:BindActionAtPriority(
		TOGGLE_SETTINGS_ACTION,
		-- The settings key was pressed: open or close the menu.
		function(_, inputState)
			if inputState == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() then
				self:SetOpen(not self._isOpen)
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value + 2,
		MENU_KEY
	)

	UserInputService.InputBegan:Connect(function(input)
		if self._waitingForBind then
			local binding = input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode or input.UserInputType
			self:_handleRebind(binding)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if self._waitingForBind and input.UserInputType == Enum.UserInputType.MouseWheel then
			self:_handleRebind(self._inputController:GetWheelBinding(input.Position.Z))
		end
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

-- Opens or closes the menu.
function SettingsMenu:SetOpen(isOpen)
	if self._isOpen == isOpen then
		return
	end

	if isOpen and self._inventoryController then
		self._inventoryController:SetOpen(false)
	end

	self._isOpen = isOpen
	self._overlay.Visible = isOpen
	Menu.Set("Settings", isOpen)

	if not isOpen and self._waitingForBind then
		self:_refreshKeybindButton(self._waitingForBind.actionName, self._waitingForBind.slot)
		self._waitingForBind = nil
	end
end

return SettingsMenu
