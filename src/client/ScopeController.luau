-- The sniper scope picture: the dark surround, the round lens and the crosshair inside it.
local ScopeBlur = require(script.Parent.ScopeBlur)
local Config = require(game:GetService("ReplicatedStorage").Shared.WeaponVisualConfig)
local CombatConfig = require(game:GetService("ReplicatedStorage").Shared.CombatConfig)
local Sights = require(game:GetService("ReplicatedStorage").Shared.WeaponSightConfig)

local ScopeController = {}
ScopeController.__index = ScopeController

-- Makes one circle.
local function circle(parent, size, color, transparency, z)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.ZIndex = z
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	return frame
end

-- Makes one thin line.
local function line(parent, x, y, width, height)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.new(width, width == 0 and 1 or 0, height, height == 0 and 1 or 0)
	frame.BackgroundColor3 = Color3.fromRGB(17, 19, 18)
	frame.BorderSizePixel = 0
	frame.ZIndex = 5
	frame.Parent = parent
	return frame
end

-- Builds the scope picture.
function ScopeController.new(gui)
	local self = setmetatable({ _active = false }, ScopeController)
	local root = Instance.new("CanvasGroup")
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	root.Parent = gui
	self._root = root
	self._dot = circle(root, UDim2.fromOffset(3, 3), Color3.fromRGB(240, 75, 64), 0, 5)
	self._dot.Name, self._dot.Visible = "ReflexDot", false
	self._blur = ScopeBlur.new()
	root.Destroying:Connect(function() self._blur:Destroy() end)
	local lens = Instance.new("Frame")
	lens.Name = "SniperLens"
	lens.AnchorPoint = Vector2.new(0.5, 0.5)
	lens.Position = UDim2.fromScale(0.5, 0.5)
	lens.BorderSizePixel = 0
	lens.BackgroundTransparency = 1
	lens.ZIndex = 3
	lens.Parent = root
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = lens
	self._lens = lens
	self._blend = 0
	-- The lens is see-through, so the real world shows through it exactly as normal.
	local reticle = Instance.new("Frame")
	reticle.AnchorPoint = Vector2.new(0.5, 0.5)
	reticle.Position = UDim2.fromScale(0.5, 0.5)
	reticle.BackgroundTransparency = 1
	reticle.ZIndex = 4
	reticle.Parent = root
	self._reticle = reticle
	local ring = circle(reticle, UDim2.fromScale(1, 1), Color3.new(), 1, 4)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(25, 28, 26)
	stroke.Thickness = 8
	stroke.Parent = ring
	line(reticle, 0.5, 0.5, 0.92, 0)
	line(reticle, 0.5, 0.5, 0, 0.92)
	-- A classic sniper crosshair: a fine cross with four dots along each line.
	for index = 1, 4 do
		local offset = index * 0.066
		for _, position in {Vector2.new(0.5 + offset, 0.5), Vector2.new(0.5 - offset, 0.5),
			Vector2.new(0.5, 0.5 + offset), Vector2.new(0.5, 0.5 - offset)} do
			local dot = circle(reticle, UDim2.fromScale(0.007, 0.007), Color3.fromRGB(17, 19, 18), 0, 5)
			dot.Position = UDim2.fromScale(position.X, position.Y)
		end
	end
    return self
end

-- Starts or stops looking through a sight.
function ScopeController:SetActive(active, weaponId)
    if active then self._weaponId = weaponId end
    local sniper = self._weaponId == "Sniper"
    self._active, self._sniper = active, sniper
    self._reflex = Sights[self._weaponId] and Sights[self._weaponId].Style == "Reflex"
    self._lens.Visible, self._reticle.Visible = sniper == true, sniper == true
end

-- Runs every frame: fades the scope in and out as the player aims.
function ScopeController:Update(camera, deltaTime)
	local step = (deltaTime or 1 / 60) / CombatConfig.AimTransition
	self._blend = math.clamp(self._blend + (self._active and step or -step), 0, 1)
	self._root.GroupTransparency = 1 - self._blend
	self._root.Visible = (self._sniper == true or self._reflex == true) and self._blend > 0
	-- The scope picture only appears once the gun has finished moving up to the eye.
	self._dot.Visible = self._reflex == true and self._active and self._blend >= 0.95
	if self._blend <= 0 or not self._sniper then
		self._blur:Update(camera, 0)
		return
	end
	local diameter = math.min(camera.ViewportSize.X, camera.ViewportSize.Y) * Config.SniperLensFraction
	self._lens.Position = UDim2.new(0.5, 0, 0.5, (1 - self._blend) * 32)
	self._reticle.Position = self._lens.Position
	self._lens.Size = UDim2.fromOffset(diameter, diameter)
	self._reticle.Size = self._lens.Size
	self._blur:Update(camera, self._blend, diameter, (1 - self._blend) * 32)
end

return ScopeController
