-- Raid bots: computer-controlled opponents that fill the empty places in a raid.
-- RoundService decides when bots exist and what happens when one extracts.
-- This file gives each bot a body and lets it see, walk, shoot, loot chests and go for the cache.
-- Everything runs on the server, so a player's device can never control or cheat a bot.
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.BotConfig)
local RoundConfig = require(Shared.RoundConfig)
local MovementConfig = require(Shared.MovementConfig)
local WeaponConfig = require(Shared.WeaponConfig)
local Ballistics = require(Shared.WeaponBallistics)
local Catalog = require(Shared.ExtractionCatalog)
local Brain = require(script.Parent.BotBrain)
local Rig = require(script.Parent.BotRig)
local ArenaService = require(script.Parent.ArenaService)
local ChestService = require(script.Parent.ChestService)
local GroundItemService = require(script.Parent.GroundItemService)
local HealthService = require(script.Parent.HealthService)
local InventoryStore = require(script.Parent.InventoryStore)

-- List holds every bot in the current raid. Bot bodies live in a Workspace folder with this name.
-- Routes counts how the bots' route finding went this raid, for the note printed when it ends.
local Bots = { List = {}, FolderName = "RaidBots", Routes = { Found = 0, Rescued = 0, Failed = 0, Stuck = 0 } }
local random = Random.new()

-- Finds the folder that holds bot bodies, or makes it the first time.
local function folder()
	local existing = Workspace:FindFirstChild(Bots.FolderName)
	if existing then return existing end
	local created = Instance.new("Folder")
	created.Name, created.Parent = Bots.FolderName, Workspace
	return created
end

-- A random number between the two numbers in `range`.
local function between(range) return random:NextNumber(range[1], range[2]) end

-- The same direction with the up/down part removed, for working out distances along the ground.
local function flat(vector) return Vector3.new(vector.X, 0, vector.Z) end

-- How many bots are in the raid, alive or not.
function Bots.Count() return #Bots.List end

-- How many bots are still alive.
function Bots.Living()
	local count = 0
	for _, bot in Bots.List do if bot.Alive then count += 1 end end
	return count
end

-- The living bot that is holding the Golden Cache, if there is one.
function Bots.Carrier()
	for _, bot in Bots.List do if bot.Alive and bot.Extraction then return bot end end
	return nil
end

-- Snapshots living, deployed bots for the minimap sweep.
function Bots.RadarPositions()
	local positions = {}
	for _, bot in Bots.List do
		if bot.Active and bot.Alive and bot.Humanoid.Health > 0 and bot.Root.Parent then
			table.insert(positions, bot.Root.Position)
		end
	end
	return positions
end

-- Finds the bot that owns a body.
function Bots.FromModel(model)
	for _, bot in Bots.List do if bot.Model == model then return bot end end
	return nil
end

-- Picks a name no other bot in this raid is using.
local function unusedName()
	local free = {}
	for _, name in Config.Names do
		local taken = false
		for _, bot in Bots.List do if bot.BaseName == name then taken = true; break end end
		if not taken then table.insert(free, name) end
	end
	return #free > 0 and free[random:NextInteger(1, #free)] or ("Unit " .. (#Bots.List + 1))
end

