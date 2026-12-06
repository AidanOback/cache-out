-- Runs a raid from start to finish: the queue, the map vote, the countdown, the raid clock,
-- capturing and extracting the Golden Cache, and sending everyone back to the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GroundItemService = require(script.Parent.GroundItemService)
local ChestService = require(script.Parent.ChestService)
local InventoryStore = require(script.Parent.InventoryStore)
local ArenaService = require(script.Parent.ArenaService)
local RoundConfig = require(ReplicatedStorage.Shared.RoundConfig)
local Catalog = require(ReplicatedStorage.Shared.ExtractionCatalog)
local ExtractionRules = require(ReplicatedStorage.Shared.ExtractionRules)
local ExtractionRng = require(script.Parent.ExtractionRng)
local StorageService = require(script.Parent.StorageService)
local RaidQueue = require(script.Parent.RaidQueue)
local MapVote = require(script.Parent.MapVote)
local Customize = require(script.Parent.CustomizeService)
local ShootingRange = require(script.Parent.ShootingRangeService)
local Deployment = require(script.Parent.RaidDeployment)
local Progression = require(script.Parent.ProgressionService)
local EventService = require(script.Parent.EventService)
local Bots = require(script.Parent.BotService)
local BotConfig = require(ReplicatedStorage.Shared.BotConfig)
local Buffs = require(script.Parent.BuffService)
local RaidRules = require(script.Parent.RaidRules)

local roundEvent = ReplicatedStorage:FindFirstChild("RoundEvent")
if roundEvent and not roundEvent:IsA("RemoteEvent") then roundEvent:Destroy(); roundEvent = nil end
if not roundEvent then roundEvent = Instance.new("RemoteEvent"); roundEvent.Name = "RoundEvent"; roundEvent.Parent = ReplicatedStorage end

local activePlayers = {}
local usedSlots = {}
local participants = {}
local exfilStarted = {}
-- Whether the carrier is inside the zone is remembered here, so it does not matter which script hears about a death first.
local exfilInside = {}
local clutchCarrier
-- Marks (or clears) the "clutch": time has run out, but the carrier is standing in the
-- extraction zone, so the raid carries on until they extract or are stopped.
local function setClutch(player)
	clutchCarrier = player
	Workspace:SetAttribute("RaidClutch", player ~= nil)
	Workspace:SetAttribute("RaidClutchCarrier", player and player.UserId or nil)
end
setClutch(nil)
local roundActive = false
-- True while the current raid was started with fewer than four players (bots took the other places).
local shortHandedRaid = false
local exfilPad
-- With bots on, a queue that has waited long enough starts without being full, and bots take the empty places.
local queue = RaidQueue.new(RoundConfig.MaxPlayers, 0)
local vote = MapVote.new(RoundConfig.MapVoteDuration)
local voteRemote = Instance.new("RemoteEvent")
voteRemote.Name, voteRemote.Parent = "MapVoteRequest", ReplicatedStorage
-- Sends every player the latest state of the map vote.
local function pushVote()
	Workspace:SetAttribute("MapVoteEndsAt", vote.EndsAt)
	for _, player in Players:GetPlayers() do roundEvent:FireClient(player, "MapVote", vote:Snapshot(player)) end
end
-- Cancels the map vote.
local function cancelVote()
	if not vote.Roster then return end
	vote:Clear(); pushVote()
end
voteRemote.OnServerEvent:Connect(function(player, choice, revision)
	if choice == "Get" then
		local now = Workspace:GetServerTimeNow()
		if now < (player:GetAttribute("MapVoteSyncAfter") or 0) then return end
		player:SetAttribute("MapVoteSyncAfter", now + 0.5)
		roundEvent:FireClient(player, "MapVote", vote:Snapshot(player)); return
	end
	if player:GetAttribute("Queued") ~= true or player:GetAttribute("InRound") == true then return end
	local now = Workspace:GetServerTimeNow()
	-- The same request carries either a map choice or a vote on sniper rifles.
	local accepted
	if choice == "SnipersAllow" or choice == "SnipersBan" then
		accepted = vote:CastSnipers(player, choice == "SnipersAllow", revision, now)
	else
		accepted = vote:Cast(player, choice, revision, now)
	end
	if accepted then pushVote() end
end)
local leaving = {}
local random = Random.new()
Players.RespawnTime = 0

