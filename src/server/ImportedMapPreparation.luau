-- Gets imported 3D map models ready to play on: sets their size, adds solid floors and walls,
-- and creates the marker parts the game needs. Nothing has to be done by hand in Studio.
local Registry = require(script.Parent.MapRegistry)
local Config = require(game:GetService("ReplicatedStorage").Shared.MapConfig)
local Preparation = {}

-- Makes a quick way to look up a map's parts by name.
local function indexParts(map)
    local exact, normalized = {}, {}
    for _, p in map:GetDescendants() do
        if not p:IsA("BasePart") then continue end
        exact[p.Name] = exact[p.Name] or p
        local name = Registry.Name(p.Name)
        normalized[name] = normalized[name] or p
    end
    return function(name) return exact[name] or normalized[name] end
end

-- Turns a saved list of numbers into a position and rotation.
local function frame(values)
    return CFrame.fromMatrix(Vector3.new(values[1], values[2], values[3]),
        Vector3.new(values[4],values[7],values[10]), Vector3.new(values[5],values[8],values[11]),
        Vector3.new(values[6],values[9],values[12]))
end

-- Works out which way three marker points are facing.
local function basis(points)
    local right = (points[2] - points[1]).Unit
    local back = right:Cross(points[3] - points[1]).Unit
    return CFrame.fromMatrix(points[1], right, back:Cross(right).Unit, back)
end

-- Prepares one map using its saved data.
function Preparation.Prepare(map, definition, data)
    map:SetAttribute("ImportedMapPrepared", false)
    local find = indexParts(map)
    for _, name in data.Visuals do assert(find(name), "Missing exported mesh: " .. name) end
    assert(find(definition.RevisionMarker), "Wrong map revision")
    local old = map:FindFirstChild(definition.CollisionFolder)
    assert(not old or old:GetAttribute(definition.CollisionTag), "Unexpected contents in " .. definition.CollisionFolder)
    for _, name in definition.Spawns do
        local count = 0
        for _, p in map:GetDescendants() do
            if p:IsA("BasePart") and Registry.Name(p.Name) == name then count += 1 end
        end
        assert(count == 1, "Keep each complete map in a separate Model; duplicate spawn " .. name)
    end
    -- Models can be imported at different sizes. The map is resized once, using a ruler part built into it.
    local ruler = assert(find(definition.ScaleMarker), "Missing scale ruler")
    local extent = math.max(ruler.Size.X, ruler.Size.Y, ruler.Size.Z)
    assert(extent > .001, "Invalid scale ruler")
    if math.abs(extent - 20) > .001 then map:ScaleTo(map:GetScale() * 20 / extent) end
    local source, target = {}, {}
    for i, name in definition.Spawns do
        source[i] = Vector3.new(table.unpack(data.SourceSpawns[i]))
        target[i] = find(name).Position
    end
    local sourceBasis, targetBasis = basis(source), basis(target)
    local transform = targetBasis * sourceBasis:ToObjectSpace(CFrame.new())
    for i = 1, 4 do
        assert((transform:PointToWorldSpace(source[i]) - target[i]).Magnitude < .1, "Map anchors must be uniformly scaled and aligned")
    end
    local expectedCount = #data.Boxes + #data.Lights
    local reuse = old and old:GetAttribute("RuntimeVersion") == data.Version
        and old:GetAttribute("LightName") == definition.LightName
        and old:GetAttribute("LightBrightness") == definition.LightBrightness
        and old:GetAttribute("LightRange") == definition.LightRange
        and #old:GetChildren() == expectedCount and find(definition.Floor) and find(definition.ExitSupport)
    if reuse then
        for i = 1, 4 do
            local previous = old:GetAttribute("PreparedSpawn" .. i)
            if typeof(previous) ~= "Vector3" or (previous-target[i]).Magnitude > .001 then reuse = false; break end
        end
    end
    local folder = old
    if not reuse then
        folder = Instance.new("Folder")
        folder.Name = definition.CollisionFolder
        folder:SetAttribute(definition.CollisionTag, true)
        folder:SetAttribute("RuntimeVersion", data.Version)
        folder:SetAttribute("LightName", definition.LightName)
        folder:SetAttribute("LightBrightness", definition.LightBrightness)
        folder:SetAttribute("LightRange", definition.LightRange)
        for i = 1, 4 do folder:SetAttribute("PreparedSpawn" .. i, target[i]) end
        for i, row in data.Boxes do
            local p = Instance.new(row[2] == "Wedge" and "WedgePart" or "Part")
            p.Name = row[1]
            if row[2] ~= "Wedge" then
                p.Shape = row[2] == "Cylinder" and Enum.PartType.Cylinder or row[2] == "Ball" and Enum.PartType.Ball or Enum.PartType.Block
            end
            p.Size, p.CFrame = Vector3.new(table.unpack(row[3])), transform * frame(row[4])
            p.Anchored, p.Transparency, p.CastShadow = true, 1, false
            p.CanCollide, p.CanQuery, p.CanTouch = true, true, false
            p.Parent = folder
            if i % 250 == 0 then task.wait() end
        end
        for _, row in data.Lights do
            local p = Instance.new("Part")
            p.Name, p.Size = "MapLightAnchor", Vector3.new(.1,.1,.1)
            p.CFrame = transform * CFrame.new(row.position[1], row.position[3], -row.position[2])
            p.Anchored, p.Transparency, p.CastShadow = true, 1, false
            p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
            local light = Instance.new("PointLight")
            light.Name = definition.LightName or "PointLight"
            light.Color = Color3.new(table.unpack(row.color))
            light.Brightness, light.Range, light.Shadows = definition.LightBrightness or row.brightness, definition.LightRange or row.range, false
            if definition.LightName then light:SetAttribute("FixedIndoorLight", true) end
            light.Parent, p.Parent = p, folder
        end
    end
    local markers = {}
    for _, name in data.Markers do markers[name] = true end
    local doubleSided, doubleSidedFailed = 0, false
    for _, p in map:GetDescendants() do
        if not p:IsA("BasePart") or old and p:IsDescendantOf(old) then continue end
        if definition.DoubleSidedVisuals and p:IsA("MeshPart") and not doubleSidedFailed then
            -- Roblox does not draw the back of a surface. These maps are made of thin sheets, so walls seen
            -- from behind looked like holes. If fixing the look fails, the map still gets its collision.
            if pcall(function() p.DoubleSided = true end) then doubleSided += 1 else doubleSidedFailed = true end
        end
        p.Anchored = true
        p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
        if p:IsA("SpawnLocation") then p.Enabled = false end
        if markers[Registry.Name(p.Name)] then p.Transparency, p.CastShadow = 1, false end
        -- This quality setting can only be changed inside Studio, so it is left as imported.
        -- A looks-only setting must never stop a map from loading or remove it from the vote.
        if p.Name:match("^GLOW_") then p.Material = Enum.Material.Neon end
        if p.Name:match("^WATER_") then p.CastShadow = false end
    end
    if not reuse then
        if old then old:Destroy() end
        folder.Parent = map
    end
    map.Name = definition.ModelName
    map:SetAttribute("DoubleSidedMeshes", doubleSided)
    if doubleSidedFailed then
        warn(definition.Name .. ": could not turn on DoubleSided from a script. Select the map's meshes in Studio and tick DoubleSided in Properties to close see-through surfaces.")
    end
    map:SetAttribute("ImportedMapPreparationFailed", false)
    map:SetAttribute("ImportedMapPrepared", true)
    return folder
