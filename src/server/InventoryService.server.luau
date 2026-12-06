-- Handles everything a player asks to do with their inventory: pick up, drop, swap, equip,
-- reload and capture the Golden Cache. Every request is checked here on the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local ItemConfig = require(ReplicatedStorage.Shared.ItemConfig)
local InventoryStore = require(script.Parent.InventoryStore)
local GroundItemService = require(script.Parent.GroundItemService)
local RoundConfig = require(ReplicatedStorage.Shared.RoundConfig)
local ArenaService = require(script.Parent.ArenaService)
local CaptureHold = require(script.Parent.CaptureHold)
local ChestService = require(script.Parent.ChestService)
local Catalog = require(ReplicatedStorage.Shared.ExtractionCatalog)
local ShootingRange = require(script.Parent.ShootingRangeService)

local inventoryRequest = ReplicatedStorage:FindFirstChild("InventoryRequest")
if inventoryRequest and not inventoryRequest:IsA("RemoteFunction") then
	inventoryRequest:Destroy()
	inventoryRequest = nil
end
if not inventoryRequest then
	inventoryRequest = Instance.new("RemoteFunction")
	inventoryRequest.Name = "InventoryRequest"
	inventoryRequest.Parent = ReplicatedStorage
end

local groundItems = GroundItemService.GetFolder()
local capture

-- A player's inventory as their screen needs it, including any capture in progress.
local function getState(player)
	local state = InventoryStore.GetState(player)
	local hold = capture and capture.Active[player]
	state.CaptureHold = hold and { Item = hold.Item, StartedAt = hold.StartedAt, Duration = capture:GetDuration(player) } or false
	return state
end

-- Sends a player their latest inventory.
local function pushState(player)
	local weaponRequest = ReplicatedStorage:FindFirstChild("WeaponRequest")
	if weaponRequest and weaponRequest:IsA("RemoteEvent") then weaponRequest:FireClient(player, "State", getState(player)) end
end

-- True if a player can really pick up this item: it exists, is close enough and is not behind a wall.
local function validGroundItem(player, groundItem)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local valid = typeof(groundItem) == "Instance" and groundItem:IsA("BasePart")
		and groundItem:IsDescendantOf(groundItems) and root
		and (root.Position - groundItem.Position).Magnitude <= ItemConfig.PickupDistance
	if not valid then return false end
	local head = player.Character:FindFirstChild("Head") or root
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local hit = Workspace:Raycast(head.Position, groundItem.Position - head.Position, params)
	-- Loot touching the floor, a chest or a prop can still be reached. Loot behind a wall cannot.
	return not hit or hit.Instance == groundItem or hit.Instance:IsDescendantOf(groundItem)
		or (hit.Position ~= nil and (hit.Position - groundItem.Position).Magnitude <= ItemConfig.PickupOcclusionTolerance)
end

capture = CaptureHold.new(function(player)
    return player:GetAttribute("SoloSurvivor") == true and RoundConfig.SoloCaptureDuration or RoundConfig.GoldenHoldDuration
end, function(player, item)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return player.Parent ~= nil and player:GetAttribute("InRound") == true and humanoid ~= nil and humanoid.Health > 0
		and player:GetAttribute("RaidStartLocked") ~= true
		and (not Workspace:GetAttribute("RaidEndsAt") or Workspace:GetServerTimeNow() < Workspace:GetAttribute("RaidEndsAt"))
		and validGroundItem(player, item) and item:GetAttribute("ItemId") == "GoldenExtraction"
end, function(player, item)
	local reward = Catalog.FromAttributes(item)
	local position = item.Position
	item:Destroy()
	local replacement = InventoryStore.SetExtractionItem(player, reward)
	ArenaService.RevealExfil()
	if replacement then
		GroundItemService.Create("GoldenExtraction", position, Catalog.Attributes(replacement))
	end
end, pushState)

RunService.Heartbeat:Connect(function()
	capture:Tick(Workspace:GetServerTimeNow())
end)

-- Drops the item a player is holding onto the ground in front of them.
local function dropEquippedItem(player)
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not rootPart then
		return
	end
	local item = InventoryStore.DropEquipped(player)
	if not item then return end
	if player:GetAttribute("InShootingRange") == true then return end
	local itemId = item.Id

	local lookVector = rootPart.CFrame.LookVector
	local horizontalLook = Vector3.new(lookVector.X, 0, lookVector.Z)
	if horizontalLook.Magnitude > 0 then
		horizontalLook = horizontalLook.Unit
	end

	local dropOrigin = rootPart.Position + horizontalLook * 4
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { character, groundItems }
	local groundResult = Workspace:Raycast(dropOrigin, Vector3.new(0, -12, 0), raycastParams)
	local itemHeight = ItemConfig.Items[itemId].GroundSize.Y
	local dropPosition = groundResult
		and groundResult.Position + Vector3.new(0, itemHeight / 2 + 0.05, 0)
		or dropOrigin - Vector3.new(0, 1.5, 0)
	GroundItemService.Create(itemId, dropPosition, { LoadedAmmo = item.LoadedAmmo, Attachment = item.Attachment })
