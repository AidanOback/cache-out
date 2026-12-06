-- Kill and assist rewards. The server remembers who hurt whom during a raid. When someone goes
-- down, the player who landed the final hit gets the kill reward, and anyone else who did
-- enough damage gets the smaller assist reward. Only the server gives these out.
local Config = require(game:GetService("ReplicatedStorage").Shared.BuffConfig)

-- Hits[victim's humanoid][attacking player] = { Amount = damage dealt, At = time of last hit }.
-- The list forgets a victim by itself once their character has been removed from the game.
local BuffService = { Hits = setmetatable({}, { __mode = "k" }) }

-- Notes that a player damaged someone, so they can earn an assist if that enemy goes down soon.
function BuffService.RecordDamage(attacker, humanoid, amount, now)
	if not Config.Enabled or not attacker or amount <= 0 then return end
	local hits = BuffService.Hits[humanoid]
	if not hits then
		hits = {}
		BuffService.Hits[humanoid] = hits
	end
	local entry = hits[attacker]
	-- Damage from an earlier fight with the same enemy is too old to count.
	if not entry or now - entry.At > Config.AssistWindow then
		entry = { Amount = 0, At = now }
		hits[attacker] = entry
	end
	entry.Amount += amount
	entry.At = now
end

-- Someone went down. Gives the kill reward to `killer` (if a player made the kill) and the
-- assist reward to every other player who did enough. Returns who got what.
function BuffService.Resolve(killer, humanoid, now)
	local hits = BuffService.Hits[humanoid]
	BuffService.Hits[humanoid] = nil
	local granted = {}
	if not Config.Enabled then return granted end
	if killer and BuffService.Grant(killer, "Kill", now) then granted[killer] = "Kill" end
	for player, entry in hits or {} do
		if player ~= killer and entry.Amount >= Config.AssistDamage and now - entry.At <= Config.AssistWindow
			and BuffService.Grant(player, "Assist", now) then
			granted[player] = "Assist"
		end
	end
	return granted
end

-- Gives one reward to a player who is alive in a raid: health now, and a speed boost for a while.
function BuffService.Grant(player, kind, now)
	local buff = Config[kind]
	if type(buff) ~= "table" or player:GetAttribute("InRound") ~= true then return false end
	local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not body or body.Health <= 0 then return false end
	body.Health = math.min(body.MaxHealth, body.Health + buff.Heal)
	-- A stronger boost that is still running is not swapped for a weaker one.
	local running = (player:GetAttribute("BuffEndsAt") or 0) > now and (player:GetAttribute("BuffSpeed") or 1) or 1
	if buff.SpeedMultiplier >= running then
		player:SetAttribute("BuffKind", kind)
		player:SetAttribute("BuffSpeed", buff.SpeedMultiplier)
		player:SetAttribute("BuffEndsAt", now + buff.Seconds)
	end
	return true
end

-- Removes any boost a player still has. Used when they enter a new raid.
function BuffService.Clear(player)
	player:SetAttribute("BuffKind", nil)
	player:SetAttribute("BuffSpeed", nil)
	player:SetAttribute("BuffEndsAt", nil)
end

return BuffService
