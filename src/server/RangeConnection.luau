-- Joins the shooting range to the lobby: lines the range up with the hallway and opens a doorway.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.ShootingRangeConfig)
local Geometry = require(Shared.MapGeometry)
local Registry = require(script.Parent.MapRegistry)

local Connection = {}

-- Shortens the lobby hallway so it ends where the range begins.
function Connection.Shorten(arena, hallway)
	local forward, config = arena.LobbyCFrame.LookVector, arena.LobbyConfig
	local depth = Geometry.Span(hallway, forward)
	local widthScale = Geometry.Span(hallway, arena.LobbyCFrame.RightVector) / config.RangeSourceWidth
	local wanted = math.min(depth, Config.New.HallwayLength * widthScale)
	if depth <= wanted + 0.01 then return end
	local start = hallway.Position - forward * depth / 2
	local factor = wanted / depth
	for _, part in arena.LobbyModel:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local member, belongs = part, false
		while member and member ~= arena.LobbyModel do
			local name = Registry.Name(member.Name)
			if name:match("^RangeWalkway") or name:match("^RangeServicePipe") or name == "RangeConnection" then belongs = true; break end
			member = member.Parent
		end
		if not belongs then continue end
		local along = (part.Position - start):Dot(forward)
		part.CFrame += forward * along * (factor - 1)
		local axis = part.CFrame:VectorToObjectSpace(forward)
		part.Size *= Vector3.new(math.abs(axis.X) > 0.99 and factor or 1,
			math.abs(axis.Y) > 0.99 and factor or 1, math.abs(axis.Z) > 0.99 and factor or 1)
	end
end

-- Places the newer round range at the end of the hallway.
function Connection.BuildNew(model, layout, arena, hallway)
	Connection.Shorten(arena, hallway)
	local forward, config = arena.LobbyCFrame.LookVector, arena.LobbyConfig
	local widthScale = Geometry.Span(hallway, arena.LobbyCFrame.RightVector) / config.RangeSourceWidth
	local ratio = config.RangeOpeningWidth * widthScale / Geometry.Span(layout.Entrance, layout.Frame.RightVector)
	local original = layout.Frame
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local localFrame = original:ToObjectSpace(part.CFrame)
			part.Size *= ratio
			part.CFrame = original * (localFrame + localFrame.Position * (ratio - 1))
		end
	end
	local _, floorTop = Geometry.Bounds(hallway)
	local doorway = Vector3.new(hallway.Position.X, floorTop.Y, hallway.Position.Z) + forward * Geometry.Span(hallway, forward) / 2
	local _, entryHigh = Geometry.Bounds(layout.Entrance, original)
	local frame = CFrame.lookAt(doorway, doorway + forward) * CFrame.new(0, -entryHigh.Y, -entryHigh.Z)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then part.CFrame = frame * original:ToObjectSpace(part.CFrame) end
	end
	local roof = Registry.FindPart(arena.LobbyModel, config.RangeRoof)
	local portal = Registry.FindPart(model, "ENTRY_Teal_portal_stripe")
	if roof and portal then
		local roofLow = Geometry.Bounds(roof)
		local _, portalHigh = Geometry.Bounds(portal)
		local height = roofLow.Y - portalHigh.Y
		if height > 0.05 then
			local header = Instance.new("Part")
			header.Name, header.Anchored = "LobbyEntranceHeader", true
			header.Size = Vector3.new(Geometry.Span(hallway, arena.LobbyCFrame.RightVector), height, 0.5 * widthScale)
			header.CFrame = CFrame.lookAt(doorway, doorway + forward) * CFrame.new(0, portalHigh.Y - floorTop.Y + height / 2, 0)
			header.Material, header.Color = Enum.Material.Metal, Color3.fromRGB(34, 48, 75)
			header.Parent = model
		end
	end
	model:SetAttribute("ConnectedToLobby", true)
	return true
end

-- Makes one solid block.
local function block(parent, name, low, high, frame, source)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, high - low, frame * CFrame.new((low + high) / 2)
	p.Anchored, p.CanCollide = true, true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material, p.Color = source.Material, source.Color
	p.CustomPhysicalProperties = source.CurrentPhysicalProperties
	p.Parent = parent
	return p
