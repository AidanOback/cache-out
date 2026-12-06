-- Maths for the heartbeat sensor's sweep line, which moves up the round sensor screen.
local ScanSweep = {}
-- True if the sweep line passed a dot at `height` since the last frame.
function ScanSweep.Crossed(previous, progress, height)
	return progress > previous and height >= 0 and height <= 1 and height >= previous and height <= progress
end
-- How wide the round screen is at the height the sweep line has reached.
function ScanSweep.CircleWidth(progress)
	local y = math.clamp(progress, 0, 1) * 2 - 1
	return math.sqrt(math.max(0, 1 - y * y))
end
return ScanSweep
