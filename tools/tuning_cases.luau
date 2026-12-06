local shooter, shooterRoot, shooterBody = raidPlayer(920)
local opponent, opponentRoot, opponentBody = raidPlayer(921)
shooter:SetAttribute("InRound", true); opponent:SetAttribute("InRound", true)
shooterRoot.Position, opponentRoot.Position = Vector3.zero, Vector3.new(0, 0, -80)
opponentBody.TakeDamage = function(self, damage) self.Health -= damage end
local targetModel = opponent.Character
targetModel.FindFirstAncestorOfClass = function() return nil end
local targetHead = {Name = "Head", GetAttribute = function() end, FindFirstAncestorOfClass = function() return targetModel end}
inventory.AddPickup(shooter, "Sniper"); inventory.Equip(shooter, 2)
inventory.Equip(opponent, 1)
now += 10
local function headRay(_, origin, direction)
    return {Instance = targetHead, Position = origin + direction.Unit * 80, Distance = 80}
end
services.Workspace.Raycast = headRay
weaponRemote.OnServerEvent:Fire(shooter, "Aim", true)
weaponRemote.OnServerEvent:Fire(shooter, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
local circle
for _, value in objects do if value.Name == "SniperFollowUp" and value.Parent and value:GetAttribute("ChallengeOwner") == shooter.UserId then circle = value end end
check(circle and (circle.Position - shooterRoot.Position).Magnitude < 8 and circle.Size.X == 2 and opponentBody.Health == 100,
    "Quickscope creates a forgiving two-stud follow-up target in the shooter's close perimeter")
services.Workspace.Raycast = function() return {Instance = circle, Position = circle.Position, Distance = 80} end
weaponRemote.OnServerEvent:Fire(opponent, "Fire", opponentRoot.Position, Vector3.new(0, 0, 1))
check(circle.Destroyed and opponentBody.Health == 100, "An enemy shot removes the sniper's circle without awarding its bonus damage")
weaponRemote.OnServerEvent:Fire(shooter, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check(opponentBody.Health == 100, "The owner cannot redeem a circle after an enemy destroys it")

-- Shotgun ADS keeps a pellet cone and extends both falloff and terminal range.
inventory.ResetForRound(shooter); inventory.AddPickup(shooter, "Shotgun"); inventory.Equip(shooter, 2)
targetHead.Name = "UpperTorso"
local shotDistance, maxAngle = 14, 0
services.Workspace.Raycast = function(_, origin, direction)
    maxAngle = math.max(maxAngle, math.deg(math.acos(math.clamp(direction.Unit:Dot(Vector3.new(0, 0, -1)), -1, 1))))
    return {Instance = targetHead, Position = origin + direction.Unit * shotDistance, Distance = shotDistance}
end
now += 10; opponentBody.Health = 150
weaponRemote.OnServerEvent:Fire(shooter, "Aim", false)
weaponRemote.OnServerEvent:Fire(shooter, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
local hipDamage = 150 - opponentBody.Health
now += 2; opponentBody.Health = 150; maxAngle = 0
weaponRemote.OnServerEvent:Fire(shooter, "Aim", true); now += 0.2
weaponRemote.OnServerEvent:Fire(shooter, "Fire", Vector3.zero, Vector3.new(0, 0, -1))
check(maxAngle > 0 and maxAngle <= 2.25 and 150 - opponentBody.Health > hipDamage,
    "Shotgun ADS narrows its cone to 2.25 degrees and retains more damage at extended distances")

inventory.ResetForRound(shooter); inventory.AddPickup(shooter, "Scythe"); inventory.Equip(shooter, 2)
shooterRoot.AssemblyLinearVelocity = Vector3.zero
services.Workspace.Blockcast = function() return {Distance = 6.35} end
now += 10
local dash = modules.AbilityService.TryUse(shooter, "Dash", Vector3.new(1, 0, 0), now)
check(dash and dash.Velocity.X == 120 and math.abs(dash.Duration - 0.05) < 0.001 and dash.ExitVelocity.Magnitude == 0,
    "Blocked scythe dash retains full speed but shortens duration and stops at cover")
services.Workspace.Blockcast = function() end
shooterBody.Health = 100; modules.HealthService.Previous[shooter] = nil
shooter:SetAttribute("LastCombatAt", now)
modules.HealthService.Tick(shooter, 0.1, now + 7.5)
check(shooterBody.Health == 100, "Regeneration grants no early health at the exact 7.5-second boundary")
modules.HealthService.Tick(shooter, 0.1, now + 7.55)
check(math.abs(shooterBody.Health - 100.25) < 0.001, "A frame crossing the regen boundary heals only for its eligible time")

local source = object("Part")
source.Name, source.Size = "ExtractionFloor", Vector3.new(20, 1, 14)
source.CFrame = CFrame.new(40, 10, -80) * CFrame.Angles(0, 0.7, 0)
services.Workspace.Raycast = function(_, origin, _, params)
    local floor = params.FilterDescendantsInstances[1]
    local localPoint = floor.CFrame:PointToObjectSpace(origin)
    if math.abs(localPoint.X) > floor.Size.X / 2 or math.abs(localPoint.Z) > floor.Size.Z / 2 then return nil end
    return {Instance = floor, Normal = Vector3.yAxis, Position = Vector3.new(origin.X, floor.Position.Y + floor.Size.Y / 2, origin.Z)}
end
local parent = object("Folder")
local border = modules.ExtractionBorder.Build(source, parent)
check(#border:GetChildren() == 96, "Extraction border traces the actual rotated floor perimeter")
local safe = true
for _, edge in border:GetChildren() do
    local localPoint = source.CFrame:PointToObjectSpace(edge.Position)
    safe = safe and not edge.CanCollide and not edge.CanQuery and not edge.CanTouch
        and math.abs(localPoint.X) <= 10.01 and math.abs(localPoint.Z) <= 7.01 and edge.Size.Y == 0.14
end
check(safe, "The border stays inside the floor edge and introduces no filled surface or collision")

local greybox = object("Folder")
source.Parent = greybox
source.Name = "UpperFloor"
local duplicate = source:Clone(); duplicate.Parent = greybox
modules.ArenaAppearance.CheckerTexture = "rbxassetid://test-checker"
modules.ArenaAppearance.Apply(greybox, "Castle")
check(duplicate:GetAttribute("GreyboxDuplicateHidden") == true and duplicate.Transparency == 1 and source.Transparency == 0,
    "Exact duplicate map render surfaces are suppressed without deleting the original")
check(source.Material == Enum.Material.Concrete and source.Reflectance == 0 and #source:GetChildren() == 6,
    "Greybox checkers replace old finishes on every box face")

local sight = modules.WeaponSightConfig
check(sight.Pistol.Style == "Pistol" and sight.Deagle.Style == "HeavyPistol" and sight.BalancedAR.Style == "OpenIron"
    and sight.FastAR.Style == "OpenIron" and sight.ReliableSMG.Style == "OpenIron" and sight.Shotgun.Style == "Bead"
    and sight.Sniper.Style == "Sniper", "Every weapon family selects its own ADS sight design")
