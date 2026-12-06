-- Turns key presses and mouse clicks into game actions (move, sprint, slide, crouch, jump,
-- fire and so on) and moves the player's character. Key bindings can be changed in Settings.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local BuffConfig = require(ReplicatedStorage.Shared.BuffConfig)
local MovementRules = require(ReplicatedStorage.Shared.MovementRules)
local MomentumMotor = require(script.Parent.MomentumMotor)

local ACTION_PREFIX = "CacheOut_"
local BLOCK_DEFAULT_ACTION = ACTION_PREFIX .. "BlockDefaultKeyboardControls"
local INPUT_PRIORITY = Enum.ContextActionPriority.High.Value + 1
local WHEEL_UP, WHEEL_DOWN = { Name = "WheelUp" }, { Name = "WheelDown" }

local ACTION_DEFINITIONS = {
	{ name = "Forward", label = "Move Forward", keys = { Enum.KeyCode.W, Enum.KeyCode.Up } },
	{ name = "Backward", label = "Move Backward", keys = { Enum.KeyCode.S, Enum.KeyCode.Down } },
	{ name = "Left", label = "Move Left", keys = { Enum.KeyCode.A, Enum.KeyCode.Left } },
	{ name = "Right", label = "Move Right", keys = { Enum.KeyCode.D, Enum.KeyCode.Right } },
	{ name = "Jump", label = "Jump", keys = { Enum.KeyCode.Space, Enum.KeyCode.Unknown } },
	{ name = "Sprint", label = "Sprint", keys = { Enum.KeyCode.LeftControl, Enum.KeyCode.Unknown } },
	{ name = "Slide", label = "Slide / Hold Crouch", keys = { Enum.KeyCode.C, Enum.KeyCode.Unknown } },
	{ name = "Perspective", label = "Toggle Perspective", keys = { Enum.KeyCode.T, Enum.KeyCode.Unknown } },
	{ name = "Interact", label = "Interact / Pick Up", keys = { Enum.KeyCode.F, Enum.KeyCode.Unknown } },
	{ name = "Inventory", label = "Field Inventory", keys = { Enum.KeyCode.E, Enum.KeyCode.Unknown } },
	{ name = "Drop", label = "Drop Equipped Item", keys = { Enum.KeyCode.G, Enum.KeyCode.Unknown } },
	{ name = "Fire", label = "Fire Weapon", keys = { Enum.UserInputType.MouseButton1, Enum.KeyCode.Unknown } },
	{ name = "Aim", label = "Aim / Scope", keys = { Enum.UserInputType.MouseButton2, Enum.KeyCode.Unknown } },
	{ name = "Reload", label = "Reload Weapon", keys = { Enum.KeyCode.R, Enum.KeyCode.Unknown } },
	{ name = "Inspect", label = "Inspect Held Item", keys = { Enum.KeyCode.V, Enum.KeyCode.Unknown } },
	{ name = "RangeAmmo", label = "Range Infinite Ammo", keys = { Enum.KeyCode.B, Enum.KeyCode.Unknown } },
	{ name = "Help", label = "How To Play", keys = { Enum.KeyCode.P, Enum.KeyCode.Unknown } },
	{ name = "NextSlot", label = "Next Item", keys = { WHEEL_DOWN, Enum.KeyCode.Unknown } },
	{ name = "PreviousSlot", label = "Previous Item", keys = { WHEEL_UP, Enum.KeyCode.Unknown } },
	{ name = "ItemSlot1", label = "Item Slot 1", keys = { Enum.KeyCode.One, Enum.KeyCode.Unknown } },
	{ name = "ItemSlot2", label = "Item Slot 2", keys = { Enum.KeyCode.Two, Enum.KeyCode.Unknown } },
	{ name = "ItemSlot3", label = "Item Slot 3", keys = { Enum.KeyCode.Three, Enum.KeyCode.Unknown } },
	{ name = "ItemSlot4", label = "Item Slot 4", keys = { Enum.KeyCode.Four, Enum.KeyCode.Unknown } },
	{ name = "ItemSlot5", label = "Item Slot 5", keys = { Enum.KeyCode.Five, Enum.KeyCode.Unknown } },
}

local MOVEMENT_DIRECTIONS = {
	Forward = Vector3.new(0, 0, -1),
	Backward = Vector3.new(0, 0, 1),
	Left = Vector3.new(-1, 0, 0),
	Right = Vector3.new(1, 0, 0),
}

