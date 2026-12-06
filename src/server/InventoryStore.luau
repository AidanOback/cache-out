-- Holds what each player is carrying during a raid: items, ammo, and the Golden Cache.
-- This lives only on the server, so a player's device cannot change it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemConfig = require(ReplicatedStorage.Shared.ItemConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)
local Attachments = require(ReplicatedStorage.Shared.WeaponAttachments)
local StorageService = require(script.Parent.StorageService)

local Workspace = game:GetService("Workspace")
local InventoryStore = {}
local playerData = {}

-- Makes a new item. Guns start with a full magazine unless told otherwise, and can have an
-- attachment fitted.
local function createItem(itemId, loadedAmmo, attachment)
	if not WeaponConfig.Weapons[itemId] or not Attachments.Get(attachment) then attachment = nil end
	local weapon = Attachments.Apply(itemId, attachment)
	return { Id = itemId, Attachment = attachment,
		LoadedAmmo = weapon and math.clamp(loadedAmmo or weapon.MagazineSize, 0, weapon.MagazineSize) or nil }
end

-- Creates an empty inventory for a player the first time they are seen.
function InventoryStore.SetupPlayer(player)
	if playerData[player] then return end
	local inventory = {}
	for index, itemId in ItemConfig.StarterItems do inventory[ItemConfig.StarterSlot + index - 1] = createItem(itemId) end
	local ammo = {}
	for _, ammoType in ItemConfig.AmmoTypes do ammo[ammoType] = ItemConfig.StarterAmmo[ammoType] or 0 end
	playerData[player] = { Inventory = inventory, EquippedSlot = 1, EquipRevision = 0, Ammo = ammo, ExtractionItem = nil }
	StorageService.SetupPlayer(player)
end

-- Forgets a player who has left.
function InventoryStore.RemovePlayer(player) playerData[player] = nil end
-- A player's inventory data.
function InventoryStore.GetData(player) InventoryStore.SetupPlayer(player); return playerData[player] end

-- True if a player may use items right now (not during the countdown, and not after the raid has ended).
function InventoryStore.CanUseEquipment(player)
	return player:GetAttribute("RaidStartLocked") ~= true
		and (player:GetAttribute("InRound") ~= true or not Workspace:GetAttribute("RaidEndsAt")
			or Workspace:GetServerTimeNow() < Workspace:GetAttribute("RaidEndsAt") or Workspace:GetAttribute("RaidClutch") == true)
		and (player:GetAttribute("InRound") == true or player:GetAttribute("InShootingRange") == true)
end

-- A copy of the inventory that is safe to send to the player's screen.
function InventoryStore.GetState(player)
	local data = InventoryStore.GetData(player)
	local items = {}
	-- Every slot is sent, including empty ones, so items keep their slot numbers on the way to the player's screen.
	for index = 1, ItemConfig.MaxInventorySlots do
		local item = data.Inventory[index]
		items[index] = item and { Id = item.Id, LoadedAmmo = item.LoadedAmmo, Attachment = item.Attachment } or false
	end
	local inRound = player:GetAttribute("InRound") == true
	local field = inRound or player:GetAttribute("InShootingRange") == true
	return { Items = field and items or {}, EquippedSlot = field and data.EquippedSlot or nil,
		Ammo = table.clone(data.Ammo), ExtractionItem = inRound and data.ExtractionItem or nil,
		InfiniteAmmo = true, EquipRevision = data.EquipRevision, Rebirths = StorageService.GetRebirths(player),
		RangeInfiniteAmmo = InventoryStore.HasInfiniteMagazine(player),
		MedkitEndsAt = data.Medkit and data.Medkit.EndsAt,
		InRound = inRound, InShootingRange = player:GetAttribute("InShootingRange") == true,
		SecuredCosmetics = not field and StorageService.GetItems(player) or {},
		ReloadStartedAt = data.Reload and data.Reload.StartedAt,
		ReloadEndsAt = data.Reload and data.Reload.EndsAt,
		StorageStatus = player:GetAttribute("RebirthTesting") and "Testing" or player:GetAttribute("StorageStatus") or "Loading" }
end

