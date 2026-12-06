-- Exercise the actual camera renderer across location/menu transitions.
local oldPlayer, oldCamera, oldRay = services.Players.LocalPlayer, services.Workspace.CurrentCamera, services.Workspace.Raycast
local user = object("Player")
user.CharacterAdded = signal()
services.Players.LocalPlayer = user
Enum.CameraMode = {Classic = "Classic"}
Enum.CameraType = {Scriptable = "Scriptable"}
Enum.FieldOfViewMode = {Vertical = "Vertical"}
Enum.RenderPriority.Camera = {Value = 200}
Enum.MouseBehavior.LockCurrentPosition = "LockCurrentPosition"
CFrame.fromOrientation = CFrame.Angles
local held = false
services.UserInputService.IsMouseButtonPressed = function() return held end
services.UserInputService.GetMouseDelta = function() return Vector2.new(12, 0) end
services.Workspace.Raycast = function() end
local camera = object("Camera")
camera.CFrame, camera.ViewportSize = CFrame.new(), Vector2.new(1280, 720)
services.Workspace.CurrentCamera = camera
local control = modules.CameraController.new()
local character, root, head = object("Model"), object("Part"), object("Part")
root.Name, root.CFrame, root.Parent = "HumanoidRootPart", CFrame.new(100, 10, 20), character
head.Name, head.CFrame, head.Parent = "Head", CFrame.new(100, 11.5, 20), character
user.Character, control._characterParts = character, {[head] = true}
control:_updateCamera(1)
check(control:GetPerspective() == "ThirdPersonBack" and control._yaw == 0 and head.LocalTransparencyModifier == 0
    and services.UserInputService.MouseBehavior == Enum.MouseBehavior.Default and services.UserInputService.MouseIconEnabled,
    "Lobby renders the visible avatar in third person and mouse motion leaves the camera still")
check(user.CameraMinZoomDistance == 12 and user.CameraMaxZoomDistance == 12
    and math.abs((camera.CFrame.Position - camera.Focus.Position).Magnitude - 12) < 0.001,
    "Lobby has exactly one twelve-stud zoom distance")
held = true; control:_updateCamera(1)
check(control._yaw < 0 and services.UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition,
    "Holding right mouse rotates the lobby camera without centering the cursor")
held = false; control:_updateCamera(1)
check(services.UserInputService.MouseBehavior == Enum.MouseBehavior.Default, "Releasing right mouse immediately frees the lobby cursor")
control:SetFieldOfView(105); control:_updateCamera(1)
check(math.abs(camera.FieldOfView - 70) < 0.001, "In-game FOV settings cannot zoom the lobby camera")
control:CyclePerspective()
check(control:GetPerspective() == "ThirdPersonBack", "Perspective hotkey has no effect in the lobby")
local lobbyFrame, lobbyFov = camera.CFrame, camera.FieldOfView
services.UserInputService.GetMouseDelta = function() return Vector2.zero end
for _, attribute in {"InRound", "InShootingRange"} do
    user:SetAttribute(attribute, true)
    control:_updateCamera(1)
    check(control:GetPerspective() == "FirstPerson" and head.LocalTransparencyModifier == 1,
        attribute .. " starts in first person")
    services.UserInputService.WindowFocusReleased:Fire()
    check(services.UserInputService.MouseBehavior == Enum.MouseBehavior.Default, "Losing focus releases gameplay mouse capture")
    services.UserInputService.WindowFocused:Fire()
    check(services.UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter and not services.UserInputService.MouseIconEnabled,
        "Returning focus restores mouse lock without a click")
    control:CyclePerspective(); control:_updateCamera(1)
    check(control:GetPerspective() == "ThirdPersonBack" and head.LocalTransparencyModifier == 0
        and (camera.CFrame.Position - lobbyFrame.Position).Magnitude < 0.001 and math.abs(camera.FieldOfView - lobbyFov) < 0.001,
        "T restores rear third person with exactly the lobby's distance, framing and FOV")
    check(services.UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter,
        "In-game third person retains mouse look while lobby third person frees the pointer")
    control:SetAiming(true); control:_updateCamera(1)
    check(control:GetPerspective() == "FirstPerson", "ADS temporarily enters first person from third person")
    control:SetAiming(false)
    check(control:GetPerspective() == "ThirdPersonBack", "Releasing ADS restores the chosen third-person view")
    control:CyclePerspective(); control:_updateCamera(1)
    check(control:GetPerspective() == "ThirdPersonFront", "T also restores the original front-facing third-person view")
    control:SetLookEnabled(false); control:_updateCamera(1)
    check(services.UserInputService.MouseBehavior == Enum.MouseBehavior.Default and services.UserInputService.MouseIconEnabled,
        "An open menu frees the cursor without changing perspective")
    control:CyclePerspective()
    user:SetAttribute(attribute, false); control:SetLookEnabled(true); control:_updateCamera(1)
    check(control:GetPerspective() == "ThirdPersonBack" and head.LocalTransparencyModifier == 0,
        "Returning from " .. attribute .. " restores the lobby avatar and camera")
