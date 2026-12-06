-- Rewards for kills and assists during a raid: a burst of health and a short speed boost.
return {
	-- Set to false to switch kill and assist rewards off.
	Enabled = true,
	-- For the player who lands the final hit. Heal is health given back at once. SpeedMultiplier
	-- makes walking and sprinting faster (1.2 is 20% faster) for this many Seconds.
	Kill = { Label = "Kill rush", Heal = 40, SpeedMultiplier = 1.2, Seconds = 8 },
	-- For anyone else who hurt the same enemy enough shortly before they went down.
	Assist = { Label = "Assist boost", Heal = 20, SpeedMultiplier = 1.1, Seconds = 5 },
	-- How much damage a player must have dealt to the enemy to earn the assist reward.
	AssistDamage = 30,
	-- That damage only counts if the last of it landed within this many seconds of the kill.
	AssistWindow = 12,
	-- The biggest speed boost a player's device will ever apply, whatever it is told.
	MaxSpeedMultiplier = 1.5,
}