-- Adds a picked-up item to the first empty slot. If the bag is full it replaces the held item, which is handed back.
-- A gun that was dropped with an attachment on it keeps that attachment.
function InventoryStore.AddPickup(player, itemId, loadedAmmo, attachment)
	local data = InventoryStore.GetData(player)
	local definition = ItemConfig.Items[itemId]
	if not definition or definition.Type == "Unarmed" then return false end
	if definition.Type == "Ammo" or definition.Type == "Extraction" or itemId == "Notebook" then return false end
	local item = createItem(itemId, loadedAmmo, attachment)
	for slot = 1, ItemConfig.MaxInventorySlots do
		if not data.Inventory[slot] then
			data.Inventory[slot] = item
			if data.EquippedSlot == slot then data.Reload, data.Medkit = nil, nil; data.EquipRevision += 1 end
			if not data.EquippedSlot then data.EquippedSlot = slot; data.EquipRevision += 1 end
			return true
		end
	end
	-- When the bag is full, the new item replaces the one being held, whatever kind it is.
	local slot = data.EquippedSlot
	if not slot then return false end
	local replaced = data.Inventory[slot]
	data.Inventory[slot], data.Reload, data.Medkit = item, nil, nil
	data.EquipRevision += 1
	return true, replaced
end

-- True if `slot` is a real inventory slot number.
local function validSlot(slot)
	return typeof(slot) == "number" and slot % 1 == 0 and slot >= 1 and slot <= ItemConfig.MaxInventorySlots
end

-- Swaps the items in two slots.
function InventoryStore.Swap(player, firstSlot, secondSlot)
	local data = InventoryStore.GetData(player)
	if validSlot(firstSlot) and validSlot(secondSlot) and firstSlot ~= secondSlot and data.Inventory[firstSlot] then
		data.Inventory[firstSlot], data.Inventory[secondSlot] = data.Inventory[secondSlot], data.Inventory[firstSlot]
		if data.EquippedSlot == firstSlot then data.EquippedSlot = secondSlot
		elseif data.EquippedSlot == secondSlot then data.EquippedSlot = firstSlot end
	end
end

-- Makes a slot the one in the player's hands.
function InventoryStore.Equip(player, slot)
	local data = InventoryStore.GetData(player)
	if validSlot(slot) then
		if data.EquippedSlot ~= slot then
			data.Reload = nil
			data.Medkit = nil
			data.EquipRevision += 1
		end
		data.EquippedSlot = slot
	end
end

-- Removes the held item from the inventory and returns it.
function InventoryStore.DropEquipped(player)
	local data = InventoryStore.GetData(player)
	local slot = data.EquippedSlot
	local item = slot and data.Inventory[slot]
	if not item then return nil end
	data.EquipRevision += 1
	data.Reload = nil
	data.Medkit = nil
	data.Inventory[slot] = nil
	data.EquippedSlot = slot
	return item
end

-- The item a player is holding, and its weapon numbers if it is a gun. The numbers include
-- any attachment fitted to it.
function InventoryStore.GetEquippedWeapon(player)
	local data = InventoryStore.GetData(player)
	local item = data.EquippedSlot and (data.Inventory[data.EquippedSlot] or ItemConfig.Unarmed)
	return item, item and Attachments.Apply(item.Id, item.Attachment) or nil
end

-- Uses one bullet from the held gun. Returns nothing if the gun cannot fire.
function InventoryStore.ConsumeRound(player)
	if InventoryStore.GetData(player).Reload or InventoryStore.GetData(player).Medkit then return nil, nil end
	local item, weapon = InventoryStore.GetEquippedWeapon(player)
	if not weapon or not item.LoadedAmmo or item.LoadedAmmo <= 0 then return nil, nil end
	if not InventoryStore.HasInfiniteMagazine(player) then item.LoadedAmmo -= 1 end
	return item, weapon
end

-- True if a player has endless ammo switched on at the practice range.
function InventoryStore.HasInfiniteMagazine(player)
	return player:GetAttribute("InShootingRange") == true and player:GetAttribute("InRound") ~= true
		and InventoryStore.GetData(player).RangeInfiniteAmmo == true
end

-- Turns endless ammo at the practice range on or off.
function InventoryStore.ToggleRangeAmmo(player)
	if player:GetAttribute("InShootingRange") ~= true or player:GetAttribute("InRound") == true then return false end
	local data = InventoryStore.GetData(player)
	data.RangeInfiniteAmmo = not data.RangeInfiniteAmmo
	player:SetAttribute("RangeInfiniteAmmo", data.RangeInfiniteAmmo)
	if data.RangeInfiniteAmmo then
		data.Reload = nil
		for _, item in data.Inventory do
			local weapon = Attachments.Apply(item.Id, item.Attachment)
			if weapon then item.LoadedAmmo = weapon.MagazineSize end
		end
	end
	return true