end

-- Places the first range against the lobby and cuts the doorway between them.
function Connection.Build(model, layout, arena)
	local config = arena.LobbyConfig
	if not config or not config.RangeFloor then return false end
	local hallway = assert(Registry.FindPart(arena.LobbyModel, config.RangeFloor), "Lobby2 is missing its range hallway floor.")
	if layout.New then return Connection.BuildNew(model, layout, arena, hallway) end
	local wall = assert(Registry.FindPart(model, Config.EntranceWall), "The range entrance wall is missing.")
	local forward = arena.LobbyCFrame.LookVector
	local right = forward:Cross(Vector3.yAxis)
	local widthScale = Geometry.Span(hallway, right) / config.RangeSourceWidth
	local depth = Geometry.Span(hallway, forward)
	local _, floorTop = Geometry.Bounds(hallway)
	local doorway = Vector3.new(hallway.Position.X, floorTop.Y, hallway.Position.Z) + forward * depth / 2
	local target = CFrame.lookAt(doorway, doorway + forward)
	local low, high = Geometry.Bounds(wall, layout.Frame)
	local halfWidth = config.RangeOpeningWidth * widthScale / 2
	local height = config.RangeOpeningHeight * math.min(widthScale, depth / config.RangeSourceDepth)
	height = math.min(height, high.Y - 0.5 * layout.Scale)
	assert(halfWidth < math.min(-low.X, high.X) and height > 6, "Range scale is too small for a walkable lobby entrance.")
	-- Line up the open end of the hallway floor with the outside of the range wall.
	local frame = target * CFrame.new(0, 0, -high.Z)
	local signOffset = Config.EntranceSignOffset * layout.Width
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Name:match("^Welcome") then
			local signLow = Geometry.Bounds(p, layout.Frame)
			signOffset = math.max(signOffset, halfWidth - signLow.X + 2 * widthScale)
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local localFrame = layout.Frame:ToObjectSpace(p.CFrame)
			-- The welcome sign would otherwise block the straight path into the range.
			if p.Name:match("^Welcome") then localFrame += Vector3.xAxis * signOffset end
			p.CFrame = frame * localFrame
		end
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "LobbyRangeConnection", model
	-- The wall with the doorway is rebuilt as three solid pieces around the opening. The original
	-- wall is switched off, because Roblox would treat it as one solid slab and seal the doorway.
	wall.Transparency, wall.CanCollide, wall.CanTouch, wall.CanQuery = 1, false, false, false
	wall:SetAttribute("RangeEntranceReplaced", true)
	block(folder, "EntranceLeft", low, Vector3.new(-halfWidth, high.Y, high.Z), frame, wall)
	block(folder, "EntranceRight", Vector3.new(halfWidth, low.Y, low.Z), high, frame, wall)
	block(folder, "EntranceHeader", Vector3.new(-halfWidth, height, low.Z), Vector3.new(halfWidth, high.Y, high.Z), frame, wall)
	local roof = Registry.FindPart(arena.LobbyModel, config.RangeRoof)
	if roof then
		local roofBottom = Geometry.Bounds(roof)
		local ceiling = roofBottom.Y - floorTop.Y
		if ceiling > high.Y then
			-- If the range is lower than the hallway, close the gap above it so players do not see
			-- the sky at the end of the hallway.
			local halfHallway = Geometry.Span(hallway, right) / 2
			block(folder, "EntranceUpperClosure", Vector3.new(-halfHallway, high.Y, low.Z),
				Vector3.new(halfHallway, ceiling, high.Z), frame, wall)
		end
	end
	-- Only cover the gap left by the wall's thickness. Neither floor is covered over.
	local innerEdge = Config.SourceDepth / 2 * layout.Depth
	if high.Z > innerEdge then
		block(folder, "EntranceThreshold", Vector3.new(-halfWidth, -Geometry.Span(hallway, Vector3.yAxis), innerEdge),
			Vector3.new(halfWidth, 0, high.Z), frame, hallway)
	end
	model:SetAttribute("ConnectedToLobby", true)
	return true
end

return Connection
