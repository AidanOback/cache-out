-- The heartbeat sensor. The server decides who a sweep reveals, so a player's device only
-- ever learns about enemies the sensor could really see.
local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage").Shared.SensorConfig)
local Inventory = require(script.Parent.InventoryStore)
local SensorService = {}
local nextPulse, lastRequest = {}, {}

-- A player asks for a sweep. Returns the nearby players it reveals, or nothing if they asked too soon.
function SensorService.Pulse(player, now, requestId)
    if typeof(requestId) ~= "number" or requestId % 1 ~= 0 or requestId < 1 or requestId > 1e9
        or requestId <= (lastRequest[player] or 0) then return nil end
    local item = Inventory.GetEquippedWeapon(player)
	local character = player.Character
	local body = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if player:GetAttribute("InRound") ~= true or not item or item.Id ~= "HeartbeatSensor"
		or not body or body.Health <= 0 or not root or now < (nextPulse[player] or 0) then return nil end
	nextPulse[player] = now + Config.RequestInterval
    lastRequest[player] = requestId
	local targets = {}
	for _, enemy in Players:GetPlayers() do
		local model = enemy.Character
		local target = model and model:FindFirstChild("HumanoidRootPart")
		local health = model and model:FindFirstChildOfClass("Humanoid")
		if enemy ~= player and enemy:GetAttribute("InRound") == true and target and health and health.Health > 0
			and (target.Position - root.Position).Magnitude <= Config.Range then
			table.insert(targets, { UserId = enemy.UserId, Position = target.Position })
		end
	end
	local bots = game:GetService("Workspace"):FindFirstChild("RaidBots")
	for _, model in bots and bots:GetChildren() or {} do
		local target, health = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChildOfClass("Humanoid")
		if target and health and health.Health > 0 and (target.Position - root.Position).Magnitude <= Config.Range then
			table.insert(targets, { UserId = model:GetAttribute("BotId"), Position = target.Position })
		end
	end
	return { Targets = targets, StartedAt = now, RequestId = requestId }
end

-- Forgets a player who has left.
function SensorService.Remove(player) nextPulse[player], lastRequest[player] = nil, nil end
return SensorService
