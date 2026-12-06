-- Run in Studio's Command Bar in EDIT mode with ONLY the newly imported Vast model selected.
-- Scoped art setup; this does not register maps, add spawns, or change live game scripts.
local Selection = game:GetService("Selection")
local selected = Selection:Get()
assert(#selected == 1 and selected[1]:IsA("Model"), "Select only the imported Pompeii Vast Model")
local model = selected[1]
assert(model:FindFirstChild("POMPEII_VAST_REVISION4", true), "This is not the new Vast edition")
local ruler = model:FindFirstChild("SCALE_20_STUDS", true)
assert(ruler and ruler:IsA("BasePart"), "Missing import scale reference")
local size = math.max(ruler.Size.X, ruler.Size.Y, ruler.Size.Z)
assert(size > 0, "Invalid reference size")
model:ScaleTo(model:GetScale() * 20 / size)

local collisionFailures = 0
for _, object in model:GetDescendants() do
    if object:IsA("BasePart") then
        local name = object.Name
        local marker = name:match("^SPAWN_[ENWS]_01$") or name == "SCALE_20_STUDS"
            or name == "POMPEII_VAST_REVISION4" or name == "EXTRACTION_Trigger"
            or name == "OBJECTIVE_ExtractionItem"
        local decorative = name:find("_DECOR_", 1, true) ~= nil
        object.Anchored = true
        object.CanCollide = not marker and not decorative
        object.CanTouch = false
        object.CanQuery = not marker and not decorative
        if marker then object.Transparency = 1 end
        if object:IsA("MeshPart") then
            object.RenderFidelity = Enum.RenderFidelity.Automatic
            if object.CanCollide then
                local ok = pcall(function()
                    object.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
                end)
                if not ok then collisionFailures += 1 end
            end
        end
        if name:match("^GLOW_") then
            object.Material = Enum.Material.Neon
            local amber = name:match("^GLOW_AMBER") ~= nil
            local glow = object:FindFirstChild("PompeiiVastOreGlow") or Instance.new("PointLight")
            glow.Name = "PompeiiVastOreGlow"
            glow.Color = amber and Color3.fromRGB(255, 148, 64) or Color3.fromRGB(76, 230, 220)
            glow.Brightness = 2
            glow.Range = 38
            glow.Shadows = false
            glow.Parent = object
        end
    end
end
model:SetAttribute("PompeiiVastArtSetup", true)
if collisionFailures > 0 then
    warn("Select SOLID meshes and set CollisionFidelity to PreciseConvexDecomposition in Properties; script could not set " .. collisionFailures)
end
print("Pompeii Vast art setup complete. Four hidden spawn anchors retained. Playtest all caves before integrating into the match system.")
