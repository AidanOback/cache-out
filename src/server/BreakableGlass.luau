-- Windows that shatter when shot or when a player sprints into them.
-- The server decides when a pane breaks, so it breaks for everyone at the same moment.
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.GlassConfig)
local Movement = require(Shared.MovementConfig)
local Glass = {}
local samples = {}
local requests = {}
local remote = Instance.new("RemoteEvent")
remote.Name, remote.Parent = "GlassRequest", ReplicatedStorage

-- Puts one pane back the way it was before it broke.
function Glass.Restore(part)
	part:SetAttribute("Broken", false)
	part.Material, part.Color, part.Transparency = Enum.Material.Glass, Config.Color, Config.Transparency
	part.Reflectance, part.CastShadow = 0.12, false
	part.CanCollide, part.CanQuery, part.CanTouch = true, true, false
	local etching = part:FindFirstChild("GlassEtching")
	if not etching then
		etching = Instance.new("Folder"); etching.Name, etching.Parent = "GlassEtching", part
		local size = {part.Size.X, part.Size.Y, part.Size.Z}
		local normal = size[1] < size[2] and 1 or 2
		if size[3] < size[normal] then normal = 3 end
		local axes = {part.CFrame.RightVector, part.CFrame.UpVector, -part.CFrame.LookVector}
		local up = 1
		for i = 2, 3 do if math.abs(axes[i].Y) > math.abs(axes[up].Y) then up = i end end
		local width = 6 - normal - up
		for index = 1, 2 do
			local dims, offset = {0.025, 0.025, 0.025}, {0, 0, 0}
			dims[width] = size[width] * (index == 1 and 0.12 or 0.08)
			offset[width], offset[up] = -size[width] * 0.31, -size[up] * 0.30 + index * 0.16
			local stripe = Instance.new("Part")
			stripe.Name, stripe.Size = "EtchedHighlight", Vector3.new(dims[1], dims[2], dims[3])
			stripe.CFrame = part.CFrame * CFrame.new(offset[1], offset[2], offset[3])
			stripe.Anchored, stripe.CanCollide, stripe.CanQuery, stripe.CanTouch = true, false, false, false
			stripe.Material, stripe.Color, stripe.CastShadow = Enum.Material.SmoothPlastic, Color3.fromRGB(215, 237, 241), false
			stripe.Parent = etching
		end
	end
	for _, stripe in etching:GetChildren() do stripe.Transparency = 0.35 end
end

