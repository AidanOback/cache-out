local registry, city, arena = modules.MapRegistry, modules.CityCollision, modules.ArenaService
local world = object("Folder")
local optimized = importOptimizedCity(CFrame.new(230, 24, -510) * CFrame.Angles(0, 0.7, 0), 1)
optimized.Parent = world
local legacy = object("Model"); legacy.Name, legacy.Parent = "PreviousCity", world
local legacyDefinition
for _, definition in modules.MapConfig.Maps do if definition.Id == "City1" and not definition.Optimized then legacyDefinition = definition end end
local names = table.clone(legacyDefinition.Spawns)
table.insert(names, legacyDefinition.Floor); table.insert(names, legacyDefinition.Objective); table.insert(names, legacyDefinition.Exits[1])
for _, name in names do
	local part = object("Part"); part.Name, part.Parent, part.CFrame, part.Size = name, legacy, CFrame.new(), Vector3.one
end
local records, superseded = registry.Discover(world)
check(#records == 1 and records[1].Model == optimized and records[1].Definition.Optimized and superseded[1].Model == legacy,
	"New city markers discover the complete optimized import and supersede the old City ballot entry")
local definition = records[1].Definition
check(definition.Id == "City1", "Optimized city retains the existing City vote and preview ID")
local olderOptimized = importOptimizedCity(CFrame.new(), 1); olderOptimized.Parent = world
local versionMarker = object("MeshPart")
versionMarker.Name, versionMarker.Parent = "CITY GAMEPLAY GLASS READY.001", optimized
versionMarker.CFrame, versionMarker.Size = CFrame.new(), Vector3.one * 0.01
optimized.Name = "city1_gameplay"
-- A shared city1 container must not merge two otherwise complete imports.
local container = object("Model"); container.Name, container.Parent = "city1", world
optimized.Parent, olderOptimized.Parent = container, container
records, superseded = registry.Discover(world)
check(#records == 1 and records[1].Model == optimized and #superseded == 2,
	"Glass-ready city outranks both older exports even under a shared city1 folder")
check(registry.CityVersion(optimized) == "GlassReady", "Version detection accepts import suffixes without relying on the root model name")
local detailMarker = object("MeshPart")
detailMarker.Name, detailMarker.Parent = "CITY GAMEPLAY DETAIL READY.001", optimized
detailMarker.CFrame, detailMarker.Size = CFrame.new(), Vector3.one * 0.01
local oldGlassMarker = object("MeshPart")
oldGlassMarker.Name, oldGlassMarker.Parent = "CITY GAMEPLAY GLASS READY", olderOptimized
oldGlassMarker.CFrame, oldGlassMarker.Size = CFrame.new(), Vector3.one * 0.01
records, superseded = registry.Discover(world)
check(#records == 1 and records[1].Model == optimized and registry.CityVersion(optimized) == "DetailedGlass",
    "Detailed city import takes priority over the previous glass-only map")
oldGlassMarker.Name = "CITY GAMEPLAY DETAIL READY"
local repaired = object("MeshPart")
repaired.Name, repaired.Parent, repaired.CFrame, repaired.Size = "CITY GAMEPLAY SURFACE READY.001", optimized, CFrame.new(), Vector3.one * .01
records, superseded = registry.Discover(world)
check(#records == 1 and records[1].Model == optimized and registry.CityVersion(optimized) == "RepairedSurface",
    "Repaired city surfaces take priority over the previous detailed import")
local urban = object("MeshPart")
urban.Name, urban.Parent, urban.CFrame, urban.Size = "CITY GAMEPLAY URBAN READY", optimized, CFrame.new(), Vector3.one * .01
records, superseded = registry.Discover(world)
check(#records == 1 and records[1].Model == optimized and registry.CityVersion(optimized) == "UrbanCity",
    "Urban city with open towers takes priority over earlier surface exports")
local refined = object("MeshPart")
refined.Name, refined.Parent, refined.CFrame, refined.Size = "CITY GAMEPLAY REFINED READY.001", optimized, CFrame.new(), Vector3.one * .01
records, superseded = registry.Discover(world)
check(#records == 1 and records[1].Model == optimized and registry.CityVersion(optimized) == "RefinedCity",
    "Refined city takes priority over all previous imported versions")
