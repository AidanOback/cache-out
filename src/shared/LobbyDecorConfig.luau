-- Settings for the glowing signs and screens in the lobby.
return {
	-- Sign colours and the colour of the casing around them.
	Cyan = Color3.fromRGB(44, 220, 240),
	Violet = Color3.fromRGB(217, 65, 181),
	Housing = Color3.fromRGB(29, 35, 42),
	-- How bright the sign lights are and how far they reach.
	LightBrightness = 0.2,
	LightRange = 12,
	-- Every so often a sign flickers. These are the seconds between flickers and how long one lasts.
	FlickerPeriod = 9,
	FlickerDuration = 0.24,
	-- Which lobby parts get a sign, how many signs, and the words on them.
	Surfaces = {
		{ Name = "Station_EndWall_-43", Count = 3, Text = "CACHE // OUT", Height = 0.28 },
		{ Name = "Station_EndWall_43", Count = 3, Text = "RAID ACCESS // UPLINK", Height = 0.28 },
		{ Name = "Station_OuterSideWall_-1", Count = 3, Text = "VAULT // SECURE", Height = 0.28 },
		{ Name = "Station_OuterSideWall_1", Count = 3, Text = "ARMORY // CONNECTED", Height = 0.28 },
		{ Name = "Prestige_FeatureWall", Count = 1, Text = "CACHE // OUT\nEXTRACT. COLLECT. RETURN.", Height = 0.2 },
		{ Name = "Armory_TacticalScreen_BlankSurface", Count = 1, Text = "RAID NETWORK\n04 OPERATORS // STANDBY", FullFace = true },
		{ Name = "RetiredTicketScreen_13_BlankSurface", Count = 1, Text = "CACHE OUT\nLINK // 01", FullFace = true },
		{ Name = "RetiredTicketScreen_8_BlankSurface", Count = 1, Text = "CACHE OUT\nLINK // 02", FullFace = true },
	},
}
