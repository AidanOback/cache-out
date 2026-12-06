local data, backrooms = modules.BackroomsRuntimeData, modules.BackroomsMap
local prepare, registry, arena = modules.ImportedMapPreparation, modules.MapRegistry, modules.ArenaService
local world = services.Workspace
local savedMaps,savedRay=arena.Maps,world.Raycast
local definition
for _, entry in modules.MapConfig.Maps do if entry.Id == "Backrooms" then definition = entry end end
check(definition and definition.PreserveAppearance, "Backrooms is registered without recoloring the imported map")
local fullRows, fullLights = data.Boxes, data.Lights
data.Boxes, data.Lights = {}, {}
for _, row in fullRows do
	if row[1] == definition.Floor or row[1] == definition.ExitSupport then table.insert(data.Boxes,row) end
end
local function mesh(parent,name,position,size)
	local p=Instance.new("MeshPart");p.Name=name;p.CFrame=CFrame.new(Vector3.new(table.unpack(position)));p.Size=Vector3.new(table.unpack(size));p.Parent=parent
	return p
end
local function record(map)
	for _, r in registry.Discover(world) do if r.Model==map then return r end end
end
for _, optimized in {false,true} do
	local map=Instance.new("Model");map.Name=optimized and "Imported optimized Backrooms" or "Imported original Backrooms";map.Parent=world
	local geometry=Instance.new("Model");geometry.Name="Geometry";geometry.Parent=map
	local nodes={}
	if optimized then
		for _, row in data.OptimizedChunks do nodes[row.name]=mesh(geometry,row.name,row.center,row.size) end
	else
		for _, row in data.OriginalAnchors do nodes[row.Name]=mesh(geometry,row.Name,row.Position,row.Size) end
		for _, name in data.OriginalRequired do if not nodes[name] then nodes[name]=mesh(geometry,name,{20,-.35,20},{12,.7,12}) end end
	end
	local transform=CFrame.new(340,60,-250)*CFrame.Angles(0,.45,0)
	for _, p in nodes do p.CFrame=transform*CFrame.new(p.Position*1.5);p.Size*=1.5 end
	check(not record(geometry), "Backrooms import is not offered before markers and collision are ready")
	backrooms.PrepareImports(world,prepare.Prepare)
	local root=geometry:GetAttribute("ImportedMapPrepared") and geometry or map
	check(root:GetAttribute("ImportedMapPrepared") and record(root), "Backrooms edition prepares and is discoverable: "..tostring(optimized).." "..tostring(root:GetAttribute("ImportedMapPreparationError")))
	local folder=root:FindFirstChild(definition.CollisionFolder)
	check(folder and #folder:GetChildren()==2, "Backrooms builds fitted native floor and extraction support")
	check(root.ModelStreamingMode == Enum.ModelStreamingMode.Nonatomic,
		"The imported map cannot force the entire Backrooms into an atomic streaming group")
	local previousPreviews = services.ReplicatedStorage.FindFirstChild
	services.ReplicatedStorage.FindFirstChild = function() return nil end
	modules.MapPreviewService.Build({{Model=root,Definition=definition}})
	services.ReplicatedStorage.FindFirstChild = previousPreviews
	local preview
	for _, instance in objects do if instance.Name == "MapPreviews" and not instance.Destroyed then preview = instance end end
	local card = preview and preview:FindFirstChild("Backrooms")
	check(card and #card:GetChildren()>0 and #card:GetChildren()<=48,
		"Backrooms voting has a bounded primitive preview")
	for _, p in card:GetChildren() do
		check(p:IsA("Part") and not p:IsA("MeshPart") and p.Transparency == 0 and not p.CanCollide,
			"Backrooms vote preview requires no detailed map mesh or hidden collision geometry")
	end
	preview:Destroy()
	local floor = registry.FindPart(root, definition.Floor)
	local minimap = modules.RoundController.CopyMapPart(floor, true)
	check(minimap and minimap:IsA("Part") and minimap.Transparency==0 and minimap.Size==floor.Size and minimap.CFrame==floor.CFrame,
		"Backrooms minimap draws a visible primitive at the collision floor's exact transform")
	check(modules.RoundController.CopyMapPart(next(nodes) and nodes[next(nodes)], true)==nil,
		"Backrooms minimap never duplicates a detailed visual mesh")
	minimap:Destroy()
	for _, name in definition.Spawns do
		local p=registry.FindPart(root,name)
		check(p and p.Transparency==1 and not p.CanCollide and not p:IsA("SpawnLocation"), "Backrooms creates raid-only marker "..name)
	end
	local objective=registry.FindPart(root,definition.Objective)
	local support=registry.FindPart(root,definition.ExitSupport)
	check(math.abs((support.Position-objective.Position).Y-12.01)<.001, "Dispatch extraction support stays upstairs above the central item")
	for _, p in nodes do check(not p.CanCollide and not p.CanQuery, "Backrooms visual bounds cannot obstruct movement or weapon rays") end
	backrooms.PrepareImports(world,prepare.Prepare)
	check(root:FindFirstChild(definition.CollisionFolder)==folder, "Backrooms preparation reuses complete collision on repeated startup")
	local broken=optimized and nodes[data.OptimizedCalibration[3].name] or nodes[data.OriginalAnchors[3].Name]
	broken.CFrame+=Vector3.new(1,0,0)
	backrooms.PrepareImports(world,prepare.Prepare)
	check(root:GetAttribute("ImportedMapPreparationFailed") and not record(root), "Misaligned Backrooms import is rejected before entering the vote")
	broken.CFrame-=Vector3.new(1,0,0)
	backrooms.PrepareImports(world,prepare.Prepare)
	check(record(root)~=nil, "Corrected Backrooms import returns to the map pool")
	local ready=record(root)
	arena.Maps={ready};arena.SelectMap("Backrooms")
	check(#arena.Spawns==4 and arena.Definition.Id=="Backrooms", "Backrooms selection deploys all four raid spawns")
	check(math.abs(arena.Radius-500)<.001, "Backrooms gameplay bounds cover the expanded wings")
	arena.FindExfilPosition()
	support=registry.FindPart(root,definition.ExitSupport)
	check(arena.ExfilSupport==support and arena.ObjectivePosition.Y<support.Position.Y, "Backrooms routes the central collectible to upstairs Dispatch")
	arena.ExfilPad=object("Part");arena.ExfilPad.Parent=arena.Geometry
	local playerRoot={Parent=object("Model"),Position=support.Position+Vector3.yAxis*4,Size=Vector3.new(2,2,1)}
	world.Raycast=function() return {Instance=support} end
	check(arena.IsAtExfil(playerRoot,{HipHeight=2}), "Backrooms server accepts standing on Dispatch extraction floor")
	world.Raycast=function() return {Instance=registry.FindPart(root,definition.Floor)} end
	check(not arena.IsAtExfil(playerRoot,{HipHeight=2}), "Backrooms server rejects extraction from the lower floor")
	local vote=modules.MapVote.new(8);vote:Start({1},{"Random","Backrooms"},0)
	check(vote:Cast(1,"Backrooms",vote.Revision,1) and vote:Result(function() return 1 end)=="Backrooms", "Backrooms is accepted by the existing server vote")
	map:Destroy()
end
data.Boxes,data.Lights=fullRows,fullLights
arena.Maps,world.Raycast=savedMaps,savedRay
