-- Raid bots, the short-handed queue, and loot placement. Runs right after gameplay_cases, in the
-- lobby state that file leaves behind, and reuses its raid fixtures.
local config, brain, bots = modules.BotConfig, modules.BotBrain, modules.BotService
local ballistics, queueModule = modules.WeaponBallistics, modules.RaidQueue
local stubRandom = { NextInteger = function(_, minimum) return minimum end, NextNumber = function(_, minimum) return minimum end }

-- Queue: waits for a full roster, or starts short-handed once a player has waited their own fill time.
do
	local q = queueModule.new(4, 0, 20)
	local a, b, c, d = {}, {}, {}, {}
	local function valid() return true end
	check(q:FillAt() == nil and q:Update(0, true, valid) == nil, "An empty queue never starts or schedules a bot fill")
	q:Join(a, 100)
	check(q:Update(100, true, valid) == nil and q:FillAt() == 120 and q:FillAtFor(a) == 120, "A queued player waits 20 seconds from their own join before bots fill")
	check(q:Update(119.9, true, valid) == nil, "A short-handed queue does not start before the fill time")
	local roster = q:Update(120, true, valid)
	check(roster and #roster == 1 and roster[1] == a, "After 20 seconds a single player starts with a roster of one")
	q:Join(b, 120.05)
	roster = q:Update(120.1, true, valid)
	check(roster and #roster == 2 and roster[2] == b, "A player who joins a short-handed roster is included in it")
	check(q:Update(121, false, valid) == nil, "A short-handed roster never starts while a raid is unavailable")
	q:Join(c, 121); q:Join(d, 121)
	roster = q:Update(121.1, true, valid)
	check(roster and #roster == 4 and q:FillAt() == nil, "A full queue starts with four players and schedules no bot fill")
	q:Commit(roster)
	q:Update(122, true, valid)
	check(q:FillAtFor(a) == nil and q:FillAtFor(b) == nil, "Starting a raid clears its players' timers")

	-- Every player's 20 seconds runs from their own join, not from when the lobby first had a queue.
	q:Join(a, 200)
	q:Join(b, 212)
	q:Update(212, true, valid)
	check(q:FillAtFor(a) == 220 and q:FillAtFor(b) == 232 and q:FillAt() == 220, "Each queued player has their own timer; the raid starts on the earliest one")
	q:Leave(a)
	check(q:Update(221, true, valid) == nil and q:FillAt() == 232,
		"When the longest-waiting player leaves, the player left behind keeps their own full 20 seconds")
	q:Join(a, 222)
	q:Update(222, true, valid)
	check(q:FillAtFor(a) == 242 and q:FillAt() == 232, "Leaving and queueing again starts that player's timer from zero")
	roster = q:Update(232, true, valid)
	check(roster and #roster == 2 and roster[1] == b and roster[2] == a, "When one player's wait ends, everyone queued goes into that raid together")
	q:Commit(roster)
	q:Join(c)
	q:Update(300, true, valid)
	check(q:FillAtFor(c) == 320, "A join without a timestamp is timed from the next queue update")
	q:Leave(c)
	check(q:Update(400, true, valid) == nil and q:FillAt() == nil, "Leaving the queue cancels the pending bot fill")
	local classic = queueModule.new(4, 0)
	classic:Join(a, 0)
	check(classic:Update(0, true, valid) == nil and classic:Update(1000, true, valid) == nil and classic:FillAt() == nil,
		"Without a fill time the queue still requires four players")
end

-- Brain: what a bot chooses to do.
do
	local exfil, cache, roam, seen = Vector3.new(9, 0, 9), Vector3.new(1, 0, 1), Vector3.new(5, 0, 5), Vector3.new(7, 0, 7)
	local mode, goal = brain.Decide({ HasTarget = true, RoamPoint = roam, CachePosition = cache })
	check(mode == "Fight" and goal == nil, "A bot that sees an enemy fights before anything else")
	mode, goal = brain.Decide({ Carrying = true, ExfilPosition = exfil, CachePosition = cache })
	check(mode == "Extract" and goal == exfil, "A bot carrying the cache walks to extraction")
	mode, goal = brain.Decide({ Carrying = true, HasTarget = true, ExfilPosition = exfil })
	check(mode == "FightToExfil" and goal == exfil, "A carrier keeps heading to extraction while it fights")
	mode, goal = brain.Decide({ LastSeen = seen, CachePosition = cache, RoamPoint = roam })
	check(mode == "Search" and goal == seen, "A bot checks where it last saw an enemy before returning to the objective")
	mode, goal = brain.Decide({ CachePosition = cache, RoamPoint = roam })
	check(mode == "Capture" and goal == cache, "A bot goes for the cache when it is on the ground")
	local hunt, chest, player = Vector3.new(3, 0, 3), Vector3.new(4, 0, 4), Vector3.new(6, 0, 6)
	mode, goal = brain.Decide({ HuntGoal = hunt, HasTarget = true, LastSeen = seen, CachePosition = cache, ChestPosition = chest,
		PlayerPosition = player, Strategy = "Looter", RoamPoint = roam })
	check(mode == "Hunt" and goal == hunt, "When someone else holds the cache, a bot drops everything else to stop them")
	mode, goal = brain.Decide({ Carrying = true, HuntGoal = hunt, ExfilPosition = exfil })
	check(mode == "Extract" and goal == exfil, "The bot holding the cache does not hunt itself: it extracts")
	mode, goal = brain.Decide({ Strategy = "Looter", ChestPosition = chest, PlayerPosition = player, RoamPoint = roam })
	check(mode == "Loot" and goal == chest, "A looter heads for the nearest closed chest")
	mode, goal = brain.Decide({ Strategy = "Hunter", ChestPosition = chest, PlayerPosition = player, RoamPoint = roam })
	check(mode == "Stalk" and goal == player, "A hunter heads straight for the nearest player")
	mode, goal = brain.Decide({ Strategy = "Looter", PlayerPosition = player, RoamPoint = roam })
	check(mode == "Stalk" and goal == player, "A looter with no chests left goes after players instead of wandering")
	mode, goal = brain.Decide({ Strategy = "Hunter", CachePosition = cache, PlayerPosition = player })
	check(mode == "Capture" and goal == cache, "Once its wait is over, any bot goes for a cache that is still on the ground")
	mode, goal = brain.Decide({ RoamPoint = roam })
	check(mode == "Roam" and goal == roam, "A bot with nothing to do wanders")

	-- Hunting a player the bot knows about but cannot see.
	local hunted = Vector3.new(8, 0, 8)
	mode, goal = brain.Decide({ PursuePosition = hunted, LastSeen = seen, CachePosition = cache, ChestPosition = chest,
		PlayerPosition = player, Strategy = "Looter", RoamPoint = roam })
	check(mode == "Pursue" and goal == hunted, "A bot that knows where a hidden enemy is goes after them before the cache or a chest")
	mode, goal = brain.Decide({ PursuePosition = hunted, HasTarget = true })
	check(mode == "Fight", "An enemy in plain sight is fought, not chased")
	mode, goal = brain.Decide({ PursuePosition = hunted, HuntGoal = hunt })
	check(mode == "Hunt" and goal == hunt, "Stopping the cache carrier still comes before chasing anyone else")
	mode, goal = brain.Decide({ PursuePosition = hunted, LastSeen = seen, CachePosition = cache, CacheClose = true })
	check(mode == "Capture" and goal == cache, "A bot that is almost at the cache grabs it before chasing a hidden enemy")
	mode, goal = brain.Decide({ PursuePosition = hunted, CacheClose = true })
	check(mode == "Pursue", "Being near where the cache was means nothing once it is gone")

	-- Speed: flat out after the carrier, running to close in or cover distance, walking to shoot or carry.
	local speeds = { WalkSpeed = 18, TravelWalkSpeed = 25, HuntWalkSpeed = 26, TravelDistance = 60 }
	check(brain.MoveSpeed(speeds, "Hunt", true, 5) == 26 and brain.MoveSpeed(speeds, "Pursue", false, 5) == 25
		and brain.MoveSpeed(speeds, "Stalk", false, 5) == 25, "Bots run when they hunt the carrier or close in on a player")
	check(brain.MoveSpeed(speeds, "Capture", false, 200) == 25 and brain.MoveSpeed(speeds, "Capture", false, 30) == 18
		and brain.MoveSpeed(speeds, "Roam", false, nil) == 18, "Bots run to a far goal and walk to a near one")
	check(brain.MoveSpeed(speeds, "Fight", true, nil) == 18 and brain.MoveSpeed(speeds, "Extract", false, 500) == 18
		and brain.MoveSpeed(speeds, "FightToExfil", true, 500) == 18, "Bots walk while they shoot and while they carry the cache")
	local pacing = { ChaseRepathSeconds = 0.6, ChaseRepathPerStuds = 60, ChaseRepathMaxSeconds = 4 }
	check(math.abs(brain.RepathWait(pacing, 0) - 0.6) < 1e-9 and math.abs(brain.RepathWait(pacing, 120) - 2.6) < 1e-9
		and brain.RepathWait(pacing, 5000) == 4, "A far-off moving target is re-routed to less often, up to a limit")

	-- Steering round an obstacle when no route is known.
	local ahead = Vector3.new(1, 0, 0)
	local quarter, back = brain.Turn(ahead, 90), brain.Turn(ahead, 180)
	check(math.abs(quarter.X) < 1e-9 and math.abs(math.abs(quarter.Z) - 1) < 1e-9 and math.abs(back.X + 1) < 1e-9
		and math.abs(brain.Turn(ahead, -90).Z + quarter.Z) < 1e-9, "Turning a direction keeps its length and mirrors left and right")
	local turns = { 0, 35, 70, 105, 140 }
	local function open(...)
		local set = {}
		for _, degrees in { ... } do set[degrees] = true end
		return function(degrees) return set[degrees] == true end
	end
	local angle, side = brain.SteerAngle(turns, open(0, 35, -35), nil)
	check(angle == 0 and side == nil, "A bot with a clear way ahead walks straight on")
	angle, side = brain.SteerAngle(turns, open(-35, 70, -70), nil)
	check(angle == -35 and side == -1, "A blocked bot takes the smallest turn that is clear")
	angle, side = brain.SteerAngle(turns, open(-35, 70), 1)
	check(angle == 70 and side == 1, "A bot going round an obstacle keeps to the same side")
	angle, side = brain.SteerAngle(turns, open(-105), 1)
	check(angle == -105 and side == -1, "It only changes side when its own side is blocked all the way round")
	angle, side = brain.SteerAngle(turns, open(), 1)
	check(angle == nil, "A bot boxed in on every side is told there is no clear way")

	-- Picking a spot with a clear view.
	local nearSpot, farSpot, closerSpot = Vector3.new(1, 0, 0), Vector3.new(2, 0, 0), Vector3.new(3, 0, 0)
	check(brain.PickVantage({ { Position = farSpot, Walk = 16, TargetDistance = 20 }, { Position = nearSpot, Walk = 8, TargetDistance = 30 } }) == nearSpot,
		"A bot takes the shortest step that gives it a clear view")
	check(brain.PickVantage({ { Position = nearSpot, Walk = 8, TargetDistance = 30 }, { Position = closerSpot, Walk = 8, TargetDistance = 22 } }) == closerSpot,
		"Between two equal steps it takes the one nearer the enemy")
	check(brain.PickVantage({}) == nil, "With no such spot the bot has to walk round")

	-- Stopping the carrier: cut them off at extraction when the bot can clearly get there first.
	local extraction, farCarrier, nearCarrier = Vector3.new(0, 0, 0), Vector3.new(100, 0, 0), Vector3.new(20, 0, 0)
	check(brain.HuntGoal(Vector3.new(20, 0, 0), farCarrier, extraction, 30) == extraction,
		"A bot much nearer to extraction than the carrier waits there to cut them off")
	check(brain.HuntGoal(Vector3.new(90, 0, 0), farCarrier, extraction, 30) == farCarrier,
		"A bot with no head start runs straight at the carrier")
	check(brain.HuntGoal(Vector3.new(0, 0, 0), nearCarrier, extraction, 30) == nearCarrier,
		"Once the carrier is nearly at extraction every bot goes straight for them")
	check(brain.HuntGoal(Vector3.new(5, 0, 0), farCarrier, nil, 30) == farCarrier,
		"With no extraction known the bot simply chases the carrier")

	-- Chest upgrades.
	local guns = modules.WeaponConfig.Weapons
	check(brain.WeaponPower(guns.HeavyAR) > brain.WeaponPower(guns.Pistol) and brain.WeaponPower(nil) == 0, "Guns are ranked by damage and fire rate")
	check(brain.BestUpgrade({ "Medkit", "HeavyAR", "Deagle" }, "Pistol", guns, config.LootableWeapons) == 2,
		"A bot takes the strongest usable gun in a chest")
	check(brain.BestUpgrade({ "Pistol", "Medkit" }, "HeavyAR", guns, config.LootableWeapons) == nil
		and brain.BestUpgrade({ "Sniper", "Shotgun" }, "Pistol", guns, config.LootableWeapons) == nil,
		"A bot keeps its gun when the chest has nothing better that it can use")
	check(brain.CombatMove(60, { 16, 42 }) == "Advance" and brain.CombatMove(8, { 16, 42 }) == "Retreat"
		and brain.CombatMove(30, { 16, 42 }) == "Strafe", "Bots close in, back off, or strafe to hold their preferred range")
	local still = brain.AimError(config, 0, 28)
	check(still == config.AimErrorDegrees and brain.AimError(config, 28, 28) == still + config.MovingAimErrorDegrees
		and brain.AimError(config, 500, 28) == still + config.MovingAimErrorDegrees, "Moving targets are harder for bots to hit, up to a cap")

	local near, far = { Distance = 20, Visible = true }, { Distance = 60, Visible = true }
	local hidden, distant = { Distance = 5, Visible = false }, { Distance = 500, Visible = true }
	check(brain.PickTarget({ far, near, hidden, distant }, nil, 120) == near, "Bots target the nearest enemy they can actually see")
	check(brain.PickTarget({ hidden, distant }, nil, 120) == nil, "Hidden enemies and enemies beyond sight range are ignored")
	local held = { Distance = 24, Visible = true }
	check(brain.PickTarget({ near, held }, held, 120) == held, "A bot keeps its current target while it is nearly as close")
	check(brain.PickTarget({ near, far }, far, 120) == near, "A bot switches when another enemy is clearly closer")
	local carrier = { Distance = 90, Visible = true, Priority = true }
	check(brain.PickTarget({ near, far, carrier }, near, 120) == carrier, "The cache carrier is shot first, even when someone else is closer")
	check(brain.PickTarget({ near, { Distance = 90, Visible = false, Priority = true } }, nil, 120) == near,
		"A carrier the bot cannot see does not stop it defending itself")
end

-- Brain: trigger discipline.
do
	local weapon = { MagazineSize = 4, Rpm = 600 }
	local tuning = { BurstShots = { 2, 2 }, BurstPauseSeconds = { 1, 1 }, FireRateScale = 0.5, ReloadSeconds = 2 }
	local state, shots = {}, {}
	local clock = 0
	while clock < 6.001 do
		if brain.ReadyToFire(state, weapon, tuning, clock, stubRandom) then table.insert(shots, math.floor(clock * 100 + 0.5) / 100) end
		clock += 0.05
	end
	-- 600 RPM at half rate is one round every 0.2 s; bursts of two with a one second pause.
	check(shots[1] == 0 and shots[2] == 0.2, "A burst fires at the weapon's scaled rate")
	check(shots[3] == 1.4 and shots[4] == 1.6, "Bots pause between bursts")
	check(shots[5] and shots[5] >= shots[4] + 1.2 + 2 - 0.051, "An empty magazine forces a reload before the next shot")
	check(state.Ammo ~= nil and state.Ammo <= weapon.MagazineSize, "Bot ammunition never exceeds the magazine")
end

-- Shared ballistics: the same falloff for players and bots.
do
	local rifle = modules.WeaponConfig.Weapons.BalancedAR
	check(ballistics.DamageAtDistance(rifle, 10) == rifle.Damage, "Shots inside the falloff start deal full damage")
	check(math.abs(ballistics.DamageAtDistance(rifle, rifle.Range) - rifle.Damage * rifle.MinimumDamageScale) < 1e-9,
		"Shots at maximum range deal the minimum damage")
	local middle = ballistics.DamageAtDistance(rifle, (rifle.FalloffStart + rifle.Range) / 2)
	check(middle < rifle.Damage and middle > rifle.Damage * rifle.MinimumDamageScale, "Damage falls off between the two")
	local forward = Vector3.new(0, 0, -1)
	check(ballistics.Spread(forward, 0, stubRandom) == forward, "Zero spread leaves the aim untouched")
	local wide = ballistics.Spread(forward, 10, { NextNumber = function(_, _, maximum) return maximum end })
	check(math.abs(wide.Magnitude - 1) < 1e-9 and math.abs(math.deg(math.acos(wide:Dot(forward))) - 10) < 1e-6,
		"Spread never tilts a shot by more than the stated angle")
end

-- Chest loot rests on top of the opened chest.
do
	local chest = object("Part")
	chest.Size, chest.CFrame = Vector3.new(3.8, 1.65, 2.5), CFrame.new(40, 10, -7)
	local single = modules.ChestService.DisplayPosition(chest, 1, 1)
	check(single.X == 40 and single.Z == -7 and single.Y > 10 + 1.65 / 2, "A chest's item is shown centred above the chest body")
	local left, right = modules.ChestService.DisplayPosition(chest, 1, 2), modules.ChestService.DisplayPosition(chest, 2, 2)
	check(left.Y == single.Y and math.abs(left.X - right.X) > 1 and math.abs(left.X - 40) < 1.9 and math.abs(right.X - 40) < 1.9,
		"Several items are spread along the chest without leaving it")
end

-- A full bot-filled raid, driven through the real round service.
do
	local world, heartbeat = services.Workspace, services.RunService.Heartbeat
	local created = {}
	local previousCreate = modules.GroundItemService.Create
	modules.GroundItemService.Create = function(itemId, position, attributes) table.insert(created, { Id = itemId, Position = position, Attributes = attributes }) end
	now += 6; heartbeat:Fire(6)
	check(world.RoundPhase == "Waiting" and bots.Count() == 0 and winner:GetAttribute("QueueFillAt") == nil, "No bots exist and no fill is pending in an empty lobby")
	joinAtPad(winner)
	now += 0.1; heartbeat:Fire(0.1)
	check(winner:GetAttribute("Queued") and world.QueueCount == 1 and winner:GetAttribute("QueueFillAt") == nil,
		"With bots switched off a lone player just waits")
	config.Enabled = true
	now += 0.1; heartbeat:Fire(0.1)
	local fillAt = winner:GetAttribute("QueueFillAt")
	check(fillAt ~= nil and fillAt > now and fillAt <= now + config.FillAfterSeconds, "With bots on, the queued player is told when they will join")
	check(loser:GetAttribute("QueueFillAt") == nil and world.QueueFillAt == nil,
		"The bot countdown belongs to the player who queued: nobody else in the lobby is shown one")
	now = fillAt - 0.5; heartbeat:Fire(0.1)
	check(world.RoundPhase == "Waiting" and not winner:GetAttribute("InRound"), "The raid does not start before the 20 second wait is over")
	now = fillAt + 0.1; heartbeat:Fire(0.1)
	check(world.RoundPhase == "Voting", "After the wait, a single queued player gets the map vote")
	now += 8; heartbeat:Fire(8)
	check(world.RoundPhase == "Countdown" and winner:GetAttribute("InRound") and bots.Count() == 3,
		"The raid deploys one player and three bots: four raiders in total")
	check(#bots.RadarPositions() == 0, "The UAV does not reveal bots waiting on deployment pads")
	local playerSpawn = winnerRoot.CFrame.Position
	local seen = {}
	for _, bot in bots.List do
		local position = bot.Root.CFrame.Position
		local key = position.X .. "," .. position.Z
		check(bot.Root.Anchored and not bot.Active and not seen[key]
			and (position.X ~= playerSpawn.X or position.Z ~= playerSpawn.Z), "Each bot is frozen on its own spawn during the countdown: " .. bot.Name)
		seen[key] = true
		check(bot.Model:GetAttribute("RaidBot") == true and bot.Id < 0 and bot.Model:GetAttribute("BotId") == bot.Id
			and bot.Humanoid.Health == config.MaxHealth and bot.Weapon ~= nil and bot.Name:find(config.NameSuffix, 1, true) ~= nil,
			"Each bot has a body, a negative id, full health, a weapon and a labelled name: " .. bot.Name)
	end
	local healthBefore = bots.List[1].Humanoid.Health
	modules.HealthService.Damage(winner, bots.List[1].Humanoid, 50)
	check(bots.List[1].Humanoid.Health == healthBefore, "Bots cannot be damaged during the deployment countdown")
	now += 5; heartbeat:Fire(5)
	check(world.RoundPhase == "Active" and not winner:GetAttribute("RaidStartLocked"), "The countdown releases the player")
	for _, bot in bots.List do
		check(bot.Active and not bot.Root.Anchored and bot.ObjectiveAt >= now + bot.Strategy.ObjectiveDelaySeconds[1],
			"The countdown releases the bot and delays its run at the cache: " .. bot.Name)
	end
	do
		local plans = {}
		for _, bot in bots.List do plans[bot.Strategy.Id] = true end
		check(plans.Rusher and plans.Hunter and plans.Looter, "Three bots in one raid each get a different plan")
	end
	now += 0.1; heartbeat:Fire(0.1)
	check(world.RaidPlayersAlive == 4 and not winner:GetAttribute("SoloSurvivor"), "Living bots count as opponents: the player is not a solo survivor")
	local scan = bots.RadarPositions()
	check(#scan == 3 and table.find(scan, bots.List[1].Root.Position) and table.find(scan, bots.List[3].Root.Position),
		"The UAV includes every living bot, even before anyone picks up the cache")

	-- Eliminating a bot: saved kill, dropped weapon, one fewer opponent.
	local killsBefore = modules.ProgressionService.State(winner).Kills
	local victim = bots.List[1]
	table.clear(created)
	modules.HealthService.Damage(winner, victim.Humanoid, 500)
	check(not victim.Alive and bots.Living() == 2, "A player can eliminate a bot")
	check(#bots.RadarPositions() == 2 and not table.find(bots.RadarPositions(), victim.Root.Position),
		"The next UAV sweep drops an eliminated bot while its body is still on the map")
	check(modules.ProgressionService.State(winner).Kills == killsBefore + 1, "Eliminating a bot counts as a kill for the player")
	check(#created == 1 and created[1].Id == victim.WeaponId and created[1].Attributes.LoadedAmmo ~= nil, "An eliminated bot drops its weapon as loot")
	now += 0.1; heartbeat:Fire(0.1)
	check(world.RaidPlayersAlive == 3, "The alive count drops when a bot is eliminated")

	-- A bot carrying the cache drops it when eliminated.
	local carrier = bots.List[2]
	carrier.Extraction = table.clone(catalog.Items[10])
	check(bots.Carrier() == carrier, "The bot holding the cache is the carrier")
	now += 0.1; heartbeat:Fire(0.1)
	check(world.MatchCarrierName == carrier.Name and world.ObjectiveTaken == true, "The HUD names a bot carrier and marks the objective taken")
	table.clear(created)
	modules.HealthService.Damage(winner, carrier.Humanoid, 500)
	local droppedCache
	for _, drop in created do if drop.Id == "GoldenExtraction" then droppedCache = drop end end
	check(droppedCache and droppedCache.Attributes.ItemIndex == 10 and bots.Carrier() == nil,
		"An eliminated bot carrier drops the same cache for players to take")

	-- The last bot extracts: every player loses and the raid is cleaned up.
	local last = bots.List[3]
	last.Extraction = table.clone(catalog.Items[10])
	last.Root.Inside = true
	table.clear(networkEvents)
	now += 1; heartbeat:Fire(1)
	local alert
	for _, event in networkEvents do if event.Action == "ExtractionAlert" and event.Value then alert = event.Value end end
	check(alert and alert.UserId == last.Id and alert.Name == last.Name and alert.Inside == true and winner:GetAttribute("InRound"),
		"Players are warned while a bot is extracting")
	last.Root.Inside = false
	now += 0.5; heartbeat:Fire(0.5)
	check(last.ExfilProgress == 0, "A bot's extraction progress decays when it leaves the zone, like a player's")
	last.Root.Inside = true
	now += 19.9; heartbeat:Fire(19.9)
	check(winner:GetAttribute("InRound"), "A bot must hold the zone for the full extraction time")
	table.clear(networkEvents)
	now += 0.1; heartbeat:Fire(0.1)
	local result
	for _, event in networkEvents do if event.Action == "Result" and event.Player == winner then result = event.Value end end
	check(result and result.Won == false and result.Reason == "OpponentExtracted" and result.Text:find(last.Name, 1, true) ~= nil,
		"When a bot extracts, the player is told which bot won the raid")
	check(not winner:GetAttribute("InRound") and bots.Count() == 0 and world.RoundPhase == "Waiting",
		"A bot extraction returns the player to the lobby and removes every bot")
	check(#inventory.GetState(winner).SecuredCosmetics >= 0 and not inventory.HasExtractionItem(winner), "The player keeps nothing from a raid a bot won")

	-- Two players wait together: two bots fill the rest. A player quitting during the countdown does not cancel it.
	now += 6; heartbeat:Fire(6)
	local loserBody = loser.Character:FindFirstChildOfClass("Humanoid")
	loserBody.Health = 150 -- eliminated at the end of gameplay_cases
	joinAtPad(winner); joinAtPad(loser)
	now += 0.1; heartbeat:Fire(0.1)
	now += config.FillAfterSeconds; heartbeat:Fire(0.1)
	now += 8.1; heartbeat:Fire(8.1)
	check(world.RoundPhase == "Countdown" and bots.Count() == 2 and winner:GetAttribute("InRound") and loser:GetAttribute("InRound"),
		"Two queued players are joined by two bots")
	loserBody.Health = 0; loserBody.Died:Fire(); loserBody.Health = 150
	now += 0.1; heartbeat:Fire(0.1)
	check(winner:GetAttribute("InRound") and world.RoundPhase == "Countdown", "A bot-filled raid continues when one player drops out before the start")
	now += 5; heartbeat:Fire(5)
	check(world.RoundPhase == "Active" and bots.Living() == 2, "The remaining player starts the raid against the bots")
	-- The player dies: the raid ends and the bots are removed.
	winnerBody.Health = 0; winnerBody.Died:Fire(); winnerBody.Health = 150
	now += 0.1; heartbeat:Fire(0.1)
	check(bots.Count() == 0 and world.RoundPhase == "Waiting", "Bots are removed as soon as no player is left in the raid")

	-- Bots that cannot be created (the Studio "C0 is read only" crash) must never leave a player
	-- frozen at their spawn on "Deploying": the countdown starts and the raid runs without them.
	now += 6; heartbeat:Fire(6)
	local realSpawn = bots.Spawn
	bots.Spawn = function() error("Unable to assign property C0. Property is read only") end
	joinAtPad(winner)
	now += 0.1; heartbeat:Fire(0.1)
	now += config.FillAfterSeconds; heartbeat:Fire(0.1)
	now += 8.1; heartbeat:Fire(8.1)
	check(world.RoundPhase == "Countdown" and world.RaidStartsAt ~= nil and bots.Count() == 0 and winner:GetAttribute("RaidStartLocked") == true,
		"If bots fail to spawn, the raid countdown still starts")
	now += 0.1; heartbeat:Fire(0.1)
	check(world.RoundPhase == "Countdown" and winner:GetAttribute("InRound"), "A short-handed raid with no bots is not cancelled for lacking four players")
	now += 5; heartbeat:Fire(5)
	check(world.RoundPhase == "Active" and winner:GetAttribute("RaidStartLocked") == false,
		"The player is released when the countdown ends, with or without bots")
	bots.Spawn = realSpawn
	winnerBody.Health = 0; winnerBody.Died:Fire(); winnerBody.Health = 150
	now += 0.1; heartbeat:Fire(0.1)

	config.Enabled = false
	modules.GroundItemService.Create = previousCreate
	now += 6; heartbeat:Fire(6)
	check(winner:GetAttribute("QueueFillAt") == nil and world.QueueCount == 0, "The lobby is left empty with no fill pending")
end

-- Bot senses, movement, shooting and capturing against mocked physics.
do
	local world = services.Workspace
	local saved = { Raycast = world.Raycast, GetPlayers = services.Players.GetPlayers, CreatePath = services.PathfindingService.CreatePath,
		Spawn = task.spawn, Find = world.FindFirstChild, ExfilPad = arena.ExfilPad, Reveal = arena.RevealExfil, Center = arena.Center }
	local ground = object("Folder")
	world.FindFirstChild = function(_, name) return name == "GroundItems" and ground or nil end
	task.spawn = function(callback, ...) callback(...) end
	Enum.PathWaypointAction = { Jump = "Jump", Walk = "Walk" }
	local pathRequests, jumpOnPath = 0, true
	-- routeBlocked(from, to), when set, says which routes cannot be found.
	local routeBlocked = nil
	services.PathfindingService.CreatePath = function()
		pathRequests += 1
		local path = { Status = Enum.PathStatus.Success }
		function path:ComputeAsync(from, to)
			if routeBlocked and routeBlocked(from, to) then self.Status = "NoPath"; return end
			self.Points = { { Position = from, Action = "Walk" }, { Position = from:Lerp(to, 0.5), Action = jumpOnPath and "Jump" or "Walk" }, { Position = to, Action = "Walk" } }
		end
		function path:GetWaypoints() return self.Points end
		return path
	end
	local revealed = false
	arena.RevealExfil = function() revealed = true end
	arena.Center = Vector3.zero
	arena.ExfilPad = nil -- earlier cases leave a bare table here; extraction is placed further down

	local function body(model, position)
		local root = object("Part")
		root.Name, root.CFrame, root.Parent, root.AssemblyLinearVelocity = "HumanoidRootPart", CFrame.new(position), model, Vector3.zero
		function root:FindFirstAncestorOfClass(class) return class == "Model" and model or nil end
		function model:FindFirstAncestorOfClass() return nil end
		return root
	end
	local enemyModel = object("Model")
	local enemyRoot = body(enemyModel, Vector3.new(30, 3, 0))
	local enemyBody = object("Humanoid")
	enemyBody.Health, enemyBody.MaxHealth, enemyBody.Parent = 150, 150, enemyModel
	local enemy = raidPlayer(990)
	enemy.Character, enemyModel.Player = enemyModel, enemy
	enemy:SetAttribute("InRound", true)
	services.Players.GetPlayers = function() return { enemy } end

	local sightBlocked, sightTarget = false, enemyRoot
	local wall = object("Part")
	-- rayOverride(origin, direction), when set, stands in for the whole world.
	local rayOverride = nil
	world.Raycast = function(_, origin, direction)
		if rayOverride then return rayOverride(origin, direction) end
		if sightBlocked then return { Instance = wall, Position = origin + direction * 0.5, Distance = direction.Magnitude * 0.5 } end
		return { Instance = sightTarget, Position = sightTarget.Position, Distance = (sightTarget.Position - origin).Magnitude }
	end

	config.Enabled = true
	-- The first cases check the basic behaviour with the sharper senses switched off: a bot
	-- forgets an enemy it cannot see. The sharper senses have their own cases further down.
	local senses = { AlertDistance = config.AlertDistance, TrackSeconds = config.TrackSeconds }
	config.AlertDistance, config.TrackSeconds = 0, 0
	local bot = bots.Spawn(1, CFrame.new(0, 3, 0))
	function bot.Humanoid:MoveTo(position) self.MovedTo = position end
	bots.Begin(now)
	-- This bot is a hunter that is not yet allowed to go for the cache.
	local hunterPlan = { Id = "Hunter", ObjectiveDelaySeconds = { 0, 0 } }
	bot.Strategy = hunterPlan
	check(bot.Active and bots.Count() == 1, "A spawned bot is released by Begin")

	-- Sees an enemy: turns to fight, but only shoots after its reaction time.
	table.clear(networkEvents)
	bots.Think(bot, now)
	local function shotsFired()
		local count = 0
		for _, event in networkEvents do if event.Action == "Shots" and event.Value[1].ShooterId == bot.Id then count += 1 end end
		return count
	end
	check(bot.Mode == "Fight" and bot.Target and bot.Target.Root == enemyRoot and bot.Humanoid.AutoRotate == false,
		"A bot that sees a player in the raid starts fighting them")
	check(shotsFired() == 0 and enemyBody.Health == 150 and bot.ReactUntil >= now + config.ReactionSeconds[1],
		"A bot does not shoot the instant it sees someone: it has a reaction time")
	check(bot.Humanoid.MovedTo ~= nil and math.abs(bot.Humanoid.MovedTo.X) < 0.001 and math.abs(math.abs(bot.Humanoid.MovedTo.Z) - config.StrafeDistance) < 0.001,
		"Inside its preferred range a bot sidesteps instead of standing still")
	bots.Update(now, 1)
	check(bot.Root.CFrame.LookVector.X > 0.99, "A fighting bot turns to face its target")
	now += config.ReactionSeconds[2] + 0.01
	bots.Think(bot, now)
	local expected = ballistics.DamageAtDistance(bot.Weapon, (enemyRoot.Position - bot.Head.Position).Magnitude) * config.DamageScale
	check(shotsFired() == 1 and math.abs(enemyBody.Health - (150 - expected)) < 1e-6,
		"After reacting, a bot's hit deals its weapon's damage at that distance, scaled down by the bot tuning")
	check(enemy:GetAttribute("LastCombatAt") ~= nil, "Being shot by a bot counts as combat for the player's health regeneration")

	-- Enemies outside the raid are never targets.
	enemy:SetAttribute("InRound", false)
	bots.Think(bot, now + 0.01)
	check(bot.Target == nil, "Bots ignore players who are not in the raid")
	enemy:SetAttribute("InRound", true)

	-- Loses sight: searches the last known position along a computed path.
	bots.Think(bot, now + 0.02)
	sightBlocked = true
	bot.Humanoid.MovedTo, bot.Humanoid.Jump = nil, false
	now += 0.5
	bots.Think(bot, now)
	check(bot.Target == nil and bot.Mode == "Search" and bot.Humanoid.AutoRotate == true, "A bot that loses sight searches where the enemy was")
	check(pathRequests == 1 and bot.Humanoid.MovedTo ~= nil and bot.Humanoid.MovedTo.X == 15 and bot.Humanoid.Jump == true,
		"Bots follow computed path waypoints, jump where the path says to, and reuse a route to the same spot")
	local healthAfterFight = enemyBody.Health
	now += config.MemorySeconds + 0.1
	bots.Think(bot, now)
	check(bot.Mode == "Stalk" and bot.Humanoid.MovedTo ~= nil and bot.Humanoid.MovedTo.X > 0 and enemyBody.Health == healthAfterFight,
		"With nobody in sight a hunter heads for the nearest player and holds fire")

	-- A stuck bot hops and asks for a new route.
	jumpOnPath = false
	bot.Waypoints, bot.PathGoal, bot.PathAt = nil, nil, nil
	bots.Think(bot, now) -- a fresh route and a fresh progress timer
	bot.Humanoid.Jump = false
	now += config.StuckSeconds / 2
	bots.Think(bot, now)
	check(bot.Humanoid.Jump == false and bot.Waypoints ~= nil, "A bot is given time to move before it counts as stuck")
	now += config.StuckSeconds / 2 + 0.1
	bots.Think(bot, now)
	jumpOnPath = true
	check(bot.Humanoid.Jump == true and bot.Waypoints == nil, "A bot that makes no progress jumps and re-plans its route")

	-- The cache: ignored until the bot's delay has passed, then captured with the same hold as a player.
	local cache = object("Part")
	cache.CFrame, cache.Parent = CFrame.new(3, 3, 0), ground
	cache:SetAttribute("ItemId", "GoldenExtraction"); cache:SetAttribute("ItemIndex", 10)
	bot.ObjectiveAt = now + 100
	bots.Think(bot, now)
	check(bot.Mode == "Stalk", "Bots leave the cache alone until their objective delay has passed")
	bot.ObjectiveAt = now
	bots.Think(bot, now)
	check(bot.Mode == "Capture" and bot.CaptureStartedAt == now and bot.Extraction == nil, "A bot next to the cache starts a capture hold")
	now += modules.RoundConfig.GoldenHoldDuration - 0.1
	bots.Think(bot, now)
	check(bot.Extraction == nil and not cache.Destroyed, "The capture hold takes the full duration")
	now += 0.1
	bots.Think(bot, now)
	check(bot.Extraction ~= nil and bot.Extraction.ItemIndex == 10 and cache.Destroyed and revealed and bots.Carrier() == bot,
		"After the hold the bot takes the cache and extraction is revealed to everyone")

	-- Carrier: walks to extraction, then holds position there.
	local pad = object("Part")
	pad.CFrame, pad.Size, pad.Parent = CFrame.new(60, 10, 0), Vector3.new(12, 2, 10), ground
	arena.ExfilPad = pad
	bot.Humanoid.MovedTo = nil
	bots.Think(bot, now)
	check(bot.Mode == "Extract" and bot.Humanoid.MovedTo ~= nil and bot.PathGoal.X == 60 and bot.PathGoal.Y == 11,
		"A carrier heads for the top of the extraction pad")
	bot.Root.Inside = true
	bots.Think(bot, now)
	check(bot.Humanoid.MovedTo == bot.Root.Position, "A carrier inside the zone stops and holds it")
	pad:SetAttribute("ExtractionArea", "FullRing")
	pad.Size, pad.CFrame = Vector3.new(56, 0.1, 56), CFrame.new(100, 0, 0)
	local ring = bots.ExfilGoal(Vector3.new(200, 0, 0))
	check(ring.X == 121 and ring.Z == 0, "For ring-shaped extraction zones a bot aims for the ring, not its hollow centre")

	-- Falling out of the map puts the bot back on its spawn.
	bot.Root.CFrame = CFrame.new(0, -500, 0)
	bots.Think(bot, now)
	check(bot.Root.CFrame.Position.Y == 3, "A bot that falls out of the map is returned to its spawn")

	-- The carrier and the bots hunting it.
	sightBlocked = false
	services.Players.GetPlayers = function() return {} end
	local rival = bots.Spawn(2, CFrame.new(0, 3, -25))
	rival.Strategy = hunterPlan
	function rival.Humanoid:MoveTo(position) self.MovedTo = position end
	function rival.Root:FindFirstAncestorOfClass(class) return class == "Model" and rival.Model or nil end
	function rival.Model:FindFirstAncestorOfClass() return nil end
	function bot.Root:FindFirstAncestorOfClass(class) return class == "Model" and bot.Model or nil end
	function bot.Model:FindFirstAncestorOfClass() return nil end
	bots.Begin(now)
	bot.ObjectiveAt, rival.ObjectiveAt = now + 1000, now + 1000
	sightTarget = rival.Root
	bots.Think(bot, now)
	now += config.ReactionSeconds[2] + 0.01
	bots.Think(bot, now)
	check(bot.Mode == "FightToExfil" and rival.Humanoid.Health < config.MaxHealth, "A bot carrying the cache shoots back at the bots hunting it")
	sightTarget = bot.Root
	bots.Think(rival, now)
	check(rival.Mode == "Hunt" and rival.Target and rival.Target.Key == bot and rival.Humanoid.WalkSpeed == config.HuntWalkSpeed,
		"Every other bot drops its plan, speeds up and goes after a bot that holds the cache")
	local carrierHealth = bot.Humanoid.Health
	now += config.ReactionSeconds[2] + 0.01
	bots.Think(rival, now)
	check(bot.Humanoid.Health < carrierHealth, "Bots do shoot a bot that is carrying the cache")

	-- Rivals see and shoot each other even when neither holds the cache.
	local reward = bot.Extraction
	bot.Extraction = nil
	bot.Humanoid.Health, rival.Humanoid.Health = config.MaxHealth, config.MaxHealth
	now += 5
	rival.TargetKey, rival.Fire = nil, {}
	bots.Think(rival, now)
	check(config.BotsFightEachOther and rival.Target and rival.Target.Key == bot and rival.Mode == "Fight",
		"A bot selects another bot as an opponent even without a cache carrier")
	now += config.ReactionSeconds[2] + 0.01
	bots.Think(rival, now)
	check(bot.Humanoid.Health < config.MaxHealth, "A rival bot's shot deals damage without a cache carrier")

	-- The carrier-only setting still excludes regular rivals.
	config.BotsFightEachOther = false
	bot.Humanoid.Health, rival.Humanoid.Health = config.MaxHealth, config.MaxHealth
	bots.Think(rival, now); bots.Think(bot, now)
	check(rival.Target == nil and bot.Target == nil and rival.Mode ~= "Hunt" and rival.Humanoid.WalkSpeed == config.WalkSpeed,
		"Bots that are not carrying the cache ignore each other")
	rival.ReactUntil, rival.Fire = 0, {}
	bots.Shoot(rival, { Model = bot.Model, Root = bot.Root, Humanoid = bot.Humanoid }, now, {})
	check(bot.Humanoid.Health == config.MaxHealth, "A stray shot respects the optional carrier-only rules")

	-- A player holding the cache gets the same treatment, even when the bot cannot see them yet.
	services.Players.GetPlayers = function() return { enemy } end
	modules.InventoryStore.GetData(enemy).ExtractionItem = reward
	sightBlocked = true
	rival.Humanoid.MovedTo = nil
	bots.Think(rival, now)
	check(rival.Mode == "Hunt" and rival.Target == nil and rival.Humanoid.MovedTo ~= nil and rival.Humanoid.WalkSpeed == config.HuntWalkSpeed,
		"Bots run straight after a player who holds the cache, even out of sight")
	sightBlocked, sightTarget = false, enemyRoot
	bots.Think(rival, now)
	check(rival.Mode == "Hunt" and rival.Target and rival.Target.Key == enemy, "A carrier who comes into view is the bot's target")
	modules.InventoryStore.GetData(enemy).ExtractionItem = nil
	services.Players.GetPlayers = function() return {} end

	-- A looter opens the nearest chest, takes a better gun and leaves its old one behind.
	do
		local chests, created = modules.ChestService.Chests, {}
		local savedCreate = modules.GroundItemService.Create
		modules.GroundItemService.Create = function(itemId, position) table.insert(created, { Id = itemId, Position = position }) end
		local function chestAt(position, gear)
			local chest = object("Part")
			chest.CFrame, chest.Size, chest.Parent = CFrame.new(position), Vector3.new(3, 1.75, 2), ground
			chests[chest] = { Contents = { gear }, Lid = object("Part"), Light = { Enabled = true }, Glow = object("Part"), Outline = object("Highlight") }
			return chest
		end
		local nearChest, farChest = chestAt(Vector3.new(4, 3, -25), "HeavyAR"), chestAt(Vector3.new(60, 3, -25), "Medkit")
		rival.Strategy = { Id = "Looter", ObjectiveDelaySeconds = { 0, 0 }, ChestLimit = 1 }
		rival.WeaponId, rival.Weapon, rival.Fire = "Pistol", modules.WeaponConfig.Weapons.Pistol, {}
		now += config.MemorySeconds + 0.1 -- long enough to stop looking for the player it just saw
		bots.Think(rival, now)
		check(rival.Mode == "Loot" and rival.Chest == nearChest and rival.LootStartedAt == now and not chests[nearChest].Opened,
			"A looter goes to the nearest closed chest and takes a moment to open it")
		check(bot.Mode ~= "Loot", "Only the looter goes for chests")
		now += config.LootSeconds + 0.01
		bots.Think(rival, now)
		check(chests[nearChest].Opened and rival.WeaponId == "HeavyAR" and rival.ChestsOpened == 1
			and #created == 1 and created[1].Id == "Pistol", "The looter takes the better gun from the chest and leaves its old one there")
		bots.Think(rival, now)
		check(rival.Mode ~= "Loot" and not chests[farChest].Opened, "A looter stops opening chests once it reaches its limit")
		chests[nearChest], chests[farChest] = nil, nil
		modules.GroundItemService.Create = savedCreate
	end

	-- Sharper senses: hunting a player the bot cannot see.
	do
		local function forget()
			bot.TrackKey, bot.TrackUntil, bot.LastSeenUntil, bot.Vantage, bot.VantageUntil = nil, nil, 0, nil, nil
			bot.Model:SetAttribute("HurtBy", nil)
			bot.Humanoid.MovedTo = nil
		end
		services.Players.GetPlayers = function() return { enemy } end
		enemyBody.Health = 150
		bot.Root.CFrame, enemyRoot.CFrame = CFrame.new(0, 3, 0), CFrame.new(30, 3, 0)
		sightBlocked, sightTarget = true, enemyRoot
		now += 30

		-- A player who comes close is hunted even though the bot has not seen them.
		forget()
		config.AlertDistance = 120
		bots.Think(bot, now)
		check(bot.Mode == "Pursue" and bot.Target == nil and bot.Humanoid.MovedTo ~= nil and bot.Humanoid.WalkSpeed == config.TravelWalkSpeed
			and bot.Model:GetAttribute("BotMode") == "Pursue", "A bot runs after a player who comes close, even out of sight")
		config.AlertDistance = 20
		bots.Think(bot, now)
		check(bot.Mode == "Stalk", "A player further away than the alert distance is not hunted that way")

		-- A bot that is shot goes after the player who shot it, however far away they are.
		forget()
		config.AlertDistance = 0
		enemyRoot.CFrame = CFrame.new(300, 3, 0)
		modules.HealthService.Damage(enemy, bot.Humanoid, 5)
		check(bot.Model:GetAttribute("HurtBy") == enemy.UserId, "A bot that is shot is told who shot it")
		bots.Think(bot, now)
		check(bot.Mode == "Pursue" and bot.Model:GetAttribute("HurtBy") == nil and bot.TrackUntil == now + config.AlertSeconds
			and bot.Humanoid.MovedTo ~= nil, "A bot that is shot goes after the player who shot it")
		now += config.AlertSeconds + 0.1
		bots.Think(bot, now)
		check(bot.Mode ~= "Pursue", "It gives up that chase after a while if it never finds them")
		bot.Humanoid.Health = config.MaxHealth

		-- After losing sight, the bot still knows where that enemy really is for a few seconds.
		forget()
		config.TrackSeconds = 6
		enemyRoot.CFrame = CFrame.new(30, 3, 0)
		sightBlocked = false
		now += 30
		bots.Think(bot, now)
		check(bot.Mode == "Fight", "The bot sees the player again")
		sightBlocked = true
		enemyRoot.CFrame = CFrame.new(30, 3, 40)
		now += 1
		bots.Think(bot, now)
		check(bot.Mode == "Pursue" and bot.Target == nil, "A bot that loses sight of a player keeps after them")
		now += config.TrackSeconds
		bots.Think(bot, now)
		check(bot.Mode ~= "Pursue", "After a few seconds without seeing them it stops knowing where they are")
		enemyRoot.CFrame = CFrame.new(30, 3, 0)

		-- Getting a clear shot: a wall hides the player from where the bot stands, but not from
		-- a few steps to either side. The bot steps there instead of walking the long way round.
		forget()
		config.AlertDistance = 120
		now += 30
		local floorPart = object("Part")
		rayOverride = function(origin, direction)
			if direction.Y < 0 and math.abs(direction.X) < 0.001 and math.abs(direction.Z) < 0.001 then
				return { Instance = floorPart, Position = Vector3.new(origin.X, 0, origin.Z), Distance = origin.Y }
			end
			local toEnemy = (origin + direction - enemyRoot.Position).Magnitude < 0.5
			if not toEnemy then return nil end
			if math.abs(origin.Z) >= 6 then return { Instance = enemyRoot, Position = enemyRoot.Position, Distance = direction.Magnitude } end
			return { Instance = wall, Position = origin + direction * 0.5, Distance = direction.Magnitude * 0.5 }
		end
		local routesBefore = pathRequests
		bots.Think(bot, now)
		local spot = bot.Humanoid.MovedTo
		check(bot.Mode == "Pursue" and bot.Target == nil and spot ~= nil and math.abs(spot.X) < 0.001 and math.abs(math.abs(spot.Z) - 8) < 0.001
			and math.abs(spot.Y - 3) < 0.001 and pathRequests == routesBefore,
			"A bot that cannot see a nearby player steps to the nearest spot with a clear view of them")
		rayOverride = nil
		forget()
		services.Players.GetPlayers = function() return {} end
	end

	-- Finding the way when Roblox cannot give a route.
	do
		local floorPart = object("Part")
		local function reset()
			bot.Waypoints, bot.PathGoal, bot.PathAt, bot.PathBusy, bot.PathPartial, bot.RouteFailures = nil, nil, nil, false, false, 0
			bot.NavigatedAt, bot.StuckFrom, bot.DetourUntil, bot.SteerSide, bot.SteerUntil = nil, nil, nil, nil, nil
			bot.Humanoid.MovedTo, bot.Humanoid.Jump = nil, false
			now += 10
		end
		bot.Root.CFrame = CFrame.new(0, 3, 0)
		-- Open, flat ground everywhere, except for a wall straight ahead (toward +X).
		rayOverride = function(origin, direction)
			if direction.Y < 0 and math.abs(direction.X) < 0.001 and math.abs(direction.Z) < 0.001 then
				return { Instance = floorPart, Position = Vector3.new(origin.X, 0, origin.Z), Distance = origin.Y }
			end
			if direction.X > 0.9 * direction.Magnitude then
				return { Instance = wall, Position = origin + direction * 0.5, Distance = direction.Magnitude * 0.5 }
			end
			return nil
		end

		-- The goal sits on a pedestal that no route reaches, but the floor under it can be reached.
		reset()
		routeBlocked = function(_, to) return to.Y > 5 end
		local before, counted = pathRequests, bots.Routes.Rescued
		bots.Navigate(bot, Vector3.new(20, 9, 0), now)
		check(pathRequests == before + 2 and bots.Routes.Rescued == counted + 1 and bot.Waypoints ~= nil and not bot.PathPartial
			and bot.Humanoid.MovedTo ~= nil and bot.Humanoid.MovedTo.X == 10,
			"When no route reaches the goal itself, a bot takes a route to the floor under it")

		-- The goal is too far for one route: the bot plans the first part and carries on from there.
		reset()
		routeBlocked = function(from, to) return (to - from).Magnitude > 170 end
		before, counted = pathRequests, bots.Routes.Rescued
		bots.Navigate(bot, Vector3.new(400, 3, 0), now)
		check(bots.Routes.Rescued == counted + 1 and bot.PathPartial == true and bot.Waypoints ~= nil and bot.Humanoid.MovedTo.X == 80,
			"When a far goal has no route, a bot plans a route for the first part of the way")
		bot.WaypointIndex = 99
		before = pathRequests
		bots.Navigate(bot, Vector3.new(400, 3, 0), now + 0.2)
		check(pathRequests > before and bot.Waypoints ~= nil, "At the end of a part-way route the bot plans the next part straight away")

		-- No route at all: the bot feels its way round the wall instead of walking into it.
		reset()
		routeBlocked = function() return true end
		local failed = bots.Routes.Failed
		bots.Navigate(bot, Vector3.new(120, 3, 0), now)
		local step = bot.Humanoid.MovedTo
		check(bots.Routes.Failed == failed + 1 and bot.Waypoints == nil and bot.RouteFailures == 1, "A route that cannot be found is counted")
		check(step ~= nil and step.X > 0 and math.abs(step.Z) > 1 and (step - bot.Root.Position).Magnitude < config.SteerProbeDistance + 0.01
			and bot.SteerSide ~= nil, "With no route a bot turns to go round the wall in front of it")
		local firstSide = bot.SteerSide
		before = pathRequests
		bots.Navigate(bot, Vector3.new(120, 3, 0), now + 0.2)
		check(pathRequests == before and bot.SteerSide == firstSide, "It does not ask again at once, and keeps going round the same way")
		bots.Navigate(bot, Vector3.new(120, 3, 0), now + config.RepathSeconds * 2 + 0.3)
		check(pathRequests > before and bot.RouteFailures == 2, "It asks for a route again later, and keeps count of the failures")

		-- A stuck bot steps aside before trying again.
		reset()
		routeBlocked = nil
		bots.Navigate(bot, Vector3.new(120, 3, 0), now)
		local stuckBefore = bots.Routes.Stuck
		bots.Navigate(bot, Vector3.new(120, 3, 0), now + config.StuckSeconds - 0.1)
		bots.Navigate(bot, Vector3.new(120, 3, 0), now + config.StuckSeconds + 0.1)
		check(bots.Routes.Stuck == stuckBefore + 1 and bot.Humanoid.Jump == true and bot.DetourPoint ~= nil, "A bot that stops making progress jumps and picks a side step")
		bots.Navigate(bot, Vector3.new(120, 3, 0), now + config.StuckSeconds + 0.3)
		check(bot.Humanoid.MovedTo == bot.DetourPoint and math.abs(bot.DetourPoint.Z) > 5, "It steps aside for a moment before it follows its route again")
		bots.Navigate(bot, Vector3.new(120, 3, 0), now + config.StuckSeconds + config.DetourSeconds + 0.4)
		check(bot.Humanoid.MovedTo ~= bot.DetourPoint, "Then it goes back to its route")
		routeBlocked, rayOverride = nil, nil
		now += config.StuckSeconds + config.DetourSeconds + 1
	end

	check(bots.Routes.Found + bots.Routes.Rescued + bots.Routes.Failed > 0, "Route finding is counted during the raid")
	bots.Clear()
	config.BotsFightEachOther = true
	config.Enabled = false
	config.AlertDistance, config.TrackSeconds = senses.AlertDistance, senses.TrackSeconds
	check(bots.Routes.Found + bots.Routes.Rescued + bots.Routes.Failed + bots.Routes.Stuck == 0, "The route count starts again for the next raid")
	check(config.Difficulty == "Hard" and config.WalkSpeed == config.Difficulties.Hard.WalkSpeed
		and config.ReactionSeconds == config.Difficulties.Hard.ReactionSeconds
		and config.Difficulties.Hard.AimErrorDegrees < config.Difficulties.Normal.AimErrorDegrees
		and config.Difficulties.Hard.DamageScale > config.Difficulties.Normal.DamageScale
		and config.Difficulties.Hard.SightRange > config.Difficulties.Normal.SightRange, "Bots use the Hard settings: faster, sharper and harder hitting than Normal")
	check(bots.Count() == 0 and bot.Model.Destroyed and rival.Model.Destroyed, "Clearing the raid destroys every bot body")
	world.Raycast, services.Players.GetPlayers, services.PathfindingService.CreatePath = saved.Raycast, saved.GetPlayers, saved.CreatePath
	task.spawn, world.FindFirstChild, arena.ExfilPad, arena.RevealExfil, arena.Center = saved.Spawn, saved.Find, saved.ExfilPad, saved.Reveal, saved.Center
end

-- The avatar rigs Studio builds today refuse scripted joint changes. Arming such a bot must not raise.
do
	local rig = modules.BotRig
	local body = object("Model")
	local function limb(name)
		local piece = object("Part")
		piece.Name, piece.CFrame, piece.Size, piece.Parent = name, CFrame.new(), Vector3.one, body
		return piece
	end
	local torso, upperArm = limb("UpperTorso"), limb("RightUpperArm")
	limb("RightHand")
	local lockedShoulder = setmetatable({}, {
		__index = function(_, key)
			if key == "IsA" then return function(_, class) return class == "Motor6D" end end
			if key == "C0" then return CFrame.new() end
			return nil
		end,
		__newindex = function() error("Unable to assign property C0. Property is read only") end,
	})
	local find = upperArm.FindFirstChild
	upperArm.FindFirstChild = function(self, name) return name == "RightShoulder" and lockedShoulder or find(self, name) end
	local ok, weapon = pcall(rig.Arm, body, "Pistol")
	check(ok and weapon ~= nil and weapon.Parent == body, "A rig with locked joints is still armed instead of raising an error")
	local onTorso = false
	for _, piece in (ok and weapon and weapon:GetDescendants() or {}) do
		if piece.Part0 == torso then onTorso = true end
	end
	check(onTorso, "A bot that cannot raise its arm carries the weapon in front of its chest")
	body:Destroy()
end

-- The Golden Cache shows the reward it holds instead of a cube.
do
	local display = modules.ExtractionDisplay
	local item = display.Build({ Kind = "Item", ItemIndex = 10 })
	local coin = display.Build({ Kind = "RebirthCoin", ItemIndex = 0 })
	local void = display.Build({ Kind = "Void", ItemIndex = 0 })
	check(item ~= nil and item:GetAttribute("Slot") ~= nil and #item:GetChildren() > 0, "A cache holding a wearable item shows that item")
	check(coin ~= nil and #coin:GetChildren() == 3 and void ~= nil and #void:GetChildren() == 2, "Rebirth Coin and Void caches have their own models")
	check(display.Build(nil) == nil and display.Build({ Kind = "Mystery" }) == nil, "An unknown reward falls back to the plain cache")
	check(modules.ItemConfig.ExtractionDisplaySize > modules.ItemConfig.Items.GoldenExtraction.GroundSize.X,
		"The displayed reward is larger than the old cube so it reads from a distance")
end
