-- Items lying in the world: creating them, spreading out dropped loot, and clearing them away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ItemConfig = require(ReplicatedStorage.Shared.ItemConfig)
local WeaponModels = require(ReplicatedStorage.Shared.WeaponModels)
local ExtractionDisplay = require(script.Parent.ExtractionDisplay)

local GroundItemService = {}
local folder = Workspace:FindFirstChild("GroundItems") or Instance.new("Folder")
folder.Name = "GroundItems"
folder.Parent = Workspace
local nextId = 0

-- The folder that holds every item on the ground.
function GroundItemService.GetFolder() return folder end

-- When finding a place for an item, other loot, chests, characters and bots are ignored.
local function placementParams()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excluded = { folder }
	for _, name in { "LootChests", "RaidBots" } do
		local other = Workspace:FindFirstChild(name)
		if other then table.insert(excluded, other) end
	end
	for _, player in Players:GetPlayers() do if player.Character then table.insert(excluded, player.Character) end end
	params.FilterDescendantsInstances = excluded
	params.RespectCanCollide = true
	return params
end

-- Works out where `count` dropped items should land, in a ring around `origin`. A spot behind a
-- wall or with no floor under it is swapped for the origin itself, so nothing ends up inside
-- a wall or off the map.
function GroundItemService.Scatter(origin, count)
	local params = placementParams()
	local positions = {}
	local radius = count > 1 and ItemConfig.DropScatterRadius or 0
	for index = 1, count do
		local angle = (index - 1) * math.pi * 2 / count
		local offset = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local blocked = radius > 0 and Workspace:Raycast(origin, offset.Unit * (radius + 1), params)
		local candidate = blocked and origin or origin + offset
		if candidate ~= origin and not Workspace:Raycast(candidate + Vector3.yAxis * 0.25, -Vector3.yAxis * 8, params) then candidate = origin end
		positions[index] = candidate
	end
	return positions
end

