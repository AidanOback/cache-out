local registry, geometry = modules.MapRegistry, modules.MapGeometry
local transform, scale = CFrame.new(730, 48, -120) * CFrame.Angles(0, 0.71, 0), 1.5
local lobby2 = importLobby2(transform, scale)
local workspace = services.Workspace
for _, child in workspace:GetChildren() do child.Parent = nil end
lobby2.Parent = workspace
castleRecord.Model.Parent = workspace
local function part(parent, name, position, size)
	local p = object("Part")
	p.Name, p.Size, p.CFrame, p.Parent = name, size, CFrame.new(position), parent
	p.Shape = Enum.PartType.Block
	return p
end
local legacy = object("Model"); legacy.Name, legacy.Parent = "CacheOut_Lobby", workspace
for _, name in { "Social_PlatformInlay", "Central_OriginalPlatform", "RaidGate_Focus_Lens" } do
	part(legacy, name, Vector3.zero, Vector3.one)
end
check(registry.FindLobby(workspace, modules.MapConfig.Lobby2) == lobby2,
	"Lobby2 discovery includes all nested rooms and the range hallway")
local straySpawn = object("SpawnLocation"); straySpawn.Name, straySpawn.Parent, straySpawn.Enabled = "ImportedMapSpawn", workspace, true
straySpawn.CFrame, straySpawn.Size = CFrame.new(10000,0,10000), Vector3.one
local oldGetPlayers = services.Players.GetPlayers
local newcomer, newcomerRoot = raidPlayer(123456)
newcomer.CharacterAdded = signal()
newcomer:SetAttribute("InRound", false); newcomer:SetAttribute("InShootingRange", false)
newcomer.Character:PivotTo(straySpawn.CFrame)
services.Players.GetPlayers = function() return {newcomer} end
do
	local originalPrepare = modules.ImportedMapPreparation.PrepareImports
	local originalPlayerAdded = services.Players.PlayerAdded
	services.Players.PlayerAdded = signal()
	modules.ImportedMapPreparation.PrepareImports = function() coroutine.yield("Pompeii asset loading") end
	local initializing = coroutine.create(modules.ArenaService.Initialize)
	local ok, state = coroutine.resume(initializing)
	check(ok and state == "Pompeii asset loading" and coroutine.status(initializing) == "suspended",
		"Lobby initialization can be inspected while Pompeii mesh preparation is suspended")
	local spawning = modules.ArenaService
	check(straySpawn.Enabled == false and newcomer.RespawnLocation == spawning.GetLobbySpawn(newcomer)
		and (newcomerRoot.Position-spawning.GetLobbyCFrame(newcomer).Position).Magnitude<.001,
		"Existing players are placed in the lobby before the first Pompeii asset wait")
	newcomer.Character:PivotTo(straySpawn.CFrame)
	newcomer.CharacterAdded:Fire(newcomer.Character)
	check((newcomerRoot.Position-spawning.GetLobbyCFrame(newcomer).Position).Magnitude<.001,
		"Resetting during Pompeii loading uses the lobby immediately")
	local joining, joiningRoot = raidPlayer(123457)
	joining.CharacterAdded = signal()
	joining:SetAttribute("InRound", false); joining:SetAttribute("InShootingRange", false)
	joining.Character:PivotTo(straySpawn.CFrame)
	services.Players.PlayerAdded:Fire(joining)
	check(joining.RespawnLocation == spawning.GetLobbySpawn(joining)
		and (joiningRoot.Position-spawning.GetLobbyCFrame(joining).Position).Magnitude<.001,
		"Players joining during Pompeii loading get the lobby respawn and placement handlers")
	joining:SetAttribute("InShootingRange", true)
	joining.Character:PivotTo(straySpawn.CFrame)
	joining.CharacterAdded:Fire(joining.Character)
	check((joiningRoot.Position-straySpawn.Position).Magnitude<.001,
		"Early lobby handlers preserve shooting-range players")
	modules.ImportedMapPreparation.PrepareImports = originalPrepare
	local completed, failure = coroutine.resume(initializing)
	check(completed and coroutine.status(initializing) == "dead", "Arena startup finishes after delayed map preparation: " .. tostring(failure))
	services.Players.PlayerAdded = originalPlayerAdded
