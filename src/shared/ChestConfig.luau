-- Settings for the loot chests found in a raid.
return {
	-- How many chests each raid has, and how many of those are gold chests with better loot.
	Count = 30,
	HighTierCount = 4,
	-- One normal chest always holds this item.
	GuaranteedUtility = "HeartbeatSensor",
	-- How much clear floor a chest needs around it.
	PlacementRadius = 4.5,
	-- Still leaves room for the chest and lid when open ground is limited.
	FallbackPlacementRadius = 3.25,
	-- On the city map, this many of the chests are placed inside buildings.
	CityIndoorCount = 24,
	-- An opened chest shows its loot this far above the chest.
	LootDisplayHeight = 0.25,
	-- A gun roll uses this same pool in either chest tier. The raid vote can exclude a gun.
	Weapons = { "Pistol", "ReliableSMG", "CloseSMG", "BalancedAR", "FastAR", "HeavyAR", "Shotgun", "Deagle", "Sniper" },
	NormalUtilities = { "Knife", "HeartbeatSensor", "Medkit" },
	GoldUtilities = { "Scythe" },
	NormalUtilityChance = 0.20,
	GoldUtilityChance = 0.15,
	-- Glow colours for the two kinds of chest.
	NormalColor = Color3.fromRGB(107, 181, 162),
	HighTierColor = Color3.fromRGB(238, 182, 83),
}
