-- Looks after the lobby and the raid maps: finds them in the place, moves the chosen map
-- into position, and answers questions such as "where is the floor here?" and
-- "is this player standing in the extraction zone?".
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.RoundConfig)
local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local ArenaAppearance = require(script.Parent.ArenaAppearance)
local Registry = require(script.Parent.MapRegistry)
local MapConfig = require(ReplicatedStorage.Shared.MapConfig)
local ServerStorage = game:GetService("ServerStorage")
local MapGeometry = require(ReplicatedStorage.Shared.MapGeometry)
local LobbyDecor = require(script.Parent.LobbyDecor)
local ExtractionBorder = require(script.Parent.ExtractionBorder)

local ArenaService = {}
local random = Random.new()

local worldBounds = MapGeometry.Bounds

local findPart = Registry.FindPart

-- Makes one simple anchored part.
local function part(parent, name, size, cf, color)
	local result = Instance.new("Part")
	result.Name = name
	result.Anchored = true
	result.Size = size
	result.CFrame = cf
	result.Color = color
	result.TopSurface = Enum.SurfaceType.Smooth
	result.BottomSurface = Enum.SurfaceType.Smooth
	result.Parent = parent
	return result
end

-- Puts a floating text label above a part.
local function label(target, text)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 48)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.MaxDistance = 90
	gui.AlwaysOnTop = false
	gui.Parent = target
	local textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.Font = Enum.Font.GothamBold
	textLabel.TextSize = 15
	textLabel.TextColor3 = Color3.new(1, 1, 1)
	textLabel.TextStrokeTransparency = 0.3
	textLabel.Text = text
	textLabel.Parent = gui
	return gui
end

