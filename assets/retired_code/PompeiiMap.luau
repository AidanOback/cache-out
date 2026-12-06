-- Gets the older Pompeii map model ready: adds its solid floors and walls from a saved list.
local Registry = require(script.Parent.MapRegistry)
local Pompeii = {}
local anchors = { "SPAWN_E_01", "SPAWN_N_01", "SPAWN_W_01", "SPAWN_S_01" }

-- Prepares one Pompeii map model.
function Pompeii.Prepare(map)
	local Data = require(script.Parent.PompeiiCollisionData)
	local parts = {}
	local generated = map:FindFirstChild("_PompeiiNativeCollision")
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") then
			local name = Registry.Name(part.Name)
			if generated and part:IsDescendantOf(generated) and name ~= "ISLAND_MainFoundation" and name ~= "EXTRACTION_Dais" then continue end
			assert(not parts[name] or not table.find(anchors,name), "Duplicate Pompeii spawn: " .. name .. ". Keep imports in separate Models.")
			parts[name] = parts[name] or part
		end
	end
	-- Finds a named part, and stops with a clear message if the map is missing it.
	local function find(name) return assert(parts[name], "Pompeii import is missing " .. name) end
	local source = { Vector3.new(205,8.6,0), Vector3.new(0,8.6,-205), Vector3.new(-205,8.6,0) }
	local target = { find(anchors[1]).Position, find(anchors[2]).Position, find(anchors[3]).Position }
	-- Works out which way three marker points are facing.
	local function basis(p)
		local right = (p[2]-p[1]).Unit
		local back = right:Cross(p[3]-p[1]).Unit
		return CFrame.fromMatrix(p[1], right, back:Cross(right).Unit, back)
	end
	local scale = (target[2]-target[1]).Magnitude / (source[2]-source[1]).Magnitude
	local other = (target[3]-target[1]).Magnitude / (source[3]-source[1]).Magnitude
	assert(scale > .001 and math.abs(other/scale-1) < .005, "Pompeii must be uniformly scaled as a whole model")
	local from, to = basis(source), basis(target)
	-- Moves a saved position to where the map really sits in the world.
	local function transform(cf)
		local localFrame = from:ToObjectSpace(cf)
		return to * CFrame.fromMatrix(localFrame.Position*scale, localFrame.RightVector, localFrame.UpVector, -localFrame.LookVector)
	end
	assert((transform(CFrame.new(0,8.6,205)).Position-find(anchors[4]).Position).Magnitude < .1*scale,
		"Pompeii fourth spawn is misaligned")
	find("OBJECTIVE_ExtractionItem"); find("EXTRACTION_Trigger")
	find("VOLCANO_HollowRockShell")
	local precise = {}
	for _, name in Data.Precise do precise[name] = true; find(name) end
	-- The collision is made of ordinary Roblox parts, so it needs no downloads or special permissions.
	local old = map:FindFirstChild("_PompeiiNativeCollision")
	assert(not old or old:GetAttribute("PompeiiGenerated"), "Pompeii collision folder has unexpected contents")
	local collision = old
	if not collision or not parts.ISLAND_MainFoundation or not parts.EXTRACTION_Dais
		or #collision:GetChildren() ~= #Data.Boxes then
		collision = Instance.new("Folder")
		collision.Name = "_PompeiiNativeCollision"
		collision:SetAttribute("PompeiiGenerated", true)
		for _, row in Data.Boxes do
			local part = Instance.new(row[2] == "Wedge" and "WedgePart" or "Part")
			part.Name = row[1]
			if row[2] ~= "Wedge" then part.Shape = row[2] == "Cylinder" and Enum.PartType.Cylinder or row[2] == "Ball" and Enum.PartType.Ball or Enum.PartType.Block end
			part.Size = Vector3.new(table.unpack(row[3]))*scale
			local cf = row[4]
			part.CFrame = transform(CFrame.fromMatrix(Vector3.new(cf[1],cf[2],cf[3]),
				Vector3.new(cf[4],cf[7],cf[10]), Vector3.new(cf[5],cf[8],cf[11]), Vector3.new(cf[6],cf[9],cf[12])))
			part.Anchored, part.Transparency, part.CastShadow = true, 1, false
			part.CanCollide, part.CanQuery, part.CanTouch = true, true, false
			part.Parent = collision
		end
		if old then old:Destroy() end
		collision.Parent = map
	end
	for _, part in map:GetDescendants() do
		if not part:IsA("BasePart") or part:IsDescendantOf(collision) then continue end
		local name = Registry.Name(part.Name)
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = precise[name] == true, precise[name] == true, false
		if table.find(anchors,name) or name == "OBJECTIVE_ExtractionItem" or name == "EXTRACTION_Trigger"
			or name == "SCALE_20_STUDS" or name == "RELIC_VisualPlaceholder" or name:match("^POMPEII_REVISION_") then
			part.Transparency, part.CastShadow = 1, false
		end
		if name:match("^GLOW_") then
			part.Material = Enum.Material.Neon
			local glow = part:FindFirstChild("PompeiiOreGlow") or Instance.new("PointLight")
			glow.Name = "PompeiiOreGlow"
			glow.Color = name:find("CYAN") and Color3.fromRGB(34,232,207) or Color3.fromRGB(255,126,42)
			glow.Brightness, glow.Range, glow.Shadows = 1.5, math.min(60,22*scale), false
			glow.Parent = part
		end
	end
	map:SetAttribute("PompeiiEnvironmentPrepared", true)
	return collision
