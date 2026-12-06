-- Rewards for playing, the marketplace limits, and the level needed to unlock each weapon.
return {
	-- XP and coins for playing a raid, and the extra for extracting.
	RaidXP = 1, ExtractionXP = 5, RaidCoins = 10, ExtractionCoins = 50,
	-- The biggest coin or XP multiplier a weekly event is allowed to give.
	MaxEventMultiplier = 10,
	-- Names of the saved-data stores for the marketplace, and its limits.
	MarketStore = "CacheOutMarket_v1", MarketIndex = "CacheOutMarketIndex_v1",
	MaxListings = 10, MaxPrice = 1000000000, PageSize = 20,
	-- The level a player needs before they can claim each weapon in the armory.
	Weapons = {
		{ Id = "Pistol", Level = 0, Category = "Gun" },
		{ Id = "Knife", Level = 1, Category = "Melee" }, { Id = "ReliableSMG", Level = 2, Category = "Gun" },
		{ Id = "BalancedAR", Level = 3, Category = "Gun" }, { Id = "Shotgun", Level = 3, Category = "Gun" },
		{ Id = "CloseSMG", Level = 4, Category = "Gun" }, { Id = "FastAR", Level = 4, Category = "Gun" },
		{ Id = "HeavyAR", Level = 5, Category = "Gun" }, { Id = "Deagle", Level = 5, Category = "Gun" },
		{ Id = "Scythe", Level = 6, Category = "Melee" }, { Id = "Sniper", Level = 7, Category = "Gun" },
	},
}
