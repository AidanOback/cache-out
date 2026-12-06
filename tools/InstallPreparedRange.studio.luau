-- Run in Studio's Command Bar in EDIT mode after importing the prepared FBX.
-- Select the single top-level imported model first. Rojo must already be synced.
local RunService = game:GetService("RunService")
assert(not RunService:IsRunning(), "Stop the playtest before installing the range.")
local selection = game:GetService("Selection"):Get()
assert(#selection == 1 and selection[1]:IsA("Model"), "Select only the top-level imported range model.")
local model = selection[1]
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local Display = require(Server.ShootingRangeDisplay)
assert(Display.Layout(model) and Display.Layout(model).New, "This model is missing the four-floor range markers.")
local splitGlass = false
for _, part in model:GetDescendants() do
    if part:IsA("BasePart") and part.Name:find("__Glass") then splitGlass = true end
end
assert(splitGlass, "Import assets/ShootingRangeNew_Prepared.fbx, which separates glass from its solid frames.")
game:GetService("ChangeHistoryService"):SetWaypoint("Before installing earlier four-floor range")
local count = 0
for _, part in model:GetDescendants() do
    if part:IsA("BasePart") then
        part.Anchored = true
        if part:IsA("MeshPart") then
            -- Preserve doorways, atrium holes and stair openings.
            part.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
            count += 1
        end
    end
end
model.Name, model.Parent = "ShootingRangeNew_Prepared", workspace
model:SetAttribute("RangeSource", "ShootingRangeNew_Roblox.fbx / earlier four-floor design")
require(Server.ShootingRangeAppearance).Apply(model, Display.Layout(model).Scale)
require(Server.ShootingRangeService).RetireLegacy(model)
game:GetService("ChangeHistoryService"):SetWaypoint("Installed earlier four-floor range")
print(string.format("Prepared %d range meshes. Save the place, then Play to connect the hallway and spawn practice equipment.", count))
