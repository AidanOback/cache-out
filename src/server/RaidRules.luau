-- Rules the group votes on before a raid. There is one so far: whether sniper rifles are
-- allowed. The server decides this and everything that follows from it.
local Workspace = game:GetService("Workspace")
local Config = require(game:GetService("ReplicatedStorage").Shared.RoundConfig).SniperVote
local RaidRules = {}

-- Records the result of the sniper vote for the raid that is about to start.
function RaidRules.SetSnipersAllowed(allowed)
	Workspace:SetAttribute("MatchSnipersAllowed", allowed ~= false)
end

-- True if sniper rifles are allowed in the current raid. They are allowed unless voted out.
function RaidRules.SnipersAllowed()
	return Workspace:GetAttribute("MatchSnipersAllowed") ~= false
end

-- True if this item may not be used in the current raid.
function RaidRules.Banned(itemId)
	return not RaidRules.SnipersAllowed() and table.find(Config.Weapons, itemId) ~= nil
end

-- The gun a player really starts with: their own choice, or the stand-in if it is banned.
function RaidRules.LoadoutItem(itemId)
	return RaidRules.Banned(itemId) and Config.LoadoutReplacement or itemId
end

-- The item a chest really holds: the one rolled, or the stand-in if it is banned.
function RaidRules.ChestItem(itemId)
	return RaidRules.Banned(itemId) and Config.ChestReplacement or itemId
end

return RaidRules
