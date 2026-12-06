local Config, Schedule, Events = modules.EventConfig, modules.EventSchedule, modules.EventService
local Rules, Storage, Progression = modules.ProgressionRules, modules.StorageService, modules.ProgressionService
-- Reference UTC times around the weekend of Friday 2026-12-04.
local THURSDAY_NOON, FRIDAY, SATURDAY_NOON, SUNDAY_LAST_MINUTE, MONDAY = 1796299200, 1796342400, 1796472000, 1796601540, 1796601600
local NEXT_FRIDAY, THIRD_FRIDAY, FOURTH_FRIDAY = 1796947200, 1797552000, 1798156800

local event, endsAt = Schedule.Current(FRIDAY)
check(Schedule.Current(THURSDAY_NOON) == nil and event and event.Id == "LuckyCache" and endsAt == MONDAY,
	"A weekly event starts at Friday 00:00 UTC and reports when it ends")
check(Schedule.Current(SATURDAY_NOON).Id == "LuckyCache" and Schedule.Current(SUNDAY_LAST_MINUTE).Id == "LuckyCache"
	and Schedule.Current(MONDAY) == nil, "The event runs through Sunday and stops exactly at Monday 00:00 UTC")
check(Schedule.Current(NEXT_FRIDAY).Id == "Payday" and Schedule.Current(THIRD_FRIDAY).Id == "FastTrack"
	and Schedule.Current(FOURTH_FRIDAY).Id == "LuckyCache", "Events rotate in order, one per week, then repeat")
local upcoming = Schedule.Upcoming(THURSDAY_NOON, 3)
check(#upcoming == 3 and upcoming[1].Event.Id == "LuckyCache" and upcoming[1].StartsAt == FRIDAY
	and upcoming[2].Event.Id == "Payday" and upcoming[2].StartsAt == NEXT_FRIDAY, "Upcoming events list the next start times before a weekend")
