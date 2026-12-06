-- Records raid results (XP, coins, wins, kills) and handles claiming weapons and fitting
-- gun attachments in the armory.
local HttpService = game:GetService("HttpService")
local Storage = require(script.Parent.StorageService)
local Rules = require(game:GetService("ReplicatedStorage").Shared.ProgressionRules)
local Cosmetics = require(game:GetService("ReplicatedStorage").Shared.CosmeticConfig)
local Attachments = require(game:GetService("ReplicatedStorage").Shared.WeaponAttachments)
local Progression = { Raids = {}, Events = {} }

-- Marks the start of a raid for these players. `event` is the weekly event running at that moment, if any.
function Progression.Begin(players, event)
	local id = HttpService:GenerateGUID(false)
	for _, player in players do Progression.Raids[player], Progression.Events[player] = id, event end
end

-- Records how a player's raid ended and pays out their XP and coins.
function Progression.Finish(player, won, died)
	local id = Progression.Raids[player]
	if not id then return end
	local event = Progression.Events[player]
	Progression.Raids[player], Progression.Events[player] = nil, nil
	Storage.Record(player, "raid:" .. id, { Kind = "Raid", Won = won == true, Died = died == true,
		CoinMultiplier = event and event.CoinMultiplier or nil, XPMultiplier = event and event.XPMultiplier or nil })
end

-- Adds one kill to a player's saved stats.
function Progression.Kill(player)
	if not Progression.Raids[player] then return end
	Storage.Record(player, "kill:" .. HttpService:GenerateGUID(false), { Kind = "Kill" })
end

-- A player claims a weapon they have the level for, or chooses a claimed one as their starting gear.
function Progression.Claim(player, id, selectWeapon)
	local definition = Rules.Weapon(id)
	if not definition or not Storage.IsLoaded(player) then return false, "Weapon unavailable." end
	local ok, saved = Storage.UpdateAccount(player.UserId, function(account)
		local profile = account.Progression
		if Rules.Level(profile.XP) < definition.Level then return end
		profile.Claimed[id] = true
		if selectWeapon then profile.Loadout[definition.Category] = id end
	end)
	if not ok then return false, "Could not save your claim. Please retry." end
	return saved.Progression.Claimed[id] == true, saved.Progression.Claimed[id] and "Weapon claimed for free." or "Reach the required level first."
end

-- A player fits a gun attachment they have the level for. The id "None" takes it off again.
function Progression.SetAttachment(player, id)
	local attachment = Attachments.Get(id)
	if (id ~= "None" and not attachment) or not Storage.IsLoaded(player) then return false, "Attachment unavailable." end
	local ok, saved = Storage.UpdateAccount(player.UserId, function(account)
		local profile = account.Progression
		if attachment and Rules.Level(profile.XP) < attachment.Level then return end
		profile.Loadout.Attachment = attachment and id or nil
	end)
	if not ok then return false, "Could not save your choice. Please retry." end
	local fitted = saved.Progression.Loadout.Attachment
	if not attachment then return fitted == nil, "Attachment removed." end
	return fitted == id, fitted == id and attachment.DisplayName .. " fitted to your starting gun." or "Reach the required level first."
end

-- Everything the lobby screen shows about a player: level, coins, stats and unlocked weapons.
function Progression.State(player)
	local profile = Storage.GetProgression(player)
	local level, progress, required = Rules.Level(profile.XP)
	return { XP = profile.XP, Coins = profile.Coins, Games = profile.Games, Wins = profile.Wins, Losses = profile.Losses,
		Kills = profile.Kills, Deaths = profile.Deaths, Level = level, LevelXP = progress, NextLevelXP = required,
		Claimed = profile.Claimed, Loadout = profile.Loadout,
		Cosmetics = Cosmetics.Resolve(profile.Cosmetics, Storage.GetItems(player)), Status = player:GetAttribute("StorageStatus") }
end

-- A player who leaves in the middle of a raid is counted as having lost it.
Storage.BeforeLeave = function(player) Progression.Finish(player, false, false) end

return Progression
