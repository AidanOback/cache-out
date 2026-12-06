local lighting, presets = services.Lighting, modules.LightingPresets
local oldSky, oldSky2 = object("Sky"), object("Sky")
oldSky.Parent, oldSky2.Parent = lighting, lighting
local oldEffect = object("ColorCorrectionEffect"); oldEffect.Parent, oldEffect.Enabled = lighting, true
for _, id in presets.Order do
	check(modules.EnvironmentLighting.Apply(id) and lighting:GetAttribute("SkyPreset") == id
		and lighting.ClockTime == presets.Presets[id].Time, "Sky preset can be selected directly: " .. id)
	local skyCount, atmosphereCount = 0, 0
	for _, child in lighting:GetChildren() do
		if child:IsA("Sky") then skyCount += 1 end
		if child:IsA("Atmosphere") then atmosphereCount += 1 end
	end
	check(skyCount == 1 and atmosphereCount == 1 and not oldEffect.Enabled and lighting.GlobalShadows
		and lighting.Ambient == presets.Base.Ambient and lighting.EnvironmentDiffuseScale > 0 and lighting.EnvironmentSpecularScale > 0 and lighting.Brightness == presets.Presets[id].SunBrightness and lighting.ExposureCompensation == 0,
		"Preset keeps a single sky/atmosphere and the selected solar time and brightness: " .. id)
end
local selected = lighting:GetAttribute("SkyPreset")
check(not modules.EnvironmentLighting.Apply("invalid") and lighting:GetAttribute("SkyPreset") == selected,
	"Unknown lighting presets cannot change the current environment")
modules.EnvironmentLighting.Apply("Nebula")
local nebulaSky = lighting:FindFirstChildOfClass("Sky")
check(nebulaSky.SkyboxBk == presets.Presets.Nebula.Sky.SkyboxBk and nebulaSky.SkyboxUp ~= presets.Presets.Clear.Sky.SkyboxUp
	and not nebulaSky.CelestialBodiesShown and lighting:FindFirstChildOfClass("Atmosphere").Density == 0,
	"Nebula uses its galaxy cubemap without atmospheric washout or a daytime sun")

local avatar = object("Model")
local skin = object("Part"); skin.Color, skin.Material, skin.Reflectance, skin.Parent = {}, Enum.Material.SmoothPlastic, 0.8, avatar
skin.CurrentPhysicalProperties = {Density = 0.7, Friction = 0.5}
local skinColor, skinPhysics = skin.Color, skin.CurrentPhysicalProperties
modules.CharacterAppearance.Apply(skin)
check(skin.Material == Enum.Material.SmoothPlastic and skin.Reflectance == 0 and skin.Color == skinColor
	and skin.CurrentPhysicalProperties == skinPhysics and skin.CanCollide and skin.CanQuery,
	"Character finish retains native material, color, collision and physical properties")
local accessory = object("MeshPart"); accessory.Parent, accessory.Color = avatar, {R = 0.8, G = 0.6, B = 0.4}
accessory.TextureID = "old-texture"
local pbr = object("SurfaceAppearance"); pbr.ColorMap, pbr.Color, pbr.Parent = "accessory-albedo", {R = 0.5, G = 1, B = 1}, accessory
modules.CharacterAppearance.Apply(accessory)
check(not pbr.Destroyed and pbr.Parent == accessory and accessory.TextureID == "old-texture" and accessory.Color.R == 0.8
	and accessory.Reflectance == 0,
	"Lighting correction preserves accessory PBR maps, texture and tint")
local shirt = object("Shirt"); shirt.ShirtTemplate, shirt.Parent = "original-clothing", avatar
modules.CharacterAppearance.Apply(shirt)
check(shirt.Parent == avatar and shirt.ShirtTemplate == "original-clothing", "Character glare treatment preserves classic clothing")

local fixture = object("PointLight")
fixture.Brightness, fixture.Range, fixture.Shadows = 8, 60, true
modules.EnvironmentLighting.ConfigureLight(fixture)
check(fixture.Brightness == presets.Fixtures.MaxBrightness and fixture.Range == presets.Fixtures.MaxRange and fixture.Shadows,
	"Imported lights retain shadows while brightness and range stay bounded")
