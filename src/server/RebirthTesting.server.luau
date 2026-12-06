-- Test controls that only work in Roblox Studio. They let you try Rebirth Coins, cosmetics
-- and weekly events without playing full raids. In the live game every request is refused.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Storage = require(script.Parent.StorageService)
local GroundItems = require(script.Parent.GroundItemService)
local EventService = require(script.Parent.EventService)
local Catalog = require(ReplicatedStorage.Shared.ExtractionCatalog)
local Cosmetics = require(ReplicatedStorage.Shared.CosmeticConfig)
local remote = Instance.new("RemoteFunction")
remote.Name = "RebirthTestRequest"
remote.Parent = ReplicatedStorage
local spawned, requestedAt = {}, {}

-- Switches a player to a pretend Rebirth Coin count, so their real saved count is not touched.
local function startTesting(player)
	if player:GetAttribute("RebirthTesting") ~= true then Storage.SetTestRebirths(player, Storage.GetRebirths(player)) end
end

-- Every test request from the Studio test panel arrives here.
remote.OnServerInvoke = function(player, action, count)
	if not RunService:IsStudio() or player:GetAttribute("InRound") == true then return "Test controls are available in the Studio lobby." end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not body or body.Health <= 0 then return "Wait for your character." end
	local now = Workspace:GetServerTimeNow()
	if now - (requestedAt[player] or -math.huge) < 0.4 then return "Please wait a moment." end
	requestedAt[player] = now
	if action == "Set" then
		return Storage.SetTestRebirths(player, count) and "Temporary coin count applied. Live saves are unchanged."
			or "Enter a whole number from 0 to 1000000."
	elseif action == "Reset" then
		Storage.SetTestRebirths(player, nil)
		if spawned[player] then spawned[player]:Destroy(); spawned[player] = nil end
		Workspace:SetAttribute("TestForceRebirthCoin", false)
		EventService.ClearTest()
		return "Restored your saved count and collection."
	elseif action == "Grant" then
		-- Gives temporary cosmetics, to try Customize without having to win a raid first.
		startTesting(player)
		if count ~= nil then
			local info = Cosmetics.Describe(count)
			if not info then return "Enter a catalog number from 1 to " .. Cosmetics.Count .. ", or leave it blank." end
			Storage.Award(player, Catalog.Items[count])
			return "Granted test " .. info.Name .. ". Wear it from Customize. Reset test removes it."
		end
		local granted = {}
		for _, slot in Cosmetics.Slots do
			local choices = {}
			for index, item in Catalog.Items do if item.Slot == slot then table.insert(choices, index) end end
			local index = choices[math.random(#choices)]
			Storage.Award(player, Catalog.Items[index])
			table.insert(granted, Catalog.Items[index].DisplayName)
		end
		return "Granted test " .. table.concat(granted, ", ") .. ". Wear them from Customize."
	elseif action == "Event" then
		-- Forces a weekly event on this Studio server, so events can be tested on any day.
		local event = EventService.CycleTest()
		return event and ("Forcing " .. event.Name .. " for this Studio session.") or "Test event off. The real schedule applies."
	elseif action == "NextCoin" then
		Workspace:SetAttribute("TestForceRebirthCoin", true)
		return "The next raid objective will be a test Rebirth Coin."
	elseif action == "Spawn" then
		startTesting(player)
		if spawned[player] then spawned[player]:Destroy() end
		local position = root.Position + root.CFrame.LookVector * 4 - Vector3.yAxis * 2
		local coin = GroundItems.Create("GoldenExtraction", position,
			{ DisplayText = "TEST REBIRTH COIN +1", TestCoin = true }, position - Vector3.yAxis)
		coin.Shape = Enum.PartType.Cylinder
		coin.Size = Vector3.new(0.25, 1.8, 1.8)
		coin.Orientation = Vector3.new(0, 0, 90)
		spawned[player] = coin
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Collect test coin"
		prompt.ObjectText = "+1 temporary rebirth"
		prompt.KeyboardKeyCode = Enum.KeyCode.H
		prompt.MaxActivationDistance = 10
		prompt.HoldDuration = 0.2
		prompt.Parent = coin
		local claimed = false
		prompt.Triggered:Connect(function(collector)
			local collectorRoot = collector.Character and collector.Character:FindFirstChild("HumanoidRootPart")
			local collectorBody = collector.Character and collector.Character:FindFirstChildOfClass("Humanoid")
			if claimed or not coin.Parent or collector:GetAttribute("InRound") == true or not collectorRoot
				or not collectorBody or collectorBody.Health <= 0 or (collectorRoot.Position - coin.Position).Magnitude > 10 then return end
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { collector.Character }
			local hit = Workspace:Raycast(collectorRoot.Position, coin.Position - collectorRoot.Position, params)
			if hit and hit.Instance ~= coin and not hit.Instance:IsDescendantOf(coin) then return end
			claimed = true
			startTesting(collector)
			Storage.Award(collector, Catalog.Coin)
			coin:Destroy()
		end)
		return "Coin spawned ahead of you. Close the notebook and hold H to collect."
	end
	return "Unknown test action."
end

Players.PlayerRemoving:Connect(function(player)
	if spawned[player] then spawned[player]:Destroy() end
	spawned[player], requestedAt[player] = nil, nil
end)
