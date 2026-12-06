-- The shared look of every menu: colours, rounded corners, buttons, labels and item pictures.
-- Screens are built with these helpers so they all match.
local Icons = require(script.Parent.UIIcons)
local TweenService = game:GetService("TweenService")
local Theme = {
	Inventory = {
		Panel = Color3.fromRGB(28, 32, 39), Card = Color3.fromRGB(35, 40, 48),
		Border = Color3.fromRGB(76, 85, 100), SelectedBorder = Color3.fromRGB(178, 189, 203),
	},
	Catalog = {
		Background = Color3.fromRGB(174, 205, 255), Card = Color3.fromRGB(192, 239, 231),
		Text = Color3.fromRGB(28, 39, 91), Muted = Color3.fromRGB(52, 67, 116),
		Border = Color3.fromRGB(93, 122, 214), Preview = Color3.fromRGB(153, 192, 249),
	},
	Colors = {
		Background = Color3.fromRGB(22, 25, 78), Panel = Color3.fromRGB(54, 48, 133),
		Card = Color3.fromRGB(46, 86, 161), Border = Color3.fromRGB(128, 163, 255),
		Text = Color3.fromRGB(247, 250, 255), Muted = Color3.fromRGB(199, 224, 255),
		Blue = Color3.fromRGB(51, 95, 255), Green = Color3.fromRGB(39, 158, 86),
		Red = Color3.fromRGB(218, 66, 77), Gold = Color3.fromRGB(244, 193, 79),
		Purple = Color3.fromRGB(161, 130, 229), Cyan = Color3.fromRGB(121, 174, 255),
		Selected = Color3.fromRGB(24, 121, 133),
	},
	TileColors = {Color3.fromRGB(171, 220, 255), Color3.fromRGB(209, 186, 255),
		Color3.fromRGB(170, 237, 210), Color3.fromRGB(255, 221, 153), Color3.fromRGB(255, 186, 215)},
	SlotColors = {Color3.fromRGB(40, 102, 179), Color3.fromRGB(113, 66, 174),
		Color3.fromRGB(15, 123, 114), Color3.fromRGB(159, 86, 20), Color3.fromRGB(161, 55, 110)},
}

-- Rounds an element's corners.
function Theme.Corner(object, radius)
	local corner = object:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, radius or 14), object
end

-- Gives an element the standard panel look.
function Theme.Surface(object, color)
	object.BackgroundColor3, object.BackgroundTransparency, object.BorderSizePixel = color or Theme.Colors.Panel, 0, 0
	Theme.Corner(object)
	local stroke = object:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Transparency, stroke.Parent = Theme.Colors.Border, 1, 0.55, object
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	return object
end

-- Makes a panel.
function Theme.Panel(parent, size, position, color)
	local frame = Instance.new("Frame")
	frame.Size, frame.Position, frame.Parent = size, position, parent
	frame.ZIndex = parent:IsA("GuiObject") and parent.ZIndex + 1 or 1
	return Theme.Surface(frame, color)
end

-- Makes a text label.
function Theme.Label(parent, text, size, position, fontSize, color)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency, label.BorderSizePixel, label.Text = 1, 0, text
	label.Size, label.Position, label.Parent = size, position, parent
	label.Font, label.TextSize, label.TextColor3 = Enum.Font.BuilderSansMedium, fontSize or 16, color or Theme.Colors.Text
	label.TextXAlignment, label.TextYAlignment, label.TextWrapped = Enum.TextXAlignment.Left, Enum.TextYAlignment.Center, true
	label.ZIndex = parent:IsA("GuiObject") and parent.ZIndex + 1 or 1
	return label
end

-- Gives a button the standard look and a highlight when the mouse is over it.
function Theme.ButtonStyle(button, color)
	Theme.Surface(button, color or Theme.Colors.Card)
	button.Font, button.TextSize, button.TextColor3 = Enum.Font.BuilderSansBold, 18, Theme.Colors.Text
	button.AutoButtonColor, button.Selectable = true, true
	if not button:GetAttribute("ThemeInteractions") then
		button:SetAttribute("ThemeInteractions", true)
		-- Brightens or dims the button's outline.
		local function focus(active)
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke then TweenService:Create(stroke, TweenInfo.new(0.12), { Transparency = active and 0 or 0.55 }):Play() end
		end
		button.MouseEnter:Connect(function() focus(true) end)
		button.MouseLeave:Connect(function() focus(false) end)
		button.SelectionGained:Connect(function() focus(true) end)
		button.SelectionLost:Connect(function() focus(false) end)
	end
	return button
end