check(presets.Base.Ambient[1] >= 120 and presets.Base.Brightness > 1 and presets.Base.ExposureCompensation == 0,
	"Rooms have a readable ambient floor without positive exposure")
local facility = object("Folder")
local floor = object("MeshPart")
floor.Name, floor.Parent, floor.TextureID = "Foundation_0_0", facility, "old-checker"
floor.CurrentPhysicalProperties = {Friction = 0.5}
local physics = floor.CurrentPhysicalProperties
local surface = object("SurfaceAppearance"); surface.Parent = floor
local text = object("Part"); text.Name, text.Parent = "MainIdentity_Text", facility
modules.ShootingRangeAppearance.Apply(facility)
check(floor.Material == Enum.Material.Concrete and floor.TextureID == "" and surface.Destroyed
	and floor.CurrentPhysicalProperties == physics, "Range concrete replaces old checker/PBR layers while preserving floor physics")
check(not text.CanCollide and not text.CanQuery, "Authored range lettering remains noncolliding and cannot obstruct shots")

local models = object("Folder"); models.Parent = facility
local model = object("Model"); model.Parent = models
local part = object("Part"); part.CFrame, part.Color, part.Parent = CFrame.new(), Color3.fromRGB(150, 160, 160), model
local targets = modules.RangeTargets
local state = targets.Register(model, {part}, 150, true)
local registeredAt = now
targets.MarkHit(model, {Position = Vector3.new(0.3, 0.2, -0.5), Normal = Vector3.new(0, 0, -1)})
local mark = next(state.Marks)
check(mark and not mark.CanQuery and not mark.CanCollide and math.abs(mark.Position.X - 0.3) < 0.001,
	"Bullet mark uses the server hit position and cannot intercept later shots")
state.Body:TakeDamage(150)
check(state.Broken and not model:GetAttribute("TargetActive") and part.Transparency == 1 and not part.CanQuery
	and mark.Transparency == 1, "A killed dummy breaks and temporarily stops receiving hits, including its bullet marks")
now = registeredAt + 0.499; runDelayed()
check(state.Broken, "Targets stay broken until the 0.5-second respawn boundary")
now = registeredAt + 0.5; runDelayed()
check(not state.Broken and state.Body.Health == 150 and part.Transparency == 0 and part.CanQuery and mark.Transparency == 0,
	"Dummy respawns with full health after exactly 0.5 seconds and restores unexpired marks")
now = registeredAt + 4.999; runDelayed()
check(mark.Parent == model, "Bullet marks remain until five seconds after the shot")
now = registeredAt + 5; runDelayed()
check(mark.Destroyed and next(state.Marks) == nil, "Bullet marks disappear at five seconds even if their target has respawned")

local board = object("Model"); board.Parent = models
local face = object("Part"); face.CFrame, face.Color, face.Parent = CFrame.new(), part.Color, board
local boardState = targets.Register(board, {face}, modules.ShootingRangeConfig.TargetHealth, false)
boardState.Body:TakeDamage(30)
check(boardState.Body.Health == 45 and not boardState.Broken, "Breakable boards take partial damage through a real Humanoid")
boardState.Body:TakeDamage(45)
now += 0.5; runDelayed()
check(boardState.Body.Health == 75 and not boardState.Broken, "Broken boards use the same half-second respawn as dummies")

-- Exercise registration using every authored target name from the actual import.
local imported = object("Folder"); imported.Parent = facility
for name in modules.ShootingRangeAppearanceConfig.Materials do
	if name:find("Target") then
		local mesh = object("Part")
		mesh.Name, mesh.CFrame, mesh.Size, mesh.Color, mesh.Parent = name, CFrame.new(30, 5, 30), Vector3.new(2, 3, 0.3), part.Color, imported
	end
end
targets.Build(imported, {Frame = CFrame.new(), Width = 1, Depth = 1}, models)
local boards, dummies, movingBoards, movingBots = 0, 0, 0, 0
local bands = {}
for target, targetState in targets.States do
	if target:GetAttribute("AuthoredRangeTarget") and target:IsDescendantOf(imported) then boards += 1; if targetState.Motion then movingBoards += 1 end end
	if target:IsDescendantOf(imported) and targetState.Dummy then
        dummies += 1
        local band = target:GetAttribute("PracticeDistanceBand")
        bands[band] = bands[band] or {Moving = 0, Still = 0}
        if targetState.Motion then movingBots += 1; bands[band].Moving += 1 else bands[band].Still += 1 end
    end
