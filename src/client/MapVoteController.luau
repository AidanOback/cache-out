-- The vote screen shown before a raid: one card per map with a small 3D preview, and a row
-- underneath to vote on whether sniper rifles are allowed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Theme = require(script.Parent.UITheme)
local Menu = require(script.Parent.MenuState)
local Controller = {}
Controller.__index = Controller
local PANEL_HEIGHT = 452
local choices = {{"Random", "Random", Theme.Colors.Purple}, {"Forest2", "Forest", Theme.Colors.Green},
	{"City1", "City", Theme.Colors.Red}, {"Pompeii", "Pompeii", Theme.Colors.Gold}}

-- The server sent the latest vote: show the cards, the counts and the time left.
function Controller:Apply(state)
	self.State = type(state) == "table" and state or nil
	Menu.Set("MapVote", self.State ~= nil)
	-- Shown after the menu change above, so closing another menu cannot hide the vote again.
	self.Gui.Enabled = self.State ~= nil
	if not self.State then return end
	local shown = 0
	for _, option in choices do
		local card = self.Cards[option[1]]
		local available = table.find(state.Options, option[1]) ~= nil
		card.Button.Visible = available
		if available then
			shown += 1
			card.Button.Position = UDim2.fromOffset(28 + (shown - 1) * 240, 78)
			self:AddPreview(card, option[1])
		end
		card.Button.Active = available
		card.Count.Text = tostring(state.Counts[option[1]] or 0)
		card.Stroke.Thickness = state.Selected == option[1] and 4 or 1
		card.Stroke.Color = state.Selected == option[1] and Theme.Colors.Gold or Theme.Colors.Border
	end
	local width = 40 + shown * 240
	self.Panel.Size = UDim2.fromOffset(width, PANEL_HEIGHT)
	self.Timer.Position = UDim2.fromOffset(width - 120, 16)
	self.Resize()
	self.Progress.Text = tostring(state.Total) .. " / " .. tostring(state.Players) .. " voted"
	-- The sniper vote: counts on the two buttons, and a gold outline around the player's own choice.
	local snipers = type(state.Snipers) == "table" and state.Snipers or {Allow = 0, Ban = 0}
	self.SniperBan.Position = UDim2.fromOffset(width - 28 - 130, 398)
	self.SniperAllow.Position = UDim2.fromOffset(width - 28 - 130 - 138, 398)
	for _, entry in {{self.SniperAllow, "Allow", snipers.Allow, snipers.Selected == true}, {self.SniperBan, "Ban", snipers.Ban, snipers.Selected == false}} do
		local button, stroke = entry[1], entry[1]:FindFirstChildOfClass("UIStroke")
		button.Text = string.format("%s (%d)", entry[2], entry[3] or 0)
		if stroke then
			stroke.Thickness = entry[4] and 4 or 1
			stroke.Color = entry[4] and Theme.Colors.Gold or Theme.Colors.Border
		end
	end
end

-- Sends the player's vote on sniper rifles to the server.
function Controller:VoteSnipers(allowed)
	if self.State then self.Remote:FireServer(allowed and "SnipersAllow" or "SnipersBan", self.State.Revision) end
end

-- Puts the small 3D preview of a map on its card.
function Controller:AddPreview(card, id)
	if id == "Random" or card.Preview then return end
	local previews = ReplicatedStorage:FindFirstChild("MapPreviews")
	local source = previews and previews:FindFirstChild(id)
	if not source then return end
	local viewport = Instance.new("ViewportFrame")
	viewport.Size, viewport.Position, viewport.BackgroundTransparency = UDim2.fromOffset(214,180), UDim2.fromOffset(8,8), 1
	viewport.Ambient, viewport.LightColor, viewport.ClipsDescendants = Color3.fromRGB(190,200,220), Color3.new(1,1,1), true
	viewport.Parent = card.Button
	local model = source:Clone(); model.Parent = viewport
	local bounds, size = model:GetBoundingBox()
	local camera = Instance.new("Camera"); camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(bounds.Position + Vector3.new(1,1.25,1).Unit * size.Magnitude * 1.3, bounds.Position)
	camera.Parent, viewport.CurrentCamera = viewport, camera
	card.Preview = viewport
