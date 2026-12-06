-- Blurs the edges of the screen while looking through the sniper scope, leaving the middle sharp.
local Config = require(game:GetService("ReplicatedStorage").Shared.WeaponVisualConfig)
local ScopeBlur = {}
ScopeBlur.__index = ScopeBlur

-- Thin sheets of glass are placed near the camera around the edge of the view. Roblox's blur
-- effect blurs what is behind them. The middle has no glass, so the scene there is shown
-- exactly as it is.
function ScopeBlur.new()
	local model = Instance.new("Model")
	model.Name, model.WorldPivot = "SniperPeripheralBlur", CFrame.new()
	local effect = Instance.new("DepthOfFieldEffect")
	effect.Name, effect.Enabled = "SniperPeripheralFocus", false
	effect.FocusDistance, effect.InFocusRadius = 20, 18.5
	effect.FarIntensity, effect.NearIntensity = 0, 0
	return setmetatable({ Model = model, Effect = effect, Pieces = {} }, ScopeBlur)
end

-- How wide the clear gap is in one strip, so no glass ever covers the lens.
function ScopeBlur.Opening(radius, top, bottom)
	local nearest = top <= 0 and bottom >= 0 and 0 or math.min(math.abs(top), math.abs(bottom))
	return math.sqrt(math.max(0, radius * radius - nearest * nearest))
end

-- Makes the strips of glass, row by row, on each side of the lens.
function ScopeBlur:_build()
	for row = 1, Config.SniperBlurRows do
		for _, side in { -1, 1 } do
			local part = Instance.new("Part")
			part.Name, part.Size = "PeripheralGlass", Vector3.one * 0.1
			part.Material, part.Color, part.Transparency = Enum.Material.Glass, Color3.new(1, 1, 1), 0.98
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
			part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			-- A mesh is used because ordinary parts cannot be made thin enough for these strips.
			local mesh = Instance.new("BlockMesh")
			mesh.Parent, part.Parent = part, self.Model
			table.insert(self.Pieces, { Part = part, Mesh = mesh, Row = row, Side = side })
		end
	end
end

-- Runs every frame while scoped: lines the glass up with the camera and sets the amount of blur.
function ScopeBlur:Update(camera, blend, diameter, centerOffset)
	if blend <= 0 then
		self.Effect.Enabled, self.Effect.Parent, self.Model.Parent = false, nil, nil
		return
	end
	if #self.Pieces == 0 then self:_build() end
	self.Effect.Parent, self.Model.Parent = camera, camera
	self.Effect.Enabled, self.Effect.NearIntensity = true, Config.SniperBlurIntensity * blend
	local view = camera.ViewportSize
	local depth = math.max(Config.SniperBlurDepth, math.abs(camera.NearPlaneZ) + 0.1)
	local pixelsToStuds = 2 * depth * math.tan(math.rad(camera.FieldOfView / 2)) / math.max(1, view.Y)
	local radius, rowHeight = diameter / 2 + 2, view.Y / Config.SniperBlurRows
	-- Move the glass first, then the strips, so their saved positions stay correct.
	self.Model:PivotTo(camera.CFrame)
	local layout = self._layout
	if layout and layout.X == view.X and layout.Y == view.Y and layout.Depth == depth
		and math.abs(layout.Fov - camera.FieldOfView) < 0.001
		and math.abs(layout.Offset - centerOffset) < 0.01 and layout.Diameter == diameter then return end
	self._layout = { X = view.X, Y = view.Y, Depth = depth, Fov = camera.FieldOfView, Offset = centerOffset, Diameter = diameter }
	for _, piece in self.Pieces do
		local top = (piece.Row - 1) * rowHeight - view.Y / 2 - centerOffset
		local halfOpening = ScopeBlur.Opening(radius, top, top + rowHeight)
		local width = math.max(0, view.X / 2 - halfOpening)
		local x = piece.Side * (halfOpening + width / 2)
		local y = (piece.Row - 0.5) * rowHeight - view.Y / 2
		piece.Part.CFrame = camera.CFrame * CFrame.new(x * pixelsToStuds, -y * pixelsToStuds, -depth)
		piece.Mesh.Scale = Vector3.new(width * pixelsToStuds, rowHeight * pixelsToStuds, 0.005) / 0.1
	end
end

-- Removes the blur.
function ScopeBlur:Destroy()
	self.Effect:Destroy()
	self.Model:Destroy()
end

return ScopeBlur
