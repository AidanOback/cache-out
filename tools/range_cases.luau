local range, display, inventory = modules.ShootingRangeService, modules.ShootingRangeDisplay, modules.InventoryStore
local lobby = object("Folder")
local transform = CFrame.new(230, 50, -120) * CFrame.Angles(0, 0.8, 0)
local line = object("Part")
line.Name, line.Size, line.CFrame, line.Parent = "Foundation_0_0", Vector3.new(240, 4, 280), transform * CFrame.new(600, -2, 840), lobby
local wall = object("Part")
wall.Name, wall.Size, wall.CFrame, wall.Parent = "Foundation_5_6", Vector3.new(240, 4, 280), transform * CFrame.new(-600, -2, -840), lobby
local forward = object("Part")
forward.Name, forward.Size, forward.CFrame, forward.Parent = "Foundation_0_6", Vector3.new(240, 4, 280), transform * CFrame.new(600, -2, -840), lobby
local layout = display.Layout(lobby)
check(layout and math.abs(layout.Width - 2) < 0.0001 and math.abs(layout.Depth - 2) < 0.0001,
	"Range placement derives width, depth and facing from resized, rotated CacheOut_ShootingRange foundation markers")
range.Layout = layout
check(range.Contains(layout.Frame:PointToWorldSpace(Vector3.new(0, 4, 8)))
	and not range.Contains(layout.Frame:PointToWorldSpace(Vector3.new(726, 4, 0))), "Practice bounds follow the physical range without covering the lobby")
local ids, seen = display.WeaponIds(), {}
for _, id in ids do seen[id] = (seen[id] or 0) + 1 end
local complete = true
for _, group in { modules.WeaponConfig.Weapons, modules.WeaponConfig.Melee } do
	for id in group do if id ~= "Fist" then complete = complete and seen[id] == 1 end end
