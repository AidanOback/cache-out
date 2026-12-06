local sights, models, visual = modules.IronSightController, modules.WeaponModels, modules.WeaponVisualConfig
local weapons = modules.WeaponConfig.Weapons
for _, fov in {60, 85, 110} do
	local camera = setmetatable({_fieldOfView = fov, GetPerspective = function() return "FirstPerson" end}, modules.CameraController)
	local angles = {}
	for _, id in {"BalancedAR", "FastAR", "ReliableSMG", "CloseSMG"} do
		local config = modules.WeaponSightConfig[id]
		camera:SetAiming(true, config.Fov, config.Zoom)
		angles[id] = camera:GetTargetFieldOfView()
		check(angles[id] < fov and angles[id] > fov * 0.75, id .. " maintains gentle ADS magnification at FOV " .. fov)
	end
	check(angles.CloseSMG > angles.ReliableSMG and angles.ReliableSMG > angles.FastAR and angles.FastAR > angles.BalancedAR,
		"Longer-range weapons provide progressively more magnification at FOV " .. fov)
end
local function sustained(weapon)
	return weapon.Damage * (weapon.Pellets or 1) * weapon.MagazineSize
		/ ((weapon.MagazineSize - 1) * 60 / weapon.Rpm + modules.WeaponConfig.ReloadDuration)
end
check(weapons.Pistol.Damage == 16 and weapons.Pistol.Rpm == 240,
	"Starter pistol deals 16 base damage at its existing firing speed")
for id, weapon in weapons do
	-- The precision sniper gets part of its damage from the follow-up shot.
	if id ~= "Pistol" and not weapon.SniperChallenge then
		check(sustained(weapons.Pistol) < sustained(weapon), "Starter pistol retains lower sustained damage than " .. id)
	end
end
check(visual.LeftUnarmedViewOffset.Position.X < 0 and visual.UnarmedViewOffset.Position.X > 0,
	"Single block arm rests on the selected side")
for weaponId in visual.Profiles do
	for _, left in { false, true } do
		local model = models.Build(weaponId, true, left)
		local aim = sights.AimOffset(model, weaponId)
		local pose = sights.Pose(left and visual.LeftViewOffset or visual.ViewOffset, aim, 1, weaponId == "Sniper", left and -1 or 1, 0)
		local origin = pose:PointToWorldSpace(Vector3.new(0, model:GetAttribute("SightHeight"), model:GetAttribute("SightRearZ")) * visual.ViewScale)
		check(math.abs(origin.X) < 0.00001 and math.abs(origin.Y) < 0.00001
			and math.abs(origin.Z + modules.WeaponSightConfig[weaponId].EyeRelief) < 0.00001,
			weaponId .. " rear sight aligns to the camera axis with " .. (left and "left" or "right") .. " hand")
		if modules.WeaponSightConfig[weaponId].Style == "OpenIron" then
			check(model:FindFirstChild("OpticTop") == nil and model:FindFirstChild("RearAperture") == nil and model:FindFirstChild("RearIron") ~= nil,
				weaponId .. " uses an open iron notch with no overhead optic frame or circular aperture")
		end
		if weaponId ~= "Sniper" then
			local tip = model:FindFirstChild("FrontIndex") or model:FindFirstChild("FrontBead")
			local top = pose:PointToWorldSpace((tip.Position + Vector3.yAxis * tip.Size.Y / 2) * visual.ViewScale)
			check(math.abs(top.X) < 0.00001 and math.abs(top.Y) < 0.00001 and top.Z < origin.Z,
				weaponId .. " physical front aiming tip shares the rear sight's line")
			local body = model:FindFirstChild("UpperSlide")
			local bodyTop = pose:PointToWorldSpace((body.Position + Vector3.yAxis * body.Size.Y / 2) * visual.ViewScale)
			check(bodyTop.Y < -0.04 and sights.Transparency(true, false, 1) == 0,
				weaponId .. " receiver stays visible below the aiming line")
		end
		check(model:FindFirstChild(left and "LeftGlove" or "RightGlove") == nil
			and model:FindFirstChild(left and "RightGlove" or "LeftGlove") == nil, "ADS model floats without either holding arm")
		model:Destroy()
	end
end
check(sights.Transparency(true, true, 0.5) == 0 and sights.Transparency(true, true, 1) == 1
	and sights.Transparency(false, false, 0) == 1, "Sniper remains visible while shouldering, clears its lens at full ADS, and hidden gear remains hidden")