end

-- Real fixture builders, deterministic geometry rays and translated/rotated imports.
user:SetAttribute("InRound", true); user:SetAttribute("RaidStartLocked", true)
local beforeYaw = control._yaw
services.UserInputService.GetMouseDelta = function() return Vector2.new(12, 0) end
control:_updateCamera(1/60)
check(control._yaw < beforeYaw, "Countdown preserves mouse look while the player waits to deploy")
local fired, pressed = {}, {}
local countdownInput = setmetatable({_enabled = true, _movementEnabled = true, _inventoryOpen = false,
    _pressedKeys = pressed, _cameraController = control,
    _actionBeganEvent = {Fire = function(_, action) fired[action] = true end}}, modules.InputController)
for _, action in {"Inventory", "Perspective", "Inspect", "Fire", "Jump", "Drop"} do
    pressed[action] = {}
    countdownInput:_handleAction(action, Enum.UserInputState.Begin, {KeyCode = Enum.KeyCode.V})
end
check(fired.Inventory and fired.Perspective and fired.Inspect and not fired.Fire and not fired.Jump and not fired.Drop,
    "Countdown allows inventory, perspective and inspection while blocking combat and movement actions")
check(control:GetPerspective() == "ThirdPersonBack", "Countdown perspective input reaches the camera")
user:SetAttribute("InRound", false); user:SetAttribute("RaidStartLocked", false)
services.UserInputService.GetMouseDelta = function() return Vector2.zero end

services.Workspace.Raycast = function(_, origin, direction, params)
    local support = params.FilterDescendantsInstances[1]
    local low, high = modules.MapGeometry.Bounds(support)
    local y = direction.Y > 0 and low.Y or high.Y
    local t = (y - origin.Y) / direction.Y
    if t < 0 or t > 1 then return nil end
    local position = Vector3.new(origin.X, y, origin.Z)
    local point = support.CFrame:PointToObjectSpace(position)
    if math.abs(point.X) > support.Size.X / 2 + 0.001 or math.abs(point.Z) > support.Size.Z / 2 + 0.001 then return nil end
    return {Instance = support, Position = position, Normal = direction.Y > 0 and -Vector3.yAxis or Vector3.yAxis}
end
local practical = modules.PracticalLighting
for _, name in {"Treehouse1_MossRoof", "Outpost1_BrokenRoof", "GalleryFloor_01_Inner", "Armory_RoomRoof", "RoofSlab_0"} do
    local model, ceiling = object("Model"), object("Part")
    ceiling.Name, ceiling.Size = name, Vector3.new(76, 1, 76)
    ceiling.CFrame, ceiling.Parent = CFrame.new(300, 70, -240) * CFrame.Angles(0, 0.7), model
    local folder = practical.Folder(model, "TestLighting")
    local count = practical.Ceilings(model, folder, {"^" .. name .. "$"}, 1, name == "RoofSlab_0")
    check(count > 0, name .. " receives actual practical lights on its rotated underside")
    for _, light in folder:GetDescendants() do
        if light:IsA("SurfaceLight") then
            local localPoint = ceiling.CFrame:PointToObjectSpace(light.Parent.Position)
            check(light.Face == Enum.NormalId.Bottom and light.Range <= 60 and light.Brightness > 0.25
                and localPoint.Y < -ceiling.Size.Y / 2 and math.abs(localPoint.X) < ceiling.Size.X / 2
                and not light.Parent.CanCollide and not light.Parent.CanQuery,
                "Room lights face downward, stay below their support and cannot obstruct movement or shots")
        end
    end
    practical.Folder(model, "TestLighting")
    check(folder.Destroyed, "Rebuilding a lighting group retires its previous fixtures")
end
services.Players.LocalPlayer, services.Workspace.CurrentCamera, services.Workspace.Raycast = oldPlayer, oldCamera, oldRay

-- Supplemental map lights are authored disabled; the client alone activates them.
local lightRoot, floor, extraFolder = object("Model"), object("Part"), object("Folder")
floor.CFrame, floor.Size, floor.Parent = CFrame.new(), Vector3.new(200, 1, 200), lightRoot
services.Workspace.Raycast = function(_, origin, direction, params)
    if params.FilterDescendantsInstances[1] ~= floor then return nil end
    return {Position = Vector3.new(origin.X, 0.5, origin.Z), Normal = Vector3.yAxis, Instance = floor}
end
modules.PracticalLighting.ExtraMapLights(extraFolder, lightRoot, floor, {Center = Vector3.zero, Radius = 80}, 1)
local extraCount = 0
for _, light in extraFolder:GetDescendants() do
    if light:IsA("Light") then
        extraCount += 1
        check(not light.Enabled and light:GetAttribute("DarkSkyOnly") and light:GetAttribute("AuthoredEnabled"),
            "Extra path light starts disabled on the server and is eligible for local dark-sky activation")
    end
end
check(extraCount == 24, "Open map paths get 24 extra fixtures across three rings")

