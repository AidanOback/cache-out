-- The thinking part of a raid bot.
-- Everything here is plain decision making: it is given facts and returns a choice.
-- It never touches the game world itself, which keeps every rule easy to test.
local Brain = {}

-- Decides what a bot should be doing right now and where it should walk.
-- `view` is what the bot knows at this moment:
--   Carrying        the bot is holding the Golden Cache
--   HasTarget       the bot can see an enemy
--   HuntGoal        where to run to stop whoever else is holding the cache
--   PursuePosition  where an enemy the bot is hunting is right now, though it cannot see them
--                   (it saw them a moment ago, was shot by them, or they came close)
--   LastSeen        where an enemy was a moment ago, before the bot lost sight of them
--   CachePosition   where the cache is lying, once this bot is allowed to go for it
--   CacheClose      the bot is almost at the cache already
--   ChestPosition   the nearest chest this bot still wants to open (looters only)
--   PlayerPosition  where the nearest player is
--   Strategy        this bot's plan for the raid: "Rusher", "Hunter" or "Looter"
--   ExfilPosition   where extraction is
--   RoamPoint       somewhere to wander when there is nothing better to do
-- The checks run from most to least important, and the first one that applies wins.
function Brain.Decide(view)
	-- Holding the cache: head for extraction, shooting back on the way if needed.
	if view.Carrying then return view.HasTarget and "FightToExfil" or "Extract", view.ExfilPosition end
	-- Somebody else has the cache: drop everything and stop them.
	if view.HuntGoal then return "Hunt", view.HuntGoal end
	if view.HasTarget then return "Fight", nil end
	-- A bot that is almost at the cache grabs it before it goes chasing anyone it cannot see.
	local grabFirst = view.CachePosition ~= nil and view.CacheClose == true
	if view.PursuePosition and not grabFirst then return "Pursue", view.PursuePosition end
	if view.LastSeen and not grabFirst then return "Search", view.LastSeen end
	if view.CachePosition then return "Capture", view.CachePosition end
	if view.Strategy == "Looter" and view.ChestPosition then return "Loot", view.ChestPosition end
	if view.PlayerPosition then return "Stalk", view.PlayerPosition end
	return "Roam", view.RoamPoint
end

-- Where to run to stop the cache carrier.
-- If the bot can clearly reach extraction first, it goes there and cuts the carrier off.
-- Otherwise, or once the carrier is nearly there, it runs straight at the carrier.
-- `lead` is how many studs of head start the bot needs before cutting off is worth it.
function Brain.HuntGoal(position, carrierPosition, exfilPosition, lead)
	if not exfilPosition then return carrierPosition end
	local carrierToExfil = (carrierPosition - exfilPosition).Magnitude
	local botToExfil = (position - exfilPosition).Magnitude
	if carrierToExfil > lead and botToExfil + lead < carrierToExfil then return exfilPosition end
	return carrierPosition
end

-- How fast a bot moves. It runs flat out after the cache carrier, runs while it closes in on
-- a player it cannot see yet or has a long way to go, and walks while it shoots or carries the cache.
function Brain.MoveSpeed(config, mode, hasTarget, goalDistance)
	if mode == "Hunt" then return config.HuntWalkSpeed end
	if hasTarget or mode == "Extract" or mode == "FightToExfil" then return config.WalkSpeed end
	if mode == "Pursue" or mode == "Stalk" then return config.TravelWalkSpeed end
	if goalDistance and goalDistance > config.TravelDistance then return config.TravelWalkSpeed end
	return config.WalkSpeed
end

-- How long a bot waits before asking for a new route to something that keeps moving.
-- The further away it is, the longer the wait, because a far-off target's small moves change little.
function Brain.RepathWait(config, distance)
	return math.min(config.ChaseRepathMaxSeconds, config.ChaseRepathSeconds + distance / config.ChaseRepathPerStuds)
end

-- Turns a flat direction to the left or right by a number of degrees.
function Brain.Turn(direction, degrees)
	local angle = math.rad(degrees)
	local cos, sin = math.cos(angle), math.sin(angle)
	return Vector3.new(direction.X * cos + direction.Z * sin, 0, direction.Z * cos - direction.X * sin)
end

-- Picks which way to walk when the straight line to the goal may be blocked.
-- `angles` are the turns to try, smallest first. `isClear(degrees)` says whether the bot could
-- walk that way. `side` is the side (1 or -1) the bot went round the last obstacle, if any:
-- it keeps to that side first, so it goes round a wall instead of dithering in front of it.
-- Returns the turn to make and the side used, or nothing when every way is blocked.
function Brain.SteerAngle(angles, isClear, side)
	if isClear(0) then return 0, side end
	if side then
		for _, way in { side, -side } do
			for _, angle in angles do
				if angle ~= 0 and isClear(angle * way) then return angle * way, way end
			end
		end
		return nil, side
	end
	for _, angle in angles do
		if angle ~= 0 then
			if isClear(angle) then return angle, 1 end
			if isClear(-angle) then return -angle, -1 end
		end
	end
	return nil, nil
