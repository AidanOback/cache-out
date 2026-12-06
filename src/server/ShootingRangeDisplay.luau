-- The tables of weapons at the shooting range that players can pick up to practise with.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.ShootingRangeConfig)
local Weapons = require(Shared.WeaponConfig)
local Items = require(Shared.ItemConfig)
local Models = require(Shared.WeaponModels)
local Geometry = require(Shared.MapGeometry)
local Registry = require(script.Parent.MapRegistry)
local Workspace = game:GetService("Workspace")
local Display = {}

-- Makes one simple part.
local function part(parent, name, size, cf, color)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Anchored, p.TopSurface, p.BottomSurface = true, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material, p.Parent = Enum.Material.Metal, parent
	return p
end

-- Puts a floating name label above a part.
local function label(p, text, distance)
	local gui = Instance.new("BillboardGui")
	gui.Size, gui.StudsOffset = UDim2.fromOffset(180, 36), Vector3.new(0, 1.5, 0)
	gui.AlwaysOnTop, gui.MaxDistance, gui.Parent = false, distance or 24, p
	local textLabel = Instance.new("TextLabel")
	textLabel.Size, textLabel.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	textLabel.Font, textLabel.TextSize, textLabel.Text = Enum.Font.GothamBold, 13, text
	textLabel.TextColor3, textLabel.TextStrokeTransparency = Color3.fromRGB(217, 233, 232), 0.4
	textLabel.Parent = gui
end

-- Measures the range model: where its floor, entrance and lanes are.
function Display.Layout(rangeModel)
	local foundation = Registry.FindPart(rangeModel, Config.New.Foundation)
	local entrance = Registry.FindPart(rangeModel, Config.New.Entrance)
	if foundation and entrance then
		if not Registry.FindPart(rangeModel, Config.New.Floor2) or not Registry.FindPart(rangeModel, Config.New.Floor3) then return nil end
		local low, high = Geometry.Bounds(foundation)
		local center = Vector3.new((low.X + high.X) / 2, high.Y, (low.Z + high.Z) / 2)
		local inward = Vector3.new(center.X - entrance.Position.X, 0, center.Z - entrance.Position.Z)
		if inward.Magnitude < 1 then return nil end
		local frame = CFrame.lookAt(center, center + inward)
		local radius = Geometry.Span(foundation, frame.RightVector) / 2
		local scale = radius / Config.New.SourceRadius
		local _, entryHigh = Geometry.Bounds(entrance, frame)
		return {New = true, Frame = frame, Scale = scale, Width = scale, Depth = scale, Radius = radius,
			Height = Config.New.SourceHeight * scale, Entrance = entrance, EntryZ = entryHigh.Z,
			DisplayFrame = frame * CFrame.new(28 * scale, 0, 112 * scale)}
	end
	local front = Registry.FindPart(rangeModel, Config.FrontFloor)
	local back = Registry.FindPart(rangeModel, Config.BackFloor)
	local forwardFloor = Registry.FindPart(rangeModel, Config.ForwardFloor)
	if not front or not back or not forwardFloor then return nil end
	local offset = forwardFloor.Position - front.Position
	local forward = Vector3.new(offset.X, 0, offset.Z)
	if forward.Magnitude < 1 then return nil end
	forward = forward.Unit
	local _, top = Geometry.Bounds(front)
	local midpoint = (front.Position + back.Position) / 2
	local frame = CFrame.lookAt(Vector3.new(midpoint.X, top.Y, midpoint.Z), Vector3.new(midpoint.X, top.Y, midpoint.Z) + forward)
	local width = Geometry.Span(front, frame.RightVector) * 6 / Config.SourceWidth
	local depth = Geometry.Span(front, forward) * 7 / Config.SourceDepth
	return { Frame = frame, Width = width, Depth = depth, Scale = math.min(width, depth),
		DisplayFrame = frame * CFrame.new(0, 0, 380 * depth) }
end

-- The list of weapons to put out, in display order.
function Display.WeaponIds()
	local ids, seen = {}, {}
	for _, id in Config.WeaponOrder do
		if id ~= "Fist" and (Weapons.Weapons[id] or Weapons.Melee[id]) then table.insert(ids, id); seen[id] = true end
	end
	local extra = {}
	for _, group in { Weapons.Weapons, Weapons.Melee } do
		for id in group do if id ~= "Fist" and not seen[id] then table.insert(extra, id) end end
	end
	table.sort(extra)
	for _, id in extra do table.insert(ids, id) end
	return ids
end

-- Makes a glowing floor pad with a label.
function Display.Pad(parent, name, cf, width, depth, text)
	local pad = part(parent, name, Vector3.new(width, 0.18, depth), cf, Color3.fromRGB(58, 112, 120))
	pad.Material, pad.CanCollide = Enum.Material.Neon, false
	label(pad, text, 65)
	return pad
end

-- Lays the weapons out in rows for players to pick up.
function Display.BuildWeapons(layout, parent)
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "ShootingRangeWeapons", Workspace
	local registered = {}
	for index, id in Display.WeaponIds() do
		local column, row = (index - 1) % Config.Columns, math.floor((index - 1) / Config.Columns)
		local x = (column - (Config.Columns - 1) / 2) * Config.ColumnSpacing * layout.Width
		local z = (Config.FirstRowBehindLine + row * Config.RowSpacing) * layout.Depth
		local height = Config.TableHeight * layout.Scale
		local cf = (layout.DisplayFrame or layout.Frame) * CFrame.new(x, height, z)
		local top = part(parent, "WeaponStand", Vector3.new(3.15 * layout.Width, 0.15, 1.9 * layout.Depth), cf, Color3.fromRGB(43, 49, 50))
		part(parent, "StandLeg", Vector3.new(0.25, height, 0.25), cf * CFrame.new(0, -height / 2, 0), Color3.fromRGB(57, 65, 65))
		local hitbox = part(folder, id .. "Display", Vector3.new(2.8 * layout.Width, 0.9 * layout.Scale, 1.6 * layout.Depth),
			cf * CFrame.new(0, 0.5 * layout.Scale, 0), Items.Items[id].Color)
		hitbox.Transparency, hitbox.CanCollide, hitbox.CanTouch = 1, false, false
		hitbox:SetAttribute("ItemId", id)
		hitbox:SetAttribute("RangeDisplay", true)
		local rarity = Items.EquipmentRarities[Items.Items[id].Rarity]
		Models.AddGroundBase(hitbox, rarity.GroundColor, Vector3.new(top.Size.X - 0.12, 0, top.Size.Z - 0.12), cf * CFrame.new(0, 0.11, 0))
		local model = Models.Build(id, false)
		if model then
			local _, size = model:GetBoundingBox()
			model:ScaleTo(2.4 * layout.Scale / math.max(size.X, size.Y, size.Z))
			model:PivotTo(cf * CFrame.Angles(0, math.pi / 2, math.pi / 2))
			local bottom = math.huge
			for _, mesh in model:GetChildren() do
				if mesh:IsA("BasePart") then local low = Geometry.Bounds(mesh); bottom = math.min(bottom, low.Y) end
			end
			model:PivotTo(model:GetPivot() + Vector3.yAxis * (top.Position.Y + 0.15 - bottom))
			model.Parent = hitbox
		end
		registered[hitbox] = id
	end
	return folder, registered
end

return Display
