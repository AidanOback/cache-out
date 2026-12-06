-- Makes the crane on the city map climbable and gives its arm solid floors.
local Crane = {}

-- Positions measured from the crane in the original city model.
local CENTER = Vector3.new(-118, 0, 57)
local BASE_TOP = 2.6

-- Adds the climbing frames and platforms to the crane.
function Crane.Build(model, transform, scale)
	local existing = model:FindFirstChild("CraneClimbing")
	if existing and existing:GetAttribute("Version") == 3 then return end
	if existing then existing:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "CraneClimbing", model
	folder:SetAttribute("Version", 3)
	-- Roblox climbing frames must be 2 by 2 studs thick and an even length. They keep that
	-- thickness whatever size the city was imported at, and line up with the crane's tower.
	local total = math.ceil((94.5 - BASE_TOP) * scale / 2) * 2 + 2
	local width = 6.2 * scale
	local columns = math.max(1, math.ceil(width / 2))
	for _, face in {Vector3.zAxis, -Vector3.zAxis, Vector3.xAxis, -Vector3.xAxis} do
		for column = 1, columns do
			local tangent = face:Cross(Vector3.yAxis)
			local across = columns == 1 and 0 or (-width / 2 + 1 + (column - 1) * (width - 2) / (columns - 1)) / scale
			-- The frame's outer face meets the tower, so it looks like the player is climbing the crane itself.
			local bottom = transform(CFrame.new(CENTER + Vector3.yAxis * BASE_TOP + face * (3.1 - 1 / scale) + tangent * across)).Position
			local orientation = transform(CFrame.new())
			local offset = 0
			while offset < total do
				local length = math.min(512, total - offset)
				local truss = Instance.new("TrussPart")
				truss.Name, truss.Size = "CraneLadder", Vector3.new(2, length, 2)
				truss.CFrame = CFrame.fromMatrix(bottom + orientation.UpVector * (offset + length / 2), orientation.RightVector, orientation.UpVector, -orientation.LookVector)
				truss.Anchored, truss.CanCollide, truss.CanQuery, truss.CanTouch = true, true, true, true
				truss.Transparency, truss.CastShadow = 1, false
				truss.Material, truss.Color = Enum.Material.Metal, Color3.fromRGB(220, 165, 52)
				truss.Parent = folder
				offset += length
			end
		end
	end
	-- Makes one invisible solid part of the crane.
	local function support(name, size, frame, shape)
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame = name, size * scale, transform(frame)
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, true, true, false
		part.Transparency, part.CastShadow = 1, false
		if shape then part.Shape = shape end
		part.Parent = folder
	end
	-- Hold up the round turning platform without blocking the climb at the tower's corners.
	support("CraneTurntable", Vector3.new(2, 1.7, 2), CFrame.new(CENTER + Vector3.new(0, 88, 0)))
	-- Makes the floor of the crane's arm, in two pieces with a gap for the climb.
	local function boom(name, y, z, height, depth)
		-- A gap is left so someone climbing any side of the tower can get on top.
		-- One solid floor here would stop their head as they climb.
		for _, span in {{-134, -123.6}, {-112.4, -80}} do
			support(name, Vector3.new(span[2] - span[1], height, depth), CFrame.new((span[1] + span[2]) / 2, y, z))
		end
	end
	boom("CraneTopWalkway", 94.23, 57, 0.18, 4.64)
	for _, y in {89, 94} do
		for _, z in {55, 59} do boom("CraneBoomChord", y, z, 0.64, 0.64) end
	end
end

return Crane
