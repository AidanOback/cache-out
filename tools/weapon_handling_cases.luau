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
for _, tier in {false, true} do
    local pool = tier and modules.ChestConfig.HighTierGear or modules.ChestConfig.NormalGear
    check(not table.find(pool, "Pistol"), "Chest loot excludes the spawn-only pistol")
    for _ = 1, 25 do
        local contents = modules.ChestService.RollContents(tier)
        check(#contents == 1 and contents[1] ~= "Pistol", "Chest rolls contain one nonstarter item")
    end
end