local spaced = object("MeshPart")
spaced.Name, spaced.Parent, spaced.CFrame, spaced.Size = "CITY GAMEPLAY SPACED READY.001", optimized, CFrame.new(), Vector3.one * .01
records, superseded = registry.Discover(world)
check(#records == 1 and records[1].Model == optimized and registry.CityVersion(optimized) == "SpacedCity",
    "Spaced city takes priority over connected skyline exports")
local skyline = object("MeshPart")
skyline.Name, skyline.Parent, skyline.CFrame, skyline.Size = "CITY SKYLINE 0", optimized, CFrame.new(0, 50, 230), Vector3.new(30, 100, 30)
for _ = 1, 12 do check(registry.Choose(records, function(a, b) return b end).Model == optimized, "City selection cannot fall back to the opaque optimized export") end
local malformed = importOptimizedCity(CFrame.new(), 1)
registry.FindPart(malformed, "SPAWN P1 PAD2").CFrame += Vector3.xAxis * 3
check(not pcall(city.Transform, malformed), "Nonuniform city anchor scale is rejected before creating collision")
local scaled = importOptimizedCity(CFrame.new(-150, 42, 190) * CFrame.Angles(0, -0.4, 0), 0.5)
local transform, scale = city.Transform(scaled)
check(math.abs(scale - 0.5) < 0.001, "Uniformly scaled city imports retain the authored collider proportions")
for _, anchor in modules.CityCollisionData.Anchors do
	check((transform(CFrame.new(anchor.Position)).Position - registry.FindPart(scaled, anchor.Name).Position).Magnitude < 0.002,
		"Collision alignment matches the actual optimized FBX anchor " .. anchor.Name)
end
local collision = city.Prepare(optimized)
local nativeCount = #collision:GetChildren()
local ringCount, glassCount, padsHidden = 0, 0, true
for _, p in optimized:GetDescendants() do
	if not p:IsA("BasePart") then continue end
	if p:GetAttribute("CityExtractionFloor") then ringCount += 1 end
	if p:GetAttribute("BreakableGlass") then
		glassCount += 1
		check(p.CanCollide and p.CanQuery and p.Transparency >= 0.45 and p.Transparency <= 0.65, "Building window is transparent and initially solid")
	end
	if p.Name:match("^SPAWN P%d PAD%d") then padsHidden = padsHidden and p.Transparency == 1 and not p.CanCollide end
end
check(ringCount == 68, "All 64 circular walkway segments and four arrival landings allow extraction")
local towerGlass = 0
for _, row in modules.CityDetailData.Buildings do if row[4] == "Glass" then towerGlass += 1 end end
check(glassCount == 144 + towerGlass and padsHidden, "Existing and replacement tower windows are interactive and all spawn pads are hidden")
check(not skyline.CanCollide and not skyline.CanQuery and not skyline.CanTouch and not skyline.CastShadow,
    "Exterior city is scenery without movement, bullet, touch or shadow overhead")
local rails, extractionRails = optimized:FindFirstChild("RailCollision"):GetChildren(), 0
for _, rail in rails do
	if rail:GetAttribute("ExtractionStairRail") then
		extractionRails += 1
		check(rail.CanCollide and rail.CanQuery and rail.Transparency == 1, "Extraction stair rail is solid without duplicating the visible model")
	end
