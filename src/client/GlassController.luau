-- Breaks windows on the player's own screen the instant they sprint into them, so it feels
-- immediate. The server then confirms the break for everyone, or the glass is put back.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.GlassConfig)
local Movement = require(ReplicatedStorage.Shared.MovementConfig)
local Glass = {}

-- Creates the controller for this player.
function Glass.new(player, remote)
	return setmetatable({Player = player, Remote = remote, Pending = {}, RetryAt = {}}, {__index = Glass})
end

-- The server answered. If it said no, the glass is put back as it was.
function Glass:Resolve(part, accepted)
	local pending = self.Pending[part]
	if not pending then return end
	if accepted then return end -- Wait for authoritative properties to replicate.
	self.Pending[part] = nil
	self.RetryAt[part] = os.clock() + Config.PredictionTimeout
	if part.Parent and not part:GetAttribute("Broken") then
		part.CanCollide, part.Transparency = pending.CanCollide, pending.Transparency
		for stripe, transparency in pending.Etching do if stripe.Parent then stripe.Transparency = transparency end end
	end
end

-- Runs every frame. Looks just ahead of a sprinting player for glass and breaks it early.
function Glass:Step()
	local now = os.clock()
	for part, pending in self.Pending do
		if not part.Parent or part:GetAttribute("Broken") then self.Pending[part] = nil
		elseif now >= pending.ExpiresAt then self:Resolve(part, false) end
	end
	for part, at in self.RetryAt do if not part.Parent or now >= at then self.RetryAt[part] = nil end end
	local player = self.Player
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local body = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not body or body.Health <= 0 or player:GetAttribute("InRound") ~= true or player:GetAttribute("RaidStartLocked") then return end
	local velocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local speed = velocity.Magnitude
	if speed < Movement.SprintWalkSpeed - 0.01 or speed > Movement.MaximumMomentumSpeed + 20 then return end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, {character}
	params.RespectCanCollide = true
	local hit = Workspace:Blockcast(root.CFrame, Vector3.new(root.Size.X * 0.9, root.Size.Y + 1, root.Size.Z * 0.9),
		velocity.Unit * math.min(Config.MaximumRequestDistance, speed * Config.MovementLookahead), params)
	local part = hit and hit.Instance
	if not part or not part:GetAttribute("BreakableGlass") or part:GetAttribute("Broken") or self.Pending[part] or self.RetryAt[part] then return end
	local pending = {CanCollide = part.CanCollide, Transparency = part.Transparency, Etching = {}, ExpiresAt = now + Config.PredictionTimeout}
	self.Pending[part] = pending
	local etching = part:FindFirstChild("GlassEtching")
	if etching then for _, stripe in etching:GetChildren() do pending.Etching[stripe] = stripe.Transparency; stripe.Transparency = 1 end end
	-- This runs before physics each frame, so the glass never stops a slide that is about to go through it.
	part.CanCollide, part.Transparency = false, 1
	self.Remote:FireServer(part)
end

-- Starts the controller.
function Glass.Start()
	local remote = ReplicatedStorage:WaitForChild("GlassRequest")
	local controller = Glass.new(Players.LocalPlayer, remote)
	remote.OnClientEvent:Connect(function(part, accepted) controller:Resolve(part, accepted) end)
	RunService.PreSimulation:Connect(function() controller:Step() end)
	return controller
end

return Glass
