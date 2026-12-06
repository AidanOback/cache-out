-- The weapon in the player's hands: the first-person model, aiming, firing, reloading, recoil,
-- and the ammo counter. Firing here is only a request. The server decides what was hit.
local Theme = require(script.Parent.UITheme)
local C = Theme.Colors
local RecoilProfile = require(game:GetService("ReplicatedStorage").Shared.RecoilProfile)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)
local Attachments = require(ReplicatedStorage.Shared.WeaponAttachments)
local SightConfig = require(ReplicatedStorage.Shared.WeaponSightConfig)
local VisualConfig = require(ReplicatedStorage.Shared.WeaponVisualConfig)
local WeaponModels = require(ReplicatedStorage.Shared.WeaponModels)
local AbilityConfig = require(ReplicatedStorage.Shared.AbilityConfig)
local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local ScopeController = require(script.Parent.ScopeController)
local IronSightController = require(script.Parent.IronSightController)
local SensorController = require(script.Parent.SensorController)
local CombatFeedback = require(script.Parent.CombatFeedback)
local TracerController = require(script.Parent.TracerController)
local Audio = require(script.Parent.GameAudio)
local Menu = require(script.Parent.MenuState)
local Inspect = require(script.Parent.ItemInspect)
local VIEW_MODEL_BLEND_SPEED = 20

local WeaponController = {}
WeaponController.__index = WeaponController

-- Creates the controller.
function WeaponController.new(inputController, cameraController, inventoryController)
	local self = setmetatable({}, WeaponController)
	self._inputController = inputController
	self._cameraController = cameraController
	self._inventoryController = inventoryController
	self._weaponRequest = ReplicatedStorage:WaitForChild("WeaponRequest", 10)
	self._fireHeld = false
	self._nextShotAt = 0
	self._lastShotAt = 0
	self._shotIndex = 0
	self._challengeUntil = 0
	self._isAiming = false
	self._equippedId = nil
	self._knifeSwingAt = -math.huge
	self._reloadEndsAt = 0
	self._medkitEndsAt = 0
	self._aimBlend = 0
	self._viewModelOffset = VisualConfig.ViewOffset
	Audio.Start()
	self:_createHud()
	self:_connect()
	self:_updateEquipment()
	return self
end

-- Builds the ammo counter and reload text.
function WeaponController:_createHud()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "WeaponHud"
	screenGui.DisplayOrder = 2
	screenGui.IgnoreGuiInset = true
	screenGui.ResetOnSpawn = false
	screenGui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	self._scope = ScopeController.new(screenGui)
    self._sensor = SensorController.new(screenGui, self._weaponRequest)
    self._feedback = CombatFeedback.new(screenGui)
    self._tracers = TracerController.new()
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(1, 1)
	label.BackgroundColor3 = Theme.Colors.Panel
	Theme.Surface(label)
	label.BorderSizePixel = 0
	label.Font = Enum.Font.BuilderSansBold
	label.Position = UDim2.new(1, -20, 1, -76)
	label.Size = UDim2.new(0.32, 0, 0, 68)
	label.TextWrapped = true
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(260, 68)
	constraint.Parent = label
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 18
	label.Visible = false
	label.Parent = screenGui
	self._ammoLabel = label

end

-- Builds the first-person model for the item being held.
function WeaponController:_buildViewModel(weaponId)
	self._leftHanded = self._cameraController:GetLeftHanded()
	if self._viewModel then self._viewModel:Destroy(); self._viewModel = nil end
	if not weaponId then return end
	local model = WeaponModels.Build(weaponId, true, self._leftHanded)
	if not model then return end
	model:ScaleTo(VisualConfig.ViewScale)
	model.Parent = Workspace.CurrentCamera
	self._viewModel = model
	self._aimOffset = IronSightController.AimOffset(model, weaponId)
	self._viewParts, self._magazineParts = {}, {}
	self._viewTransparency = nil
	self._magazineMoved = false
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(self._viewParts, part)
			if part.Name:find("Magazine") then self._magazineParts[part] = part.CFrame end
		end
	end
	self._viewModelOffset = weaponId == "Fist" and (self._leftHanded and VisualConfig.LeftUnarmedViewOffset or VisualConfig.UnarmedViewOffset)
		or self._leftHanded and VisualConfig.LeftViewOffset or VisualConfig.ViewOffset
end

