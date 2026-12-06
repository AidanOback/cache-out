local Config, Models, Catalog = modules.CosmeticConfig, modules.CosmeticModels, modules.ExtractionCatalog
local Storage, Progression, Market, Cosmetics = modules.StorageService, modules.ProgressionService, modules.MarketService, modules.CosmeticService

-- Catalog identity: every odds entry is one named wearable, and the odds themselves are unchanged.
local names, slotsMatch, unique = {}, true, true
for index, item in Catalog.Items do
	local info = Config.Describe(index)
	unique = unique and names[item.DisplayName] == nil
	names[item.DisplayName] = true
	slotsMatch = slotsMatch and info ~= nil and info.Name == item.DisplayName and info.Slot == item.Slot
		and table.find(Config.Slots, item.Slot) ~= nil
end
check(#Catalog.Items == 200 and Config.Count == 200 and unique and slotsMatch,
	"All 200 catalog entries are uniquely named cosmetics with a valid slot")
check(Catalog.Items[1].DisplayName == "Scrap Visor" and Catalog.Items[200].DisplayName == "Singularity Wings"
	and Catalog.Items[10].RarityOdds == 110 and Catalog.Items[183].RarityOdds == 66612 and Catalog.Items[183].Secret
	and not Catalog.Items[182].Secret, "Naming cosmetics leaves catalog odds and secret entries exactly as they were")
check(Catalog.Name({ ItemIndex = 14, DisplayName = "1 in 210" }) == "Canvas Horns" and Catalog.Name({ Kind = "RebirthCoin" }) == "Rebirth Coin"
	and Catalog.Name({ DisplayName = "Golden Cache", RarityOdds = 43 }) == "Golden Cache",
	"Records saved under old odds-only names display their current cosmetic name")
check(Catalog.Attributes(Catalog.Items[25]).DisplayText == "Timber Mask (1 in 650)" and Catalog.Attributes(Catalog.Void).DisplayText == "Void",
	"The ground cache label names its cosmetic and odds")
check(Config.Describe(0) == nil and Config.Describe(201) == nil and Config.Describe(1.5) == nil and Config.Describe(0 / 0) == nil
	and Config.Describe("7") == nil and Config.Describe(nil) == nil, "Cosmetic lookups reject out-of-range and malformed indexes")
check(Config.RarityOf(Catalog.Items[1]).Name == "Common" and Config.RarityOf(Catalog.Items[200]).Name == "Mythic"
	and Config.RarityOf(Catalog.Coin).Name == "Rebirth" and Config.RarityOf({ RarityOdds = 43 }).Name == "Legacy",
	"Rarity bands follow finish tier, with coins and legacy caches labelled separately")

-- Geometry: every item builds from safe, uniquely named parts.
local buildable, safe, distinct, lit, plain = true, true, true, true, true
for index = 1, Config.Count do
	local model, info = Models.Build(index, { Effects = true })
	local seen, pieces, lights = {}, 0, 0
	for _, piece in model:GetDescendants() do
		if piece:IsA("BasePart") then
			pieces += 1
			safe = safe and not piece.CanCollide and not piece.CanQuery and not piece.CanTouch and piece.Massless
				and piece:GetAttribute(Config.PartAttribute) == true
			distinct = distinct and not seen[piece.Name]
			seen[piece.Name] = true
		elseif piece:IsA("PointLight") then lights += 1 end
	end
	buildable = buildable and pieces >= 4 and model:GetAttribute("Slot") == info.Slot
	if info.Finish.Light then lit = lit and lights == 1 else plain = plain and lights == 0 end
	model:Destroy()
end
check(buildable and safe and distinct, "Every cosmetic builds from uniquely named parts that cannot collide or intercept shots")
check(lit and plain, "Only glowing finishes add a light, and each adds exactly one")
local preview = Models.Build(47, { Mannequin = true })
local hasBody, hasEffects = false, false
for _, piece in preview:GetDescendants() do
	hasBody = hasBody or piece.Name:find("Mannequin") ~= nil
	hasEffects = hasEffects or piece:IsA("PointLight") or piece:IsA("ParticleEmitter") or piece:IsA("Trail")
