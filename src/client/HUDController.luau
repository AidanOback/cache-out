-- The always-on parts of the screen during play: the crosshair and the health bar.
local Theme = require(script.Parent.UITheme)
local Menu = require(script.Parent.MenuState)
local C = Theme.Colors
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local BuffConfig = require(game:GetService("ReplicatedStorage").Shared.BuffConfig)

local HUDController = {}

-- The line shown above the health bar while a kill or assist reward is running, such as
-- "KILL RUSH  +20% speed  6s". Returns nothing when there is no reward running.
function HUDController.BuffText(player, now)
	local endsAt, speed = player:GetAttribute("BuffEndsAt"), player:GetAttribute("BuffSpeed")
	local buff = BuffConfig[player:GetAttribute("BuffKind") or ""]
	if player:GetAttribute("InRound") ~= true or type(buff) ~= "table" or type(endsAt) ~= "number" or type(speed) ~= "number" or now >= endsAt then return nil end
	return string.format("%s  +%d%% speed  %ds", string.upper(buff.Label), math.floor((speed - 1) * 100 + 0.5), math.ceil(endsAt - now))
end

-- The crosshair shows in a raid or at the range, but not while aiming down sights or in a menu.
function HUDController.ShouldShowCrosshair(player, aiming)
	return (player:GetAttribute("InRound") == true or player:GetAttribute("InShootingRange") == true)
		and not aiming and not Menu.Panel() and not Menu.Active.Cursor
end

-- Makes one of the short lines of the crosshair.
local function createCrosshairLine(parent, size, position)
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.BackgroundColor3 = Color3.new(1, 1, 1)
	line.BorderColor3 = Color3.new(0, 0, 0)
	line.BorderSizePixel = 1
	line.Position = position
	line.Size = size
	line.Parent = parent
	return line
end

-- Builds the crosshair and health bar.
function HUDController.new(inputController)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "GameplayHud"
	screenGui.DisplayOrder = 1
	screenGui.IgnoreGuiInset = true
	screenGui.ResetOnSpawn = false
	screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.BackgroundTransparency = 1
	crosshair.Size = UDim2.fromScale(1, 1)
	crosshair.Parent = screenGui
	createCrosshairLine(crosshair, UDim2.fromOffset(2, 7), UDim2.new(0.5, 0, 0.5, -7))
	createCrosshairLine(crosshair, UDim2.fromOffset(2, 7), UDim2.new(0.5, 0, 0.5, 7))
	createCrosshairLine(crosshair, UDim2.fromOffset(7, 2), UDim2.new(0.5, -7, 0.5, 0))
	createCrosshairLine(crosshair, UDim2.fromOffset(7, 2), UDim2.new(0.5, 7, 0.5, 0))
	local health = Instance.new("Frame")
	health.AnchorPoint = Vector2.new(0, 1)
	health.Position = UDim2.new(0, 20, 1, -20)
	health.Size = UDim2.new(0.32, 0, 0, 64)
	health.BackgroundColor3 = Color3.fromRGB(19, 29, 39)
	health.BorderSizePixel = 0
	Theme.Surface(health)
	Theme.Icon(health, "Health", 22, UDim2.fromOffset(12, 13), C.Green)
	health.Parent = screenGui
	-- Moves the health bar up on small screens so it does not cover the hotbar.
	local function resizeHealth()
		health.Position = UDim2.new(0, 20, 1, screenGui.AbsoluteSize.X < 900 and -104 or -20)
	end
	screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeHealth)
	resizeHealth()
	-- Shows or hides the health bar and crosshair.
	local function healthVisibility()
		health.Visible = Players.LocalPlayer:GetAttribute("InRound") == true or Players.LocalPlayer:GetAttribute("InShootingRange") == true
		crosshair.Visible = HUDController.ShouldShowCrosshair(Players.LocalPlayer, screenGui:GetAttribute("Aiming"))
	end
	screenGui:GetAttributeChangedSignal("Aiming"):Connect(healthVisibility)
	Players.LocalPlayer:GetAttributeChangedSignal("InRound"):Connect(healthVisibility)
	Players.LocalPlayer:GetAttributeChangedSignal("InShootingRange"):Connect(healthVisibility)
	Menu.Changed.Event:Connect(healthVisibility)
	healthVisibility()
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(240, 64)
	constraint.Parent = health
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = health
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(44, 9)
	label.Size = UDim2.new(1, -56, 0, 30)
	label.Font = Enum.Font.BuilderSansBold
	label.TextSize = 17
	label.TextColor3 = Color3.fromRGB(231, 241, 246)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = health
	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(12, 48)
	track.Size = UDim2.new(1, -24, 0, 8)
	track.BackgroundColor3 = C.Background
	track.BorderSizePixel = 0
	track.Parent = health
	Theme.Corner(track, 4)
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.Parent = track
	Theme.Corner(fill, 4)
	local connections = {}
	-- Follows the player's current character so the bar always shows its health.
	local function watchCharacter(character)
		for _, connection in connections do connection:Disconnect() end
		table.clear(connections)
		local humanoid = character:WaitForChild("Humanoid")
		if Players.LocalPlayer.Character ~= character then return end
		-- Redraws the health bar.
		local function update()
			local fraction = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
			label.Text = string.format("%d / %d HP", math.ceil(humanoid.Health), humanoid.MaxHealth)
			fill.Size = UDim2.fromScale(fraction, 1)
			fill.BackgroundColor3 = fraction <= 0.25 and C.Red or C.Green
		end
		table.insert(connections, humanoid.HealthChanged:Connect(update))
		table.insert(connections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update))
		update()
	end
	Players.LocalPlayer.CharacterAdded:Connect(watchCharacter)
	if Players.LocalPlayer.Character then task.spawn(watchCharacter, Players.LocalPlayer.Character) end
	-- The kill and assist reward line, just above the health bar.
	local buff = Theme.Label(screenGui, "", UDim2.fromOffset(240, 26), UDim2.new(0, 20, 1, -116), 15, C.Background)
	buff.Name, buff.AnchorPoint, buff.Visible = "BuffStatus", Vector2.new(0, 1), false
	buff.BackgroundTransparency, buff.BackgroundColor3 = 0, C.Gold
	buff.Font, buff.TextXAlignment = Enum.Font.BuilderSansBold, Enum.TextXAlignment.Center
	Theme.Corner(buff, 8)
	RunService.Heartbeat:Connect(function()
		local text = HUDController.BuffText(Players.LocalPlayer, Workspace:GetServerTimeNow())
		buff.Visible = text ~= nil and health.Visible
		if text then
			buff.Text = text
			buff.Position = UDim2.new(0, 20, 1, health.Position.Y.Offset - 70)
		end
	end)

	return HUDController
end

return HUDController