end

-- Builds the vote screen.
function Controller.new()
	local self = setmetatable({Cards = {}}, Controller)
	self.Remote = ReplicatedStorage:WaitForChild("MapVoteRequest")
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "MapVoteGui", true, false, 15
	gui.Enabled, gui.Parent = false, Players.LocalPlayer:WaitForChild("PlayerGui")
	self.Gui = gui
	local overlay = Theme.Panel(gui, UDim2.fromScale(1,1), UDim2.new(), Theme.Colors.Background)
	overlay.BackgroundTransparency = 0.2
	local panelWidth = 40 + #choices * 240
	local panel = Theme.Panel(overlay, UDim2.fromOffset(panelWidth,PANEL_HEIGHT), UDim2.fromScale(.5,.5), Theme.Colors.Panel)
	panel.AnchorPoint = Vector2.new(.5,.5)
	self.Panel = panel
	local scale = Instance.new("UIScale"); scale.Parent = panel
	-- Shrinks the screen to fit small displays.
	self.Resize = function()
		local size = overlay.AbsoluteSize
		if size.X > 0 and size.Y > 0 then scale.Scale = math.min(1, (size.X-24)/panel.Size.X.Offset, (size.Y-24)/PANEL_HEIGHT) end
	end
	overlay:GetPropertyChangedSignal("AbsoluteSize"):Connect(self.Resize)
	Theme.Label(panel, "Pick a map", UDim2.fromOffset(600,50), UDim2.fromOffset(28,16), 32)
	self.Timer = Theme.Label(panel, "8", UDim2.fromOffset(90,50), UDim2.fromOffset(panelWidth-120,16), 36, Theme.Colors.Gold)
	self.Progress = Theme.Label(panel, "", UDim2.fromOffset(300,32), UDim2.fromOffset(28,354), 20)
	-- The sniper vote sits on its own row under the map cards.
	Theme.Label(panel, "Sniper rifles this raid?", UDim2.fromOffset(190,40), UDim2.fromOffset(28,398), 18)
	self.SniperAllow = Theme.Button(panel, "Allow (0)", UDim2.fromOffset(130,40), UDim2.fromOffset(panelWidth-296,398), function() self:VoteSnipers(true) end, Theme.Colors.Green)
	self.SniperBan = Theme.Button(panel, "Ban (0)", UDim2.fromOffset(130,40), UDim2.fromOffset(panelWidth-158,398), function() self:VoteSnipers(false) end, Theme.Colors.Red)
	for index, option in choices do
		local id = option[1]
		local button = Theme.Button(panel, "", UDim2.fromOffset(230,270), UDim2.fromOffset(28+(index-1)*240,78), function()
			if self.State and table.find(self.State.Options, id) then self.Remote:FireServer(id, self.State.Revision) end
		end, option[3])
		button.ClipsDescendants, button.Visible = true, false
		local stroke = button:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke"); stroke.Parent = button
		local title = Theme.Label(button, option[2], UDim2.fromOffset(194,34), UDim2.fromOffset(16,196), 26)
		local count = Theme.Label(button, "0", UDim2.fromOffset(194,30), UDim2.fromOffset(16,231), 22, Theme.Colors.Gold)
		if id == "Random" then
			Theme.Label(button, "?", UDim2.fromOffset(200,180), UDim2.fromOffset(15,8), 120, Theme.Colors.Gold).TextXAlignment = Enum.TextXAlignment.Center
		end
		self.Cards[id] = {Button = button, Count = count, Stroke = stroke, Title = title}
	end
	ReplicatedStorage:WaitForChild("RoundEvent").OnClientEvent:Connect(function(action, state)
		if action == "MapVote" then self:Apply(state) end
	end)
	RunService.Heartbeat:Connect(function()
		if self.State then self.Timer.Text = tostring(math.max(0, math.ceil(self.State.EndsAt - Workspace:GetServerTimeNow()))) end
	end)
	self.Remote:FireServer("Get")
	return self
end
return Controller
