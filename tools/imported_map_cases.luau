local preparation, registry = modules.ImportedMapPreparation, modules.MapRegistry
local world, arena = services.Workspace, modules.ArenaService
local savedMaps, savedRay = arena.Maps, world.Raycast
local function part(root, name, position, size)
    local p = object("MeshPart")
    p.Name, p.Size, p.CFrame, p.Parent = name, size or Vector3.one, CFrame.new(position), root
    return p
end
local function available(id)
    for _, record in registry.Discover(world) do if record.Definition.Id == id then return record end end
end
for _, definition in modules.MapConfig.Maps do
    if not definition.RuntimeData or definition.Bootstrap then continue end
    local data = modules[definition.RuntimeData]
    local fullBoxes = data.Boxes
    -- Geometry is validated independently; exercise representative primitives and exact supports here.
    local rows, shapes = {}, {}
    for _, row in fullBoxes do
        if not shapes[row[2]] or row[1] == definition.Floor or row[1] == definition.ExitSupport then
            table.insert(rows,row); shapes[row[2]] = true
        end
    end
    data.Boxes = rows
    local map = Instance.new("Model"); map.Name, map.Parent = "Imported FBX", world
    local markers = Instance.new("Model"); markers.Name, markers.Parent = "Markers", map
    local geometry = Instance.new("Model"); geometry.Name, geometry.Parent = "Geometry", map
    local byName = {}
    local restrictedPropertyWrites = 0
    for _, name in data.Visuals do
        local p = part(table.find(data.Markers,name) and markers or geometry, name, Vector3.zero)
        -- Studio server scripts cannot write these plugin-only MeshPart properties.
        -- Plain mock tables previously allowed the failing RenderFidelity assignment.
        local meta = table.clone(getmetatable(p))
        meta.__newindex = function(instance, key, value)
            if key == "RenderFidelity" or key == "CollisionFidelity" then
                restrictedPropertyWrites += 1
                error("The current thread cannot write '" .. key .. "' (lacking capability Plugin)")
            end
            rawset(instance, key, value)
        end
        setmetatable(p, meta)
        byName[name] = p
    end
    for i, name in definition.Spawns do byName[name].CFrame = CFrame.new(Vector3.new(table.unpack(data.SourceSpawns[i]))) end
    byName[definition.ScaleMarker].Size = Vector3.new(20,.2,.2)
    byName[definition.Objective].CFrame = CFrame.new(0,44,0)
    local transform = CFrame.new(730,60,-420) * CFrame.Angles(0,.4,0)
    for _, p in map:GetDescendants() do
        if p:IsA("BasePart") then p.CFrame = transform * CFrame.new(p.Position*1.5); p.Size *= 1.5 end
    end
    check(not available(definition.Id), definition.Id .. " raw FBX is not offered before preparation")
    preparation.PrepareImports(world)
    local record = available(definition.Id)
    check(record and record.Model == map and map:GetAttribute("ImportedMapPrepared"), definition.Id .. " raw FBX prepares automatically including nested geometry: " .. tostring(map:GetAttribute("ImportedMapPreparationError")))
    check(restrictedPropertyWrites == 0, definition.Id .. " prepares and enters voting without plugin-only MeshPart writes")
    do
        local sided, total = 0, 0
        for _, p in geometry:GetDescendants() do total += 1; if p.DoubleSided == true then sided += 1 end end
        check(total > 0 and sided == (definition.DoubleSidedVisuals and total or 0),
            definition.Id .. (definition.DoubleSidedVisuals and " sheet meshes render both faces so surfaces never vanish from behind"
                or " closed meshes keep single-sided rendering"))
    end
    check(math.abs(byName[definition.ScaleMarker].Size.X-20)<.001, definition.Id .. " import is calibrated to authored stud scale")
    local folder = map:FindFirstChild(definition.CollisionFolder)
    check(folder and #folder:GetChildren() == #rows+#data.Lights, definition.Id .. " collision and practical lights generated")
    check(not byName[definition.Spawns[1]].CanCollide and byName[definition.Spawns[1]].Transparency==1,
        definition.Id .. " authored spawn markers hidden without activating engine spawns")
    for _, p in geometry:GetDescendants() do
        check(not p.CanCollide and not p.CanQuery, definition.Id .. " visual meshes never block hollow routes: " .. p.Name)
    end
    local center = Vector3.zero
    for _, name in definition.Spawns do center += byName[name].Position/4 end
    local support = registry.FindPart(map,definition.ExitSupport)
    local sourceRow
    for _, row in rows do if row[1] == definition.ExitSupport then sourceRow=row end end
    local spawnHeight = data.SourceSpawns[1][2]
    check(math.abs(support.Position.Y-(center.Y-spawnHeight+sourceRow[4][2]))<.001,
        definition.Id .. " native support follows the calibrated transformed import")
    preparation.PrepareImports(world)
    check(map:FindFirstChild(definition.CollisionFolder)==folder, definition.Id .. " repeated preparation reuses complete geometry")
    folder:SetAttribute("RuntimeVersion", nil)
    preparation.PrepareImports(world)
    check(map:FindFirstChild(definition.CollisionFolder)~=folder and folder.Destroyed,
        definition.Id .. " editor-helper collision is replaced instead of duplicated")
    folder=map:FindFirstChild(definition.CollisionFolder)
    local duplicate=byName[definition.Spawns[1]]:Clone();duplicate.Parent=markers
    local ok=pcall(preparation.Prepare,map,definition,data)
    check(not ok and not map:GetAttribute("ImportedMapPrepared"), definition.Id .. " duplicate spawn import rejected")
    duplicate:Destroy();preparation.PrepareImports(world)
    local missingName
    for _, name in data.Visuals do if name:match("^VIS_") then missingName=name; break end end
    local missing = byName[missingName];missing.Parent=nil
    preparation.PrepareImports(world)
    check(not available(definition.Id) and map:GetAttribute("ImportedMapPreparationFailed"), definition.Id .. " incomplete visual import excluded even with old collision")
    missing.Parent=geometry
    preparation.PrepareImports(world)
    check(available(definition.Id) ~= nil, definition.Id .. " repaired import returns to voting")
    support=registry.FindPart(map,definition.ExitSupport)
    arena.Maps={record};arena.SelectMap(definition.Id)
    check(#arena.Spawns==4 and arena.Definition.Id==definition.Id, definition.Id .. " vote deploys onto four authored spawns")
    check(math.abs(arena.Radius-555)<.001, definition.Id .. " arena uses updated authored dimensions")
    arena.FindExfilPosition()
    check(arena.ExfilSupport==support, definition.Id .. " extraction uses exact generated support")
    check(arena.ObjectivePosition.Y<=support.Position.Y, definition.Id .. " objective and extraction preserve required storeys")
    arena.ExfilPad=object('Part');arena.ExfilPad.Parent=arena.Geometry
    local root={Parent=object('Model'),Position=support.Position+Vector3.yAxis*4,Size=Vector3.new(2,2,1)}
    world.Raycast=function() return {Instance=support} end
    check(arena.IsAtExfil(root,{HipHeight=2}), definition.Id .. " server accepts standing on extraction support")
    world.Raycast=function() return {Instance=registry.FindPart(map,definition.Floor)} end
    check(not arena.IsAtExfil(root,{HipHeight=2}), definition.Id .. " server rejects the other storey for extraction")
    local vote=modules.MapVote.new(8);vote:Start({1},{'Random',definition.Id},0)
    check(vote:Cast(1,definition.Id,vote.Revision,1) and vote:Result(function() return 1 end)==definition.Id,
        definition.Id .. " existing server vote accepts available edition")
    map:Destroy();data.Boxes=fullBoxes
end
local old = Instance.new('Model');old.Name,old.Parent='Pompeii_Island',world
for _, name in {'SPAWN_E_01','SPAWN_N_01','SPAWN_W_01','SPAWN_S_01','OBJECTIVE_ExtractionItem'} do part(old,name,Vector3.zero) end
local legacyTemplate=Instance.new('Model');legacyTemplate.Name,legacyTemplate.Parent='PompeiiNativeTemplate',services.ServerStorage
preparation.PrepareImports(world)
check(old.Parent==services.ServerStorage and not available('Pompeii'), 'Legacy Pompeii is retired and never substituted when Vast is absent')
local containing=Instance.new('Folder');containing.Parent=world
old.Parent=containing
local sibling=Instance.new('Model');sibling.Name,sibling.Parent='Unrelated lobby',containing
preparation.PrepareImports(world)
check(old.Parent==services.ServerStorage and sibling.Parent==containing and containing.Parent==world,
    'Retiring an old map preserves sibling maps and lobby folders')
containing:Destroy()
legacyTemplate:Destroy();old:Destroy()
arena.Maps,world.Raycast=savedMaps,savedRay
