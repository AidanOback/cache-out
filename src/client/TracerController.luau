-- Draws the quick streak of light that follows each bullet.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Config = require(game:GetService("ReplicatedStorage").Shared.WeaponVisualConfig)
local MAX_POOL_SIZE = 96
local TracerController = {}
TracerController.__index = TracerController
-- Creates the controller.
function TracerController.new()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	return setmetatable({ Active = {}, Pool = {}, Params = params }, TracerController)
end

-- Makes one reusable tracer part.
local function newTracer()
	local tracer = Instance.new("Part")
	tracer.Name, tracer.Anchored, tracer.CanCollide, tracer.CanTouch, tracer.CanQuery = "BulletTracer", true, false, false, false
	tracer.Material, tracer.Color, tracer.CastShadow = Enum.Material.Neon, Color3.fromRGB(255, 224, 147), false
	tracer.Size = Vector3.one * Config.TracerWidth
	return { Part = tracer }
end

-- Starts a streak from the gun's muzzle to where the shot landed.
function TracerController:Draw(shot, viewModel, aiming, leftHanded)
	local origin, finish = shot.Origin, shot.EndPosition
	local camera = Workspace.CurrentCamera
	if not shot.IsBot and shot.ShooterId == Players.LocalPlayer.UserId and camera then
		local params = self.Params
		params.FilterDescendantsInstances = { camera, Players.LocalPlayer.Character }
		local muzzle = viewModel and viewModel:FindFirstChild("MuzzleBrake")
		local start = not aiming and muzzle and muzzle.Position
			or camera.CFrame:PointToWorldSpace(Vector3.new(leftHanded and -0.22 or 0.22, -0.16, -0.8))
		local blocked = Workspace:Raycast(origin, start - origin, params)
		origin = blocked and blocked.Position or start
		local direction = finish - origin
		if direction.Magnitude < 0.01 then return end
		local obstruction = Workspace:Raycast(origin, direction, params)
		if obstruction then finish = obstruction.Position end
	end
	local distance = (finish - origin).Magnitude
	if distance < 0.01 then return end
	local tracer = table.remove(self.Pool) or newTracer()
	tracer.Origin, tracer.Finish, tracer.Elapsed = origin, finish, 0
	tracer.TailFraction = math.min(0.2, 6 / distance)
	tracer.Duration = math.clamp(distance / Config.TracerSpeed, 0.08, 0.45)
	tracer.Part.Transparency, tracer.Part.Parent = 1, Workspace
	table.insert(self.Active, tracer)
end

-- Runs every frame: moves each streak along and removes it at the end.
function TracerController:Update(dt)
	for index = #self.Active, 1, -1 do
		local shot = self.Active[index]
		shot.Elapsed += dt
		local progress = math.min(1, shot.Elapsed / shot.Duration)
		local head = shot.Origin:Lerp(shot.Finish, progress)
		local tail = shot.Origin:Lerp(shot.Finish, math.max(0, progress - shot.TailFraction))
		local length = (head - tail).Magnitude
		if length > 0.001 then
			shot.Part.Size = Vector3.new(Config.TracerWidth, Config.TracerWidth, length)
			shot.Part.CFrame = CFrame.lookAt((head + tail) / 2, head)
			shot.Part.Transparency = progress * 0.35
		end
		if shot.Elapsed >= shot.Duration + 0.035 then
			self.Active[index] = self.Active[#self.Active]
			self.Active[#self.Active] = nil
			if #self.Pool < MAX_POOL_SIZE then
				shot.Part.Parent = nil
				table.insert(self.Pool, shot)
			else
				shot.Part:Destroy()
			end
		end
	end
end
return TracerController
