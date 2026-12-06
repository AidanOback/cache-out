-- Settings for windows that break when a player sprints through them.
return {
	-- How see-through the glass is (0 is solid, 1 is invisible) and its colour.
	Transparency = 0.52,
	Color = Color3.fromRGB(140, 193, 210),
	-- The game looks this many seconds ahead of a running player to see if they are about to hit glass.
	MovementLookahead = 0.12,
	-- The player's screen breaks the glass straight away. If the server does not agree within
	-- this many seconds, the glass is put back.
	PredictionTimeout = 0.5,
	-- The furthest away a window can be when a player asks to break it.
	MaximumRequestDistance = 12,
	-- Speed checks older than this many seconds are ignored.
	MaximumSampleTime = 0.25,
	-- How many pieces fly off, and how many seconds they last.
	ShardCount = 8,
	ShardLifetime = 0.6,
}