end

-- Finds every imported map in the place and prepares it.
function Preparation.PrepareImports(workspace)
    local storage = game:GetService("ServerStorage")
    local descendants = workspace:GetDescendants()
    local currentPompeii = {}
    for _, definition in Config.Maps do
        if not definition.RuntimeData or definition.Bootstrap then continue end
        local prepared = {}
        local data
        for _, anchor in descendants do
            if not anchor:IsA("BasePart") or Registry.Name(anchor.Name) ~= definition.Spawns[1] then continue end
            -- Find the whole imported model that this part belongs to, including the pieces beside it.
            local candidate, root = anchor.Parent, nil
            while candidate and candidate ~= workspace do
                if candidate:IsA("Model") then
                    local count, visual = 0, false
                    for _, p in candidate:GetDescendants() do
                        if p:IsA("BasePart") then
                            if Registry.Name(p.Name) == definition.Spawns[1] then count += 1 end
                            if p.Name:match("^VIS_") then visual = true end
                        end
                    end
                    if count > 1 then break end
                    if visual or candidate.Name == definition.ModelName then root = candidate; break end
                end
                candidate = candidate.Parent
            end
            if not root or prepared[root] then continue end
            prepared[root] = true
            if not Registry.FindPart(root, definition.RevisionMarker) then
                root:SetAttribute("ImportedMapPreparationFailed", true)
                if definition.Id == "Pompeii" then root.Parent = storage end
                continue
            end
            if definition.Id == "Pompeii" then currentPompeii[root] = true end
            data = data or require(script.Parent[definition.RuntimeData])
            local parent = root.Parent
            root.Parent = storage -- Never replicate thousands of construction steps into the lobby.
            local ok, message = pcall(Preparation.Prepare, root, definition, data)
            root:SetAttribute("ImportedMapPreparationFailed", not ok)
            root:SetAttribute("ImportedMapPreparationError", not ok and tostring(message) or nil)
            root.Parent = parent
            if not ok then warn(definition.Name .. " unavailable: " .. tostring(message)) end
        end
    end
    -- Remove old versions of the Pompeii map. They are never used.
    for _, anchor in descendants do
        if not anchor:IsA("BasePart") or Registry.Name(anchor.Name) ~= "SPAWN_E_01" then continue end
        local root = Registry.CommonRoot(anchor, {"SPAWN_E_01","SPAWN_N_01","SPAWN_W_01","SPAWN_S_01","OBJECTIVE_ExtractionItem"}, workspace)
        if not root or not root:IsDescendantOf(workspace) then continue end
        local owner = root
        -- Stop at the map's own model. The folder above it may also hold the lobby or other maps.
        while not owner:IsA("Model") and owner.Parent and owner.Parent ~= workspace do owner = owner.Parent end
        while owner.Parent and owner.Parent ~= workspace and owner.Parent:IsA("Model") do
            local count = 0
            for _, p in owner.Parent:GetDescendants() do
                if p:IsA("BasePart") and Registry.Name(p.Name)=="SPAWN_E_01" then count += 1 end
            end
            if count ~= 1 then break end
            owner = owner.Parent
        end
        if not currentPompeii[owner] and not Registry.FindPart(owner, "POMPEII_VAST_OPTIMIZED_REVISION6") then owner.Parent = storage end
    end
end

return Preparation
