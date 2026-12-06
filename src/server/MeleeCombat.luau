-- Works out what a melee swing hits. The server does this from its own idea of where the
-- attacker is, so a player's device cannot claim a hit through a wall.
local Workspace = game:GetService("Workspace")
local MeleeCombat = {}

-- Finds the character a part belongs to, if any.
local function humanoidFromPart(part)
	local current = part
	while current and current ~= Workspace do
		if current:IsA("Model") then
			local humanoid = current:FindFirstChildOfClass("Humanoid")
			if humanoid then return humanoid end
		end
		current = current.Parent
	end
	return nil
end

-- Swings once: checks a fan of lines in front of the attacker and damages the first enemy found.
function MeleeCombat.Strike(character, direction, config, canDamage, applyDamage)
	local head = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
	if not head then return false end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local groundItems = Workspace:FindFirstChild("GroundItems")
	params.FilterDescendantsInstances = groundItems and { character, groundItems } or { character }
	local right = direction:Cross(Vector3.yAxis)
	if right.Magnitude < 0.01 then right = Vector3.xAxis else right = right.Unit end
	local up = right:Cross(direction).Unit
	local spread = math.tan(math.rad(config.ArcDegrees))
	local closest, distance = nil, math.huge
	for _, offset in { Vector2.new(0, 0), Vector2.new(-spread, 0), Vector2.new(spread, 0),
		Vector2.new(0, -spread), Vector2.new(0, spread) } do
		local ray = (direction + right * offset.X + up * offset.Y).Unit
		-- Every line starts at the head position the server knows and stops at the first thing in
		-- the way. A player's device cannot move the start point to reach around a wall.
		local hit = Workspace:Raycast(head.Position, ray * config.Range, params)
		if hit then
			local humanoid = humanoidFromPart(hit.Instance)
			if humanoid and humanoid.Parent ~= character and canDamage(humanoid) and hit.Distance < distance then
				closest, distance = humanoid, hit.Distance
			end
		end
	end
	if not closest then return false end
	if applyDamage then applyDamage(closest, config.Damage) else closest:TakeDamage(config.Damage) end
	return true
end

return MeleeCombat
