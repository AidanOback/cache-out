-- The server's answer to "which weekly event is running?". A raid reads it once as it is set up.
-- Players' screens only show what the server posts on Workspace.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.EventConfig)
local Schedule = require(Shared.EventSchedule)
local Events = { Now = os.time, PublishSeconds = 15, TestSeconds = 3600 }

-- Returns the running event and when it ends. In Studio, setting Workspace.TestEventId forces one for testing.
function Events.Current()
	local now = Events.Now()
	if RunService:IsStudio() then
		local forced = Schedule.Find(Workspace:GetAttribute("TestEventId"))
		if forced then return forced, now + Events.TestSeconds end
	end
	return Schedule.Current(now)
end

-- Posts the current event on Workspace so every player's screen can show it.
function Events.Publish()
	local event, endsAt = Events.Current()
	Workspace:SetAttribute("ActiveEventId", event and event.Id or nil)
	Workspace:SetAttribute("ActiveEventEndsAt", event and endsAt or nil)
end

-- Studio only: steps through Off, then each event in turn, then Off again.
function Events.CycleTest()
	if not RunService:IsStudio() then return nil end
	local current, nextEvent = Workspace:GetAttribute("TestEventId"), Config.Rotation[1]
	for index, event in Config.Rotation do
		if event.Id == current then nextEvent = Config.Rotation[index + 1] end
	end
	Workspace:SetAttribute("TestEventId", nextEvent and nextEvent.Id or nil)
	Events.Publish()
	return nextEvent
end

-- Studio only: stops forcing a test event.
function Events.ClearTest()
	Workspace:SetAttribute("TestEventId", nil)
	Events.Publish()
end

-- Starts the service and re-checks the event regularly.
function Events.Start()
	if Events.Started then return end
	Events.Started = true
	Events.Publish()
	task.spawn(function()
		while true do
			task.wait(Events.PublishSeconds)
			Events.Publish()
		end
	end)
end

return Events