-- Makes a button that runs `action` when pressed.
function Theme.Button(parent, text, size, position, action, color)
	local button = Instance.new("TextButton")
	button.Text, button.Size, button.Position, button.Parent = text, size, position, parent
	button.ZIndex = parent:IsA("GuiObject") and parent.ZIndex + 1 or 1
	Theme.ButtonStyle(button, color)
	if action then button.Activated:Connect(action) end
	return button
end

-- Draws an icon.
function Theme.Icon(parent, name, size, position, color)
	return Icons.Draw(parent, name, size, position, color or Theme.Colors.Text)
end

-- Makes a card in the lighter style used by the lobby pages.
function Theme.CatalogCard(parent, size, position, color)
	local card = Theme.Panel(parent, size, position, color or Theme.Catalog.Card)
	card:FindFirstChildOfClass("UIStroke").Color = Theme.Catalog.Border
	Theme.Corner(card, 14)
	return card
end

-- Makes a text label in the lobby pages' colours.
function Theme.CatalogLabel(parent, text, size, position, fontSize, color)
	return Theme.Label(parent, text, size, position, fontSize, color or Theme.Catalog.Text)
end

-- Shows a small 3D picture of a weapon or item.
function Theme.ItemPreview(parent, itemId, size, position)
	local model = require(game:GetService("ReplicatedStorage").Shared.WeaponModels).Build(itemId, false)
	return Theme.ModelPreview(parent, model, size, position)
end

-- Shows a small 3D picture of a cosmetic on a plain body shape.
function Theme.CosmeticPreview(parent, itemIndex, size, position)
	local Models = require(game:GetService("ReplicatedStorage").Shared.CosmeticModels)
	local model, info = Models.Build(itemIndex, { Mannequin = true })
	return Theme.ModelPreview(parent, model, size, position, info and Models.PreviewDirection(info.Slot))
end

-- Shows a small 3D picture of any model. `direction` is where the camera looks from.
function Theme.ModelPreview(parent, model, size, position, direction)
	if not model then return end
	direction = (direction or Vector3.new(1, 0.45, 0.4)).Unit
	local viewport = Instance.new("ViewportFrame")
	viewport.Size, viewport.Position, viewport.BackgroundTransparency = size, position, 1
	viewport.ClipsDescendants = true
	viewport.ZIndex = parent.ZIndex + 1
	viewport.Ambient, viewport.LightColor = Color3.fromRGB(170, 177, 193), Color3.fromRGB(235, 238, 255)
	viewport.Parent, model.Parent = parent, viewport
	local bounds, extent = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 32
	-- Moves the preview camera so the whole model fits in view.
	local function fit()
        local size = viewport.AbsoluteSize
        local aspect = math.max(0.05, size.X / math.max(1, size.Y))
        local vertical = math.rad(camera.FieldOfView / 2)
        local halfAngle = math.min(vertical, math.atan(math.tan(vertical) * aspect))
        -- Fit a ball around every corner of the model, so it fits even on narrow cards.
        local distance = extent.Magnitude * 0.5 / math.sin(halfAngle) * 1.12
        camera.CFrame = CFrame.lookAt(bounds.Position + direction * distance, bounds.Position)
    end
    viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    fit()
	camera.Parent, viewport.CurrentCamera = viewport, camera
	return viewport
end

-- Makes the red close button in a corner.
function Theme.Close(parent, action)
	local button = Theme.Button(parent, "", UDim2.fromOffset(44, 44), UDim2.new(1, -62, 0, 16), action, Theme.Colors.Red)
	button.Name = "Close"
	Theme.Icon(button, "Close", 28, UDim2.fromOffset(8, 8))
	return button
end

-- Shrinks a screen to fit small displays.
function Theme.Fit(frame, width, height, container)
	local scale = frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = frame
	-- Works out the scale for the current screen size.
	local function resize()
		local size = container.AbsoluteSize
		if size.X > 0 and size.Y > 0 then scale.Scale = math.max(0.1, math.min(1, (size.X - 32) / width, (size.Y - 32) / height)) end
	end
	container:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()
	return scale
end

-- Restyles older screens to match, without changing how they work.
function Theme.Controls(root)
	for _, child in root:GetDescendants() do
		if child:IsA("TextButton") then Theme.ButtonStyle(child)
		elseif child:IsA("TextBox") then
			Theme.Surface(child, Theme.Colors.Background)
			child.Font, child.TextColor3, child.PlaceholderColor3 = Enum.Font.BuilderSansMedium, Theme.Colors.Text, Theme.Colors.Muted
		elseif child:IsA("TextLabel") then child.Font = child.TextSize >= 20 and Enum.Font.BuilderSansBold or Enum.Font.BuilderSansMedium end
	end
end

return Theme
