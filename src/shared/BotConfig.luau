-- Settings for the computer-controlled raiders ("bots") that fill a raid when there are
-- not enough players. Change the numbers here to make bots easier, harder or different.
local Config = {
	-- Set to false to turn bots off. Raids then need four real players again.
	Enabled = true,
	-- How long a player waits in the queue before bots fill the empty places.
	FillAfterSeconds = 20,

	-- How good the bots are: "Normal" or "Hard". Each name is a set of numbers in Difficulties
	-- below (speed, eyesight, memory, aim and damage). To fine-tune, change the numbers there.
	Difficulty = "Hard",

	-- Names are picked at random, and the suffix is added so players can tell bots apart.
	Names = { "Rook", "Vex", "Moss", "Kestrel", "Dune", "Pike", "Ember", "Sable", "Flint", "Wren", "Onyx", "Tarn" },
	NameSuffix = " (Bot)",
	MaxHealth = 150,
	-- Each bot starts with one of these guns, picked at random.
	Weapons = { "Pistol", "ReliableSMG", "BalancedAR", "FastAR", "CloseSMG" },
	-- A bot drops its gun when it dies, so the player can take it.
	DropWeaponOnDeath = true,
	-- Whether killing a bot adds to the player's saved Kills number.
	KillsCount = true,
	-- How long a dead bot's body stays before it is cleaned up.
	BodyRemoveSeconds = 4,

	-- Teamwork. Bots do not shoot each other. The one exception is the Golden Cache:
	-- a bot carrying it is hunted by everyone, and it shoots back.
	-- Set this to true to make bots fight each other all the time.
	BotsFightEachOther = false,

	-- Each bot in a raid gets a different plan, so they do not all do the same thing.
	--   Rusher: goes for the Golden Cache almost straight away.
	--   Hunter: tracks down players and fights them, wherever they are on the map.
	--   Looter: opens chests and takes a better gun if it finds one.
	-- Whatever its plan, a bot drops it to go after a player who comes close or shoots it.
	-- ObjectiveDelaySeconds is how long that bot waits before it will go for the cache
	-- (a random time between the two numbers). ChestLimit is how many chests a looter opens.
	Strategies = {
		{ Id = "Rusher", ObjectiveDelaySeconds = { 6, 12 } },
		{ Id = "Hunter", ObjectiveDelaySeconds = { 45, 70 } },
		{ Id = "Looter", ObjectiveDelaySeconds = { 35, 55 }, ChestLimit = 3 },
	},
	-- Set to false and bots will never pick up the cache; they only fight and loot.
	CanCapture = true,
	-- How close a bot must stand to the cache to start capturing it, and how far above or
	-- below the bot the cache may be (it can sit on a pedestal).
	CaptureDistance = 8,
	CaptureHeight = 8,
	-- A bot this close to the cache grabs it even when a player is nearby. Further away,
	-- it deals with the nearby player first.
	CaptureCommitDistance = 25,

	-- Stopping the cache carrier. As soon as anyone else holds the cache, every bot drops
	-- its own plan and goes after them. (How fast they run is set by the difficulty.)
	HuntRange = { 6, 22 }, -- how close they push in once they can see the carrier
	-- If a bot can reach extraction this many studs sooner than the carrier, it waits there
	-- to cut them off instead of chasing from behind.
	InterceptLead = 30,

	-- Looting chests.
	LootDistance = 7, -- how close a bot stands to open a chest
	LootSeconds = 1.2, -- how long opening takes
	LootTimeoutSeconds = 25, -- give up on a chest it cannot reach after this long
	-- Guns a bot will swap to if it finds one in a chest that beats its own.
	LootableWeapons = { "Pistol", "ReliableSMG", "CloseSMG", "BalancedAR", "FastAR", "HeavyAR", "Deagle" },

	-- Bots make a new decision this often, in seconds.
	ThinkInterval = 0.2,

	-- Getting a clear shot. A bot that knows where an enemy is but cannot see them looks for
	-- a spot close by that it can step to and see them from, instead of walking the long way.
	VantageRange = 90, -- only when the enemy is this close
	VantageRadii = { 8, 16 }, -- how far from where it stands the bot looks for such a spot
	VantageDirections = 8, -- how many directions it tries at each distance
	VantageHoldSeconds = 0.8, -- how long it keeps a chosen spot before looking again

	-- Moving during a fight.
	PreferredRange = { 16, 42 }, -- bots try to stay this far from the enemy
	StrafeSeconds = { 0.8, 1.8 }, -- how long before switching sidestep direction
	StrafeDistance = 7,
	TurnSpeed = 9,

	-- Finding the way.
	-- When the goal is close, level and nothing is in the way, a bot just walks straight to it.
	DirectRunDistance = 45,
	DirectRunHeight = 5,
	DirectRunDrop = 8, -- there must be floor within this many studs below the straight line
	-- Further than this from where it is going, with nobody to shoot, a bot runs instead of walks.
	TravelDistance = 60,
	RepathSeconds = 2, -- wait before asking for a new route when none was found
	-- While chasing something that moves, a bot asks for a new route this often at most. On a
	-- big map a far-off target is checked less often: one extra second per ChaseRepathPerStuds
	-- of distance, up to ChaseRepathMaxSeconds.
	ChaseRepathSeconds = 0.6,
	ChaseRepathPerStuds = 60,
	ChaseRepathMaxSeconds = 4,
	WaypointReach = 3.5,
	-- If no route reaches the exact goal (it may sit on a pedestal or inside a chest), the bot
	-- tries the ground this far to each side of it.
	RouteGoalRing = 5,
	-- If there is still no route, it plans one for just this far toward the goal and tries
	-- again from there. This is what keeps bots moving on very large maps.
	RouteLegDistance = 160,
	-- With no route at all, a bot feels its way: it checks this far ahead for walls and
	-- drops, and turns by the smallest of these angles (in degrees) that is clear.
	SteerProbeDistance = 9,
	SteerAngles = { 0, 35, 70, 105, 140 },
	SteerHoldSeconds = 2.5, -- it keeps going round an obstacle the same way for this long
	StuckSeconds = 1.6, -- not moving for this long counts as stuck: the bot jumps and re-plans
	DetourSeconds = 1.2, -- a stuck bot also steps aside for this long before trying again
	RoamTimeoutSeconds = 20,
	FallRecoverDepth = 150, -- a bot that falls this far below the map is put back on its spawn
	Agent = { AgentRadius = 2, AgentHeight = 5, AgentCanJump = true },

	-- The difficulty levels. The one named in Difficulty above is used.
	Difficulties = {
		Normal = {
			WalkSpeed = 16, -- walking and fighting speed (a player walks at 18 and sprints at 28)
			TravelWalkSpeed = 20, -- running speed when its goal is far away
			HuntWalkSpeed = 21, -- running speed while chasing the cache carrier
			SightRange = 120, -- how far a bot can see
			MemorySeconds = 3, -- how long it keeps heading for where it last saw an enemy
			TrackSeconds = 0, -- how long after losing sight it still knows where that enemy really is
			AlertDistance = 0, -- a player this close is hunted, whatever the bot was doing
			AlertSeconds = 4, -- how long a bot that was shot hunts the nearest player
			ReactionSeconds = { 0.45, 0.9 }, -- delay before the first shot at a new target
			AimErrorDegrees = 3.2, -- how much bots miss by
			MovingAimErrorDegrees = 2.4, -- extra miss against a sprinting target
			HeadAimChance = 0.12, -- how often a bot aims for the head
			DamageScale = 0.6, -- bots deal this share of a gun's normal damage
			FireRateScale = 0.65, -- bots fire at this share of a gun's normal speed
			BurstShots = { 3, 6 },
			BurstPauseSeconds = { 0.4, 0.9 },
			ReloadSeconds = 1.8,
		},
		Hard = {
			WalkSpeed = 18,
			TravelWalkSpeed = 25,
			HuntWalkSpeed = 26,
			SightRange = 180,
			MemorySeconds = 10,
			TrackSeconds = 6,
			AlertDistance = 120,
			AlertSeconds = 8,
			ReactionSeconds = { 0.2, 0.45 },
			AimErrorDegrees = 1.9,
			MovingAimErrorDegrees = 1.6,
			HeadAimChance = 0.25,
			DamageScale = 0.85,
			FireRateScale = 0.85,
			BurstShots = { 4, 8 },
			BurstPauseSeconds = { 0.25, 0.6 },
			ReloadSeconds = 1.4,
		},
	},

	-- Colours for bot bodies. Each bot gets the next set.
	Palettes = {
		{ Body = Color3.fromRGB(58, 66, 74), Accent = Color3.fromRGB(214, 96, 68) },
		{ Body = Color3.fromRGB(70, 78, 58), Accent = Color3.fromRGB(226, 190, 82) },
		{ Body = Color3.fromRGB(60, 58, 80), Accent = Color3.fromRGB(128, 168, 232) },
		{ Body = Color3.fromRGB(78, 62, 58), Accent = Color3.fromRGB(110, 204, 160) },
	},
	SkinColor = Color3.fromRGB(196, 168, 140),
}

-- The chosen difficulty's numbers become ordinary settings (Config.WalkSpeed and so on), so
-- the rest of the game reads them the same way as everything above.
for name, value in Config.Difficulties[Config.Difficulty] or Config.Difficulties.Hard do
	Config[name] = value
end

return Config
