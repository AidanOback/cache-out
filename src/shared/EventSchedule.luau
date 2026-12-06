-- Works out which weekly event is running, when it ends, and what comes next.
-- All times are counted in seconds since 1 January 1970 (UTC), the usual way computers store time.
local Config = require(script.Parent.EventConfig)
local Schedule = {}
local DAY, WEEK = 86400, 604800

-- True if events are switched on and at least one event exists.
local function available() return Config.Enabled == true and #Config.Rotation > 0 end

-- Finds the week that `now` falls in: its number, when its event starts and when it ends.
function Schedule.Window(now)
	-- 1 January 1970 was a Thursday (day 4), which is why 4 is taken away here.
	local anchor = ((Config.StartWeekday - 4) % 7) * DAY + Config.StartHourUTC * 3600
	local cycle = math.floor((now - anchor) / WEEK)
	local startsAt = anchor + cycle * WEEK
	return cycle, startsAt, startsAt + Config.DurationDays * DAY
end

-- Which event belongs to a given week number. Events repeat in order.
function Schedule.ForCycle(cycle) return Config.Rotation[cycle % #Config.Rotation + 1] end

-- Finds an event by its Id.
function Schedule.Find(id)
	for _, event in Config.Rotation do
		if event.Id == id then return event end
	end
	return nil
end

-- The event running right now and when it ends. Returns nothing between events.
function Schedule.Current(now)
	if not available() then return nil end
	local cycle, startsAt, endsAt = Schedule.Window(now)
	if now >= startsAt and now < endsAt then return Schedule.ForCycle(cycle), endsAt end
	return nil
end

-- The next few events that have not started yet, soonest first.
function Schedule.Upcoming(now, count)
	local result = {}
	if not available() then return result end
	local cycle, startsAt = Schedule.Window(now)
	for offset = 1, count or 1 do
		table.insert(result, { Event = Schedule.ForCycle(cycle + offset), StartsAt = startsAt + offset * WEEK })
	end
	return result
end

-- The bonus lines shown to players. They are built from the numbers, so the text can never be out of date.
function Schedule.Perks(event)
	local perks = {}
	if (event.BonusRebirths or 0) > 0 then
		table.insert(perks, string.format("Golden Caches roll with +%d Rebirth Coins of luck", event.BonusRebirths))
	end
	if (event.CoinMultiplier or 1) > 1 then table.insert(perks, event.CoinMultiplier .. "x coins from every raid") end
	if (event.XPMultiplier or 1) > 1 then table.insert(perks, event.XPMultiplier .. "x XP from every raid") end
	return perks
end

-- Turns a number of seconds into short text such as "2d 4h" or "15m".
function Schedule.Duration(seconds)
	seconds = math.max(0, math.floor(seconds))
	local days, hours, minutes = math.floor(seconds / DAY), math.floor(seconds % DAY / 3600), math.floor(seconds % 3600 / 60)
	if days > 0 then return string.format("%dd %dh", days, hours) end
	if hours > 0 then return string.format("%dh %dm", hours, minutes) end
	return string.format("%dm", math.max(1, minutes))
end

return Schedule
