-- On-screen feedback in a fight: the hit marker, and the health bar above whoever you aim at.
local Theme = require(script.Parent.UITheme)
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage").Shared.CombatConfig)
local Menu = require(script.Parent.MenuState)
local CombatFeedback = {}
CombatFeedback.__index = CombatFeedback

-- Finds the practice target the player is aiming at, if any.
function CombatFeedback.RangeTargetAtAim(camera, character)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = character and { character, camera } or { camera }
	local center, radius = camera.ViewportSize / 2, Config.TargetHealthFocusPixels
	for _, offset in { Vector2.zero, Vector2.new(radius, 0), Vector2.new(-radius, 0), Vector2.new(0, radius), Vector2.new(0, -radius) } do
		local ray = camera:ViewportPointToRay(center.X + offset.X, center.Y + offset.Y)
		local hit = Workspace:Raycast(ray.Origin, ray.Direction * Config.TargetHealthDistance, params)
		local target = hit and hit.Instance
		while target and target ~= Workspace do
			if target:GetAttribute("RangeTarget") then
				local body = target:FindFirstChildOfClass("Humanoid")
				if body and body.Health > 0 and target:GetAttribute("TargetActive") then return target, body end
				break
			end
			target = target.Parent
		end
	end
	return nil
end

-- Shows a health bar above the practice target being aimed at.
function CombatFeedback:UpdateRangeHealth(camera, own)
	local bar = self.RangeBar
	bar.Gui.Enabled = false
	if own:GetAttribute("InShootingRange") ~= true or Menu.Panel() or Menu.Active.Cursor then return end
	local target, body = CombatFeedback.RangeTargetAtAim(camera, own.Character)
	if not target then return end
	local anchor = target:FindFirstChild("Head") or target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
	if not anchor then return end
	if bar.Gui.Adornee ~= anchor then
		local frame, size = target:GetBoundingBox()
		bar.Gui.Adornee = anchor
		-- The bar sits at a fixed spot above the target, wherever the camera is looking from.
		bar.Gui.StudsOffsetWorldSpace = Vector3.new(0, frame.Position.Y + size.Y / 2 - anchor.Position.Y + 0.55, 0)
	end
	bar.Fill.Size = UDim2.fromScale(math.clamp(body.Health / math.max(1, body.MaxHealth), 0, 1), 1)
	bar.Text.Text = string.format("%d / %d", math.ceil(body.Health), body.MaxHealth)
	bar.Gui.Enabled = true
end

