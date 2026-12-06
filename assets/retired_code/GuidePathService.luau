local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Pathfinding = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.GuideConfig)
local Route = require(ReplicatedStorage.Shared.GuideRoute)
local Service = {}
local states, nextRequest, busy = {}, {}, {}
local revision = 0

local function targetFor(player)
	if not player.Parent or player:GetAttribute("InRound") ~= true then return nil end
	local character = player.Character
	local body = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not body or body.Health <= 0 or not root then return nil end
	local target = Workspace:GetAttribute(Workspace:GetAttribute("ObjectiveTaken") == true and "ExfilPosition" or "ObjectivePosition")
	if typeof(target) ~= "Vector3" or (target-root.Position).Magnitude > Config.MaxRouteDistance then return nil end
	local world = Workspace:FindFirstChild("CacheOutWorld")
	local reference = world and world:FindFirstChild("ArenaReference")
	return target, character, root, body, reference and reference.Value
end

local function destroyConnector(state)
	if state.ConnectorConnection then state.ConnectorConnection:Disconnect(); state.ConnectorConnection = nil end
	if state.ConnectorPath then state.ConnectorPath:Destroy(); state.ConnectorPath = nil end
	state.Connector, state.ConnectorStart, state.ConnectorBlocked = nil, nil, false
end

local function destroyPath(state)
	if state.Connection then state.Connection:Disconnect(); state.Connection = nil end
	if state.Path then state.Path:Destroy(); state.Path = nil end
	destroyConnector(state)
end

function Service.Clear(player)
	local state = states[player]
	if state then destroyPath(state) end
	states[player], nextRequest[player] = nil, nil
end

local function queryParams()
	local exclude = {}
	for _, player in Players:GetPlayers() do if player.Character then table.insert(exclude,player.Character) end end
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, exclude
	params.RespectCanCollide = true
	return params
end

local function ground(position)
	local params = queryParams()
	local hit = Workspace:Raycast(position+Vector3.yAxis*3, -Vector3.yAxis*18, params)
	return hit and hit.Position+Vector3.yAxis*.1 or position
end

local function compute(start, finish)
	local path = Pathfinding:CreatePath(Config.Agent)
	local ok = pcall(function() path:ComputeAsync(start, finish) end)
	if not ok or path.Status ~= Enum.PathStatus.Success then path:Destroy(); return nil end
	local waypoints = path:GetWaypoints()
	if #waypoints < 2 or #waypoints > Config.MaxWaypoints then path:Destroy(); return nil end
	local points = {}
	for _, waypoint in waypoints do table.insert(points,waypoint.Position) end
	return path, points
end

local function computeGoal(start, target, current)
	local path, points = compute(start,ground(target))
	if path or not current() or Workspace:GetAttribute("ObjectiveTaken") == true then return path,points end
	-- A raised item pedestal may not itself be walkable. Reach its nearby pickup
	-- approach on the same floor, never a point underneath upstairs extraction.
	local candidates = {}
	for _, direction in {Vector3.xAxis,-Vector3.xAxis,Vector3.zAxis,-Vector3.zAxis} do
		local point = ground(target+direction*Config.ItemApproachRadius)
		if math.abs(point.Y-target.Y) <= Config.ItemApproachHeight then table.insert(candidates,point) end
	end
	table.sort(candidates,function(a,b) return (a-start).Magnitude < (b-start).Magnitude end)
	for _, point in candidates do
		local eye = point+Vector3.yAxis*3
		if Workspace:Raycast(eye,target-eye,queryParams()) then continue end
		path,points = compute(start,point)
		if path or not current() then return path,points end
	end
	return nil
end

local function install(state, path, points, start, now)
	destroyPath(state)
	state.Path, state.Points, state.Index, state.Blocked = path, points, 1, false
	state.CheckedAt, state.CheckedPosition = now, start
	revision += 1
	state.Revision = revision
	state.Connector, state.ConnectorStart = nil,nil
	state.Connection = path.Blocked:Connect(function(index)
		if index >= state.Index then state.Blocked = true end
	end)
end

