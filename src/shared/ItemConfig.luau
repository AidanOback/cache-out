-- Every item a player can hold or pick up, plus the rules for inventories and pickups.
local WeaponConfig = require(script.Parent.WeaponConfig)

-- The items. GroundSize is how big the item looks when it lies on the floor.
local items = {
	Fist = { DisplayName = "Fist", Type = "Unarmed", Color = Color3.fromRGB(131, 142, 116), GroundSize = Vector3.new(0.9, 0.5, 0.8) },
	Notebook = { DisplayName = "Notebook", Type = "Item", Color = Color3.fromRGB(136, 126, 97), GroundSize = Vector3.new(0.7, 0.9, 0.15) },
	Scythe = { DisplayName = "Scythe", Type = "Item", Color = Color3.fromRGB(132, 145, 151), GroundSize = Vector3.new(2.2, 0.5, 3.8) },
	Knife = { DisplayName = "Knife", Type = "Item", Color = Color3.fromRGB(175, 180, 190), GroundSize = Vector3.new(0.35, 0.15, 2.6) },
	Medkit = { DisplayName = "Medkit", Type = "Item", Color = Color3.fromRGB(190, 55, 55), GroundSize = Vector3.new(1.6, 0.8, 1.3) },
	HeartbeatSensor = { DisplayName = "Heartbeat Sensor", Type = "Item", Color = Color3.fromRGB(93, 168, 123), GroundSize = Vector3.new(0.9, 0.6, 0.4) },
	LightAmmo = { DisplayName = "Light Ammo", Type = "Ammo", AmmoType = "Light", AmmoAmount = 60, Color = Color3.fromRGB(220, 205, 95), GroundSize = Vector3.new(1.1, 0.7, 0.9) },
	MediumAmmo = { DisplayName = "Medium Ammo", Type = "Ammo", AmmoType = "Medium", AmmoAmount = 60, Color = Color3.fromRGB(110, 180, 110), GroundSize = Vector3.new(1.1, 0.7, 0.9) },
	HeavyAmmo = { DisplayName = "Heavy Ammo", Type = "Ammo", AmmoType = "Heavy", AmmoAmount = 20, Color = Color3.fromRGB(200, 115, 80), GroundSize = Vector3.new(1.1, 0.7, 0.9) },
	ExplosiveAmmo = { DisplayName = "Explosive Ammo", Type = "Ammo", AmmoType = "Explosive", AmmoAmount = 5, Color = Color3.fromRGB(210, 80, 65), GroundSize = Vector3.new(1.1, 0.7, 0.9) },
	GoldenExtraction = { DisplayName = "Unidentified Golden Item", Type = "Extraction", Color = Color3.fromRGB(255, 190, 35), GroundSize = Vector3.new(1.2, 1.2, 1.2) },
}

for weaponId, weapon in WeaponConfig.Weapons do
	items[weaponId] = { DisplayName = weapon.DisplayName, Type = "Weapon", Color = weapon.Color, GroundSize = weapon.GroundSize }
end
-- Sort every item into Melee, Gun or Utility.
for id, item in items do
	item.Category = WeaponConfig.Melee[id] and "Melee" or WeaponConfig.Weapons[id] and "Gun" or "Utility"
end

-- Colours for the three equipment tiers, and which tier each item belongs to.
local equipmentRarities = {
    Common = { Color = Color3.fromRGB(48, 52, 59), Accent = Color3.fromRGB(121, 129, 141), GroundColor = Color3.fromRGB(149, 160, 174) },
    Standard = { Color = Color3.fromRGB(43, 55, 68), Accent = Color3.fromRGB(106, 142, 178), GroundColor = Color3.fromRGB(65, 137, 207) },
    Rare = { Color = Color3.fromRGB(66, 47, 53), Accent = Color3.fromRGB(172, 116, 127), GroundColor = Color3.fromRGB(204, 86, 107) },
}
for id, item in items do
    item.Rarity = (id == "Scythe" or id == "Deagle" or id == "Sniper") and "Rare"
        or (id == "Pistol" or id == "Fist") and "Common" or "Standard"
end

return {
    -- What a player holds when they have nothing equipped.
    Unarmed = table.freeze({ Id = "Fist", Default = true }),
    EquipmentRarities = equipmentRarities,
    StarterSlot = 1,
	-- How many items a player can carry.
	MaxInventorySlots = 5,
	-- How far away an item can be picked up from.
	PickupDistance = 18,
	-- How far from the crosshair, in pixels, an item can be and still be picked.
	PickupFocusPixels = 48,
	-- Items this close to the player can be picked anywhere in the front half of the screen.
	PickupAssistDistance = 8,
	-- An item counts as reachable if it is this close to whatever is in the way, so loot
	-- lying against a floor, chest or prop can always be picked up.
	PickupOcclusionTolerance = 1.5,
	-- Dropped items are spread out in a ring this wide around where they were dropped.
	DropScatterRadius = 2.4,
	-- The biggest size, in studs, of the spinning reward shown where the Golden Cache lies.
	ExtractionDisplaySize = 2.2,
	-- What every player starts a raid with.
	StarterItems = { "Pistol" },
	StarterAmmo = { Light = 48, Medium = 60, Heavy = 20, Explosive = 3 },
	-- Lists used when the game picks random loot.
	WeaponLoot = { "ReliableSMG", "CloseSMG", "BalancedAR", "FastAR", "HeavyAR", "Shotgun", "Deagle", "Sniper" },
	MeleeLoot = { "Knife", "Scythe" },
	AmmoLoot = { "LightAmmo", "MediumAmmo", "HeavyAmmo", "ExplosiveAmmo" },
	AmmoTypes = { "Light", "Medium", "Heavy", "Explosive" },
	-- Rarity names and colours for old-style caches, keyed by their "1 in N" odds.
	Rarities = {
		[2] = { Name = "Common", Color = Color3.fromRGB(180, 195, 205) },
		[3] = { Name = "Uncommon", Color = Color3.fromRGB(96, 214, 154) },
		[7] = { Name = "Rare", Color = Color3.fromRGB(88, 176, 255) },
		[43] = { Name = "Epic", Color = Color3.fromRGB(195, 132, 255) },
		[1806] = { Name = "Legendary", Color = Color3.fromRGB(255, 202, 92) },
	},
	Items = items,
}