local ALLOWED_KEY_CODES = {
	WHEEL_UP, WHEEL_DOWN,
	Enum.KeyCode.A, Enum.KeyCode.B, Enum.KeyCode.C, Enum.KeyCode.D, Enum.KeyCode.E,
	Enum.KeyCode.F, Enum.KeyCode.G, Enum.KeyCode.H, Enum.KeyCode.I, Enum.KeyCode.J,
	Enum.KeyCode.K, Enum.KeyCode.L, Enum.KeyCode.N, Enum.KeyCode.O,
	Enum.KeyCode.P, Enum.KeyCode.Q, Enum.KeyCode.R, Enum.KeyCode.S, Enum.KeyCode.T,
	Enum.KeyCode.U, Enum.KeyCode.V, Enum.KeyCode.W, Enum.KeyCode.X, Enum.KeyCode.Y,
	Enum.KeyCode.Z,
	Enum.KeyCode.Zero, Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three,
	Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven,
	Enum.KeyCode.Eight, Enum.KeyCode.Nine,
	Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right,
	Enum.KeyCode.Space, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift,
	Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl,
	Enum.KeyCode.LeftAlt, Enum.KeyCode.RightAlt,
	Enum.KeyCode.Tab,
	Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2,
}

local allowedKeyLookup = {}
for _, keyCode in ALLOWED_KEY_CODES do
	allowedKeyLookup[keyCode] = true
end

local InputController = {}
InputController.__index = InputController

-- Sets up every action and starts listening for input.
function InputController.new(cameraController)
	local self = setmetatable({}, InputController)
	self._cameraController = cameraController
	self._enabled = true
	self._movementEnabled = true
	self._inventoryOpen = false
	self._toggleSprint = true
	self._sprinting = true
	self._sliding = false
	self._crouching = false
	self._jumpBoostUntil = 0
	self._jumpBoostSpeed = 0
	self._jumpBoostDirection = Vector3.zero
	self._abilityUntil = 0
	self._momentumMotor = MomentumMotor.new()
	self._slideBufferedUntil = 0
	self._slideStartedAt = 0
	self._slideDirection = Vector3.zero
	self._pressedKeys = {}
	self._keybinds = {}
	self._actionBeganEvent = Instance.new("BindableEvent")
	self.ActionBegan = self._actionBeganEvent.Event
	self._actionEndedEvent = Instance.new("BindableEvent")
	self.ActionEnded = self._actionEndedEvent.Event
	self._keybindChangedEvent = Instance.new("BindableEvent")
	self.KeybindChanged = self._keybindChangedEvent.Event

	for _, definition in ACTION_DEFINITIONS do
		self._keybinds[definition.name] = table.clone(definition.keys)
		self._pressedKeys[definition.name] = {}
	end

	local defaultKeys = {}
	for _, definition in ACTION_DEFINITIONS do
		for _, keyCode in definition.keys do
			if keyCode ~= Enum.KeyCode.Unknown and keyCode.EnumType == Enum.KeyCode then
				table.insert(defaultKeys, keyCode)
			end
		end
	end

	ContextActionService:BindActionAtPriority(
		BLOCK_DEFAULT_ACTION,
		-- Swallows these key presses so Roblox's own built-in actions for them do not also happen (unless the player is typing).
		function()
			if UserInputService:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value,
		table.unpack(defaultKeys)
	)

	for _, definition in ACTION_DEFINITIONS do
		self:_bindAction(definition.name)
	end

	RunService:BindToRenderStep(ACTION_PREFIX .. "Movement", Enum.RenderPriority.Input.Value + 1, function(deltaTime)
		self:_updateMovement(deltaTime)
	end)
	Players.LocalPlayer.CharacterAdded:Connect(function()
		self:_resetStance()
		for _, pressed in self._pressedKeys do table.clear(pressed) end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		local movementEnabled = self._movementEnabled
		self:SetMovementEnabled(false)
		self._movementEnabled = movementEnabled
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseWheel then return end
		local key = self:GetWheelBinding(input.Position.Z)
		for action, bindings in self._keybinds do
			if table.find(bindings, key) then
				self:_handleAction(action, Enum.UserInputState.Begin, { KeyCode = key })
				self:_handleAction(action, Enum.UserInputState.End, { KeyCode = key })
			end
		end
	end)
	self:_applyWalkSpeed()

	return self
