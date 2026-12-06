-- Picks where chests go on the city map: some inside buildings, the rest outside.
local Workspace = game:GetService("Workspace")
local Geometry = require(game:GetService("ReplicatedStorage").Shared.MapGeometry)
local Loot = {}
local random = Random.new()

-- Finds the eligible floors once before placing a batch of chests.
function Loot.CollectFloors(arena)
	local floors = { Indoor = {}, Outdoor = {} }
	for _, part in arena.Model:GetDescendants() do
		if not part:IsA("BasePart") or not part.CanCollide or not part:GetAttribute("CityWalkable") then continue end
		local name = part.Name:lower()
		local room = name:find(" | ground slab", 1, true) or name:find(" | floor main room", 1, true)
		local floorList = room and floors.Indoor or name == "arena ground" and floors.Outdoor
		if not floorList then continue end
		local low, high = Geometry.Bounds(part)
		if high.X - low.X > 6 and high.Z - low.Z > 6 then table.insert(floorList, { Low = low, High = high }) end
	end
	return floors
end

-- Returns one clear spot for a chest on one of the selected floors.
function Loot.Position(arena, occupied, indoors, cachedFloors)
	local byLocation = cachedFloors or Loot.CollectFloors(arena)
	local floors = indoors and byLocation.Indoor or byLocation.Outdoor
	if #floors == 0 then return nil end
	for _ = 1, 600 do
		local floor = floors[random:NextInteger(1, #floors)]
		local low, high = floor.Low, floor.High
		local candidate = Vector3.new(random:NextNumber(low.X + 3, high.X - 3), high.Y, random:NextNumber(low.Z + 3, high.Z - 3))
		if not indoors and (candidate - arena.Center).Magnitude > arena.Radius - 8 then continue end
		local position = arena.GroundNear(candidate)
		if not position or math.abs(position.Y - high.Y) > 0.6 then continue end
		local clear = true
		for _, other in occupied do if (position - other).Magnitude < 9 then clear = false; break end end
		for _, spawn in arena.Spawns do if (position - spawn.Position).Magnitude < 12 then clear = false; break end end
		-- An outdoor spot must have open sky above it. The arena's invisible ceiling does not count.
		if clear and not indoors then
			local hit = Workspace:Raycast(position + Vector3.yAxis * 0.2, Vector3.yAxis * 90, arena.SolidParams)
			if hit and hit.Instance.Name ~= "Arena sealed ceiling" then clear = false end
		end
		if clear and arena.IsClear(position, 3) then return position end
	end
	return nil
end

return Loot
