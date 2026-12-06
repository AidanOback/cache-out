-- Builds the text that describes an item in the inventory and armory screens.
local WeaponConfig = require(script.Parent.WeaponConfig)
local MovementConfig = require(script.Parent.MovementConfig)
local AbilityConfig = require(script.Parent.AbilityConfig)
local ItemStats = {}

-- The short version: a few icons and numbers. The full text is shown under Details.
function ItemStats.Quick(itemId)
	local weapon = WeaponConfig.Weapons[itemId]
	if weapon then
		return {{"Damage", "Damage", weapon.Pellets and (weapon.Damage .. " x " .. weapon.Pellets) or weapon.Damage},
			{"Speed", "Fire rate", weapon.Rpm .. " RPM"}, {"Ammo", "Magazine", weapon.MagazineSize},
			{"Clock", "Reload", WeaponConfig.ReloadDuration .. "s"}}
	end
	local melee, ability = WeaponConfig.Melee[itemId], AbilityConfig[itemId]
	if melee then
		return {{"Damage", "Damage", melee.Damage}, {"Range", "Reach", melee.Range},
			{"Clock", "Attack", melee.Cooldown .. "s"}, {"Speed", ability and "Ability" or "Move",
				ability and (ability.Action == "Dash" and "Dash" or "Double jump")
					or string.format("+%g%%", ((MovementConfig.EquipmentSpeedMultipliers[itemId] or 1) - 1) * 100)}}
	end
	if itemId == "Medkit" then
		return {{"Health", "Heal", "Full"}, {"Clock", "Use time", require(script.Parent.CombatConfig).MedkitDuration .. "s"},
			{"Check", "Use", "Click"}, {"Gear", "Type", "Medkit"}}
	elseif itemId == "HeartbeatSensor" then
		local sensor = require(script.Parent.SensorConfig)
		return {{"Range", "Range", sensor.Range}, {"Clock", "Pulse", sensor.Interval .. "s"},
			{"Check", "Use", "Hold RMB"}, {"Sky", "Reveal", sensor.RevealDuration .. "s"}}
	end
	return {{"Gear", "Loadout", "5 slots"}, {"Add", "Move", "Drag"}, {"Check", "Equip", "Click"}, {"Collection", "Carry", "Any gear"}}
end

-- The full description of an item, as several lines of text.
function ItemStats.Describe(itemId)
	local weapon = WeaponConfig.Weapons[itemId]
	if weapon then
		local damage = weapon.Pellets and string.format("%d x %d pellets", weapon.Damage, weapon.Pellets) or tostring(weapon.Damage)
		return table.concat({
			"DAMAGE    " .. damage,
			string.format("FIRE RATE    %d RPM / %s", weapon.Rpm, weapon.Automatic and "Auto" or "Semi"),
			string.format("MAGAZINE    %d rounds", weapon.MagazineSize),
			"AMMO    " .. weapon.AmmoType,
			string.format("RANGE    %d studs", weapon.Range),
			string.format("FALLOFF    from %d studs", weapon.FalloffStart),
			string.format("MIN DAMAGE    %g%%", weapon.MinimumDamageScale * 100),
			string.format("RELOAD    %g second", WeaponConfig.ReloadDuration),
			weapon.SniperChallenge and string.format("HEADSHOT    50 + %d circle / %.1fs", WeaponConfig.SniperFollowUpDamage, WeaponConfig.SniperFollowUpWindow)
				or string.format("HEADSHOT    x%g", weapon.HeadshotMultiplier or 1.5),
		}, "\n")
	end
	local melee = WeaponConfig.Melee[itemId]
	if itemId == "HeartbeatSensor" then
		local config = require(script.Parent.SensorConfig)
		return string.format("USE    Hold right click\nPULSE    Restarts on every hold / repeats every %gs\nRANGE    %g studs\nREVEAL    %g seconds\nGreen silhouettes appear only inside the sensor screen.", config.Interval, config.Range, config.RevealDuration)
	end
	if itemId == "Medkit" then return "USE    Left click\nCONSUME TIME    10 seconds\nHEALING    Full health\nInterrupted by damage or switching items" end
	if not melee then return "Carried utility item." end
	local lines = {
		string.format("DAMAGE    %d", melee.Damage),
		string.format("REACH    %g studs", melee.Range),
		string.format("ATTACK INTERVAL    %g seconds", melee.Cooldown),
		string.format("MOVE BONUS    +%g%%", ((MovementConfig.EquipmentSpeedMultipliers[itemId] or 1) - 1) * 100),
	}
	local ability = AbilityConfig[itemId]
	if ability then
		table.insert(lines, "ABILITY    " .. (ability.Action == "Dash" and "Directional dash" or "Double jump"))
		table.insert(lines, ability.Action == "Dash" and string.format("RIGHT CLICK    Instant %g studs/s dash\nDIRECTION    WASD / Jump up / Crouch down / Aim", ability.Speed)
			or string.format("JUMP VELOCITY    %g studs/s", ability.JumpSpeed))
		table.insert(lines, string.format("COOLDOWN    %g seconds", ability.Cooldown))
	end
	return table.concat(lines, "\n")
end

return ItemStats
