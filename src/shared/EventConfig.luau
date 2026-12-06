-- Weekly events. One event runs each week, starting on StartWeekday at StartHourUTC and
-- lasting DurationDays. The events in Rotation take turns, one per week.
-- Set Enabled = false to turn events off completely.
return {
	Enabled = true,
	StartWeekday = 5, -- 0 = Sunday ... 5 = Friday, in UTC
	StartHourUTC = 0,
	DurationDays = 3,
	-- BonusRebirths: the Golden Cache gives better odds, as if the best player in the raid owned
	-- this many more Rebirth Coins.
	-- CoinMultiplier and XPMultiplier: raid rewards are multiplied by this whole number.
	Rotation = {
		{ Id = "LuckyCache", Name = "Lucky Cache Weekend", BonusRebirths = 25 },
		{ Id = "Payday", Name = "Payday Weekend", BonusRebirths = 10, CoinMultiplier = 2 },
		{ Id = "FastTrack", Name = "Fast Track Weekend", BonusRebirths = 10, XPMultiplier = 2 },
	},
}
