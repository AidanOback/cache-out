-- The rule for the extraction progress bar.
local Config = require(script.Parent.RoundConfig)
local Rules = {}
-- Returns the new progress. It fills while the carrier stands in the zone, drains five times
-- faster when they step out, and resets to zero if they no longer hold the cache.
function Rules.Advance(progress, inside, hasItem, deltaTime, duration)
	if not hasItem then return 0 end
	return math.clamp(progress + deltaTime * (inside and 1 or -5), 0, duration or Config.ExfilDuration)
end
return Rules