Workspace:SetAttribute("ArenaReady", false)
Workspace:SetAttribute("ArenaError", nil)
local ready, message = pcall(ArenaService.InitializeLobby)
if not ready then
	warn("Cache Out arena setup failed: " .. tostring(message))
	Workspace:SetAttribute("ArenaError", tostring(message))
	return
end

local startPad = ArenaService.StartPad
local startPrompt = Instance.new("ProximityPrompt")
startPrompt.ActionText = "Join / leave queue"
startPrompt.ObjectText = "Cache Out / 4 players"
startPrompt.KeyboardKeyCode = Enum.KeyCode.H
startPrompt.HoldDuration = 0.5
startPrompt.MaxActivationDistance = 12
startPrompt.Parent = startPad

-- Teleports a player to a position.
local function movePlayer(player, cf)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		character:PivotTo(cf)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		-- Tell the player's camera which way to face after a teleport. A counter is included so
		-- that two teleports facing the same way are both noticed.
		local previous = character:GetAttribute("SpawnView")
		local direction = cf.LookVector
		character:SetAttribute("SpawnView", Vector3.new(math.atan2(-direction.X, -direction.Z), 0,
			(previous and previous.Z or 0) + 1))
	end
end

-- Sends a player their latest inventory.
local function pushState(player)
	roundEvent:FireClient(player, "InventoryState", InventoryStore.GetState(player))
end

-- Marks a player as in a raid or out of it.
local function setRoundState(player, value)
	if not value then InventoryStore.CancelReload(player); InventoryStore.GetData(player).Medkit = nil end
	player:SetAttribute("InRound", value)
	if not value then Deployment.Release(player); player:SetAttribute("SoloSurvivor", false) end
	roundEvent:FireClient(player, "RoundState", value)
	pushState(player)
end

-- When the last player has left the raid, clears everything up ready for the next one.
local function finishIfEmpty()
	if next(activePlayers) then return end
	roundActive = false
	Deployment.Cancel()
	Workspace:SetAttribute("RaidStartsAt", nil)
	Workspace:SetAttribute("RaidEndsAt", nil)
	setClutch(nil)
	table.clear(exfilInside)
	table.clear(exfilStarted)
	Workspace:SetAttribute("RaidPlayersAlive", 0)
	table.clear(usedSlots)
	table.clear(participants)
	GroundItemService.Clear()
	ChestService.Clear()
	Bots.Clear()
	if exfilPad then exfilPad:Destroy(); exfilPad = nil end
	Workspace:SetAttribute("RoundPhase", "Waiting")
	Workspace:SetAttribute("MatchCarrierName", "")
	Workspace:SetAttribute("ExfilPosition", nil)
	Workspace:SetAttribute("ObjectivePosition", nil)
	Workspace:SetAttribute("ObjectiveTaken", false)
	Workspace:SetAttribute("ExfilRevealed", false)
	roundEvent:FireAllClients("ExtractionAlert", nil)
	startPrompt.Enabled = true
end

-- Takes a player out of the raid and puts them back in the lobby.
local function sendToLobby(player)
	activePlayers[player] = nil
	exfilStarted[player] = nil
	exfilInside[player] = nil
	movePlayer(player, ArenaService.GetLobbyCFrame(player))
	player:SetAttribute("ReturnLockedUntil", Workspace:GetServerTimeNow() + 5)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then humanoid.Health = humanoid.MaxHealth end
	roundEvent:FireClient(player, "ExfilProgress", 0)
	setRoundState(player, false)
	finishIfEmpty()
end

-- The weekly event that was running when this raid was set up. It applies to the whole raid.
local matchEvent