end

-- Hooks up one player.
local function setupPlayer(player)
	InventoryStore.SetupPlayer(player)
	-- Watches a character so that when it dies in a raid, its items drop where it fell.
	local function watchCharacter(character)
		local humanoid = character:WaitForChild("Humanoid")
		local wasInRound = player:GetAttribute("InRound") == true
		local roundConnection = player:GetAttributeChangedSignal("InRound"):Connect(function()
			if humanoid.Health > 0 then wasInRound = player:GetAttribute("InRound") == true end
		end)
		humanoid.Died:Connect(function()
			roundConnection:Disconnect()
			if not wasInRound then return end
			local root = character:FindFirstChild("HumanoidRootPart")
			local position = root and root.Position or Vector3.new(0, 3, 0)
			local items, extractionItem = InventoryStore.DrainOnDeath(player)
			local spots = GroundItemService.Scatter(position, #items)
			for index, item in items do
				GroundItemService.Create(item.Id, spots[index], { LoadedAmmo = item.LoadedAmmo, Attachment = item.Attachment })
			end
			if extractionItem then
				-- The cache stays exactly where the carrier fell, so it can never end up inside a wall.
				GroundItemService.Create("GoldenExtraction", position + Vector3.yAxis, Catalog.Attributes(extractionItem))
			end
			pushState(player)
		end)
	end
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then task.defer(watchCharacter, player.Character) end
end

for _, player in Players:GetPlayers() do
	setupPlayer(player)
end
Players.PlayerAdded:Connect(setupPlayer)

-- Every inventory request from a player's device arrives here.
inventoryRequest.OnServerInvoke = function(player, actionName, firstValue, secondValue)
	InventoryStore.SetupPlayer(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local countdownSorting = actionName == "Swap" and player:GetAttribute("InRound") == true and player:GetAttribute("RaidStartLocked") == true
	if actionName ~= "Get" and ((not InventoryStore.CanUseEquipment(player) and not countdownSorting) or not humanoid or humanoid.Health <= 0) then
		capture:Cancel(player)
		return getState(player)
	end

	if actionName == "RangeAmmo" then
		InventoryStore.ToggleRangeAmmo(player)
	elseif actionName == "OpenChest" then
		ChestService.Open(player, firstValue)
	elseif actionName == "BeginHold" then
		capture:Begin(player, firstValue, Workspace:GetServerTimeNow())
	elseif actionName == "CancelHold" then
		capture:Cancel(player)
	elseif actionName == "CompleteHold" then
		-- Kept for players still running an older copy of the game. Its timer is never trusted.
		capture:Tick(Workspace:GetServerTimeNow())
	elseif actionName == "Pickup" then
		local groundItem = firstValue
		if player:GetAttribute("InShootingRange") == true then
			ShootingRange.Pickup(player, groundItem)
			return getState(player)
		end
		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if typeof(groundItem) ~= "Instance"
			or not groundItem:IsA("BasePart")
			or not groundItem:IsDescendantOf(groundItems)
			or not rootPart then
			return getState(player)
		end
		if not validGroundItem(player, groundItem) then return getState(player) end

		local itemId = groundItem:GetAttribute("ItemId")
		if typeof(itemId) ~= "string"
			or not ItemConfig.Items[itemId]
			or ItemConfig.Items[itemId].Type == "Extraction"
			or (rootPart.Position - groundItem.Position).Magnitude > ItemConfig.PickupDistance then
			return getState(player)
		end

		local accepted, replaced = InventoryStore.AddPickup(player, itemId, groundItem:GetAttribute("LoadedAmmo"), groundItem:GetAttribute("Attachment"))
		if accepted then
			local position = groundItem.Position
			groundItem:Destroy()
			if replaced then GroundItemService.Create(replaced.Id, position, { LoadedAmmo = replaced.LoadedAmmo, Attachment = replaced.Attachment }) end
		end
	elseif actionName == "Swap" then
		local firstSlot = firstValue
		local secondSlot = secondValue
		if typeof(firstSlot) == "number"
			and typeof(secondSlot) == "number"
			and firstSlot % 1 == 0
			and secondSlot % 1 == 0 then
			InventoryStore.Swap(player, firstSlot, secondSlot)
		end
	elseif actionName == "Equip" then
		local slot = firstValue
		if typeof(slot) == "number" and slot % 1 == 0 then
			InventoryStore.Equip(player, slot)
		end
	elseif actionName == "Drop" then
		dropEquippedItem(player)
	end

	return getState(player)
end

Players.PlayerRemoving:Connect(function(player)
	capture:Cancel(player)
	-- RoundService puts a carried cache back in the arena before this runs.
	task.defer(InventoryStore.RemovePlayer, player)
end)
