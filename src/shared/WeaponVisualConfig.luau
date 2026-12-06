-- How weapons look. Nothing here changes damage, ammo or fire rate (those are in WeaponConfig).
return {
	-- The glowing pad under an item on the ground.
	GroundDisplay = { Thickness = 0.045, Transparency = 0.38, Brightness = 0.6, LightRange = 5 },
	-- Where the weapon sits on screen in first person, for right- and left-handed players.
	UnarmedViewOffset = CFrame.new(0.95, -0.95, -1.65),
	LeftUnarmedViewOffset = CFrame.new(-0.95, -0.95, -1.65),
	ViewOffset = CFrame.new(1.32, -0.86, -1.75) * CFrame.Angles(0, math.rad(-3), math.rad(-3)),
	LeftViewOffset = CFrame.new(-1.32, -0.86, -1.75) * CFrame.Angles(0, math.rad(3), math.rad(3)),
	-- How big the weapon looks in first person.
	ViewScale = 0.72,
	-- How much the weapon bobs while walking and sways while turning.
	BobAmount = 0.022,
	SwayAmount = 0.0012,
	-- Zoom levels and the look of the sniper scope.
	RedDotFov = 72,
	SniperFov = 28,
	SniperLensFraction = 0.82,
	SniperBlurRows = 96,
	SniperBlurDepth = 0.6,
	SniperBlurIntensity = 1,
	-- How fast bullet trails travel and how thick they are.
	TracerSpeed = 650,
	TracerWidth = 0.065,
	-- The named colours used to paint weapon parts.
	Finishes = {
		Brass = Color3.fromRGB(156, 130, 76),
		Copper = Color3.fromRGB(139, 95, 63),
		Metal = Color3.fromRGB(49, 53, 52),
		Dark = Color3.fromRGB(26, 29, 28),
		Steel = Color3.fromRGB(102, 106, 102),
		Silver = Color3.fromRGB(183, 186, 187),
		Lens = Color3.fromRGB(39, 73, 70),
		Olive = Color3.fromRGB(83, 88, 66),
		Wood = Color3.fromRGB(100, 76, 51),
		Glove = Color3.fromRGB(46, 49, 40),
		Sleeve = Color3.fromRGB(75, 82, 62),
	},
	-- The real gun each weapon is modelled on, with its length and main colour.
	Profiles = {
		Pistol = { Reference = "Glock 17", Kind = "Pistol", Length = 1.35, Finish = "Dark" },
		Deagle = { Reference = "Desert Eagle Mark XIX", Kind = "Pistol", Length = 1.65, Finish = "Steel", Heavy = true },
		ReliableSMG = { Reference = "MP5", Kind = "SMG", Length = 2.05, Finish = "Olive" },
		CloseSMG = { Reference = "Uzi", Kind = "SMG", Length = 1.85, Finish = "Dark", Compact = true },
		BalancedAR = { Reference = "M4A1", Kind = "Rifle", Length = 2.8, Finish = "Olive" },
		FastAR = { Reference = "FAMAS", Kind = "Rifle", Length = 2.5, Finish = "Dark", Lightweight = true },
		HeavyAR = { Reference = "AK-47", Kind = "Rifle", Length = 3.05, Finish = "Wood", Heavy = true },
		Shotgun = { Reference = "Remington 870", Kind = "Shotgun", Length = 3.25, Finish = "Wood" },
		Sniper = { Reference = "AWP", Kind = "Sniper", Length = 3.8, Finish = "Olive" },
	},
}