-- Finds the lobby, styles it, and works out where players spawn in it.
function ArenaService.InitializeLobby()
	local lobbyConfig = MapConfig.Lobby
	local lobby = Registry.FindLobby(Workspace, MapConfig.Lobby2)
	local template = ServerStorage:FindFirstChild(MapConfig.Lobby2.TemplateName)
	if not lobby and template then
		lobby = template:Clone()
		lobby.Name, lobby.Parent = MapConfig.Lobby2.ModelName, Workspace
	end
	if lobby then
		lobbyConfig = MapConfig.Lobby2
		local oldLobby = Registry.FindLobby(Workspace, MapConfig.Lobby)
		if oldLobby and oldLobby ~= lobby and not lobby:IsDescendantOf(oldLobby) then
			oldLobby.Parent = ServerStorage
		end
		for _, object in Workspace:GetDescendants() do
			if Registry.Name(object.Name) == "CacheOut_Lobby_Collision" and not object:IsDescendantOf(lobby) then object.Parent = ServerStorage end
		end
	else
		lobby = assert(Registry.FindLobby(Workspace, lobbyConfig), "Sync the CacheOut_Lobby2 template or import a complete lobby.")
	end
	ArenaService.LobbyConfig = lobbyConfig
	local spawn = assert(findPart(lobby, lobbyConfig.Spawn))
	Workspace:SetAttribute("LobbyName", lobby.Name)
	for _, object in Workspace:GetDescendants() do
		if Registry.Name(object.Name) == "CacheOut_Lobby_Collision" and not object:IsDescendantOf(lobby)
			and (object:IsA("Model") or object:IsA("Folder")) then object.Parent = lobby end
	end
	local floor = findPart(lobby, lobbyConfig.Floor)
	local gate = findPart(lobby, lobbyConfig.Gate)
	local _, floorTop = worldBounds(floor)
	local forward = Vector3.new(gate.Position.X - spawn.Position.X, 0, gate.Position.Z - spawn.Position.Z).Unit
	local right = forward:Cross(Vector3.yAxis)
	local widthScale = MapGeometry.Span(floor, right) / lobbyConfig.SourcePlatformWidth
	local depthScale = MapGeometry.Span(floor, forward) / lobbyConfig.SourcePlatformDepth
	local scale = math.min(widthScale, depthScale)
	local spawnCenter = Vector3.new(spawn.Position.X, floorTop.Y + 4, spawn.Position.Z)
	local queueCenter = Vector3.new(gate.Position.X, floorTop.Y + 0.22, gate.Position.Z)
	local world = Workspace:FindFirstChild("CacheOutWorld") or Instance.new("Folder")
	world.Name, world.Parent = "CacheOutWorld", Workspace
	world:ClearAllChildren()
	ArenaService.World = world
	local geometry = Instance.new("Folder"); geometry.Name = "ActiveArenaGeometry"; geometry.Parent = world
	ArenaService.Geometry = geometry
	local reference = Instance.new("ObjectValue"); reference.Name = "ArenaReference"; reference.Parent = world
	ArenaService.Reference = reference
	if lobbyConfig == MapConfig.Lobby2 then
		ArenaService.StartPad = gate
		gate.CanTouch = true
	else
		ArenaService.StartPad = part(world, "StartMatch", Vector3.new(10 * widthScale, 0.3, 7 * depthScale),
			CFrame.lookAt(queueCenter, queueCenter + forward), Color3.fromRGB(74, 132, 102))
		ArenaService.StartPad.Material = Enum.Material.Slate
	end
	ArenaService.QueueLabel = label(ArenaService.StartPad, "RAID QUEUE 0/4\nWalk onto the pad to join"):FindFirstChildOfClass("TextLabel")
	ArenaService.LobbySpawns, ArenaService.LobbyFrames = {}, {}
	for index, offset in lobbyConfig.SpawnOffsets or MapConfig.Lobby.SpawnOffsets do
		local position = spawnCenter + right * offset.X * widthScale + forward * offset.Y * depthScale
		local cf = CFrame.lookAt(position, position + forward)
		local location = Instance.new("SpawnLocation")
		location.Name = "LobbyRespawn" .. index
		location.Anchored, location.Neutral, location.Duration = true, true, 0
		location.Transparency, location.CanCollide, location.CanTouch = 1, false, false
		location.Size = Vector3.new(3, 0.2, 3)
		location.Position = position - Vector3.yAxis * 3
		location.Parent = world
		ArenaService.LobbySpawns[index], ArenaService.LobbyFrames[index] = location, cf
	end
	ArenaService.LobbySpawn, ArenaService.LobbyCFrame = ArenaService.LobbySpawns[1], ArenaService.LobbyFrames[1]
	-- Roblox must always spawn players in the lobby, even while a map is still being prepared.
	for _, location in Workspace:GetDescendants() do
		if location:IsA("SpawnLocation") and not table.find(ArenaService.LobbySpawns, location) then location.Enabled = false end
	end
	-- Makes sure a player always appears in the lobby when they join or respawn outside a raid.
	local function assignLobbySpawn(player)
		player.RespawnLocation = ArenaService.GetLobbySpawn(player)
		-- Moves a newly spawned character to its lobby spot.
		local function place(character)
			local root = character:WaitForChild("HumanoidRootPart", 10)
			if not root or player.Character ~= character or player:GetAttribute("InRound") == true or player:GetAttribute("InShootingRange") == true then return end
			character:PivotTo(ArenaService.GetLobbyCFrame(player))
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		end
		player.CharacterAdded:Connect(place)
		if player.Character then task.defer(place, player.Character) end
	end
	game:GetService("Players").PlayerAdded:Connect(assignLobbySpawn)
	for _, player in game:GetService("Players"):GetPlayers() do assignLobbySpawn(player) end
	ArenaService.LobbyCenter, ArenaService.LobbyScale = spawnCenter, scale
	ArenaService.LobbyModel = lobby
	ArenaService.LobbyMaxX = spawnCenter.X
	for _, object in lobby:GetDescendants() do
		if object:IsA("BasePart") then
			object.Anchored = true
			local _, maximum = worldBounds(object)
			ArenaService.LobbyMaxX = math.max(ArenaService.LobbyMaxX, maximum.X)
			if Registry.Name(object.Name):match("^Collision_") then object.Transparency = 1; object.CanCollide = true end
		end
	end
	ArenaAppearance.Apply(lobby, "Lobby", scale)
	LobbyDecor.Build(lobby, world, floor.Position, scale)
	ArenaService.Maps, ArenaService.Spawns = {}, {}
