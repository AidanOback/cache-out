-- The "inspect" animation, where the player turns the held item over to look at it.
local Inspect = { Duration = 2.8 }

-- The item's extra tilt and position `elapsed` seconds into the animation.
function Inspect.Pose(elapsed, leftHanded, fist)
	if elapsed < 0 or elapsed >= Inspect.Duration then return CFrame.new() end
	local side = leftHanded and -1 or 1
	local enter = math.clamp(elapsed / 0.45, 0, 1)
	local leave = math.clamp((Inspect.Duration - elapsed) / 0.5, 0, 1)
	local weight = math.min(enter, leave)
	weight = weight * weight * (3 - 2 * weight)
	local turn = math.sin(math.clamp((elapsed - 0.5) / 1.6, 0, 1) * math.pi * 2) * 0.28
	return CFrame.new(-side * (fist and 0.22 or 0.35) * weight, 0.25 * weight, 0.18 * weight)
		* CFrame.Angles(math.rad(-12) * weight, side * (math.rad(35) + turn) * weight, side * math.rad(-25) * weight)
end

return Inspect