-- The server sent the latest state: update the held item, ammo and timers.
function WeaponController:_updateEquipment(state)
	if state then
		if state.EquipRevision ~= self._equipmentRevision then
			self._shotIndex, self._lastShotAt = 0, 0
			self._inspectAt = nil
			self:_setAiming(false)
			self._sensorHeld = false
			self._sensor:SetActive(false)
			self._equipmentRevision = state.EquipRevision
		end
		self._medkitEndsAt = state.MedkitEndsAt or 0
		local reloadEndsAt = state.ReloadEndsAt or 0
		if reloadEndsAt > 0 and self._reloadEndsAt ~= reloadEndsAt then Audio.Cue("Reload") end
		self._reloadEndsAt = reloadEndsAt
		self._reloadStartedAt = state.ReloadStartedAt or 0
		if self._reloadEndsAt > 0 then self:_setAiming(false) end
	end
	local item = self._inventoryController:GetEquippedItem()
	local weapon = item and Attachments.Apply(item.Id, item.Attachment)
	local weaponId = item and item.Id or nil
	local slot = self._inventoryController._equippedSlot
	if slot ~= self._lastEquippedSlot then self:_setAiming(false); self._lastEquippedSlot = slot end
	if weaponId ~= self._equippedId then
		self:_setAiming(false)
		self._sensor:SetActive(false)
		self._sensorHeld = false
		self._equippedId = weaponId
		self:_buildViewModel(weaponId)
		self._knifeSwingAt = -math.huge
	end
	if weapon then
		-- A fitted attachment is named next to the round count.
		local fitted = Attachments.Get(item.Attachment)
		self._ammoText = string.format("%d / ∞%s\n%s AMMO", item.LoadedAmmo, fitted and "   [" .. fitted.ShortName .. "]" or "", weapon.AmmoType:upper())
		self._ammoLabel.Text = self._ammoText
		self._ammoLabel.Visible = true
	else
		self._ammoLabel.Visible = false
	end
end

-- Starts or stops aiming down sights.
function WeaponController:_setAiming(isAiming)
	local item = self._inventoryController:GetEquippedItem()
	local weapon = item and Attachments.Apply(item.Id, item.Attachment)
	local before = self._isAiming
	self._isAiming = isAiming and weapon ~= nil and self._reloadEndsAt == 0 and self._medkitEndsAt == 0
	if before ~= self._isAiming and self._weaponRequest then self._weaponRequest:FireServer("Aim", self._isAiming) end
	local sight = item and SightConfig[item.Id]
	self._cameraController:SetAiming(self._isAiming, sight and sight.Fov or 72, sight and sight.Zoom)
	self._scope:SetActive(self._isAiming, item and item.Id)
	local gameplayHud = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("GameplayHud")
	if gameplayHud then gameplayHud:SetAttribute("Aiming", self._isAiming) end
end

-- Tries to fire one shot: checks it is allowed, tells the server, and plays the recoil and effects.
function WeaponController:_tryFire()
	if not self._weaponRequest or Menu.IsOpen() or self._inventoryController:IsOpen() or self._reloadEndsAt > 0 or self._medkitEndsAt > 0 then return end
	local item = self._inventoryController:GetEquippedItem()
	local weapon = item and Attachments.Apply(item.Id, item.Attachment)
	local now = os.clock()
	local melee = item and WeaponConfig.Melee[item.Id]
	if melee then
		if now < self._nextShotAt then return end
		local aim = self._cameraController:GetAimCFrame()
		self._nextShotAt = now + melee.Cooldown
		self._knifeSwingAt = now
		self._weaponRequest:FireServer("Fire", aim.Position, aim.LookVector)
		return
	end
	local challengeShot = weapon and weapon.SniperChallenge and Workspace:GetServerTimeNow() <= self._challengeUntil
	if not weapon then return end
	self._inspectAt = nil
	if item.LoadedAmmo <= 0 and not challengeShot then
		if now >= (self._nextReloadRequest or 0) then
			self._nextReloadRequest = now + 0.4
			self._weaponRequest:FireServer("Reload")
		end
		return
	end
	if not challengeShot and now < self._nextShotAt then return end
	local aimCFrame = self._cameraController:GetAimCFrame()
	self._weaponRequest:FireServer("Fire", aimCFrame.Position, aimCFrame.LookVector)
	Audio.Shot(item.Id)
	if not challengeShot then
		self._nextShotAt = now + 60 / weapon.Rpm
		self._shotIndex = RecoilProfile.NextIndex(self._shotIndex, self._lastShotAt, now, weapon)
		self._lastShotAt = now
		local recoil = RecoilProfile.Step(weapon, self._shotIndex, self._isAiming)
		self._cameraController:ApplyRecoil(recoil.X, recoil.Y)
	end
	self._challengeUntil = 0
end

