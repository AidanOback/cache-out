-- Finds the lobby and the raid maps among everything in the place, by looking for the
-- specially named parts each one must contain (see MapConfig).
local Config = require(game:GetService("ReplicatedStorage").Shared.MapConfig)
local Registry = {}

-- Tidies a part name: drops the ".001" endings Studio adds to copies and anything after "__".
function Registry.Name(name)
	return (name:gsub("%.%d+$", ""):gsub("__.*$", ""))
end

-- Finds a part by its tidy name anywhere inside `root`.
function Registry.FindPart(root, name)
	for _, object in root:GetDescendants() do
		if object:IsA("BasePart") and Registry.Name(object.Name) == name then return object end
	end
	return nil
end

-- Finds the smallest model that holds every one of the named parts.
function Registry.CommonRoot(first, names, workspace)
	local root = first.Parent
	while root and root ~= workspace do
		local complete = true
		for _, name in names do if not Registry.FindPart(root, name) then complete = false; break end end
		if complete then return root end
		root = root.Parent
	end
	return nil
end

-- Tells which version of the city map this is, from a marker part inside it.
function Registry.CityVersion(root)
	if Registry.FindPart(root, "CITY GAMEPLAY SPACED READY") then return "SpacedCity" end
	if Registry.FindPart(root, "CITY GAMEPLAY REFINED READY") then return "RefinedCity" end
	if Registry.FindPart(root, "CITY GAMEPLAY URBAN READY") then return "UrbanCity" end
	if Registry.FindPart(root, "CITY GAMEPLAY SURFACE READY") then return "RepairedSurface" end
	if Registry.FindPart(root, "CITY GAMEPLAY DETAIL READY") then return "DetailedGlass" end
	return Registry.FindPart(root, "CITY GAMEPLAY GLASS READY") and "GlassReady" or "Original"
end

-- Finds where the Golden Cache goes on a map. Falls back to a second named part if the first is missing.
function Registry.FindObjective(root, definition)
	local objective = Registry.FindPart(root, definition.Objective)
	if objective then return objective, definition.ObjectiveOnTop end
	-- The fallback is a real floor piece, so it stays visible and solid.
	return definition.ObjectiveFallback and Registry.FindPart(root, definition.ObjectiveFallback), true
end

-- Finds the models of maps that were removed from the game: every Model or Folder whose name
-- starts with one of `names` (capital letters and Studio's copy endings are ignored).
function Registry.Retired(workspace, names)
	local found = {}
	for _, object in workspace:GetDescendants() do
		if not (object:IsA("Model") or object:IsA("Folder")) then continue end
		local name = Registry.Name(object.Name):lower()
		for _, retired in names or {} do
			if name:sub(1, #retired) == retired:lower() then table.insert(found, object); break end
		end
	end
	return found
end

-- Finds the lobby model: the one that has the spawn, floor and gate parts.
function Registry.FindLobby(workspace, definition)
	local required = { definition.Spawn, definition.Floor, definition.Gate }
	for _, object in workspace:GetDescendants() do
		if not object:IsA("BasePart") or Registry.Name(object.Name) ~= definition.Spawn then continue end
		local root = Registry.CommonRoot(object, required, workspace)
		if root then
			-- Keep the whole imported lobby, including its hallway and roofs.
			local ancestor = root
			while ancestor and ancestor ~= workspace do
				if definition.ModelName and Registry.Name(ancestor.Name) == definition.ModelName then return ancestor end
				ancestor = ancestor.Parent
			end
			return root
		end
	end
	return nil
end

-- Looks through the place and returns every map that has all the parts it needs.
function Registry.Discover(workspace)
	local result, seen = {}, {}
	for _, definition in Config.Maps do
		local required = table.clone(definition.Spawns)
		table.insert(required, definition.Floor)
		table.insert(required, definition.Objective)
		if definition.ExitSupport then table.insert(required, definition.ExitSupport) end
		if definition.RevisionMarker then table.insert(required, definition.RevisionMarker) end
		for _, object in workspace:GetDescendants() do
			if not object:IsA("BasePart") or Registry.Name(object.Name) ~= definition.Spawns[1] then continue end
			local root = Registry.CommonRoot(object, required, workspace)
			if not root and definition.ObjectiveFallback then
				local fallbackRequired = table.clone(required)
				fallbackRequired[#definition.Spawns + 2] = definition.ObjectiveFallback
				root = Registry.CommonRoot(object, fallbackRequired, workspace)
			end
			if not root or seen[root] or root:GetAttribute("PompeiiPreparationFailed") or root:GetAttribute("ImportedMapPreparationFailed") then continue end
			if definition.ModelName then
				local ancestor = root
				while ancestor and ancestor ~= workspace do
					-- One folder may hold more than one copy of the city. Their parts are never mixed
					-- together into one arena.
					local anchors = 0
					for _, child in ancestor:GetDescendants() do
						if child:IsA("BasePart") and Registry.Name(child.Name) == definition.Spawns[1] then anchors += 1 end
					end
					if anchors > 1 then break end
					if Registry.Name(ancestor.Name):lower() == definition.ModelName:lower()
						or (definition.Optimized and ancestor:IsA("Model"))
						or (definition.Optimized and ancestor:GetAttribute("City1Optimized")) then root = ancestor; break end
					ancestor = ancestor.Parent
				end
			end
			if seen[root] or root:GetAttribute("ImportedMapPreparationFailed") then continue end
			if definition.RuntimeData and root:GetAttribute("ImportedMapPrepared") ~= true then continue end
			local hasExit = false
			for _, name in definition.DiscoveryExits or definition.Exits do
				if Registry.FindPart(root, name) or Registry.FindPart(root, "WalkCollision_" .. name) then hasExit = true; break end
			end
			if hasExit then
				seen[root] = true
				table.insert(result, { Model = root, Definition = definition })
			end
		end
	end
	-- A newer version of a map keeps the same vote name, and the older version is never offered beside it.
	local priorities, active, superseded = {}, {}, {}
	for _, record in result do
		local definition = record.Definition
		record.Priority = definition.Priority or 0
		if definition.Optimized then
			local version = Registry.CityVersion(record.Model)
			record.Priority += version == "SpacedCity" and 6 or version == "RefinedCity" and 5 or version == "UrbanCity" and 4 or version == "RepairedSurface" and 3 or version == "DetailedGlass" and 2 or version == "GlassReady" and 1 or 0
		end
		priorities[definition.Id] = math.max(priorities[definition.Id] or 0, record.Priority)
	end
	for _, record in result do
		local definition = record.Definition
		table.insert(record.Priority == priorities[definition.Id] and active or superseded, record)
	end
	return active, superseded
end

-- Picks one map at random from those available.
function Registry.Choose(records, nextInteger)
	assert(#records > 0, "No supported arena imports with complete gameplay markers were found.")
	local groups, byId = {}, {}
    for _, record in records do
        local id = record.Definition.Id
        if not byId[id] then byId[id] = {}; table.insert(groups, byId[id]) end
        table.insert(byId[id], record)
    end
    -- Every kind of map gets one equal chance, even if the place holds several copies of it.
    local group = groups[nextInteger(1, #groups)]
    return #group == 1 and group[1] or group[nextInteger(1, #group)]
end

return Registry
