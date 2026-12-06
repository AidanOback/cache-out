-- Special moves that come with certain melee items.
-- Cooldown is how many seconds a player must wait before using the move again.
return {
	-- Bare fists: press jump again in the air for a second jump.
	Fist = { Action = "DoubleJump", Cooldown = 2.5, JumpSpeed = 48 },
	-- Scythe: a short, fast dash.
	Scythe = { Action = "Dash", Cooldown = 4, Duration = 0.24, Speed = 120 },
}
