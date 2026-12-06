-- Special moves (the double jump and the scythe dash). The server checks every use, so a
-- player cannot skip the cooldown or use a move they do not have.
local Workspace = game:GetService("Workspace")
local Config = require(game:GetService("ReplicatedStorage").Shared.AbilityConfig)
local InventoryStore = require(script.Parent.InventoryStore)
local AbilityService = { States = {} }

-- Keeps track of a player's move timers. Landing on the ground gives the air jump back.
function AbilityService.Update(player)
	local state = AbilityService.States[player]
	if not state then
		state = { Ready = {}, Character = player.Character, AirJumpUsed = false }
		AbilityService.States[player] = state
	end
	local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if state.Character ~= player.Character or body and body.FloorMaterial ~= Enum.Material.Air then
		state.Character = player.Character
		state.AirJumpUsed = false
		player:SetAttribute("AirJumpUsed", false)
	end
	return state
end

-- A player asks to use a move. Returns true only if they are allowed to right now.
function AbilityService.TryUse(player, action, direction, now)
	local character = player.Character
	local body = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not InventoryStore.CanUseEquipment(player) or not body or body.Health <= 0 or not root then return nil end
	local item = InventoryStore.GetEquippedWeapon(player)
	local config = item and Config[item.Id]
	if not config or config.Action ~= action then return nil end
	local state = AbilityService.Update(player)
	if now < (state.Ready[action] or 0) then return nil end
	local velocity, duration
	local previous = root.AssemblyLinearVelocity
	if action == "DoubleJump" then
		if body.FloorMaterial ~= Enum.Material.Air or state.AirJumpUsed then return nil end
		state.AirJumpUsed = true
		player:SetAttribute("AirJumpUsed", true)
		local current = root.AssemblyLinearVelocity
		velocity, duration = Vector3.new(current.X, config.JumpSpeed, current.Z), 0
	elseif action == "Dash" then
		if typeof(direction) ~= "Vector3" or direction.Magnitude < 0.01
			or direction.Magnitude ~= direction.Magnitude or direction.Magnitude == math.huge then return nil end
		direction = direction.Unit
		local speed = config.Speed
		local requestedDistance = speed * config.Duration
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		params.RespectCanCollide = true
		local obstacle = Workspace:Blockcast(root.CFrame, Vector3.new(2, 4, 2), direction * requestedDistance, params)
		local distance = obstacle and math.max(0, obstacle.Distance - 0.35) or requestedDistance
		if distance < 1 then return nil end
		velocity, duration = direction * speed, distance / speed
		previous = obstacle and Vector3.zero or direction * speed
	else return nil end
	state.Ready[action] = now + config.Cooldown
	player:SetAttribute(action .. "ReadyAt", state.Ready[action])
	root.AssemblyLinearVelocity = velocity
	return { Character = character, Velocity = velocity, Duration = duration, Action = action,
		ExitVelocity = action == "Dash" and previous or Vector3.new(previous.X, math.min(previous.Y, 0), previous.Z) }
end

-- Forgets a player who has left.
function AbilityService.Remove(player)
	AbilityService.States[player] = nil
end

return AbilityService