local lobby = object("Folder")
local floor = object("Part"); floor.Name, floor.Parent = "Central_OriginalPlatform", lobby
local sign = object("MeshPart"); sign.Name, sign.Parent, sign.TextureID = "Armory_BenchCase_Shell", lobby, "rbxassetid://authored"
sign.Material = Enum.Material.Metal
local decal = object("Decal"); decal.Parent, decal.Texture = sign, "rbxassetid://lettering"
local diffuser = object("Part"); diffuser.Name, diffuser.Parent = "Station_LightDiffuser_-10_-2", lobby
modules.ArenaAppearance.Apply(lobby, "Lobby", 2)
check(floor.Material == modules.LobbyAppearanceConfig.Materials[floor.Name].Material and #floor:GetChildren() == 0,
	"Lobby floor restores its manifest material without receiving arena checkers")
check(sign.TextureID == "rbxassetid://authored" and decal.Parent == sign and sign.Material == Enum.Material.Metal,
	"Authored lobby textures and signage survive the material restoration")
check(not diffuser.CanCollide and diffuser:FindFirstChild("CacheOutPractical").Range == 60,
	"Lobby practical lighting follows scale and decorative collision flags remain intact")

local blur = modules.ScopeBlur.new()
local camera = object("Camera")
camera.CFrame, camera.FieldOfView, camera.NearPlaneZ = CFrame.new(), 28, -0.5
local function pivot(model, frame) model.WorldPivot = frame end
blur.Model.PivotTo = pivot
for _, viewport in { Vector2.new(1280, 720), Vector2.new(800, 600), Vector2.new(640, 960), Vector2.new(2560, 1080) } do
	camera.ViewportSize = viewport
	for _, blend in { 0.25, 1 } do
		local diameter = math.min(viewport.X, viewport.Y) * visual.SniperLensFraction
		local center = (1 - blend) * 32
		blur:Update(camera, blend, diameter, center)
		local protected, safe = true, true
		for _, piece in blur.Pieces do
			local p = camera.CFrame:PointToObjectSpace(piece.Part.Position)
			local scale = -2 * p.Z * math.tan(math.rad(camera.FieldOfView / 2)) / viewport.Y
			local size = piece.Mesh.Scale * 0.1 / scale
			local x, y = p.X / scale, -p.Y / scale - center
			local closestX = math.max(0, math.abs(x) - size.X / 2)
			local closestY = math.max(0, math.abs(y) - size.Y / 2)
			protected = protected and closestX * closestX + closestY * closestY >= (diameter / 2) ^ 2
			safe = safe and not piece.Part.CanCollide and not piece.Part.CanQuery and not piece.Part.CanTouch
		end
		check(protected and safe, "Peripheral blur mask leaves the moving lens clear and never blocks shots at " .. viewport.X .. "x" .. viewport.Y)
	end
end
check(blur.Effect.Enabled and blur.Effect.FarIntensity == 0 and blur.Model.Parent == camera,
	"Sniper blur uses only near depth with the original scene remaining in focus")
blur:Update(camera, 0)
check(not blur.Effect.Enabled and blur.Model.Parent == nil and blur.Effect.Parent == nil,
	"Leaving sniper ADS removes both the glass mask and its post-effect")
blur:Destroy()
check(blur.Model.Destroyed and blur.Effect.Destroyed, "Scope cleanup destroys its local rendering resources")

-- Aim probes reveal one living target, and stop at the first solid obstruction.
do
    local feedback = modules.CombatFeedback
    local camera = object("Camera"); camera.ViewportSize = Vector2.new(1280, 720)
    function camera:ViewportPointToRay(x, y) return {Origin = Vector3.zero, Direction = Vector3.new(x - 640, y - 360, -1)} end
    local target = object("Model"); target:SetAttribute("RangeTarget", true); target:SetAttribute("TargetActive", true)
    local torso = object("Part"); torso.Parent = target
    local body = object("Humanoid"); body.Health, body.Parent = 75, target
    local wall = object("Part")
    local oldRaycast = services.Workspace.Raycast
    services.Workspace.Raycast = function() return {Instance = torso} end
    check(feedback.RangeTargetAtAim(camera, nil) == target, "A living bot under the crosshair exposes its health")
    services.Workspace.Raycast = function() return {Instance = wall} end
    check(feedback.RangeTargetAtAim(camera, nil) == nil, "Cover prevents bot health from revealing a hidden target")
    services.Workspace.Raycast = function(_, _, direction)
        return direction.X > 0 and {Instance = torso} or nil
    end
    check(feedback.RangeTargetAtAim(camera, nil) == target, "A narrowly offset crosshair can still reveal bot health")
    body.Health = 0
    check(feedback.RangeTargetAtAim(camera, nil) == nil, "Dead bots never retain an aim health display")
    services.Workspace.Raycast = function() return nil end
    check(feedback.RangeTargetAtAim(camera, nil) == nil, "Looking away clears bot health")
    services.Workspace.Raycast = oldRaycast