end

-- True if any key bound to this action is being held.
function InputController:_isActionPressed(actionName)
	for _, isPressed in self._pressedKeys[actionName] do
		if isPressed then
			return true
		end
	end
	return false
end

-- The player's character parts that movement needs.
function InputController:_getCharacterParts()
	local character = Players.LocalPlayer.Character
	if not character then
		return nil, nil
	end
	return character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart")
end

-- How much faster the player moves from a kill or assist reward. 1 means no boost. The server
-- sets the boost and when it ends. It only counts during a raid.
function InputController.BuffSpeed(player, now)
	local endsAt, speed = player:GetAttribute("BuffEndsAt"), player:GetAttribute("BuffSpeed")
	if player:GetAttribute("InRound") ~= true or type(endsAt) ~= "number" or type(speed) ~= "number" or now >= endsAt then return 1 end
	return math.clamp(speed, 1, BuffConfig.MaxSpeedMultiplier)
end

-- Sets walking speed for the current state: sprinting, crouching, carrying a faster item, or
-- boosted by a kill. This runs every frame the player is on the ground.
function InputController:_applyWalkSpeed()
	local humanoid = self:_getCharacterParts()
	if humanoid and not self._sliding then
		humanoid.WalkSpeed = self._crouching and MovementConfig.CrouchWalkSpeed
			or (os.clock() < self._jumpBoostUntil and self._jumpBoostSpeed)
			or ((self._sprinting and MovementConfig.SprintWalkSpeed or MovementConfig.NormalWalkSpeed)
				* (MovementConfig.EquipmentSpeedMultipliers[self._equippedItemId] or 1)
				* InputController.BuffSpeed(Players.LocalPlayer, Workspace:GetServerTimeNow()))
	end
end

-- Starts or stops crouching.
function InputController:_setCrouching(enabled)
	if self._crouching == enabled then return end
	self._crouching = enabled
	if enabled then
		local humanoid = self:_getCharacterParts()
		if humanoid then
			self._crouchHumanoid = humanoid
			self._standingHipHeight = humanoid.HipHeight
			humanoid.HipHeight = math.max(0, humanoid.HipHeight - MovementConfig.CrouchHipHeightDrop)
		end
	elseif self._crouchHumanoid then
		if self._crouchHumanoid.Parent then self._crouchHumanoid.HipHeight = self._standingHipHeight end
		self._crouchHumanoid = nil
	end
	self._cameraController:SetCrouching(enabled)
	self:_applyWalkSpeed()
end

-- Puts the player back to plain standing: no slide, no crouch, no leftover speed.
function InputController:_resetStance()
	self._jumpBoostUntil = 0
	self._airVelocity = nil
	self._slideBufferedUntil = 0
	self._momentumMotor:Clear()
	self:_stopAbilityMotion()
	if not self._toggleSprint then self._sprinting = false end
	self:_stopSlide()
	self:_setCrouching(false)
	self:_applyWalkSpeed()
end

-- Ends a slide.
function InputController:_stopSlide()
	if not self._sliding then
		return
	end

	self._sliding = false
	self._cameraController:SetSliding(false)
	local humanoid = self:_getCharacterParts()
	if humanoid then
		humanoid.AutoRotate = true
	end
	self:_applyWalkSpeed()
end

-- Starts a slide, if the player is moving fast enough on the ground.
function InputController:_startSlide()
	local humanoid, rootPart = self:_getCharacterParts()
	if not humanoid or not rootPart then return end
	if humanoid.FloorMaterial == Enum.Material.Air then
		self._slideBufferedUntil = os.clock() + MovementConfig.LandingSlideBuffer
		return
	end
	self._slideBufferedUntil = 0

	local horizontalVelocity = Vector3.new(rootPart.AssemblyLinearVelocity.X, 0, rootPart.AssemblyLinearVelocity.Z)
	if not MovementRules.ShouldSlide(horizontalVelocity.Magnitude, true) then
		self:_setCrouching(true)
		return
	end
	self:_setCrouching(false)
	self._momentumMotor:Clear()
	self._airVelocity = nil
	self._jumpBoostUntil = 0
	local forward = self._cameraController:GetMovementCFrame().LookVector
	self._slideDirection = horizontalVelocity.Magnitude > 2 and horizontalVelocity.Unit
		or Vector3.new(forward.X, 0, forward.Z).Unit
	self._slideStartedAt = os.clock()
	self._slideEntrySpeed = math.clamp(horizontalVelocity.Magnitude, MovementConfig.SlideStartSpeed, MovementConfig.MaximumMomentumSpeed)
	self._sliding = true
	self._cameraController:SetSliding(true)
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = false
	rootPart.CFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + self._slideDirection, Vector3.yAxis)