local function route(player, now)
	local target, character, root, body, arena = targetFor(player)
	if not target then Service.Clear(player); return {Status="Inactive"} end
	local state = states[player]
	if not state or state.Target ~= target or state.Character ~= character or state.Arena ~= arena then
		Service.Clear(player)
		state = {Target=target, Character=character, Arena=arena}
		states[player] = state
	end
	local start = root.Position
	local feet = start-Vector3.yAxis*(body.HipHeight+root.Size.Y/2)
	local function current()
		local fresh, freshCharacter, _, _, freshArena = targetFor(player)
		return states[player] == state and fresh == target and freshCharacter == character and freshArena == arena
	end
	local projection, gap, index, remaining
	if state.Points then projection,gap,index,remaining = Route.Project(state.Points,feet); state.Index=index end
	local replace = not state.Points or state.Blocked
	local checkBest = replace or now-(state.CheckedAt or 0) >= Config.RecheckInterval
		and (start-(state.CheckedPosition or start)).Magnitude >= Config.RecheckMovement
	if checkBest then
		local path, points = computeGoal(start,target,current)
		if not current() then if path then path:Destroy() end; return {Status="Inactive"} end
		state.CheckedAt,state.CheckedPosition = now,start
		local approach = state.Connector and Route.Length(state.Connector) or gap or 0
		if path and (replace or Route.ShouldReplace((remaining or 0)+approach,Route.Length(points),Config.BetterRouteRatio,Config.BetterRouteSaving)) then
			install(state,path,points,start,now)
			projection,gap,index,remaining = Route.Project(points,feet); state.Index=index
		elseif path then path:Destroy()
		elseif replace then destroyPath(state); state.Points=nil; return {Status="NoPath",Target=target} end
	end
	if not projection then return {Status="NoPath",Target=target} end
	local approachDelta = projection+Vector3.yAxis*(body.HipHeight+root.Size.Y/2)-start
	local obstructed = approachDelta.Magnitude > .1 and Workspace:Blockcast(CFrame.new(start), Vector3.new(2,3,2),approachDelta,queryParams()) ~= nil
	if gap > Config.OffRouteDistance or obstructed then
		if state.ConnectorBlocked or not state.ConnectorStart or (start-state.ConnectorStart).Magnitude >= Config.ReconnectMovement or state.ConnectorIndex ~= index then
			local path, points = compute(start,projection)
			if not current() then if path then path:Destroy() end; return {Status="Inactive"} end
			destroyConnector(state)
			if not points then state.Blocked=true; return {Status="NoPath",Target=target} end
			state.Connector,state.ConnectorStart,state.ConnectorIndex = points,start,index
			state.ConnectorPath=path
			state.ConnectorConnection=path.Blocked:Connect(function() state.ConnectorBlocked=true end)
		end
	else destroyConnector(state) end
	local connectorLength = state.Connector and Route.Length(state.Connector) or gap
	return {Status="Ready",Target=target,Revision=state.Revision,Main=state.Points,Connector=state.Connector or {},
		Remaining=remaining+connectorLength,Join=projection}
end

function Service.Request(player)
	local now = Workspace:GetServerTimeNow()
	if busy[player] or now < (nextRequest[player] or 0) then return nil end
	nextRequest[player],busy[player] = now+Config.RequestInterval,true
	local ok,result = pcall(route,player,now)
	busy[player] = nil
	-- A join/reset during ComputeAsync must not revive a stale route or bypass rate limits.
	if player.Parent then nextRequest[player] = now+Config.RequestInterval end
	if not ok then Service.Clear(player); nextRequest[player]=now+Config.RetryInterval; return {Status="NoPath"} end
	return result
end

function Service.Start()
	if Service.Started then return end
	Service.Started = true
	local remote = Instance.new("RemoteFunction")
	remote.Name,remote.Parent = "GuidePathRequest",ReplicatedStorage
	-- Clients do not supply destinations, origins, costs, or pathfinding options.
	remote.OnServerInvoke = Service.Request
	local function watch(player)
		player.CharacterRemoving:Connect(function() Service.Clear(player) end)
		player:GetAttributeChangedSignal("InRound"):Connect(function()
			if player:GetAttribute("InRound") ~= true then Service.Clear(player) end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do watch(player) end
	Players.PlayerRemoving:Connect(Service.Clear)
end

return Service
