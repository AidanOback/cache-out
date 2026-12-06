-- Handles lobby menu requests: claiming and choosing weapons and attachments in the armory, the marketplace, and cosmetics.
-- Each request is checked and slowed down a little so it cannot be spammed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Storage = require(script.Parent.StorageService)
local Progression = require(script.Parent.ProgressionService)
local Market = require(script.Parent.MarketService)
local Cosmetics = require(script.Parent.CosmeticService)
local PlayerListStats = require(script.Parent.PlayerListStats)
Cosmetics.Start()
PlayerListStats.Start()
require(script.Parent.EventService).Start()
local remote = Instance.new("RemoteFunction")
remote.Name, remote.Parent = "LobbyRequest", ReplicatedStorage
local busy, lastRequest = {}, {}

-- Every lobby menu request from a player's device arrives here.
remote.OnServerInvoke = function(player, action, first, second)
	if busy[player] or os.clock() < (lastRequest[player] or 0) then return {Ok = false, Message = "Please wait a moment."} end
	if player:GetAttribute("InRound") == true or player:GetAttribute("InShootingRange") == true then
		return {Ok = false, Message = "Return to the lobby first."}
	end
	if not Storage.IsLoaded(player) then return {Ok = false, Message = "Your saved data is still loading."} end
	lastRequest[player], busy[player] = os.clock() + 0.3, true
	local ok, result = pcall(function()
		local success, message, market = true, nil, nil
		if action == "Claim" then success, message = Progression.Claim(player, first, false)
		elseif action == "Select" then success, message = Progression.Claim(player, first, true)
		elseif action == "Attachment" then success, message = Progression.SetAttachment(player, first)
		elseif action == "List" then success, message = Market.Create(player, first, second)
		elseif action == "Buy" then success, message = Market.Buy(player, first)
		elseif action == "Cancel" then success, message = Market.Cancel(player, first)
		elseif action == "EquipCosmetic" then success, message = Cosmetics.Equip(player, first)
		elseif action == "UnequipCosmetic" then success, message = Cosmetics.Unequip(player, first)
		elseif action == "Market" then Market.Recover(player); market = Market.Browse(player, first)
		elseif action ~= "Get" then return {Ok = false, Message = "Unknown lobby action."} end
		return {Ok = success, Message = message, Stats = Progression.State(player), Items = Storage.GetItems(player), Market = market}
	end)
	busy[player] = nil
	if not ok then
		warn("Cache Out lobby request will need a retry: " .. tostring(result))
		return {Ok = false, Message = "Save unavailable. Your transaction is protected; retry or reopen the market."}
	end
	return result
end

Players.PlayerRemoving:Connect(function(player) busy[player], lastRequest[player] = nil, nil end)
task.spawn(function()
	-- Every 30 seconds, finish any marketplace trade that was cut off part-way through.
	while true do
		task.wait(30)
		for _, player in Players:GetPlayers() do
			if not busy[player] and Storage.IsLoaded(player) then
				busy[player] = true
				local ok, message = pcall(Market.Recover, player)
				if not ok then warn("Market recovery pending: " .. tostring(message)) end
				busy[player] = nil
			end
		end
	end
end)