end
check(hasBody and not hasEffects, "Menu previews show a body stand-in and skip effects a viewport cannot draw")
preview:Destroy()

-- Selection rules.
local owned = { { ItemIndex = 2 }, { ItemIndex = 13 }, { Kind = "RebirthCoin", ItemIndex = 0 } }
local resolved = Config.Resolve({ Head = 2, Back = 13, Face = 1 }, owned)
check(resolved.Head == 2 and resolved.Back == 13 and resolved.Face == nil, "Only owned cosmetics resolve as worn")
resolved = Config.Resolve({ Head = 13, Back = 2, Face = 0 }, owned)
check(next(resolved) == nil and next(Config.Resolve(nil, owned)) == nil and next(Config.Resolve({ Head = 2 }, nil)) == nil,
	"A cosmetic cannot be worn in another slot, and missing data resolves to nothing")

-- Server equip flow on a Studio session account.
local savedStudio = services.RunService.IsStudio
services.RunService.IsStudio = function() return true end
local wearer, buyer = player(-7301), player(-7302)
for _, who in { wearer, buyer } do Storage.SetupPlayer(who) end
local function rig(who)
	local character = object("Model")
	for name, height in { Head = 4.5, UpperTorso = 3, HumanoidRootPart = 3 } do
		local part = object("Part")
		part.Name, part.Size, part.CFrame, part.Parent = name, Vector3.new(2, 1.6, 1), CFrame.new(10, height, -4), character
	end
	local humanoid = object("Humanoid")
	humanoid.Health, humanoid.Parent = 150, character
	who.Character = character
	return character, humanoid
end
local function worn(character)
	local folder = character:FindFirstChild(Config.ContainerName)
	local pieces, welded = 0, true
	for _, piece in folder and folder:GetChildren() or {} do
		pieces += 1
		local weld = piece:FindFirstChild("CosmeticWeld")
		welded = welded and weld ~= nil and weld.Part1 == piece and not piece.Anchored
	end
	return pieces, welded, folder
end
local character, humanoid = rig(wearer)
check(not Cosmetics.Equip(wearer, 2) and next(Cosmetics.Equipped(wearer)) == nil, "Server refuses to equip a cosmetic the player does not own")
Storage.Award(wearer, Catalog.Items[2]); Storage.Award(wearer, Catalog.Items[2]); Storage.Award(wearer, Catalog.Items[13])
Storage.Award(wearer, Catalog.Items[11]); Storage.Award(wearer, Catalog.Items[44]); Storage.Award(wearer, Catalog.Coin)
for _, bad in { 0, 201, 1.5, 0 / 0, "2", false } do
	check(not Cosmetics.Equip(wearer, bad), "Server rejects malformed cosmetic request " .. tostring(bad))
end
check(Cosmetics.Equip(wearer, 2) and Progression.State(wearer).Cosmetics.Head == 2, "An owned cosmetic equips into its own slot")
local pieces, welded, folder = worn(character)
local head = character:FindFirstChild("Head")
local anchored = true
for _, piece in folder:GetChildren() do anchored = anchored and piece:FindFirstChild("CosmeticWeld").Part0 == head end
check(pieces >= 4 and welded and anchored, "Equipped headwear is welded to the character's head")
local firstPiece = folder:GetChildren()[1]
check((firstPiece.Position - head.Position).Magnitude < 3, "Worn pieces sit on the body part instead of at the world origin")
Cosmetics.Refresh(wearer)
check(character:FindFirstChild(Config.ContainerName) == folder, "Refreshing an unchanged look does not rebuild it")
check(Cosmetics.Equip(wearer, 44) and Progression.State(wearer).Cosmetics.Head == 44 and folder.Destroyed,
	"Equipping another item in the same slot replaces the previous one")
check(Cosmetics.Equip(wearer, 13) and Cosmetics.Equip(wearer, 11), "Back and face cosmetics equip alongside headwear")
local state = Progression.State(wearer).Cosmetics
check(state.Head == 44 and state.Back == 13 and state.Face == 11, "Three slots can be worn together")
local torso, backOnTorso, faceOnHead = character:FindFirstChild("UpperTorso"), false, false
for _, piece in character:FindFirstChild(Config.ContainerName):GetChildren() do
	if piece.Name:find("^Back_") and piece:FindFirstChild("CosmeticWeld").Part0 == torso then backOnTorso = true end
	if piece.Name:find("^Face_") and piece:FindFirstChild("CosmeticWeld").Part0 == head then faceOnHead = true end
