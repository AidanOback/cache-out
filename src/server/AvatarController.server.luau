-- Gives every player the same blocky body shape and the game's health amount,
-- so nobody is harder to hit because of the avatar they chose.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PLAYER_MAX_HEALTH = require(ReplicatedStorage.Shared.RoundConfig).PlayerMaxHealth
local CharacterAppearance = require(script.Parent.CharacterAppearance)

-- Sets a new character's health to the game's amount.
local function applyPlayerHealth(character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.MaxHealth = PLAYER_MAX_HEALTH
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	-- Hats and other accessories must not block shots aimed at the head or body.
	local function clearAccessoryQuery(part)
		CharacterAppearance.Apply(part)
		if part:IsA("BasePart") and part:FindFirstAncestorOfClass("Accessory") then part.CanQuery = false end
	end
	if not character:GetAttribute("AppearanceHooksReady") then
		character:SetAttribute("AppearanceHooksReady", true)
		for _, part in character:GetDescendants() do clearAccessoryQuery(part) end
		character.DescendantAdded:Connect(clearAccessoryQuery)
	end
	if not character:GetAttribute("HealthInitialized") then
		humanoid.Health = PLAYER_MAX_HEALTH
		character:SetAttribute("HealthInitialized", true)
	end
end

-- Swaps the character's body for the standard blocky shape. Clothes and colours are kept.
local function applyBlockyR15Appearance(character)
	-- This can be asked for twice at nearly the same time. The body is only ever rebuilt once,
	-- and never while a rebuild is already under way.
	if character:GetAttribute("BlockyAppearanceReady") or character:GetAttribute("BlockyAppearanceApplying") then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		warn("Cache Out requires R15. Set Avatar Type to R15 in Studio's Avatar Settings.")
		return
	end

	character:SetAttribute("BlockyAppearanceApplying", true)
	local success, message = pcall(function()
		local description = humanoid:GetAppliedDescription()
		description.Head = 0
		description.Torso = 0
		description.LeftArm = 0
		description.RightArm = 0
		description.LeftLeg = 0
		description.RightLeg = 0
		description.BodyTypeScale = 0
		description.ProportionScale = 0
		description.HeightScale = 1
		description.WidthScale = 1
		description.DepthScale = 1
		description.HeadScale = 1

		humanoid:ApplyDescriptionAsync(description)
	end)
	character:SetAttribute("BlockyAppearanceApplying", nil)
	if not success then
		warn("Could not apply Cache Out's blocky R15 appearance: " .. tostring(message))
	else
		applyPlayerHealth(character)
		character:SetAttribute("BlockyAppearanceReady", true)
	end
end

-- Hooks up one player so every character they spawn gets this treatment.
local function setupPlayer(player)
	player.CharacterAppearanceLoaded:Connect(applyBlockyR15Appearance)
	player.CharacterAdded:Connect(applyPlayerHealth)

	local character = player.Character
	if character and character:FindFirstChildOfClass("Humanoid") then
		applyPlayerHealth(character)
		task.defer(applyBlockyR15Appearance, character)
	end
end

for _, player in Players:GetPlayers() do
	setupPlayer(player)
end
Players.PlayerAdded:Connect(setupPlayer)
