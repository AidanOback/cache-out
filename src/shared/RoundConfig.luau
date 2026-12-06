-- The main rules of a raid: how many players, how long things take, and names of key map parts.
-- Times are in seconds.
return {
	-- How many raiders are in one raid.
	MaxPlayers = 4,
	-- How long players get to vote for a map, and the countdown before the raid starts.
	MapVoteDuration = 8,
	StartCountdown = 5,
	-- The longest a raid can last.
	MaxRaidDuration = 300,
	-- Killing the cache carrier in the final moments gives the raid this many more seconds.
	ClutchDeathBonus = 20,
	-- When only one raider is left alive, capturing and extracting take this long instead.
	SoloCaptureDuration = 1,
	SoloExfilDuration = 1,
	-- A player's full health.
	PlayerMaxHealth = 150,
	-- Names of parts in the forest map, used when a map does not list its own.
	SpawnMarkerNames = { "Spawn1_Pad", "Spawn2_Pad", "Spawn3_Pad", "Spawn4_Pad" },
	ObjectiveMarkerName = "CenterObjective_ItemPlaceholder",
	FloorMarkerName = "Terrain_ArenaFloor",
	TreehouseDeckNames = { "Treehouse1_Deck", "Treehouse2_Deck", "Treehouse3_Deck", "Treehouse4_Deck" },
	-- Measured on the forest map: spawns are 25.8 studs from the middle and the floor is 33 studs wide.
	SpawnRadiusFraction = 25.8 / 33,
	-- Loot and chests are kept at least this far in from the arena edge.
	PlacementBoundaryInset = 2,
	-- Parts of the forest dome that players can walk through.
	NonCollidingArenaMeshes = {
		"ArenaBoundary_DomeShell",
		"DomeFrame_WeatheredRibs",
		"DomeFrame_MossWallCap",
	},
	-- The vote on sniper rifles, held alongside the map vote. If more players vote to ban them
	-- than to allow them, the guns in Weapons do not appear in that raid: a player who chose one
	-- starts with LoadoutReplacement instead. Random chest rolls skip banned weapons.
	SniperVote = { Weapons = { "Sniper" }, LoadoutReplacement = "Pistol", ChestReplacement = "Deagle" },
	-- How long a player must hold the interact key to capture the Golden Cache.
	GoldenHoldDuration = 5,
	-- How long the carrier must stay in the extraction zone to win.
	ExfilDuration = 20,
	-- How high above the zone a carrier can be and still count as inside it, so jumping does not reset progress.
	ExfilJumpTolerance = 18,
	-- How often the minimap sweeps for deployed bots and the player carrying the cache.
	RadarPulseInterval = 5,
	-- How many studs of the map the minimap shows from side to side.
	MapWorldSize = 90,
	-- Loot is kept at least this far apart.
	LootSpacing = 3,
	-- How many random spots the game tries before giving up on placing something.
	PlacementAttempts = 600,
	-- The name of the saved-data store for extracted items, and how long to wait before retrying a failed save.
	StorageDataStore = "CacheOutExtractedStorage_v1",
	StorageRetrySeconds = 30,
}