-- Connects the fire, aim, reload and other keys, and updates the weapon every frame.
function WeaponController:_connect()
	-- Lets go of fire, aim and the sensor all at once.
	local function stopAiming()
		self._fireHeld = false
		self._sensorHeld = false
		self._sensor:SetActive(false)
		self:_setAiming(false)
	end
	Menu.Changed.Event:Connect(function()
		if Menu.IsOpen() then stopAiming() end
	end)
	UserInputService.WindowFocusReleased:Connect(stopAiming)
	Players.LocalPlayer.CharacterRemoving:Connect(stopAiming)
	self._inputController.ActionBegan:Connect(function(action)
		local item = self._inventoryController:GetEquippedItem()
		local ability = item and AbilityConfig[item.Id]
		local character = Players.LocalPlayer.Character
		local body = character and character:FindFirstChildOfClass("Humanoid")
		if action == "Jump" and ability and ability.Action == "DoubleJump" and body
			and body.FloorMaterial == Enum.Material.Air and self._weaponRequest then
			self._weaponRequest:FireServer("Ability", "DoubleJump")
		end
		if Menu.IsOpen() or self._inventoryController:IsOpen() then return end
		if action == "Inspect" and body and body.Health > 0 and self._reloadEndsAt == 0 and self._medkitEndsAt == 0 then
			self._fireHeld = false; self:_setAiming(false); self._inspectAt = os.clock(); return
		end
		if action == "Fire" or action == "Aim" or action == "Reload" then self._inspectAt = nil end
		if action == "Fire" and item and item.Id == "Medkit" then self._weaponRequest:FireServer("UseItem"); return end
		if action == "Aim" and item and item.Id == "HeartbeatSensor" then
            self:_setAiming(false); self._sensorHeld = true; self._sensor:SetActive(true); return
        end
        if action == "Aim" and item and item.Id == "Notebook" then self._inventoryController:OpenNotebook(); return end
		if action == "Aim" and ability and ability.Action == "Dash" and self._weaponRequest then
			self._weaponRequest:FireServer("Ability", "Dash", self._inputController:GetDashDirection())
			return
		end
		if action == "Fire" then self._fireHeld = true; self:_tryFire()
		elseif action == "Aim" then self:_setAiming(true)
		elseif action == "Reload" and self._weaponRequest then self._weaponRequest:FireServer("Reload") end
	end)
	self._inputController.ActionEnded:Connect(function(action)
		if action == "Fire" then self._fireHeld = false end
		if action == "Aim" then self:_setAiming(false); self._sensorHeld = false; self._sensor:SetActive(false) end
	end)
	self._inventoryController.StateChanged:Connect(function(state) self:_updateEquipment(state) end)
	if self._weaponRequest then
		self._weaponRequest.OnClientEvent:Connect(function(action, value, weaponId)
			if action == "Shots" then
				local first = value[1]
				if first and (first.IsBot or first.ShooterId ~= Players.LocalPlayer.UserId) then Audio.Shot(weaponId, first.Origin) end
				for _, shot in value do
					self._tracers:Draw(shot, self._viewModel, self._isAiming, self._leftHanded)
				end
			end
			if action == "State" then self._inventoryController:ApplyState(value)
			elseif action == "Challenge" then self._challengeUntil = value or 0 end
			if action == "Hit" then
				self._feedback:Hit(value)
				local now = os.clock()
				if value.Killed or now >= (self._nextHitCueAt or 0) then
					Audio.Cue(value.Killed and "Elimination" or "Hit", value.Headshot and 1.16 or 1)
					self._nextHitCueAt = now + 0.075
				end
			end
			if action == "SensorPulse" then self._sensor:Receive(value) end
			if action == "AbilityGranted" and value.Character == Players.LocalPlayer.Character then
				self._inputController:ApplyAbilityMotion(value.Velocity, value.Duration, value.ExitVelocity)
			end
		end)
	end
	RunService:BindToRenderStep("CacheOut_WeaponView", Enum.RenderPriority.Camera.Value + 3, function(deltaTime)
		self._aimBlend += math.clamp((self._isAiming and 1 or 0) - self._aimBlend, -deltaTime / CombatConfig.AimTransition, deltaTime / CombatConfig.AimTransition)
		if self._leftHanded ~= self._cameraController:GetLeftHanded() then self:_buildViewModel(self._equippedId) end
		local reloadProgress = self._reloadEndsAt > 0 and math.clamp((Workspace:GetServerTimeNow() - self._reloadStartedAt)
			/ WeaponConfig.ReloadDuration, 0, 1) or 0
		if self._reloadEndsAt > 0 then
			self._ammoLabel.Text = string.format("RELOADING  %.1fs", math.max(0, self._reloadEndsAt - Workspace:GetServerTimeNow()))
		end
		if self._medkitEndsAt > 0 then
			self._ammoLabel.Visible = true
			self._ammoLabel.Text = string.format("HEALING  %.1fs", math.max(0, self._medkitEndsAt - Workspace:GetServerTimeNow()))
		end
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			if self._isAiming or self._fireHeld or self._sensorHeld then stopAiming() end
		end
		if (self._isAiming or self._fireHeld or self._sensorHeld)
			and (self._inventoryController:IsOpen() or Players.LocalPlayer:GetAttribute("RaidStartLocked") == true) then stopAiming() end
        if Players.LocalPlayer:GetAttribute("InRound") ~= true and self._sensorHeld then stopAiming() end
		local item = self._inventoryController:GetEquippedItem()
		local weapon = item and Attachments.Apply(item.Id, item.Attachment)
		if self._fireHeld and weapon and weapon.Automatic then self:_tryFire() end
		local camera = Workspace.CurrentCamera
		self._tracers:Update(deltaTime)
		if camera then
			self._scope:Update(camera, deltaTime)
			self._sensor:Update(camera)
		end
		if self._viewModel and camera then
			if self._viewModel.Parent ~= camera then self._viewModel.Parent = camera end
			local visible = humanoid and humanoid.Health > 0 and self._cameraController:GetPerspective() == "FirstPerson"
				and not self._inventoryController:IsOpen()
			local transparency = IronSightController.Transparency(visible, self._equippedId == "Sniper", self._aimBlend)
			if self._viewTransparency ~= transparency then
				self._viewTransparency = transparency
				for _, part in self._viewParts do part.LocalTransparencyModifier = transparency end
			end
			if not visible then return end
			local movement = humanoid and humanoid.MoveDirection.Magnitude or 0
			local bob = math.sin(os.clock() * 9) * VisualConfig.BobAmount * movement
			local mouse = UserInputService:GetMouseDelta()
			local swayX = math.clamp(mouse.X * VisualConfig.SwayAmount, -0.035, 0.035)
			local swayY = math.clamp(mouse.Y * VisualConfig.SwayAmount, -0.025, 0.025)
			local kick = math.max(0, 1 - (os.clock() - self._lastShotAt) / 0.12) * 0.09
			local side = self._leftHanded and -1 or 1
			local baseOffset = self._equippedId == "Fist" and (self._leftHanded and VisualConfig.LeftUnarmedViewOffset or VisualConfig.UnarmedViewOffset)
				or self._leftHanded and VisualConfig.LeftViewOffset or VisualConfig.ViewOffset
			local targetOffset = baseOffset * CFrame.new(-swayX, bob + swayY, kick)
			if self._inspectAt and not self._isAiming and reloadProgress == 0 then
				targetOffset *= Inspect.Pose(os.clock() - self._inspectAt, self._leftHanded, self._equippedId == "Fist")
			end
			local melee = item and WeaponConfig.Melee[item.Id]
			if melee then
				local progress = math.clamp((os.clock() - self._knifeSwingAt) / melee.SwingDuration, 0, 1)
				local swing = math.sin(progress * math.pi)
				if item.Id == "Fist" then
					targetOffset *= CFrame.new(-0.2 * side * swing, 0.1 * swing, -0.72 * swing)
						* CFrame.Angles(math.rad(-8) * swing, 0, math.rad(-8) * side * swing)
				else
					targetOffset *= CFrame.new(-0.48 * side * swing, 0.15 * swing, -0.42 * swing)
						* CFrame.Angles(math.rad(-18) * swing, math.rad(38) * side * swing, math.rad(-55) * side * swing)
				end
			end
			local reloadWave = math.sin(reloadProgress * math.pi)
			targetOffset *= CFrame.new(0, -0.18 * reloadWave, 0.15 * reloadWave)
				* CFrame.Angles(math.rad(-12) * reloadWave, 0, math.rad(24) * side * reloadWave)
			local blendAlpha = 1 - math.exp(-VIEW_MODEL_BLEND_SPEED * deltaTime)
			self._viewModelOffset = self._viewModelOffset:Lerp(targetOffset, blendAlpha)
			local pose = IronSightController.Pose(self._viewModelOffset, self._aimOffset, self._aimBlend,
				self._equippedId == "Sniper", side, kick)
			local viewFrame = camera.CFrame * pose
			self._viewModel:PivotTo(viewFrame)
			if reloadWave ~= 0 or self._magazineMoved then
				local magazineOffset = CFrame.new(0, -0.45 * reloadWave, 0)
				for part, localFrame in self._magazineParts do part.CFrame = viewFrame * localFrame * magazineOffset end
				self._magazineMoved = reloadWave ~= 0
			end
		end
	end)
end

return WeaponController
