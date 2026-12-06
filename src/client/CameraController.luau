-- The player's camera: looking around with the mouse, first and third person views,
-- zooming when aiming, and the kick from recoil.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local MovementConfig = require(game:GetService("ReplicatedStorage").Shared.MovementConfig)
local MovementRules = require(game:GetService("ReplicatedStorage").Shared.MovementRules)
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CAMERA_BIND_NAME = "CacheOut_Camera"
local BASE_MOUSE_RADIANS = 0.0025
local MAX_PITCH = math.rad(85)
local THIRD_PERSON_DISTANCE = 12
local SLIDE_CAMERA_OFFSET = -1.1
local SLIDE_CAMERA_BLEND_SPEED = 16
local AIM_FOV_BLEND_SPEED = 18
local PERSPECTIVES = { "FirstPerson", "ThirdPersonBack", "ThirdPersonFront" }

local CameraController = {}
local Recoil = require(game:GetService("ReplicatedStorage").Shared.RecoilProfile)
CameraController.__index = CameraController

-- Creates the camera and starts updating it every frame.
function CameraController.new()
	local self = setmetatable({}, CameraController)
	self._lookEnabled = true
	self._windowFocused = true
	self._sensitivity = 1
	self._sensitivityX = 1
	self._sensitivityY = 1
	self._advancedSensitivity = false
	self._fieldOfView = 85
	self._currentFieldOfView = 85
	self._aimFieldOfView = 55
	self._isAiming = false
	self._yaw = 0
	self._pitch = 0
	self._recoilOffset, self._recoilAt = Vector2.zero, -math.huge
	self._perspectiveIndex = 1
	self._cameraHeight = 1.5
	self._slideCameraOffset = 0
	self._isSliding = false
	self._isCrouching = false
	self._isSprinting = false
	self._characterParts, self._characterEffects = {}, {}
	self._wallParams = RaycastParams.new()
	self._wallParams.FilterType = Enum.RaycastFilterType.Exclude

	local player = Players.LocalPlayer
	player.CameraMode = Enum.CameraMode.Classic
	player.CameraMinZoomDistance = THIRD_PERSON_DISTANCE
	player.CameraMaxZoomDistance = THIRD_PERSON_DISTANCE
	UserInputService.WindowFocusReleased:Connect(function()
		self._windowFocused = false
		self:_syncMouse(self:IsInGame())
	end)
	UserInputService.WindowFocused:Connect(function()
		self._windowFocused = true
		self._skipMouseDelta = true
		self:_syncMouse(self:IsInGame())
	end)
	player.CharacterAdded:Connect(function(character)
		self:_prepareCharacter(character)
	end)
	if player.Character then
		self:_prepareCharacter(player.Character)
	end

	RunService:BindToRenderStep(CAMERA_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function(deltaTime)
		self:_updateCamera(deltaTime)
	end)

	return self
end

-- Gets ready for a newly spawned character: finds its parts and points the camera the right way.
function CameraController:_prepareCharacter(character)
	local rootPart = character:WaitForChild("HumanoidRootPart")
	local head = character:WaitForChild("Head")
	if Players.LocalPlayer.Character ~= character then return end
	local _, yaw = rootPart.CFrame:ToOrientation()
	self._yaw = yaw
	self._pitch = 0
	self._cameraHeight = head.Position.Y - rootPart.Position.Y
	self._characterParts = {}
	self._characterEffects = {}
	self._wallParams.FilterDescendantsInstances = { character }
	if self._spawnViewConnection then self._spawnViewConnection:Disconnect() end
	-- Faces the camera the way the server asked after a spawn or teleport.
	local function applySpawnView()
		if Players.LocalPlayer.Character ~= character then return end
		self:ApplySpawnView(character:GetAttribute("SpawnView"))
	end
	self._spawnViewConnection = character:GetAttributeChangedSignal("SpawnView"):Connect(applySpawnView)
	applySpawnView()

	-- Remembers each body part and effect, so they can be hidden in first person.
	local function trackCharacterPart(descendant)
		if Players.LocalPlayer.Character ~= character then return end
		if descendant:IsA("BasePart") then
			self._characterParts[descendant] = true
			if self._characterVisible == false then descendant.LocalTransparencyModifier = 1 end
		elseif descendant:IsA("ParticleEmitter") or descendant:IsA("Trail") or descendant:IsA("Light") then
			self._characterEffects[descendant] = descendant.Enabled
			if self._characterVisible == false then descendant.Enabled = false end
		end
	end

	for _, descendant in character:GetDescendants() do
		trackCharacterPart(descendant)
	end
	if self._partAdded then self._partAdded:Disconnect(); self._partRemoving:Disconnect() end
	self._partAdded = character.DescendantAdded:Connect(trackCharacterPart)
	self._partRemoving = character.DescendantRemoving:Connect(function(descendant)
		if self._characterParts[descendant] then
			descendant.LocalTransparencyModifier = 0
			self._characterParts[descendant] = nil
		end
		local enabled = self._characterEffects[descendant]
		if enabled ~= nil then
			descendant.Enabled = enabled
			self._characterEffects[descendant] = nil
		end
	end)