end
check(backOnTorso and faceOnHead, "Back items attach to the torso and face items to the head")

-- The blocky rig replaces body parts after spawn; cosmetics must follow the new head.
head:Destroy()
local newHead = object("Part")
newHead.Name, newHead.Size, newHead.CFrame, newHead.Parent = "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(10, 4.5, -4), character
Cosmetics.Refresh(wearer)
local moved = true
for _, piece in character:FindFirstChild(Config.ContainerName):GetChildren() do
	if piece.Name:find("^Head_") or piece.Name:find("^Face_") then moved = moved and piece:FindFirstChild("CosmeticWeld").Part0 == newHead end
end
check(moved, "Cosmetics re-attach when the avatar's head is replaced")

check(not Cosmetics.Unequip(wearer, "Feet") and not Cosmetics.Unequip(wearer, 3) and Cosmetics.Unequip(wearer, "Face")
	and Progression.State(wearer).Cosmetics.Face == nil and Progression.State(wearer).Cosmetics.Head == 44,
	"Unequip clears one valid slot and rejects unknown slots")

-- Selling the only copy takes it off; selling a duplicate does not.
local backItem
for _, item in Storage.GetItems(wearer) do if item.ItemIndex == 13 then backItem = item end end
check(Market.Create(wearer, backItem.Uid, 5), "A worn cosmetic can still be listed on the Market")
Cosmetics.Refresh(wearer)
local stillBack = false
for _, piece in character:FindFirstChild(Config.ContainerName):GetChildren() do stillBack = stillBack or piece.Name:find("^Back_") ~= nil end
check(Progression.State(wearer).Cosmetics.Back == nil and not stillBack, "Listing the only copy of a worn cosmetic takes it off")
local listing = Market.Browse(wearer, 1).Listings[1]
Market.Cancel(wearer, listing.Id)
Cosmetics.Refresh(wearer)
check(Progression.State(wearer).Cosmetics.Back == 13, "Getting the item back restores the saved look without another request")
Cosmetics.Equip(wearer, 2)
local duplicate
for _, item in Storage.GetItems(wearer) do if item.ItemIndex == 2 then duplicate = item end end
Market.Create(wearer, duplicate.Uid, 5)
check(Progression.State(wearer).Cosmetics.Head == 2, "Selling one duplicate keeps the remaining copy equipped")
check(not Cosmetics.Equip(buyer, 2), "Another player cannot equip an item that is only listed for sale")

-- Death removes the pieces; a new character gets them back.
humanoid.Health = 0
Cosmetics.Refresh(wearer)
check(worn(character) == 0, "A dead character sheds its cosmetics instead of dropping loose parts")
local respawned = rig(wearer)
Cosmetics.Refresh(wearer)
check(worn(respawned) >= 4, "The saved look is applied again on the next character")
wearer.Character, buyer.Character = nil, nil
services.RunService.IsStudio = savedStudio

-- Durable data: old profiles gain an empty selection, and the selection persists.
local Rules = modules.ProgressionRules
local legacy = Rules.New(); legacy.Cosmetics = nil
check(type(Rules.Decode(legacy).Cosmetics) == "table" and next(Rules.Decode(legacy).Cosmetics) == nil,
	"Profiles saved before cosmetics load with nothing equipped")
local savedDefer = task.defer; task.defer = function() end
local permanent = player(7301)
Storage.SetupPlayer(permanent); Storage.Save(permanent)
Storage.Award(permanent, Catalog.Items[17]); Storage.Save(permanent)
check(Cosmetics.Equip(permanent, 17) and database.Player_7301.Progression.Cosmetics.Head == 17,
	"The equipped selection is written to the player's saved profile")
services.Players.PlayerRemoving:Fire(permanent); permanent.Parent = nil
local returning = player(7301); Storage.SetupPlayer(returning); Storage.Save(returning)
check(Progression.State(returning).Cosmetics.Head == 17, "The equipped look persists across sessions")
task.defer = savedDefer

