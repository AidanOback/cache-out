-- Settings for health bars, healing and aiming.
return {
	-- An enemy's health bar shows when the crosshair is within this many pixels of them,
	-- out to this distance, and it refreshes this often (in seconds).
	TargetHealthFocusPixels = 12,
	TargetHealthDistance = 250,
	TargetHealthRefresh = 0.08,
	-- Health starts coming back this many seconds after the last hit, at this much per second.
	RegenDelay = 7.5,
	RegenPerSecond = 5,
	-- How many seconds a medkit takes to finish healing.
	MedkitDuration = 10,
	-- How many seconds it takes to raise a gun to aim.
	AimTransition = 0.18,
}
