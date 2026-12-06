-- The title screen shown when a player first joins: the game's name, a Play button and a
-- How To Play button. Nothing else can be used until Play is pressed.
local Players = game:GetService("Players")
local Theme = require(script.Parent.UITheme)
local Menu = require(script.Parent.MenuState)
local C = Theme.Colors
local TitleScreen = {}
TitleScreen.__index = TitleScreen

-- Makes one line of centred text on the title screen.
local function centred(parent, text, height, y, fontSize, color, bold)
	local label = Theme.Label(parent, text, UDim2.new(1, 0, 0, height), UDim2.fromOffset(0, y), fontSize, color)
	label.TextXAlignment = Enum.TextXAlignment.Center
	if bold then label.Font = Enum.Font.BuilderSansBold end
	return label
end

-- Builds the title screen and shows it. `help` is the How To Play screen it can open.
function TitleScreen.new(help)
	local self = setmetatable({ Help = help }, TitleScreen)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "TitleGui", 40, false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.Gui = gui
	-- A dark sheet over the lobby, so the title is easy to read.
	local backdrop = Instance.new("Frame")
	backdrop.Name, backdrop.BackgroundColor3, backdrop.BackgroundTransparency = "Backdrop", C.Background, 0.12
	backdrop.BorderSizePixel, backdrop.Size, backdrop.Active, backdrop.Parent = 0, UDim2.fromScale(1, 1), true, gui
	self.Backdrop = backdrop
	local root = Instance.new("Frame")
	root.Name, root.BackgroundTransparency, root.Size = "Title", 1, UDim2.fromOffset(700, 470)
	root.AnchorPoint, root.Position, root.Parent = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), backdrop
	Theme.Fit(root, 700, 470, backdrop)
	self.Root = root
	centred(root, "A FIRST-PERSON EXTRACTION SHOOTER", 24, 0, 17, C.Cyan, true)
	self.Title = centred(root, "CACHE OUT", 110, 26, 100, C.Text, true)
	local bar = Instance.new("Frame")
	bar.BackgroundColor3, bar.BorderSizePixel, bar.Size = C.Gold, 0, UDim2.fromOffset(220, 6)
	bar.Position, bar.Parent = UDim2.new(0.5, -110, 0, 142), root
	Theme.Corner(bar, 3)
	centred(root, "Fight for the Golden Cache. Get out alive. Keep what was inside.", 30, 162, 21, C.Muted)
	self.PlayButton = Theme.Button(root, "PLAY", UDim2.fromOffset(320, 68), UDim2.new(0.5, -160, 0, 226), function() self:Close() end, C.Green)
	self.PlayButton.TextSize = 30
	self.HelpButton = Theme.Button(root, "HOW TO PLAY", UDim2.fromOffset(320, 54), UDim2.new(0.5, -160, 0, 308), function()
		if self.Help then self.Help:Open() end
	end, C.Blue)
	self.HelpButton.TextSize = 20
	centred(root, "New here? Read How To Play first. You can open it again at any time from the lobby.", 44, 384, 15, C.Muted)
	self.Open = true
	Menu.Set("Title", true)
	return self
end

-- Leaves the title screen and hands control to the lobby.
function TitleScreen:Close()
	if not self.Open then return end
	self.Open = false
	self.Backdrop.Visible = false
	Menu.Set("Title", false)
end

return TitleScreen
