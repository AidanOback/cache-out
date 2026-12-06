-- The sky looks players can choose from (clear day, golden hour, overcast, night, nebula)
-- and the settings for lamps around the maps.
-- The pictures used for each sky.
local daylight = {
	SkyboxBk = "rbxasset://textures/sky/sky512_bk.tex", SkyboxDn = "rbxasset://textures/sky/sky512_dn.tex",
	SkyboxFt = "rbxasset://textures/sky/sky512_ft.tex", SkyboxLf = "rbxasset://textures/sky/sky512_lf.tex",
	SkyboxRt = "rbxasset://textures/sky/sky512_rt.tex", SkyboxUp = "rbxasset://textures/sky/sky512_up.tex",
}
-- A warm sunset sky from one of Roblox's own sample places.
local warm = {
	SkyboxBk = "rbxassetid://162001887", SkyboxDn = "rbxassetid://161998893",
	SkyboxFt = "rbxassetid://162001897", SkyboxLf = "rbxassetid://162001904",
	SkyboxRt = "rbxassetid://162001919", SkyboxUp = "rbxassetid://162001926",
}
-- A purple space sky. Only pictures are used, no scripts from other people.
local nebula = {
	SkyboxBk = "rbxassetid://159454299", SkyboxDn = "rbxassetid://159454296",
	SkyboxFt = "rbxassetid://159454293", SkyboxLf = "rbxassetid://159454286",
	SkyboxRt = "rbxassetid://159454300", SkyboxUp = "rbxassetid://159454288",
}
return {
	-- Which sky is used at first, and the order they appear in the settings menu.
	Default = "Clear", Order = { "Clear", "Golden", "Overcast", "Night", "Nebula" },
	-- The brightest and widest any lamp is allowed to be.
	Fixtures = { MaxBrightness = 2, MaxRange = 60 },
	-- How lamps change with daylight: dim outdoors by day, brighter indoors, brightest at night.
	Adaptive = {
		ExtraLightThreshold = 0.6, RealTimeInterval = 30,
		DayOutdoor = 0.08, DayIndoor = 0.55, Night = 1.35,
		DisableBelow = 0.1, UpdateInterval = 0.25, CoverInterval = 5, BlendSpeed = 3,
		SkyRayLength = 512,
		MaxActiveFixtures = 32, FixtureDistance = 120,
	},
	-- Extra lamps the game adds to dark areas: their colours, brightness and spacing.
	Practical = {
		ExtraRings = {0.38, 0.68, 0.88}, ExtraPerRing = 8,
		Neutral = Color3.fromRGB(244, 247, 255), Warm = Color3.fromRGB(255, 226, 188),
		Housing = Color3.fromRGB(48, 51, 57), Brightness = 1.15, Range = 48,
		Spacing = 38, MaxPerArea = 128, PoleHeight = 9,
		RangeSpacing = 76, RangeDrop = 35, RangeBrightness = 0.85,
	},
	-- Lighting settings shared by every sky.
	Base = {
		-- Shadows stay light enough to see into, and lamps add warmth and shape nearby.
		GlobalShadows = true, ShadowSoftness = 0.5, Brightness = 1.8, ExposureCompensation = 0, ClockTime = 13.5,
		Ambient = Color3.fromRGB(125, 130, 140), OutdoorAmbient = Color3.fromRGB(151, 156, 165),
		EnvironmentDiffuseScale = 0.8, EnvironmentSpecularScale = 0.25,
		ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new(), FogStart = 1200, FogEnd = 5000,
	},
	-- One entry per sky: the time of day, how strong the sun is, and the colour of the air.
	Presets = {
		Clear = { Name = "Clear day", Time = 13.5, SunStrength = 1, SunBrightness = 2.2, Sky = daylight, Stars = 0,
			Color = Color3.fromRGB(194, 217, 240), Decay = Color3.fromRGB(133, 166, 197), Density = 0.12, Haze = 0.3 },
		Golden = { Name = "Golden hour", Time = 17.4, SunStrength = 0.85, SunBrightness = 1.8, Sky = warm, Stars = 0,
			Color = Color3.fromRGB(246, 219, 183), Decay = Color3.fromRGB(187, 149, 141), Density = 0.14, Haze = 0.5 },
		Overcast = { Name = "Cool overcast", Time = 11, SunStrength = 0.45, SunBrightness = 1.2, Sky = daylight, Stars = 0,
			Color = Color3.fromRGB(202, 209, 219), Decay = Color3.fromRGB(169, 181, 193), Density = 0.22, Haze = 1.2 },
		Night = { Name = "Starlight", Time = 21, SunStrength = 1, SunBrightness = 0.7, Sky = daylight, Stars = 2200,
			Color = Color3.fromRGB(168, 186, 221), Decay = Color3.fromRGB(125, 141, 181), Density = 0.1, Haze = 0.2 },
		Nebula = { Name = "Nebula galaxy", Time = 0, SunStrength = 0, SunBrightness = 0.5, Sky = nebula, Stars = 0, CelestialBodies = false,
			Color = Color3.fromRGB(185, 175, 221), Decay = Color3.fromRGB(101, 96, 151), Density = 0, Haze = 0 },
	},
}