end

-- Jumping out of a slide keeps the slide's speed for a moment.
function InputController:_jumpFromSlide()
	local humanoid, root = self:_getCharacterParts()
	local timestamp = os.clock()
	local elapsed = timestamp - self._slideStartedAt
	local direction = self._slideDirection
	self:_stopSlide()
	if not humanoid or not root then return end
	if humanoid.FloorMaterial ~= Enum.Material.Air then
		local speed = math.min(MovementConfig.MaximumMomentumSpeed,
			MovementRules.SlideSpeed(elapsed, self._slideEntrySpeed))
		self._jumpBoostSpeed = speed
		self._jumpBoostDirection = direction
		self._jumpBoostUntil = os.clock() + MovementConfig.SlideJumpCarryDuration
		root.AssemblyLinearVelocity = Vector3.new(direction.X * speed, root.AssemblyLinearVelocity.Y, direction.Z * speed)
		self:_applyWalkSpeed()
	end
	humanoid.Jump = true
end

-- Every bound key press and release arrives here and is turned into an action.
function InputController:_handleAction(actionName, inputState, inputObject)
	if UserInputService:GetFocusedTextBox() then
		if self._pressedKeys[actionName] then table.clear(self._pressedKeys[actionName]) end
		self._actionEndedEvent:Fire(actionName)
		return Enum.ContextActionResult.Pass
	end
	if not self._enabled then
		if inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			self._actionEndedEvent:Fire(actionName)
		end
		return (actionName == "Fire" or actionName == "Aim") and Enum.ContextActionResult.Pass or Enum.ContextActionResult.Sink
	end

	local began = inputState == Enum.UserInputState.Begin
	local ended = inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel
	if not began and not ended then
		return Enum.ContextActionResult.Sink
	end

	self._pressedKeys[actionName][inputObject.KeyCode] = began
	if Players.LocalPlayer:GetAttribute("RaidStartLocked") == true and actionName ~= "Inventory" and actionName ~= "Perspective" and actionName ~= "Inspect" and actionName ~= "Help" then
		if ended then self._actionEndedEvent:Fire(actionName) end
		return Enum.ContextActionResult.Sink
	end
	if self._inventoryOpen and actionName ~= "Inventory" and actionName ~= "Help" and not MOVEMENT_DIRECTIONS[actionName]
		and actionName ~= "Jump" and actionName ~= "Sprint" and actionName ~= "Slide" then
		if ended then self._actionEndedEvent:Fire(actionName) end
		return (actionName == "Fire" or actionName == "Aim") and Enum.ContextActionResult.Pass or Enum.ContextActionResult.Sink
	end
	if not self._movementEnabled and actionName ~= "Inventory" and actionName ~= "Help" then
		if ended then self._actionEndedEvent:Fire(actionName) end
		return (actionName == "Fire" or actionName == "Aim") and Enum.ContextActionResult.Pass or Enum.ContextActionResult.Sink
	end

	if began then
		self._actionBeganEvent:Fire(actionName)
	elseif ended then
		self._actionEndedEvent:Fire(actionName)
	end

	if actionName == "Sprint" then
		if self._toggleSprint then
			if began then
				self._sprinting = not self._sprinting
				self:_applyWalkSpeed()
			end
		else
			self._sprinting = self:_isActionPressed("Sprint")
			self:_applyWalkSpeed()
		end
	elseif actionName == "Slide" then
		if began then
			if self._sliding then self:_stopSlide() else self:_startSlide() end
		elseif ended and not self:_isActionPressed("Slide") then
			self:_setCrouching(false)
		end
	elseif actionName == "Jump" and began and self._sliding then
		self:_jumpFromSlide()
	elseif actionName == "Jump" and began and self._crouching then
		self:_setCrouching(false)
	elseif actionName == "Perspective" and began then
		self._cameraController:CyclePerspective()
	end

	return (actionName == "Fire" or actionName == "Aim") and Enum.ContextActionResult.Pass or Enum.ContextActionResult.Sink
