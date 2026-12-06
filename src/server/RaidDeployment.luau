-- Holds players still at their spawn pads during the countdown at the start of a raid.
-- The countdown only begins once every player has been placed.
local Deployment = { Locked = {} }

-- Freezes a player in place.
function Deployment.Lock(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	Deployment.Locked[player] = { Root = root, Anchored = root.Anchored }
	root.Anchored = true
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	player:SetAttribute("RaidStartLocked", true)
end

-- Lets a player move again.
function Deployment.Release(player)
	local state = Deployment.Locked[player]
	if state and state.Root.Parent then
		state.Root.AssemblyLinearVelocity, state.Root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		state.Root.Anchored = state.Anchored
	end
	Deployment.Locked[player] = nil
	player:SetAttribute("RaidStartLocked", false)
end

-- Starts the countdown and returns when it will end.
function Deployment.Begin(now, duration)
	Deployment.EndsAt = now + duration
	return Deployment.EndsAt
end

-- Lets everyone go and stops the countdown.
function Deployment.Cancel()
	for player in Deployment.Locked do Deployment.Release(player) end
	Deployment.EndsAt = nil
end

-- Returns true at the moment the countdown finishes and players are released.
function Deployment.Update(now)
	if not Deployment.EndsAt or now < Deployment.EndsAt then return false end
	Deployment.Cancel()
	return true
end

return Deployment
