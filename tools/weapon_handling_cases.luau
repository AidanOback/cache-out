local profile, config = modules.RecoilProfile, modules.WeaponConfig
local paths = {}
for id, weapon in config.Weapons do
    local pattern = profile.Pattern(weapon)
    local signature = {}
    for _, step in pattern do table.insert(signature, tostring(step[1]) .. ":" .. tostring(step[2])) end
    local key = table.concat(signature, ",")
    check(not paths[key], id .. " has its own authored spray pattern")
    paths[key] = true
    check(profile.NextIndex(4, 10, 11, weapon) == 1, id .. " starts its pattern again after releasing fire")
end
local offset = Vector2.new(0.2, 0.4)
check(profile.Recover(offset, 0.1, 1/60).Magnitude == offset.Magnitude, "Recovery does not fight an uninterrupted automatic burst")
for frame = 1, 180 do offset = profile.Recover(offset, frame / 60, 1/60) end
check(offset.Magnitude == 0, "Released recoil returns exactly to the original aim offset")
local camera = setmetatable({_yaw = 0.8, _pitch = 0.2}, modules.CameraController)
camera:ApplyRecoil(2, 3)
check(camera._yaw == 0.8 and camera._pitch == 0.2 and camera._recoilOffset.Magnitude > 0,
    "Recoil is separate from player aim, so recovery cannot erase mouse adjustments")

local item, requests = {Id = "Pistol", LoadedAmmo = 0}, {}
local controller = setmetatable({_inventoryController = {IsOpen = function() return false end,
    GetEquippedItem = function() return item end}, _weaponRequest = {FireServer = function(_, action) table.insert(requests, action) end},
    _reloadEndsAt = 0, _medkitEndsAt = 0, _challengeUntil = 0, _nextShotAt = 0}, modules.WeaponController)
controller:_tryFire(); controller:_tryFire()
check(#requests == 1 and requests[1] == "Reload", "Empty left click requests reload once without firing or flooding the server")
controller._reloadEndsAt = 10; controller._nextReloadRequest = 0; controller:_tryFire()
check(#requests == 1, "Clicking during reload does not restart it")
local inspect = modules.ItemInspect
for _, fist in {false, true} do
    local right, left = inspect.Pose(1, false, fist), inspect.Pose(1, true, fist)
    check(right.Position.X < 0 and left.Position.X == -right.Position.X and left.Position.Y == right.Position.Y,
        (fist and "Fist" or "Held item") .. " inspection mirrors the handedness setting")
    check(inspect.Pose(inspect.Duration, false, fist).Position.Magnitude == 0, "Inspection finishes at the normal held position")
end
do
    local chests, rules = modules.ChestService, modules.RaidRules
    local tuning, weapons = modules.ChestConfig, modules.WeaponConfig.Weapons
    local wasAllowed = rules.SnipersAllowed()
    for _, allowed in {true, false} do
        rules.SetSnipersAllowed(allowed)
        for _, gold in {false, true} do
            local rolls, gunCounts, utilities = 4000, {}, 0
            for _ = 1, rolls do
                local contents = chests.RollContents(gold)
                assert(#contents == 1, "A random chest roll should contain one item")
                local id = contents[1]
                if weapons[id] then
                    gunCounts[id] = (gunCounts[id] or 0) + 1
                else
                    assert(table.find(gold and tuning.GoldUtilities or tuning.NormalUtilities, id))
                    utilities += 1
                end
            end
            local chance = gold and tuning.GoldUtilityChance or tuning.NormalUtilityChance
            check(math.abs(utilities / rolls - chance) < 0.035, "Utility follows the configured chance for its chest tier")
            local expectedPerGun = (rolls - utilities) / (allowed and 9 or 8)
            for id in weapons do
                local hits = gunCounts[id] or 0
                check(rules.Banned(id) and hits == 0
                    or not rules.Banned(id) and math.abs(hits - expectedPerGun) < expectedPerGun * 0.24,
                    id .. " follows the same chest odds as every other eligible gun")
            end
        end
    end
    rules.SetSnipersAllowed(wasAllowed)
end
