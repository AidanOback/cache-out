-- Draws the thin coloured line around the extraction zone.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").Shared
local Geometry = require(Shared.MapGeometry)
local Config = require(Shared.GreyboxConfig)
local ExtractionBorder = {}

-- Draws a round border from many short straight pieces.
function ExtractionBorder.Ring(frame, inner, outer, parent)
	local border = Instance.new("Model")
	border.Name, border.Parent = "ExtractionBorder", parent
	for _, radius in { inner + Config.BorderWidth / 2, outer - Config.BorderWidth / 2 } do
		for index = 0, 95 do
			local a, b = index / 96 * math.pi * 2, (index + 1) / 96 * math.pi * 2
			local start = frame:PointToWorldSpace(Vector3.new(math.cos(a) * radius, Config.BorderLift, math.sin(a) * radius))
			local finish = frame:PointToWorldSpace(Vector3.new(math.cos(b) * radius, Config.BorderLift, math.sin(b) * radius))
			local edge = Instance.new("Part")
			edge.Name, edge.Anchored, edge.CanCollide, edge.CanQuery, edge.CanTouch = "RedBorder", true, false, false, false
			edge.Size, edge.CFrame = Vector3.new(Config.BorderWidth, Config.BorderWidth, (finish - start).Magnitude), CFrame.lookAt((start + finish) / 2, finish)
			edge.Color, edge.Material, edge.CastShadow, edge.Parent = Config.BorderColor, Enum.Material.Neon, false, border
		end
	end
	return border
end

-- Draws a border that follows the real edge of the zone's floor, whatever its shape.
function ExtractionBorder.Build(surface, parent)
	local border = Instance.new("Model")
	border.Name, border.Parent = "ExtractionBorder", parent
	local minimum, maximum = Geometry.Bounds(surface)
	local center = Vector3.new(surface.Position.X, maximum.Y, surface.Position.Z)
	local radius = (maximum - minimum).Magnitude / 2 + 1
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { surface }
	params.RespectCanCollide = true
	-- Finds the floor under a point, or nothing if the point is off the edge.
	local function onFloor(point)
		local hit = Workspace:Raycast(Vector3.new(point.X, maximum.Y + 1, point.Z),
			-Vector3.yAxis * (maximum.Y - minimum.Y + 2), params)
		return hit and hit.Instance == surface and hit.Normal and hit.Normal.Y > 0.9 and hit.Position
	end
	local points = {}
	-- Follow the real outline of the floor, including the castle's curved edge and decks that
	-- sit at an angle, without adding another filled floor on top.
	for index = 0, 95 do
		local angle = index / 96 * math.pi * 2
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local low, high = 0, radius
		for _ = 1, 12 do
			local middle = (low + high) / 2
			if onFloor(center + direction * middle) then low = middle else high = middle end
		end
		local position = onFloor(center + direction * math.max(0, low - Config.BorderWidth / 2))
		if position then table.insert(points, position + Vector3.yAxis * Config.BorderLift) end
	end
	if #points < 3 then warn("Extraction floor border could not trace " .. surface.Name); return border end
	for index, start in points do
		local finish = points[index % #points + 1]
		local length = (finish - start).Magnitude
		if length < 0.001 then continue end
		local edge = Instance.new("Part")
		edge.Name, edge.Anchored, edge.CanCollide, edge.CanTouch, edge.CanQuery = "RedBorder", true, false, false, false
		edge.Size, edge.CFrame = Vector3.new(Config.BorderWidth, Config.BorderWidth, length), CFrame.lookAt((start + finish) / 2, finish)
		edge.Color, edge.Material, edge.CastShadow, edge.Parent = Config.BorderColor, Enum.Material.Neon, false, border
	end
	return border
end
return ExtractionBorder
