-- Geometry rays used by practical fixtures have real hit positions and normals.
local earlierRaycast = services.Workspace.Raycast
services.Workspace.Raycast = function(self, origin, direction, params)
    local part = params and params.FilterType == Enum.RaycastFilterType.Include and params.FilterDescendantsInstances[1]
    if part and part.IsA and part:IsA("BasePart") and #params.FilterDescendantsInstances == 1 and direction.X == 0 and direction.Z == 0 then
        local low, high = modules.MapGeometry.Bounds(part)
        if origin.X < low.X or origin.X > high.X or origin.Z < low.Z or origin.Z > high.Z then return nil end
        local y = direction.Y > 0 and low.Y or high.Y
        local distance = y - origin.Y
        if distance / direction.Y < 0 or distance / direction.Y > 1 then return nil end
        return {Instance = part, Position = Vector3.new(origin.X, y, origin.Z), Normal = direction.Y > 0 and -Vector3.yAxis or Vector3.yAxis}
    end
    return earlierRaycast(self, origin, direction, params)
end
local lightingRaycast = services.Workspace.Raycast
-- Import names and dimensions below were checked against the supplied FBXs.
local registry = modules.MapRegistry
-- The castle map was removed from the game. These tests still need a second, differently shaped
-- map to switch to, so a castle definition is added here for the tests only.
check(not table.find(modules.MapConfig.RetiredModels, "CastleExpanded") and table.find(modules.MapConfig.RetiredModels, "CastleArena") ~= nil,
    "The removed castle import is deleted at startup like the other removed maps")
do
    local listed = false
    for _, definition in modules.MapConfig.Maps do if definition.Theme == "Castle" then listed = true end end
    check(not listed, "The castle map is no longer in the game's map list")
end
modules.MapConfig.RetiredModels = { "Backrooms", "Abandoned_Subway" }
table.insert(modules.MapConfig.Maps, 2, {
    Id = "CastleExpanded", Name = "Castle Arena — Symmetric Expanded", Theme = "Castle",
    Spawns = { "Spawn01_Pad", "Spawn02_Pad", "Spawn03_Pad", "Spawn04_Pad" },
    Floor = "Enclosure_Floor", Objective = "CenterItem_Pedestal", ObjectiveOnTop = true,
    SpawnRadiusFraction = 68 / (110 * math.cos(math.pi / 8)),
    Exits = { "UpperExtraction_TriggerPad" }, ExitSupport = "UpperExtraction_Dais",
    HelperModelName = "CastleArena_SymmetricExpanded_StairCollision",
})
local function checkArenaLighting(arena)
    local folder = arena.Geometry:FindFirstChild("ArenaLighting")
    check(folder ~= nil and #folder:GetChildren() > 0 and folder:GetAttribute("LightingMode") == "Practical",
        "Selected map builds a dedicated practical lighting group")
    return folder
