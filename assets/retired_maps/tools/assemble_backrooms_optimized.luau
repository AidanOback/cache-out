-- Run once in Studio edit mode through the Command Bar. No runtime loader.
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local package = script.Parent

return function(imported: Model)
	assert(not RunService:IsRunning(), "Stop the playtest before assembling the map.")
	assert(imported and imported:IsA("Model"), "Select the imported Backrooms_Optimized model.")
	assert(not imported:FindFirstChild("FittedCollision"), "This model is already assembled.")
	local data = HttpService:JSONDecode(package.Geometry.Value)
	local meshes = {}
	for _, object in imported:GetDescendants() do
		if object:IsA("MeshPart") then
			assert(not meshes[object.Name], "Duplicate imported mesh name: " .. object.Name)
			meshes[object.Name] = object
		end
	end
	local alignment: CFrame? = nil
	for _, chunk in data.chunks do
		local mesh = assert(meshes[chunk.name], "Missing imported chunk: " .. chunk.name)
		local expectedSize = Vector3.new(table.unpack(chunk.size))
		assert((mesh.Size - expectedSize).Magnitude < 0.05, "Import at one Blender unit per stud; size mismatch: " .. chunk.name)
		local expectedFrame = CFrame.new(table.unpack(chunk.center))
		local transform = mesh.CFrame * expectedFrame:Inverse()
		alignment = alignment or transform
		local difference = alignment:ToObjectSpace(transform)
		local _, angle = difference:ToAxisAngle()
		assert(difference.Position.Magnitude < 0.05 and math.abs(angle) < 0.001, "The imported chunks have inconsistent transforms: " .. chunk.name)
	end
	assert(alignment, "No visual chunks found.")
	for _, cone in data.cones do
		assert(meshes[cone.template], "Missing collision template: " .. cone.template)
	end

	ChangeHistoryService:SetWaypoint("Before Backrooms collision assembly")
	local collision = Instance.new("Model")
	collision.Name = "FittedCollision"
	collision.ModelStreamingMode = Enum.ModelStreamingMode.Nonatomic
	local function configure(part: BasePart, name: string, size, cf)
		part.Name = name
		part.Anchored = true
		part.Size = Vector3.new(table.unpack(size))
		part.CFrame = alignment * CFrame.new(table.unpack(cf))
		part.Transparency = 1
		part.CanCollide = true
		part.CanQuery = true
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = collision
	end
	local success, problem = pcall(function()
		for _, box in data.boxes do
			local part = Instance.new("Part")
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			configure(part, box.name, box.size, box.cf)
		end
		for _, cone in data.cones do
			local part = meshes[cone.template]:Clone()
			part:ClearAllChildren()
			part.CollisionFidelity = Enum.CollisionFidelity.Hull
			configure(part, cone.name, cone.size, cone.cf)
		end
	end)
	if not success then
		collision:Destroy()
		error(problem)
	end
	-- Commit only after every fitted collider was constructed successfully.
	for _, chunk in data.chunks do
		local mesh = meshes[chunk.name]
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanTouch = false
		mesh.CanQuery = false
		mesh.CollisionFidelity = Enum.CollisionFidelity.Box
		mesh.RenderFidelity = Enum.RenderFidelity.Automatic
	end
	local templates = Instance.new("Folder")
	templates.Name = "ImportedCollisionTemplates"
	templates.Parent = package
	for name, mesh in meshes do
		if string.sub(name, 1, 3) == "CO_" then mesh.Parent = templates end
	end
	collision.Parent = imported
	imported.Name = "Backrooms_Optimized"
	imported.ModelStreamingMode = Enum.ModelStreamingMode.Nonatomic
	package.Parent = game:GetService("ServerStorage")
	ChangeHistoryService:SetWaypoint("Backrooms assembled")
	print(string.format("Backrooms ready: %d visual chunks, %d box colliders, %d convex colliders. Save the place; no runtime assembly is needed.", #data.chunks, #data.boxes, #data.cones))
	return imported
end