-- Puts an item in the world at a position. `attributes` carries extra details (used for the
-- Golden Cache) and `groundPosition` is where its glowing pad sits.
function GroundItemService.Create(itemId, position, attributes, groundPosition)
	local definition = ItemConfig.Items[itemId]
	if not definition or definition.Type == "Ammo" or definition.Type == "Unarmed" then return nil end
	if not groundPosition then
		local hit = Workspace:Raycast(position + Vector3.yAxis * 0.25, -Vector3.yAxis * 24, placementParams())
		groundPosition = hit and hit.Position or position - Vector3.yAxis * (definition.GroundSize.Y / 2 + 0.12)
	end
	nextId += 1
	local part = Instance.new("Part")
	part.Name = itemId .. "Pickup" .. nextId
	part.Anchored = true
	part.CanCollide = false
	part.Color = definition.Color
	part.Material = definition.Type == "Extraction" and Enum.Material.Neon or Enum.Material.SmoothPlastic
	part.Position = definition.Type == "Extraction" and position or groundPosition + Vector3.yAxis * (definition.GroundSize.Y / 2 + 0.12)
	part.Size = definition.GroundSize
	-- The Golden Cache shows the actual reward it holds rather than a plain cube.
	local reward = definition.Type == "Extraction" and ExtractionDisplay.Build(attributes) or nil
	local visual = not reward and WeaponModels.Build(itemId, false) or nil
	if reward then
		local _, rewardSize = reward:GetBoundingBox()
		reward:ScaleTo(ItemConfig.ExtractionDisplaySize / math.max(rewardSize.X, rewardSize.Y, rewardSize.Z, 0.01))
		local bounds = reward:GetBoundingBox()
		reward:PivotTo(reward:GetPivot() + part.Position - bounds.Position)
		-- Stuck to an invisible part that spins, so the whole item turns with it.
		for _, piece in reward:GetDescendants() do
			if not piece:IsA("BasePart") then continue end
			piece.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = part, piece, piece
		end
		part.Transparency = 1
		reward.Parent = part
		visual = reward
	elseif visual then
		local _, originalSize = visual:GetBoundingBox()
		if definition.Type == "Weapon" then
			visual:ScaleTo(definition.GroundSize.X / math.max(originalSize.X, originalSize.Z))
		end
		local yaw = math.rad((nextId * 137) % 360)
		visual:PivotTo(CFrame.Angles(0, yaw, definition.Type == "Ammo" and 0 or math.rad(80)))
		local bounds, size = visual:GetBoundingBox()
		local center = groundPosition + Vector3.yAxis * (size.Y / 2 + 0.12)
		visual:PivotTo(visual:GetPivot() + center - bounds.Position)
		part.CFrame = CFrame.new(center)
		part.Size = size
		part.Transparency = 1
		visual.Parent = part
	elseif definition.Type == "Ammo" then
		part.Material = Enum.Material.Metal
		part.Color = Color3.fromRGB(91, 94, 66)
	end
	part:SetAttribute("ItemId", itemId)
	for key, value in attributes or {} do part:SetAttribute(key, value) end
	part.Parent = folder
	if definition.Type == "Weapon" then
		local rarity = ItemConfig.EquipmentRarities[definition.Rarity]
		WeaponModels.AddGroundBase(part, rarity.GroundColor, Vector3.new(math.max(1.15, part.Size.X + 0.25), 0, math.max(1.15, part.Size.Z + 0.25)),
			CFrame.new(groundPosition + Vector3.yAxis * 0.035))
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = "LootHighlight"
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = definition.Type == "Extraction" and 0.65 or 1
	highlight.Adornee = visual or part
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.OutlineColor = definition.Color
	highlight.Parent = part
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "LootLabel"
	-- Every item shows a name tag when a player is close, so loot is easy to spot.
	billboard.Enabled = true
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = definition.Type == "Extraction" and 28 or 14
	billboard.Size = UDim2.fromOffset(176, 44)
	billboard.StudsOffset = Vector3.new(0, part.Size.Y / 2 + 0.65, 0)
	billboard.Parent = part
	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(22, 29, 26)
	card.BackgroundTransparency = 0.18
	card.BorderSizePixel = 0
	card.Parent = billboard
	local corners = Instance.new("UICorner")
	corners.CornerRadius = UDim.new(0, 6)
	corners.Parent = card
	local stripe = Instance.new("Frame")
	stripe.Position = UDim2.fromOffset(0, 8)
	stripe.Size = UDim2.new(0, 2, 1, -16)
	stripe.BackgroundColor3 = definition.Color
	stripe.BorderSizePixel = 0
	stripe.Parent = card
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Position = UDim2.fromOffset(10, 4)
	label.Size = UDim2.new(1, -18, 0, definition.Type == "Extraction" and 36 or 19)
	label.Text = attributes and attributes.DisplayText or definition.DisplayName
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 1
	label.TextSize = 12
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.Parent = card
	if definition.Type ~= "Extraction" then
		local detail = Instance.new("TextLabel")
		detail.BackgroundTransparency = 1
		detail.Position = UDim2.fromOffset(10, 24)
		detail.Size = UDim2.new(1, -18, 0, 14)
		detail.Font = Enum.Font.GothamMedium
		detail.TextSize = 10
		detail.TextColor3 = Color3.fromRGB(167, 186, 174)
		detail.TextXAlignment = Enum.TextXAlignment.Left
		detail.Text = definition.Type == "Ammo" and ("+" .. definition.AmmoAmount .. "  " .. definition.AmmoType:upper() .. " ROUNDS")
			or (definition.Type == "Weapon" and "WEAPON  /  FIELD GEAR" or "EQUIPMENT")
		detail.Parent = card
	end
	if definition.Type == "Extraction" then
		task.spawn(function()
			while part.Parent do part.CFrame *= CFrame.Angles(0, math.rad(1.5), 0); task.wait() end
		end)
	end
	return part
end

-- Removes every item from the ground.
function GroundItemService.Clear() folder:ClearAllChildren() end
return GroundItemService
