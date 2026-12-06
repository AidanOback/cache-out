-- Template. Run the GENERATED file in assets/Pompeii_Vast_Optimized in Studio EDIT mode.
local Data = {} --[[VAST_DATA]]
assert(Data.Boxes, "Use the generated optimized import setup file")
local selected = game:GetService("Selection"):Get()
assert(#selected == 1 and selected[1]:IsA("Model"), "Select only the imported optimized map")
local map = selected[1]
assert(map:FindFirstChild("POMPEII_VAST_OPTIMIZED_REVISION6", true), "Import the updated revision 6 map before running this helper")
local function find(name)
    local p = map:FindFirstChild(name, true)
    assert(p and p:IsA("BasePart"), "Missing marker: " .. name)
    return p
end
local ruler = find("SCALE_20_STUDS")
game:GetService("ChangeHistoryService"):SetWaypoint("Before optimized Pompeii setup")
map:ScaleTo(map:GetScale() * 20 / math.max(ruler.Size.X, ruler.Size.Y, ruler.Size.Z))
local source, target = {}, {}
for i, side in { "E", "N", "W" } do
    source[i] = Vector3.new(table.unpack(Data.SourceSpawns[i]))
    target[i] = find("SPAWN_" .. side .. "_01").Position
end
local function basis(p)
    local right = (p[2] - p[1]).Unit
    local back = right:Cross(p[3] - p[1]).Unit
    return CFrame.fromMatrix(p[1], right, back:Cross(right).Unit, back)
end
local sourceBasis, targetBasis = basis(source), basis(target)
local transform = targetBasis * sourceBasis:Inverse()
local folder = Instance.new("Folder")
folder.Name = "_PompeiiVastNativeCollision"
folder:SetAttribute("PompeiiVastGenerated", true)
local previous = map:FindFirstChild(folder.Name)
assert(not previous or previous:GetAttribute("PompeiiVastGenerated"), "Existing collision folder is not generated")
for i, row in Data.Boxes do
    local part = Instance.new("Part")
    part.Name = row[1]
    part.Shape = row[2] == "Cylinder" and Enum.PartType.Cylinder or row[2] == "Ball" and Enum.PartType.Ball or Enum.PartType.Block
    part.Size = Vector3.new(table.unpack(row[3]))
    part.CFrame = transform * CFrame.new(table.unpack(row[4]))
    part.Anchored, part.Transparency, part.CastShadow = true, 1, false
    part.CanCollide, part.CanQuery, part.CanTouch = true, true, false
    part.Parent = folder
    if i % 250 == 0 then task.wait() end
end
local precise, hulls = {}, {}
for _, name in Data.Precise do precise[name] = true end
for _, name in Data.Hulls do hulls[name] = true end
local failures = 0
for _, object in map:GetDescendants() do
    if not object:IsA("MeshPart") then continue end
    object.Anchored = true
    object.CanCollide = precise[object.Name] == true or hulls[object.Name] == true
    object.CanQuery, object.CanTouch = object.CanCollide, false
    object.RenderFidelity = Enum.RenderFidelity.Automatic
    local fidelity = precise[object.Name] and Enum.CollisionFidelity.PreciseConvexDecomposition
        or hulls[object.Name] and Enum.CollisionFidelity.Hull or Enum.CollisionFidelity.Box
    if not pcall(function() object.CollisionFidelity = fidelity end) then failures += 1 end
    local marker = object.Name:match("^SPAWN_[ENWS]_01$") or object.Name == "SCALE_20_STUDS"
        or object.Name == "EXTRACTION_Trigger" or object.Name == "OBJECTIVE_ExtractionItem"
        or object.Name == "POMPEII_VAST_OPTIMIZED_REVISION6"
    if marker then object.Transparency, object.CastShadow = 1, false end
    if object.Name:match("^WATER_") then object.CastShadow = false end
    if object.Name:match("^GLOW_") then object.Material = Enum.Material.Neon end
end
for i, row in Data.Lights do
    if i % 2 == 0 then continue end
    local p = row.position
    local anchor = Instance.new("Part")
    anchor.Name = "OreLightAnchor"
    anchor.Size = Vector3.new(.1, .1, .1)
    anchor.CFrame = transform * CFrame.new(p[1], p[3], -p[2])
    anchor.Anchored, anchor.Transparency, anchor.CastShadow = true, 1, false
    anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
    local light = Instance.new("PointLight")
    light.Color = Color3.new(table.unpack(row.color))
    light.Range, light.Brightness, light.Shadows = 30, 1.8, false
    light.Parent = anchor
    anchor.Parent = folder
end
if previous then previous:Destroy() end
folder.Parent = map
map:SetAttribute("PompeiiVastOptimizedPrepared", true)
game:GetService("ChangeHistoryService"):SetWaypoint("Optimized Pompeii ready")
if failures > 0 then
    warn("Set PHYS_ meshes to PreciseConvexDecomposition, HULL_ meshes to Hull, and other meshes to Box in Properties; some assignments were unavailable from the Command Bar.")
end
print("Optimized Pompeii: " .. #Data.Boxes .. " native colliders; " .. #Data.Precise .. " precise meshes. Environment only; current map voting was not changed.")
