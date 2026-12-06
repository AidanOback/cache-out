-- Styles the current lobby: materials, colours, and a fix for surfaces that flicker.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.LobbyAppearanceConfig).Lobby2
local Neon = require(Shared.LobbyDecorConfig)
local Geometry = require(Shared.MapGeometry)
local Registry = require(script.Parent.MapRegistry)
local ServerStorage = game:GetService("ServerStorage")
local MapConfig = require(Shared.MapConfig)
local LightConfig = require(Shared.LightingPresets).Practical
local Appearance = {}

-- Makes every number in a vector positive.
local function absolute(v) return Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)) end
-- Turns a list of three numbers into a vector.
local function vector(values) return Vector3.new(values[1], values[2], values[3]) end

-- Reads the saved shapes of the lobby's parts.
local function referenceParts()
	local parts = {}
	local template = ServerStorage:FindFirstChild(MapConfig.Lobby2.TemplateName)
	if template then
		for _, p in template:GetDescendants() do
			if p:IsA("Part") then parts[p.Name] = p; parts[Registry.Name(p.Name)] = p end
		end
	end
	return parts
end

-- Nudges apart surfaces that sit exactly on top of each other. Two surfaces in the same
-- place flicker, and a tiny gap stops that.
function Appearance.SeparateSurfaces(root, frame, scale, references)
	references = references or referenceParts()
	local boxes = {}
	for _, p in root:GetDescendants() do
		local reference = references[p.Name] or references[Registry.Name(p.Name)]
		local block = p:IsA("Part") and p.Shape == Enum.PartType.Block
			or p:IsA("MeshPart") and reference and reference.Shape == Enum.PartType.Block
		if not block or p.Transparency >= 1 then continue end
		local directions = {}
		local aligned = true
		for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
			local direction = absolute(frame:PointToObjectSpace(p.CFrame:PointToWorldSpace(axis)) - frame:PointToObjectSpace(p.Position))
			if math.max(direction.X, direction.Y, direction.Z) < 0.9999 then aligned = false end
			table.insert(directions, direction)
		end
		if aligned then
			local low, high = Geometry.Bounds(p, frame)
			table.insert(boxes, { Part = p, Low = {low.X, low.Y, low.Z}, High = {high.X, high.Y, high.Z}, Directions = directions })
		end
	end
	-- Only surfaces that overlap and face the same way are moved. Floor tiles that just touch
	-- at their edges are left alone, so no cracks open up.
	local gap = Config.SurfaceSeparation * scale
	for index, box in boxes do
		local changed = false
		-- A moved piece can end up touching another one, so the check repeats until it is clear
		-- of all of them. It can only ever move outward, so this always finishes.
		for _ = 1, index do
			local adjusted = false
			for earlier = 1, index - 1 do
				local other = boxes[earlier]
				local overlap = true
				for axis = 1, 3 do
					if math.min(box.High[axis], other.High[axis]) - math.max(box.Low[axis], other.Low[axis]) < 0.001 * scale then overlap = false end
				end
				if not overlap then continue end
				for axis = 1, 3 do
					for _, side in { "Low", "High" } do
						if math.abs(box[side][axis] - other[side][axis]) < gap / 2 then
							box[side][axis] = other[side][axis] + (side == "Low" and -gap or gap)
							changed = true
							adjusted = true
						end
					end
				end
			end
			if not adjusted then break end
		end
		if changed then
			local low, high = vector(box.Low), vector(box.High)
			local size = high - low
			local p = box.Part
			p.CFrame += frame:PointToWorldSpace((low + high) / 2) - p.Position
			p.Size = Vector3.new(size:Dot(box.Directions[1]), size:Dot(box.Directions[2]), size:Dot(box.Directions[3]))
			p:SetAttribute("LobbySurfaceSeparated", true)
		end
	end
end

