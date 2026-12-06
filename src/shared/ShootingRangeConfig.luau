-- Settings for the practice shooting range next to the lobby.
return {
	-- The newer round range: names of its key parts, its size, and how its flying targets behave.
	New = {
		ModelName = "ShootingRangeNew", Foundation = "L1_Circular_foundation_80_unit_diameter",
		Entrance = "ENTRY_Threshold", Floor2 = "L2_Stepped_open_atrium_deck", Floor3 = "L3_Stepped_open_atrium_deck",
		SourceRadius = 141.576, SourceHeight = 108, HallwayLength = 24,
		Floor3Height = 51.43, ButtonRadius = 61, FlightRadius = 65,
		TargetSizeMultiplier = 4, AirTargetHealth = 150,
		TargetsPerPlayer = 10, SessionDuration = 180, ButtonCooldown = 1,
		StrafeButtonOffset = Vector3.new(0, 5, 24), BotStrafeDistance = 4, BotStrafePeriod = 4,
		FlightMinHeight = 8, FlightMaxHeight = 18, FlightSpeed = 16,
	},
	-- The first range: names of its key parts, its size and how the practice lanes are laid out.
	ModelName = "CacheOut_ShootingRange",
	FrontFloor = "Foundation_0_0", BackFloor = "Foundation_5_6", ForwardFloor = "Foundation_0_6",
	SourceWidth = 720, SourceDepth = 980,
	EntranceWall = "OuterEndWall_-492",
	EntranceSignOffset = 90,
	DisplayLocalZ = 380,
	MinimumLaneSpacing = 14, PracticeLaneSpacing = 72,
	MinimumBoardOffset = 8, PracticeBoardOffset = 20, PracticeEdgeMargin = 8,
	PracticeBands = { {Name = "Short", DepthFraction = 0.28}, {Name = "Medium", DepthFraction = 0.55}, {Name = "Long", DepthFraction = 0.82} },
	-- How the display guns are laid out on the tables.
	Columns = 6, ColumnSpacing = 3.5, RowSpacing = 5,
	TableHeight = 2.4, FirstRowBehindLine = 3,
	-- Timings and health for targets and practice dummies.
	TeleportCooldown = 0.75, TargetRespawnTime = 0.5, BulletMarkLifetime = 5, TargetHealth = 75, DummyHealth = 150,
	LightBrightness = 0.7, LightRange = 60,
	-- How moving targets and dummies slide from side to side.
	MotionRate = 1 / 30, TargetMotionDistance = 3, BotMotionDistance = 4, MotionPeriod = 4,

	-- The order guns are shown in.
	WeaponOrder = { "Pistol", "Deagle", "ReliableSMG", "CloseSMG", "BalancedAR", "FastAR",
		"HeavyAR", "Shotgun", "Sniper", "Knife", "Scythe" },
}
