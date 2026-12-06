-- Studio EDIT MODE Command Bar helper. Import Backrooms_Textured.fbx first.
-- Give one BR_ MeshPart a complete SurfaceAppearance, select the map Model,
-- then paste this file into the Command Bar to share it across its visual chunks.
local Selection = game:GetService("Selection")
local History = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
assert(not RunService:IsRunning(), "Stop Play before applying the textures.")
local selected = Selection:Get()
assert(#selected == 1 and selected[1]:IsA("Model"), "Select the imported Backrooms_Textured map Model.")
local root = selected[1]
local chunks, source = {}, nil
for _, part in root:GetDescendants() do
	if not part:IsA("MeshPart") or not part.Name:match("^BR_") then continue end
	table.insert(chunks,part)
	local surface = part:FindFirstChildOfClass("SurfaceAppearance")
	if surface and surface.ColorMap ~= "" and surface.NormalMap ~= "" and surface.RoughnessMap ~= "" and surface.MetalnessMap ~= "" then
		source = source or surface
	end
end
assert(#chunks == 210, "Expected the complete 210-chunk textured export. Keep imports in separate Models.")
assert(source, "Upload Color, Normal, Roughness and Metalness PNGs into one BR_ MeshPart's SurfaceAppearance first.")
local template = source:Clone()
History:SetWaypoint("Before Backrooms PBR textures")
for _, part in chunks do
	for _, child in part:GetChildren() do if child:IsA("SurfaceAppearance") then child:Destroy() end end
	local surface = template:Clone(); surface.Name = "BackroomsPBR"; surface.Parent = part
	part.Color = Color3.new(1,1,1)
	part.Material = Enum.Material.SmoothPlastic
	part.RenderFidelity = Enum.RenderFidelity.Automatic
end
template:Destroy()
root:SetAttribute("BackroomsTextureEdition",1)
History:SetWaypoint("Applied Backrooms PBR textures")
print("Applied the shared four-map PBR set to all 210 Backrooms visual chunks. Save the place.")
