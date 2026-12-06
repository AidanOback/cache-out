-- Keeps a player moving at a chosen speed while sliding or in the air.
local Workspace = game:GetService("Workspace")
local MomentumMotor = {}
MomentumMotor.__index = MomentumMotor

-- Creates a motor.
function MomentumMotor.new() return setmetatable({}, MomentumMotor) end

-- Stops pushing and tidies up.
function MomentumMotor:Clear()
	if self.Force then self.Force:Destroy(); self.Force = nil end
	if self.Attachment then self.Attachment:Destroy(); self.Attachment = nil end
	self.Root = nil
end

-- Pushes the character toward the given velocity this frame.
function MomentumMotor:Set(root, velocity, deltaTime)
	if self.Root ~= root then
		self:Clear()
		self.Root = root
		local attachment = Instance.new("Attachment")
		attachment.Name, attachment.Parent = "CacheOutMomentumAttachment", root
		local force = Instance.new("LinearVelocity")
		force.Name = "CacheOutAirMomentum"
		force.Attachment0 = attachment
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		force.PrimaryTangentAxis, force.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
		force.ForceLimitsEnabled = false
		force.Parent = root
		self.Force, self.Attachment = force, attachment
	end
	local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
	if horizontal.Magnitude > 0.01 then
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { root.Parent }
		params.RespectCanCollide = true
		local hit = Workspace:Blockcast(root.CFrame, Vector3.new(1.8, 2, 1.8),
			horizontal * math.clamp(deltaTime, 1 / 240, 0.1) + horizontal.Unit * 0.15, params)
		if hit then
			-- Only the part of the movement going into a wall is removed. Movement along the wall and falling are kept.
			local normal = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
			if normal.Magnitude > 0.5 then
				normal = normal.Unit
				horizontal -= normal * math.min(0, horizontal:Dot(normal))
			end
		end
	end
	self.Force.PlaneVelocity = Vector2.new(horizontal.X, horizontal.Z)
	return Vector3.new(horizontal.X, velocity.Y, horizontal.Z)
end

return MomentumMotor