end
local arena = modules.ArenaService
check(straySpawn.Enabled == false and newcomer.RespawnLocation == arena.GetLobbySpawn(newcomer)
    and (newcomerRoot.Position-arena.GetLobbyCFrame(newcomer).Position).Magnitude<.001,
    "Joining before map setup finishes moves the character off an imported spawn pad into the lobby")
newcomer.Character:PivotTo(straySpawn.CFrame)
newcomer.CharacterAdded:Fire(newcomer.Character)
check((newcomerRoot.Position-arena.GetLobbyCFrame(newcomer).Position).Magnitude<.001,
    "Subsequent characters also spawn in the lobby")
newcomer:SetAttribute("InRound", true); newcomer.Character:PivotTo(straySpawn.CFrame)
newcomer.CharacterAdded:Fire(newcomer.Character)
check((newcomerRoot.Position-straySpawn.Position).Magnitude<.001, "Lobby spawn recovery does not pull an active raider out of the map")
services.Players.GetPlayers = oldGetPlayers
check(arena.LobbyModel == lobby2 and legacy.Parent == services.ServerStorage and workspace.LobbyName == "CacheOut_Lobby2",
	"The new lobby becomes active and the old lobby leaves Workspace")
check(arena.StartPad == registry.FindPart(lobby2, "QueuePad_02") and arena.StartPad.CanTouch
	and not arena.World:FindFirstChild("StartMatch"), "Lobby2 queue reuses its authored pad without an overlapping floor")
local arrival = registry.FindPart(lobby2, "Arrival_Floor")
check((arena.LobbyCenter - (arrival.Position + Vector3.yAxis * (arrival.Size.Y / 2 + 4))).Magnitude < 0.001
	and arena.LobbyCFrame.LookVector:Dot(transform.LookVector) > 0.999,
	"Lobby2 spawn follows the moved, scaled arrival floor and faces the queue")
local floor = registry.FindPart(lobby2, "MainHub_Floor")
check(floor.Material == Enum.Material.Concrete and floor.CanCollide,
	"New lobby floors use the textured concrete material and retain collision")
local lights, cyan, violet = 0, false, false
for _, p in lobby2:GetDescendants() do
	if p:IsA("SurfaceLight") then
		lights += 1
		cyan = cyan or p.Color == modules.LightingPresets.Practical.Neutral
		violet = violet or p.Face == Enum.NormalId.Bottom
		assert(not p.Shadows and p.Brightness > 0)
	end
end
check(lights >= 20 and cyan and violet, "Arrival, rooms and hallway receive neutral downward practical lighting")
modules.ArenaAppearance.Apply(lobby2, "Lobby", scale)
local lightCount = 0
for _, p in lobby2:GetDescendants() do if p:IsA("SurfaceLight") then lightCount += 1 end end
check(lightCount == lights, "Reapplying lobby styling cannot stack duplicate lights")

local boxes, fighting = {}, 0
for _, p in lobby2:GetDescendants() do
	if not p:IsA("Part") or p.Shape ~= Enum.PartType.Block or p.Transparency >= 1 then continue end
	local right = transform:PointToObjectSpace(p.Position + p.CFrame.RightVector) - transform:PointToObjectSpace(p.Position)
	local up = transform:PointToObjectSpace(p.Position + p.CFrame.UpVector) - transform:PointToObjectSpace(p.Position)
	if math.max(math.abs(right.X), math.abs(right.Y), math.abs(right.Z)) < 0.9999
		or math.max(math.abs(up.X), math.abs(up.Y), math.abs(up.Z)) < 0.9999 then continue end
	local low, high = geometry.Bounds(p, transform)
	for _, box in boxes do
		local overlap = true
		for _, axis in {"X", "Y", "Z"} do
			if math.min(high[axis], box.High[axis]) - math.max(low[axis], box.Low[axis]) < 0.001 * scale then overlap = false end
		end
		if overlap then
			for _, axis in {"X", "Y", "Z"} do
				if math.abs(high[axis] - box.High[axis]) < 0.0001 or math.abs(low[axis] - box.Low[axis]) < 0.0001 then
					fighting += 1
					if fighting < 5 then print("Fighting faces: " .. p.Name .. " / " .. box.Part.Name) end
					break
				end
			end
		end
	end
	table.insert(boxes, {Part = p, Low = low, High = high})