upcoming = Schedule.Upcoming(SATURDAY_NOON, 2)
check(upcoming[1].Event.Id == "Payday" and upcoming[1].StartsAt == NEXT_FRIDAY, "During an event, upcoming starts with next week's event")
check(Schedule.Current(0) == nil and Schedule.Current(-5 * 86400) ~= nil, "Calendar math stays valid at and before the Unix epoch")
Config.Enabled = false
check(Schedule.Current(SATURDAY_NOON) == nil and #Schedule.Upcoming(SATURDAY_NOON, 3) == 0, "Turning events off in config removes current and upcoming events")
Config.Enabled = true
local perks = Schedule.Perks(Schedule.Find("Payday"))
check(#perks == 2 and perks[1]:find("+10 Rebirth Coins", 1, true) and perks[2] == "2x coins from every raid"
	and #Schedule.Perks({ Id = "Empty", Name = "Empty" }) == 0 and Schedule.Find("Missing") == nil and Schedule.Find(nil) == nil,
	"Event descriptions are generated from the configured bonuses")
check(Schedule.Duration(2 * 86400 + 4 * 3600 + 59) == "2d 4h" and Schedule.Duration(3 * 3600 + 12 * 60) == "3h 12m"
	and Schedule.Duration(125) == "2m" and Schedule.Duration(5) == "1m" and Schedule.Duration(-40) == "1m", "Countdown text is compact and never negative")

-- Server service: schedule by default, Studio-only override, published state.
local savedNow, savedStudio = Events.Now, services.RunService.IsStudio
Events.Now = function() return SATURDAY_NOON end
services.RunService.IsStudio = function() return false end
services.Workspace.TestEventId = "FastTrack"
check(Events.Current().Id == "LuckyCache" and Events.CycleTest() == nil and services.Workspace.TestEventId == "FastTrack",
	"A live server ignores the Studio test override and cannot cycle it")
Events.Publish()
check(services.Workspace.ActiveEventId == "LuckyCache" and services.Workspace.ActiveEventEndsAt == MONDAY, "The server publishes the live event and its end time")
services.RunService.IsStudio = function() return true end
check(Events.Current().Id == "FastTrack", "Studio can force a specific event regardless of the calendar")
services.Workspace.TestEventId = nil
Events.Now = function() return THURSDAY_NOON end
local order = {}
for _ = 1, 4 do local forced = Events.CycleTest(); table.insert(order, forced and forced.Id or "Off") end
check(table.concat(order, ",") == "LuckyCache,Payday,FastTrack,Off" and services.Workspace.ActiveEventId == nil,
	"The Studio control steps through every event and back to the real schedule")
Events.CycleTest(); Events.ClearTest()
check(services.Workspace.TestEventId == nil and services.Workspace.ActiveEventId == nil and Events.Current() == nil, "Reset clears a forced event")
Events.Now, services.RunService.IsStudio = savedNow, savedStudio

-- Reward multipliers are part of the saved raid result.
local profile = Rules.New()
Rules.Apply(profile, "raid:a", { Kind = "Raid", Won = true, Died = false, CoinMultiplier = 2 })
Rules.Apply(profile, "raid:a", { Kind = "Raid", Won = true, Died = false, CoinMultiplier = 2 })
check(profile.Coins == 120 and profile.XP == "6" and profile.Games == 1, "A double-coin raid pays double exactly once and leaves XP alone")
Rules.Apply(profile, "raid:b", { Kind = "Raid", Won = false, Died = true, XPMultiplier = 2 })
check(profile.Coins == 130 and profile.XP == "8", "A double-XP raid doubles XP and leaves coins alone")
local guarded = Rules.New()
for index, bad in { 0, -3, 1.5, 0 / 0, "2", true, math.huge } do
	Rules.Apply(guarded, "bad:" .. index, { Kind = "Raid", Won = false, Died = false, CoinMultiplier = bad, XPMultiplier = bad })
end
check(guarded.Coins == 70 and guarded.XP == "7", "Malformed and infinite multipliers fall back to normal rewards")
Rules.Apply(guarded, "huge", { Kind = "Raid", Won = false, Died = false, CoinMultiplier = 1e9, XPMultiplier = 1e9 })
check(guarded.Coins == 70 + 10 * modules.ProgressionConfig.MaxEventMultiplier and guarded.XP == tostring(7 + modules.ProgressionConfig.MaxEventMultiplier),
	"Multipliers are capped by configuration")

savedStudio = services.RunService.IsStudio
services.RunService.IsStudio = function() return true end
local raider, bystander = player(-7401), player(-7402)
for _, who in { raider, bystander } do Storage.SetupPlayer(who) end
Progression.Begin({ raider }, Schedule.Find("Payday"))
Progression.Begin({ bystander })
Progression.Finish(raider, false, false); Progression.Finish(bystander, false, false)
check(Progression.State(raider).Coins == 20 and Progression.State(bystander).Coins == 10, "Only raids that began during an event receive its reward bonus")
Progression.Begin({ raider })
Progression.Finish(raider, true, false)
check(Progression.State(raider).Coins == 80 and Progression.State(raider).XP == "7", "The bonus does not carry over into the player's next raid")
services.RunService.IsStudio = savedStudio

-- Events page: real builder against published state.
local savedServerTime = services.Workspace.GetServerTimeNow
services.Workspace.GetServerTimeNow = function() return SATURDAY_NOON end
services.Workspace.ActiveEventId, services.Workspace.ActiveEventEndsAt = "LuckyCache", MONDAY
local page = setmetatable({ Rows = {}, Scroll = object("ScrollingFrame"), TravelTo = function(self) self.Travelled = true end },
	{ __index = modules.LobbyController })
local function texts()
	local found, buttons = {}, {}
	for _, child in page.Scroll:GetDescendants() do
		if child:IsA("TextLabel") then found[child.Text] = true end
		if child:IsA("TextButton") then buttons[child.Text] = child end
	end
	return found, buttons
end
savedStudio = services.RunService.IsStudio
services.RunService.IsStudio = function() return false end
page:RenderEvents()
local found, buttons = texts()
check(found["LIVE NOW"] and found["Lucky Cache Weekend"] and found["Ends in 1d 12h"] and found["Payday Weekend"]
	and found["+  Golden Caches roll with +25 Rebirth Coins of luck"] and found["+  2x coins from every raid"],
	"The Events page shows the live event, its bonuses, time left and what is coming next")
buttons["Play a raid"].Activated:Fire()
check(page.Travelled == true and buttons["Studio test: force next event"] == nil, "The live event card queues for a raid, and live servers get no test control")
for _, row in page.Rows do row:Destroy() end
table.clear(page.Rows)
services.Workspace.GetServerTimeNow = function() return THURSDAY_NOON end
services.Workspace.ActiveEventId, services.Workspace.ActiveEventEndsAt = nil, nil
services.RunService.IsStudio = function() return true end
page:RenderEvents()
found, buttons = texts()
check(buttons["Studio test: force next event"] ~= nil, "Studio sessions get a control to force the next event")
services.RunService.IsStudio = savedStudio
check(found["No event right now"] and found["Lucky Cache Weekend starts in 12h 0m."] and not found["LIVE NOW"],
	"Between events the page counts down to the next one")
services.Workspace.GetServerTimeNow = savedServerTime