-- Presentation helpers.
local neon = object("Part")
neon.Material, neon.Reflectance = Enum.Material.Neon, 0.4
neon:SetAttribute(Config.PartAttribute, true)
modules.CharacterAppearance.Apply(neon)
check(neon.Material == Enum.Material.Neon and neon.Reflectance == 0.4, "Avatar appearance cleanup leaves worn cosmetics glowing")
local rarest = modules.PlayerListStats.Rarest({ { RarityOdds = 100, Kind = "RebirthCoin" }, { RarityOdds = 6, Kind = "Item" },
	{ RarityOdds = 650, Kind = "Item" }, { RarityOdds = 0, Kind = "Void" }, { RarityOdds = 43 } })
check(rarest.RarityOdds == 650 and modules.PlayerListStats.Rarest({ { RarityOdds = 100, Kind = "RebirthCoin" } }) == nil,
	"The player list shows the rarest collectible and ignores Rebirth Coins and Void")

-- Customize menu: real builder, real button callbacks.
local sent = {}
local wardrobe = setmetatable({ Rows = {}, Scroll = object("ScrollingFrame"),
	Stats = { Cosmetics = { Head = 2 } },
	Items = { { Uid = "a", ItemIndex = 2, RarityOdds = 6 }, { Uid = "b", ItemIndex = 2, RarityOdds = 6 },
		{ Uid = "c", ItemIndex = 13, RarityOdds = 182 }, { Uid = "d", Kind = "RebirthCoin", ItemIndex = 0, RarityOdds = 100 } },
	Request = function(_, action, value) table.insert(sent, { action, value }) end }, { __index = modules.LobbyController })
wardrobe:RenderCustomize()
local previews, buttons, text = 0, {}, {}
for _, child in wardrobe.Scroll:GetDescendants() do
	if child:IsA("ViewportFrame") then previews += 1 end
	if child:IsA("TextButton") then buttons[child.Text] = child end
	if child:IsA("TextLabel") then text[child.Text] = true end
end
check(previews == 3 and text["Scrap Helm"] and text["Canvas Cape"] and text["Owned x2"] and not text["Rebirth Coin"],
	"Customize previews the worn item and one stacked card per owned cosmetic, without non-wearables")
check(buttons["Take off"] and buttons["Wearing"] and buttons["Wear"], "Customize offers wear and take-off actions that match the current look")
buttons["Wear"].Activated:Fire(); buttons["Take off"].Activated:Fire()
check(#sent == 2 and sent[1][1] == "EquipCosmetic" and sent[1][2] == 13 and sent[2][1] == "UnequipCosmetic" and sent[2][2] == "Head",
	"Customize buttons send equip and unequip requests for the server to decide")
wardrobe.Items, wardrobe.Stats = {}, { Cosmetics = {} }
for _, row in wardrobe.Rows do row:Destroy() end
table.clear(wardrobe.Rows)
wardrobe.TravelTo = function() end
wardrobe:RenderCustomize()
local emptyNote = false
for _, child in wardrobe.Scroll:GetDescendants() do emptyNote = emptyNote or (child:IsA("TextLabel") and child.Text == "No cosmetics yet") end
check(emptyNote, "Customize explains how to earn cosmetics when the player owns none")

-- Result screen names the extracted cosmetic.
local toast = { Outcome = object("TextLabel"), Title = object("TextLabel"), Detail = object("TextLabel"), Badge = object("Frame"), Summary = object("TextLabel"), Overlay = object("Frame") }
modules.ResultToast.Show(toast, { Won = true, UnlockedOdds = 650, Reward = { DisplayName = "Timber Mask", RarityOdds = 650, Wearable = true } })
check(toast.Summary.Text:find("You extracted Timber Mask %(1 in 650%)") and toast.Summary.Text:find("New discovery!") and toast.Summary.Text:find("Customize"),
	"The win screen names the extracted cosmetic and points to Customize")
modules.ResultToast.Show(toast, { Won = false, Reason = "Eliminated", Reward = { DisplayName = "Timber Mask", RarityOdds = 650 } })
check(not toast.Summary.Text:find("Timber Mask"), "A losing player's result never claims a reward")
modules.MenuState.Set("Results", false)
