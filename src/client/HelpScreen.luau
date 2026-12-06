-- The How To Play screen: the goal of a raid in five steps, a few things worth knowing, and
-- the controls with whatever keys the player has them set to. It opens from the title screen,
-- from the lobby, and with the help key at any time.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local RoundConfig = require(Shared.RoundConfig)
local BuffConfig = require(Shared.BuffConfig)
local Theme = require(script.Parent.UITheme)
local Menu = require(script.Parent.MenuState)
local C = Theme.Colors
local HelpScreen = {}
HelpScreen.__index = HelpScreen

-- Friendlier names for keys whose built-in names are hard to read.
local KEY_NAMES = {
	LeftControl = "Left Ctrl", RightControl = "Right Ctrl", LeftShift = "Left Shift", RightShift = "Right Shift",
	LeftAlt = "Left Alt", RightAlt = "Right Alt", MouseButton1 = "Left mouse", MouseButton2 = "Right mouse",
	WheelUp = "Wheel up", WheelDown = "Wheel down", Unknown = "Not set",
	Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
}

-- Each line of the controls list: what it does, which actions it covers, and how to join their keys.
local CONTROL_ROWS = {
	{ "Move", { "Forward", "Left", "Backward", "Right" }, " " },
	{ "Jump", { "Jump" } },
	{ "Sprint", { "Sprint" } },
	{ "Slide when moving fast, or crouch", { "Slide" } },
	{ "Fire", { "Fire" } },
	{ "Aim down sights", { "Aim" } },
	{ "Reload", { "Reload" } },
	{ "Open chest, pick up, capture", { "Interact" } },
	{ "Open your bag", { "Inventory" } },
	{ "Drop the item you are holding", { "Drop" } },
	{ "Switch item", { "ItemSlot1", "ItemSlot5" }, " to " },
	{ "First or third person view", { "Perspective" } },
	{ "Look over the held item", { "Inspect" } },
	{ "This screen", { "Help" } },
}

-- The name to show for one key.
function HelpScreen.KeyName(key)
	if key == nil then return KEY_NAMES.Unknown end
	return KEY_NAMES[key.Name] or tostring(key.Name)
end

-- The controls list as plain rows of { what it does, keys }, using the player's current keys.
function HelpScreen.Controls(input)
	local rows = {}
	for _, row in CONTROL_ROWS do
		local keys = {}
		for _, action in row[2] do table.insert(keys, HelpScreen.KeyName(input:GetKeybind(action, 1))) end
		table.insert(rows, { row[1], table.concat(keys, row[3] or " ") })
	end
	-- These two keys are fixed and cannot be changed in Settings.
	table.insert(rows, { "Settings and key bindings", "M" })
	table.insert(rows, { "Free the mouse during a raid", "Right Shift" })
	return rows
end

-- The five steps of a raid, in order.
function HelpScreen.Steps(input)
	local interact = HelpScreen.KeyName(input:GetKeybind("Interact", 1))
	return {
		{ "Join a raid", "Press Play in the lobby, or hold H on the queue pad, then vote for a map. Computer raiders fill any empty places." },
		{ "Gear up", string.format("Open chests with %s for better guns and gear. Every raider starts in a different corner.", interact) },
		{ "Take the Golden Cache", string.format("It sits in the middle of the map. Hold %s on it for %d seconds. Everyone can see who is carrying it.", interact, RoundConfig.GoldenHoldDuration) },
		{ "Reach extraction", string.format("Follow the arrow to the extraction zone and stay inside it for %d seconds.", RoundConfig.ExfilDuration) },
		{ "Win or lose", string.format("Extract and you WIN and keep what was inside. You LOSE if you die, a rival extracts, or the %d minutes run out.", math.floor(RoundConfig.MaxRaidDuration / 60)) },
	}
end

-- Short extra facts shown under the steps.
function HelpScreen.Tips()
	return {
		string.format("A kill heals you for %d and speeds you up for %d seconds. An assist gives a smaller boost.", BuffConfig.Kill.Heal, BuffConfig.Kill.Seconds),
		"Health comes back on its own after a few seconds without taking damage.",
		"Raids earn XP. Levels unlock new guns and gun attachments (Weapons, in the lobby).",
		"Before a raid, the group also votes on whether sniper rifles are allowed.",
		"The raid does not pause while this screen is open.",
	}
end

