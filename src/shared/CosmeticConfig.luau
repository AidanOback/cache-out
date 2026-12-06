-- The list of wearable cosmetics. There are 10 styles (visor, cape, wings and so on) and
-- 20 finishes (from plain scrap up to the rarest), which makes 200 items in total.
-- Item number = (finish - 1) * 10 + style, so a higher number means a rarer finish.
-- Material names are written as text so this file can also load in tests outside Roblox.
local Config = {
	ContainerName = "CacheOutCosmetics",
	PartAttribute = "CacheOutCosmetic",
	Slots = { "Head", "Face", "Back" },
	SlotLabels = { Head = "Headwear", Face = "Face", Back = "Back" },
	-- Which body part each slot attaches to. The second name is a backup for older-style characters.
	SlotAttach = { Head = { "Head" }, Face = { "Head" }, Back = { "UpperTorso", "Torso" } },
	Styles = {
		{ Id = "Visor", Name = "Visor", Slot = "Face" },
		{ Id = "Helm", Name = "Helm", Slot = "Head" },
		{ Id = "Cape", Name = "Cape", Slot = "Back" },
		{ Id = "Horns", Name = "Horns", Slot = "Head" },
		{ Id = "Mask", Name = "Mask", Slot = "Face" },
		{ Id = "Jetpack", Name = "Jetpack", Slot = "Back" },
		{ Id = "Halo", Name = "Halo", Slot = "Head" },
		{ Id = "Blades", Name = "Blades", Slot = "Back" },
		{ Id = "Crown", Name = "Crown", Slot = "Head" },
		{ Id = "Wings", Name = "Wings", Slot = "Back" },
	},
	Finishes = {
		{ Name = "Scrap", Primary = Color3.fromRGB(122, 92, 70), Material = "CorrodedMetal",
			Secondary = Color3.fromRGB(70, 62, 58), SecondaryMaterial = "Metal" },
		{ Name = "Canvas", Primary = Color3.fromRGB(122, 128, 92), Material = "Fabric",
			Secondary = Color3.fromRGB(74, 66, 52), SecondaryMaterial = "Leather" },
		{ Name = "Timber", Primary = Color3.fromRGB(150, 104, 62), Material = "Wood",
			Secondary = Color3.fromRGB(88, 60, 38), SecondaryMaterial = "WoodPlanks" },
		{ Name = "Slate", Primary = Color3.fromRGB(98, 104, 112), Material = "Slate",
			Secondary = Color3.fromRGB(58, 62, 70), SecondaryMaterial = "Concrete" },
		{ Name = "Iron", Primary = Color3.fromRGB(92, 96, 104), Material = "Metal",
			Secondary = Color3.fromRGB(48, 50, 56), SecondaryMaterial = "DiamondPlate" },
		{ Name = "Copper", Primary = Color3.fromRGB(196, 120, 74), Material = "Metal",
			Secondary = Color3.fromRGB(92, 58, 42), SecondaryMaterial = "Metal" },
		{ Name = "Cobalt", Primary = Color3.fromRGB(52, 96, 190), Material = "Metal",
			Secondary = Color3.fromRGB(28, 40, 84), SecondaryMaterial = "SmoothPlastic" },
		{ Name = "Jade", Primary = Color3.fromRGB(62, 170, 120), Material = "Marble",
			Secondary = Color3.fromRGB(232, 226, 200), SecondaryMaterial = "SmoothPlastic" },
		{ Name = "Crimson", Primary = Color3.fromRGB(184, 40, 52), Material = "Metal",
			Secondary = Color3.fromRGB(40, 36, 40), SecondaryMaterial = "Metal" },
		{ Name = "Chrome", Primary = Color3.fromRGB(214, 220, 228), Material = "Metal", Reflectance = 0.35,
			Secondary = Color3.fromRGB(36, 40, 48), SecondaryMaterial = "SmoothPlastic" },
		{ Name = "Amethyst", Primary = Color3.fromRGB(150, 96, 220), Material = "Glass", Transparency = 0.25,
			Secondary = Color3.fromRGB(60, 40, 96), SecondaryMaterial = "Metal",
			Glow = Color3.fromRGB(190, 140, 255), Light = { Brightness = 0.6, Range = 7 } },
		{ Name = "Golden", Primary = Color3.fromRGB(238, 186, 62), Material = "Metal", Reflectance = 0.2,
			Secondary = Color3.fromRGB(120, 82, 22), SecondaryMaterial = "Metal",
			Glow = Color3.fromRGB(255, 224, 130), Light = { Brightness = 0.6, Range = 7 },
			Particles = { Kind = "Sparkle", Rate = 4, Colors = { Color3.fromRGB(255, 232, 150) } } },
		{ Name = "Frost", Primary = Color3.fromRGB(170, 220, 250), Material = "Ice",
			Secondary = Color3.fromRGB(236, 246, 255), SecondaryMaterial = "Glacier",
			Glow = Color3.fromRGB(150, 220, 255), Light = { Brightness = 0.8, Range = 8 },
			Particles = { Kind = "Mist", Rate = 5, Colors = { Color3.fromRGB(214, 240, 255) } } },
		{ Name = "Ember", Primary = Color3.fromRGB(255, 120, 40), Material = "CrackedLava",
			Secondary = Color3.fromRGB(40, 32, 32), SecondaryMaterial = "Basalt",
			Glow = Color3.fromRGB(255, 140, 40), Light = { Brightness = 1, Range = 9 },
			Particles = { Kind = "Ember", Rate = 8, Colors = { Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 70, 30) } } },
		{ Name = "Toxic", Primary = Color3.fromRGB(40, 48, 40), Material = "Metal",
			Secondary = Color3.fromRGB(26, 30, 26), SecondaryMaterial = "Metal",
			Glow = Color3.fromRGB(130, 255, 60), Light = { Brightness = 1, Range = 9 },
			Particles = { Kind = "Ember", Rate = 7, Colors = { Color3.fromRGB(170, 255, 90), Color3.fromRGB(60, 200, 40) } } },
		{ Name = "Plasma", Primary = Color3.fromRGB(30, 34, 60), Material = "Metal",
			Secondary = Color3.fromRGB(255, 70, 200), SecondaryMaterial = "Neon",
			Glow = Color3.fromRGB(60, 230, 255), Light = { Brightness = 1.2, Range = 10 },
			Particles = { Kind = "Sparkle", Rate = 9, Colors = { Color3.fromRGB(90, 235, 255), Color3.fromRGB(255, 90, 210) } } },
		{ Name = "Prism", Primary = Color3.fromRGB(255, 255, 255), Material = "Glass", Transparency = 0.35, Reflectance = 0.4,
			Secondary = Color3.fromRGB(255, 120, 200), SecondaryMaterial = "Neon",
			Glow = Color3.fromRGB(140, 255, 230), Light = { Brightness = 1.2, Range = 10 },
			Particles = { Kind = "Star", Rate = 9, Colors = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 230, 90),
				Color3.fromRGB(90, 255, 140), Color3.fromRGB(90, 170, 255), Color3.fromRGB(220, 110, 255) } } },
		{ Name = "Solar", Primary = Color3.fromRGB(255, 236, 170), Material = "Neon",
			Secondary = Color3.fromRGB(255, 170, 60), SecondaryMaterial = "Metal",
			Glow = Color3.fromRGB(255, 250, 210), Light = { Brightness = 1.6, Range = 12 },
			Particles = { Kind = "Ember", Rate = 12, Colors = { Color3.fromRGB(255, 250, 200), Color3.fromRGB(255, 180, 60) } },
			Trail = Color3.fromRGB(255, 226, 140) },
		{ Name = "Void", Primary = Color3.fromRGB(12, 10, 18), Material = "SmoothPlastic",
			Secondary = Color3.fromRGB(40, 20, 70), SecondaryMaterial = "Metal",
			Glow = Color3.fromRGB(150, 60, 255), Light = { Brightness = 1.4, Range = 11 },
			Particles = { Kind = "Void", Rate = 10, Colors = { Color3.fromRGB(120, 50, 220), Color3.fromRGB(14, 8, 26) } },
			Trail = Color3.fromRGB(150, 60, 255) },
		{ Name = "Singularity", Primary = Color3.fromRGB(255, 255, 255), Material = "ForceField",
			Secondary = Color3.fromRGB(10, 10, 14), SecondaryMaterial = "SmoothPlastic",
			Glow = Color3.fromRGB(255, 255, 255), Light = { Brightness = 1.8, Range = 13 },
			Particles = { Kind = "Star", Rate = 14, Colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 200, 255),
				Color3.fromRGB(255, 160, 240) } },
			Trail = Color3.fromRGB(255, 255, 255) },
	},
	-- Rarity names. Each one covers the finishes up to its Through number.
	Rarities = {
		{ Through = 4, Name = "Common", Color = Color3.fromRGB(120, 134, 148) },
		{ Through = 8, Name = "Uncommon", Color = Color3.fromRGB(38, 150, 96) },
		{ Through = 11, Name = "Rare", Color = Color3.fromRGB(42, 118, 214) },
		{ Through = 14, Name = "Epic", Color = Color3.fromRGB(140, 78, 214) },
		{ Through = 17, Name = "Legendary", Color = Color3.fromRGB(204, 138, 20) },
		{ Through = 20, Name = "Mythic", Color = Color3.fromRGB(214, 48, 88) },
	},
	Special = {
		RebirthCoin = { Name = "Rebirth", Color = Color3.fromRGB(204, 138, 20) },
		Legacy = { Name = "Legacy", Color = Color3.fromRGB(120, 134, 148) },
	},
}