-- Builds the hit marker and health bars.
function CombatFeedback.new(gui)
	local self = setmetatable({ Bars = {}, Until = 0 }, CombatFeedback)
	local marker = Instance.new("Frame")
	marker.BackgroundTransparency, marker.Size = 1, UDim2.fromOffset(36, 36)
	marker.AnchorPoint, marker.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	marker.ZIndex, marker.Visible, marker.Parent = 20, false, gui
	self.Marker, self.Strokes = marker, {}
	for _, offset in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
		local stroke = Instance.new("Frame")
		stroke.AnchorPoint, stroke.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(8, 2)
		stroke.Position, stroke.Rotation = UDim2.new(0.5, offset.X * 9, 0.5, offset.Y * 9), offset.X * offset.Y * 45
		stroke.BorderSizePixel, stroke.ZIndex, stroke.Parent = 0, 21, marker
		table.insert(self.Strokes, stroke)
	end
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency, text.Position, text.Size = 1, UDim2.new(0.5, -60, 0, -20), UDim2.fromOffset(120, 16)
	text.Font, text.TextSize, text.ZIndex, text.Parent = Enum.Font.BuilderSansBold, 10, 21, marker
	self.Text = text
	local targetGui = Instance.new("BillboardGui")
	targetGui.Name, targetGui.Size = "FocusedTargetHealth", UDim2.fromOffset(90, 28)
	targetGui.AlwaysOnTop, targetGui.Enabled, targetGui.MaxDistance = false, false, Config.TargetHealthDistance
	targetGui.Parent = gui.Parent
	gui.Destroying:Connect(function() targetGui:Destroy() end)
	local back = Instance.new("Frame")
	back.Name = "FocusedTargetHealth"
	back.Size, back.AnchorPoint = UDim2.fromOffset(70, 5), Vector2.new(0.5, 1)
	back.BackgroundColor3, back.BorderSizePixel = Theme.Colors.Red, 0
	back.Position, back.Parent = UDim2.new(0.5, 0, 1, -2), targetGui
	local fill = Instance.new("Frame")
	fill.BackgroundColor3, fill.BorderSizePixel, fill.Parent = Theme.Colors.Green, 0, back
	Theme.Corner(back, 3); Theme.Corner(fill, 3)
	local health = Theme.Label(back, "", UDim2.fromOffset(90, 16), UDim2.fromOffset(-10, -19), 12)
	health.TextXAlignment = Enum.TextXAlignment.Center
	self.RangeBar = { Gui = targetGui, Back = back, Fill = fill, Text = health }
	local nextRangeUpdate = 0
	RunService:BindToRenderStep("CacheOut_CombatFeedback", Enum.RenderPriority.Camera.Value + 5, function()
		self.Marker.Visible = os.clock() < self.Until
		local camera, own = Workspace.CurrentCamera, Players.LocalPlayer
		if not camera then return end
		if os.clock() >= nextRangeUpdate then
			nextRangeUpdate = os.clock() + Config.TargetHealthRefresh
			self:UpdateRangeHealth(camera, own)
		end
		local alive = {}
		for _, enemy in Players:GetPlayers() do
			if enemy == own then continue end
			alive[enemy] = true
			local bar = self.Bars[enemy]
			if not bar then
				local back = Instance.new("Frame")
				back.Size, back.AnchorPoint = UDim2.fromOffset(62, 5), Vector2.new(0.5, 1)
				back.BackgroundColor3, back.BorderSizePixel, back.Parent = Color3.fromRGB(185, 57, 67), 0, gui
				local fill = Instance.new("Frame")
				fill.BackgroundColor3, fill.BorderSizePixel, fill.Parent = Theme.Colors.Green, 0, back
				Theme.Corner(back, 3); Theme.Corner(fill, 3)
				bar = { Back = back, Fill = fill }; self.Bars[enemy] = bar
			end
			bar.Back.Visible = false
			local character = enemy.Character
			local head = character and character:FindFirstChild("Head")
			local body = character and character:FindFirstChildOfClass("Humanoid")
			if not own.Character or own:GetAttribute("InRound") ~= true or enemy:GetAttribute("InRound") ~= true or not head or not body or body.Health <= 0 then continue end
			if (head.Position - camera.CFrame.Position).Magnitude > 250 then continue end
			local params = RaycastParams.new()
			params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { own.Character, camera }
			local hit = Workspace:Raycast(camera.CFrame.Position, head.Position - camera.CFrame.Position, params)
			if hit and not hit.Instance:IsDescendantOf(character) then continue end
			local frame, size = character:GetBoundingBox()
			local top, valid = math.huge, true
			for _, x in { -0.5, 0.5 } do for _, y in { -0.5, 0.5 } do for _, z in { -0.5, 0.5 } do
				local screen = camera:WorldToViewportPoint(frame:PointToWorldSpace(size * Vector3.new(x, y, z)))
				if screen.Z <= 0 then valid = false end
				top = math.min(top, screen.Y)
			end end end
			local screen, onScreen = camera:WorldToViewportPoint(head.Position)
			if not valid or not onScreen or top < 16 then continue end
			bar.Back.Position = UDim2.fromOffset(screen.X, top - 8)
			bar.Fill.Size = UDim2.fromScale(math.clamp(body.Health / math.max(1, body.MaxHealth), 0, 1), 1)
			bar.Back.Visible = true
		end
		for enemy, bar in self.Bars do if not alive[enemy] then bar.Back:Destroy(); self.Bars[enemy] = nil end end
	end)
	return self
end

-- Flashes the hit marker. It is gold for a headshot.
function CombatFeedback:Hit(result)
	local color = result.Headshot and Color3.fromRGB(255, 191, 84) or Color3.fromRGB(236, 241, 238)
	for _, stroke in self.Strokes do stroke.BackgroundColor3 = color end
	self.Text.TextColor3 = color
	self.Text.Text = result.Headshot and "HEADSHOT" or ""
	self.Until = os.clock() + (result.Headshot and 0.32 or 0.18)
end

return CombatFeedback
