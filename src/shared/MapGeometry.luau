-- Measures map parts as they really sit in the world, however they were resized, moved or turned in Studio.
local MapGeometry = {}

-- The eight corners of a part, as positions in the world.
function MapGeometry.Corners(part)
	local points = {}
	for _, x in { -0.5, 0.5 } do
		for _, y in { -0.5, 0.5 } do
			for _, z in { -0.5, 0.5 } do
				table.insert(points, part.CFrame:PointToWorldSpace(part.Size * Vector3.new(x, y, z)))
			end
		end
	end
	return points
end

-- The lowest and highest corner of a part. `frame` measures it from another object's point of view.
function MapGeometry.Bounds(part, frame)
	local minimum = Vector3.new(math.huge, math.huge, math.huge)
	local maximum = -minimum
	for _, point in MapGeometry.Corners(part) do
		if frame then point = frame:PointToObjectSpace(point) end
		minimum = Vector3.new(math.min(minimum.X, point.X), math.min(minimum.Y, point.Y), math.min(minimum.Z, point.Z))
		maximum = Vector3.new(math.max(maximum.X, point.X), math.max(maximum.Y, point.Y), math.max(maximum.Z, point.Z))
	end
	return minimum, maximum
end

-- How long a part is along a given direction.
function MapGeometry.Span(part, direction)
	local minimum, maximum = math.huge, -math.huge
	for _, point in MapGeometry.Corners(part) do
		local distance = (point - part.Position):Dot(direction)
		minimum, maximum = math.min(minimum, distance), math.max(maximum, distance)
	end
	return maximum - minimum
end

return MapGeometry
