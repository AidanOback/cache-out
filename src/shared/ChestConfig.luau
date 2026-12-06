-- Settings for the loot chests found in a raid.
return {
	-- How many chests each raid has, and how many of those are gold chests with better loot.
	Count = 20,
	HighTierCount = 4,
	-- One normal chest always holds this item.
	GuaranteedUtility = "HeartbeatSensor",
	-- How much clear floor a chest needs around it.
	PlacementRadius = 4.5,
	-- On the city map, this many of the chests are placed inside buildings.
	CityIndoorCount = 16,
	-- An opened chest shows its loot this far above the chest.
	LootDisplayHeight = 0.25,
	-- What a normal chest can hold, and what a gold chest can hold.
	NormalGear = { "ReliableSMG", "CloseSMG", "BalancedAR", "FastAR", "HeavyAR", "Shotgun", "Knife", "HeartbeatSensor", "Medkit" },
	HighTierGear = { "Sniper", "Scythe", "Deagle" },
	-- Glow colours for the two kinds of chest.
	NormalColor = Color3.fromRGB(107, 181, 162),
	HighTierColor = Color3.fromRGB(238, 182, 83),
}
