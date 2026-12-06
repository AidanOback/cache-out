-- TEMPLATE: use the generated assets/Pompeii_Island/Pompeii_ImportSetup.luau in Studio.
-- Select only the imported map, then paste the generated file into the edit-mode Command Bar.
local Data = {} --[[POMPEII_COLLISION_DATA]]
assert(Data.Boxes, "Run the generated assets/Pompeii_Island/Pompeii_ImportSetup.luau file")
local selected = game:GetService("Selection"):Get()
assert(#selected == 1 and selected[1]:IsA("Model"), "Select only the imported Pompeii model")
local map = selected[1]
local function find(name)
	local found = map:FindFirstChild(name, true)
	assert(found and found:IsA("BasePart"), "Import is missing " .. name)
	return found
end
local source = { Vector3.new(205,8.6,0), Vector3.new(0,8.6,-205), Vector3.new(-205,8.6,0) }
local target = { find("SPAWN_E_01").Position, find("SPAWN_N_01").Position, find("SPAWN_W_01").Position }
local function basis(p)
	local right = (p[2] - p[1]).Unit
	local back = right:Cross(p[3] - p[1]).Unit
	return CFrame.fromMatrix(p[1], right, back:Cross(right).Unit, back)
end
local sourceBasis, targetBasis = basis(source), basis(target)
local scale = (target[2] - target[1]).Magnitude / (source[2] - source[1]).Magnitude
local other = (target[3] - target[1]).Magnitude / (source[3] - source[1]).Magnitude
assert(scale > .001 and math.abs(other / scale - 1) < .005, "Keep the whole map uniformly scaled")
local function transform(cf)
	local localFrame = sourceBasis:ToObjectSpace(cf)
	return targetBasis * CFrame.fromMatrix(localFrame.Position * scale, localFrame.RightVector, localFrame.UpVector, -localFrame.LookVector)
end
assert((transform(CFrame.new(0,8.6,205)).Position-find("SPAWN_S_01").Position).Magnitude < scale*.1,
	"The fourth spawn is misaligned; keep all four markers attached to the complete map")
local old = map:FindFirstChild("_PompeiiNativeCollision")
assert(not old or old:GetAttribute("PompeiiGenerated"), "Existing collision folder was not created by this helper")
game:GetService("ChangeHistoryService"):SetWaypoint("Before Pompeii import setup")
local collision = Instance.new("Folder")
collision.Name = "_PompeiiNativeCollision"
collision:SetAttribute("PompeiiGenerated", true)
for _, row in Data.Boxes do
	local part = Instance.new(row[2] == "Wedge" and "WedgePart" or "Part")
	part.Name = row[1]
	if row[2] ~= "Wedge" then part.Shape = row[2] == "Cylinder" and Enum.PartType.Cylinder or row[2] == "Ball" and Enum.PartType.Ball or Enum.PartType.Block end
	part.Size = Vector3.new(table.unpack(row[3])) * scale
	part.CFrame = transform(CFrame.new(table.unpack(row[4])))
	part.Anchored, part.Transparency, part.CastShadow = true, 1, false
	part.CanCollide, part.CanQuery, part.CanTouch = true, true, false
	part.Parent = collision
end
local precise = {}
for _, name in Data.Precise do precise[name] = true end
local processed = 0
for _, object in map:GetDescendants() do
	if not object:IsA("MeshPart") then continue end
	object.Anchored = true
	object.CanCollide, object.CanQuery, object.CanTouch = precise[object.Name] == true, precise[object.Name] == true, false
	local marker = object.Name:match("^SPAWN_[ENWS]_01$") or object.Name == "EXTRACTION_Trigger"
		or object.Name == "OBJECTIVE_ExtractionItem" or object.Name == "SCALE_20_STUDS" or object.Name:match("^POMPEII_REVISION_")
	if marker then object.Transparency, object.CastShadow = 1, false end
	if object.Name:match("^WATER_") then object.CastShadow = false end
	if object.Name:match("^GLOW_") then
		object.Material = Enum.Material.Neon
		local glow = object:FindFirstChild("PompeiiOreGlow") or Instance.new("PointLight")
		glow.Name = "PompeiiOreGlow"
		glow.Color = object.Name:find("CYAN") and Color3.fromRGB(34,232,207) or Color3.fromRGB(255,126,42)
		glow.Brightness, glow.Range, glow.Shadows = 1.5, 22*scale, false
		glow.Parent = object
	end
	processed += 1
end
if old then old:Destroy() end
collision.Parent = map
map.Name = "Pompeii_Island"
map:SetAttribute("PompeiiEnvironmentPrepared", true)
map:SetAttribute("PompeiiRevision", 2)
game:GetService("ChangeHistoryService"):SetWaypoint("Pompeii environment prepared")
print(string.format("Pompeii ready: %d meshes, %d native colliders, %d precise meshes; 4 spawn markers.", processed, #Data.Boxes, #Data.Precise))
print("Environment only: connect the existing server's spawn, relic and extraction systems separately.")
