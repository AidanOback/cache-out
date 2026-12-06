-- Creator Store clips and the mix for first-person sounds and sounds out in the world.
local function clip(id, volume, endTime, startTime)
	return { SoundId = "rbxassetid://" .. id, Volume = volume, EndTime = endTime, StartTime = startTime }
end

-- The recordings are from ProSoundEffects, with the shotgun from CarlAdventures.
local pistol = clip(9117402631, 0.42, 0.52)
local smg = clip(9117399569, 0.45, 0.46)
local rifle = clip(9113198012, 0.49, 0.62)
local shotgun = clip(121022761205538, 0.48, 0.9, 0.13)
local sniper = clip(9118173739, 0.56, 0.85)

return {
	Gunshots = {
		Pistol = { Clip = pistol, Pitch = 1, Distance = 145 },
		ReliableSMG = { Clip = smg, Pitch = 1.1, Distance = 155 },
		CloseSMG = { Clip = smg, Pitch = 1.22, Distance = 135 },
		BalancedAR = { Clip = rifle, Pitch = 1.06, Distance = 220 },
		FastAR = { Clip = rifle, Pitch = 1.17, Distance = 205 },
		HeavyAR = { Clip = rifle, Pitch = 0.92, Distance = 245 },
		Shotgun = { Clip = shotgun, Pitch = 1, Distance = 195 },
		Deagle = { Clip = pistol, Pitch = 0.83, Distance = 185 },
		Sniper = { Clip = sniper, Pitch = 0.93, Distance = 315 },
	},
	Cues = {
		Reload = clip(9117396156, 0.24),
		Hit = clip(15675032796, 0.25),
		Elimination = clip(15675059323, 0.30),
		Deploy = clip(9114285303, 0.23, 0.85),
		Cache = clip(9125530803, 0.28, 0.85),
		Extracted = clip(9125531911, 0.32, 0.95),
		Lost = clip(9125540237, 0.25),
	},
}
