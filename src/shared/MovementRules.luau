-- The maths behind sliding and steering in the air. Kept apart from input code so it can be tested.
local Config = require(script.Parent.MovementConfig)
local MovementRules = {}

-- A slide can start only on the ground and only when moving fast enough.
function MovementRules.ShouldSlide(horizontalSpeed, grounded)
	return grounded and horizontalSpeed >= Config.SlideMinimumSpeed
end

-- How fast a slide is going after `elapsed` seconds. It starts fast and slows down steadily.
function MovementRules.SlideSpeed(elapsed, entrySpeed)
	local progress = math.clamp(elapsed / Config.SlideDuration, 0, 1)
	local start = math.clamp(entrySpeed or Config.SlideStartSpeed, Config.SlideStartSpeed, Config.MaximumMomentumSpeed)
	return start + (Config.SlideEndSpeed - start) * progress
end

-- How much wider the view gets at a given speed.
function MovementRules.SpeedFovIncrease(speed)
	return math.clamp((speed - Config.NormalWalkSpeed) / (Config.SprintWalkSpeed - Config.NormalWalkSpeed)
		* Config.SprintFovIncrease, 0, Config.MaximumSpeedFovIncrease)
end

-- Steers a player who is in the air. Their speed is turned toward the way they are pressing,
-- a bit at a time, without losing that speed or changing how high they jump.
function MovementRules.AirVelocity(velocity, wishDirection, minimumSpeed, deltaTime)
	local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
	local wish = Vector3.new(wishDirection.X, 0, wishDirection.Z)
	local speed = horizontal.Magnitude
	local dt = math.clamp(deltaTime, 0, 0.1)
	if wish.Magnitude < 0.01 then return velocity end
	local targetSpeed = math.min(math.max(speed, minimumSpeed), Config.MaximumMomentumSpeed)
	speed += math.clamp(targetSpeed - speed, -Config.AirAcceleration * dt, Config.AirAcceleration * dt)
	local angle = horizontal.Magnitude > 0.01 and math.atan2(horizontal.Z, horizontal.X) or math.atan2(wish.Z, wish.X)
	local difference = (math.atan2(wish.Z, wish.X) - angle + math.pi) % (2 * math.pi) - math.pi
	angle += math.clamp(difference, -math.rad(Config.AirTurnDegreesPerSecond) * dt, math.rad(Config.AirTurnDegreesPerSecond) * dt)
	return Vector3.new(math.cos(angle) * speed, velocity.Y, math.sin(angle) * speed)
end

return MovementRules