-- Repairs every pane in a map, ready for the next raid.
function Glass.Reset(model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute("BreakableGlass") then Glass.Restore(part) end
	end
end

-- Breaks one pane and throws out a few shards.
function Glass.Break(part, point, direction)
	if not part or not part:GetAttribute("BreakableGlass") or part:GetAttribute("Broken") or not part:IsDescendantOf(Workspace) then return false end
	-- Mark the pane as broken first, so two hits at the same moment cannot break it twice.
	part:SetAttribute("Broken", true)
	part.CanCollide, part.CanQuery, part.Transparency = false, false, 1
	local etching = part:FindFirstChild("GlassEtching")
	if etching then for _, stripe in etching:GetChildren() do stripe.Transparency = 1 end end
	local scale = part:GetAttribute("CityScale") or 1
	for index = 1, Config.ShardCount do
		local shard = Instance.new("WedgePart")
		shard.Name = "GlassShard"
		shard.Size = Vector3.new(0.035, 0.25 + index % 3 * 0.12, 0.2 + index % 4 * 0.09) * scale
		shard.Anchored, shard.CanCollide, shard.CanQuery, shard.CanTouch = true, false, false, false
		shard.Material, shard.Color, shard.Transparency = Enum.Material.Glass, Config.Color, 0.25
		shard.CFrame = CFrame.new(point) * CFrame.Angles(index, index * 2, index * 0.7)
		shard.Parent = Workspace
		local scatter = Vector3.new(math.sin(index * 2.4), -0.9 + math.cos(index), math.cos(index * 2.4)) * 2 * scale
		local finish = (shard.CFrame + direction * 3 * scale + scatter) * CFrame.Angles(index * 0.8, index * 0.5, index)
		TweenService:Create(shard, TweenInfo.new(Config.ShardLifetime), { CFrame = finish, Transparency = 1 }):Play()
		Debris:AddItem(shard, Config.ShardLifetime)
	end
	return true
end

-- True if a movement looks like a real sprint: fast enough, but not impossibly fast.
function Glass.CanBreakByMotion(speed, distance, dt)
	return dt > 0 and dt <= Config.MaximumSampleTime and speed >= Movement.SprintWalkSpeed - 0.01
		and speed <= Movement.MaximumMomentumSpeed + 20 and distance <= (Movement.MaximumMomentumSpeed + 20) * dt + 2
end

-- Runs many times a second. Breaks any pane a sprinting player is about to run into.
function Glass.Update(dt)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local body = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not body or body.Health <= 0 or player:GetAttribute("InRound") ~= true or player:GetAttribute("RaidStartLocked") then
			samples[player] = nil; continue
		end
		local velocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local previous = samples[player]
		samples[player] = { Root = root, Position = root.Position, Velocity = velocity }
		if not previous or previous.Root ~= root then continue end
		local delta = root.Position - previous.Position
		-- Position updates from players arrive in bursts, which can make a walk look like a sprint.
		-- The speed the physics reports is used instead.
		local speed = math.max(velocity.Magnitude, previous.Velocity.Magnitude)
		if not Glass.CanBreakByMotion(speed, delta.Magnitude, dt) then continue end
		local heading = velocity.Magnitude > 1 and velocity.Unit or previous.Velocity.Magnitude > 1 and previous.Velocity.Unit
		if not heading then continue end
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { character }
		params.RespectCanCollide = true
		-- Check the whole body along the path it moved since the last check. A wall in between stops it.
		local travel = delta + heading * speed * Config.MovementLookahead
		local hit = Workspace:Blockcast(CFrame.new(previous.Position), Vector3.new(root.Size.X * 0.9, root.Size.Y + 1, root.Size.Z * 0.9), travel, params)
		if hit then Glass.Break(hit.Instance, hit.Position, heading) end
	end
end

-- A player's own screen breaks the glass early so it feels instant. Here the server checks that
-- the pane really is the first thing in their way before breaking it for everyone.
function Glass.Request(player, part)
	local now = os.clock()
	if now < (requests[player] or 0) then return false end
	requests[player] = now + 0.04
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or not part:IsDescendantOf(Workspace)
		or not part:GetAttribute("BreakableGlass") or player:GetAttribute("InRound") ~= true
		or player:GetAttribute("RaidStartLocked") then return false end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local body = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not body or body.Health <= 0 then return false end
	local velocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if not Glass.CanBreakByMotion(velocity.Magnitude, 0, 1/60) then return false end
	if part:GetAttribute("Broken") then return true end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, {character}
	params.RespectCanCollide = true
	local distance = math.min(Config.MaximumRequestDistance, velocity.Magnitude * Config.MovementLookahead)
	local hit = Workspace:Blockcast(root.CFrame, Vector3.new(root.Size.X * 0.9, root.Size.Y + 1, root.Size.Z * 0.9), velocity.Unit * distance, params)
	return hit ~= nil and hit.Instance == part and Glass.Break(part, hit.Position, velocity.Unit)
end
RunService.Heartbeat:Connect(Glass.Update)
remote.OnServerEvent:Connect(function(player, part)
	local accepted = Glass.Request(player, part)
	if typeof(part) == "Instance" then remote:FireClient(player, part, accepted) end
end)
Players.PlayerRemoving:Connect(function(player) samples[player], requests[player] = nil, nil end)

return Glass