end
check(registry.Name("Spawn01_Pad__Light.001") == "Spawn01_Pad", "Castle material splits and import suffixes resolve to authored marker names")
check(registry.Name("ShortTarget_0_Body__Mat_Target_White.001") == "ShortTarget_0_Body", "Material suffixes containing underscores still resolve imported target markers")
local q = modules.RaidQueue.new(4, 5)
for index = 1, 5 do q:Join(index) end
check(not q:Join(1) and #q.Players == 5, "Repeated pad touches never duplicate a queued player")
check(q:Update(0, false, function() return true end) == nil and q.EndsAt == nil,
    "A queued group waits while another raid is active")
q:Update(1, true, function() return true end)
q:Leave(5)
check(q.EndsAt == 6, "Leaving behind the next group does not restart their countdown")
local group = q:Update(6, true, function() return true end)
check(group and group[1] == 1 and group[4] == 4, "The first four queued players deploy in FIFO order")
q:Commit(group)
check(#q.Players == 0 and q.EndsAt == nil, "Deployed players are removed from the queue together")
for index = 1, 4 do q:Join(index) end
q:Update(10, true, function() return true end)
q:Update(12, true, function(player) return player ~= 2 end)
check(#q.Players == 3 and q.EndsAt == nil, "A disconnect or death in the next group cancels the countdown")

local world = services.Workspace
local template = object("Folder")
world.GetChildren, world.GetDescendants, world.FindFirstChild = template.GetChildren, template.GetDescendants, template.FindFirstChild
local function model(name)
    local value = object("Model"); value.Name, value.Parent = name, world; return value
end
local function mesh(parent, name, position, size)
    local value = object("Part")
    value.Name, value.CFrame, value.Size, value.Parent = name, CFrame.new(position), size, parent
    value.Color = Color3.fromRGB(140, 140, 140)
    return value
end
local lobby = model("CacheOut_Lobby")
mesh(lobby, "Central_OriginalPlatform", Vector3.new(0, -0.12, 0), Vector3.new(42, 0.24, 80))
mesh(lobby, "Social_PlatformInlay", Vector3.new(0, 0.025, -23), Vector3.new(24, 0.05, 24))
mesh(lobby, "RaidGate_Focus_Lens", Vector3.new(0, 15.12, 29), Vector3.new(3.6, 0.08, 1.1))
mesh(lobby, "Station_EndWall_43", Vector3.new(0, 11, 43), Vector3.new(104, 22, 2))
local lobbyTransform = CFrame.new(321, 40, -278) * CFrame.Angles(0, math.pi / 3, 0)
for _, part in lobby:GetDescendants() do
    part.CFrame = lobbyTransform * CFrame.new(part.Position * Vector3.new(1.5, 1.2, 0.75))
    part.Size *= Vector3.new(1.5, 1.2, 0.75)
end
local forest = model("Forest2")
for index, position in {Vector3.new(25.8, 0, 0), Vector3.new(0, 0, 25.8), Vector3.new(-25.8, 0, 0), Vector3.new(0, 0, -25.8)} do
    mesh(forest, "Spawn" .. index .. "_Pad", position, Vector3.new(4, 0.2, 4))
end
mesh(forest, "Terrain_ArenaFloor", Vector3.new(0, -0.5, 0), Vector3.new(66, 1, 66))
local forestPedestal = mesh(forest, "CenterObjective_Pedestal", Vector3.new(0, 1.35, 0), Vector3.new(1.5, 0.9, 1.5))
mesh(forest, "Treehouse1_Deck", Vector3.new(15, 8, 15), Vector3.new(8, 0.5, 8))
local castle = model("CastleArena_SymmetricExpanded")
for index, position in {Vector3.new(-68, 0.1, 0), Vector3.new(0, 0.1, 68), Vector3.new(68, 0.1, 0), Vector3.new(0, 0.1, -68)} do
    mesh(castle, string.format("Spawn%02d_Pad__Light", index), position, Vector3.new(8, 0.2, 8))
end
local castleFloor = mesh(castle, "Enclosure_Floor__Gray", Vector3.new(0, -1, 0), Vector3.new(219.5, 2, 219.5))
local pedestal = mesh(castle, "CenterItem_Pedestal__Light", Vector3.new(0, 0.75, 0), Vector3.new(6, 1.5, 6))
local dais = mesh(castle, "UpperExtraction_Dais__Gray", Vector3.new(0, 15.5, 0), Vector3.new(36, 1, 36))
local trigger = mesh(castle, "UpperExtraction_TriggerPad__Light", Vector3.new(0, 16.05, 0), Vector3.new(12, 0.09, 12))
local roof = mesh(castle, "Enclosure_Ceiling__Gray", Vector3.new(0, 43, 0), Vector3.new(219.5, 2, 219.5))
local records = registry.Discover(world)
check(#records == 2, "The imported lobby stays separate while both complete arenas are discovered")
check(records[1].Model == forest and records[1].Definition.Id == "Forest2",
    "Forest remains in rotation when its decorative objective placeholder is deleted")
do
    local definition = records[1].Definition
    local objective, onTop = registry.FindObjective(forest, definition)
    check(objective == forestPedestal and onTop, "Missing forest placeholder falls back to the authored pedestal surface")
    local placeholder = mesh(forest, "CenterObjective_ItemPlaceholder", Vector3.new(0, 2.4, 0), Vector3.one)
    objective, onTop = registry.FindObjective(forest, definition)
    check(objective == placeholder and not onTop, "Original forest imports retain the authored placeholder position")
    placeholder:Destroy()
    forestPedestal.Parent = nil
    check(#registry.Discover(world) == 1, "Forest with neither an objective nor its fallback is still rejected")
    forestPedestal.Parent = forest
end
check(registry.Choose(records, function() return 1 end).Definition.Id == "Forest2"
    and registry.Choose(records, function() return 2 end).Definition.Id == "CastleExpanded",
    "Random selection can choose either supported map for the entire group")

do
    -- Subway and Backrooms were removed from the game: their leftover imports are deleted at startup.
    local subway, backrooms, kept = model("Abandoned_Subway"), model("Backrooms.001"), model("Forest lookout")
    local nested = object("Folder"); nested.Name, nested.Parent = "backrooms_optimized", kept
    local retired = registry.Retired(world, modules.MapConfig.RetiredModels)
    check(#retired == 3 and table.find(retired, subway) and table.find(retired, backrooms) and table.find(retired, nested)
        and not table.find(retired, kept), "Leftover imports of removed maps are singled out for deletion; other models are untouched")
    local stillListed = false
    for _, definition in modules.MapConfig.Maps do
        if definition.Id == "Subway" or definition.Id == "Backrooms" then stillListed = true end
    end
    check(not stillListed, "Subway and Backrooms are no longer in the map pool")
    subway:Destroy(); backrooms:Destroy(); kept:Destroy()
    check(#registry.Discover(world) == 2, "Removing the retired imports leaves the other maps available")
end
do
    local duplicated = {records[1], records[1], records[1], records[2]}
    local draws = 0
    local chosen = registry.Choose(duplicated, function(low, high)
        draws += 1
        check(low == 1 and high == 2, "Map-type draw has two equal tickets despite three forest imports")
        return 2
    end)
    check(chosen.Definition.Id == "CastleExpanded" and draws == 1, "Duplicate imports cannot bias the map-type probability")
end
for name, callback in actualArenaFunctions do arena[name] = callback end
arena.Initialize()
check((arena.StartPad.Position - lobbyTransform:PointToWorldSpace(Vector3.new(0, 0.22, 29 * 0.75))).Magnitude < 0.001,
    "The queue follows the moved, rotated and independently resized lobby's gate")
check((arena.GetLobbyCFrame({UserId = 0}).Position - lobbyTransform:PointToWorldSpace(Vector3.new(6, 4, -27 * 0.75))).Magnitude < 0.001,
    "Lobby respawn offsets follow current width/depth while retaining player headroom")
check(math.abs(arena.StartPad.Size.X - 15) < 0.001 and math.abs(arena.StartPad.Size.Z - 5.25) < 0.001,
    "Queue pad footprint follows lobby width and depth independently")
local decorations = arena.World:FindFirstChild("LobbyDecor")
check(decorations and #decorations:GetChildren() == 6, "Wall terminals and light strips are generated from the resized lobby wall")
for _, part in decorations:GetChildren() do
    check(not part.CanCollide and not part.CanQuery and not part.CanTouch, "Wall accent cannot block players or interactions")
end
check(lobby.Parent == world and forest.Parent.Parent.Parent == services.ServerStorage,
    "Lobby remains active while overlapping source arenas are held outside Workspace")
local castleRecord, forestRecord
for _, record in arena.Maps do
	if record.Definition.Id == "CastleExpanded" then castleRecord = record else forestRecord = record end
end
arena.Maps = {castleRecord}
do
    local savedRay = services.Workspace.Raycast
    services.Workspace.Raycast = lightingRaycast
    arena.SelectMap()
    services.Workspace.Raycast = savedRay
end
local castleLighting = checkArenaLighting(arena)
check(arena.Model == castleRecord.Model and arena.Reference.Value == arena.Model and services.Workspace.MatchMapName:find("Castle"),
    "Selecting the castle updates the active model and replicated minimap reference together")
check((arena.Center - arena.LobbyCenter).Magnitude > arena.Radius + 100,
    "The active arena is separated from the lobby even when both FBXs were imported at the origin")
check(math.abs(arena.ObjectivePosition.Y - (pedestal.Position.Y + 0.75 + 1.2)) < 0.001,
    "The castle objective sits on the lower pedestal rather than the upper extraction floor")
local exit = arena.FindExfilPosition()
check(exit and arena.ExfilSupport == dais and arena.ExfilSurface == dais and arena.ExfilRadius == nil,
    "Castle extraction uses the complete authored dais without an inner radius limit")
check(table.find(arena.GroundParams.FilterDescendantsInstances, castleFloor) ~= nil
    and table.find(arena.GroundParams.FilterDescendantsInstances, roof) == nil,
    "Castle loot placement considers walkable floors and excludes the closed ceiling")
local overlay = arena.CreateExfil(exit)
check(overlay.Transparency == 1 and overlay:GetAttribute("ExtractionArea") == "FullDeck",
    "Extraction uses an invisible anchor without a second colored floor overlay")
check(trigger.Transparency == 1 and not trigger.CanQuery and not trigger.CanCollide,
    "The obsolete small extraction marker is hidden and cannot block the floor query")
services.Workspace.Raycast = function(_, origin)
    local localPosition = dais.CFrame:PointToObjectSpace(origin)
    local onFloor = math.abs(localPosition.X) <= dais.Size.X / 2 and math.abs(localPosition.Z) <= dais.Size.Z / 2
        and origin.Y >= dais.Position.Y + dais.Size.Y / 2
    return {Instance = onFloor and dais or castleFloor}
end
local extractionRoot = {Position = exit + Vector3.new(0, 5, 0), Size = Vector3.new(2, 2, 1), Parent = {}}
local extractionBody = {HipHeight = 2}
check(arena.IsAtExfil(extractionRoot, extractionBody), "Jumping above the castle extraction marker retains extraction")
extractionRoot.Position = exit + Vector3.new(7, 3, 0)
check(arena.IsAtExfil(extractionRoot, extractionBody), "The upper floor beyond the former small circle counts for extraction")
extractionRoot.Position = exit + Vector3.new(19, 3, 0)
check(not arena.IsAtExfil(extractionRoot, extractionBody), "Leaving the full floor footprint ends extraction")
extractionRoot.Position = pedestal.Position + Vector3.new(0, 3, 0)
check(not arena.IsAtExfil(extractionRoot, extractionBody), "Capturing the cache downstairs cannot extract through the castle floor above")
check(castleFloor.Material == Enum.Material.Concrete and castleFloor.Reflectance == 0,
    "Castle surfaces use the matte greybox material without reflectance")
local lobbySpawn = arena.LobbySpawn
arena.Maps = {forestRecord}
do
    local savedRay = services.Workspace.Raycast
    services.Workspace.Raycast = lightingRaycast
    arena.SelectMap()
    services.Workspace.Raycast = savedRay
end
local forestLighting = checkArenaLighting(arena)
check(castleLighting.Parent == nil, "Switching maps removes the previous arena's lights")
check(arena.Model == forestRecord.Model and castleRecord.Model.Parent == arena.Sources and arena.Reference.Value == forestRecord.Model,
    "Switching from castle to forest removes the old arena and changes the minimap source")
check(math.abs(arena.ObjectivePosition.Y - (forestPedestal.Position.Y + forestPedestal.Size.Y / 2 + 1.2)) < 0.001
    and forestPedestal.Transparency == 0 and forestPedestal.CanCollide,
    "Forest cache spawns above the fallback pedestal without hiding or disabling its support")
check(arena.LobbySpawn == lobbySpawn and lobbySpawn.Parent == arena.World and not arena.ExfilSupport and not arena.ExfilRadius,
    "Map switches preserve the lobby respawns and clear castle-specific extraction bounds")

-- Simulate another Studio edit to the castle, then select it again.
local oldCenter, oldRadius = arena.Center, arena.Radius
arena.Maps = {castleRecord}
do
    local savedRay = services.Workspace.Raycast
    services.Workspace.Raycast = lightingRaycast
    arena.SelectMap()
    services.Workspace.Raycast = savedRay
end
check(forestLighting.Parent == nil, "Returning to the castle removes the forest's lights")
oldCenter, oldRadius = arena.Center, arena.Radius
local transform = CFrame.new(-850, 90, 640) * CFrame.Angles(0, 0.73, 0)
for _, part in castleRecord.Model:GetDescendants() do
    if part:IsA("BasePart") then
        local relative = part.CFrame + (-oldCenter)
        part.CFrame = transform * (relative + relative.Position * 1.5)
        part.Size *= 2.5
    end
end
do
    local savedRay = services.Workspace.Raycast
    services.Workspace.Raycast = lightingRaycast
    arena.SelectMap()
    services.Workspace.Raycast = savedRay
end
check(math.abs(arena.Radius - oldRadius * 2.5) < 0.001, "Arena bounds derive from the newly scaled and rotated castle markers")
local resizedLighting = checkArenaLighting(arena)
local lightsBefore = #resizedLighting:GetChildren()
do
    local savedRay = services.Workspace.Raycast
    services.Workspace.Raycast = lightingRaycast
    arena.SelectMap()
    services.Workspace.Raycast = savedRay
end
check(resizedLighting.Parent == nil and #arena.Geometry:FindFirstChild("ArenaLighting"):GetChildren() == lightsBefore,
    "Reselecting a resized map rebuilds its lighting without accumulating duplicate lights")
for index, frame in arena.Spawns do
    local target = Vector3.new(arena.ObjectivePosition.X, frame.Position.Y, arena.ObjectivePosition.Z)
    check(frame.LookVector:Dot((target - frame.Position).Unit) > 0.999,
        "Resized castle spawn " .. index .. " faces the central objective")
    local marker = registry.FindPart(arena.Model, string.format("Spawn%02d_Pad", index))
    check(not arena.Geometry:FindFirstChild("ArenaSpawn" .. index) and marker:GetAttribute("SpawnIndex") == index,
        "Resized spawn " .. index .. " reuses its source pad without a duplicate render mesh")
end
exit = arena.FindExfilPosition()
overlay = arena.CreateExfil(exit)
check((overlay.Size - dais.Size).Magnitude < 0.001 and math.abs(overlay.Size.X - 90) < 0.001,
    "The extraction anchor tracks the full resized floor without coloring it")
extractionRoot.Position = dais.CFrame:PointToWorldSpace(Vector3.new(35, dais.Size.Y / 2 + 6, 0))
check(arena.IsAtExfil(extractionRoot, extractionBody), "A jump near the resized extraction floor edge keeps progress")
extractionRoot.Position = dais.CFrame:PointToWorldSpace(Vector3.new(46, dais.Size.Y / 2 + 3, 0))
check(not arena.IsAtExfil(extractionRoot, extractionBody), "Extraction rejects positions beyond the resized floor edge")

