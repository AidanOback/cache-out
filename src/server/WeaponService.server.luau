-- Handles shooting. A player's device says "I fired in this direction". The server checks
-- the gun, the ammo and the timing, traces the shot itself, and deals the damage.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local SensorService = require(script.Parent.SensorService)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local InventoryStore = require(script.Parent.InventoryStore)
local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)
local MeleeCombat = require(script.Parent.MeleeCombat)
local AbilityService = require(script.Parent.AbilityService)
local HealthService = require(script.Parent.HealthService)
local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local RangeTargets = require(script.Parent.RangeTargets)
local Glass = require(script.Parent.BreakableGlass)
local Ballistics = require(ReplicatedStorage.Shared.WeaponBallistics)

local weaponRequest = ReplicatedStorage:FindFirstChild("WeaponRequest")
if weaponRequest and not weaponRequest:IsA("RemoteEvent") then weaponRequest:Destroy(); weaponRequest = nil end
if not weaponRequest then weaponRequest = Instance.new("RemoteEvent"); weaponRequest.Name = "WeaponRequest"; weaponRequest.Parent = ReplicatedStorage end

local nextShotAt = {}
local challenges = {}
local aiming = {}
local random = Random.new()

-- Finds the character a part belongs to, if any.
local function getHumanoid(part)
	local model = part and part:FindFirstAncestorOfClass("Model")
	while model do
		local body = model:FindFirstChildOfClass("Humanoid")
		if body then return body end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

-- True if this shooter is allowed to hurt this target right now.
local function canDamage(humanoid, shooter)
	local target = humanoid and Players:GetPlayerFromCharacter(humanoid.Parent)
	if not humanoid or humanoid.Health <= 0 then return false end
	if shooter and shooter:GetAttribute("InShootingRange") == true then
		local owner = humanoid.Parent:GetAttribute("RangeTargetOwner")
		return not target and humanoid.Parent:GetAttribute("RangeTarget") == true and (not owner or owner == shooter.UserId)
	end
	return (not target and humanoid.Parent:GetAttribute("RangeTarget") ~= true)
		or (target ~= nil and target:GetAttribute("InRound") == true)
end

local damageAtDistance = Ballistics.DamageAtDistance

-- Removes a player's sniper follow-up target.
local function clearChallenge(player)
	local challenge = challenges[player]
	if challenge and challenge.Part.Parent then challenge.Part:Destroy() end
	challenges[player] = nil
	if challenge and player.Parent then weaponRequest:FireClient(player, "Challenge", nil) end
end

-- Deals damage and tells the shooter's screen to show a hit marker.
local function damageWithFeedback(player, humanoid, damage, headshot)
    local before = humanoid.Health
    HealthService.Damage(player, humanoid, damage)
    if humanoid.Health < before then
        weaponRequest:FireClient(player, "Hit", { Headshot = headshot == true, Killed = humanoid.Health <= 0 })
    end
end

-- After a sniper headshot, puts a small red ball just off the shooter's aim for a moment.
local function createSniperChallenge(player, humanoid, shotDirection)
	clearChallenge(player)
	local right = shotDirection:Cross(Vector3.yAxis)
	if right.Magnitude < 0.1 then right = Vector3.xAxis else right = right.Unit end
	local part = Instance.new("Part")
	part.Name = "SniperFollowUp"
	part.Anchored = true
	part.CanCollide = false
	part.Color = Color3.fromRGB(255, 70, 70)
	part.Material = Enum.Material.Neon
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * WeaponConfig.SniperFollowUpSize
	local side = random:NextInteger(0, 1) == 0 and -1 or 1
	local shooterHead = player.Character and player.Character:FindFirstChild("Head")
	local shooterPosition = shooterHead and shooterHead.Position or player.Character.HumanoidRootPart.Position
	part.Position = shooterPosition + shotDirection * WeaponConfig.SniperFollowUpDistance
		+ right * side * WeaponConfig.SniperFollowUpSideOffset + Vector3.yAxis * random:NextNumber(-WeaponConfig.SniperFollowUpHeightOffset, WeaponConfig.SniperFollowUpHeightOffset)
    local clearance = RaycastParams.new()
    clearance.FilterType, clearance.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { player.Character }
    clearance.RespectCanCollide = true
    local offset = part.Position - shooterPosition
    local wall = Workspace:Raycast(shooterPosition, offset, clearance)
    if wall and wall.Distance < offset.Magnitude + WeaponConfig.SniperFollowUpSize / 2 then
        part.Position = shooterPosition + offset.Unit * math.max(1.2, wall.Distance - WeaponConfig.SniperFollowUpSize / 2 - 0.15)
    end
	part:SetAttribute("ChallengeOwner", player.UserId)
	part.Parent = Workspace
	local root = player.Character:FindFirstChild("HumanoidRootPart")
    local challenge = { Part = part, Humanoid = humanoid, Character = player.Character,
        Offset = part.Position - root.Position,
		EquipRevision = InventoryStore.GetData(player).EquipRevision,
		ExpiresAt = Workspace:GetServerTimeNow() + WeaponConfig.SniperFollowUpWindow }
	challenges[player] = challenge
	weaponRequest:FireClient(player, "Challenge", challenge.ExpiresAt)
	task.delay(WeaponConfig.SniperFollowUpWindow, function()
		if challenges[player] == challenge then clearChallenge(player) end
	end)
