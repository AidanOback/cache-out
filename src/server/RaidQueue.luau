-- The line of players waiting for a raid.
local Queue = {}
Queue.__index = Queue

-- `fillAfter` is optional: how many seconds a player waits in a queue that is not full before the
-- raid starts anyway with whoever is there. The caller fills the empty places (with bots).
function Queue.new(size, countdown, fillAfter)
	return setmetatable({ Players = {}, JoinedAt = {}, Size = size, Duration = countdown, FillAfter = fillAfter }, Queue)
end

-- When this player's own wait is over. Returns nothing if they are not queued or waiting is switched off.
function Queue:FillAtFor(player)
	local joined = self.JoinedAt[player]
	return self.FillAfter and joined and joined + self.FillAfter or nil
end

-- When a queue that is not full will start: as soon as one of the players for the next raid has
-- waited their full time. Returns nothing if the queue is empty, full, or waiting is switched off.
function Queue:FillAt()
	if not self.FillAfter or #self.Players == 0 or #self.Players >= self.Size then return nil end
	local earliest
	for index = 1, math.min(self.Size, #self.Players) do
		local at = self:FillAtFor(self.Players[index])
		if at and (not earliest or at < earliest) then earliest = at end
	end
	return earliest
end

-- `now` is optional: the time the player joined. Without it, the next Update notes the time.
function Queue:Join(player, now)
	if table.find(self.Players, player) then return false end
	table.insert(self.Players, player)
	self.JoinedAt[player] = now
	return true
end

-- Takes a player out of the queue.
function Queue:Leave(player)
	local index = table.find(self.Players, player)
	if not index then return false end
	table.remove(self.Players, index)
	-- Leaving gives up the wait. Joining again starts a new timer.
	self.JoinedAt[player] = nil
	if index <= self.Size then self.EndsAt = nil; self.Roster = nil end
	return true
end

-- Runs many times a second. Drops players who can no longer play and returns the group
-- for the next raid once it is time to start.
function Queue:Update(now, available, valid)
	for index = #self.Players, 1, -1 do
		if not valid(self.Players[index]) then self:Leave(self.Players[index]) end
	end
	for _, player in self.Players do
		if not self.JoinedAt[player] then self.JoinedAt[player] = now end
	end
	local fillAt = self:FillAt()
	local ready = #self.Players >= self.Size or (fillAt ~= nil and now >= fillAt)
	if not available or not ready then self.EndsAt = nil; self.Roster = nil; return nil end
	local count = math.min(self.Size, #self.Players)
	-- Someone joined while a smaller group was getting ready. Build the group again so they are included.
	if self.Roster and #self.Roster ~= count then self.EndsAt, self.Roster = nil, nil end
	if not self.EndsAt then
		self.EndsAt = now + self.Duration
		self.Roster = {}
		for index = 1, count do self.Roster[index] = self.Players[index] end
	end
	return now >= self.EndsAt and table.clone(self.Roster) or nil
end

-- The raid has started: take its players out of the queue.
function Queue:Commit(roster)
	for _, player in roster do self:Leave(player) end
	self.EndsAt, self.Roster = nil, nil
end

return Queue
