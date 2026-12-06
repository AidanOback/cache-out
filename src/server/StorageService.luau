-- Saves and loads each player's permanent data: extracted items, coins, XP and stats.
-- If a save fails it is tried again later, and nothing is ever handed out twice.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.RoundConfig)
local Catalog = require(ReplicatedStorage.Shared.ExtractionCatalog)

local Rules = require(ReplicatedStorage.Shared.ProgressionRules)
local StorageService = {}
local sessions = {}
local localAccounts = {}
local dataStore
local validOdds = { [2] = true, [3] = true, [7] = true, [43] = true, [1806] = true }
for _, item in Catalog.Items do validOdds[item.RarityOdds] = true end
validOdds[0], validOdds[100] = true, true

-- Checks saved item data and returns the list of items.
local function decode(value)
	if value == nil then return {} end
	-- If the saved data is not understood, stop. It must never be overwritten with an empty inventory.
	assert(typeof(value) == "table" and (value.Version == 1 or value.Version == 2 or value.Version == 3) and typeof(value.Items) == "table", "Unrecognized storage data")
	local items, seen = {}, {}
	for _, item in value.Items do
		assert(typeof(item) == "table" and typeof(item.Uid) == "string" and validOdds[item.RarityOdds], "Invalid stored item")
		if not seen[item.Uid] then
			seen[item.Uid] = true
			local definition = item.Kind == "RebirthCoin" and Catalog.Coin or item.Kind == "Void" and Catalog.Void
				or item.ItemIndex and Catalog.Items[item.ItemIndex]
			assert(not definition or definition.RarityOdds == item.RarityOdds, "Stored item odds mismatch")
			table.insert(items, { Uid = item.Uid, DisplayName = definition and definition.DisplayName or "Golden Cache",
				Kind = definition and definition.Kind, ItemIndex = definition and definition.ItemIndex,
				RarityOdds = item.RarityOdds, ExtractedAt = item.ExtractedAt or 0 })
		end
	end
	return items
end

-- Turns raw saved data into an account: items plus progression.
local function account(value)
    return { Version = 3, Items = decode(value), Progression = Rules.Decode(value and value.Progression) }
end

-- Adds rewards and results that have not been saved yet onto the saved account, skipping any already there.
local function merge(saved, awards, operations)
    local seen = {}
    for _, item in saved.Items do seen[item.Uid] = true end
    for uid, item in awards do
        if not seen[uid] and not saved.Progression.Removed[uid] then table.insert(saved.Items, table.clone(item)); seen[uid] = true end
    end
    for id, operation in operations do Rules.Apply(saved.Progression, id, operation) end
    local rebirths = 0
    for _, item in saved.Items do if item.Kind == "RebirthCoin" then rebirths += 1 end end
    saved.Rebirths = rebirths
    return saved
end

-- Notes how saving is going ("Saved", "Retrying" and so on) so the player's screen can show it.
local function status(player, session, value)
	session.Status = value
	if player.Parent then
		player:SetAttribute("StorageStatus", value)
		player:SetAttribute("StorageRevision", (player:GetAttribute("StorageRevision") or 0) + 1)
	end
end

-- Creates a player's session and starts loading their saved data.
function StorageService.SetupPlayer(player)
	if sessions[player] then return end
	local session = { Items = {}, Progression = Rules.New(), Operations = {}, Pending = {}, Loaded = false, Busy = false, Status = "Loading" }
	sessions[player] = session
	status(player, session, "Loading")
	-- Studio's test players have made-up negative user ids. These are never written to real saved data.
	if RunService:IsStudio() and (game.GameId == 0 or player.UserId <= 0) then
		session.SessionOnly = true
		localAccounts[player.UserId] = {Version = 3, Items = session.Items, Progression = session.Progression}
		session.Loaded = true
		status(player, session, "SessionOnly")
		return
	end
	task.spawn(function() StorageService.Save(player) end)
