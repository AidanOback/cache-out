-- Makes a few of the lobby's sign lights flicker now and then.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage").Shared.LobbyDecorConfig)

local world = Workspace:WaitForChild("CacheOutWorld")
local folder = world:WaitForChild("LobbyDecor")
local fixtures = {}
-- Starts flickering one sign.
local function track(part)
	if not part:IsA("BasePart") or fixtures[part] then return end
	-- A sign's settings arrive with it, but its light can arrive a moment later,
	-- so the light is looked up each time instead of once.
	fixtures[part] = true
end
folder.DescendantAdded:Connect(track)
for _, part in folder:GetDescendants() do track(part) end
local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.08 then return end
	elapsed = 0
	local inLobby = Players.LocalPlayer:GetAttribute("InRound") ~= true
	for part in fixtures do
		if not part:IsDescendantOf(folder) then fixtures[part] = nil; continue end
		local phase = part:GetAttribute("FlickerPhase")
		if not phase then continue end
		local time = (os.clock() + phase) % Config.FlickerPeriod
		local dimmed = inLobby and time < Config.FlickerDuration
		part.LocalTransparencyModifier = dimmed and 0.65 or 0
		local light = part:FindFirstChildOfClass("PointLight")
		if light then light.Brightness = Config.LightBrightness end
	end
end)
