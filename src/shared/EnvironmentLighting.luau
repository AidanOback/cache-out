-- Controls the sky, the time of day, and how bright the lamps around the maps are.
-- Lamps get brighter at night and dimmer in daylight so every map stays easy to see.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Config = require(script.Parent.LightingPresets)
local Environment = {}
local fixtures = {}
local revision = 0

-- True for the lamps this file manages (room lights and range lights), not gun flashes or item glows.
function Environment.IsPractical(light)
	return light:IsA("Light") and (light.Name == "RoomLight" or light.Name == "CacheOutPractical" or light.Name == "CacheOutRangeLight" or light.Name == "CacheOutBackroomsLight")
end

-- Keeps a lamp within a sensible brightness and range, and remembers how bright it was made.
function Environment.ConfigureLight(light)
	light.Brightness = math.clamp(light.Brightness, 0, Config.Fixtures.MaxBrightness)
	light.Range = math.clamp(light.Range, 0, Config.Fixtures.MaxRange)
	if Environment.IsPractical(light) and light:GetAttribute("AuthoredBrightness") == nil then
		light:SetAttribute("AuthoredBrightness", light.Brightness)
		if light:GetAttribute("AuthoredEnabled") == nil then light:SetAttribute("AuthoredEnabled", light.Enabled) end
	end
end

-- How much daylight there is, from 0 (none) to 1 (full), based on how high the sun is.
function Environment.Daylight(sunHeight, strength)
	return math.clamp(sunHeight / 0.65, 0, 1) * math.clamp(strength, 0, 1)
end

-- How much to brighten or dim a lamp for the current daylight. Indoor lamps stay brighter by day.
function Environment.FixtureScale(daylight, sheltered)
	local day = sheltered and Config.Adaptive.DayIndoor or Config.Adaptive.DayOutdoor
	return Config.Adaptive.Night + (day - Config.Adaptive.Night) * daylight
end

-- Adjusts the brightness of every managed lamp. This runs on each player's own device,
-- so it always matches the sky that player picked.
function Environment.UpdateFixtures(dt, now)
	local preset = Config.Presets[Lighting:GetAttribute("SkyPreset")] or Config.Presets[Config.Default]
	local sun = Lighting:GetSunDirection()
	local daylight = Environment.Daylight(sun.Y, preset.SunStrength)
	local alpha = 1 - math.exp(-Config.Adaptive.BlendSpeed * dt)
	local camera = Workspace.CurrentCamera
	local nearby = {}
	for light, state in fixtures do
		if not light:IsDescendantOf(Workspace) then fixtures[light] = nil; continue end
		local parent = light.Parent
		local position = parent:IsA("Attachment") and parent.WorldPosition or parent:IsA("BasePart") and parent.Position
		if not position then continue end
		local distance = camera and (position - camera.CFrame.Position).Magnitude or 0
		if distance > Config.Adaptive.FixtureDistance then light.Enabled = false; continue end
		table.insert(nearby, {Light = light, State = state, Position = position, Distance = distance})
	end
	table.sort(nearby, function(a, b) return a.Distance < b.Distance end)
	for index, entry in nearby do
		local light, state, position = entry.Light, entry.State, entry.Position
		if index > Config.Adaptive.MaxActiveFixtures then light.Enabled = false; continue end
		local fixedIndoor = light:GetAttribute("FixedIndoorLight") == true
		if not fixedIndoor and (now >= state.NextCoverAt or state.Revision ~= revision) then
			local params = RaycastParams.new()
			params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { light.Parent }
			params.RespectCanCollide = true
			local origin = position + Vector3.yAxis * 0.3
			local roof = Workspace:Raycast(origin, Vector3.yAxis * Config.Adaptive.SkyRayLength, params)
			local direct = daylight > 0 and Workspace:Raycast(origin, sun * Config.Adaptive.SkyRayLength, params)
			state.Sheltered = roof ~= nil and (daylight == 0 or direct ~= nil)
			state.NextCoverAt, state.Revision = now + Config.Adaptive.CoverInterval, revision
		end
		local scale = fixedIndoor and 1 or Environment.FixtureScale(daylight, state.Sheltered)
		if light:GetAttribute("DarkSkyOnly") then
			scale = Config.Adaptive.Night * math.clamp((Config.Adaptive.ExtraLightThreshold - daylight) / Config.Adaptive.ExtraLightThreshold, 0, 1)
		end
		local brightness = light:GetAttribute("AuthoredBrightness") or state.Brightness
		local target = math.min(Config.Fixtures.MaxBrightness, brightness * scale)
		local enabled = light:GetAttribute("AuthoredEnabled")
		if enabled == nil then enabled = state.Enabled end
		if scale <= Config.Adaptive.DisableBelow or not enabled then target = 0 end
		light.Brightness += (target - light.Brightness) * alpha
		if math.abs(target - light.Brightness) < 0.01 then light.Brightness = target end
		light.Enabled = enabled and (target > 0 or light.Brightness > 0.01)
		if light:GetAttribute("DarkSkyOnly") and target == 0 then light.Enabled = false end
	end
