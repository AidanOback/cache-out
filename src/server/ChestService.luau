-- Loot chests: placing them around the map, deciding what is inside, and opening them.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").Shared
local TweenService = game:GetService("TweenService")
local Config = require(Shared.ChestConfig)
local ItemConfig = require(Shared.ItemConfig)
local ArenaService = require(script.Parent.ArenaService)
local CityLoot = require(script.Parent.CityLoot)
local GroundItemService = require(script.Parent.GroundItemService)
local RaidRules = require(script.Parent.RaidRules)
local ChestService = { Chests = {} }
local folder = Workspace:FindFirstChild("LootChests") or Instance.new("Folder")
folder.Name, folder.Parent = "LootChests", Workspace
local random = Random.new()

-- Decides what a chest holds: one piece of gear, picked at random unless a certain one is promised.
function ChestService.RollContents(highTier, guaranteedGear)
	if guaranteedGear then return { RaidRules.ChestItem(guaranteedGear) } end
	local utilityChance = highTier and Config.GoldUtilityChance or Config.NormalUtilityChance
	if random:NextNumber(0, 1) < utilityChance then
		local utilities = highTier and Config.GoldUtilities or Config.NormalUtilities
		return { utilities[random:NextInteger(1, #utilities)] }
	end
	local weapons = {}
	for _, weaponId in Config.Weapons do
		if not RaidRules.Banned(weaponId) then table.insert(weapons, weaponId) end
	end
	return { weapons[random:NextInteger(1, #weapons)] }
end

-- Builds one chest in the world.
local function createChest(position, highTier, guaranteedGear)
	local root = Instance.new("Part")
	root.Name = highTier and "HighTierChest" or "SupplyChest"
	root.Size = Vector3.new(3.8, 1.65, 2.5)
	root.CFrame = CFrame.new(position + Vector3.yAxis * 0.875) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
	root.Anchored = true
	root.Material = Enum.Material.Metal
	root.Color = Color3.fromRGB(48, 58, 51)
	root:SetAttribute("LootChest", true)
	root:SetAttribute("HighTier", highTier)
	root:SetAttribute("Opened", false)
	root.Parent = folder
	-- Adds one decorative piece to the chest (lid, bands, glow strip).
	local function detail(name, size, offset, material, color)
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame = name, size, root.CFrame * CFrame.new(offset)
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		part.Material, part.Color, part.Parent = material, color, root
		return part
	end
	local color = highTier and Config.HighTierColor or Config.NormalColor
	local lid = detail("Lid", Vector3.new(4, 0.28, 2.7), Vector3.new(0, 0.96, 0), Enum.Material.Metal, Color3.fromRGB(67, 76, 66))
	local glow = detail("SealGlow", Vector3.new(3.6, 0.08, 0.04), Vector3.new(0, 0.58, -1.27), Enum.Material.Neon, color)
	for _, x in { -1.45, 1.45 } do
		detail("Reinforcement", Vector3.new(0.16, 1.65, 2.56), Vector3.new(x, 0, 0), Enum.Material.Metal, Color3.fromRGB(28, 33, 31))
	end
	detail("Latch", Vector3.new(0.38, 0.48, 0.15), Vector3.new(0, 0.32, -1.3), Enum.Material.Metal, color)
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows, light.Parent = color, 0.7, 10, true, glow
	local outline = Instance.new("Highlight")
	outline.Name, outline.Adornee = "LootHighlight", root
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.FillTransparency, outline.OutlineTransparency, outline.OutlineColor = 1, 0.65, color
	outline.Parent = root
	local contents = ChestService.RollContents(highTier, guaranteedGear)
	ChestService.Chests[root] = { Contents = contents, Lid = lid, Light = light, Glow = glow, Outline = outline }
	return root
end

-- Removes every chest.
function ChestService.Clear()
	table.clear(ChestService.Chests)
	folder:ClearAllChildren()
end

-- Places this raid's chests on clear ground and fills them.
function ChestService.Spawn(occupied)
	ChestService.Clear()
	local city = ArenaService.Definition and ArenaService.Definition.Optimized
	local cityFloors = city and CityLoot.CollectFloors(ArenaService)
	for index = 1, Config.Count do
		local position
		if cityFloors then
			local indoors = index <= Config.CityIndoorCount
			position = CityLoot.Position(ArenaService, occupied, indoors, cityFloors)
				or CityLoot.Position(ArenaService, occupied, not indoors, cityFloors)
		else
			position = ArenaService.RandomGround(Config.PlacementRadius, occupied)
				or ArenaService.RandomGround(Config.FallbackPlacementRadius, occupied)
		end
		if not position then warn("Cache Out: placed only " .. (index - 1) .. " of " .. Config.Count .. " chests; remaining surfaces are blocked."); break end
		local highTier = index <= Config.HighTierCount
		-- The first normal chest keeps the guaranteed sensor.
		local guaranteed = index == Config.HighTierCount + 1 and Config.GuaranteedUtility or nil
		createChest(position, highTier, guaranteed)
		table.insert(occupied, position)
	end
end

-- Where item number `index` out of `count` is shown: in a row along the top of the chest.
function ChestService.DisplayPosition(chest, index, count)
	local along = count > 1 and ((index - 1) / (count - 1) - 0.5) * (chest.Size.X - 1.2) or 0
	return chest.CFrame:PointToWorldSpace(Vector3.new(along, chest.Size.Y / 2 + Config.LootDisplayHeight, 0))
end

-- Opens a chest and lays its loot out on top of it. Returns false if it was already open.
-- `withheld` is optional: the position in the chest's contents of one item that was taken
-- straight out (by a bot) and so is not laid out.
function ChestService.Reveal(chest, withheld)
	local state = ChestService.Chests[chest]
	if not state or state.Opened or not chest.Parent then return false end
	-- Mark it open first, so two openers at the same moment can never both get the loot.
	state.Opened = true
	chest:SetAttribute("Opened", true)
	state.Light.Enabled = false
	state.Outline:Destroy()
	state.Glow.Material = Enum.Material.Metal
	state.Glow.Color = Color3.fromRGB(73, 79, 71)
	local lidFrame = chest.CFrame * CFrame.new(0, 0.96, 1.35) * CFrame.Angles(math.rad(-105), 0, 0) * CFrame.new(0, 0, -1.35)
	TweenService:Create(state.Lid, TweenInfo.new(0.3), { CFrame = lidFrame }):Play()
	-- Loot sits on top of the open chest. The chest was placed on clear ground with open space
	-- above it, so an item there can never sink into the floor, a wall or a prop.
	for index, itemId in state.Contents do
		if index ~= withheld then
			local display = ChestService.DisplayPosition(chest, index, #state.Contents)
			GroundItemService.Create(itemId, display, nil, display)
		end
	end
	return true
end

-- A player asks to open a chest. The server checks they are in the raid, alive, close enough
-- and can actually see the chest before opening it.
function ChestService.Open(player, chest)
	local state = ChestService.Chests[chest]
	local character = player.Character
	local body = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not state or state.Opened or not chest.Parent or player:GetAttribute("InRound") ~= true or player:GetAttribute("RaidStartLocked") == true
		or not body or body.Health <= 0 or not root or (root.Position - chest.Position).Magnitude > ItemConfig.PickupDistance then return false end
	local head = character:FindFirstChild("Head") or root
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { character }
	local hit = Workspace:Raycast(head.Position, chest.Position - head.Position, params)
	-- Something touching the chest (a floor edge, a prop next to it) does not hide it. A wall does.
	if hit and hit.Instance ~= chest and not hit.Instance:IsDescendantOf(chest) and not (hit.Position
		and (hit.Position - chest.Position).Magnitude <= chest.Size.Magnitude / 2 + ItemConfig.PickupOcclusionTolerance) then return false end
	return ChestService.Reveal(chest)
end

return ChestService