end
check(boards == 66 and dummies == 18, "All 66 imported boards/flick targets become interactive and eighteen practice bots are added")
check(movingBoards > 0 and movingBoards < boards and movingBots == 9, "Range mixes moving and stationary boards and bots")
for _, band in {"Short", "Medium", "Long"} do
    check(bands[band].Moving == 3 and bands[band].Still == 3, "Three moving and three stationary bots occupy the " .. band .. " lanes")
end
local bandPositions = { Short = {}, Medium = {}, Long = {} }
local config = modules.ShootingRangeConfig
for target, state in targets.States do
	if state.Dummy and target:IsDescendantOf(imported) then
		local band = target:GetAttribute("PracticeDistanceBand")
		local position = target.PrimaryPart.Position
		table.insert(bandPositions[band], position)
		local motion = state.Motion and state.Motion.Distance or 0
		check(math.abs(position.X) + motion + config.PracticeBoardOffset + 2 < config.SourceWidth / 2,
			"Deep practice bot and its movement stay inside the range side walls")
	end
end
for _, band in config.PracticeBands do
	local positions = bandPositions[band.Name]
	table.sort(positions, function(a, b) return a.X < b.X end)
	local expectedDistance = (config.SourceDepth / 2 + config.DisplayLocalZ - config.PracticeEdgeMargin) * band.DepthFraction
	check(math.abs(config.DisplayLocalZ - positions[1].Z - expectedDistance) < 0.001
		and positions[6].X - positions[1].X >= 350,
		band.Name .. " bots use the deeper distance band and spread across the range")
end

model.PrimaryPart = part
targets.SetMotion(state, Vector3.xAxis, 4, 4)
local home, start = state.Motion.Home, now
targets.MarkHit(model, {Position = part.Position, Normal = Vector3.zAxis})
local movingMark = next(state.Marks)
local markOffset = movingMark.Position - part.Position
now += 1; targets.Update(now)
check(math.abs(part.Position.X - home.Position.X - 4) < 0.001
    and (movingMark.Position - part.Position - markOffset).Magnitude < 0.001,
    "Moving target and its bullet mark travel together to the end of the strafe path")
local stationaryPosition = face.Position
now += 1; targets.Update(now)
check((part.Position - home.Position).Magnitude < 0.001 and (face.Position - stationaryPosition).Magnitude == 0,
    "Moving targets return through center while stationary targets remain still")
state.Body:TakeDamage(150)
now += 0.25; targets.Update(now)
check((part.Position - home.Position).Magnitude < 0.001, "Broken moving targets pause their motion")
now += 0.25; runDelayed()
check(not state.Broken and state.Motion.StartedAt == now and (part.Position - home.Position).Magnitude < 0.001,
    "Moving targets respawn at home and restart their motion cycle after half a second")
now += 3; targets.Update(now)
check(math.abs(part.Position.X - home.Position.X + 4) < 0.001, "Target strafe also reaches the opposite side without accumulating drift")
model:Destroy(); now += 0.1; targets.Update(now)
check(targets.States[model] == nil, "Removed practice targets leave the motion update registry")

-- A range import without decorative target names must still be usable.
local missing = object("Folder"); missing.Name, missing.Parent = "CacheOut_ShootingRange", facility
targets.Build(missing, {Frame = CFrame.new(100, 7, 250), Width = 0.5, Depth = 0.5}, models)
check(missing:GetAttribute("PracticeBots") == 18 and missing:GetAttribute("PracticeBoards") == 18,
    "An import with no authored target meshes still gets eighteen bots and eighteen damageable boards")
local near, far = math.huge, 0
for model, state in targets.States do
    if model:IsDescendantOf(missing) then
        local offset = (model.PrimaryPart.Position - Vector3.new(100, 10, 250 + 380 * 0.5)).Magnitude
        near, far = math.min(near, offset), math.max(far, offset)
    end
end
check(near > 100 and near < 150 and far > 330 and far < 400,
    "Generated practice actors retain deep staggered rows in a scaled and translated range")
