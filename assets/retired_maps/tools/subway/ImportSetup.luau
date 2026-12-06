-- Run the generated assets/Abandoned_Subway/Abandoned_Subway_ImportSetup.luau in Studio EDIT mode.
local Data = {} --[[SUBWAY_DATA]]
assert(Data.Boxes, "Use the generated Subway setup file")
assert(not game:GetService("RunService"):IsRunning(), "Stop Play before setting up the map")
local selection = game:GetService("Selection"):Get()
assert(#selection == 1 and selection[1]:IsA("Model"), "Select only the complete imported Subway Model")
local map = selection[1]
local function find(name)
    local p = map:FindFirstChild(name, true)
    assert(p and p:IsA("BasePart"), "Missing Subway marker: " .. name)
    return p
end
find("SUBWAY_REVISION_1")
for _, name in Data.Markers do find(name) end
local previous = map:FindFirstChild("_SubwayNativeCollision")
assert(not previous or previous:GetAttribute("SubwayGenerated"), "Existing collision folder has unexpected contents")
local history = game:GetService("ChangeHistoryService")
history:SetWaypoint("Before Subway setup")
local ruler = find("SUBWAY_SCALE_20")
map:ScaleTo(map:GetScale() * 20 / math.max(ruler.Size.X, ruler.Size.Y, ruler.Size.Z))
local source, target = {}, {}
for i, suffix in {"A", "B", "C", "D"} do
    source[i] = Vector3.new(table.unpack(Data.SourceSpawns[i]))
    target[i] = find("SUBWAY_SPAWN_" .. suffix).Position
end
local function basis(p)
    local right = (p[2] - p[1]).Unit
    local back = right:Cross(p[3] - p[1]).Unit
    return CFrame.fromMatrix(p[1], right, back:Cross(right).Unit, back)
end
local transform = basis(target) * basis(source):Inverse()
for i = 1, 4 do
    assert((transform:PointToWorldSpace(source[i]) - target[i]).Magnitude < .1, "Keep the complete map uniformly scaled")
end
local folder = Instance.new("Folder")
folder.Name = "_SubwayNativeCollision"; folder:SetAttribute("SubwayGenerated", true)
for _, row in Data.Boxes do
    local p = Instance.new(row[2] == "Wedge" and "WedgePart" or "Part")
    p.Name = row[1]
    p.Size = Vector3.new(table.unpack(row[3]))
    p.CFrame = transform * CFrame.new(table.unpack(row[4]))
    p.Anchored, p.Transparency, p.CastShadow = true, 1, false
    p.CanCollide, p.CanQuery, p.CanTouch = true, true, false
    p.Parent = folder
end
for _, p in map:GetDescendants() do
    if not p:IsA("MeshPart") then continue end
    p.Anchored = true
    p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
    p.RenderFidelity = Enum.RenderFidelity.Automatic
    pcall(function() p.CollisionFidelity = Enum.CollisionFidelity.Box end)
    if table.find(Data.Markers, p.Name) then p.Transparency, p.CastShadow = 1, false end
    if p.Name:match("^GLOW_") then p.Material = Enum.Material.Neon end
end
for _, row in Data.Lights do
    local p = Instance.new("Part")
    p.Name = "SubwayLightAnchor"; p.Size = Vector3.new(.1,.1,.1)
    p.CFrame = transform * CFrame.new(row.position[1],row.position[3],-row.position[2])
    p.Anchored, p.Transparency, p.CastShadow = true, 1, false
    p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
    local light = Instance.new("PointLight")
    light.Color = Color3.new(table.unpack(row.color))
    light.Brightness, light.Range, light.Shadows = row.brightness, row.range, false
    light.Parent = p; p.Parent = folder
end
if previous then previous:Destroy() end
folder.Parent = map
map.Name = "Abandoned_Subway"
map:SetAttribute("SubwayPrepared", true)
history:SetWaypoint("Subway ready")
print("Subway ready: four upper spawns, upper cache, extraction inside the lower middle carriage. Restart Play after syncing the map configuration.")
