-- Settings for the heartbeat sensor, a held item that shows nearby players on a small screen.
return {
	-- Seconds between sweeps while the sensor is held up.
	Interval = 5,
	-- The server ignores sweep requests sent faster than this.
	RequestInterval = 0.1,
	-- How long one sweep takes, and how long a found player stays lit up.
	SweepDuration = 1.2,
	RevealDuration = 2,
	-- How far the sensor can see, in studs.
	Range = 120,
	-- How much of the screen height the sensor display takes up.
	ScreenFraction = 0.52,
	Color = Color3.fromRGB(75, 238, 129),
}