-- Applies the lobby's look once.
function Appearance.Apply(root, scale)
	if root:GetAttribute("Lobby2Styled") then return end
	local arrival = Registry.FindPart(root, "Arrival_Floor")
	local hub = Registry.FindPart(root, "MainHub_Floor")
	if not arrival or not hub then return end
	scale = scale or 1
	local direction = hub.Position - arrival.Position
	direction = Vector3.new(direction.X, 0, direction.Z).Unit
	local frame = CFrame.lookAt(hub.Position, hub.Position + direction)
	local references = referenceParts()
	Appearance.SeparateSurfaces(root, frame, scale, references)
	local floors = {}
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local name = Registry.Name(p.Name)
			local physics = p.CurrentPhysicalProperties
			if p:IsA("MeshPart") then
				p.TextureID = ""
				local reference = references[p.Name] or references[name]
				if reference then p.CanCollide = reference.CanCollide end
				for _, child in p:GetChildren() do
					if child:IsA("SurfaceAppearance") then child:Destroy() end
				end
				if name:match("^Lettering_") then p.CanCollide, p.CanTouch, p.CanQuery = false, false, false end
				if name:match("^Lettering_CONNECT EXISTING RANGE") then p.Transparency = 1 end
			end
			for _, style in Config.Styles do
				if name:find(style.Pattern) then p.Material, p.MaterialVariant, p.Color = style.Material, "", style.Color; break end
			end
			p.CustomPhysicalProperties, p.Reflectance = physics, 0
			if name:match("_Floor$") then table.insert(floors, p) end
		elseif p:IsA("TextLabel") then
			p.TextColor3 = Neon.Cyan
			if p.Text == "CONNECT EXISTING RANGE" then p.Text = "SHOOTING RANGE" end
		end
	end
	local fixtures = Instance.new("Folder")
	fixtures.Name, fixtures.Parent = "Lobby2Lighting", root
	for _, floor in floors do
		local name = Registry.Name(floor.Name)
		local _, top = Geometry.Bounds(floor)
		local origin = Vector3.new(floor.Position.X, top.Y, floor.Position.Z)
		local floorFrame = CFrame.lookAt(origin, origin + direction)
		local width, depth = Geometry.Span(floor, floorFrame.RightVector), Geometry.Span(floor, direction)
		local columns = math.max(1, math.ceil(width / Config.LightSpacing))
		local rows = math.max(1, math.ceil(depth / Config.LightSpacing))
		for column = 1, columns do
			for row = 1, rows do
				local housing = Instance.new("Part")
				housing.Name = name .. "_LightHousing"
				housing.Size = Vector3.new(5, 0.3, 1.2) * scale
				housing.CFrame = floorFrame * CFrame.new(((column - 0.5) / columns - 0.5) * width,
					(Config.FloorLightHeights[name] or Config.DefaultLightHeight) * scale, ((row - 0.5) / rows - 0.5) * depth)
				housing.Material, housing.Color = Enum.Material.Metal, Neon.Housing
				housing.Anchored, housing.CanCollide, housing.CanTouch, housing.CanQuery = true, false, false, false
				housing.Parent = fixtures
				local strip = housing:Clone()
				strip.Name, strip.Size = name .. "_LightDiffuser", Vector3.new(4.6, 0.1, 0.8) * scale
				strip.CFrame = housing.CFrame * CFrame.new(0, -0.24 * scale, 0)
				strip.Color = (name:find("MARKET") or name:find("EVENTS") or row % 3 == 0) and Neon.Violet or Neon.Cyan
				strip.Material, strip.Parent = Enum.Material.Neon, fixtures
				local light = Instance.new("SurfaceLight")
				light.Face, light.Angle = Enum.NormalId.Bottom, 140
				light.Name, light.Color, light.Brightness, light.Range = "CacheOutPractical", LightConfig.Neutral, Config.LightBrightness, math.min(60, Config.LightRange * scale)
				light.Shadows, light.Parent = false, strip
			end
		end
	end
	root:SetAttribute("Lobby2Styled", true)
end

return Appearance