-- Gives the next bot its plan for the raid. The plans are shuffled when the first bot of a
-- raid spawns and then handed out in turn, so no two bots share a plan until all are used.
local function nextStrategy()
	if #Bots.List == 0 or not Bots.StrategyOrder then
		local order = table.clone(Config.Strategies)
		for index = #order, 2, -1 do
			local other = random:NextInteger(1, index)
			order[index], order[other] = order[other], order[index]
		end
		Bots.StrategyOrder = order
	end
	return Bots.StrategyOrder[#Bots.List % #Bots.StrategyOrder + 1]
end

-- Creates one bot standing still on a raid spawn point. It starts moving when Begin is called.
function Bots.Spawn(slot, spawnFrame)
	local index = #Bots.List + 1
	local strategy = nextStrategy()
	local baseName = unusedName()
	local name = baseName .. Config.NameSuffix
	local model = Rig.Build(name, Config.Palettes[(index - 1) % #Config.Palettes + 1])
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local weaponId = Config.Weapons[random:NextInteger(1, #Config.Weapons)]
	-- These labels let other scripts recognise a bot. Bot ids are negative so they never clash with a real player's id.
	model:SetAttribute("RaidBot", true)
	model:SetAttribute("BotId", -index)
	model:SetAttribute("BotName", name)
	model:SetAttribute("BotStrategy", strategy.Id)
	humanoid.MaxHealth, humanoid.Health, humanoid.WalkSpeed = Config.MaxHealth, Config.MaxHealth, Config.WalkSpeed
	-- The gun in its hands is only for looks. If that fails, the bot still works.
	local armed, problem = pcall(Rig.Arm, model, weaponId)
	if not armed then warn("Cache Out bot weapon model could not be attached: " .. tostring(problem)) end
	model:PivotTo(spawnFrame)
	root.Anchored = true
	model.Parent = folder()
	Rig.Animate(model)
	local bot = {
		Id = -index, Name = name, BaseName = baseName, Slot = slot, Model = model, Humanoid = humanoid, Root = root,
		Head = model:FindFirstChild("Head") or root, WeaponId = weaponId, Weapon = WeaponConfig.Weapons[weaponId],
		Strategy = strategy, ChestsOpened = 0, SkippedChests = {},
		Fire = {}, Alive = true, Active = false, SpawnFrame = spawnFrame, ExfilProgress = 0, NextThink = 0,
	}
	humanoid.Died:Connect(function() Bots.OnDied(bot) end)
	table.insert(Bots.List, bot)
	return bot
end

-- Lets every bot start moving. Called when the raid countdown reaches zero.
function Bots.Begin(now)
	for _, bot in Bots.List do
		if not bot.Alive then continue end
		bot.Root.Anchored = false
		-- Keep the bot's movement on the server so no player's device can push it around.
		pcall(function() bot.Root:SetNetworkOwner(nil) end)
		bot.Active = true
		bot.ObjectiveAt = now + between(bot.Strategy.ObjectiveDelaySeconds)
		bot.NextThink = now + random:NextNumber(0, Config.ThinkInterval)
	end
end

-- Removes every bot. Called when the raid is over. It also leaves one line in the server
-- output saying how the bots' route finding went, which helps when a map gives them trouble.
function Bots.Clear()
	for _, bot in Bots.List do
		bot.Alive, bot.Active = false, false
		if bot.Model.Parent then bot.Model:Destroy() end
	end
	table.clear(Bots.List)
	Bots.StrategyOrder = nil
	local routes = Bots.Routes
	if routes.Found + routes.Rescued + routes.Failed > 0 then
		print(string.format("Cache Out bot routes this raid: %d found, %d found on a second try, %d not found, %d times stuck",
			routes.Found, routes.Rescued, routes.Failed, routes.Stuck))
	end
	Bots.Routes = { Found = 0, Rescued = 0, Failed = 0, Stuck = 0 }
end

-- Runs when a bot dies: it drops its gun, drops the cache if it had it, and its body is removed a little later.
function Bots.OnDied(bot)
	if not bot.Alive then return end
	bot.Alive, bot.Active = false, false
	local position = bot.Root.Position
	if Config.DropWeaponOnDeath then
		GroundItemService.Create(bot.WeaponId, position, { LoadedAmmo = bot.Fire.Ammo or bot.Weapon.MagazineSize })
	end
	local reward = bot.Extraction
	bot.Extraction, bot.ExfilProgress = nil, 0
	if reward then GroundItemService.Create("GoldenExtraction", position + Vector3.yAxis, Catalog.Attributes(reward)) end
	local model = bot.Model
	task.delay(Config.BodyRemoveSeconds, function() if model.Parent then model:Destroy() end end)
end

-- Finds the Golden Cache while it is lying on the ground.
function Bots.FindCache()
	local items = Workspace:FindFirstChild("GroundItems")
	for _, item in items and items:GetChildren() or {} do
		if item:GetAttribute("ItemId") == "GoldenExtraction" then return item end
	end
	return nil
end

-- Where a bot should stand to extract. Most extraction zones are a pad, and the bot stands on top.
-- Some are a ring, and then the bot stands on the ring rather than in the empty middle.
function Bots.ExfilGoal(from)
	local pad = ArenaService.ExfilPad
	if not pad or not pad.Parent then return nil end
	if pad:GetAttribute("ExtractionArea") == "FullRing" then
		local outward = flat(from - pad.Position)
		outward = outward.Magnitude > 0.1 and outward.Unit or Vector3.xAxis
		return pad.Position + outward * pad.Size.X * 0.375
	end
	return pad.Position + Vector3.yAxis * (pad.Size.Y / 2)
end

-- Lists players in the raid and any rival bots the rules allow this bot to shoot.
local function enemies(bot)
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InRound") ~= true then continue end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and root and humanoid.Health > 0 then
			table.insert(list, { Key = player, Model = character, Humanoid = humanoid, Root = root, IsPlayer = true,
				Carrier = InventoryStore.HasExtractionItem(player) })
		end
	end
	for _, other in Bots.List do
		if other == bot or not other.Alive then continue end
		local carrier = other.Extraction ~= nil
		if carrier or bot.Extraction ~= nil or Config.BotsFightEachOther then
			table.insert(list, { Key = other, Model = other.Model, Humanoid = other.Humanoid, Root = other.Root, Carrier = carrier })
		end
	end
	return list
end

-- Settings for the bot's "can I see that?" checks. They ignore the bot's own body and loose items on the ground.
local function sightParams(bot)
	if not bot.SightParams then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		bot.SightParams = params
	end
	local excluded = { bot.Model }
	local items = Workspace:FindFirstChild("GroundItems")
	if items then table.insert(excluded, items) end
	bot.SightParams.FilterDescendantsInstances = excluded
	return bot.SightParams
end

-- True when nothing solid is between a point and one part of the enemy's body.
local function clearLine(origin, part, enemy, params)
	local hit = Workspace:Raycast(origin, part.Position - origin, params)
	return hit == nil or hit.Instance:IsDescendantOf(enemy.Model)
end

-- Which part of the enemy the bot can see from its head: the body if possible, otherwise the
-- head (an enemy behind low cover still shows their head). Nothing if the enemy is hidden.
local function seenPart(bot, enemy, params)
	local origin = bot.Head.Position
	if clearLine(origin, enemy.Root, enemy, params) then return enemy.Root end
	local head = enemy.Model:FindFirstChild("Head")
	if head and clearLine(origin, head, enemy, params) then return head end
	return nil
end

-- Works out whose body a part belongs to (a shot can hit a hat, a hand or a held gun).
local function humanoidOf(part)
	local model = part and part:FindFirstAncestorOfClass("Model")
	while model do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then return humanoid end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

-- Fires one shot at the enemy, if the bot is ready to shoot.
-- The server decides whether it hits and how much damage it does. Players only see the tracer.
function Bots.Shoot(bot, enemy, now, params)
	if now < (bot.ReactUntil or 0) or not Brain.ReadyToFire(bot.Fire, bot.Weapon, Config, now, random) then return false end
	local origin = bot.Head.Position
	-- Bots mostly aim for the body. They aim for the head now and then, or when it is all they can see.
	local head = enemy.Model:FindFirstChild("Head")
	local wantsHead = random:NextNumber(0, 1) < Config.HeadAimChance or (head ~= nil and enemy.SeenPart == head)
	local aimPart = wantsHead and head or enemy.Root
	local offset = aimPart.Position - origin
	if offset.Magnitude < 0.05 then return false end
	-- Bots miss on purpose, and miss more when the target is moving fast.
	local speed = enemy.Root.AssemblyLinearVelocity and enemy.Root.AssemblyLinearVelocity.Magnitude or 0
	local direction = Ballistics.Spread(offset.Unit, Brain.AimError(Config, speed, MovementConfig.SprintWalkSpeed), random)
	local result = Workspace:Raycast(origin, direction * bot.Weapon.Range, params)
	-- Tell every player's device to draw the shot and play its report.
	local remote = ReplicatedStorage:FindFirstChild("WeaponRequest")
	if remote then
		remote:FireAllClients("Shots", { { ShooterId = bot.Id, IsBot = true, Origin = origin,
			EndPosition = result and result.Position or origin + direction * bot.Weapon.Range } }, bot.WeaponId)
	end
	-- Only hurt living raiders: not the bot itself, not practice targets, not players outside the raid.
	local humanoid = result and humanoidOf(result.Instance)
	if not humanoid or humanoid == bot.Humanoid or humanoid.Health <= 0 or humanoid.Parent:GetAttribute("RangeTarget") == true then return true end
	local victim = Players:GetPlayerFromCharacter(humanoid.Parent)
	if victim and victim:GetAttribute("InRound") ~= true then return true end
	-- A stray shot never hurts another bot unless one of the two is carrying the cache.
	local otherBot = not victim and Bots.FromModel(humanoid.Parent) or nil
	if otherBot and not (otherBot.Extraction or bot.Extraction or Config.BotsFightEachOther) then return true end
	local damage = Ballistics.DamageAtDistance(bot.Weapon, result.Distance) * Config.DamageScale
	if result.Instance.Name == "Head" then damage *= bot.Weapon.HeadshotMultiplier or 1.5 end
	HealthService.Damage(nil, humanoid, damage)
	return true
end

-- True when the bot can simply walk straight at the goal: it is close, on about the same
-- level, nothing is in the way, and there is floor under the whole line.
local function clearRun(bot, goal)
	local from = bot.Root.Position
	local offset = goal - from
	if offset.Magnitude > Config.DirectRunDistance or math.abs(offset.Y) > Config.DirectRunHeight then return false end
	if offset.Magnitude < 1 then return true end
	local params = sightParams(bot)
	local hit = Workspace:Raycast(from, offset, params)
	-- Hitting the thing the bot is walking to (a chest, a player) does not count as being blocked.
	if hit and not (hit.Position and (hit.Position - goal).Magnitude <= 4) then return false end
	for _, fraction in { 1 / 3, 2 / 3 } do
		if not Workspace:Raycast(from + offset * fraction, -Vector3.yAxis * Config.DirectRunDrop, params) then return false end
	end
	return true
end

-- True when the bot could take a few steps in a direction: no wall in the way of either
-- shoulder, and floor to stand on at the end. Reaching `goal` itself never counts as a wall.
local function openWay(bot, direction, params, goal)
	local from = bot.Root.Position
	local reach = direction * Config.SteerProbeDistance
	local shoulder = direction:Cross(Vector3.yAxis) * 1.5
	for _, side in { 1, -1 } do
		local hit = Workspace:Raycast(from + shoulder * side, reach, params)
		if hit and not (goal and (hit.Position - goal).Magnitude <= 4) then return false end
	end
	return Workspace:Raycast(from + reach, -Vector3.yAxis * (Config.DirectRunDrop + 3), params) ~= nil
end

-- Feels the way toward a goal when the bot has no route: straight on if that is clear,
-- otherwise the smallest turn that is. Returns the spot to walk to next.
local function steer(bot, goal, now)
	local position = bot.Root.Position
	local toward = flat(goal - position)
	if toward.Magnitude < 1 then return goal end
	local params = sightParams(bot)
	if now >= (bot.SteerUntil or 0) then bot.SteerSide = nil end
	local angle, side = Brain.SteerAngle(Config.SteerAngles, function(degrees)
		return openWay(bot, Brain.Turn(toward.Unit, degrees), params, goal)
	end, bot.SteerSide)
	if not angle or angle == 0 then return goal end
	-- Keep going round the obstacle the same way for a while.
	bot.SteerSide, bot.SteerUntil = side, now + Config.SteerHoldSeconds
	return position + Brain.Turn(toward.Unit, angle) * Config.SteerProbeDistance
end

-- A stuck bot steps aside for a moment before it tries again: to the side that is open, or
-- the other side from last time.
local function detour(bot, goal, now)
	local toward = flat(goal - bot.Root.Position)
	if toward.Magnitude < 0.1 then return end
	local params = sightParams(bot)
	local side = -(bot.DetourSide or (random:NextInteger(0, 1) == 0 and -1 or 1))
	if not openWay(bot, Brain.Turn(toward.Unit, 90 * side), params) and openWay(bot, Brain.Turn(toward.Unit, -90 * side), params) then
		side = -side
	end
	bot.DetourSide, bot.DetourUntil = side, now + Config.DetourSeconds
	bot.DetourPoint = bot.Root.Position + Brain.Turn(toward.Unit, 100 * side) * Config.SteerProbeDistance
end

-- The floor under a spot, or nothing if there is none within `depth` studs below it.
local function floorBelow(position, depth, params)
	local hit = Workspace:Raycast(position + Vector3.yAxis * 2, -Vector3.yAxis * (depth + 2), params)
	return hit and hit.Position or nil
end

-- Other places to aim a route at when none reaches the goal itself: the floor under the goal
-- (it may be on a pedestal), a point part of the way there (for a far goal on a big map), and
-- the floor a few steps to each side of the goal. `Partial` marks the ones that stop short.
local function routeOptions(bot, from, goal)
	local options, params = {}, sightParams(bot)
	-- Adds a spot to the list, if floor was found there. A route is aimed just above the floor.
	local function add(floor, partial)
		if floor then table.insert(options, { Position = floor + Vector3.yAxis, Partial = partial }) end
	end
	add(floorBelow(goal, 40, params), false)
	local offset = flat(goal - from)
	-- Adds the spot `distance` studs along the way to the goal, when the goal is well beyond it.
	local function leg(distance)
		if offset.Magnitude <= distance * 1.25 then return end
		local point = from + (goal - from).Unit * distance
		-- The straight line can pass under a hill or over a dip, so look for floor from well above it first.
		add(floorBelow(point + Vector3.yAxis * 60, 200, params) or floorBelow(point, 40, params), true)
	end
	leg(Config.RouteLegDistance)
	for _, side in { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) } do
		add(floorBelow(goal + side * Config.RouteGoalRing, 40, params), false)
	end
	leg(Config.RouteLegDistance / 2)
	return options
end

-- Asks Roblox for one walking route. Returns the points along it, or nothing if there is no route.
local function computeRoute(from, to)
	local points
	pcall(function()
		local path = PathfindingService:CreatePath(Config.Agent)
		path:ComputeAsync(from, to)
		if path.Status == Enum.PathStatus.Success then points = path:GetWaypoints() end
	end)
	return points
end

-- Works out a walking route to the goal. This takes a moment, so it runs in the background
-- and the bot keeps moving while it waits. If nothing reaches the goal itself, it tries the
-- spots from routeOptions, so the bot still gets most of the way there.
local function requestPath(bot, goal, now)
	if bot.PathBusy then return end
	local ticket = {}
	bot.PathBusy, bot.PathGoal, bot.PathAt, bot.PathTicket = true, goal, now, ticket
	task.spawn(function()
		local from = bot.Root.Position
		local points, partial, rescued = computeRoute(from, goal), false, false
		if not points then
			for _, option in routeOptions(bot, from, goal) do
				if not bot.Alive or bot.PathTicket ~= ticket then break end
				points = computeRoute(from, option.Position)
				if points then partial, rescued = option.Partial, true; break end
			end
		end
		bot.PathBusy = false
		-- The answer is thrown away if the bot has died or has started going somewhere else.
		if not bot.Alive or bot.PathTicket ~= ticket then return end
		local routes = Bots.Routes
		if not points then
			routes.Failed += 1
			bot.Waypoints, bot.RouteFailures = nil, (bot.RouteFailures or 0) + 1
			return
		end
		if rescued then routes.Rescued += 1 else routes.Found += 1 end
		-- The bot kept moving while the route was worked out, so start from the point nearest to it now.
		local start, nearest = 2, math.huge
		for index = 1, math.min(#points, 8) do
			local gap = flat(points[index].Position - bot.Root.Position).Magnitude
			if gap < nearest then start, nearest = index + 1, gap end
		end
		bot.Waypoints, bot.WaypointIndex, bot.PathPartial, bot.RouteFailures = points, start, partial, 0
	end)
end

-- Walks the bot toward a goal.
-- If the way is clear it walks straight there. Otherwise it follows a worked-out route around
-- walls and up stairs. While it has no route it feels its way round whatever is in front of it.
function Bots.Navigate(bot, goal, now)
	local position = bot.Root.Position
	-- Coming back to walking after doing something else: any old route is out of date.
	if now - (bot.NavigatedAt or -math.huge) > Config.StuckSeconds then
		bot.Waypoints, bot.PathGoal, bot.PathAt, bot.PathTicket = nil, nil, nil, nil
		bot.StuckFrom, bot.DetourUntil = nil, nil
	end
	bot.NavigatedAt = now
	local step = goal
	if clearRun(bot, goal) then
		bot.Waypoints, bot.PathGoal, bot.PathTicket = nil, nil, nil
	else
		-- Skip route points the bot has already reached.
		local waypoints = bot.Waypoints
		while waypoints and waypoints[bot.WaypointIndex] and flat(waypoints[bot.WaypointIndex].Position - position).Magnitude < Config.WaypointReach do
			bot.WaypointIndex += 1
		end
		-- A route that only went part of the way has run out: plan the next part from here.
		if waypoints and not waypoints[bot.WaypointIndex] and bot.PathPartial then
			bot.Waypoints, bot.PathPartial, bot.PathAt, waypoints = nil, false, nil, nil
		end
		-- Ask for a new route when the goal has moved (someone being chased) or there is none.
		-- Neither is asked too often, and a route that keeps failing is asked for less and less.
		local distance = flat(goal - position).Magnitude
		local moved = bot.PathGoal and (bot.PathGoal - goal).Magnitude or math.huge
		local since = now - (bot.PathAt or -math.huge)
		local retryWait = Config.RepathSeconds * math.min(4, 1 + (bot.RouteFailures or 0))
		if (moved > math.max(6, distance * 0.1) and since > Brain.RepathWait(Config, distance)) or (not waypoints and since > retryWait) then
			requestPath(bot, goal, now)
			waypoints = bot.Waypoints
		end
		local waypoint = waypoints and waypoints[bot.WaypointIndex]
		if waypoint then
			if waypoint.Action == Enum.PathWaypointAction.Jump then bot.Humanoid.Jump = true end
			step = waypoint.Position
		elseif not waypoints then
			step = steer(bot, goal, now)
		end
	end
	if bot.DetourPoint and now < (bot.DetourUntil or 0) then step = bot.DetourPoint end
	bot.Humanoid:MoveTo(step)
	-- A bot that has not moved for a while is stuck: it jumps, steps aside and asks for a fresh route.
	if not bot.StuckFrom or flat(bot.StuckFrom - position).Magnitude > 1.5 then
		bot.StuckFrom, bot.StuckAt = position, now
	elseif now - bot.StuckAt > Config.StuckSeconds then
		bot.Humanoid.Jump = true
		bot.Waypoints, bot.PathGoal, bot.PathAt, bot.StuckFrom = nil, nil, nil, nil
		Bots.Routes.Stuck += 1
		detour(bot, goal, now)
	end
end

-- Makes the bot stand still where it is.
local function hold(bot)
	bot.Humanoid:MoveTo(bot.Root.Position)
	bot.StuckFrom = nil
end

-- Picks somewhere to wander when the bot has nothing better to do: the cache spot, a chest or
-- a spawn point. It picks one of the few nearest, so it is not sent right across a big map.
local function roamPoint(bot, now)
	local position = bot.Root.Position
	local reached = bot.RoamPoint and flat(bot.RoamPoint - position).Magnitude < 6
	if bot.RoamPoint and not reached and now < (bot.RoamUntil or 0) then return bot.RoamPoint end
	local points = { ArenaService.ObjectivePosition }
	for chest in ChestService.Chests do if chest.Parent then table.insert(points, chest.Position) end end
	for _, frame in ArenaService.Spawns do table.insert(points, frame.Position) end
	local choices = {}
	for _, point in points do
		local distance = flat(point - position).Magnitude
		if distance >= 6 then table.insert(choices, { Position = point, Distance = distance }) end
	end
	table.sort(choices, function(a, b) return a.Distance < b.Distance end)
	local choice = choices[random:NextInteger(1, math.max(1, math.min(3, #choices)))]
	bot.RoamPoint, bot.RoamUntil = choice and choice.Position or points[1], now + Config.RoamTimeoutSeconds
	return bot.RoamPoint
end

-- Looks for a spot close by that the bot can walk straight to and see the enemy from.
-- It tries a ring of spots at each distance in the settings. A spot must have floor, nothing
-- between it and the bot, and a clear line from head height to the enemy.
local function findVantage(bot, enemy, params)
	local position = bot.Root.Position
	local eye = bot.Head.Position - position
	local ownFloor = floorBelow(position, Config.DirectRunDrop, params)
	local standing = ownFloor and (position.Y - ownFloor.Y) or 3
	local spots = {}
	for _, radius in Config.VantageRadii do
		for index = 1, Config.VantageDirections do
			local out = position + Brain.Turn(Vector3.xAxis, index * 360 / Config.VantageDirections) * radius
			local floor = floorBelow(out, Config.DirectRunDrop, params)
			if not floor or math.abs(floor.Y + standing - position.Y) > Config.DirectRunHeight then continue end
			local spot = Vector3.new(out.X, floor.Y + standing, out.Z)
			if Workspace:Raycast(position, spot - position, params) then continue end
			if clearLine(spot + eye, enemy.Root, enemy, params) then
				table.insert(spots, { Position = spot, Walk = radius, TargetDistance = (enemy.Root.Position - spot).Magnitude })
			end
		end
	end
	return Brain.PickVantage(spots)
end

-- Where to walk to get eyes on an enemy the bot knows about but cannot see.
-- When the enemy is near, that is a spot with a clear view of them, if there is one close by.
-- Otherwise it is wherever the enemy is right now.
local function approach(bot, enemy, now, params)
	if enemy.Distance > Config.VantageRange then
		bot.Vantage = nil
		return enemy.Root.Position
	end
	local reached = bot.Vantage and flat(bot.Vantage - bot.Root.Position).Magnitude < 2
	if reached or now >= (bot.VantageUntil or 0) then
		bot.Vantage, bot.VantageUntil = findVantage(bot, enemy, params), now + Config.VantageHoldSeconds
	end
	return bot.Vantage or enemy.Root.Position
end

-- Moves the bot while it fights someone it can see: closer, further away, or sideways.
-- `range` is the nearest and furthest the bot wants to be from that enemy.
local function fightMove(bot, enemy, now, range, params)
	local offset = flat(enemy.Root.Position - bot.Root.Position)
	local distance = offset.Magnitude
	local move = Brain.CombatMove(distance, range)
	if move == "Advance" then
		Bots.Navigate(bot, enemy.Root.Position, now)
	elseif distance > 0.1 then
		bot.StuckFrom = nil
		local toward = offset.Unit
		-- It only backs off if there is room behind it. With a wall or a drop there, it sidesteps.
		if move == "Retreat" and openWay(bot, -toward, params) then
			bot.Humanoid:MoveTo(bot.Root.Position - toward * Config.StrafeDistance)
		else
			if now >= (bot.StrafeUntil or 0) then
				bot.StrafeSide = random:NextInteger(0, 1) == 0 and -1 or 1
				bot.StrafeUntil = now + between(Config.StrafeSeconds)
			end
			-- It sidesteps toward open ground, not into a wall or off an edge.
			local sideways = toward:Cross(Vector3.yAxis)
			if not openWay(bot, sideways * bot.StrafeSide, params) and openWay(bot, sideways * -bot.StrafeSide, params) then
				bot.StrafeSide = -bot.StrafeSide
			end
			bot.Humanoid:MoveTo(bot.Root.Position + sideways * bot.StrafeSide * Config.StrafeDistance)
		end
	end
end

-- Captures the Golden Cache. The bot must stand next to it for as long as a player would.
local function capture(bot, cache, now)
	local offset = cache.Position - bot.Root.Position
	if flat(offset).Magnitude > Config.CaptureDistance or math.abs(offset.Y) > Config.CaptureHeight then
		bot.CaptureStartedAt = nil
		Bots.Navigate(bot, cache.Position, now)
		return
	end
	hold(bot)
	bot.CaptureStartedAt = bot.CaptureStartedAt or now
	if now - bot.CaptureStartedAt < RoundConfig.GoldenHoldDuration or not cache.Parent then return end
	bot.CaptureStartedAt = nil
	bot.Extraction = Catalog.FromAttributes(cache)
	cache:Destroy()
	ArenaService.RevealExfil()
end

-- True when a chest is still closed and this bot has not given up on it.
local function wantsChest(bot, chest)
	local state = chest and ChestService.Chests[chest]
	return state ~= nil and not state.Opened and chest.Parent ~= nil and not bot.SkippedChests[chest]
end

-- Picks the chest a looter bot goes to next: the nearest closed one.
-- It sticks with a chest once chosen, and stops looting after its limit.
local function nextChest(bot, now)
	if bot.ChestsOpened >= (bot.Strategy.ChestLimit or 0) then return nil end
	if wantsChest(bot, bot.Chest) then return bot.Chest end
	local best, bestDistance
	for chest in ChestService.Chests do
		if wantsChest(bot, chest) then
			local distance = (chest.Position - bot.Root.Position).Magnitude
			if not best or distance < bestDistance then best, bestDistance = chest, distance end
		end
	end
	bot.Chest, bot.ChestSince = best, now
	return best
end

-- Swaps the bot's gun for a better one from a chest and leaves the old gun where the new one was.
local function swapWeapon(bot, newId, dropPosition)
	GroundItemService.Create(bot.WeaponId, dropPosition, { LoadedAmmo = bot.Fire.Ammo or bot.Weapon.MagazineSize }, dropPosition)
	bot.WeaponId, bot.Weapon, bot.Fire = newId, WeaponConfig.Weapons[newId], {}
	local held = bot.Model:FindFirstChild("BotWeapon")
	if held then held:Destroy() end
	pcall(Rig.Arm, bot.Model, newId)
end

-- Walks to a chest, opens it after a short pause, and takes a better gun if there is one inside.
-- Everything else in the chest is laid out on top for anyone to take.
local function loot(bot, chest, now)
	if (chest.Position - bot.Root.Position).Magnitude > Config.LootDistance then
		bot.LootStartedAt = nil
		-- A chest the bot cannot reach is skipped so it does not try forever.
		if now - (bot.ChestSince or now) > Config.LootTimeoutSeconds then
			bot.SkippedChests[chest], bot.Chest = true, nil
			return
		end
		Bots.Navigate(bot, chest.Position, now)
		return
	end
	hold(bot)
	bot.LootStartedAt = bot.LootStartedAt or now
	if now - bot.LootStartedAt < Config.LootSeconds then return end
	bot.LootStartedAt, bot.Chest = nil, nil
	local contents = ChestService.Chests[chest].Contents
	local takeIndex = Brain.BestUpgrade(contents, bot.WeaponId, WeaponConfig.Weapons, Config.LootableWeapons)
	if not ChestService.Reveal(chest, takeIndex) then return end
	bot.ChestsOpened += 1
	if takeIndex then swapWeapon(bot, contents[takeIndex], ChestService.DisplayPosition(chest, takeIndex, #contents)) end
end

-- One round of thinking for one bot: look around, pick a target, decide what to do, then do it.
function Bots.Think(bot, now)
	local root = bot.Root
	if not root.Parent or bot.Humanoid.Health <= 0 then return end
	-- A bot that fell out of the map is put back on its spawn point.
	if ArenaService.Center and root.Position.Y < ArenaService.Center.Y - Config.FallRecoverDepth then
		bot.Model:PivotTo(bot.SpawnFrame)
		root.AssemblyLinearVelocity = Vector3.zero
		bot.Waypoints, bot.PathGoal = nil, nil
	end

	-- Look around: who is out there, who can be seen, who has the cache, and which player is nearest.
	-- HurtBy is a note HealthService leaves on the bot when a player shoots it.
	local params = sightParams(bot)
	local hurtBy = bot.Model:GetAttribute("HurtBy")
	if hurtBy then bot.Model:SetAttribute("HurtBy", nil) end
	local candidates, current, carrier, nearestPlayer = enemies(bot), nil, nil, nil
	for _, enemy in candidates do
		enemy.Distance = (enemy.Root.Position - root.Position).Magnitude
		enemy.SeenPart = enemy.Distance <= Config.SightRange and seenPart(bot, enemy, params) or nil
		enemy.Visible = enemy.SeenPart ~= nil
		enemy.Priority = enemy.Carrier
		if enemy.Key == bot.TargetKey then current = enemy end
		if enemy.Carrier then carrier = enemy end
		if enemy.IsPlayer and (not nearestPlayer or enemy.Distance < nearestPlayer.Distance) then nearestPlayer = enemy end
		-- A bot that is shot knows who did it and goes after them for a while.
		if hurtBy and enemy.IsPlayer and enemy.Key.UserId == hurtBy then
			bot.TrackKey, bot.TrackUntil = enemy.Key, now + Config.AlertSeconds
		end
	end

	-- Pick who to shoot. A new target gets a short reaction delay before the first shot.
	local enemy = Brain.PickTarget(candidates, current, Config.SightRange)
	if enemy then
		if enemy.Key ~= bot.TargetKey then
			bot.TargetKey, bot.ReactUntil, bot.Fire.BurstLeft = enemy.Key, now + between(Config.ReactionSeconds), 0
		end
		bot.LastSeen, bot.LastSeenUntil = enemy.Root.Position, now + Config.MemorySeconds
		-- It keeps track of this enemy for a while after they slip out of sight.
		if enemy.Key ~= bot.TrackKey or now + Config.TrackSeconds > (bot.TrackUntil or 0) then
			bot.TrackKey, bot.TrackUntil = enemy.Key, now + Config.TrackSeconds
		end
	else
		bot.TargetKey = nil
	end
	bot.Target = enemy
	-- While it has a target the bot is turned to face it (see Update); otherwise it faces where it walks.
	bot.Humanoid.AutoRotate = enemy == nil

	-- Who the bot is hunting without seeing them: the enemy it is keeping track of, or
	-- failing that a player who has come close.
	local tracked
	if bot.TrackKey and now < (bot.TrackUntil or 0) then
		for _, candidate in candidates do if candidate.Key == bot.TrackKey then tracked = candidate end end
	end
	if not tracked and nearestPlayer and nearestPlayer.Distance <= Config.AlertDistance then tracked = nearestPlayer end

	-- Decide what to do.
	local exfil = Bots.ExfilGoal(root.Position)
	local cache = Config.CanCapture and now >= (bot.ObjectiveAt or 0) and Bots.FindCache() or nil
	local chest = bot.Strategy.Id == "Looter" and nextChest(bot, now) or nil
	local carrierPosition = carrier and carrier.Root.Position or nil
	local mode, goal = Brain.Decide({
		HasTarget = enemy ~= nil, Carrying = bot.Extraction ~= nil,
		HuntGoal = carrierPosition and Brain.HuntGoal(root.Position, carrierPosition, exfil, Config.InterceptLead) or nil,
		PursuePosition = tracked and tracked.Root.Position or nil,
		LastSeen = now < (bot.LastSeenUntil or 0) and bot.LastSeen or nil,
		CachePosition = cache and cache.Position or nil,
		CacheClose = cache ~= nil and (cache.Position - root.Position).Magnitude <= Config.CaptureCommitDistance,
		ChestPosition = chest and chest.Position or nil,
		PlayerPosition = nearestPlayer and nearestPlayer.Root.Position or nil,
		Strategy = bot.Strategy.Id, ExfilPosition = exfil, RoamPoint = roamPoint(bot, now),
	})
	-- The label is only there so the bot's current job can be read in Studio while testing.
	if bot.Mode ~= mode then bot.Model:SetAttribute("BotMode", mode) end
	bot.Mode = mode
	bot.Humanoid.WalkSpeed = Brain.MoveSpeed(Config, mode, enemy ~= nil, goal and flat(goal - root.Position).Magnitude or nil)
	if mode ~= "Capture" then bot.CaptureStartedAt = nil end
	if mode ~= "Loot" then bot.LootStartedAt = nil end
	if mode ~= "Pursue" and mode ~= "Hunt" then bot.Vantage, bot.VantageUntil = nil, nil end

	-- Do it. The bot shoots at its target in every mode, even while running somewhere.
	if enemy then Bots.Shoot(bot, enemy, now, params) end
	if mode == "Fight" then
		fightMove(bot, enemy, now, Config.PreferredRange, params)
	elseif mode == "Hunt" then
		-- With the carrier in sight the bot pushes in close. Chasing a carrier it cannot see, it
		-- heads for somewhere it will see them from. Cutting them off, it runs for extraction.
		if enemy and enemy.Carrier then
			fightMove(bot, enemy, now, Config.HuntRange, params)
		elseif goal == carrierPosition then
			Bots.Navigate(bot, approach(bot, carrier, now, params), now)
		else
			Bots.Navigate(bot, goal, now)
		end
	elseif mode == "Pursue" then
		Bots.Navigate(bot, approach(bot, tracked, now, params), now)
	elseif mode == "Capture" then
		capture(bot, cache, now)
	elseif mode == "Loot" then
		loot(bot, chest, now)
	elseif mode == "Extract" or mode == "FightToExfil" then
		if goal and not ArenaService.IsAtExfil(root, bot.Humanoid) then Bots.Navigate(bot, goal, now) else hold(bot) end
	elseif goal then
		Bots.Navigate(bot, goal, now)
	end
end

-- Runs many times a second. Each bot thinks a few times a second and turns smoothly to face its target.
function Bots.Update(now, dt)
	for _, bot in Bots.List do
		if not bot.Active or not bot.Alive then continue end
		if now >= bot.NextThink then
			bot.NextThink = now + Config.ThinkInterval
			-- One bot's error must not stop the others, or fill the output with the same message.
			local ok, problem = pcall(Bots.Think, bot, now)
			if not ok and not Bots.ThinkErrorShown then
				Bots.ThinkErrorShown = true
				warn("Cache Out bot AI error (shown once): " .. tostring(problem))
			end
		end
		local target = bot.Target
		if target and target.Root.Parent and bot.Root.Parent then
			local position = bot.Root.Position
			local facing = flat(target.Root.Position - position)
			if facing.Magnitude > 0.5 then
				bot.Root.CFrame = bot.Root.CFrame:Lerp(CFrame.lookAt(position, position + facing), math.min(1, dt * Config.TurnSpeed))
			end
		end
	end
end

-- Call once when the server starts. Prepares the bot body in the background and starts the bots' update loop.
function Bots.Start()
	if Bots.Started then return end
	Bots.Started = true
	if not Config.Enabled then return end
	RunService.Heartbeat:Connect(function(dt) Bots.Update(Workspace:GetServerTimeNow(), dt) end)
	task.spawn(Rig.Prepare)
end

return Bots