local environment = modules.EnvironmentLighting
local oldDescendants, oldAdded = services.Workspace.GetDescendants, services.Workspace.DescendantAdded
local function fixture(x, extra)
    local part, light = object("Part"), object("PointLight")
    part.CFrame, part.Parent = CFrame.new(x, 5, 0), services.Workspace
    light.Name, light.Parent, light.Brightness, light.Range, light.Enabled = "RoomLight", part, 1, 48, true
    if extra then light:SetAttribute("DarkSkyOnly", true); light:SetAttribute("AuthoredEnabled", true); light.Enabled = false end
    environment.ConfigureLight(light)
    return light
end
local outdoor, indoor, extra = fixture(0), fixture(50), fixture(100, true)
local flash = fixture(150); flash.Name = "MuzzleFlash"
services.Workspace.GetDescendants = function() return {outdoor, indoor, extra, flash} end
services.Workspace.DescendantAdded = signal()
services.Workspace.Raycast = function(_, origin) return origin.X == 50 and {Instance = floor} or nil end
services.Lighting.GetSunDirection = function()
    local hour = services.Lighting.ClockTime
    return Vector3.new(0, hour >= 7 and hour < 18 and 0.9 or -0.5, -0.1)
end
environment.Apply("Clear"); environment.Start()
environment.UpdateFixtures(10, 1)
check(not outdoor.Enabled and not extra.Enabled and indoor.Enabled and indoor.Brightness > 0.5,
    "Bright sun switches off exposed and extra lamps while enclosed rooms retain light")
environment.Apply("Night"); environment.UpdateFixtures(10, 2)
check(outdoor.Enabled and extra.Enabled and indoor.Brightness > 1 and extra.Brightness > 1,
    "A local dark sky brightens room lights and enables the extra map lights")
environment.Apply("Clear"); environment.UpdateFixtures(10, 3)
check(not extra.Enabled and extra:GetAttribute("AuthoredBrightness") == 1 and flash.Brightness == 1,
    "Returning to daylight disables extras without compounding brightness or altering muzzle flashes")
environment.SetRealTime(true)
check(services.Lighting:GetAttribute("SyncRealTime") and services.Lighting.ClockTime == 21.5,
    "Real-time mode uses the device's local hour and minute")
environment.UpdateRealTime({Hour = 12, Minute = 15, Second = 0})
check(services.Lighting.ClockTime == 12.25 and services.Lighting:GetAttribute("SkyPreset") == "Clear",
    "Real-time mode selects a daytime sky at local noon")
environment.UpdateRealTime({Hour = 17, Minute = 30, Second = 0})
check(services.Lighting.ClockTime == 17.5 and services.Lighting:GetAttribute("SkyPreset") == "Golden",
    "Real-time mode selects golden-hour colors for the local evening")
environment.Apply("Nebula")
check(not services.Lighting:GetAttribute("SyncRealTime"), "Manually choosing a preset exits real-time mode")
do
    local previousCamera, previousDefer = services.Workspace.CurrentCamera, task.defer
    services.Workspace.CurrentCamera = {CFrame=CFrame.new(0,5,0)}
    task.defer = function(callback, ...) callback(...) end
    local lights = {outdoor,indoor,extra}
    for index=1,40 do
        local light=fixture(index)
        light.Name="CacheOutBackroomsLight"
        light.Brightness=.45;light:SetAttribute("AuthoredBrightness",.45);light:SetAttribute("FixedIndoorLight",true)
        services.Workspace.DescendantAdded:Fire(light)
        table.insert(lights,light)
    end
    local distant=fixture(500)
    services.Workspace.DescendantAdded:Fire(distant)
    environment.UpdateFixtures(10,100)
    local active=0
    for _, light in lights do if light.Enabled then active+=1 end end
    check(active<=32 and not distant.Enabled and flash.Enabled,
        "Only the nearest 32 practical fixtures illuminate the camera; distant lights turn off and muzzle flashes remain independent")
    check(math.abs(lights[4].Brightness-.45)<.001,
        "Backrooms fluorescent brightness remains restrained even with the night sky selected")
    services.Workspace.CurrentCamera.CFrame=CFrame.new(500,5,0)
    environment.UpdateFixtures(10,101)
    check(distant.Enabled and not lights[4].Enabled,
        "Travelling to another area re-enables its lights and releases lights behind the player")
    for index=4,#lights do lights[index].Parent:Destroy() end
    distant.Parent:Destroy()
    services.Workspace.CurrentCamera,task.defer=previousCamera,previousDefer
end
services.Workspace.GetDescendants, services.Workspace.DescendantAdded, services.Workspace.Raycast = oldDescendants, oldAdded, oldRay

table.clear(modules.MenuState.Active)
local crosshairPlayer = player(9920)
check(not modules.HUDController.ShouldShowCrosshair(crosshairPlayer, false), "Releasing aim in the lobby cannot restore its crosshair")
crosshairPlayer:SetAttribute("InShootingRange", true)
check(modules.HUDController.ShouldShowCrosshair(crosshairPlayer, false), "The range retains its normal crosshair")
check(not modules.HUDController.ShouldShowCrosshair(crosshairPlayer, true), "Range ADS hides the normal crosshair")