end

-- Finds every Pompeii model in the place and prepares the right one.
function Pompeii.PrepareImports(workspace)
	local storage = game:GetService("ServerStorage")
	local template = storage:FindFirstChild("PompeiiNativeTemplate")
	if template then
		-- Older copies are kept as backups. Only the finished, current map is offered in the vote.
		local retired = {}
		for _, part in workspace:GetDescendants() do
			if not part:IsA("BasePart") or Registry.Name(part.Name) ~= anchors[1] then continue end
			local root = Registry.CommonRoot(part, {anchors[1], anchors[2], anchors[3], anchors[4], "OBJECTIVE_ExtractionItem"}, workspace)
			while root and root.Parent ~= workspace and not Registry.FindPart(root,"VOLCANO_HollowRockShell") do root = root.Parent end
			if root and root ~= workspace and not retired[root] then retired[root] = true; root.Parent = storage end
		end
		local map = template:Clone()
		map.Name, map.Parent = "Pompeii_Island", workspace
		map:SetAttribute("PompeiiEnvironmentPrepared", true)
		map:SetAttribute("PompeiiNative", true)
		return
	end
	local found, prepared = false, {}
	local required = table.clone(anchors)
	table.insert(required,"OBJECTIVE_ExtractionItem")
	table.insert(required,"EXTRACTION_Trigger")
	for _, part in workspace:GetDescendants() do
		if not part:IsA("BasePart") or Registry.Name(part.Name) ~= anchors[1] then continue end
		found = true
		local root = Registry.CommonRoot(part,required,workspace)
		-- The marker parts may be grouped in a folder below the map's own model.
		while root and root.Parent ~= workspace and not Registry.FindPart(root,"VOLCANO_HollowRockShell")
			and (root.Parent:IsA("Model") or Registry.Name(root.Parent.Name) == "Pompeii_Island") do root = root.Parent end
		if not root then
			warn("Pompeii unavailable: keep the complete FBX import in one Model in Workspace, including all four spawns, objective, extraction marker and volcano.")
		elseif not prepared[root] then
			prepared[root] = true
			local ok, message = pcall(Pompeii.Prepare,root)
			root:SetAttribute("PompeiiPreparationFailed", not ok)
			if not ok then warn("Pompeii preparation failed: " .. tostring(message)) end
		end
	end
	if not found then warn("Pompeii unavailable: no SPAWN_E_01 marker found. Put the complete Pompeii FBX Model in Workspace before starting Play.") end
end
return Pompeii
