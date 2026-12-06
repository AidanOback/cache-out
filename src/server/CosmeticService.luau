-- Wearing cosmetics. A player's device can only ask. The server decides what they own,
-- saves what they chose, and attaches the items to their character.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Storage = require(script.Parent.StorageService)
local Config = require(ReplicatedStorage.Shared.CosmeticConfig)
local Models = require(ReplicatedStorage.Shared.CosmeticModels)
local Cosmetics = { Applied = {} }

-- What a player is wearing right now, by slot.
function Cosmetics.Equipped(player)
	if not Storage.IsLoaded(player) then return {} end
	return Config.Resolve(Storage.GetProgression(player).Cosmetics, Storage.GetItems(player))
end

-- Saves a change to what a player is wearing.
local function save(player, change)
	local ok = Storage.UpdateAccount(player.UserId, function(account)
		local profile = account.Progression
		profile.Cosmetics = type(profile.Cosmetics) == "table" and profile.Cosmetics or {}
		change(profile.Cosmetics)
	end)
	if ok then Cosmetics.Refresh(player) end
	return ok
end

-- A player asks to wear an item. They must own it.
function Cosmetics.Equip(player, index)
	local info = Config.Describe(index)
	if not info or not Storage.IsLoaded(player) then return false, "That cosmetic is unavailable." end
	local owned = false
	for _, item in Storage.GetItems(player) do
		if item.ItemIndex == index then owned = true; break end
	end
	if not owned then return false, "Extract or buy this cosmetic before wearing it." end
	if not save(player, function(selection) selection[info.Slot] = index end) then
		return false, "Could not save your look. Please retry."
	end
	return true, info.Name .. " equipped."
end

-- A player asks to take off whatever is in a slot.
function Cosmetics.Unequip(player, slot)
	if type(slot) ~= "string" or not Config.SlotAttach[slot] or not Storage.IsLoaded(player) then
		return false, "That cosmetic slot is unavailable."
	end
	if not save(player, function(selection) selection[slot] = nil end) then
		return false, "Could not save your look. Please retry."
	end
	return true, Config.SlotLabels[slot] .. " cleared."
end

-- Finds the body part an item in this slot attaches to.
local function bodyPart(character, slot)
	for _, name in Config.SlotAttach[slot] do
		local found = character:FindFirstChild(name)
		if found and found:IsA("BasePart") then return found end
	end
	return nil
end

-- Takes every cosmetic off a character.
function Cosmetics.Clear(character)
	local applied = Cosmetics.Applied[character]
	if applied then applied.Folder:Destroy() end
	Cosmetics.Applied[character] = nil
end

-- Puts the right cosmetics on a player. Safe to call often: it only rebuilds when something changed.
function Cosmetics.Refresh(player)
	local character = player.Character
	if not character then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local equipped = humanoid and humanoid.Health > 0 and Cosmetics.Equipped(player) or {}
	local targets, signature = {}, {}
	for _, slot in Config.Slots do
		local target = equipped[slot] and bodyPart(character, slot) or nil
		targets[slot] = target
		table.insert(signature, target and tostring(equipped[slot]) or "-")
	end
	signature = table.concat(signature, ",")
	local applied = Cosmetics.Applied[character]
	if applied and applied.Signature == signature and applied.Folder.Parent == character then
		local same = true
		for _, slot in Config.Slots do same = same and applied.Targets[slot] == targets[slot] end
		if same then return end
	end
	Cosmetics.Clear(character)
	local folder = Instance.new("Folder")
	folder.Name = Config.ContainerName
	for _, slot in Config.Slots do
		local target = targets[slot]
		local model = target and Models.Build(equipped[slot], { Effects = true })
		if not model then continue end
		for _, part in model:GetChildren() do
			if not part:IsA("BasePart") then continue end
			local offset = part.CFrame
			local weld = Instance.new("Weld")
			weld.Name, weld.Part0, weld.Part1, weld.C0 = "CosmeticWeld", target, part, offset
			part.CFrame, part.Anchored = target.CFrame * offset, false
			weld.Parent, part.Parent = part, folder
		end
		model:Destroy()
	end
	folder.Parent = character
	Cosmetics.Applied[character] = { Folder = folder, Signature = signature, Targets = targets }
end

-- Keeps a character's cosmetics correct as its body changes.
local function watchCharacter(player, character)
	-- Re-checks the cosmetics if this is still the player's current character.
	local function refresh()
		if player.Character == character then Cosmetics.Refresh(player) end
	end
	-- AvatarController swaps the body parts when it applies the blocky shape, so re-attach after that.
	character:GetAttributeChangedSignal("BlockyAppearanceReady"):Connect(refresh)
	character.ChildAdded:Connect(function(child)
		if child:IsA("BasePart") then task.defer(refresh) end
	end)
	character.AncestryChanged:Connect(function()
		if not character.Parent then Cosmetics.Applied[character] = nil end
	end)
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not humanoid then return end
		-- Items come loose when a character dies. Remove them so they do not fall through the map.
		humanoid.Died:Connect(function() Cosmetics.Clear(character) end)
		refresh()
	end)
end

-- Hooks up one player.
function Cosmetics.SetupPlayer(player)
	player.CharacterAdded:Connect(function(character) watchCharacter(player, character) end)
	if player.Character then watchCharacter(player, player.Character) end
	-- Loading, extracting, buying, selling and listing all change the saved data, which triggers a refresh.
	player:GetAttributeChangedSignal("StorageRevision"):Connect(function() Cosmetics.Refresh(player) end)
end

-- Starts the service: sets up players and refreshes cosmetics whenever saved data changes.
function Cosmetics.Start()
	if Cosmetics.Started then return end
	Cosmetics.Started = true
	for _, player in Players:GetPlayers() do Cosmetics.SetupPlayer(player) end
	Players.PlayerAdded:Connect(Cosmetics.SetupPlayer)
end

return Cosmetics
