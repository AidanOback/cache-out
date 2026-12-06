-- The extraction arrow: one arrow on screen that shows which way extraction is, whenever the
-- player is not already looking toward it. Extraction is outlined through walls once it is
-- revealed, so nothing extra is drawn while the player is facing it.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.GuideConfig)
local Guide = {}

-- The arrow only ever points to extraction, and only after the Golden Cache has been taken
-- (that is when extraction is revealed). `objective` is accepted but never pointed to.
function Guide.Target(inRound, enabled, taken, _objective, extraction)
	if not inRound or not enabled or not taken then return nil end
	return extraction
end

-- True if the player is close enough to extraction that the arrow should hide.
function Guide.Near(distance, wasNear)
	return distance <= (wasNear and Config.ResumeDistance or Config.HideDistance)
end

-- The sideways angle, in degrees, from where the camera looks to the target:
-- 0 is straight ahead, positive is to the right, and 180 is directly behind.
function Guide.Bearing(cameraFrame, target)
	local offset = cameraFrame:PointToObjectSpace(target)
	if math.abs(offset.X) < 1e-4 and math.abs(offset.Z) < 1e-4 then return 0 end
	return math.deg(math.atan2(offset.X, -offset.Z))
end

-- The arrow appears once the player looks clearly away, and stays until they face extraction again.
function Guide.LookingAway(bearing, wasShown)
	return math.abs(bearing) > (wasShown and Config.FacingDegrees or Config.LookAwayDegrees)
end

-- Builds the arrow and updates it every frame.
function Guide.Start()
	if Guide.Started then return end
	Guide.Started = true
	local player = Players.LocalPlayer
	if player:GetAttribute("TipsEnabled") == nil then player:SetAttribute("TipsEnabled", Config.DefaultEnabled) end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "ExtractionGuideGui", false, true, 2
	local pivot = Instance.new("Frame")
	pivot.Name, pivot.BackgroundTransparency, pivot.Visible = "Pointer", 1, false
	pivot.AnchorPoint, pivot.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(Config.ArrowSize, Config.ArrowSize)
	pivot.Parent = gui
	local arrow = Instance.new("TextLabel")
	arrow.Name, arrow.BackgroundTransparency, arrow.Size = "Arrow", 1, UDim2.fromScale(1, 1)
	arrow.Font, arrow.Text, arrow.TextScaled = Enum.Font.GothamBlack, utf8.char(0x25B2), true
	arrow.TextColor3, arrow.TextTransparency = Config.Color, Config.ArrowTransparency
	arrow.TextStrokeColor3, arrow.TextStrokeTransparency = Color3.new(0, 0, 0), 0.55
	arrow.Parent = pivot
	local label = Instance.new("TextLabel")
	label.Name, label.BackgroundTransparency, label.Visible = "Label", 1, false
	label.AnchorPoint, label.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(150, 16)
	label.Font, label.TextSize, label.TextColor3 = Enum.Font.GothamBold, 11, Config.Color
	label.TextStrokeColor3, label.TextStrokeTransparency = Color3.new(0, 0, 0), 0.55
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local shown, near = false, false
	-- Hides the arrow and its label.
	local function hide()
		shown, pivot.Visible, label.Visible = false, false, false
	end
	RunService.RenderStepped:Connect(function()
		local target = Guide.Target(player:GetAttribute("InRound") == true, player:GetAttribute("TipsEnabled") ~= false,
			Workspace:GetAttribute("ExfilRevealed") == true, nil, Workspace:GetAttribute("ExfilPosition"))
		local character, camera = player.Character, Workspace.CurrentCamera
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local body = character and character:FindFirstChildOfClass("Humanoid")
		if typeof(target) ~= "Vector3" or not camera or not root or not body or body.Health <= 0 then
			near = false
			hide(); return
		end
		local distance = (target - root.Position).Magnitude
		near = Guide.Near(distance, near)
		local bearing = Guide.Bearing(camera.CFrame, target)
		if near or not Guide.LookingAway(bearing, shown) then hide(); return end
		shown = true
		-- The arrow sits on a ring around the crosshair, on the side extraction is on, pointing outward.
		local angle = math.rad(bearing)
		local x, y = math.sin(angle), -math.cos(angle)
		pivot.Position = UDim2.new(0.5, x * Config.ArrowRadius, 0.5, y * Config.ArrowRadius)
		pivot.Rotation = bearing
		label.Position = UDim2.new(0.5, x * (Config.ArrowRadius + Config.ArrowSize), 0.5, y * (Config.ArrowRadius + Config.ArrowSize))
		label.Text = "EXTRACTION"
		pivot.Visible, label.Visible = true, true
	end)
end

return Guide
