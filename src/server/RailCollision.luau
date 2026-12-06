-- Makes the handrails on the city map solid, from a saved list of shapes.
local Data = require(script.Parent.RailCollisionData)
local Rails = {}

-- Creates the invisible rail parts, if they have not been made already.
function Rails.Build(model, variant, transform, scale)
	local existing = model:FindFirstChild("RailCollision")
	if existing and existing:GetAttribute("Version") == 3 then return end
	if existing then existing:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "RailCollision", model
	folder:SetAttribute("Version", 3)
	for _, row in Data[variant] do
		local size, cf = row[2], row[3]
		local part = Instance.new("Part")
		part.Name = "RailSegment"
		part.Size = Vector3.new(size[1], size[2], size[3]) * scale
		part.CFrame = transform(CFrame.fromMatrix(Vector3.new(cf[1], cf[2], cf[3]),
			Vector3.new(cf[4], cf[7], cf[10]), Vector3.new(cf[5], cf[8], cf[11]), Vector3.new(cf[6], cf[9], cf[12])))
		part.Anchored, part.Transparency, part.CastShadow = true, 1, false
		part.CanCollide, part.CanQuery, part.CanTouch = true, true, false
		part:SetAttribute("StairRailCollider", true)
		part:SetAttribute("ExtractionStairRail", row[1]:find("Extraction stair rail", 1, true) ~= nil)
		part.Parent = folder
		local axes = {part.CFrame.RightVector, part.CFrame.UpVector, -part.CFrame.LookVector}
		local dimensions = {part.Size.X, part.Size.Y, part.Size.Z}
		local longest = 1
		for index = 2, 3 do if dimensions[index] > dimensions[longest] then longest = index end end
		local along = axes[longest]
		if math.abs(along.Y) < 0.85 and dimensions[longest] > 0.5 * scale then
			local guard = Instance.new("Part")
			local frame = CFrame.lookAt(part.Position, part.Position + along)
			local height = 3.8 * scale / math.max(0.5, frame.UpVector.Y)
			guard.Name = "UnderRailGuard"
			guard.Size, guard.CFrame = Vector3.new(0.22 * scale, height, dimensions[longest]), frame - Vector3.yAxis * (1.8 * scale)
			guard.Anchored, guard.Transparency, guard.CastShadow = true, 1, false
			guard.CanCollide, guard.CanQuery, guard.CanTouch = true, true, false
			guard:SetAttribute("UnderRailGuard", true)
			guard.Parent = folder
		end
	end
end

return Rails
