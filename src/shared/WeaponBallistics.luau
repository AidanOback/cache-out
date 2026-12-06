-- Damage and accuracy rules used by both player guns and bot guns.
local Ballistics = {}

-- Full damage up close. Past the falloff distance it drops steadily to the gun's minimum at full range.
function Ballistics.DamageAtDistance(weapon, distance, rangeMultiplier)
	local start = weapon.FalloffStart * (rangeMultiplier or 1)
	local range = weapon.Range * (rangeMultiplier or 1)
	if distance <= start then return weapon.Damage end
	local alpha = math.clamp((distance - start) / (range - start), 0, 1)
	return weapon.Damage * (1 + (weapon.MinimumDamageScale - 1) * alpha)
end

-- Nudges a shot off its line by a random amount, up to `degrees`. Used for hip fire and bot aim.
function Ballistics.Spread(direction, degrees, random)
	if degrees <= 0 then return direction end
	local right = direction:Cross(Vector3.yAxis)
	if right.Magnitude < 0.01 then right = Vector3.xAxis else right = right.Unit end
	local up = right:Cross(direction).Unit
	local radius = math.sqrt(random:NextNumber(0, 1)) * math.tan(math.rad(degrees))
	local angle = random:NextNumber(0, math.pi * 2)
	return (direction + right * math.cos(angle) * radius + up * math.sin(angle) * radius).Unit
end

return Ballistics