end

-- Points the camera in a given direction.
function CameraController:ApplySpawnView(view)
	if typeof(view) ~= "Vector3" then return end
	self._yaw, self._pitch = view.X, view.Y
	self._recoilOffset, self._recoilAt = Vector2.zero, -math.huge
	self._aimCFrame = nil
end

-- Shows or hides the player's own body. It is hidden in first person so it does not block the view.
function CameraController:_setCharacterVisible(visible)
	if self._characterVisible == visible then return end
	self._characterVisible = visible
	local transparency = visible and 0 or 1
	for characterPart in self._characterParts do
		characterPart.LocalTransparencyModifier = transparency
	end
	for effect, enabled in self._characterEffects do
		if not visible then self._characterEffects[effect] = effect.Enabled end
		effect.Enabled = visible and enabled
	end
end

-- Where the third-person camera should sit. It moves closer if a wall is in the way.
function CameraController:_getThirdPersonPosition(focusPosition, desiredPosition)
	local result = Workspace:Raycast(focusPosition, desiredPosition - focusPosition, self._wallParams)
	if result then
		return result.Position + result.Normal * 0.2
	end
	return desiredPosition
end

-- Keeps cursor ownership with the camera, including after returning from menus or another window.
function CameraController:_syncMouse(field)
	local looking = self._lookEnabled and self._windowFocused and not UserInputService:GetFocusedTextBox()
	local rotating = looking and (field or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
	local behavior = rotating and (field and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.LockCurrentPosition)
		or Enum.MouseBehavior.Default
	local showIcon = not (field and looking)
	if UserInputService.MouseBehavior ~= behavior then UserInputService.MouseBehavior = behavior end
	if UserInputService.MouseIconEnabled ~= showIcon then UserInputService.MouseIconEnabled = showIcon end
	return rotating
end

-- Runs every frame: reads the mouse and places the camera.
function CameraController:_updateCamera(deltaTime)
	local field = self:IsInGame()
	local rotating = self:_syncMouse(field)
	local character = Players.LocalPlayer.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not character or not rootPart or not camera then
		return
	end

	if rotating and not self._skipMouseDelta then
		local mouseDelta = UserInputService:GetMouseDelta()
		local sensitivityX = self._advancedSensitivity and self._sensitivityX or self._sensitivity
		local sensitivityY = self._advancedSensitivity and self._sensitivityY or self._sensitivity
		self._yaw -= mouseDelta.X * BASE_MOUSE_RADIANS * sensitivityX
		self._pitch = math.clamp(
			self._pitch - mouseDelta.Y * BASE_MOUSE_RADIANS * sensitivityY,
			-MAX_PITCH,
			MAX_PITCH
		)
	end
	self._skipMouseDelta = false

	local targetSlideOffset = self._isSliding and SLIDE_CAMERA_OFFSET or (self._isCrouching and MovementConfig.CrouchCameraOffset or 0)
	local slideAlpha = 1 - math.exp(-SLIDE_CAMERA_BLEND_SPEED * deltaTime)
	self._slideCameraOffset += (targetSlideOffset - self._slideCameraOffset) * slideAlpha
	local focusPosition = rootPart.Position + Vector3.yAxis * (self._cameraHeight + self._slideCameraOffset)
	self._recoilOffset = Recoil.Recover(self._recoilOffset or Vector2.zero, os.clock() - (self._recoilAt or -math.huge), deltaTime)
	local cameraRotation = CFrame.fromOrientation(math.clamp(self._pitch + self._recoilOffset.Y, -MAX_PITCH, MAX_PITCH), self._yaw + self._recoilOffset.X, 0)
	self._aimCFrame = CFrame.new(focusPosition) * cameraRotation
	local perspective = self:GetPerspective()
	local targetFieldOfView = self:GetTargetFieldOfView()
	local fovAlpha = 1 - math.exp(-AIM_FOV_BLEND_SPEED * deltaTime)
	self._currentFieldOfView += (targetFieldOfView - self._currentFieldOfView) * fovAlpha

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfViewMode = Enum.FieldOfViewMode.Vertical
	camera.FieldOfView = self._currentFieldOfView

	if perspective == "FirstPerson" then
		self:_setCharacterVisible(false)
		camera.CFrame = self._aimCFrame
	else
		self:_setCharacterVisible(true)
		local direction = perspective == "ThirdPersonBack" and -cameraRotation.LookVector or cameraRotation.LookVector
		local desiredPosition = focusPosition + direction * THIRD_PERSON_DISTANCE
		local cameraPosition = self:_getThirdPersonPosition(focusPosition, desiredPosition)
		camera.CFrame = CFrame.lookAt(cameraPosition, focusPosition, Vector3.yAxis)
	end

	camera.Focus = CFrame.new(focusPosition)
end

-- Switches to the next camera view (first person, third person and so on).
function CameraController:CyclePerspective()
	if self:IsInGame() then self._perspectiveIndex = (self._perspectiveIndex % #PERSPECTIVES) + 1 end
end

-- The direction "forward" means for walking: where the camera faces, ignoring up and down.
function CameraController:GetMovementCFrame()
	return CFrame.fromOrientation(0, self._yaw, 0)
end

-- Where the player is aiming.
function CameraController:GetAimCFrame()
	local camera = Workspace.CurrentCamera
	return self._aimCFrame or (camera and camera.CFrame) or CFrame.new()
end

-- True if the player is in a raid or at the shooting range.
function CameraController:IsInGame()
	local player = Players.LocalPlayer
	return player:GetAttribute("InRound") == true or player:GetAttribute("InShootingRange") == true
end

-- The camera view in use right now. Aiming always uses first person.
function CameraController:GetPerspective()
	if not self:IsInGame() then return "ThirdPersonBack" end
	return self._isAiming and "FirstPerson" or PERSPECTIVES[self._perspectiveIndex]
end

-- Kicks the camera by this many degrees for a shot.
function CameraController:ApplyRecoil(horizontalDegrees, verticalDegrees)
	self._recoilOffset = (self._recoilOffset or Vector2.zero) + Vector2.new(math.rad(horizontalDegrees), math.rad(verticalDegrees))
	self._recoilAt = os.clock()
end

-- The setters below let other scripts tell the camera what the player is doing.
function CameraController:SetSliding(isSliding)
	self._isSliding = isSliding
end

-- Tells the camera the player is crouching, so it sits lower.
function CameraController:SetCrouching(isCrouching)
	self._isCrouching = isCrouching
end

-- Tells the camera the player is sprinting, so the view widens a little.
function CameraController:SetSprinting(isSprinting)
	self._isSprinting = isSprinting
end

-- The zoom level the camera should ease toward.
function CameraController:GetTargetFieldOfView()
	if self:GetPerspective() ~= "FirstPerson" then return 70 end
	local aimFov = self._aimZoom and math.deg(2 * math.atan(math.tan(math.rad(self._fieldOfView / 2)) / self._aimZoom)) or self._aimFieldOfView
	return self._isAiming and math.min(aimFov, self._fieldOfView)
		or math.min(120, self._fieldOfView + MovementRules.SpeedFovIncrease(
			self._motionSpeed or (self._isSprinting and MovementConfig.SprintWalkSpeed or MovementConfig.NormalWalkSpeed)))
end

-- Tells the camera how fast the player is moving.
function CameraController:SetMotionSpeed(speed)
	self._motionSpeed = speed
end

-- Starts or stops aiming, with the zoom to use.
function CameraController:SetAiming(isAiming, aimFieldOfView, zoom)
	self._isAiming = isAiming
	self._aimZoom = zoom
	if aimFieldOfView then self._aimFieldOfView = aimFieldOfView end
end

-- Turns mouse-look on or off (off while a menu is open).
function CameraController:SetLookEnabled(enabled)
	if self._lookEnabled ~= enabled then self._skipMouseDelta = true end
	self._lookEnabled = enabled
	self:_syncMouse(self:IsInGame())
end

-- Settings menu values: mouse sensitivity, left-handed mode and field of view.
function CameraController:SetSensitivity(sensitivity)
	self._sensitivity = sensitivity
end

-- The mouse sensitivity in use.
function CameraController:GetSensitivity()
	return self._sensitivity
end

-- Left-handed mode puts the weapon on the left side of the screen.
function CameraController:SetLeftHanded(enabled) self._leftHanded = enabled == true end
-- True if left-handed mode is on.
function CameraController:GetLeftHanded() return self._leftHanded == true end

-- Advanced sensitivity uses separate values for left-right and up-down.
function CameraController:SetAdvancedSensitivity(enabled) self._advancedSensitivity = enabled end
-- True if advanced sensitivity is on.
function CameraController:GetAdvancedSensitivity() return self._advancedSensitivity end
-- Sets the left-right sensitivity.
function CameraController:SetSensitivityX(value) self._sensitivityX = value end
-- The left-right sensitivity.
function CameraController:GetSensitivityX() return self._sensitivityX end
-- Sets the up-down sensitivity.
function CameraController:SetSensitivityY(value) self._sensitivityY = value end
-- The up-down sensitivity.
function CameraController:GetSensitivityY() return self._sensitivityY end

-- Sets how wide the view is (field of view).
function CameraController:SetFieldOfView(fieldOfView)
	self._fieldOfView = fieldOfView
	if self:GetPerspective() ~= "FirstPerson" then return end
	if not self._isAiming then self._currentFieldOfView = fieldOfView end
	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = self._currentFieldOfView
	end
end

-- How wide the view is.
function CameraController:GetFieldOfView()
	return self._fieldOfView
end

return CameraController