-- Builds the screen, hidden until it is opened.
function HelpScreen.new(input)
	local self = setmetatable({ Input = input, IsOpen = false }, HelpScreen)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "HelpGui", 45, false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.Gui = gui
	local overlay = Instance.new("Frame")
	overlay.Name, overlay.BackgroundColor3, overlay.BackgroundTransparency = "Overlay", C.Background, 0.15
	overlay.BorderSizePixel, overlay.Size, overlay.Active, overlay.Parent = 0, UDim2.fromScale(1, 1), true, gui
	overlay.Visible = false
	local root = Theme.Panel(overlay, UDim2.fromOffset(940, 690), UDim2.fromScale(0.5, 0.5))
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	Theme.Fit(root, 940, 690, overlay)
	self.Overlay, self.Root = overlay, root
	Theme.Label(root, "How to play", UDim2.fromOffset(400, 40), UDim2.fromOffset(28, 16), 32).Font = Enum.Font.BuilderSansBold
	Theme.Close(root, function() self:Close() end)
	Theme.Label(root, "THE GOAL", UDim2.fromOffset(300, 22), UDim2.fromOffset(28, 66), 15, C.Gold).Font = Enum.Font.BuilderSansBold
	Theme.Label(root, "CONTROLS", UDim2.fromOffset(300, 22), UDim2.fromOffset(540, 66), 15, C.Gold).Font = Enum.Font.BuilderSansBold
	self.Left = Instance.new("Frame")
	self.Left.BackgroundTransparency, self.Left.Size, self.Left.Position = 1, UDim2.fromOffset(488, 528), UDim2.fromOffset(28, 92)
	self.Left.ZIndex, self.Left.Parent = root.ZIndex, root
	self.Right = Instance.new("Frame")
	self.Right.BackgroundTransparency, self.Right.Size, self.Right.Position = 1, UDim2.fromOffset(372, 528), UDim2.fromOffset(540, 92)
	self.Right.ZIndex, self.Right.Parent = root.ZIndex, root
	Theme.Button(root, "Got it", UDim2.fromOffset(240, 48), UDim2.new(0.5, -120, 1, -64), function() self:Close() end, C.Green)
	-- Another screen opening (a map vote or a raid result, say) takes over from this one.
	Menu.Opening.Event:Connect(function(name) if name ~= "Help" then self:Close() end end)
	if input.ActionBegan then
		input.ActionBegan:Connect(function(action) if action == "Help" then self:Toggle() end end)
	end
	return self
end

-- Fills in the steps, tips and controls. Done each time the screen opens, in case keys were changed.
function HelpScreen:Render()
	for _, child in self.Left:GetChildren() do child:Destroy() end
	for _, child in self.Right:GetChildren() do child:Destroy() end
	local y = 0
	for index, step in HelpScreen.Steps(self.Input) do
		local card = Theme.Panel(self.Left, UDim2.fromOffset(488, 62), UDim2.fromOffset(0, y), C.Card)
		local badge = Theme.Panel(card, UDim2.fromOffset(38, 38), UDim2.fromOffset(12, 12), index == 5 and C.Gold or C.Blue)
		local number = Theme.Label(badge, tostring(index), UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), 22)
		number.TextXAlignment, number.Font = Enum.TextXAlignment.Center, Enum.Font.BuilderSansBold
		Theme.Label(card, step[1], UDim2.fromOffset(414, 20), UDim2.fromOffset(62, 5), 17).Font = Enum.Font.BuilderSansBold
		local detail = Theme.Label(card, step[2], UDim2.fromOffset(414, 36), UDim2.fromOffset(62, 24), 13, C.Muted)
		detail.TextYAlignment = Enum.TextYAlignment.Top
		y += 68
	end
	Theme.Label(self.Left, "GOOD TO KNOW", UDim2.fromOffset(300, 20), UDim2.fromOffset(0, y + 4), 15, C.Gold).Font = Enum.Font.BuilderSansBold
	y += 28
	for _, tip in HelpScreen.Tips() do
		local line = Theme.Label(self.Left, "•  " .. tip, UDim2.fromOffset(488, 30), UDim2.fromOffset(0, y), 13, C.Text)
		line.TextYAlignment = Enum.TextYAlignment.Top
		y += 31
	end
	self.Rows = HelpScreen.Controls(self.Input)
	for index, row in self.Rows do
		local top = (index - 1) * 29
		local line = Theme.Panel(self.Right, UDim2.fromOffset(372, 26), UDim2.fromOffset(0, top), index % 2 == 0 and C.Panel or C.Card)
		Theme.Corner(line, 6)
		Theme.Label(line, row[1], UDim2.fromOffset(232, 26), UDim2.fromOffset(10, 0), 14)
		local key = Theme.Label(line, row[2], UDim2.fromOffset(120, 26), UDim2.fromOffset(242, 0), 14, C.Gold)
		key.TextXAlignment, key.Font, key.TextWrapped = Enum.TextXAlignment.Right, Enum.Font.BuilderSansBold, false
	end
end

-- Shows the screen.
function HelpScreen:Open()
	if self.IsOpen then return end
	self.IsOpen = true
	self:Render()
	self.Overlay.Visible = true
	Menu.Set("Help", true)
end

-- Hides the screen.
function HelpScreen:Close()
	if not self.IsOpen then return end
	self.IsOpen = false
	self.Overlay.Visible = false
	Menu.Set("Help", false)
end

-- Opens the screen if it is closed, and closes it if it is open.
function HelpScreen:Toggle()
	if self.IsOpen then self:Close() else self:Open() end
end

return HelpScreen