end

-- Picks the best spot to step to for a clear view of an enemy.
-- Every spot in the list is one the bot can walk straight to and see the enemy from. `Walk` is
-- how far away the spot is and `TargetDistance` is how far the enemy is from it.
-- The shortest step wins, and between equal steps the one that ends up nearer the enemy.
function Brain.PickVantage(spots)
	local best, bestCost
	for _, spot in spots do
		local cost = spot.Walk + spot.TargetDistance * 0.25
		if not best or cost < bestCost then best, bestCost = spot, cost end
	end
	return best and best.Position or nil
end

-- How to move while fighting someone the bot can see.
-- Too far away: move closer. Too close: back off. In between: step sideways.
function Brain.CombatMove(distance, preferredRange)
	if distance > preferredRange[2] then return "Advance" end
	if distance < preferredRange[1] then return "Retreat" end
	return "Strafe"
end

-- How badly the bot misses, in degrees. A moving target is harder to hit,
-- and a sprinting target gets the full extra miss.
function Brain.AimError(config, targetSpeed, sprintSpeed)
	local moving = math.clamp((targetSpeed or 0) / (sprintSpeed or 28), 0, 1)
	return config.AimErrorDegrees + config.MovingAimErrorDegrees * moving
end

-- Decides whether the bot fires a shot right now.
-- Bots shoot in short bursts, pause between bursts, and stop to reload when the magazine is empty.
-- `state` remembers this bot's ammo and timing between calls.
function Brain.ReadyToFire(state, weapon, config, now, random)
	if state.ReloadUntil then
		if now < state.ReloadUntil then return false end
		state.ReloadUntil, state.Ammo = nil, weapon.MagazineSize
	end
	if state.Ammo == nil then state.Ammo = weapon.MagazineSize end
	if now < (state.NextShotAt or 0) then return false end
	if state.Ammo <= 0 then
		state.ReloadUntil, state.BurstLeft = now + config.ReloadSeconds, 0
		return false
	end
	if (state.BurstLeft or 0) <= 0 then
		state.BurstLeft = random:NextInteger(config.BurstShots[1], config.BurstShots[2])
	end
	state.Ammo -= 1
	state.BurstLeft -= 1
	local pause = state.BurstLeft <= 0 and random:NextNumber(config.BurstPauseSeconds[1], config.BurstPauseSeconds[2]) or 0
	state.NextShotAt = now + 60 / (weapon.Rpm * config.FireRateScale) + pause
	return true
end

-- Picks who the bot shoots at.
-- Each candidate says how far away it is, whether the bot can see it, and whether it is a
-- priority (the cache carrier). A visible priority target always wins.
-- Otherwise the bot picks the nearest enemy it can see, but keeps its current target unless
-- someone else is clearly closer, so it does not keep switching back and forth.
function Brain.PickTarget(candidates, current, sightRange)
	local best, priority
	for _, candidate in candidates do
		if not candidate.Visible or candidate.Distance > sightRange then continue end
		if not best or candidate.Distance < best.Distance then best = candidate end
		if candidate.Priority and (not priority or candidate.Distance < priority.Distance) then priority = candidate end
	end
	if priority then return priority end
	if best and current and current ~= best and current.Visible and current.Distance <= sightRange
		and current.Distance <= best.Distance * 1.3 then
		return current
	end
	return best
end

-- A rough score for how strong a gun is: damage per shot times shots per minute.
function Brain.WeaponPower(weapon)
	if not weapon or not weapon.Damage or not weapon.Rpm then return 0 end
	return weapon.Damage * weapon.Rpm * (weapon.Pellets or 1)
end

-- Looks through what is inside a chest for a gun better than the one the bot has.
-- `contents` is the list of item names in the chest, `weapons` is the full weapon list,
-- and `usable` is the list of guns bots know how to use.
-- Returns the position in `contents` of the best upgrade, or nil if nothing is better.
function Brain.BestUpgrade(contents, currentId, weapons, usable)
	local bestIndex, bestPower = nil, Brain.WeaponPower(weapons[currentId])
	for index, itemId in contents do
		if table.find(usable, itemId) then
			local power = Brain.WeaponPower(weapons[itemId])
			if power > bestPower then bestIndex, bestPower = index, power end
		end
	end
	return bestIndex
end

return Brain