end
check(fighting == 0, "Full native lobby has no overlapping coplanar block faces after cleanup")
local routes = {
	{Vector3.new(0, 3, 66), Vector3.new(0, 3, -82)},
	{Vector3.new(0, 3, 60), Vector3.new(52, 3, 60)},
	{Vector3.new(52, 3, 60), Vector3.new(52, 3, -160)},
}
local pathsClear = true
for _, route in routes do
	local steps = math.ceil((route[2] - route[1]).Magnitude / 2)
	for step = 0, steps do
		local center = route[1]:Lerp(route[2], step / steps) * scale
		for _, box in boxes do
			if box.Part.CanCollide and box.Low.X < center.X + 2 and box.High.X > center.X - 2
				and box.Low.Z < center.Z + 2 and box.High.Z > center.Z - 2
				and box.Low.Y < center.Y + 3 and box.High.Y > center.Y - 3 then pathsClear = false end
		end
	end
end
check(pathsClear, "Surface cleanup preserves avatar clearance from arrival to queue and through the entire range hallway")

local range = object("Model"); range.Name, range.Parent = "CacheOut_ShootingRange", workspace
local rangeScale = 0.25
local rangeTransform = CFrame.new(-200, 95, 820) * CFrame.Angles(0, -0.4, 0)
local function rangePart(name, position, size)
	local p = part(range, name, position, size * rangeScale)
	p.CFrame = rangeTransform * CFrame.new(position * rangeScale)
	return p
end
rangePart("Foundation_0_0", Vector3.new(-300, -1, 420), Vector3.new(120, 2, 140))
rangePart("Foundation_0_6", Vector3.new(-300, -1, -420), Vector3.new(120, 2, 140))
rangePart("Foundation_5_6", Vector3.new(300, -1, -420), Vector3.new(120, 2, 140))
local wall = rangePart("OuterEndWall_-492", Vector3.new(0, 35, 492), Vector3.new(720, 70, 4))
local welcome = rangePart("WelcomeBoard_Frame", Vector3.new(0, 12, 463), Vector3.new(53, 21, 1))
local display = modules.ShootingRangeDisplay
local originalLayout = display.Layout(range)
local rangeTemplate = range:Clone()
modules.ShootingRangeAppearance.Apply(range, originalLayout.Scale)
check(modules.RangeConnection.Build(range, originalLayout, arena), "Hallway physically connects to a separately scaled and rotated range")
local layout = display.Layout(range)
local hallway = registry.FindPart(lobby2, "RangeWalkway_Floor")
local _, top = geometry.Bounds(hallway)
local endPoint = Vector3.new(hallway.Position.X, top.Y, hallway.Position.Z)
	+ transform.LookVector * geometry.Span(hallway, transform.LookVector) / 2
check((layout.Frame:PointToWorldSpace(Vector3.new(0, 0, 494 * rangeScale)) - endPoint).Magnitude < 0.001,
	"The range outside face meets the hallway end with matching floor height and yaw")
check(wall.Transparency == 1 and not wall.CanCollide and not wall.CanQuery,
	"The old solid range wall cannot render across or collide with the doorway")
local closure = registry.FindPart(range, "EntranceUpperClosure")
local closureLow, closureHigh = geometry.Bounds(closure, layout.Frame)
local roofLow = geometry.Bounds(registry.FindPart(lobby2, "RangeWalkwayRoof"))
check(math.abs(closureLow.Y - 70 * rangeScale) < 0.001 and math.abs(closureHigh.Y - (roofLow.Y - top.Y)) < 0.001,
	"A shorter range ceiling gets a solid upper transition instead of a gap above the hallway entrance")
local threshold = registry.FindPart(range, "EntranceThreshold")
local low, high = geometry.Bounds(threshold, layout.Frame)
check(math.abs(low.Z - 490 * rangeScale) < 0.001 and math.abs(high.Z - 494 * rangeScale) < 0.001
	and math.abs(high.Y) < 0.001, "Threshold fills exactly the floor gap without overlapping the hallway or range foundation")
