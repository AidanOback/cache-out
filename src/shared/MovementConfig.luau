-- Settings for how players move: walking, sprinting, sliding, crouching and steering in the air.
-- Speeds are in studs per second.
return {
	-- Walking and sprinting speed.
	NormalWalkSpeed = 18,
	SprintWalkSpeed = 28,
	-- The view widens a little when moving fast. These are the widening at sprint speed and the most allowed.
	SprintFovIncrease = 10,
	MaximumSpeedFovIncrease = 22,
	-- Holding these items changes speed (1.15 means 15% faster).
	EquipmentSpeedMultipliers = { Knife = 1.15 },
	-- A slide starts at this speed and slows to the end speed over its duration (in seconds).
	SlideStartSpeed = 58,
	SlideEndSpeed = 32,
	SlideDuration = 1.05,
	-- The fastest a player can ever go from slides and jumps.
	MaximumMomentumSpeed = 78,
	-- A player must be moving at least this fast to start a slide.
	SlideMinimumSpeed = 4,
	-- Jumping out of a slide keeps the slide's speed for this many seconds.
	SlideJumpCarryDuration = 0.22,
	-- How quickly a player can turn and change speed while in the air.
	AirTurnDegreesPerSecond = 240,
	AirAcceleration = 70,
	-- Pressing slide this many seconds before landing still starts a slide on landing.
	LandingSlideBuffer = 0.2,
	-- Crouching: walk speed, how far the body drops, and how far the camera drops.
	CrouchWalkSpeed = 7,
	CrouchHipHeightDrop = 0.75,
	CrouchCameraOffset = -0.55,
}
