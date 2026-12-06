-- Settings for the on-screen arrow that points to extraction.
return {
	-- Whether the arrow is switched on for a new player. Players can change it in Settings.
	DefaultEnabled = true,
	-- The arrow hides when the player is this close to extraction...
	HideDistance = 14,
	-- ...and only comes back once they are this far away again, so it does not flicker at the edge.
	ResumeDistance = 19,
	-- The arrow appears when the player is looking more than this many degrees away from extraction...
	LookAwayDegrees = 35,
	-- ...and goes away once they turn back to within this many degrees.
	FacingDegrees = 25,
	-- How far from the middle of the screen the arrow sits, in pixels.
	ArrowRadius = 120,
	-- How big the arrow is, in pixels.
	ArrowSize = 34,
	-- 0 is solid, 1 is invisible.
	ArrowTransparency = 0.15,
	Color = Color3.fromRGB(255, 205, 93),
}
