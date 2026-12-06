-- Lines a gun's sights up with the middle of the screen when the player aims.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.WeaponSightConfig)
local VisualConfig = require(Shared.WeaponVisualConfig)
local IronSightController = {}

-- How far to move the gun so its sights sit on the centre of the screen. The rear sight and
-- the front sight are at the same height along the gun, and that line is moved onto the camera's.
function IronSightController.AimOffset(model, weaponId)
	local sight = Config[weaponId]
	local height, rearZ = model:GetAttribute("SightHeight"), model:GetAttribute("SightRearZ")
	if not sight or not height or not rearZ then return nil end
	return CFrame.new(0, -height * VisualConfig.ViewScale, -rearZ * VisualConfig.ViewScale - sight.EyeRelief)
end

-- The gun's position on screen part-way between held at the hip and fully aimed.
function IronSightController.Pose(hip, aim, blend, sniper, side, kick)
	if not aim then return hip end
	local eased = blend * blend * (3 - 2 * blend)
	local shoulder = math.sin(blend * math.pi)
	-- Stops exactly on the aiming line. Smoothing it a second time would make aiming feel late.
	return hip:Lerp(aim, eased)
		* CFrame.new(side * shoulder * (sniper and 0.08 or 0.025), -shoulder * 0.045, (kick or 0) * eased)
		* CFrame.Angles(math.rad(sniper and -7 or -2) * shoulder, 0, math.rad(sniper and 11 or 4) * side * shoulder)
end

-- How see-through the gun is. The sniper fades out as its scope view takes over.
function IronSightController.Transparency(visible, sniper, blend)
	if not visible then return 1 end
	-- The sniper is brought up to the shoulder first, then fades into the scope view.
	return sniper and math.clamp((blend - 0.62) / 0.38, 0, 1) or 0
end

return IronSightController