-- A player extracted: saves their reward, records the win, and ends the raid for everyone.
local function completeRaid(winner)
	if not roundActive or not InventoryStore.HasExtractionItem(winner) then return end
	roundActive = false
	local secured = InventoryStore.GetData(winner).ExtractionItem
	local reward = secured and { DisplayName = secured.DisplayName, RarityOdds = secured.RarityOdds,
		Wearable = secured.Kind == "Item" } or nil
	local _, unlockedOdds = InventoryStore.SecureExtraction(winner)
	local returning = {}
	for player in activePlayers do table.insert(returning, player) end
	for _, player in returning do
		Progression.Finish(player, player == winner, false)
		InventoryStore.DrainOnDeath(player)
		sendToLobby(player)
		roundEvent:FireClient(player, "Result", { Won = player == winner,
			UnlockedOdds = player == winner and unlockedOdds or nil, Reward = player == winner and reward or nil,
			Stats = Progression.State(player), Event = matchEvent and matchEvent.Name or nil,
			Reason = player == winner and "Extracted" or "OpponentExtracted",
			Text = player == winner and "EXTRACTION SUCCESSFUL" or (winner.DisplayName .. " extracted. Raid lost.") })
	end
end

-- A bot carried the cache out: the cache is gone and every player in the raid loses.
local function botExtracted(bot)
	if not roundActive then return end
	roundActive = false
	local returning = {}
	for player in activePlayers do table.insert(returning, player) end
	for _, player in returning do
		Progression.Finish(player, false, false)
		InventoryStore.DrainOnDeath(player)
		sendToLobby(player)
		roundEvent:FireClient(player, "Result", { Won = false, Reason = "OpponentExtracted", Stats = Progression.State(player),
			Event = matchEvent and matchEvent.Name or nil, Text = bot.Name .. " extracted. Raid lost." })
	end
end

-- Time ran out with nobody extracting. Everyone goes back to the lobby with nothing.
local function expireRaid()
    roundActive = false
    local returning = {}; for player in activePlayers do table.insert(returning, player) end
    for _, player in returning do
        Progression.Finish(player, false, false)
        InventoryStore.DrainOnDeath(player)
        sendToLobby(player)
        roundEvent:FireClient(player, "Result", { Won = false, Reason = "Timeout", Stats = Progression.State(player),
            Event = matchEvent and matchEvent.Name or nil, Text = "Time expired. No extraction." })
    end
end

-- The carrier died in the extraction zone after time ran out. The raid gets a few more
-- seconds so someone else can grab the cache. Returns true if that happened.
local function clutchDeath(player, character, now)
	if not roundActive or not activePlayers[player]
		or now < (Workspace:GetAttribute("RaidEndsAt") or math.huge)
		or not exfilInside[player] or (exfilStarted[player] or 0) <= 0 then return false end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or not ArenaService.IsAtExfil(root, humanoid) then return false end
	-- Clear the carrier's extraction progress first, so this death cannot be counted twice.
	exfilInside[player], exfilStarted[player] = nil, nil
	setClutch(nil)
	Workspace:SetAttribute("RaidEndsAt", now + RoundConfig.ClutchDeathBonus)
	roundEvent:FireAllClients("ExtractionAlert", nil)
	return true
end

