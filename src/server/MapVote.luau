-- Counts the votes that run before a raid: which map to play, and whether sniper rifles are allowed.
local Vote = {}
Vote.__index = Vote
-- Creates a vote that lasts `duration` seconds.
function Vote.new(duration)
	return setmetatable({Duration = duration, Revision = 0}, Vote)
end
-- Ends the vote and forgets everything about it.
function Vote:Clear()
	self.Roster, self.Options, self.Votes, self.EndsAt = nil, nil, nil, nil
	self.Snipers = nil
end
-- True if the vote is for exactly this group of players.
function Vote:Matches(roster)
	if not self.Roster or #roster ~= #self.Roster then return false end
	for index, player in roster do if player ~= self.Roster[index] then return false end end
	return true
end
-- Starts a new vote for a group of players and a list of maps.
function Vote:Start(roster, options, now)
	self.Revision += 1
	self.Roster, self.Options, self.Votes = table.clone(roster), table.clone(options), {}
	self.NextCast = {}
	-- Snipers[player] is true (allow) or false (ban) for each player who has voted on it.
	self.Snipers = {}
	self.EndsAt = now + self.Duration
end
-- A player votes. Only players in this raid can vote, only for a listed map, and only before time runs out.
function Vote:Cast(player, choice, revision, now)
	if not self.Roster or revision ~= self.Revision or now >= self.EndsAt or not table.find(self.Roster, player)
		or type(choice) ~= "string" or not table.find(self.Options, choice) then return false end
	if self.Votes[player] == choice or now < (self.NextCast[player] or 0) then return false end
	self.NextCast[player] = now + 0.1
	self.Votes[player] = choice
	local complete = true
	for _, voter in self.Roster do if not self.Votes[voter] then complete = false; break end end
	if complete then self.EndsAt = math.min(self.EndsAt, now + 1) end
	return true
end
-- A player votes to allow or ban sniper rifles. The same limits apply as for the map vote.
function Vote:CastSnipers(player, allowed, revision, now)
	if not self.Roster or revision ~= self.Revision or now >= self.EndsAt or not table.find(self.Roster, player)
		or type(allowed) ~= "boolean" then return false end
	if self.Snipers[player] == allowed or now < (self.NextCast[player] or 0) then return false end
	self.NextCast[player] = now + 0.1
	self.Snipers[player] = allowed
	return true
end
-- How many players voted to allow sniper rifles, and how many to ban them.
function Vote:SniperCounts()
	local allow, ban = 0, 0
	for _, allowed in self.Snipers or {} do
		if allowed then allow += 1 else ban += 1 end
	end
	return allow, ban
end
-- The result of the sniper vote. They are banned only if more players voted to ban than to
-- allow. A tie, or nobody voting, leaves them allowed.
function Vote:SnipersAllowed()
	local allow, ban = self:SniperCounts()
	return ban <= allow
end
-- What one player's screen needs to show: the maps, the counts so far and their own pick.
function Vote:Snapshot(player)
	if not self.Roster or not table.find(self.Roster, player) then return false end
	local counts, total = {}, 0
	for _, id in self.Options do counts[id] = 0 end
	for _, id in self.Votes do counts[id] += 1; total += 1 end
	local allow, ban = self:SniperCounts()
	return {Revision = self.Revision, Options = self.Options, Counts = counts, Total = total,
		Players = #self.Roster, Selected = self.Votes[player], EndsAt = self.EndsAt,
		Snipers = {Allow = allow, Ban = ban, Selected = self.Snipers[player]}}
end
-- The winning map. Ties are broken at random.
function Vote:Result(nextInteger)
	local counts, maximum, winners = {}, 0, {}
	for _, choice in self.Votes do counts[choice] = (counts[choice] or 0) + 1 end
	for _, id in self.Options do
		local count = counts[id] or 0
		if count > maximum then maximum, winners = count, {id}
		elseif count == maximum and count > 0 then table.insert(winners, id) end
	end
	-- Players who did not vote add nothing. If nobody voted at all, the map is picked at random as usual.
	return #winners == 0 and "Random" or winners[nextInteger(1, #winners)]
end
return Vote
