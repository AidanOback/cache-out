-- Adds the glowing signs and screen text around the lobby.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.LobbyDecorConfig)
local Geometry = require(Shared.MapGeometry)
local Registry = require(script.Parent.MapRegistry)

local LobbyDecor = {}

-- Makes one decorative part that players cannot touch.
local function cosmetic(parent, name, size, frame, color, material)
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame = name, size, frame
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow = false
	part.Color, part.Material = color, material
	part.Parent = parent
	return part
end

-- Builds every sign listed in LobbyDecorConfig.
function LobbyDecor.Build(lobby, parent, interior, scale)
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "LobbyDecor", parent
	local fixtureIndex = 0
	for _, entry in Config.Surfaces do
		local wall = Registry.FindPart(lobby, entry.Name)
		if not wall then continue end
		-- Imported walls can be thin in any direction. The side that faces into the room is worked
		-- out here instead of guessed.
		local axes = { { Size = wall.Size.X, Axis = Vector3.xAxis },
			{ Size = wall.Size.Y, Axis = Vector3.yAxis }, { Size = wall.Size.Z, Axis = Vector3.zAxis } }
		table.sort(axes, function(a, b) return a.Size < b.Size end)
		local normal = (wall.CFrame:PointToWorldSpace(axes[1].Axis) - wall.Position).Unit
		if math.abs(normal.Y) > 0.2 then continue end
		if normal:Dot(interior - wall.Position) < 0 then normal = -normal end
		local right = normal:Cross(Vector3.yAxis).Unit
		local width, height = Geometry.Span(wall, right), Geometry.Span(wall, Vector3.yAxis)
		local surface = wall.Position + normal * (axes[1].Size / 2 + 0.08 * scale)
		local frame = CFrame.lookAt(surface, surface + normal)
		local panelWidth = entry.FullFace and width * 0.92 or math.min(width * 0.22, 20 * scale)
		local panelHeight = entry.FullFace and height * 0.92 or math.min(height * 0.2, 3 * scale)
		for index = 1, entry.Count do
			fixtureIndex += 1
			local x = entry.Count == 1 and 0 or ((index - 1) / (entry.Count - 1) - 0.5) * width * 0.64
			local panelFrame = frame * CFrame.new(x, height * (entry.Height or 0), 0)
			local accent = fixtureIndex % 3 == 0 and Config.Violet or Config.Cyan
			local panel = cosmetic(folder, "WallTerminal" .. fixtureIndex, Vector3.new(panelWidth, panelHeight, 0.1 * scale),
				panelFrame, Config.Housing, Enum.Material.Metal)
			local strip = cosmetic(folder, "SignalStrip" .. fixtureIndex, Vector3.new(panelWidth, 0.075 * scale, 0.06 * scale),
				panelFrame * CFrame.new(0, -panelHeight / 2, -0.09 * scale), accent, Enum.Material.Neon)
			local light = Instance.new("PointLight")
			light.Color, light.Brightness, light.Range = accent, Config.LightBrightness, Config.LightRange * scale
			light.Shadows, light.Parent = false, strip
			local gui = Instance.new("SurfaceGui")
			gui.Name, gui.Face = "TerminalDisplay", Enum.NormalId.Front
			gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, math.clamp(40 / scale, 16, 64)
			gui.AlwaysOnTop, gui.LightInfluence, gui.MaxDistance = false, 0, 100 * scale
			gui.Parent = panel
			local text = Instance.new("TextLabel")
			text.BackgroundTransparency, text.BorderSizePixel = 1, 0
			text.Position, text.Size = UDim2.fromScale(0.06, 0.12), UDim2.fromScale(0.88, 0.7)
			text.Font, text.TextColor3, text.TextScaled = Enum.Font.Code, accent, true
			text.Text, text.Parent = entry.Text, gui
			-- Only a few small lights dim for a moment. The room as a whole never flashes.
			if fixtureIndex % 3 == 0 then
				strip:SetAttribute("FlickerPhase", fixtureIndex * 1.37)
			end
		end
	end
end

return LobbyDecor