-- Sets up a new raid: picks the map, places chests and the extraction zone, and rolls the reward.
local function prepareRound(highestRebirths, leader, mapId, snipersAllowed)
	setClutch(nil)
	-- This is set before chests are filled and starting gear is handed out, as both depend on it.
	RaidRules.SetSnipersAllowed(snipersAllowed)
	ArenaService.SelectMap(mapId)
	local exfilPosition = ArenaService.FindExfilPosition()
	if not exfilPosition then
		warn("The selected map has no usable extraction surface. Check its named extraction markers and collisions.")
		return false
	end
	GroundItemService.Clear()
	exfilPad = ArenaService.CreateExfil(exfilPosition)
	Workspace:SetAttribute("ExfilPosition", exfilPad.Position)
	Workspace:SetAttribute("ObjectivePosition", ArenaService.ObjectivePosition)
	Workspace:SetAttribute("ObjectiveTaken", false)
	print("Cache Out extraction placed on " .. ArenaService.LastExfilDeck .. " at " .. tostring(exfilPad.Position))
	local occupied = { exfilPosition, ArenaService.ObjectivePosition }
	ChestService.Spawn(occupied)
	local forcedCoin = RunService:IsStudio() and Workspace:GetAttribute("TestForceRebirthCoin") == true
	if forcedCoin then
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("RebirthTesting") ~= true then StorageService.SetTestRebirths(player, StorageService.GetRebirths(player)) end
		end
		Workspace:SetAttribute("TestForceRebirthCoin", false)
	end
	matchEvent = EventService.Current()
	local effectiveRebirths = highestRebirths + (matchEvent and matchEvent.BonusRebirths or 0)
	local reward = forcedCoin and table.clone(Catalog.Coin) or ExtractionRng.Roll(effectiveRebirths)
	Workspace:SetAttribute("MatchEventId", matchEvent and matchEvent.Id or nil)
	Workspace:SetAttribute("MatchRebirths", highestRebirths)
	Workspace:SetAttribute("MatchRebirthLeader", leader)
	Workspace:SetAttribute("MatchRewardLabel", reward.DisplayName)
	Workspace:SetAttribute("MatchRewardOdds", reward.RarityOdds)
	Workspace:SetAttribute("RoundPhase", "Deploying")
	Workspace:SetAttribute("MatchRebirthPower", ExtractionRng.Power(effectiveRebirths))
	GroundItemService.Create("GoldenExtraction", ArenaService.ObjectivePosition, Catalog.Attributes(reward))
	roundActive = true
	return true
end

-- Puts a player at their spawn pad with their starting gear.
local function enterArena(player, slot)
	local character = player.Character
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	usedSlots[slot] = true
	participants[player] = true
	activePlayers[player] = slot
	InventoryStore.ResetForRound(player, RaidRules.LoadoutItem)
	Buffs.Clear(player)
	if not RaidRules.SnipersAllowed() then roundEvent:FireClient(player, "Notice", "Sniper rifles are banned this raid (voted).") end
	humanoid.MaxHealth = RoundConfig.PlayerMaxHealth
	humanoid.Health = humanoid.MaxHealth
	player:SetAttribute("LastCombatAt", Workspace:GetServerTimeNow())
	local forceField = character:FindFirstChildOfClass("ForceField")
	if forceField then forceField:Destroy() end
	movePlayer(player, ArenaService.Spawns[slot])
	Deployment.Lock(player)
	setRoundState(player, true)
end

-- Takes a player out of the queue, cancelling the map vote if they were part of it.
local function leaveQueue(player)
	queue:Leave(player)
	if vote.Roster and table.find(vote.Roster, player) then cancelVote() end
	player:SetAttribute("Queued", false)
	player:SetAttribute("QueuePosition", nil)
	player:SetAttribute("QueueTouchSuppressed", true)
end

-- Adds a player to the queue if they are able to play.
local function joinQueue(player, explicit, fromMenu)
	if player:GetAttribute("InShootingRange") == true then return end
	if not explicit and player:GetAttribute("QueueTouchSuppressed") then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not body or body.Health <= 0 or activePlayers[player] or leaving[player]
		or (not fromMenu and Workspace:GetServerTimeNow() < (player:GetAttribute("ReturnLockedUntil") or 0)) then return end
	local localPosition = startPad.CFrame:PointToObjectSpace(root.Position)
	if not fromMenu and (math.abs(localPosition.X) > startPad.Size.X / 2 + 6 or math.abs(localPosition.Z) > startPad.Size.Z / 2 + 6
		or math.abs(localPosition.Y) > 10) then return end
	if queue:Join(player, Workspace:GetServerTimeNow()) then player:SetAttribute("Queued", true); player:SetAttribute("QueueTouchSuppressed", false) end