end

-- Starts a reload if the gun is not full and there is spare ammo.
function InventoryStore.Reload(player, now)
	local data = InventoryStore.GetData(player)
	local item, weapon = InventoryStore.GetEquippedWeapon(player)
	if data.Reload or data.Medkit or not weapon or item.LoadedAmmo >= weapon.MagazineSize then return false end
	data.Reload = { Item = item, Character = player.Character, StartedAt = now, EndsAt = now + WeaponConfig.ReloadDuration }
	return true
end

-- Stops a reload.
function InventoryStore.CancelReload(player)
	InventoryStore.GetData(player).Reload = nil
end

-- Finishes a reload once enough time has passed, moving ammo into the gun.
function InventoryStore.FinishReload(player, now)
	local data = InventoryStore.GetData(player)
	local reload = data.Reload
	if not reload then return false end
	local item, weapon = InventoryStore.GetEquippedWeapon(player)
	if not weapon or item ~= reload.Item or player.Character ~= reload.Character or not InventoryStore.CanUseEquipment(player) then
		data.Reload = nil
		return false
	end
	if now < reload.EndsAt then return false end
	data.Reload = nil
	item.LoadedAmmo = weapon.MagazineSize
	return true
end

-- Gives a player the Golden Cache, or takes it away.
function InventoryStore.SetExtractionItem(player, item)
	local data = InventoryStore.GetData(player)
	local previous = data.ExtractionItem
	data.ExtractionItem = item
	return previous
end


-- True if a player is carrying the Golden Cache.
function InventoryStore.HasExtractionItem(player)
	return InventoryStore.GetData(player).ExtractionItem ~= nil
end

-- The carrier extracted: saves the reward for good. Also says whether it is an item they did not own before.
function InventoryStore.SecureExtraction(player)
	local data = InventoryStore.GetData(player)
	if not data.ExtractionItem then return false end
	local reward = data.ExtractionItem
	local unlocked = reward.ItemIndex and reward.ItemIndex > 0
	for _, saved in StorageService.GetItems(player) do
		if saved.ItemIndex == reward.ItemIndex then unlocked = false; break end
	end
	StorageService.Award(player, data.ExtractionItem)
	data.ExtractionItem = nil
	return true, unlocked and reward.RarityOdds or nil
end

-- Empties the inventory and hands out the chosen starting gear for a new raid. `substitute`
-- is optional: given an item, it returns the item to hand out instead (used when the raid's
-- rules ban a gun).
function InventoryStore.ResetForRound(player, substitute)
	InventoryStore.GetData(player).RangeInfiniteAmmo = false
	player:SetAttribute("RangeInfiniteAmmo", false)
	local data = InventoryStore.GetData(player)
	data.EquipRevision += 1
	data.Reload = nil
	data.Medkit = nil
	data.Inventory = {}
	local profile = StorageService.GetProgression(player)
	for slot, category in { "Gun", "Melee" } do
		local id = profile.Loadout[category]
		if id ~= "Fist" and ItemConfig.Items[id] and profile.Claimed[id] then
			-- The attachment chosen in the lobby goes on the starting gun.
			data.Inventory[slot] = createItem(substitute and substitute(id) or id, nil, category == "Gun" and profile.Loadout.Attachment or nil)
		end
	end
	data.EquippedSlot = 1
	for _, ammoType in ItemConfig.AmmoTypes do data.Ammo[ammoType] = ItemConfig.StarterAmmo[ammoType] or 0 end
	data.ExtractionItem = nil
end


-- On death: empties the inventory and returns everything, so it can be dropped on the ground.
function InventoryStore.DrainOnDeath(player)
	local data = InventoryStore.GetData(player)
	data.EquipRevision += 1
	data.Reload = nil
	data.Medkit = nil
	local items = {}
	for slot = 1, ItemConfig.MaxInventorySlots do
		if data.Inventory[slot] then table.insert(items, data.Inventory[slot]) end
	end
	local extractionItem = data.ExtractionItem
	data.Inventory = {}
	data.EquippedSlot = nil
	data.ExtractionItem = nil
	return items, extractionItem
end

return InventoryStore