end

-- A copy of everything a player has extracted.
function StorageService.GetItems(player)
	StorageService.SetupPlayer(player)
	local result = {}
	for _, item in sessions[player].Items do table.insert(result, table.clone(item)) end
	for _, item in sessions[player].TestItems or {} do table.insert(result, table.clone(item)) end
	table.sort(result, function(a, b)
		if a.RarityOdds ~= b.RarityOdds then return a.RarityOdds > b.RarityOdds end
		if a.ExtractedAt ~= b.ExtractedAt then return a.ExtractedAt > b.ExtractedAt end
		return a.Uid < b.Uid
	end)
	return result
end

-- Gives a player an extracted item and saves it.
function StorageService.Award(player, item)
	StorageService.SetupPlayer(player)
	local session = sessions[player]
	local record = { Uid = HttpService:GenerateGUID(false), DisplayName = item.DisplayName or "Golden Cache",
		Kind = item.Kind, ItemIndex = item.ItemIndex, RarityOdds = item.RarityOdds, ExtractedAt = os.time() }
	if session.TestRebirths ~= nil then
		table.insert(session.TestItems, record)
		if item.Kind == "RebirthCoin" then session.TestRebirths += 1 end
	else table.insert(session.Items, record) end
	player:SetAttribute("Rebirths", StorageService.GetRebirths(player))
	player:SetAttribute("StorageRevision", (player:GetAttribute("StorageRevision") or 0) + 1)
	if not session.SessionOnly and session.TestRebirths == nil then
		session.Pending[record.Uid] = record
		status(player, session, "Saving")
		task.defer(StorageService.Save, player)
	end
end

-- How many Rebirth Coins a player owns.
function StorageService.GetRebirths(player)
	StorageService.SetupPlayer(player)
	if sessions[player].TestRebirths ~= nil then return sessions[player].TestRebirths end
	local count = 0
	for _, item in sessions[player].Items do if item.Kind == "RebirthCoin" then count += 1 end end
	return count
end

-- Studio only: sets a pretend Rebirth Coin count for testing.
function StorageService.SetTestRebirths(player, count)
	if not RunService:IsStudio() or (count ~= nil and (typeof(count) ~= "number"
		or count ~= count or count % 1 ~= 0 or count < 0 or count > 1000000)) then return false end
	StorageService.SetupPlayer(player)
	local session = sessions[player]
	session.TestRebirths = count
	session.TestItems = {}
	player:SetAttribute("RebirthTesting", count ~= nil)
	player:SetAttribute("Rebirths", StorageService.GetRebirths(player))
	player:SetAttribute("StorageRevision", (player:GetAttribute("StorageRevision") or 0) + 1)
	return true
end

-- True once a player's saved data has finished loading.
function StorageService.IsLoaded(player)
	StorageService.SetupPlayer(player)
	return sessions[player].Loaded
end

-- Tidies up after a successful save.
local function commit(player, session, result, snapshot, operations)
    for uid in snapshot do session.Pending[uid] = nil end
    for id in operations do session.Operations[id] = nil end
    session.Progression = result.Progression
    session.Items = result.Items
    if session.SessionOnly then localAccounts[player.UserId] = result end
    merge({Items = session.Items, Progression = Rules.Copy(session.Progression)}, session.Pending, {})
    session.Loaded = true
    if player.Parent then player:SetAttribute("Rebirths", StorageService.GetRebirths(player)) end
    status(player, session, session.SessionOnly and "SessionOnly" or (next(session.Pending) or next(session.Operations)) and "Saving" or "Saved")
end

-- A player's saved progress: XP, coins, stats and unlocks.
function StorageService.GetProgression(player)
    StorageService.SetupPlayer(player)
    local session = sessions[player]
    local profile = Rules.Copy(session.Progression)
    for id, operation in session.Operations do Rules.Apply(profile, id, operation) end
    return profile
end

