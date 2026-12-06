-- Adds lamps to maps and rooms: ceiling lights indoors and lamp posts outdoors.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.LightingPresets).Practical
local Geometry = require(Shared.MapGeometry)
local Registry = require(script.Parent.MapRegistry)
local Workspace = game:GetService("Workspace")
local Practical = {}

-- Makes one simple part.
local function part(parent, name, size, frame, color, material)
	local object = Instance.new("Part")
	object.Name, object.Size, object.CFrame = name, size, frame
	object.Anchored, object.CanCollide, object.CanTouch, object.CanQuery = true, false, false, false
	object.CastShadow, object.Color, object.Material = false, color, material
	object:SetAttribute("LightingFixture", true)
	object.Parent = parent
	return object
end

-- Makes one lamp: a small casing with a light inside it.
function Practical.Fixture(parent, name, position, color, range, brightness, scale)
	scale = scale or 1
	local housing = part(parent, name, Vector3.new(3, 0.4, 1.8) * scale, CFrame.new(position), Config.Housing, Enum.Material.Metal)
	local lens = part(housing, "Diffuser", Vector3.new(2.7, 0.12, 1.5) * scale,
		housing.CFrame * CFrame.new(0, -0.25 * scale, 0), color, Enum.Material.Neon)
	local light = Instance.new("SurfaceLight")
	light.Name, light.Face, light.Angle = "RoomLight", Enum.NormalId.Bottom, 140
	light.Color, light.Range, light.Brightness = color, math.clamp(range, 12, 60), brightness
	light.Shadows, light.Parent = false, lens
	return housing
end

-- Makes a fresh folder for lamps, replacing any old one.
function Practical.Folder(root, name)
	local old = root:FindFirstChild(name)
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = name, root
	return folder
end

-- Hangs lights under ceilings. The real underside of each ceiling is found by looking up at it,
-- so lights never float beside a room or end up buried in the roof.
function Practical.Ceilings(root, folder, patterns, scale, rangeRoom)
	scale = scale or 1
	local spacing = rangeRoom and Config.RangeSpacing or Config.Spacing
	local placed, centers = 0, {}
	for _, ceiling in root:GetDescendants() do
		if not ceiling:IsA("BasePart") or (ceiling.Transparency >= 1 and not ceiling:GetAttribute("CityCollider"))
			or ceiling:GetAttribute("LightingFixture") then continue end
		local name, matches = Registry.Name(ceiling.Name), false
		for _, pattern in patterns do if name:match(pattern) then matches = true; break end end
		if not matches then continue end
		local low, high = Geometry.Bounds(ceiling)
		local columns = math.max(1, math.ceil((high.X - low.X) / spacing))
		local rows = math.max(1, math.ceil((high.Z - low.Z) / spacing))
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { ceiling }
		for x = 1, columns do
			for z = 1, rows do
				if placed >= Config.MaxPerArea then return placed end
				local origin = Vector3.new(low.X + (high.X - low.X) * (x - 0.5) / columns, low.Y - 1,
					low.Z + (high.Z - low.Z) * (z - 0.5) / rows)
				local hit = Workspace:Raycast(origin, Vector3.yAxis * (high.Y - low.Y + 2), params)
				if not hit or not hit.Position or not hit.Normal or hit.Normal.Y > -0.5 then continue end
				local drop = rangeRoom and Config.RangeDrop * scale or 0.35 * scale
				local position = hit.Position - Vector3.yAxis * drop
				local near = false
				for _, center in centers do if (center - position).Magnitude < spacing * 0.55 then near = true; break end end
				if near then continue end
				table.insert(centers, position)
				placed += 1
				Practical.Fixture(folder, name .. "_CeilingLight" .. placed, position,
					rangeRoom and Config.Neutral or Config.Warm, rangeRoom and 60 or Config.Range,
					rangeRoom and Config.RangeBrightness or Config.Brightness, math.min(scale, 2))
				if rangeRoom then
					part(folder, name .. "_Suspension" .. placed, Vector3.new(0.12, drop, 0.12),
						CFrame.new(position + Vector3.yAxis * drop / 2), Config.Housing, Enum.Material.Metal)
				end
			end
		end
	end
	return placed
end

-- Stands a lamp post on the edge of a surface, on the side away from the middle of the map.
function Practical.Post(parent, surface, center, scale)
	local low, high = Geometry.Bounds(surface)
	local outward = Vector3.new(surface.Position.X - center.X, 0, surface.Position.Z - center.Z)
	if outward.Magnitude < 0.1 then outward = Vector3.xAxis else outward = outward.Unit end
	local width = Geometry.Span(surface, outward)
	local foot = Vector3.new(surface.Position.X, high.Y, surface.Position.Z) + outward * math.max(0, width / 2 - scale)
	-- Make sure this point really is on the surface, even if it is round or turned at an angle.
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { surface }
	local hit = Workspace:Raycast(foot + Vector3.yAxis, -Vector3.yAxis * (high.Y - low.Y + 2), params)
	if not hit or not hit.Position then return end
	foot = hit.Position
	Practical.PostAt(parent, surface.Name, foot, scale)
end

-- Builds a lamp post at a spot on the ground.
function Practical.PostAt(parent, name, foot, scale, darkOnly)
	local height = Config.PoleHeight * math.min(scale, 2)
	part(parent, name .. "_LampPost", Vector3.new(0.35, height, 0.35),
		CFrame.new(foot + Vector3.yAxis * height / 2), Config.Housing, Enum.Material.Metal)
	local housing = Practical.Fixture(parent, name .. "_Lantern", foot + Vector3.yAxis * height,
		Config.Warm, Config.Range, Config.Brightness, math.min(scale, 2))
	if darkOnly then
		for _, light in housing:GetDescendants() do
			if light:IsA("Light") then
				light:SetAttribute("DarkSkyOnly", true)
				light:SetAttribute("AuthoredEnabled", true)
				light.Enabled = false
			end
		end
	end
end

-- Adds lamp posts in rings around a map so open ground is never too dark.
function Practical.ExtraMapLights(parent, root, floor, layout, scale)
	local ground = RaycastParams.new()
	ground.FilterType, ground.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { floor }
	local obstruction = RaycastParams.new()
	obstruction.FilterType, obstruction.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { root }
	obstruction.RespectCanCollide = true
	local low, high = Geometry.Bounds(floor)
	for ring, fraction in Config.ExtraRings do
		for index = 1, Config.ExtraPerRing do
			local angle = (index - 0.5 + ring * 0.25) / Config.ExtraPerRing * math.pi * 2
			local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * layout.Radius * fraction
			local origin = Vector3.new(layout.Center.X + offset.X, high.Y + 1, layout.Center.Z + offset.Z)
			local hit = Workspace:Raycast(origin, -Vector3.yAxis * (high.Y - low.Y + 2), ground)
			if not hit or not hit.Position then continue end
			local height = Config.PoleHeight * math.min(scale, 2)
			if Workspace:Raycast(hit.Position + Vector3.yAxis * 0.4, Vector3.yAxis * (height + 2), obstruction) then continue end
			Practical.PostAt(parent, "EveningPath" .. ring .. "_" .. index, hit.Position, scale, true)
		end
	end
end

return Practical
