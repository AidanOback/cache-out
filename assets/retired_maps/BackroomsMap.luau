-- Recover gameplay markers from authored geometry; FBX empties are not BaseParts.
local Registry = require(script.Parent.MapRegistry)
local Data = require(script.Parent.BackroomsRuntimeData)
local Config = require(game:GetService("ReplicatedStorage").Shared.MapConfig)
local Backrooms = {}

local function basis(points)
	local right = (points[2] - points[1]).Unit
	local back = right:Cross(points[3] - points[1]).Unit
	return CFrame.fromMatrix(points[1], right, back:Cross(right).Unit, back)
end

function Backrooms.Prepare(map, definition, prepare)
	-- Index once; repeated descendant searches otherwise rescan thousands of props
	-- for every chunk and again when a prepared map is reused.
	local exact, normalized = {}, {}
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") then
			exact[part.Name] = exact[part.Name] or part
			local name = Registry.Name(part.Name)
			normalized[name] = normalized[name] or part
		end
	end
	local function find(name) return exact[name] or normalized[name] end
	local optimized = find(Data.OptimizedChunks[1].name) ~= nil
	local anchors = optimized and Data.OptimizedChunks or Data.OriginalAnchors
	local calibration = optimized and Data.OptimizedCalibration or anchors
	local source, target = {}, {}
	for i = 1, 3 do
		local row = calibration[i]
		source[i] = Vector3.new(table.unpack(row.center or row.Position))
		target[i] = assert(find(row.name or row.Name), "Missing Backrooms calibration geometry").Position
	end
	local scale = (target[2] - target[1]).Magnitude / (source[2] - source[1]).Magnitude
	assert(scale > 0.001, "Invalid Backrooms import scale")
	local sourceBasis, targetBasis = basis(source), basis(target)
	local function transform(position)
		return targetBasis * CFrame.new(sourceBasis:PointToObjectSpace(position) * scale)
	end
	local required = optimized and {} or table.clone(Data.OriginalRequired)
	for _, row in anchors do
		local part = assert(find(row.name or row.Name), "Missing Backrooms visual geometry")
		local position = Vector3.new(table.unpack(row.center or row.Position))
		local size = Vector3.new(table.unpack(row.size or row.Size)) * scale
		assert((transform(position).Position - part.Position).Magnitude < .1 * scale, "Backrooms geometry is not uniformly aligned")
		assert((size - part.Size).Magnitude < .1 * scale, "Backrooms geometry is not uniformly scaled")
		if optimized then table.insert(required, row.name) end
	end
	local old = map:FindFirstChild("_BackroomsGameplayMarkers")
	if old then old:Destroy() end
	local markers = Instance.new("Folder")
	markers.Name = "_BackroomsGameplayMarkers"
	local oriented = targetBasis * sourceBasis:ToObjectSpace(CFrame.new())
	local rotation = CFrame.fromMatrix(Vector3.zero, oriented.RightVector, oriented.UpVector, -oriented.LookVector)
	local function marker(name, position, size)
		local p = Instance.new("Part")
		p.Name, p.Size = name, size * scale
		p.CFrame = CFrame.new(transform(position).Position) * rotation
		p.Anchored, p.Transparency, p.CastShadow = true, 1, false
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Parent = markers
	end
	for i, name in definition.Spawns do marker(name, Vector3.new(table.unpack(Data.SourceSpawns[i])), Vector3.new(4,.1,4)) end
	marker(definition.Objective, Vector3.new(table.unpack(Data.ObjectivePosition)), Vector3.one)
	marker(definition.Exits[1], Vector3.new(table.unpack(Data.ExtractionPosition)), Vector3.new(12,.1,10))
	marker(definition.ScaleMarker, Vector3.new(0,-3,0), Vector3.new(20,.1,.1))
	marker(definition.RevisionMarker, Vector3.new(0,-4,0), Vector3.one)
	markers.Parent = map
	local data = table.clone(Data)
	data.Visuals = required
	local folder = prepare(map, definition, data)
	-- The offline kit may already exist; use only the validated runtime collision.
	local editorCollision = map:FindFirstChild("FittedCollision")
	if editorCollision then editorCollision:Destroy() end
	for _, p in map:GetDescendants() do
		if p:IsA("Model") then p.ModelStreamingMode = Enum.ModelStreamingMode.Nonatomic end
		if p:IsA("BasePart") and p.Name:match("^CO_") then p.Transparency = 1; p.CastShadow = false end
	end
	map.ModelStreamingMode = Enum.ModelStreamingMode.Nonatomic
	return folder
end

function Backrooms.PrepareImports(workspace, prepare)
	local definition
	for _, entry in Config.Maps do if entry.Id == "Backrooms" then definition = entry; break end end
	if not definition then return end
	local seen = {}
	for _, anchor in workspace:GetDescendants() do
		if not anchor:IsA("BasePart") then continue end
		local name = Registry.Name(anchor.Name)
		local optimized = name == Data.OptimizedChunks[1].name
		if name ~= "Item island plinth" and not optimized then continue end
		local required = optimized and {Data.OptimizedCalibration[1].name,Data.OptimizedCalibration[2].name,Data.OptimizedCalibration[3].name}
			or Data.OriginalRequired
		local root = Registry.CommonRoot(anchor, required, workspace)
		if root and not root:IsA("Model") then
			while root.Parent and root.Parent ~= workspace and not root:IsA("Model") do root = root.Parent end
		end
		if not root or not root:IsA("Model") or seen[root] then continue end
		seen[root] = true
		local parent = root.Parent
		root.Parent = game:GetService("ServerStorage")
		local ok, problem = pcall(Backrooms.Prepare, root, definition, prepare)
		root:SetAttribute("ImportedMapPreparationFailed", not ok)
		root:SetAttribute("ImportedMapPreparationError", not ok and tostring(problem) or nil)
		root.Parent = parent
		if not ok then warn("Backrooms unavailable: " .. tostring(problem)) end
	end
end

return Backrooms
