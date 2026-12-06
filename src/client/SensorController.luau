-- The heartbeat sensor's screen: a sweep line that lights up nearby enemies as green shapes.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.SensorConfig)
local Sweep = require(Shared.ScanSweep)
local CharacterViewport = require(script.Parent.CharacterViewport)
local SensorController = {}
SensorController.__index = SensorController

-- Builds the sensor screen.
function SensorController.new(gui, remote)
	local self = setmetatable({ Remote = remote, Active = false, NextPulse = 0, Targets = {}, Revealed = {} }, SensorController)
	local panel = Instance.new("Frame")
	panel.Name, panel.AnchorPoint, panel.Position = "HeartbeatSensor", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	panel.BackgroundColor3, panel.BackgroundTransparency, panel.BorderSizePixel = Color3.fromRGB(4, 16, 10), 0.28, 0
	panel.ClipsDescendants, panel.Visible, panel.ZIndex, panel.Parent = true, false, 10, gui
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness, rim.Transparency, rim.Parent = Config.Color, 3, 0.4, panel
	local lens = Instance.new("ViewportFrame")
	lens.BackgroundTransparency, lens.Size, lens.ZIndex = 1, UDim2.fromScale(1, 1), 11
	lens.Ambient, lens.LightColor, lens.Parent = Color3.new(1, 1, 1), Color3.new(1, 1, 1), panel
	local world = Instance.new("WorldModel"); world.Parent = lens
	self.Characters = CharacterViewport.new(world)
	local camera = Instance.new("Camera"); camera.Parent = lens; lens.CurrentCamera = camera
	local line = Instance.new("Frame")
	line.AnchorPoint, line.Size = Vector2.new(0, 0.5), UDim2.new(1, 0, 0, 2)
	line.BackgroundColor3, line.BorderSizePixel, line.ZIndex, line.Parent = Config.Color, 0, 12, panel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency, label.Position, label.Size = 1, UDim2.fromOffset(10, 8), UDim2.new(1, -20, 0, 18)
	label.Font, label.TextSize, label.TextColor3, label.ZIndex, label.Parent = Enum.Font.Code, 12, Config.Color, 13, panel
	self.Panel, self.Camera, self.Line, self.Label = panel, camera, line, label
	return self
end

-- Starts a new sweep and asks the server who is nearby.
function SensorController:BeginSweep()
    self.RequestId = (self.RequestId or 0) + 1
    self.Targets, self.Revealed = {}, {}
    self.StartedAt, self.Previous = os.clock(), -0.001
    self.NextPulse = Workspace:GetServerTimeNow() + Config.Interval
    self.Characters:Clear()
    if self.Remote then self.Remote:FireServer("SensorPulse", self.RequestId) end
end

-- Shows or hides the sensor.
function SensorController:SetActive(active)
    if self.Active == active then return end
    self.Active, self.Panel.Visible = active, active
    self.Targets, self.Revealed = {}, {}
    self.StartedAt = nil
    self.Characters:Clear()
    if active then self:BeginSweep() end
end

-- The server answered with the enemies this sweep can see.
function SensorController:Receive(pulse)
    if not self.Active or pulse.RequestId ~= self.RequestId then return end
    self.Targets = pulse.Targets
    -- The sweep that started on this device carries on. A late answer from the server never restarts it.
end

-- Runs every frame: moves the sweep line and lights up enemies as it passes them.
function SensorController:Update(camera)
	if not self.Active then return end
	local now = Workspace:GetServerTimeNow()
	if now >= self.NextPulse then self:BeginSweep() end
	local height = math.min(camera.ViewportSize.X / 1.35, camera.ViewportSize.Y) * Config.ScreenFraction
	self.Panel.Size = UDim2.fromOffset(height * 1.35, height)
	self.Camera.CFrame = camera.CFrame
	self.Camera.FieldOfView = math.deg(2 * math.atan(math.tan(math.rad(camera.FieldOfView / 2)) * height / camera.ViewportSize.Y))
	local progress = self.StartedAt and (os.clock() - self.StartedAt) / Config.SweepDuration or 2
	self.Line.Visible = progress >= 0 and progress <= 1
	self.Line.Position = UDim2.fromScale(0, math.clamp(progress, 0, 1))
	self.Label.Text = "HEARTBEAT"
	for _, target in self.Targets do
		local screen = camera:WorldToViewportPoint(target.Position)
		local x = (screen.X - camera.ViewportSize.X / 2) / (height * 1.35) + 0.5
		local y = (screen.Y - camera.ViewportSize.Y / 2) / height + 0.5
		if not target.Scanned and screen.Z > 0 and x >= 0 and x <= 1
			and Sweep.Crossed(self.Previous or -0.001, math.min(1, progress), y) then
			target.Scanned = true
			self.Revealed[target.UserId] = os.clock() + Config.RevealDuration
		end
	end
	self.Previous = math.min(1, progress)
	local allowed = {}
	for id, expires in self.Revealed do
		-- Bots have negative ids. A bot is dropped from the screen once it has been killed.
		if id < 0 then
			if os.clock() < expires then allowed[id] = true end
			continue
		end
		local enemy = Players:GetPlayerByUserId(id)
		local body = enemy and enemy.Character and enemy.Character:FindFirstChildOfClass("Humanoid")
		if os.clock() < expires and enemy and enemy:GetAttribute("InRound") == true and body and body.Health > 0 then allowed[id] = true end
	end
	-- Only characters are drawn on the sensor. The real world stays visible underneath, dimmed,
	-- and the green shapes are cut off at the edges of the sensor's screen.
	self.Characters:Update(allowed, Config.Color)
end

return SensorController