end

-- Traces a shot through the world, ignoring the shooter's own body.
local function raycast(player, origin, direction, range)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excluded = { player.Character }
	local groundItems = Workspace:FindFirstChild("GroundItems")
	if groundItems then table.insert(excluded, groundItems) end
	params.FilterDescendantsInstances = excluded
	local hit = Workspace:Raycast(origin, direction * range, params)
	if hit then Glass.Break(hit.Instance, hit.Position, direction) end
	return hit
end

-- A shot that hits another player's follow-up ball removes it.
local function denyEnemyChallenge(player, part)
    for owner, challenge in challenges do
        if owner ~= player and challenge.Part == part then clearChallenge(owner); return true end
    end
    return false
end

-- If the shot hit the shooter's own follow-up ball in time, deals the bonus damage.
local function tryChallengeShot(player, origin, direction, weaponId)
	local challenge = challenges[player]
	if not challenge or Workspace:GetServerTimeNow() > challenge.ExpiresAt then return false end
	local result = raycast(player, origin, direction, 500)
	if result then denyEnemyChallenge(player, result.Instance) end
	if result and result.Instance == challenge.Part then
		if challenge.Humanoid.Parent and canDamage(challenge.Humanoid, player) then
			damageWithFeedback(player, challenge.Humanoid, WeaponConfig.SniperFollowUpDamage, true)
		end
	end
	weaponRequest:FireAllClients("Shots", { { ShooterId = player.UserId, Origin = origin, EndPosition = result and result.Position or origin + direction * 500 } }, weaponId)
	clearChallenge(player)
	return true
end

-- A player fired: checks everything, uses a bullet, traces the shot and applies damage.
local function fireWeapon(player, origin, direction)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not InventoryStore.CanUseEquipment(player) or not humanoid or humanoid.Health <= 0 then return end
	if InventoryStore.GetData(player).Reload or InventoryStore.GetData(player).Medkit then return end
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or direction.Magnitude < 0.9 then return end
	if origin.Magnitude ~= origin.Magnitude or origin.Magnitude == math.huge or direction.Magnitude ~= direction.Magnitude or direction.Magnitude == math.huge then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (origin - root.Position).Magnitude > 12 then return end
	direction = direction.Unit
	local equippedItem, equippedWeapon = InventoryStore.GetEquippedWeapon(player)
	local melee = equippedItem and WeaponConfig.Melee[equippedItem.Id]
	if melee then
		local now = Workspace:GetServerTimeNow()
		if now < (nextShotAt[player] or 0) then return end
		nextShotAt[player] = now + melee.Cooldown
		clearChallenge(player)
		HealthService.MarkCombat(player)
		local hit = MeleeCombat.Strike(character, direction, melee, function(target) return canDamage(target, player) end, function(target, amount) damageWithFeedback(player, target, amount, false) end)
		weaponRequest:FireClient(player, "MeleeResult", hit)
		return
	end
	local activeChallenge = challenges[player]
	if activeChallenge and (Workspace:GetServerTimeNow() > activeChallenge.ExpiresAt
		or activeChallenge.Character ~= character or activeChallenge.EquipRevision ~= InventoryStore.GetData(player).EquipRevision) then
		clearChallenge(player)
		activeChallenge = nil
	end
	if activeChallenge and equippedWeapon and equippedWeapon.SniperChallenge then
		-- The follow-up ball can be shot once and finishes the headshot, even with the last bullet in the magazine.
		tryChallengeShot(player, origin, direction, equippedItem.Id)
		weaponRequest:FireClient(player, "State", InventoryStore.GetState(player))
		return
	end

	local now = Workspace:GetServerTimeNow()
	if now < (nextShotAt[player] or 0) then return end
	local _, weapon = InventoryStore.ConsumeRound(player)
	if not weapon then
		InventoryStore.Reload(player, now)
		weaponRequest:FireClient(player, "State", InventoryStore.GetState(player))
		return
	end
	nextShotAt[player] = now + 60 / weapon.Rpm
	HealthService.MarkCombat(player)
	local sight = aiming[player]
	local scoped = sight and sight.Item == equippedItem
		and sight.EquipRevision == InventoryStore.GetData(player).EquipRevision and now >= sight.ReadyAt
	local spreadDegrees = scoped and (weapon.AdsSpreadDegrees or 0) or (WeaponConfig.HipSpreadDegrees[equippedItem.Id] or 2)
    local rangeMultiplier = scoped and (weapon.AdsRangeMultiplier or 1) or 1
    local shotRange = weapon.Range * rangeMultiplier

	local pelletCount = weapon.Pellets or 1
	local shots = {}
	for _ = 1, pelletCount do
		local pelletDirection = direction
		if spreadDegrees > 0 then
			local right = direction:Cross(Vector3.yAxis)
			if right.Magnitude < 0.01 then right = Vector3.xAxis else right = right.Unit end
			local up = right:Cross(direction).Unit
			local radius = math.sqrt(random:NextNumber(0, 1)) * math.tan(math.rad(spreadDegrees))
			local angle = random:NextNumber(0, math.pi * 2)
			pelletDirection = (direction + right * math.cos(angle) * radius + up * math.sin(angle) * radius).Unit
		end
		local result = raycast(player, origin, pelletDirection, shotRange)
		table.insert(shots, { ShooterId = player.UserId, Origin = origin, EndPosition = result and result.Position or origin + pelletDirection * shotRange })
		if result and not denyEnemyChallenge(player, result.Instance) then
			RangeTargets.HitButton(player, result.Instance, now)
			RangeTargets.MarkBoard(player, result)
			local humanoid = getHumanoid(result.Instance)
			if canDamage(humanoid, player) then
				RangeTargets.MarkHit(humanoid.Parent, result)
				local damage = damageAtDistance(weapon, result.Distance, rangeMultiplier)
				local headshot = result.Instance.Name == "Head" or result.Instance:GetAttribute("RangeHeadshot") == true
				if headshot then damage *= weapon.HeadshotMultiplier or 1.5 end
				damageWithFeedback(player, humanoid, damage, headshot)
				if headshot and weapon.SniperChallenge and humanoid.Health > 0 then
					createSniperChallenge(player, humanoid, direction)
				end
			end
		end
	end
	weaponRequest:FireAllClients("Shots", shots, equippedItem.Id)
	weaponRequest:FireClient(player, "State", InventoryStore.GetState(player))