end

-- Connects an action to its current keys.
function InputController:_bindAction(actionName)
	local boundActionName = ACTION_PREFIX .. actionName
	ContextActionService:UnbindAction(boundActionName)

	local keys = {}
	for _, keyCode in self._keybinds[actionName] do
		if keyCode ~= Enum.KeyCode.Unknown and keyCode ~= WHEEL_UP and keyCode ~= WHEEL_DOWN then
			table.insert(keys, keyCode)
		end
	end

	if #keys == 0 then
		return
	end

	ContextActionService:BindActionAtPriority(
		boundActionName,
		-- Passes the key press on to the handler above.
		function(_, inputState, inputObject)
			return self:_handleAction(actionName, inputState, inputObject)
		end,
		false,
		INPUT_PRIORITY,
		table.unpack(keys)
	)
end

-- Runs every frame during a slide: slows it down and ends it when it is over.
function InputController:_updateSlide(humanoid, rootPart)
	local elapsed = os.clock() - self._slideStartedAt
	if elapsed >= MovementConfig.SlideDuration or humanoid.FloorMaterial == Enum.Material.Air then
		self:_stopSlide()
		return
	end

	local speed = MovementRules.SlideSpeed(elapsed, self._slideEntrySpeed)
	rootPart.AssemblyLinearVelocity = Vector3.new(
		self._slideDirection.X * speed,
		rootPart.AssemblyLinearVelocity.Y,
		self._slideDirection.Z * speed
	)
	humanoid:Move(Vector3.zero, false)
end

-- Runs every frame: moves the character according to the keys held.
function InputController:_updateMovement(deltaTime)
	local humanoid, rootPart = self:_getCharacterParts()
	if Players.LocalPlayer:GetAttribute("RaidStartLocked") == true then
		if not self._deploymentLocked then self:_resetStance(); self._deploymentLocked = true end
		if humanoid then humanoid:Move(Vector3.zero, false); humanoid.Jump = false end
		self._cameraController:SetMotionSpeed(0)
		self._cameraController:SetSprinting(false)
		return
	end
	self._deploymentLocked = false
	local velocity = rootPart and rootPart.AssemblyLinearVelocity or Vector3.zero
	self._cameraController:SetMotionSpeed(self._enabled and self._movementEnabled
		and math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z + velocity.Y * velocity.Y * 0.25) or 0)
	local moving = self:_isActionPressed("Forward") or self:_isActionPressed("Backward")
		or self:_isActionPressed("Left") or self:_isActionPressed("Right")
	self._cameraController:SetSprinting(self._sprinting and moving and self._enabled and self._movementEnabled
		and not self._crouching and not self._sliding and humanoid ~= nil and humanoid.Health > 0)
	if not humanoid or not rootPart then
		return
	end
	if self._speedHumanoid ~= humanoid then
		self._speedHumanoid = humanoid
		self:_applyWalkSpeed()
	end
	if humanoid.Health <= 0 then self:_resetStance(); return end
	if self._jumpBoostUntil > 0 and os.clock() >= self._jumpBoostUntil then
		self._jumpBoostUntil = 0
		self:_applyWalkSpeed()
	end

	if not self._enabled or not self._movementEnabled then
		humanoid:Move(Vector3.zero, false)
		return
	end
	local climbing = humanoid:GetState() == Enum.HumanoidStateType.Climbing
	if climbing then
		-- Climbing counts as "not on the floor", but it must not use the in-air steering.
		-- Roblox needs the normal movement keys to climb up and down.
		self:_stopSlide()
		if self._crouching then self:_setCrouching(false) end
		if self._abilityUntil > 0 then self:_stopAbilityMotion() end
		self._airVelocity, self._jumpBoostUntil, self._slideBufferedUntil = nil, 0, 0
		self._momentumMotor:Clear()
	end
	if os.clock() < self._abilityUntil then
		rootPart.AssemblyLinearVelocity = self._abilityVelocity
		humanoid:Move(Vector3.zero, false)
		return
	end
	if self._abilityUntil > 0 then
		self:_stopAbilityMotion()
	end
	if humanoid.FloorMaterial ~= Enum.Material.Air and not self._sliding and os.clock() < self._slideBufferedUntil then
		if self._airVelocity then rootPart.AssemblyLinearVelocity = Vector3.new(self._airVelocity.X, rootPart.AssemblyLinearVelocity.Y, self._airVelocity.Z) end
		self:_startSlide()
	end
	if os.clock() < self._jumpBoostUntil and humanoid.FloorMaterial == Enum.Material.Air then
		local current = rootPart.AssemblyLinearVelocity
		local horizontal = Vector3.new(current.X, 0, current.Z)
		local direction = horizontal.Magnitude > 0.01 and horizontal.Unit or self._jumpBoostDirection
		local speed = math.max(horizontal.Magnitude, self._jumpBoostSpeed)
		rootPart.AssemblyLinearVelocity = Vector3.new(direction.X * speed, current.Y, direction.Z * speed)
	end

	if self._sliding then
		self:_updateSlide(humanoid, rootPart)
	else
		local localDirection = Vector3.zero
		for actionName, direction in MOVEMENT_DIRECTIONS do
			if self:_isActionPressed(actionName) then
				localDirection += direction
			end
		end

		if localDirection.Magnitude > 1 then
			localDirection = localDirection.Unit
		end

		local worldDirection = self._cameraController:GetMovementCFrame():VectorToWorldSpace(localDirection)
		if climbing then
			humanoid:Move(worldDirection, false)
		elseif humanoid.FloorMaterial == Enum.Material.Air then
			local carried = self._airVelocity or rootPart.AssemblyLinearVelocity
			local current = Vector3.new(carried.X, rootPart.AssemblyLinearVelocity.Y, carried.Z)
			self._airVelocity = self._momentumMotor:Set(rootPart, MovementRules.AirVelocity(current,
				worldDirection, humanoid.WalkSpeed, deltaTime or 1 / 60), deltaTime or 1 / 60)
			rootPart.AssemblyLinearVelocity = self._airVelocity
			humanoid:Move(Vector3.zero, false)
		else
			if self._airVelocity then
				rootPart.AssemblyLinearVelocity = Vector3.new(worldDirection.X * humanoid.WalkSpeed,
					rootPart.AssemblyLinearVelocity.Y, worldDirection.Z * humanoid.WalkSpeed)
			end
			self._airVelocity = nil
			self._jumpBoostUntil = 0
			self._momentumMotor:Clear()
			self:_applyWalkSpeed()
			humanoid:Move(worldDirection, false)
		end
	end

	humanoid.Jump = self:_isActionPressed("Jump")
