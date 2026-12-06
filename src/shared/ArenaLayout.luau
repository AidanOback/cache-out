-- Works out the round play area of a map (where its middle is and how wide it is)
-- from where the four spawn pads sit.
local ArenaLayout = {}

-- Finds the middle of the four spawn pads and the size of the circle the arena fits in.
function ArenaLayout.FromSpawns(positions, spawnRadiusFraction)
	assert(#positions == 4, "Forest 2 requires four spawn positions")
	local x, y, z = 0, 0, 0
	for _, position in positions do x += position.X; y += position.Y; z += position.Z end
	local center = Vector3.new(x / 4, y / 4, z / 4)
	local shortest = math.huge
	for _, position in positions do
		local dx, dz = position.X - center.X, position.Z - center.Z
		shortest = math.min(shortest, math.sqrt(dx * dx + dz * dz))
	end
	assert(shortest > 0 and spawnRadiusFraction > 0, "Invalid arena spawn layout")
	return { Center = center, Radius = shortest / spawnRadiusFraction }
end

-- True if a position is inside the arena circle. `margin` makes the circle a little smaller.
function ArenaLayout.Contains(layout, position, margin)
	local dx, dz = position.X - layout.Center.X, position.Z - layout.Center.Z
	local radius = layout.Radius - (margin or 0)
	return radius > 0 and dx * dx + dz * dz <= radius * radius
end

-- Turns a position in the world into a spot on the round minimap, rotated so that
-- "up" on the map is the way the player is facing.
function ArenaLayout.MapOffset(position, center, forward, worldSize, edgeRadius)
	local length = math.sqrt(forward.X * forward.X + forward.Z * forward.Z)
	local fx, fz = 0, -1
	if length > 0.001 then fx, fz = forward.X / length, forward.Z / length end
	local dx, dz = position.X - center.X, position.Z - center.Z
	local x = (-fz * dx + fx * dz) / worldSize
	local y = -(fx * dx + fz * dz) / worldSize
	local distance = math.sqrt(x * x + y * y)
	if distance > edgeRadius then x *= edgeRadius / distance; y *= edgeRadius / distance end
	return Vector2.new(x, y)
end

return ArenaLayout