end

-- Finds every raid map in the place and gets each one ready to play.
function ArenaService.InitializeMaps()
	local lobby = ArenaService.LobbyModel
	-- Loading map models can be slow or fail. Lobby spawning is set up before this point, so a
	-- player who joins or resets meanwhile still lands in the right place.
	local superseded
	-- Removed maps are deleted from the running game before anything looks for maps.
	for _, model in Registry.Retired(Workspace, MapConfig.RetiredModels) do
		if model.Parent and model ~= lobby and not lobby:IsDescendantOf(model) then model:Destroy() end
	end
	require(script.Parent.ImportedMapPreparation).PrepareImports(Workspace)
	ArenaService.Maps, superseded = Registry.Discover(Workspace)
	for _, record in superseded do record.Model.Parent = ServerStorage end
	local available, ids = {}, {}
	for _, record in ArenaService.Maps do
		if not available[record.Definition.Id] then available[record.Definition.Id] = true; table.insert(ids, record.Definition.Id) end
	end
	Workspace:SetAttribute("AvailableMapTypes", table.concat(ids, ", "))
	print("Cache Out map pool (equal chance per type): " .. table.concat(ids, ", "))
	for _, definition in MapConfig.Maps do
		if not available[definition.Id] then warn("Map unavailable: " .. definition.Name .. ". Check its spawn, objective, floor and extraction marker names.") end
	end
	ArenaAppearance.FindChecker(Workspace)
	assert(#ArenaService.Maps > 0, "Import a supported map with its gameplay markers and prepared collision.")
	for _, record in ArenaService.Maps do
		assert(record.Model ~= lobby and not lobby:IsDescendantOf(record.Model), "Keep the lobby and each arena in separate imported Models or Folders.")
	end
	for _, record in ArenaService.Maps do
		if record.Definition.Optimized then require(script.Parent.CityCollision).Prepare(record.Model) end
	end
	require(script.Parent.MapPreviewService).Build(ArenaService.Maps)
	local sources = Instance.new("Folder"); sources.Name = "CacheOutMapSources"; sources.Parent = ServerStorage
	ArenaService.Sources = sources
	for _, record in ArenaService.Maps do
		local visual = record.Model
		local bundle = Instance.new("Model"); bundle.Name = record.Definition.Id
		bundle:SetAttribute("MapPreviewStyle", record.Definition.PreviewStyle)
		bundle:SetAttribute("ImportedMapName", visual.Name)
		if record.Definition.Optimized then bundle:SetAttribute("City1Optimized", true) end
		-- Extra collision models may have been imported next to the map itself.
		local helperName = record.Definition.HelperModelName
		if helperName then
			for _, object in Workspace:GetDescendants() do
				if object ~= visual and not object:IsDescendantOf(visual) and Registry.Name(object.Name) == helperName
					and (object:IsA("Model") or object:IsA("Folder")) then object.Parent = bundle end
			end
		end
		visual.Parent = bundle
		bundle.Parent = sources
		record.Model = bundle
		for _, object in bundle:GetDescendants() do if object:IsA("BasePart") then object.Anchored = true end end
	end
	ArenaService.Spawns = {}
	Workspace:SetAttribute("MapCount", #ArenaService.Maps)
end

-- Sets up the lobby first, then the maps.
function ArenaService.Initialize()
	ArenaService.InitializeLobby()
	ArenaService.InitializeMaps()
end

-- The lobby spawn pad for a player. Players are spread across the pads by their user id.
function ArenaService.GetLobbySpawn(player)
	return ArenaService.LobbySpawns[math.abs(player.UserId) % #ArenaService.LobbySpawns + 1]
end

-- The exact spot and facing where a player stands in the lobby.
function ArenaService.GetLobbyCFrame(player)
	return ArenaService.LobbyFrames[math.abs(player.UserId) % #ArenaService.LobbyFrames + 1]
end

-- Gets a map ready for a raid: picks the voted map (or a random one), moves it next to the
-- lobby, and works out its spawns, floor, cache spot and extraction zone.
function ArenaService.SelectMap(mapId)
	local candidates = ArenaService.Maps
	if mapId and mapId ~= "Random" then
		candidates = {}
		for _, record in ArenaService.Maps do if record.Definition.Id == mapId then table.insert(candidates, record) end end
		assert(#candidates > 0, "Voted map is not available: " .. mapId)
	end
	local selected = Registry.Choose(candidates, function(a, b) return random:NextInteger(a, b) end)
	if ArenaService.Model then ArenaService.Model.Parent = ArenaService.Sources end
	ArenaService.Reference.Value = nil
	ArenaService.Geometry:ClearAllChildren()
	local arena, definition = selected.Model, selected.Definition
	local markers, positions = {}, {}
	for index, name in definition.Spawns do markers[index] = assert(findPart(arena, name)); positions[index] = markers[index].Position end
	local layout = ArenaLayout.FromSpawns(positions, definition.SpawnRadiusFraction)
	local outerRadius = definition.Optimized and (Registry.CityVersion(arena) == "UrbanCity" or Registry.CityVersion(arena) == "RefinedCity" or Registry.CityVersion(arena) == "SpacedCity")
		and layout.Radius * MapConfig.CityBackdropRadiusFraction or layout.Radius
	outerRadius *= definition.BackdropRadiusFraction or 1
	local destination = Vector3.new(ArenaService.LobbyMaxX + outerRadius + MapConfig.ArenaGap,
		ArenaService.LobbyCenter.Y, ArenaService.LobbyCenter.Z)
	local delta = destination - layout.Center
	for _, object in arena:GetDescendants() do if object:IsA("BasePart") then object.CFrame += delta end end
	arena.Parent = Workspace
	for index, marker in markers do positions[index] = marker.Position end
	ArenaService.Model, ArenaService.Definition = arena, definition
	if definition.Optimized then require(script.Parent.BreakableGlass).Reset(arena) end
	ArenaService.Layout = ArenaLayout.FromSpawns(positions, definition.SpawnRadiusFraction)
	ArenaService.Center, ArenaService.Radius = ArenaService.Layout.Center, ArenaService.Layout.Radius
	ArenaService.Floor = findPart(arena, definition.Optimized and "Arena ground" or definition.Floor)
	local objective, objectiveOnTop = Registry.FindObjective(arena, definition)
	local _, objectiveTop = worldBounds(objective)
	ArenaService.ObjectivePosition = objectiveOnTop
		and Vector3.new(objective.Position.X, objectiveTop.Y + 1.2, objective.Position.Z) or objective.Position
	if not objectiveOnTop then objective.Transparency = 1; objective.CanCollide = false; objective.CanQuery = false end
	ArenaService.TreehouseDecks = {}
	for _, name in definition.Exits do
		local visual = findPart(arena, name)
		local helper = findPart(arena, "WalkCollision_" .. name)
		local surface = helper and helper.CanCollide and helper or visual
		if surface then table.insert(ArenaService.TreehouseDecks, { Name = name, Surface = surface, Visual = visual }) end
	end
	ArenaService.ExfilSupport = definition.ExitSupport and findPart(arena, definition.ExitSupport) or nil
	ArenaService.ExfilRadius = nil
	if ArenaService.ExfilSupport then
		local marker = ArenaService.TreehouseDecks[1].Surface
		marker.Transparency = 1
		marker.CanCollide = false
		marker.CanTouch = false
		marker.CanQuery = false
	end
	ArenaService.Spawns = {}
	for index, marker in markers do
		local _, maximum = worldBounds(marker)
		local top = Vector3.new(marker.Position.X, maximum.Y + 0.16, marker.Position.Z)
		local facing = Vector3.new(ArenaService.ObjectivePosition.X, top.Y, ArenaService.ObjectivePosition.Z)
        -- The spawn pad that came with the map is used as it is. No second pad is put on top of it.
        marker:SetAttribute("SpawnIndex", index)
		ArenaService.Spawns[index] = CFrame.lookAt(top + Vector3.yAxis * 4, facing + Vector3.yAxis * 4)
	end
	local walkable = {}
	local hasStairHelpers = false
	for _, mesh in arena:GetDescendants() do
		if mesh:IsA("BasePart") and mesh.Name:lower():find("collision") then hasStairHelpers = true; break end
	end
	for _, mesh in arena:GetDescendants() do
		if not mesh:IsA("BasePart") then continue end
		local name = Registry.Name(mesh.Name)
		local lower = name:lower()
		local helper = name:match("^WalkCollision_") or name:match("^RampCollision_") or name:match("^TerrainCollision_") or lower:find("collision")
		if helper then mesh.Transparency = 1; mesh.CanCollide = true end
		if definition.Theme == "Castle" and hasStairHelpers and lower:find("tread") and not helper then
			mesh.CanCollide = false
		end
		if table.find(Config.NonCollidingArenaMeshes, name) then mesh.CanCollide = false; mesh.CanQuery = false; mesh.CanTouch = false end
		if definition.HiddenMeshes and table.find(definition.HiddenMeshes, name) then
			mesh.Transparency, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = 1, false, false, false
		end
		if definition.Theme == "Castle" and (name:match("^LootSite_") or name:match("^Spawn%d+_") or mesh.Name:find("__Lettering") or lower:find("label")) then
			mesh.CanCollide = false; mesh.CanTouch = false; mesh.CanQuery = false
			if name:find("ChestPlaceholder") then mesh.Transparency = 1 end
		end
		if name == "ExtractionZone_ExtractSign" or name == "ExtractionZone_GreenBoundary" or name:match("^ExtractionZone_SignalLantern%d+$") then
			mesh.Transparency = 1; mesh.CanCollide = false; mesh.CanQuery = false; mesh.CanTouch = false
		end
		local walk = mesh == ArenaService.Floor or helper or lower:find("floor") or lower:find("deck") or lower:find("terrace") or lower:find("ramp")
			or lower:find("landing") or lower:find("tread") or lower:find("dais") or lower:find("platform") or lower:find("pad")
		if (definition.Optimized and mesh:GetAttribute("CityWalkable") or not definition.Optimized and walk) and mesh.CanCollide then
			table.insert(walkable, mesh)
		end
	end
	local groundParams = RaycastParams.new()
	groundParams.FilterType, groundParams.FilterDescendantsInstances = Enum.RaycastFilterType.Include, walkable
	groundParams.RespectCanCollide = true
	ArenaService.GroundParams = groundParams
	local solidParams = RaycastParams.new()
	solidParams.FilterType, solidParams.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { arena }
	solidParams.RespectCanCollide = true
	ArenaService.SolidParams = solidParams
	if not definition.PreserveAppearance then
		ArenaAppearance.Apply(arena, definition.Theme)
		local lightingSurfaces = { ArenaService.Floor }
		for _, deck in ArenaService.TreehouseDecks do table.insert(lightingSurfaces, deck.Surface) end
		if ArenaService.ExfilSupport then table.insert(lightingSurfaces, ArenaService.ExfilSupport) end
		ArenaAppearance.BuildLighting(ArenaService.Geometry, ArenaService.Layout, lightingSurfaces, arena, definition.Theme)
	end
	ArenaService.Reference.Value = arena
	Workspace:SetAttribute("ArenaCenter", ArenaService.ObjectivePosition)
	Workspace:SetAttribute("ArenaRadius", ArenaService.Radius)
	Workspace:SetAttribute("MatchMapName", definition.Name)
	Workspace:SetAttribute("MatchMapOptimized", definition.Optimized == true)
	Workspace:SetAttribute("MatchMapSource", arena:GetAttribute("ImportedMapName") or arena.Name)
	Workspace:SetAttribute("CityGlassVersion", definition.Optimized and Registry.CityVersion(arena) or nil)
	return definition.Name
end

-- The floor height at a spot, found by looking straight down from above. Nothing if it is outside the arena.
function ArenaService.GroundAt(position)
	if not ArenaLayout.Contains(ArenaService.Layout, position, Config.PlacementBoundaryInset) then return nil end
	local origin = Vector3.new(position.X, ArenaService.Center.Y + ArenaService.Radius * 2 + 100, position.Z)
	local hit = Workspace:Raycast(origin, -Vector3.yAxis * (ArenaService.Radius * 4 + 200), ArenaService.GroundParams)
	if not hit or hit.Normal.Y < 0.9 then return nil end
	return hit.Position
end

-- The floor right under a position, staying on the same storey of a building.
function ArenaService.GroundNear(position)
	-- A look-down from the sky would hit the roof, so this only checks just below the position.
	local hit = Workspace:Raycast(position + Vector3.yAxis * 1.5, -Vector3.yAxis * 3, ArenaService.GroundParams)
	return hit and hit.Normal.Y > 0.9 and hit.Position or nil
end

-- True if there is flat, open floor around a spot, with nothing in the way.
function ArenaService.IsClear(position, radius)
	local offsets = { Vector3.zero }
	for index = 0, 7 do
		local angle = index * math.pi / 4
		table.insert(offsets, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
	end
	for _, offset in offsets do
		local ground = ArenaService.GroundNear(position + offset)
		if not ground or math.abs(ground.Y - position.Y) > 0.6 then return false end
		if Workspace:Raycast(ground + Vector3.yAxis * 0.15, Vector3.yAxis * 6, ArenaService.SolidParams) then return false end
	end
	for _, axis in { Vector3.xAxis, Vector3.zAxis } do
		if Workspace:Raycast(position + Vector3.yAxis * 2 - axis * radius, axis * radius * 2, ArenaService.SolidParams) then return false end
	end
	return true
end

-- Picks a random clear spot on the floor that is not too close to anything already placed.
function ArenaService.RandomGround(radius, occupied, minimumCenterDistance)
	for _ = 1, Config.PlacementAttempts do
		local angle = random:NextNumber(0, math.pi * 2)
		local distance = math.sqrt(random:NextNumber()) * (ArenaService.Radius - Config.PlacementBoundaryInset - radius)
		local offset = Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		local position = ArenaService.GroundAt(ArenaService.Center + offset)
		if position and distance >= (minimumCenterDistance or 3) then
			local clear = true
			for _, cf in ArenaService.Spawns do
				if Vector2.new(position.X - cf.X, position.Z - cf.Z).Magnitude < radius + 4 then clear = false; break end
			end
			for _, other in occupied or {} do
				if (position - other).Magnitude < radius + Config.LootSpacing then clear = false; break end
			end
			if clear and ArenaService.IsClear(position, radius) then return position end
		end
	end
	return nil
end

-- Creates the extraction zone at a position.
function ArenaService.CreateExfil(position)
    local surface = ArenaService.ExfilVisual or ArenaService.ExfilSurface
    local pad = part(ArenaService.Geometry, "ExfilPad", surface.Size, surface.CFrame, Color3.fromRGB(238, 55, 62))
    pad.Transparency, pad.CanCollide, pad.CanTouch, pad.CanQuery = 1, false, false, false
    pad:SetAttribute("ExtractionArea", "FullDeck")
    pad:SetAttribute("TreehouseDeck", ArenaService.LastExfilDeck)
    local border
    if ArenaService.Definition and ArenaService.Definition.Optimized then
        local transform, scale = require(script.Parent.CityCollision).Transform(ArenaService.Model)
        local frame = transform(CFrame.new(0, 14.65, 0))
        pad.Size, pad.CFrame = Vector3.new(56, 0.1, 56) * scale, frame
        pad:SetAttribute("ExtractionArea", "FullRing")
        border = ExtractionBorder.Ring(frame, 14 * scale, 28 * scale, pad)
    else
        border = ExtractionBorder.Build(ArenaService.ExfilSurface, pad)
    end
    local beacon = label(pad, "EXTRACTION")
    beacon.Name, beacon.AlwaysOnTop, beacon.MaxDistance, beacon.Enabled = "ExtractionBeacon", true, math.huge, false
    local highlight = Instance.new("Highlight")
    highlight.Name, highlight.Adornee = "ExtractionHighlight", border
    highlight.DepthMode, highlight.FillTransparency = Enum.HighlightDepthMode.AlwaysOnTop, 1
    highlight.OutlineColor, highlight.Enabled, highlight.Parent = pad.Color, false, pad
    ArenaService.ExfilPad = pad
    Workspace:SetAttribute("ExfilRevealed", false)
    return pad
end

-- Finds a standing spot on top of a deck (such as a treehouse floor) for the extraction zone.
function ArenaService.DeckExfilPosition(surface)
	-- Only this deck is checked, so a roof above it can never be picked by mistake.
	local minimum, maximum = worldBounds(surface)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { surface }
	params.RespectCanCollide = true
	-- Looks straight down onto the deck at one point.
	local function deckAt(x, z)
		local origin = Vector3.new(x, maximum.Y + 1, z)
		return Workspace:Raycast(origin, -Vector3.yAxis * (maximum.Y - minimum.Y + 2), params)
	end
	local hit = deckAt(surface.Position.X, surface.Position.Z)
	if not hit or hit.Normal.Y < 0.95 then return nil end
	return hit.Position
end

-- Chooses where this raid's extraction zone goes.
function ArenaService.FindExfilPosition()
	if ArenaService.ExfilSupport then
		local floor = ArenaService.ExfilSupport
		local _, maximum = worldBounds(floor)
		ArenaService.ExfilSurface, ArenaService.ExfilVisual = floor, floor
		ArenaService.LastExfilDeck = Registry.Name(floor.Name)
		return Vector3.new(floor.Position.X, maximum.Y, floor.Position.Z)
	end
	local candidates = {}
	for _, deck in ArenaService.TreehouseDecks or {} do
		local position = ArenaService.DeckExfilPosition(deck.Surface)
		if position then table.insert(candidates, { Name = deck.Name, Surface = deck.Surface, Visual = deck.Visual, Position = position }) end
	end
	-- Do not pick the same treehouse two raids in a row if there is another one.
	if #candidates > 1 then
		for index = #candidates, 1, -1 do
			if candidates[index].Name == ArenaService.LastExfilDeck then table.remove(candidates, index) end
		end
	end
	if #candidates == 0 then return nil end
	local selected = candidates[random:NextInteger(1, #candidates)]
	ArenaService.LastExfilDeck = selected.Name
	ArenaService.ExfilSurface = selected.Surface
	ArenaService.ExfilVisual = selected.Visual
	return selected.Position
end

-- True if a player is standing in the extraction zone.
function ArenaService.IsAtExfil(root, humanoid)
	local pad = ArenaService.ExfilPad
	if not pad or not pad.Parent then return false end
	-- A player standing under the treehouse must not be able to extract through its floor.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { root.Parent }
	params.RespectCanCollide = true
	-- A player who jumps inside the zone still counts as inside. The floor of this deck must be
	-- the first thing below them, so its roof, its ramps and the ground beneath never count.
	local distance = humanoid.HipHeight + root.Size.Y / 2 + 0.75 + Config.ExfilJumpTolerance
	local hit = Workspace:Raycast(root.Position, -Vector3.yAxis * distance, params)
	return hit ~= nil and (hit.Instance == ArenaService.ExfilSurface or hit.Instance == ArenaService.ExfilVisual
		or ArenaService.Definition and ArenaService.Definition.Optimized and hit.Instance:IsDescendantOf(ArenaService.Model) and hit.Instance:GetAttribute("CityExtractionFloor") == true
		or ArenaService.ExfilSupport ~= nil and hit.Instance == ArenaService.ExfilSupport)
end

-- Shows the extraction zone to everyone once the cache has been picked up.
function ArenaService.RevealExfil()
	local pad = ArenaService.ExfilPad
	if not pad or not pad.Parent then return end
	pad.ExtractionBeacon.Enabled = true
	pad.ExtractionHighlight.Enabled = true
	Workspace:SetAttribute("ExfilRevealed", true)
end

return ArenaService
