-- All damage and healing. Only the server changes health, so players cannot cheat it.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.CombatConfig)
local BotConfig = require(Shared.BotConfig)
local Inventory = require(script.Parent.InventoryStore)
local Progression = require(script.Parent.ProgressionService)
local Buffs = require(script.Parent.BuffService)
local HealthService = { Previous = {} }

-- Notes that a player just fought. Health does not come back for a while after this.
function HealthService.MarkCombat(player)
	if player then player:SetAttribute("LastCombatAt", Workspace:GetServerTimeNow()) end
end

-- Deals damage. Nobody can be hurt during the start-of-raid countdown. Being hit cancels a
-- medkit in use, and a kill is added to the attacker's saved stats. In a raid, the damage is
-- also noted so kills and assists can be rewarded.
function HealthService.Damage(attacker, humanoid, amount)
	local target = Players:GetPlayerFromCharacter(humanoid.Parent)
	if (attacker and attacker:GetAttribute("RaidStartLocked") == true) or (target and target:GetAttribute("RaidStartLocked") == true) then return end
	HealthService.MarkCombat(attacker)
	HealthService.MarkCombat(target)
	if target then
		local data = Inventory.GetData(target)
		if data.Medkit then data.Medkit = nil; data.HealthStateDirty = true end
	end
    local alive = humanoid.Health > 0
    local competitive = target and attacker and target ~= attacker and target:GetAttribute("InRound") == true and attacker:GetAttribute("InRound") == true
    local before = humanoid.Health
	humanoid:TakeDamage(amount)
    local raidBot = not target and humanoid.Parent ~= nil and humanoid.Parent:GetAttribute("RaidBot") == true
    -- A bot is left a note saying which player shot it, so it knows who to go after.
    if raidBot and attacker then humanoid.Parent:SetAttribute("HurtBy", attacker.UserId) end
    local botKill = BotConfig.KillsCount and raidBot and attacker ~= nil and attacker:GetAttribute("InRound") == true
    if alive and humanoid.Health <= 0 and (competitive or botKill) then Progression.Kill(attacker) end
    -- Kill and assist rewards. The victim must be a raider (a player in the raid or a raid bot).
    -- A bot can make the kill, but only players earn rewards.
    if alive and (raidBot or (target and target:GetAttribute("InRound") == true)) then
        local now = Workspace:GetServerTimeNow()
        local rewarded = attacker ~= nil and attacker ~= target and attacker:GetAttribute("InRound") == true and attacker or nil
        Buffs.RecordDamage(rewarded, humanoid, before - humanoid.Health, now)
        if humanoid.Health <= 0 then Buffs.Resolve(rewarded, humanoid, now) end
    end
end

-- A player starts using a medkit. They must be holding one, be in a raid, and be hurt.
function HealthService.UseMedkit(player, now)
	local data = Inventory.GetData(player)
	local item = Inventory.GetEquippedWeapon(player)
	local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not item or item.Id ~= "Medkit" or data.Medkit or data.Reload or player:GetAttribute("InRound") ~= true
		or not body or body.Health <= 0 or body.Health >= body.MaxHealth then return false end
	data.Medkit = { Item = item, Character = player.Character, EndsAt = now + Config.MedkitDuration }
	return true
end

-- Runs many times a second for each player. Finishes medkits and slowly gives health
-- back after a quiet spell. Returns true if the player's screen needs an update.
function HealthService.Tick(player, dt, now)
	local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local data = Inventory.GetData(player)
	local previous = HealthService.Previous[player]
	local changed = data.HealthStateDirty == true
	data.HealthStateDirty = nil
	if body and previous and previous.Body == body and body.Health < previous.Health then
		HealthService.MarkCombat(player)
		if data.Medkit then data.Medkit = nil; changed = true end
	end
	if not body or body.Health <= 0 or player:GetAttribute("InRound") ~= true then data.Medkit = nil; return false end
	local kit = data.Medkit
	if kit then
		local item = Inventory.GetEquippedWeapon(player)
		if kit.Character ~= player.Character or kit.Item ~= item then data.Medkit = nil; return true end
		if now >= kit.EndsAt then
			data.Medkit = nil
			Inventory.DropEquipped(player)
			body.Health = body.MaxHealth
			HealthService.Previous[player] = { Body = body, Health = body.Health }
			return true
		end
	end
	if now - (player:GetAttribute("LastCombatAt") or now) >= Config.RegenDelay then
		body.Health = math.min(body.MaxHealth, body.Health + Config.RegenPerSecond * math.clamp(now - (player:GetAttribute("LastCombatAt") or now) - Config.RegenDelay, 0, dt))
	end
	HealthService.Previous[player] = { Body = body, Health = body.Health }
	return changed
end
Players.PlayerRemoving:Connect(function(player) HealthService.Previous[player] = nil end)
return HealthService