end

do
	local controller = modules.ScopeController
	local blurBlend
	local scope = setmetatable({_blend = 0, _root = {}, _dot = {}, _lens = {}, _reticle = {},
		_blur = {Update = function(_, _, blend) blurBlend = blend end}}, controller)
	local camera = {ViewportSize = Vector2.new(1280, 720)}
	for _, id in {"BalancedAR", "FastAR", "ReliableSMG", "CloseSMG"} do
		scope:SetActive(true, id); scope:Update(camera, 1)
		check(not scope._root.Visible and not scope._dot.Visible and not scope._lens.Visible and not scope._reticle.Visible and blurBlend == 0,
			id .. " uses physical irons without a lens, blur, or projected reticle")
		scope:SetActive(false, id); scope:Update(camera, 1)
		check(not scope._dot.Visible and not scope._root.Visible, "Leaving " .. id .. " ADS clears its dot")
	end
	for _, id in {"Pistol", "Deagle", "HeavyAR", "Shotgun"} do
		scope:SetActive(true, id); scope:Update(camera, 1)
		check(not scope._root.Visible and not scope._dot.Visible, id .. " keeps physical irons without a reflex overlay")
	end
	scope:SetActive(true, "Sniper"); scope:Update(camera, 1)
	check(scope._lens.Visible and scope._reticle.Visible and not scope._dot.Visible and blurBlend == 1,
		"Sniper retains its existing lens, reticle and peripheral blur")

	local feedback = modules.CombatFeedback
	local own = player(5301); own:SetAttribute("InShootingRange", true)
	local target = object("Model")
	local head = object("Part"); head.Name, head.Parent, head.Size, head.CFrame = "Head", target, Vector3.one, CFrame.new(30, 6, 40)
	local body = {Health = 73, MaxHealth = 150}
	local bar = {Gui = object("BillboardGui"), Fill = {}, Text = {}}
	local self = {RangeBar = bar}
	local oldAim = feedback.RangeTargetAtAim
	feedback.RangeTargetAtAim = function() return target, body end
	feedback.UpdateRangeHealth(self, camera, own)
	local offset = bar.Gui.StudsOffsetWorldSpace
	camera.CFrame = CFrame.new(25, 2, 30) * CFrame.Angles(0, 1, 0)
	feedback.UpdateRangeHealth(self, camera, own)
	check(bar.Gui.Enabled and bar.Gui.Adornee == head and bar.Gui.StudsOffsetWorldSpace == offset,
		"Camera movement cannot shift the bot health anchor relative to its head")
	head.CFrame += Vector3.xAxis * 5
	feedback.UpdateRangeHealth(self, camera, own)
	check(bar.Gui.Adornee == head and bar.Gui.StudsOffsetWorldSpace == offset and bar.Text.Text == "73 / 150",
		"Moving bots carry their fixed health anchor with them")
	feedback.RangeTargetAtAim = function() end
	feedback.UpdateRangeHealth(self, camera, own)
	check(not bar.Gui.Enabled, "Looking away disables the anchored bot health billboard")
	feedback.RangeTargetAtAim = oldAim

	for rarity, values in modules.ItemConfig.EquipmentRarities do
		local root = object("Part")
		local base = modules.WeaponModels.AddGroundBase(root, values.GroundColor, Vector3.new(3, 0, 1.5), CFrame.new(4, 0.035, 5))
		local light = base:FindFirstChildOfClass("PointLight")
		check(base.Color == values.GroundColor and light.Color == values.GroundColor and light.Range == 5 and light.Brightness == 0.6,
			rarity .. " ground base and low-intensity light share the item's rarity color")
		check(not base.CanCollide and not base.CanQuery and not base.CanTouch and not light.Shadows,
			"Pickup lighting cannot block shots, movement or interaction")
	end
end
