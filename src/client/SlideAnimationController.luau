-- Poses the character's body while sliding and crouching.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local BLEND_SPEED = 14

local SlideAnimationController = {}
SlideAnimationController.__index = SlideAnimationController

-- Creates the controller and follows the player's character.
function SlideAnimationController.new(inputController)
	local self = setmetatable({}, SlideAnimationController)
	self._inputController = inputController
	self._blendWeight = 0
	self._crouchWeight = 0
	self._joints = {}
	self._humanoid = nil
	self._animateScript = nil
	self._wasSliding = false

	local player = Players.LocalPlayer
	-- Gets a new character ready.
	local function prepareCharacter(character)
		self:_cacheJoints(character)
		character:GetAttributeChangedSignal("BlockyAppearanceReady"):Connect(function()
			if character:GetAttribute("BlockyAppearanceReady") then
				self:_cacheJoints(character)
			end
		end)
	end

	player.CharacterAdded:Connect(function(character)
		prepareCharacter(character)
	end)
	if player.Character then
		prepareCharacter(player.Character)
	end

	RunService.PreSimulation:Connect(function(deltaTime)
		self:_update(deltaTime)
	end)

	return self
end

-- Finds the character's joints (hips, knees and so on) so they can be posed.
function SlideAnimationController:_cacheJoints(character)
	local humanoid = character:WaitForChild("Humanoid")
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		warn("Cache Out slide pose requires an R15 character")
		self._joints = {}
		return
	end

	local lowerTorso = character:WaitForChild("LowerTorso")
	local upperTorso = character:WaitForChild("UpperTorso")
	local leftUpperLeg = character:WaitForChild("LeftUpperLeg")
	local rightUpperLeg = character:WaitForChild("RightUpperLeg")
	local leftLowerLeg = character:WaitForChild("LeftLowerLeg")
	local rightLowerLeg = character:WaitForChild("RightLowerLeg")

	self._joints = {
		root = lowerTorso:FindFirstChild("Root"),
		waist = lowerTorso:FindFirstChild("Waist"),
		leftHip = leftUpperLeg:FindFirstChild("LeftHip"),
		rightHip = rightUpperLeg:FindFirstChild("RightHip"),
		leftKnee = leftLowerLeg:FindFirstChild("LeftKnee"),
		rightKnee = rightLowerLeg:FindFirstChild("RightKnee"),
		leftShoulder = upperTorso:FindFirstChild("LeftShoulder"),
		rightShoulder = upperTorso:FindFirstChild("RightShoulder"),
	}
	self._humanoid = humanoid
	self._animateScript = character:FindFirstChild("Animate")
	self._wasSliding = false
	self._blendWeight = 0
	self._crouchWeight = 0
end

-- Runs every frame: eases the body into the slide or crouch pose and back out.
function SlideAnimationController:_update(deltaTime)
	local isSliding = self._inputController:IsSliding()
	local isCrouching = self._inputController:IsCrouching()
	local posing = isSliding or isCrouching
	if posing ~= self._wasSliding then
		self._wasSliding = posing
		if self._animateScript and self._animateScript:IsA("LocalScript") then
			self._animateScript.Enabled = not posing
		end

		if posing and self._humanoid then
			local animator = self._humanoid:FindFirstChildOfClass("Animator")
			if animator then
				for _, animationTrack in animator:GetPlayingAnimationTracks() do
					animationTrack:Stop(0.08)
				end
			end
		end
	end

	local targetWeight = isSliding and 1 or 0
	local alpha = 1 - math.exp(-BLEND_SPEED * deltaTime)
	self._blendWeight += (targetWeight - self._blendWeight) * alpha
	self._crouchWeight += ((isCrouching and 1 or 0) - self._crouchWeight) * alpha

	if self._blendWeight < 0.001 and self._crouchWeight < 0.001 then
		return
	end

	local weight = self._blendWeight
	local joints = self._joints
	if joints.root then
		joints.root.Transform = CFrame.new(0, -1 * weight, 0.15 * weight)
			* CFrame.Angles(math.rad(-18) * weight, 0, 0)
	end
	if joints.waist then
		joints.waist.Transform = CFrame.Angles(math.rad(16) * weight, 0, 0)
	end
	if joints.leftHip then
		joints.leftHip.Transform = CFrame.Angles(math.rad(-68) * weight, math.rad(-8) * weight, 0)
	end
	if joints.rightHip then
		joints.rightHip.Transform = CFrame.Angles(math.rad(-25) * weight, math.rad(8) * weight, 0)
	end
	if joints.leftKnee then
		joints.leftKnee.Transform = CFrame.Angles(math.rad(18) * weight, 0, 0)
	end
	if joints.rightKnee then
		joints.rightKnee.Transform = CFrame.Angles(math.rad(78) * weight, 0, 0)
	end
	if joints.leftShoulder then
		joints.leftShoulder.Transform = CFrame.Angles(math.rad(28) * weight, 0, math.rad(-12) * weight)
	end
	if joints.rightShoulder then
		joints.rightShoulder.Transform = CFrame.Angles(math.rad(28) * weight, 0, math.rad(12) * weight)
	end
	local crouch = self._crouchWeight
	if crouch > 0.001 then
		-- A crouch bends both knees evenly. A slide keeps one leg stretched out in front.
		if joints.root then joints.root.Transform *= CFrame.new(0, -0.15 * crouch, 0) end
		if joints.waist then joints.waist.Transform *= CFrame.Angles(math.rad(-12) * crouch, 0, 0) end
		if joints.leftHip then joints.leftHip.Transform *= CFrame.Angles(math.rad(-40) * crouch, 0, 0) end
		if joints.rightHip then joints.rightHip.Transform *= CFrame.Angles(math.rad(-40) * crouch, 0, 0) end
		if joints.leftKnee then joints.leftKnee.Transform *= CFrame.Angles(math.rad(65) * crouch, 0, 0) end
		if joints.rightKnee then joints.rightKnee.Transform *= CFrame.Angles(math.rad(65) * crouch, 0, 0) end
	end
end

return SlideAnimationController