-- Records a raid result or a kill, to be saved.
function StorageService.Record(player, id, operation)
    StorageService.SetupPlayer(player)
    local session = sessions[player]
    if session.SessionOnly then Rules.Apply(session.Progression, id, operation)
    else session.Operations[id] = operation end
    status(player, session, session.SessionOnly and "SessionOnly" or "Saving")
    if not session.SessionOnly then task.defer(StorageService.Save, player) end
end

-- True for Studio test players, whose data is kept in memory and never saved.
function StorageService.IsSessionOnly(player)
    StorageService.SetupPlayer(player)
    return sessions[player].SessionOnly == true
end

-- Every change to coins or items goes through here, on the player's own saved account.
-- A player's device is never trusted about what they own. `transform` makes the change
-- and must do so straight away, without waiting on anything.
function StorageService.UpdateAccount(userId, transform)
    local player, session
    for candidate, current in sessions do if candidate.UserId == userId then player, session = candidate, current; break end end
    if session and session.Busy then return false, "Your data is saving. Please try again." end
    if session then session.Busy = true end
    local awards = session and table.clone(session.Pending) or {}
    local operations = session and table.clone(session.Operations) or {}
    local ok, result = pcall(function()
        -- The change applied to the saved account.
        local function update(previous)
            local saved = merge(account(previous), awards, operations)
            transform(saved)
            return merge(saved, {}, {})
        end
        if localAccounts[userId] then
            local result = update(localAccounts[userId]); localAccounts[userId] = result; return result
        end
        assert(userId > 0, "Temporary account is no longer available")
        dataStore = dataStore or DataStoreService:GetDataStore(Config.StorageDataStore)
        return dataStore:UpdateAsync("Player_" .. userId, update)
    end)
    if session then
        if ok then commit(player, session, result, awards, operations)
        else status(player, session, "Retrying") end
        session.Busy = false
        if session.Leaving and not next(session.Pending) and not next(session.Operations) then sessions[player] = nil end
    end
    return ok, result
end

-- Saves a player's data now.
function StorageService.Save(player)
    local session = sessions[player]
    if not session or session.Busy or session.SessionOnly then return end
    if session.Loaded and not next(session.Pending) and not next(session.Operations) then return end
    if next(session.Pending) or next(session.Operations) then
        local success, result = StorageService.UpdateAccount(player.UserId, function() end)
        if not success then warn("Cache Out storage will retry for " .. player.UserId .. ": " .. tostring(result)) end
        if success and (next(session.Pending) or next(session.Operations)) then task.defer(StorageService.Save, player) end
    else
        session.Busy = true
        local success, result = pcall(function()
            dataStore = dataStore or DataStoreService:GetDataStore(Config.StorageDataStore)
            return account(dataStore:GetAsync("Player_" .. player.UserId))
        end)
        if success then commit(player, session, result, {}, {}) else status(player, session, "Retrying") end
        session.Busy = false
    end
    if (session.Leaving or not player.Parent) and not next(session.Pending) and not next(session.Operations) then sessions[player] = nil end
end

Players.PlayerRemoving:Connect(function(player)
	if StorageService.BeforeLeave then StorageService.BeforeLeave(player) end
	local session = sessions[player]
	if not session then return end
	session.Leaving = true
	StorageService.Save(player)
	if not session.Busy and not next(session.Pending) and not next(session.Operations) then sessions[player] = nil end
end)

task.spawn(function()
	while true do
		task.wait(Config.StorageRetrySeconds)
		for player in sessions do task.spawn(StorageService.Save, player) end
	end
end)

game:BindToClose(function()
	local deadline = os.clock() + 25
	repeat
		local pending = false
		for player, session in sessions do
			if session.Busy or next(session.Pending) or next(session.Operations) then pending = true; task.spawn(StorageService.Save, player) end
		end
		if not pending then return end
		task.wait(1)
	until os.clock() >= deadline
end)

return StorageService