end

-- Starts watching every lamp in the world and updates them a few times a second.
function Environment.Start()
	if Environment.Started then return end
	Environment.Started = true
	-- Remembers a lamp so its brightness can be managed.
	local function track(light)
		if Environment.IsPractical(light) and not fixtures[light] then
			fixtures[light] = {Brightness = light.Brightness, Enabled = light.Enabled, NextCoverAt = 0}
		end
	end
	for _, instance in Workspace:GetDescendants() do track(instance) end
	Workspace.DescendantAdded:Connect(function(instance) if instance:IsA("Light") then task.defer(track, instance) end end)
	for _, property in {"ClockTime", "GeographicLatitude"} do
		Lighting:GetPropertyChangedSignal(property):Connect(function() revision += 1 end)
	end
	local elapsed, realTimeElapsed = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		realTimeElapsed += dt
		if realTimeElapsed >= Config.Adaptive.RealTimeInterval then
			Environment.UpdateRealTime(); realTimeElapsed = 0
		end
		elapsed += dt
		if elapsed < Config.Adaptive.UpdateInterval then return end
		Environment.UpdateFixtures(elapsed, os.clock())
		elapsed = 0
	end)
end

-- Picks a sky to match the real time of day where the player lives.
function Environment.RealTimePreset(hour)
	if hour < 6 or hour >= 19 then return "Night" end
	if hour < 8 or hour >= 16 then return "Golden" end
	return "Clear"
end

-- If the player chose "match real time", sets the sky and clock to their real local time.
function Environment.UpdateRealTime(localTime)
	if not Lighting:GetAttribute("SyncRealTime") then return end
	localTime = localTime or DateTime.now():ToLocalTime()
	local hour = localTime.Hour + localTime.Minute / 60 + localTime.Second / 3600
	local id = Environment.RealTimePreset(hour)
	if Lighting:GetAttribute("SkyPreset") ~= id then Environment.Apply(id, true) end
	Lighting.ClockTime = hour
end

-- Turns "match real time" on or off. Turning it off goes back to the sky they picked before.
function Environment.SetRealTime(enabled)
	if enabled then Environment.ManualPreset = Lighting:GetAttribute("SkyPreset") or Config.Default end
	Lighting:SetAttribute("SyncRealTime", enabled)
	if enabled then Environment.UpdateRealTime()
	else Environment.Apply(Environment.ManualPreset or Config.Default) end
end

-- Switches to one of the sky looks (clear day, golden hour, night and so on).
function Environment.Apply(id, fromRealTime)
	local preset = Config.Presets[id]
	if not preset then return false end
	if not fromRealTime then Lighting:SetAttribute("SyncRealTime", false) end
	for property, value in Config.Base do Lighting[property] = value end
	Lighting.ClockTime, Lighting.Brightness = preset.Time, preset.SunBrightness
	local sky, atmosphere
	for _, child in Lighting:GetChildren() do
		if child:IsA("Sky") then
			if not sky then sky = child else child:Destroy() end
		elseif child:IsA("Atmosphere") then
			if not atmosphere then atmosphere = child else child:Destroy() end
		elseif child:IsA("ColorCorrectionEffect") or child:IsA("SunRaysEffect") or child:IsA("BloomEffect") then
			child.Enabled = false
		end
	end
	sky, atmosphere = sky or Instance.new("Sky"), atmosphere or Instance.new("Atmosphere")
	sky.Name, sky.Parent = "CacheOutSky", Lighting
	for property, value in preset.Sky do sky[property] = value end
	sky.StarCount, sky.SunAngularSize, sky.MoonAngularSize = preset.Stars, 12, 9
	sky.CelestialBodiesShown = preset.CelestialBodies ~= false
	atmosphere.Name, atmosphere.Parent = "CacheOutAtmosphere", Lighting
	atmosphere.Color, atmosphere.Decay = preset.Color, preset.Decay
	atmosphere.Density, atmosphere.Haze, atmosphere.Glare, atmosphere.Offset = preset.Density, preset.Haze, 0, 0
	Lighting:SetAttribute("SkyPreset", id)
	revision += 1
	return true
end

return Environment
