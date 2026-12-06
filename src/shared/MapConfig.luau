-- Describes the lobby and every raid map: which named parts in the imported 3D models are
-- the spawn pads, the floor, the cache spot and the extraction zones.
return {
	-- How far from the lobby the arena is placed.
	ArenaGap = 180,
	CityBackdropRadiusFraction = 2.5, -- Decorative radius 400 / playable radius 160.
	-- The current lobby model and the names of its key parts.
	Lobby2 = {
		ModelName = "CacheOut_Lobby2", TemplateName = "CacheOutLobby2Template",
		Spawn = "Arrival_Floor", Floor = "MainHub_Floor", Gate = "QueuePad_02",
		SourcePlatformWidth = 84, SourcePlatformDepth = 96,
		RangeFloor = "RangeWalkway_Floor", RangeRoof = "RangeWalkwayRoof", RangeSourceWidth = 20, RangeSourceDepth = 56,
		RangeOpeningWidth = 17, RangeOpeningHeight = 18,
	},
	-- The first lobby and the names of its key parts.
	Lobby = {
		Spawn = "Social_PlatformInlay",
		Floor = "Central_OriginalPlatform",
		Gate = "RaidGate_Focus_Lens",
		SourcePlatformWidth = 42,
		SourcePlatformDepth = 80,
		SpawnOffsets = { Vector2.new(-4, -4), Vector2.new(0, -4), Vector2.new(4, -4), Vector2.new(-4, 0),
			Vector2.new(4, 0), Vector2.new(-4, 4), Vector2.new(0, 4), Vector2.new(4, 4) },
	},
	-- Maps that were removed from the game. Their models may still be saved in the place file.
	-- When the server starts it deletes any model whose name begins with one of these, so they
	-- never load, never show and never appear in the map vote.
	RetiredModels = { "Backrooms", "Abandoned_Subway", "CastleArena" },
	-- The raid maps. Spawns, Floor, Objective and Exits are names of parts inside the map model.
	-- SpawnRadiusFraction is how far the spawns are from the middle compared with the map's edge.
	Maps = {
		{
			Id = "Forest2", Name = "Forest Arena 2", Theme = "Forest",
			Spawns = { "Spawn1_Pad", "Spawn2_Pad", "Spawn3_Pad", "Spawn4_Pad" },
			Floor = "Terrain_ArenaFloor", Objective = "CenterObjective_ItemPlaceholder",
			-- Used if the placeholder part has been deleted from the imported map.
			ObjectiveFallback = "CenterObjective_Pedestal",
			SpawnRadiusFraction = 25.8 / 33,
			Exits = { "Treehouse1_Deck", "Treehouse2_Deck", "Treehouse3_Deck", "Treehouse4_Deck" },
		},
		{
			Id = "City1", Name = "City 1", Theme = "City",
			Spawns = { "PLAYER 1 | SPAWN 1", "PLAYER 2 | SPAWN 1", "PLAYER 3 | SPAWN 1", "PLAYER 4 | SPAWN 1" },
			Floor = "CITY 01 | circular foundation", Objective = "EXTRACTION ITEM | spawn placeholder",
			ObjectiveFallback = "CAPTURE | central objective",
			SpawnRadiusFraction = math.sqrt(128^2 + 4.5^2) / 160,
			Exits = { "Extraction arrival landing" },
		},
		{
			Id = "City1", Name = "City", Theme = "City", ModelName = "city1", Optimized = true, Priority = 1,
			Spawns = { "SPAWN P1 PAD1", "SPAWN P2 PAD1", "SPAWN P3 PAD1", "SPAWN P4 PAD1" },
			Floor = "BASE CITY 01 | circular foundation", Objective = "OBJECTIVE ITEM",
			SpawnRadiusFraction = math.sqrt(128^2 + 4.5^2) / 160,
			DiscoveryExits = { "EXTRACTION STAIRS Q1" },
			Exits = { "CityExtractionLanding1", "CityExtractionLanding2", "CityExtractionLanding3", "CityExtractionLanding4" },
		},
		{
			Id = "Pompeii", Name = "Pompeii", Theme = "Pompeii", ModelName = "Pompeii_Vast_Optimized",
			RuntimeData = "PompeiiVastRuntimeData", RevisionMarker = "POMPEII_VAST_OPTIMIZED_REVISION6", ScaleMarker = "SCALE_20_STUDS",
			CollisionFolder = "_PompeiiVastNativeCollision", CollisionTag = "PompeiiVastGenerated",
			Spawns = { "SPAWN_E_01", "SPAWN_N_01", "SPAWN_W_01", "SPAWN_S_01" },
			-- These support parts are created by the server when it starts, from the imported model.
			Floor = "ISLAND_MainFoundation", Objective = "OBJECTIVE_ExtractionItem",
			Exits = { "EXTRACTION_Trigger" }, ExitSupport = "EXTRACTION_Dais",
			SpawnRadiusFraction = 512.5 / 555, BackdropRadiusFraction = 3800 / 555,
			PreserveAppearance = true, PreviewExcludePrefixes = { "WATER_" },
			HiddenMeshes = { "RELIC_VisualPlaceholder", "SCALE_20_STUDS", "POMPEII_VAST_OPTIMIZED_REVISION6",
				"SPAWN_E_01", "SPAWN_N_01", "SPAWN_W_01", "SPAWN_S_01" },
		},
	},
}