end
check(complete and #ids == 11 and not seen.Fist, "Display catalog includes every gun and melee weapon exactly once")

local visitor, other = player(940), player(941)
local function rig(who)
	local character = object("Model"); character.Player = who; who.Character = character
	local root = object("Part"); root.Name, root.CFrame, root.Parent = "HumanoidRootPart", layout.Frame * CFrame.new(0, 4, 8), character
	local head = object("Part"); head.Name, head.CFrame, head.Parent = "Head", root.CFrame, character
	local body = object("Humanoid"); body.Health, body.MaxHealth, body.Parent = 150, 150, character
	return character, root, body
end
local character, root, body = rig(visitor)
local _, otherRoot = rig(other)
inventory.SetupPlayer(visitor); inventory.SetupPlayer(other)
local savedCount = #modules.StorageService.GetItems(visitor)
range.Arrival = layout.Frame * CFrame.new(8, 4, 11)
range.Arena = { GetLobbyCFrame = function() return CFrame.new(0, 4, 0) end }
local moves, pushes, queueLeaves = 0, 0, 0
range.Move = function(who, cf) who.Character:FindFirstChild("HumanoidRootPart").CFrame = cf; moves += 1 end
range.Push = function() pushes += 1 end
range.LeaveQueue = function(who) who:SetAttribute("Queued", false); queueLeaves += 1 end
visitor:SetAttribute("Queued", true)
now += 10
check(range.Teleport(visitor, true, now) and moves == 1 and pushes == 1 and queueLeaves == 1
	and not visitor:GetAttribute("Queued") and visitor:GetAttribute("InShootingRange") == true
	and visitor:GetAttribute("InRound") == false, "Lobby portal instantly enters practice without joining a raid and removes the queue entry")
check(not range.Teleport(visitor, false, now + 0.1) and moves == 1, "Portal debounce prevents touch-triggered teleport loops")
local state = inventory.GetState(visitor)
check(state.InShootingRange and not state.InRound and state.Items[1].Id == "Pistol" and state.Items[2] == false
	and #state.SecuredCosmetics == 0, "Range exposes a temporary field loadout separately from permanent storage")

local rack = object("Folder")
local weapon = object("Part")
weapon.CFrame, weapon.Parent = root.CFrame * CFrame.new(0, -1, -2), rack
weapon:SetAttribute("ItemId", "Sniper"); weapon:SetAttribute("RangeDisplay", true)
range.Displays = { [weapon] = "Sniper" }
services.Workspace.Raycast = function() return nil end
check(range.Pickup(visitor, weapon) and weapon.Parent == rack, "Taking a practice sniper leaves its display intact")
range.SetMode(other, true); otherRoot.CFrame = root.CFrame
check(range.Pickup(other, weapon) and weapon.Parent == rack and inventory.GetData(other).Inventory[2].Id == "Sniper",
	"Another player can take the same display weapon independently")
inventory.Equip(visitor, 3)
check(range.Pickup(visitor, weapon) and itemCount(inventory.GetData(visitor).Inventory) == 3 and weapon.Parent == rack,
	"A third gun occupies another free slot without consuming the display")
local spoof = object("Part"); spoof:SetAttribute("RangeDisplay", true); spoof:SetAttribute("ItemId", "Sniper")
check(not range.Pickup(visitor, spoof), "Practice pickups require the server's registered display, not just an attribute")
root.CFrame = layout.Frame * CFrame.new(2000, 4, 0)
check(not range.Pickup(visitor, weapon), "Remote practice pickup fails outside the range and beyond interaction distance")
root.CFrame = weapon.CFrame * CFrame.new(0, 1, 2)
local obstruction = object("Part")
services.Workspace.Raycast = function() return {Instance = obstruction} end
check(not range.Pickup(visitor, weapon), "Practice pickups cannot pass through a wall")
services.Workspace.Raycast = function() end

-- Drive the real inventory remote: range drops must discard; raid drops persist.
local ground = object("Folder")
local created = 0
local oldGround = modules.GroundItemService
modules.GroundItemService = { GetFolder = function() return ground end,
	Create = function() created += 1 end }
local oldPlayers = services.Players.GetPlayers
services.Players.GetPlayers = function() return {} end
loadInventoryService()
local remote
for _, obj in objects do if obj.Name == "InventoryRequest" and obj.ClassName == "RemoteFunction" then remote = obj end end
check(remote ~= nil, "Inventory service exposes the existing remote for range interactions")
local sorter = raidPlayer(9301)
sorter:SetAttribute("InRound", true); sorter:SetAttribute("RaidStartLocked", true)
inventory.ResetForRound(sorter)
remote.OnServerInvoke(sorter, "Swap", 1, 4)
check(inventory.GetData(sorter).Inventory[4].Id == "Pistol" and inventory.GetData(sorter).Inventory[1] == nil,
    "Countdown permits server-validated inventory sorting")
remote.OnServerInvoke(sorter, "Drop")
check(inventory.GetData(sorter).Inventory[4].Id == "Pistol" and created == 0,
    "Countdown sorting does not unlock dropping or other equipment actions")
remote.OnServerInvoke(visitor, "Drop")
check(created == 0 and itemCount(inventory.GetData(visitor).Inventory) == 2 and weapon.Parent == rack,
	"Dropping in the range removes the carried item without creating ground loot")
remote.OnServerInvoke(visitor, "Pickup", weapon)
check(itemCount(inventory.GetData(visitor).Inventory) == 3 and weapon.Parent == rack and created == 0,
	"The existing pickup remote routes range displays through reusable server validation")

inventory.Equip(visitor, 2)
inventory.ConsumeRound(visitor)
check(inventory.Reload(visitor, now) and inventory.FinishReload(visitor, now + 1), "Practice weapons use normal one-second reloads outside a raid")
inventory.Equip(visitor, 1)
inventory.GetEquippedWeapon(visitor).LoadedAmmo = 0
now += 2
weaponRemote.OnServerEvent:Fire(visitor, "Fire", root.Position, root.CFrame.LookVector)
check(inventory.GetData(visitor).Reload ~= nil and inventory.GetEquippedWeapon(visitor).LoadedAmmo == 0,
    "Server empty-fire fallback begins a reload without inventing ammunition")
inventory.FinishReload(visitor, now + 1)
inventory.AddPickup(visitor, "Scythe"); inventory.Equip(visitor, 4)
root.AssemblyLinearVelocity = Vector3.zero
services.Workspace.Blockcast = function() end
check(modules.AbilityService.TryUse(visitor, "Dash", Vector3.xAxis, now + 10) ~= nil, "Scythe's dash can be tested in the range")

-- Fire through the real weapon remote, including player/raid isolation.
inventory.Equip(visitor, 3)
local target = object("Model"); target:SetAttribute("RangeTarget", true)
local targetBody = object("Humanoid"); targetBody.Health, targetBody.Parent = 150, target
targetBody.TakeDamage = function(self, amount) self.Health -= amount end
local targetHead = object("Part"); targetHead.Name, targetHead.Parent = "Head", target
function targetHead:FindFirstAncestorOfClass() return target end
function target:FindFirstAncestorOfClass() return nil end
services.Workspace.Raycast = function(_, origin, direction)
	return {Instance = targetHead, Position = origin + direction.Unit * 10, Distance = 10}
end
now += 20
weaponRemote.OnServerEvent:Fire(visitor, "Aim", true)
weaponRemote.OnServerEvent:Fire(visitor, "Fire", root.Position, root.CFrame.LookVector)
check(targetBody.Health == 100, "The range sniper deals its initial 50 headshot damage to a practice target")
inventory.Equip(visitor, 2); now += 20
target.Player = other; other:SetAttribute("InRound", true)
weaponRemote.OnServerEvent:Fire(visitor, "Fire", root.Position, root.CFrame.LookVector)
check(targetBody.Health == 100, "Range weapons cannot damage another player, including a raid participant")
other:SetAttribute("InRound", false); target.Player = nil

now += 10
check(range.Teleport(visitor, false, now) and not inventory.GetState(visitor).InShootingRange
	and #inventory.GetState(visitor).Items == 0 and #modules.StorageService.GetItems(visitor) == savedCount,
	"Returning to the lobby restores notebook/storage without saving practice items")
check(not range.Pickup(visitor, weapon) and not inventory.CanUseEquipment(visitor), "Lobby players cannot acquire or fire practice weapons after returning")
visitor:SetAttribute("InRound", true)
check(not range.Teleport(visitor, true, now + 10), "Raid participants cannot escape through a practice teleporter")
inventory.ResetForRound(visitor); inventory.Equip(visitor, 1)
services.Workspace.Raycast = function() end
remote.OnServerInvoke(visitor, "Drop")
check(created == 1, "Ordinary raid drops still create recoverable ground loot")
visitor:SetAttribute("InRound", false); range.SetMode(visitor, true)
inventory.AddPickup(visitor, "Sniper")
range.LobbyPad = { CFrame = CFrame.new(-1000, 0, 0), Size = Vector3.one }
range.ReturnPad = { CFrame = CFrame.new(-2000, 0, 0), Size = Vector3.one }
services.Players.GetPlayers = function() return {visitor} end
root.CFrame = layout.Frame * CFrame.new(2000, 4, 0)
range.Tick(now + 10)
check(not visitor:GetAttribute("InShootingRange") and #inventory.GetState(visitor).Items == 0,
	"Walking out of the range also discards practice gear without adding a movement barrier")
services.Players.GetPlayers, modules.GroundItemService = oldPlayers, oldGround

local importScene = object("Folder")
lobby.Name, lobby.Parent = "CacheOut_ShootingRange", importScene
local foundations = object("Folder"); foundations.Name, foundations.Parent = "Floors", lobby
line.Parent, wall.Parent, forward.Parent = foundations, foundations, foundations
local targetFolder = object("Folder"); targetFolder.Name, targetFolder.Parent = "Targets", lobby
local authored = object("Part"); authored.Name, authored.Parent = "ShortTarget_0_Body", targetFolder
check(range.FindModel(importScene) == nil,
    "The old facility is no longer selected as the active shooting range")
