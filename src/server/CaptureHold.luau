-- Timing for "hold the key to capture". The server keeps the clock and gives the reward.
-- If a player's device says "done" too early, the hold simply carries on until the full time has passed.
local CaptureHold = {}
CaptureHold.__index = CaptureHold

-- Creates a timer. `validate` checks the player may still capture, `complete` gives the reward,
-- and `changed` is told whenever a hold starts or stops.
function CaptureHold.new(duration, validate, complete, changed)
	return setmetatable({ Duration = duration, Validate = validate, Complete = complete,
		Changed = changed, Active = {} }, CaptureHold)
end

-- How long this player has to hold. It can be shorter for the last player left alive.
function CaptureHold:GetDuration(player)
	return type(self.Duration) == "function" and self.Duration(player) or self.Duration
end

-- Starts a hold, or keeps the one already running on the same item.
function CaptureHold:Begin(player, item, now)
	if not self.Validate(player, item) then return false end
	local current = self.Active[player]
	if current and current.Item == item then return true end
	self.Active[player] = { Item = item, StartedAt = now }
	return true
end

-- Stops a player's hold.
function CaptureHold:Cancel(player)
	self.Active[player] = nil
end

-- Runs many times a second. Cancels holds that are no longer valid and finishes ones that have run long enough.
function CaptureHold:Tick(now)
	for player, hold in self.Active do
		if not self.Validate(player, hold.Item) then
			self.Active[player] = nil
			self.Changed(player)
		elseif now - hold.StartedAt >= self:GetDuration(player) then
			-- Take the hold off the list before giving the reward. That way a second player cannot
			-- take the same item in the same moment, and a repeated request cannot give it twice.
			self.Active[player] = nil
			self.Complete(player, hold.Item)
			self.Changed(player)
		end
	end
end

return CaptureHold