end

-- The list of all actions and their default keys, for the Settings menu.
function InputController:GetActionDefinitions()
	return ACTION_DEFINITIONS
end

-- The pretend "key" that stands for scrolling the mouse wheel up or down.
function InputController:GetWheelBinding(delta) return delta > 0 and WHEEL_UP or WHEEL_DOWN end

-- The key currently bound to an action.
function InputController:GetKeybind(actionName, slot)
	return self._keybinds[actionName][slot]
end

-- True if this key is allowed to be bound.
function InputController:IsAllowedKey(keyCode)
	return allowedKeyLookup[keyCode] == true
end

-- True if another action already uses this key.
function InputController:IsKeyInUse(keyCode, excludedAction, excludedSlot)
	if keyCode == Enum.KeyCode.Unknown then
		return false
	end

	for actionName, keys in self._keybinds do
		for slot, boundKey in keys do
			if boundKey == keyCode and (actionName ~= excludedAction or slot ~= excludedSlot) then
				return true
			end
		end
	end

	return false
end

-- Binds a key to an action.
function InputController:SetKeybind(actionName, slot, keyCode)
	if actionName == "Slide" then self:_setCrouching(false) end
	self._keybinds[actionName][slot] = keyCode
	table.clear(self._pressedKeys[actionName])
	self:_bindAction(actionName)
	self._keybindChangedEvent:Fire(actionName)
end

-- Chooses whether sprint is held down or switched on and off with one press.
function InputController:SetToggleSprint(enabled)
	if self._toggleSprint == enabled then return end
	self._toggleSprint = enabled
	self._sprinting = enabled
	table.clear(self._pressedKeys.Sprint)
	self:_applyWalkSpeed()
end

-- True if sprint is switched on and off with one press.
function InputController:GetToggleSprint()
	return self._toggleSprint
end

-- Simple questions other scripts ask about what the player is doing.
function InputController:IsSliding()
	return self._sliding
end