check(layout.Frame:PointToObjectSpace(welcome.Position).X > threshold.Size.X / 2 + welcome.Size.X / 2,
	"The welcome board moves beside the entrance and leaves the walking route clear")
local entrance = range:FindFirstChild("LobbyRangeConnection")
local clear = true
for _, p in entrance:GetDescendants() do
	if p:IsA("BasePart") and p.CanCollide then
		local lo, hi = geometry.Bounds(p, layout.Frame)
		if lo.X < 2 and hi.X > -2 and lo.Y < 6 and hi.Y > 0.2 then clear = false end
	end
end
check(clear, "Doorway retains at least four studs of width and six studs of avatar headroom")

local practice = modules.ShootingRangeService
range.Parent = nil
rangeTemplate.Parent = workspace
local buildWeapon = modules.WeaponModels.Build
modules.WeaponModels.Build = function() return nil end
check(not practice.Initialize(arena, function() end, function() end, function() end),
    "The legacy range cannot initialize when the new four-floor model is missing")
modules.WeaponModels.Build = buildWeapon
practice.Layout, practice.LobbyPad, practice.ReturnPad = layout, nil, nil
practice.LeaveQueue, practice.Push = function() end, function() end
local visitor = player(9991)
local character = object("Model"); visitor.Character = character
local root = part(character, "HumanoidRootPart", endPoint + transform.LookVector * 4 + Vector3.yAxis * 3, Vector3.new(2,2,1))
local body = object("Humanoid"); body.Health, body.Parent = 150, character
modules.InventoryStore.SetupPlayer(visitor)
services.Players.GetPlayers = function() return {visitor} end
practice.Tick(now)
check(visitor:GetAttribute("InShootingRange") == true, "Walking through the hallway entrance enables practice without a teleport pad")
root.CFrame = CFrame.new(endPoint - transform.LookVector * 4 + Vector3.yAxis * 3)
practice.Tick(now + 1)
check(visitor:GetAttribute("InShootingRange") == false, "Walking back into the lobby clears practice mode and its equipment")
services.Players.GetPlayers = function() return {} end

-- A clean Rojo sync can supply the new lobby even when only the old one was imported.
local template = importLobby2(CFrame.new(), 1)
template.Name = modules.MapConfig.Lobby2.TemplateName
local oldFindTemplate = services.ServerStorage.FindFirstChild
services.ServerStorage.FindFirstChild = function(_, name) return name == template.Name and template or nil end
local meshRoot = object("Model")
local function imported(name, position, size)
	local p = object("MeshPart")
	p.Name, p.CFrame, p.Size, p.TextureID, p.Parent = name, CFrame.new(position), size, "imported-clay", meshRoot
	return p
end
imported("Arrival_Floor", Vector3.new(0, -0.65, 66), Vector3.new(84,1.3,36))
local importedFloor = imported("MainHub_Floor", Vector3.new(0,-0.65,0), Vector3.new(84,1.3,96))
local trim1 = imported("QueuePadBorder", Vector3.new(1,1,1), Vector3.new(2,0.1,2))
local trim2 = imported("QueuePadBorder.001", Vector3.new(1,1,1), Vector3.new(2,0.1,2))
modules.Lobby2Appearance.Apply(meshRoot, 1)
check(importedFloor.Material == Enum.Material.Concrete and importedFloor.TextureID == ""
	and trim2:GetAttribute("LobbySurfaceSeparated") and not trim1.CanCollide and not trim2.CanCollide,
	"FBX lobby imports reuse the native box and collision references for materials and surface cleanup")
arena.SelectMap()
lobby2.Parent, legacy.Parent = nil, workspace
arena.Initialize()
check(arena.LobbyModel ~= template and arena.LobbyModel.Name == "CacheOut_Lobby2"
	and registry.FindPart(arena.LobbyModel, "RangeWalkway_Floor") ~= nil and legacy.Parent == services.ServerStorage,
	"The Rojo native template creates a complete lobby automatically and retires the old import")
services.ServerStorage.FindFirstChild = oldFindTemplate
