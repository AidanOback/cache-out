-- Builds the invisible walls and floors for the city map from a saved list of boxes.
-- The detailed city model is only for looks. These simple shapes are what players bump into.
local Data = require(script.Parent.CityCollisionData)
local Registry = require(script.Parent.MapRegistry)
local City = {}

-- Works out which way three marker points are facing.
local function basis(points)
	local right = (points[2] - points[1]).Unit
	local back = right:Cross(points[3] - points[1]).Unit
	return CFrame.fromMatrix(points[1], right, back:Cross(right).Unit, back)
end

-- Works out how the city model was moved, turned and resized when it was imported.
function City.Transform(model)
	local source, target = {}, {}
	for index, anchor in Data.Anchors do
		local part = assert(Registry.FindPart(model, anchor.Name), "Optimized city missing " .. anchor.Name)
		source[index], target[index] = anchor.Position, part.Position
	end
	local scale = (target[2] - target[1]).Magnitude / (source[2] - source[1]).Magnitude
	local other = (target[3] - target[1]).Magnitude / (source[3] - source[1]).Magnitude
	assert(scale > 0.01 and math.abs(other / scale - 1) < 0.005, "Optimized city must use a uniform import scale.")
	local sourceBasis, targetBasis = basis(source), basis(target)
	return function(cf)
		local localFrame = sourceBasis:ToObjectSpace(cf)
		return targetBasis * CFrame.fromMatrix(localFrame.Position * scale, localFrame.RightVector, localFrame.UpVector, -localFrame.LookVector)
	end, scale
end

-- Makes a part invisible and solid.
local function configure(part)
	part.Anchored, part.Transparency, part.CastShadow = true, 1, false
	part.CanCollide, part.CanQuery, part.CanTouch = true, true, false
	part:SetAttribute("CityCollider", true)
	local name = part.Name:lower()
	local walkable = name:find("floor") or name:find("ground") or name:find("slab") or name:find("tread")
		or name:find("step") or name:find("landing") or name:find("circulation") or name:find("strip")
		or name:find("pavement") or name:find("sidewalk") or name:find("plaza") or name == "capture plate"
	part:SetAttribute("CityWalkable", (walkable and true or false) and not name:find("roof") and not name:find("ceiling"))
end

-- Creates all the collision parts for the city, if they have not been made already.
function City.Prepare(model)
	local transform, scale = City.Transform(model)
	local collision = model:FindFirstChild("_City1Collision", true)
	if not collision then
		collision = Instance.new("Folder")
		collision.Name = "_City1Collision"
		for _, row in Data.Boxes do
			if require(script.Parent.CityDetailData).Removed[row[1]] then continue end
			local part, size, cf = Instance.new("Part"), row[2], row[3]
			part.Name, part.Size = row[1], Vector3.new(size[1], size[2], size[3]) * scale
			part.CFrame = transform(CFrame.fromMatrix(Vector3.new(cf[1], cf[2], cf[3]),
				Vector3.new(cf[4], cf[7], cf[10]), Vector3.new(cf[5], cf[8], cf[11]), Vector3.new(cf[6], cf[9], cf[12])))
			part.Parent = collision
		end
		for _, disk in {{"Arena ground", 160, -4, 0}, {"Central plaza", 58, -0.65, 0.65},
			{"Arena sealed ceiling", 158.7, 110, 110.45}, {"Capture plate", 10, 0.65, 0.77}} do
			local part = Instance.new("Part")
			part.Name, part.Shape = disk[1], Enum.PartType.Cylinder
			part.Size = Vector3.new(disk[4] - disk[3], disk[2] * 2, disk[2] * 2) * scale
			part.CFrame = transform(CFrame.new(0, (disk[3] + disk[4]) / 2, 0) * CFrame.Angles(0, 0, math.pi / 2))
			part.Parent = collision
		end
		collision.Parent = model
	end
	local landingIndex = 0
	for _, part in collision:GetDescendants() do
		if not part:IsA("BasePart") or part.Parent ~= collision then continue end
		if require(script.Parent.CityDetailData).Removed[part.Name] then part:Destroy(); continue end
		configure(part)
		if part.Name:find("Blue glazing", 1, true) then
			part:SetAttribute("BreakableGlass", true)
			part:SetAttribute("CityScale", scale)
			require(script.Parent.BreakableGlass).Restore(part)
		end
		if part.Name:match("^Extraction ring floor") or part.Name:match("^Extraction arrival landing") or part.Name:match("^CityExtractionLanding") then
			part:SetAttribute("CityExtractionFloor", true)
		end
		if part.Name:match("^Extraction arrival landing") then
			landingIndex += 1
			part.Name = "CityExtractionLanding" .. landingIndex
		end
	end
	require(script.Parent.RailCollision).Build(model, "City", transform, scale)
	require(script.Parent.CityCrane).Build(model, transform, scale)
	require(script.Parent.CityDetails).Prepare(model, transform, scale)
	for _, part in model:GetDescendants() do
		if not part:IsA("MeshPart") or part:IsDescendantOf(collision) then continue end
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		if part.Name:match("^CITY SKYLINE") then part.CastShadow = false end
		if part.Name:match("^SPAWN P%d PAD%d") or Registry.Name(part.Name):match("^CITY GAMEPLAY .+ READY$") then
			part.Transparency, part.CastShadow = 1, false
		elseif part.Name:find("GLASS ARENA", 1, true) then
			part.Material, part.Transparency, part.CastShadow = Enum.Material.Glass, 0.945, false
		elseif part.Name:find("GLASS EXTRACT", 1, true) then
			part.Material, part.Transparency, part.CastShadow = Enum.Material.Glass, 0.75, false
		end
	end
	model:SetAttribute("City1Optimized", true)
	model:SetAttribute("City1CollisionSetup", true)
	model:SetAttribute("CityGlassVersion", Registry.CityVersion(model))
	if Registry.CityVersion(model) ~= "SpacedCity" then
		warn("Import assets/city1_spaced.fbx for separated exterior buildings and cleared street-prop intersections.")
	end
	return collision
end

return City
