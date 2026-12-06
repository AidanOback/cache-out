-- The numbers for every weapon: damage, fire rate, magazine size, range and recoil.
-- Change gun balance here, not in the weapon scripts.
local WeaponConfig = {
	-- Seconds to reload any gun.
	ReloadDuration = 1,
	-- How far shots can stray, in degrees, when firing without aiming.
	HipSpreadDegrees = { Pistol = 1.5, Deagle = 2, ReliableSMG = 1, CloseSMG = 1.2,
		BalancedAR = 3, FastAR = 3.2, HeavyAR = 3.5, Shotgun = 5, Sniper = 12 },
	-- Melee weapons. ArcDegrees is how wide the swing reaches.
	Melee = {
		Fist = { Damage = 25, Range = 5, Cooldown = 0.38, SwingDuration = 0.24, ArcDegrees = 10 },
		Scythe = { Damage = 55, Range = 7, Cooldown = 0.8, SwingDuration = 0.45, ArcDegrees = 14 },
		Knife = { Damage = 40, Range = 6, Cooldown = 0.55, SwingDuration = 0.32, ArcDegrees = 8 },
	},
	-- The sniper follow-up: after a sniper headshot that does not kill, a small red ball appears
	-- just off the shooter's aim for a moment. Shooting it as well deals the bonus damage.
	-- These set how long it lasts, the bonus damage, and where and how big the ball is.
	SniperFollowUpWindow = 0.5,
	SniperFollowUpDamage = 100,
	SniperFollowUpDistance = 6,
	SniperFollowUpSideOffset = 2.2,
	SniperFollowUpSize = 2,
	SniperFollowUpHeightOffset = 1.1,
	-- How far the view zooms when aiming, unless the gun sets its own.
	DefaultAimFov = 55,
	-- Every gun's recoil is multiplied by this.
	GlobalRecoilMultiplier = 4,
	-- The guns. Rpm is shots per minute. Damage falls off between FalloffStart and Range.
	Weapons = {
		Pistol = { DisplayName = "Glock 17", AmmoType = "Light", MagazineSize = 12, Damage = 16, Rpm = 240, Range = 110, FalloffStart = 30, MinimumDamageScale = 0.5, Recoil = 0.65, Automatic = false, Color = Color3.fromRGB(55, 60, 68), GroundSize = Vector3.new(1.5, 0.8, 0.35) },
		ReliableSMG = { DisplayName = "MP5", AmmoType = "Light", MagazineSize = 36, Damage = 10, Rpm = 600, Range = 145, FalloffStart = 60, MinimumDamageScale = 0.72, Recoil = 0.72, Automatic = true, Color = Color3.fromRGB(60, 95, 110), GroundSize = Vector3.new(2.1, 0.8, 0.4) },
		CloseSMG = { DisplayName = "Uzi", AmmoType = "Light", MagazineSize = 24, Damage = 13, Rpm = 720, Range = 70, FalloffStart = 18, MinimumDamageScale = 0.32, Recoil = 1.45, Automatic = true, Color = Color3.fromRGB(120, 65, 55), GroundSize = Vector3.new(1.9, 0.85, 0.45) },
		BalancedAR = { DisplayName = "M4A1", AmmoType = "Medium", MagazineSize = 30, Damage = 12, Rpm = 450, Range = 180, FalloffStart = 70, MinimumDamageScale = 0.6, Recoil = 1, Automatic = true, Color = Color3.fromRGB(70, 85, 65), GroundSize = Vector3.new(2.8, 0.8, 0.45) },
		FastAR = { DisplayName = "FAMAS", AmmoType = "Medium", MagazineSize = 32, Damage = 8, Rpm = 600, Range = 165, FalloffStart = 65, MinimumDamageScale = 0.58, Recoil = 0.62, Automatic = true, Color = Color3.fromRGB(60, 90, 125), GroundSize = Vector3.new(2.7, 0.75, 0.4) },
		HeavyAR = { DisplayName = "AK-47", AmmoType = "Medium", MagazineSize = 20, Damage = 28, Rpm = 300, Range = 200, FalloffStart = 80, MinimumDamageScale = 0.65, Recoil = 1.9, Automatic = true, Color = Color3.fromRGB(100, 75, 55), GroundSize = Vector3.new(3, 0.9, 0.5) },
		Shotgun = { DisplayName = "Remington 870", AmmoType = "Heavy", MagazineSize = 6, Damage = 9, Pellets = 9, SpreadDegrees = 5, AdsSpreadDegrees = 2.25, AdsRangeMultiplier = 1.2, Rpm = 75, Range = 65, FalloffStart = 12, MinimumDamageScale = 0.2, Recoil = 2.5, Automatic = false, HeadshotMultiplier = 1.25, AimFov = 60, Color = Color3.fromRGB(95, 70, 45), GroundSize = Vector3.new(3.2, 0.8, 0.5) },
		Deagle = { DisplayName = "Desert Eagle", AmmoType = "Heavy", MagazineSize = 7, Damage = 22, Rpm = 180, Range = 150, FalloffStart = 55, MinimumDamageScale = 0.6, Recoil = 2.1, Automatic = false, HeadshotMultiplier = 3, AimFov = 48, Color = Color3.fromRGB(110, 105, 90), GroundSize = Vector3.new(1.8, 0.9, 0.45) },
		Sniper = { DisplayName = "AWP", AmmoType = "Heavy", MagazineSize = 5, Damage = 50, Rpm = 50, Range = 500, FalloffStart = 250, MinimumDamageScale = 1, Recoil = 3, Automatic = false, HeadshotMultiplier = 1, AimFov = 28, SniperChallenge = true, ScopedRecoilMultiplier = 0.25, Color = Color3.fromRGB(50, 80, 60), GroundSize = Vector3.new(4, 0.75, 0.45) },
	},
}

return WeaponConfig
