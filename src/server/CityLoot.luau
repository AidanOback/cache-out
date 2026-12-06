-- Picks where chests go on the city map: some inside buildings, the rest outside.
local Workspace = game:GetService("Workspace")
local Geometry = require(game:GetService("ReplicatedStorage").Shared.MapGeometry)
local Loot = {}
local random = Random.new()

-- Returns one clear spot for a chest. `indoors` chooses a spot inside or outside.
function Loot.Position(arena, occupied, indoors)
	local floors = {}
	for _, part in arena.Model:GetDescendants() do
		if not part:IsA("BasePart") or not part.CanCollide or not part:GetAttribute("CityWalkable") then continue end
		local name = part.Name:lower()
		local room = name:find(" | ground slab", 1, true) or name:find(" | floor main room", 1, true)
		if indoors and room or not indoors and name == "arena ground" then table.insert(floors, part) end
	end
	for _ = 1, 600 do
		if #floors == 0 then return nil end
		local floor = floors[random:NextInteger(1, #floors)]
		local low, high = Geometry.Bounds(floor)
		if high.X - low.X < 6 or high.Z - low.Z < 6 then continue end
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