-- True if the player is crouching.
function InputController:IsCrouching()
	return self._crouching
end

-- Tells this script what the player is holding, because some items change walking speed.
function InputController:SetEquippedItemId(itemId)
	self._equippedItemId = itemId
	self:_applyWalkSpeed()
end

-- The id of the item the player is holding.
function InputController:GetEquippedItemId()
	return self._equippedItemId
end

-- Stops a dash that is under way.
function InputController:_stopAbilityMotion()
	if self._abilityForce then self._abilityForce:Destroy(); self._abilityForce = nil end
	if self._abilityAttachment then self._abilityAttachment:Destroy(); self._abilityAttachment = nil end
	if self._abilityUntil > 0 and self._abilityRoot and self._abilityRoot.Parent then
		self._abilityRoot.AssemblyLinearVelocity = self._abilityExitVelocity or Vector3.zero
	end
	self._abilityUntil = 0
	self._abilityRoot = nil
end

-- Pushes the character at a set speed for a short time. Used for the dash and double jump.
function InputController:ApplyAbilityMotion(velocity, duration, exitVelocity)
	if not self._enabled or not self._movementEnabled then return end
	self:_stopAbilityMotion()
	self:_stopSlide()
	self:_setCrouching(false)
	local _, root = self:_getCharacterParts()
	if not root then return end
	root.AssemblyLinearVelocity = velocity
	if duration > 0 then
		self._momentumMotor:Clear()
		self._airVelocity = nil
		self._jumpBoostUntil = 0
		self._abilityVelocity = velocity
		self._abilityExitVelocity = exitVelocity or Vector3.zero
		self._abilityUntil = os.clock() + duration
		self._abilityRoot = root
		local attachment = Instance.new("Attachment")
		attachment.Name = "CacheOutDashAttachment"
		attachment.Parent = root
		local force = Instance.new("LinearVelocity")
		force.Name = "CacheOutDashVelocity"
		force.Attachment0 = attachment
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		force.ForceLimitsEnabled = false
		force.VectorVelocity = velocity
		force.Parent = root
		self._abilityAttachment, self._abilityForce = attachment, force
		-- Tidying up is also put on a timer, so a dash can never be left pushing the player if a frame is missed.
		task.delay(duration, function()
			if self._abilityForce == force then self:_stopAbilityMotion() end
		end)
		self:_applyWalkSpeed()
	end
end

-- Which way a dash goes: down if slide is held, up if jump is held, otherwise the way the movement keys point (or straight ahead).
function InputController:GetDashDirection()
	if self:_isActionPressed("Slide") then return -Vector3.yAxis end
	if self:_isActionPressed("Jump") then return Vector3.yAxis end
	local direction = Vector3.zero
	for action, axis in MOVEMENT_DIRECTIONS do
		if self:_isActionPressed(action) then direction += axis end
	end
	if direction.Magnitude > 0 then
		return self._cameraController:GetMovementCFrame():VectorToWorldSpace(direction.Unit)
	end
	return self._cameraController:GetAimCFrame().LookVector
end

-- Called when the inventory opens or closes, so held keys do not get stuck.
function InputController:SetInventoryOpen(open)
	self._inventoryOpen = open
	if open then
		for _, action in { "Fire", "Aim", "Interact" } do
			table.clear(self._pressedKeys[action])
			self._actionEndedEvent:Fire(action)
		end
	end
end

-- Turns movement on or off (off during menus and the countdown).
function InputController:SetMovementEnabled(enabled)
	self._movementEnabled = enabled
	if not enabled then
		self._actionEndedEvent:Fire("Fire")
		self._actionEndedEvent:Fire("Aim")
		self._actionEndedEvent:Fire("Interact")
		for actionName in MOVEMENT_DIRECTIONS do
			table.clear(self._pressedKeys[actionName])
		end
		table.clear(self._pressedKeys.Jump)
		table.clear(self._pressedKeys.Slide)
		table.clear(self._pressedKeys.Interact)
		self:_resetStance()
	end
end

-- Turns all input on or off.
function InputController:SetEnabled(enabled)
	self._enabled = enabled
	if not enabled then
		self._actionEndedEvent:Fire("Fire")
		self._actionEndedEvent:Fire("Aim")
		for _, pressedKeys in self._pressedKeys do
			table.clear(pressedKeys)
		end
		self:_resetStance()
	end
end

return InputController