end

startPrompt.Triggered:Connect(function(player)
	if player:GetAttribute("Queued") then leaveQueue(player) else joinQueue(player, true) end
end)
startPad.Touched:Connect(function(hit)
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	if player then joinQueue(player) end
end)

local lobbyRequest = Instance.new("RemoteFunction")
lobbyRequest.Name, lobbyRequest.Parent = "LobbyTravelRequest", ReplicatedStorage
local travelTimes = {}
-- Travel requests from the lobby menu: queue up, visit Customize, or go to and from the shooting range.
lobbyRequest.OnServerInvoke = function(player, action)
    local now = Workspace:GetServerTimeNow()
    if now < (travelTimes[player] or 0) then return false, "Please wait a moment before travelling again." end
    if player:GetAttribute("InRound") == true then return false, "Finish your raid before travelling." end
    travelTimes[player] = now + 0.5
    if action == "Queue" and player:GetAttribute("InShootingRange") ~= true then
        if player:GetAttribute("Queued") then leaveQueue(player); return true end
        local character = player.Character
        local body = character and character:FindFirstChildOfClass("Humanoid")
        if not body or not character:FindFirstChild("HumanoidRootPart") then
            return false, "Your character is still loading. Wait a moment, then try again."
        end
        if body.Health <= 0 then return false, "Waiting for your character to respawn." end
        joinQueue(player, true, true)
        if player:GetAttribute("Queued") then return true end
        return false, "The queue is not ready yet. Please try again in a moment."
    elseif action == "Customize" then return Customize.Enter(player)
    elseif action == "Range" then return ShootingRange.Teleport(player, true, now)
    elseif action == "Lobby" and player:GetAttribute("InShootingRange") == true then return ShootingRange.Teleport(player, false, now) end
    return false
end
Players.PlayerRemoving:Connect(function(player) travelTimes[player] = nil end)

