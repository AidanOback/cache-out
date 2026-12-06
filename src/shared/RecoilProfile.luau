-- Works out how much each shot kicks the gun, following the pattern set for that gun.
local Weapons = require(script.Parent.WeaponConfig)
local Config = require(script.Parent.WeaponRecoilConfig)
local Profile = {}

-- The kick pattern for a gun. Guns without their own pattern use the pistol's.
function Profile.Pattern(weapon)
	-- A gun with an attachment is a copy of the plain gun, and keeps that gun's pattern.
	local base = weapon.Base or weapon
	for id, candidate in Weapons.Weapons do
		if candidate == base then return Config.Patterns[id] end
	end
	return Config.Patterns.Pistol
end

-- Which step of the pattern the next shot uses. It starts again after a short pause in firing.
function Profile.NextIndex(previous, lastShot, now, weapon)
	return now - lastShot > Config.ResetDelay and 1 or previous % #Profile.Pattern(weapon) + 1
end

-- The kick for one shot: sideways and upward. Aiming down sights can reduce it.
function Profile.Step(weapon, index, aiming)
	local strength = weapon.Recoil * Weapons.GlobalRecoilMultiplier
	if aiming then strength *= weapon.ScopedRecoilMultiplier or 1 end
	local step = Profile.Pattern(weapon)[index]
	return Vector2.new(step[1], step[2]) * strength
end

-- The whole path the gun climbs through if every shot in the pattern is fired. Used to draw the recoil guide.
function Profile.Path(itemId, aiming)
	local weapon = Weapons.Weapons[itemId]
	if not weapon then return {} end
	local points, total, previous = {}, Vector2.zero, 0
	for shot = 1, #Profile.Pattern(weapon) do
		local interval = shot == 1 and 1 or 60 / weapon.Rpm
		if interval > Config.RecoveryDelay then total *= math.exp(-(interval - Config.RecoveryDelay) / Config.RecoveryTime) end
		previous = Profile.NextIndex(previous, 0, interval, weapon)
		total += Profile.Step(weapon, previous, aiming)
		-- Mouse movement and camera turning use opposite signs, which is why one of these is flipped.
		table.insert(points, {Kick = -total, Control = total})
	end
	return points
end

-- Eases the gun back toward where it was aimed once the player stops firing.
function Profile.Recover(offset, idle, dt)
	local elapsed = math.min(dt, math.max(0, idle - Config.RecoveryDelay))
	local value = offset * math.exp(-elapsed / Config.RecoveryTime)
	return value.Magnitude < 0.0001 and Vector2.zero or value
end

return Profile