end

weaponRequest.OnServerEvent:Connect(function(player, action, first, second)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not InventoryStore.CanUseEquipment(player) or not humanoid or humanoid.Health <= 0 then return end
	if action == "Fire" then fireWeapon(player, first, second)
	elseif action == "Aim" then
		local item, weapon = InventoryStore.GetEquippedWeapon(player)
		local data = InventoryStore.GetData(player)
		if first == true and weapon and not data.Reload and not data.Medkit then
			if not aiming[player] or aiming[player].Item ~= item or aiming[player].EquipRevision ~= data.EquipRevision then
				aiming[player] = { Item = item, EquipRevision = data.EquipRevision, ReadyAt = Workspace:GetServerTimeNow() + (weapon.SniperChallenge and 0 or CombatConfig.AimTransition) }
			end
		else aiming[player] = nil end
	elseif action == "SensorPulse" then
        local pulse = SensorService.Pulse(player, Workspace:GetServerTimeNow(), first)
        if pulse then weaponRequest:FireClient(player, "SensorPulse", pulse) end
    elseif action == "UseItem" then
		HealthService.UseMedkit(player, Workspace:GetServerTimeNow())
		weaponRequest:FireClient(player, "State", InventoryStore.GetState(player))
	elseif action == "Ability" then
		local result = AbilityService.TryUse(player, first, second, Workspace:GetServerTimeNow())
		if result then weaponRequest:FireClient(player, "AbilityGranted", result) end
	elseif action == "Reload" then
		aiming[player] = nil
		if InventoryStore.Reload(player, Workspace:GetServerTimeNow()) then
			clearChallenge(player)
			local reload = InventoryStore.GetData(player).Reload
			task.delay(WeaponConfig.ReloadDuration, function()
				if not player.Parent or InventoryStore.GetData(player).Reload ~= reload then return end
				local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if body and body.Health > 0 then InventoryStore.FinishReload(player, Workspace:GetServerTimeNow())
				else InventoryStore.CancelReload(player) end
				weaponRequest:FireClient(player, "State", InventoryStore.GetState(player))
			end)
		end
		weaponRequest:FireClient(player, "State", InventoryStore.GetState(player))
	end
end)

Players.PlayerRemoving:Connect(function(player) nextShotAt[player] = nil; aiming[player] = nil; clearChallenge(player) end)
Players.PlayerRemoving:Connect(AbilityService.Remove)
Players.PlayerRemoving:Connect(SensorService.Remove)
RunService.Heartbeat:Connect(function(dt)
    for player, challenge in challenges do
        local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if not root or not InventoryStore.CanUseEquipment(player) or player.Character ~= challenge.Character
			or InventoryStore.GetData(player).EquipRevision ~= challenge.EquipRevision or Workspace:GetServerTimeNow() > challenge.ExpiresAt then
            clearChallenge(player)
        else challenge.Part.Position = root.Position + challenge.Offset end
    end
	for _, player in Players:GetPlayers() do
		AbilityService.Update(player)
		if HealthService.Tick(player, dt, Workspace:GetServerTimeNow()) then weaponRequest:FireClient(player, "State", InventoryStore.GetState(player)) end
	end
end)