-- Runs many times a second while no raid is on. Moves the queue along, runs the map vote,
-- and starts the raid when the group is ready.
local function updateLobby(now)
	local loaded = Workspace:GetAttribute("ArenaReady") == true
	for _, player in Players:GetPlayers() do
		if leaving[player] then continue end
		if not StorageService.IsLoaded(player) then loaded = false end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - startPad.Position).Magnitude > startPad.Size.Magnitude / 2 + 6 then
			player:SetAttribute("QueueTouchSuppressed", false)
		end
	end
	-- This is read every time, so bot filling can be changed or switched off without restarting the server.
	queue.FillAfter = BotConfig.Enabled and BotConfig.FillAfterSeconds or nil
	local candidates = queue:Update(now, not roundActive and loaded, function(player)
		local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local valid = player.Parent and not leaving[player] and not activePlayers[player] and body and body.Health > 0
			and player:GetAttribute("InShootingRange") ~= true
			and player.Character:FindFirstChild("HumanoidRootPart") ~= nil
		if not valid then player:SetAttribute("Queued", false); player:SetAttribute("QueuePosition", nil) end
		return valid
	end)
	Workspace:SetAttribute("QueueCount", #queue.Players)
	Workspace:SetAttribute("LobbyReadyCount", #queue.Players)
	Workspace:SetAttribute("CountdownEndsAt", nil)
	for index, player in queue.Players do player:SetAttribute("QueuePosition", index) end
	-- Each player's bot timer runs from their own join. The raid starts when the first of the
	-- next raid's players has waited the full time, so that is the countdown its players see.
	-- Only they see it: nobody else in the lobby is shown a timer.
	local fillAt = not roundActive and loaded and queue:FillAt() or nil
	local inNextRaid = {}
	for index = 1, math.min(RoundConfig.MaxPlayers, #queue.Players) do inNextRaid[queue.Players[index]] = true end
	for _, player in Players:GetPlayers() do
		player:SetAttribute("QueueFillAt", inNextRaid[player] and fillAt or nil)
	end
	if ArenaService.QueueLabel then
		ArenaService.QueueLabel.Text = string.format("RAID QUEUE %d / %d\n%s", #queue.Players, RoundConfig.MaxPlayers,
			"Walk on to join / H to leave")
	end
	if roundActive then return false end
	Workspace:SetAttribute("RoundPhase", loaded and "Waiting" or "Loading")
	if not candidates then cancelVote(); return false end
	if not vote:Matches(candidates) then
		local options, seen = {"Random"}, {}
		for _, record in ArenaService.Maps do seen[record.Definition.Id] = true end
		for _, definition in require(ReplicatedStorage.Shared.MapConfig).Maps do
			if seen[definition.Id] then table.insert(options, definition.Id) end
		end
		vote:Start(candidates, options, now); pushVote()
	end
	Workspace:SetAttribute("RoundPhase", "Voting")
	if now < vote.EndsAt then return false end
	local mapId = vote:Result(function(a, b) return random:NextInteger(a, b) end)
	local snipersAllowed = vote:SnipersAllowed()
    local highest, leader = 0, "No rebirths yet"
    for _, player in candidates do
        local count = StorageService.GetRebirths(player)
        if count > highest then highest, leader = count, player.DisplayName end
    end
    local started = prepareRound(highest, leader, mapId, snipersAllowed)
	cancelVote()
	if not started then queue.EndsAt = nil; return false end
	queue:Commit(candidates)
	for _, player in candidates do player:SetAttribute("Queued", false); player:SetAttribute("QueuePosition", nil) end
	Workspace:SetAttribute("CountdownEndsAt", nil)
	local slots = {}
	for index = 1, RoundConfig.MaxPlayers do slots[index] = index end
	shortHandedRaid = #candidates < RoundConfig.MaxPlayers
	for index = 1, RoundConfig.MaxPlayers do
		local slot = table.remove(slots, random:NextInteger(1, #slots))
		if candidates[index] then
			enterArena(candidates[index], slot)
		else
			-- A group smaller than four only happens when bots are on: bots take the empty spawn pads.
			-- The players are already held at their spawns at this point, so a bot that fails to appear
			-- is reported and skipped. It must never stop the countdown from starting.
			usedSlots[slot] = true
			local spawned, problem = pcall(Bots.Spawn, slot, ArenaService.Spawns[slot])
			if not spawned then warn("Cache Out bot could not be spawned: " .. tostring(problem)) end
		end
	end
	Workspace:SetAttribute("RaidStartsAt", Deployment.Begin(Workspace:GetServerTimeNow(), RoundConfig.StartCountdown))
	Workspace:SetAttribute("RoundPhase", "Countdown")
	return true
end

-- Hooks up one player.
local function setupPlayer(player)
	InventoryStore.SetupPlayer(player)
	player.RespawnLocation = ArenaService.GetLobbySpawn(player)
	player:SetAttribute("InRound", false)
	player:SetAttribute("InShootingRange", false)
	player:SetAttribute("Queued", false)
	-- Watches a character so that dying in a raid is handled properly.
	local function watchCharacter(character)
		local humanoid = character:WaitForChild("Humanoid")
		character:WaitForChild("HumanoidRootPart")
		if player.Character ~= character then return end
		ShootingRange.SetMode(player, false)
		humanoid.MaxHealth = RoundConfig.PlayerMaxHealth
		humanoid.Health = humanoid.MaxHealth
		movePlayer(player, ArenaService.GetLobbyCFrame(player))
		setRoundState(player, false)
		humanoid.Died:Connect(function()
			leaveQueue(player)
			local lost = activePlayers[player] ~= nil
			clutchDeath(player, character, Workspace:GetServerTimeNow())
			activePlayers[player] = nil
			exfilStarted[player] = nil
			exfilInside[player] = nil
			setRoundState(player, false)
			roundEvent:FireClient(player, "ExfilProgress", 0)
			if lost then
				Progression.Finish(player, false, true)
				player:SetAttribute("ReturnLockedUntil", Workspace:GetServerTimeNow() + 5)
				roundEvent:FireClient(player, "Result", { Won = false, Reason = "Eliminated", Stats = Progression.State(player),
					Event = matchEvent and matchEvent.Name or nil, Text = "ELIMINATED — RAID LOST" })
			end
			-- InventoryService also reacts to a death. The player is only taken out of the raid after it has dropped their items.
			task.defer(finishIfEmpty)
		end)
	end
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then task.defer(watchCharacter, player.Character) end
end
Players.PlayerAdded:Connect(setupPlayer)
for _, player in Players:GetPlayers() do setupPlayer(player) end

ShootingRange.Initialize(ArenaService, movePlayer, leaveQueue, pushState)
Customize.Initialize(ArenaService, movePlayer, leaveQueue, function(player, message) roundEvent:FireClient(player, "Notice", message) end, ShootingRange.LobbyPad)

-- Lobby travel, the queue and respawning are set up first, so they work even if a map is slow or fails to load.
task.spawn(function()
	local mapsReady, mapError = pcall(ArenaService.InitializeMaps)
	if mapsReady then Workspace:SetAttribute("ArenaError", nil)
	else Workspace:SetAttribute("ArenaError", tostring(mapError)) end
	Workspace:SetAttribute("ArenaReady", mapsReady)
	if not mapsReady then warn("Cache Out arena setup failed: " .. tostring(mapError)) end
end)

Players.PlayerRemoving:Connect(function(player)
	local abandonedClutch = clutchCarrier == player or (exfilInside[player]
		and Workspace:GetServerTimeNow() >= (Workspace:GetAttribute("RaidEndsAt") or math.huge))
	leaving[player] = true
	Progression.Finish(player, false, false)
	Deployment.Release(player)
	leaveQueue(player)
	-- If the carrier disconnects, the cache goes back into the raid. It must not vanish with them.
	if activePlayers[player] then
		local item = InventoryStore.GetData(player).ExtractionItem
		if item then
			GroundItemService.Create("GoldenExtraction", ArenaService.ObjectivePosition, Catalog.Attributes(item))
		end
	end
	activePlayers[player] = nil
	exfilStarted[player] = nil
	exfilInside[player] = nil
	participants[player] = nil
	if abandonedClutch and roundActive then expireRaid() end
	finishIfEmpty()
end)

local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	local now = Workspace:GetServerTimeNow()
	-- The raid is normally checked ten times a second. Once the clock hits zero it is checked every
	-- frame instead, so whether the carrier is in the zone is always up to date.
	if accumulator < 0.1 and now < (Workspace:GetAttribute("RaidEndsAt") or math.huge) then return end
	local elapsedStep = accumulator
	accumulator = 0
	if updateLobby(now) or not exfilPad then return end
	if Deployment.EndsAt then
		local roster = {}
		for player in activePlayers do table.insert(roster, player) end
		-- A raid that started with fewer than four players keeps going if one leaves during the countdown.
		if not shortHandedRaid and #roster < RoundConfig.MaxPlayers then
			for _, player in roster do
				InventoryStore.ResetForRound(player)
				sendToLobby(player)
				roundEvent:FireClient(player, "Notice", "Deployment canceled: four players are required. Rejoin the queue.")
			end
			return
		end
	end
	if Deployment.Update(now) then
		local roster = {}; for player in activePlayers do table.insert(roster, player) end
		Progression.Begin(roster, matchEvent)
		Bots.Begin(now)
		Workspace:SetAttribute("RaidStartsAt", nil)
		Workspace:SetAttribute("RoundPhase", "Active")
		Workspace:SetAttribute("RaidEndsAt", now + RoundConfig.MaxRaidDuration)
		for player in activePlayers do pushState(player) end
		return
	end
	if Deployment.EndsAt then return end
	if now >= (Workspace:GetAttribute("RaidEndsAt") or math.huge) then
		-- A death can show up here before the character's own "died" signal has fired.
		for player in activePlayers do
			local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if body and body.Health <= 0 then clutchDeath(player, player.Character, now) end
		end
		if now >= (Workspace:GetAttribute("RaidEndsAt") or math.huge) then
			local eligible
			for player in activePlayers do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if (not clutchCarrier or clutchCarrier == player) and exfilInside[player]
					and (exfilStarted[player] or 0) > 0 and InventoryStore.HasExtractionItem(player)
					and root and body and body.Health > 0 and ArenaService.IsAtExfil(root, body) then
					eligible = player; break
				end
			end
			if not eligible then expireRaid(); return end
			setClutch(eligible)
		end
	end
    -- Living bots count as opponents too. A player is only the last one standing once the bots are gone.
    local living = Bots.Living()
    for player in activePlayers do
        local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if body and body.Health > 0 then living += 1 end
    end
    for player in activePlayers do player:SetAttribute("SoloSurvivor", living == 1) end
    local duration = living == 1 and RoundConfig.SoloExfilDuration or RoundConfig.ExfilDuration
	local alert
	local aliveCount, carrierName = Bots.Living(), ""
	for player in activePlayers do
		aliveCount += 1
		if InventoryStore.HasExtractionItem(player) then carrierName = player.DisplayName end
		if InventoryStore.HasExtractionItem(player) then Workspace:SetAttribute("ObjectiveTaken", true) end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local inside = root and humanoid and humanoid.Health > 0 and ArenaService.IsAtExfil(root, humanoid)
		exfilInside[player] = inside == true and InventoryStore.HasExtractionItem(player)
		local progress = ExtractionRules.Advance(exfilStarted[player] or 0, inside, InventoryStore.HasExtractionItem(player), elapsedStep, duration)
		exfilStarted[player] = progress
		if progress > 0 then alert = { UserId = player.UserId, Name = player.DisplayName, Progress = progress / duration, Duration = duration, Inside = inside == true } end
		if progress >= duration then completeRaid(player); return end
	end
	-- A bot carrying the cache extracts by the same rule: stand in the zone for the full time.
	local botCarrier = Bots.Carrier()
	if botCarrier and botCarrier.Root.Parent then
		carrierName = botCarrier.Name
		Workspace:SetAttribute("ObjectiveTaken", true)
		local inside = ArenaService.IsAtExfil(botCarrier.Root, botCarrier.Humanoid)
		local progress = ExtractionRules.Advance(botCarrier.ExfilProgress, inside, true, elapsedStep, RoundConfig.ExfilDuration)
		botCarrier.ExfilProgress = progress
		if progress > 0 then
			alert = { UserId = botCarrier.Id, Name = botCarrier.Name, Progress = progress / RoundConfig.ExfilDuration,
				Duration = RoundConfig.ExfilDuration, Inside = inside == true }
		end
		if progress >= RoundConfig.ExfilDuration then botExtracted(botCarrier); return end
	end
	Workspace:SetAttribute("RaidPlayersAlive", aliveCount)
	Workspace:SetAttribute("MatchCarrierName", carrierName)
	roundEvent:FireAllClients("ExtractionAlert", alert)
end)

task.spawn(function()
	while true do
		task.wait(RoundConfig.RadarPulseInterval)
		for viewer in activePlayers do
			local positions = {}
			for carrier in activePlayers do
				local root = carrier ~= viewer and InventoryStore.HasExtractionItem(carrier) and carrier.Character and carrier.Character:FindFirstChild("HumanoidRootPart")
				if root then table.insert(positions, root.Position) end
			end
			local botCarrier = Bots.Carrier()
			if botCarrier and botCarrier.Root.Parent then table.insert(positions, botCarrier.Root.Position) end
			roundEvent:FireClient(viewer, "RadarPulse", positions)
		end
	end
end)

-- This is started last, so loading the maps (above) is always the first job in the background.
Bots.Start()