end
check(#rails > 120 and extractionRails == 8, "City includes building handrails plus both rails on all four extraction stairs")
local guards = 0
for _, rail in rails do
    if rail:GetAttribute("UnderRailGuard") then
        guards += 1
        check(rail.CanCollide and rail.Transparency == 1 and rail.Size.Y >= 3.8,
            "Invisible stair-side collision fills the gap below a rail")
    end
end
check(guards >= 8, "Under-rail guards are generated for the extraction stairs and buildings")
local climb = optimized:FindFirstChild("CraneClimbing")
local ladder = climb:FindFirstChild("CraneLadder")
check(ladder:IsA("TrussPart") and ladder.Size.X == 2 and ladder.Size.Z == 2 and ladder.Size.Y % 2 == 0
	and ladder.CanCollide and ladder.CanTouch and ladder.Transparency == 1, "Crane uses a native climbable truss with valid Roblox dimensions")
check(#climb:GetChildren() == 27 and climb:FindFirstChild("CraneTurntable").CanCollide, "Climbers have collision on the crane turntable and boom chords")
local craneTransform = city.Transform(optimized)
for _, face in {Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis} do
    for step = -3, 3 do
        local tangent = face:Cross(Vector3.yAxis)
        local sample = craneTransform(CFrame.new(Vector3.new(-118, 50, 57) + face * 3.09 + tangent * step)).Position
        local covered = false
        for _, truss in climb:GetChildren() do
            if not truss:IsA("TrussPart") then continue end
            local relative = truss.CFrame:PointToObjectSpace(sample)
            if math.abs(relative.X) <= 1.001 and math.abs(relative.Z) <= 1.001 and math.abs(relative.Y) < truss.Size.Y/2 then covered = true end
        end
        check(covered, "Native ladder collision covers the whole crane face, including its corners")
        for _, y in {88, 89, 94.23} do
            local head = craneTransform(CFrame.new(Vector3.new(-118, y, 57) + face * 4.1 + tangent * step)).Position
            local blocked = false
            for _, support in climb:GetChildren() do
                if support:IsA("TrussPart") then continue end
                local p, half = support.CFrame:PointToObjectSpace(head), support.Size/2 + Vector3.new(1, 1, 1)
                if math.abs(p.X)<half.X and math.abs(p.Y)<half.Y and math.abs(p.Z)<half.Z then blocked = true end
            end
            check(not blocked, "Crane supports leave headroom along every ascending mast face")
        end
    end
end
check(climb:FindFirstChild("CraneTopWalkway").CanCollide and climb:FindFirstChild("CraneTopWalkway").Transparency == 1,
    "The crane's existing top has continuous invisible walking support")
local details = optimized:FindFirstChild("CityDetailCollision")
check(#details:GetChildren() == 321 + #modules.CityDetailData.Buildings, "Native detail collision includes all replacement building surfaces")
local towerFloors, towerSteps, towerGuards = 0, 0, 0
for _, part in details:GetChildren() do
    if part:GetAttribute("CityTower") then
        if part.Name:find(" | Floor main room", 1, true) and part:GetAttribute("CityWalkable") then towerFloors += 1 end
        if part.Name:find(" | Stair ", 1, true) and part.CanCollide then towerSteps += 1 end
        if part.Name:lower():find("guard") and part.CanCollide and part.Transparency == 1 then towerGuards += 1 end
    end
end
check(towerFloors == 24 and towerSteps == 480 and towerGuards == 100,
    "All four towers have six usable floors, five switchback flights and protected rail gaps")
local exteriorLights = 0
for _, part in details:GetChildren() do
    local light = part:FindFirstChildOfClass("PointLight")
    if light then
        check(not part.CanCollide and not part.CanQuery and not light.Shadows and light.Brightness > 0,
            "Exterior lights illuminate scenery without collision or costly shadow maps")
        exteriorLights += 1
    end
end
check(exteriorLights == 32, "The exterior boulevard has 32 working light fixtures")
local ball = details:FindFirstChild("WreckingBallCollision")
check(ball.CanCollide and ball.Shape == Enum.PartType.Ball and ball.Transparency == 1,
    "Wrecking ball has round walking collision without an added cable collider")
local removed, stale = modules.CityDetailData.Removed, 0
check(removed["City car body"] and removed["Case reinforced band"] and removed["Player identity fascia"] and removed["Barrier yellow cap"],
    "Repaired city collision excludes orange cars, cache bands and orphaned spawn/road details")
check(removed["Worksite barricade"] and removed["Barricade feet"] and removed["METRO MARKET | Floor cornice"] and removed["CONSTRUCTION 1 closed structure"],
    "Screenshot barricades, grey floor trim and closed tower blocks have no stale collision")
check(not removed["City car body.001"], "Cleanup preserves the requested remaining car colors")
check(removed["Bench seat"] and removed["Bench back"] and removed["Bench leg"] and removed["Bench leg.001"]
    and removed["Bench seat.002"] and removed["Bench leg.005"], "Benches intersecting trees and lamps are removed with their complete collision assemblies")
check(not removed["Bench seat.001"] and not removed["Bench back.001"] and not removed["Bench leg.002"],
    "Unobstructed benches remain in the city")
for _, part in collision:GetChildren() do
    if removed[part.Name] then stale += 1 end
end
check(stale == 0, "Removed props and former solid window walls have no stale collision")
modules.CityCrane.Build(optimized, city.Transform(optimized))
check(#climb:GetChildren() == 27, "Repeated preparation does not duplicate crane geometry")
local scaledClimb = object("Model")
modules.CityCrane.Build(scaledClimb, transform, scale)
local scaledLadder = scaledClimb:FindFirstChild("CraneClimbing"):FindFirstChild("CraneLadder")
check(scaledLadder.Size.X == 2 and scaledLadder.Size.Z == 2 and scaledLadder.Size.Y % 2 == 0 and scaledLadder.Size.Y < ladder.Size.Y,
	"Resizing the city adjusts crane height while keeping valid truss cross-sections")
local glass = modules.BreakableGlass
check(not glass.CanBreakByMotion(18, 0.3, 1/60) and glass.CanBreakByMotion(28, 0.467, 1/60)
	and glass.CanBreakByMotion(58, 0.967, 1/60), "Walking cannot shatter glass; sprinting and slide-jump momentum can")
check(not glass.CanBreakByMotion(500, 20, 1/60) and not glass.CanBreakByMotion(28, 50, 1/60)
	and not glass.CanBreakByMotion(28, 1, 1), "Teleport-sized motion and stale samples cannot shatter remote panes")
check(nativeCount > 1500, "City retains its structural collision after miscellaneous props are removed")
check(city.Prepare(optimized) == collision and #collision:GetChildren() == nativeCount,
	"An already configured city reuses its native collision without duplicating parts")
local visual = registry.FindPart(optimized, definition.Floor)
check(visual.TextureID == "rbxassetid://vertex-palette" and not visual.CanCollide and not visual.CanQuery,
	"Consolidated visual meshes retain their palette and cannot seal hollow interiors or block shots")
for _, name in definition.Exits do
	local landing = registry.FindPart(optimized, name)
	check(landing and landing.CanCollide and landing.CanQuery and landing.Transparency == 1 and landing:GetAttribute("CityWalkable"),
		"Native elevated extraction landing is available: " .. name)
end
local ground = registry.FindPart(optimized, "Arena ground")
local ceiling = registry.FindPart(optimized, "Arena sealed ceiling")
check(ground:GetAttribute("CityWalkable") and not ceiling:GetAttribute("CityWalkable"),
	"City loot uses native walkable surfaces without spawning on the sealed ceiling")
check(not registry.FindPart(optimized, "METRO MARKET | Entry wall Frame 0"):GetAttribute("CityWalkable"),
	"Building walls block bullets without becoming loot placement surfaces")
modules.CityAppearance.Apply(optimized)
check(ground.Transparency == 1 and ground.CanCollide and visual.TextureID == "rbxassetid://vertex-palette",
	"Legacy city styling cannot repaint the optimized palette or expose collision")

local saved = {}
for key, value in arena do saved[key] = value end
local oldApply, oldLighting = modules.ArenaAppearance.Apply, modules.ArenaAppearance.BuildLighting
modules.ArenaAppearance.Apply = function(root) modules.CityAppearance.Apply(root) end
modules.ArenaAppearance.BuildLighting = function() end
arena.Maps, arena.Model = records, nil
arena.Sources, arena.Geometry, arena.Reference = object("Folder"), object("Folder"), object("ObjectValue")
arena.LobbyCenter, arena.LobbyMaxX = Vector3.new(0, 10, 0), 60
local vote = modules.MapVote.new(8)
vote:Start({1, 2, 3, 4}, {"Random", "City1"}, 0)
for voter = 1, 4 do check(vote:Cast(voter, "City1", vote.Revision, 1), "Queued player can vote for the optimized City") end
arena.SelectMap(vote:Result(function(a) return a end))
check(arena.Model == optimized and arena.Definition.Optimized and services.Workspace:GetAttribute("MatchMapOptimized")
	and arena.Reference.Value == optimized, "Winning City vote deploys the optimized source and updates the minimap reference")
check(services.Workspace:GetAttribute("CityGlassVersion") == "SpacedCity", "Active map reports the spaced city export for Studio diagnosis")
check(arena.Center.X - arena.Radius * modules.MapConfig.CityBackdropRadiusFraction >= arena.LobbyMaxX + modules.MapConfig.ArenaGap - .01,
    "Exterior skyline placement preserves the full gap from the lobby")
check(#arena.Spawns == 4 and math.abs(arena.Radius - 160) < 0.01 and arena.Floor == ground,
	"Optimized city provides four player spawns, a 160-stud radius and its native ground")
check(table.find(arena.GroundParams.FilterDescendantsInstances, ground) and not table.find(arena.GroundParams.FilterDescendantsInstances, ceiling),
	"Match loot raycasts target native city collision rather than consolidated visual bounds")
local oldRay = services.Workspace.Raycast
services.Workspace.Raycast = function(_, origin, direction, params)
	local surface = params.FilterDescendantsInstances[1]
	local low, high = modules.MapGeometry.Bounds(surface)
	return {Instance = surface, Position = Vector3.new(surface.Position.X, high.Y, surface.Position.Z), Normal = Vector3.yAxis}
end
local exit = arena.FindExfilPosition()
check(exit and arena.ExfilSurface:GetAttribute("CityCollider") and exit.Y > arena.Center.Y + 10,
	"City extraction resolves to an elevated native landing rather than the merged staircase mesh")
local extractionPad = object("Part"); extractionPad.Parent, extractionPad.CanCollide = optimized, false
arena.ExfilPad = extractionPad
local root = object("Part"); root.Size = Vector3.new(2, 2, 1); root.CFrame = CFrame.new(exit + Vector3.yAxis * 3)
local humanoid = { HipHeight = 2 }
local accepted = 0
for _, surface in collision:GetChildren() do
	if not surface:GetAttribute("CityExtractionFloor") then continue end
	services.Workspace.Raycast = function() return {Instance = surface} end
	if arena.IsAtExfil(root, humanoid) then accepted += 1 end
end
services.Workspace.Raycast = function() return {Instance = ground} end
check(accepted == 68 and not arena.IsAtExfil(root, humanoid), "Extraction accepts the entire ring and rejects the ground below it")
local window = registry.FindPart(optimized, "METRO MARKET | Blue glazing")
check(glass.Break(window, window.Position, Vector3.xAxis) and not window.CanCollide and not window.CanQuery and window.Transparency == 1,
	"A server impact opens the pane for every player and removes its bullet collision")
check(not glass.Break(window, window.Position, Vector3.xAxis), "A broken pane cannot shatter twice")
for _, stripe in window:FindFirstChild("GlassEtching"):GetChildren() do check(stripe.Transparency == 1, "Shattering a pane hides its visible etching") end
glass.Reset(optimized)
check(window.CanCollide and window.CanQuery and not window:GetAttribute("Broken"), "Starting a new city raid restores broken windows")
for _, stripe in window:FindFirstChild("GlassEtching"):GetChildren() do
    check(stripe.Transparency < 1 and not stripe.CanCollide and not stripe.CanQuery, "Restored glass markings are visible without adding shot obstacles")
end
local oldPlayers, oldBlockcast = services.Players.GetPlayers, services.Workspace.Blockcast
local walker = player(8711); walker:SetAttribute("InRound", true)
local character = object("Model"); walker.Character = character
local motionRoot = object("Part"); motionRoot.Name, motionRoot.Parent = "HumanoidRootPart", character
motionRoot.Size, motionRoot.CFrame = Vector3.new(2, 2, 1), CFrame.new(window.Position - Vector3.xAxis * 3)
local body = object("Humanoid"); body.Health, body.Parent = 150, character
local casts = 0
services.Players.GetPlayers = function() return {walker} end
services.Workspace.Blockcast = function() casts += 1; return {Instance = window, Position = window.Position} end
motionRoot.AssemblyLinearVelocity = Vector3.xAxis * 18
glass.Update(1/60)
motionRoot.CFrame += Vector3.xAxis * 0.9 -- A batched network position update at walking speed.
glass.Update(1/60)
check(casts == 0 and not window:GetAttribute("Broken"), "Batched walking replication cannot masquerade as sprint-speed glass impact")
motionRoot.AssemblyLinearVelocity = Vector3.xAxis * 28
motionRoot.CFrame += Vector3.xAxis * 0.47
glass.Update(1/60)
check(casts == 1 and window:GetAttribute("Broken"), "Server movement sweep breaks the first pane when physical velocity reaches sprint speed")
glass.Reset(optimized)
now += 1
motionRoot.AssemblyLinearVelocity = Vector3.xAxis * 18
check(not glass.Request(walker, window), "Glass requests cannot break panes at walking speed")
now += 1
motionRoot.AssemblyLinearVelocity = Vector3.xAxis * 28
services.Workspace.Blockcast = function() return {Instance = ground, Position = ground.Position} end
check(not glass.Request(walker, window), "An intervening solid wall blocks a requested glass break")
now += 1
services.Workspace.Blockcast = function() return {Instance = window, Position = window.Position} end
check(glass.Request(walker, window) and window:GetAttribute("Broken"), "Server accepts a nearby first-obstacle glass impact at sprint speed")
glass.Reset(optimized)
local requested = 0
local prediction = modules.GlassController.new(walker, {FireServer = function(_, part) if part == window then requested += 1 end end})
local beforeVelocity = motionRoot.AssemblyLinearVelocity
prediction:Step()
check(requested == 1 and not window.CanCollide and window.Transparency == 1 and not window:GetAttribute("Broken"),
    "Client predicts the glass collision before physics without claiming a server break")
check((motionRoot.AssemblyLinearVelocity-beforeVelocity).Magnitude == 0, "Passing through predicted glass preserves momentum without injecting speed")
prediction:Resolve(window, false)
check(window.CanCollide and window.Transparency == modules.GlassConfig.Transparency, "Rejected glass prediction restores collision and visibility")
now += 1
prediction:Step()
now += modules.GlassConfig.PredictionTimeout + 0.01
motionRoot.AssemblyLinearVelocity = Vector3.xAxis * 18
prediction:Step()
check(window.CanCollide and not next(prediction.Pending), "Unacknowledged glass predictions expire and restore the pane")
now += 1
prediction:Step()
check(requested == 2 and window.CanCollide, "Walking never disables local glass collision")
motionRoot.AssemblyLinearVelocity = Vector3.xAxis * 28
prediction:Step()
glass.Break(window, window.Position, Vector3.xAxis)
prediction:Step()
check(not next(prediction.Pending) and not window.CanCollide, "Authoritative break completes prediction without restoring a shattered pane")
glass.Reset(optimized)
services.Players.GetPlayers, services.Workspace.Blockcast = oldPlayers, oldBlockcast
-- The harness's CFrame.Angles only handles yaw. Represent the two horizontal
-- cylinder bounds explicitly, then intersect the authored native boxes.
ground.Size, ground.CFrame = Vector3.new(320, 4, 320), CFrame.new(ground.Position)
ceiling.Size, ceiling.CFrame = Vector3.new(317.4, 0.45, 317.4), CFrame.new(ceiling.Position)
local solids = {}
for _, p in optimized:GetDescendants() do if p:IsA("BasePart") and p.CanCollide then table.insert(solids, p) end end
services.Workspace.Raycast = function(_, origin, direction, params)
	local nearest, result = 1, nil
	for _, p in (params == arena.GroundParams and params.FilterDescendantsInstances or solids) do
		local o, d, half = p.CFrame:PointToObjectSpace(origin), p.CFrame:VectorToObjectSpace(direction), p.Size / 2
		local enter, leave, normal = 0, nearest, Vector3.yAxis
		for _, axis in {Vector3.xAxis, Vector3.yAxis, Vector3.zAxis} do
			local x, v, h = o:Dot(axis), d:Dot(axis), half:Dot(axis)
			if math.abs(v) < 0.00001 then
				if math.abs(x) > h then leave = -1; break end
			else
				local first, last = (-h - x) / v, (h - x) / v
				local n = -axis
				if first > last then first, last, n = last, first, axis end
				if first > enter then enter, normal = first, n end
				leave = math.min(leave, last)
			end
		end
		if enter <= leave and enter >= 0 and enter < nearest then
			nearest = enter
			result = {Instance = p, Position = origin + direction * enter, Normal = p.CFrame:VectorToWorldSpace(normal), Distance = direction.Magnitude * enter}
		end
	end
	return result
end
local occupied, indoor, outdoor = {}, 0, 0
for index = 1, 20 do
	local position = modules.CityLoot.Position(arena, occupied, index <= 16)
	if position then
		table.insert(occupied, position)
		if index <= 16 then indoor += 1 else outdoor += 1 end
	end
end
check(indoor == 16 and outdoor == 4, "Actual city collision supports 16 clear indoor chest sites and four clear outdoor sites")
services.Workspace.Raycast = oldRay
modules.ArenaAppearance.Apply, modules.ArenaAppearance.BuildLighting = oldApply, oldLighting
for key in arena do if saved[key] == nil then arena[key] = nil end end
for key, value in saved do arena[key] = value end
