-- Applies the default sky when the server starts and keeps every lamp within sensible limits.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.LightingPresets)
local Environment = require(Shared.EnvironmentLighting)
Environment.Apply(Config.Default)

-- Lamps that came with the maps are kept. New lamps are checked once they have been fully set up.
local function steadyLight(instance)
	if instance:IsA("Light") then
		Environment.ConfigureLight(instance)
	end
end
for _, instance in Workspace:GetDescendants() do steadyLight(instance) end
Workspace.DescendantAdded:Connect(function(instance)
	if instance:IsA("Light") then task.defer(steadyLight, instance) end
end)