-- How many different cosmetics exist.
Config.Count = #Config.Styles * #Config.Finishes

-- Looks up everything about one item number: its style, finish, slot, name and rarity.
function Config.Describe(index)
	if type(index) ~= "number" or index ~= index or index % 1 ~= 0 or index < 1 or index > Config.Count then return nil end
	local tier = math.floor((index - 1) / #Config.Styles) + 1
	local style = Config.Styles[(index - 1) % #Config.Styles + 1]
	local finish = Config.Finishes[tier]
	local rarity = Config.Rarities[#Config.Rarities]
	for _, band in Config.Rarities do
		if tier <= band.Through then rarity = band; break end
	end
	return { Index = index, Tier = tier, Style = style, Finish = finish, Slot = style.Slot,
		Name = finish.Name .. " " .. style.Name, Rarity = rarity }
end

-- The rarity of any saved item, including Rebirth Coins and old caches from before cosmetics existed.
function Config.RarityOf(item)
	local info = type(item) == "table" and Config.Describe(item.ItemIndex)
	if info then return info.Rarity end
	return type(item) == "table" and item.Kind == "RebirthCoin" and Config.Special.RebirthCoin or Config.Special.Legacy
end

-- Works out what a player is really wearing. The saved choice is only what they asked for.
-- Anything they no longer own (sold, listed or lost) is left out automatically.
function Config.Resolve(selection, items)
	local owned, result = {}, {}
	for _, item in items or {} do
		if type(item) == "table" and item.ItemIndex then owned[item.ItemIndex] = true end
	end
	for _, slot in Config.Slots do
		local index = type(selection) == "table" and selection[slot] or nil
		local info = index ~= nil and owned[index] and Config.Describe(index) or nil
		if info and info.Slot == slot then result[slot] = index end
	end
	return result
end

return Config
