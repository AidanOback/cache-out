-- Shows each player's level, wins and rarest extracted item in Roblox's player list.
-- It is for display only. Every number comes from data the server saved.
local Players = game:GetService("Players")
local Storage = require(script.Parent.StorageService)
local Shared = game:GetService("ReplicatedStorage").Shared
local Rules = require(Shared.ProgressionRules)
local Catalog = require(Shared.ExtractionCatalog)
local Stats = {}

-- Rebirth Coins and the Void are not items to show off, so they are skipped. Old caches still count.
function Stats.Rarest(items)
	local best
	for _, item in items do
		if item.Kind ~= "RebirthCoin" and item.Kind ~= "Void" and item.RarityOdds > 0
			and (not best or item.RarityOdds > best.RarityOdds) then best = item end
	end
	return best
end

-- Refreshes one player's row.
function Stats.Update(player)
	local folder = player:FindFirstChild("leaderstats")
	if not folder or not Storage.IsLoaded(player) then return end
	local profile = Storage.GetProgression(player)
	local rarest = Stats.Rarest(Storage.GetItems(player))
	folder.Level.Value = Rules.Level(profile.XP)
	folder.Wins.Value = profile.Wins
	folder.Rarest.Value = rarest and Catalog.OddsText(rarest) or "None"
end

-- Creates the row for a new player.
function Stats.SetupPlayer(player)
	if player:FindFirstChild("leaderstats") then return end
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, entry in { { "Level", "IntValue", 0 }, { "Wins", "IntValue", 0 }, { "Rarest", "StringValue", "None" } } do
		local value = Instance.new(entry[2])
		value.Name, value.Value, value.Parent = entry[1], entry[3], folder
	end
	folder.Parent = player
	player:GetAttributeChangedSignal("StorageRevision"):Connect(function() Stats.Update(player) end)
	Stats.Update(player)
end

-- Starts the service and refreshes rows whenever saved data changes.
function Stats.Start()
	if Stats.Started then return end
	Stats.Started = true
	for _, player in Players:GetPlayers() do Stats.SetupPlayer(player) end
	Players.PlayerAdded:Connect(Stats.SetupPlayer)
end

return Stats
