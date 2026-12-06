-- Colours, materials and lights for the shooting range.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.ShootingRangeAppearanceConfig)
local RangeConfig = require(Shared.ShootingRangeConfig)
local Neon = require(Shared.LobbyDecorConfig)
local Registry = require(script.Parent.MapRegistry)
local Practical = require(script.Parent.PracticalLighting)
local LightConfig = require(Shared.LightingPresets).Practical
local Appearance = {}

-- Styles the newer round range.
function Appearance.ApplyNew(model, scale)
	local styles = require(Shared.NewRangeAppearanceConfig)
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local name = part.Name:gsub("%.%d+$", "")
		local key = styles.Materials[part.Name] or styles.Materials[name] or styles.Materials[Registry.Name(part.Name)]
		local style = key and styles.Styles[key]
		part.Anchored = true
		if style then
			part.Material, part.MaterialVariant, part.Color = style.Material, "", style.Color
			part.Transparency, part.Reflectance = style.Transparency or 0, 0
			if part:IsA("MeshPart") then part.TextureID = "" end
			for _, child in part:GetChildren() do
				if child:IsA("SurfaceAppearance") or child:IsA("Texture") or child:IsA("Decal") then child:Destroy() end
			end
		end
		-- Painted lines and lettering must not get in the way of players or stop shots.
		if key == "Teal" or key == "Letter" or name:find("placement_zone") or name:find("lane_surface") then
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		end
		if name:match("^L4_Blank_recoil_panel") then part:SetAttribute("RangeRecoilBoard", true) end
	end
	local layout = require(script.Parent.ShootingRangeDisplay).Layout(model)
	local folder = Practical.Folder(model, "RangeRoomLighting")
	for level = 0, 3 do
		for index = 1, 8 do
			local angle = index * math.pi / 4
			local position = layout.Frame:PointToWorldSpace(Vector3.new(math.cos(angle) * 119, level * 25.714 + 21, math.sin(angle) * 119) * scale)
			Practical.Fixture(folder, "RangeCeiling" .. level .. "_" .. index, position, LightConfig.Neutral, 48 * scale, 1, 1)
		end
	end
end

-- Styles whichever range model is in the place.
function Appearance.Apply(model, scale)
	if Registry.FindPart(model, RangeConfig.New.Foundation) then Appearance.ApplyNew(model, scale); return end
	local lightIndex = 0
	local stairProxy = Registry.FindPart(model, "StairCollision_ElevationSlope")
	for _, p in model:GetDescendants() do
		if not p:IsA("BasePart") then continue end
		p.Anchored = true
		local name = Config.Materials[p.Name] and p.Name or Registry.Name(p.Name)
		local style = Config.Materials[name]
		if style then
			local physics = p.CurrentPhysicalProperties
			p.Material, p.MaterialVariant, p.Color = style.Material, "", style.Color
			p.CustomPhysicalProperties = physics
			-- Roblox's built-in materials look the same at whatever size the range was imported.
			if p:IsA("MeshPart") then p.TextureID = "" end
			for _, child in p:GetChildren() do
				if child:IsA("SurfaceAppearance") or child:IsA("Texture") then child:Destroy() end
			end
			if style.Material == Enum.Material.Glass then p.Transparency = 0.55 end
		end
		if Config.NonColliding[name] then p.CanCollide, p.CanTouch = false, false end
		if name == "Elevation_VisualStaircase" and not stairProxy then p.CanCollide = true end
		if name:match("^Collision_") or name:match("^Proxy_") or name:match("^StairCollision_") then
			p.Transparency, p.CanCollide = 1, true
		end
        if name:find("LightDiffuser") then
            lightIndex += 1
            local accent = lightIndex % 3 == 0 and Neon.Violet or Neon.Cyan
            p.Color, p.Material = accent, Enum.Material.Neon
            local light = p:FindFirstChild("CacheOutRangeLight") or Instance.new("PointLight")
            light.Name, light.Color, light.Brightness, light.Range, light.Shadows = "CacheOutRangeLight", LightConfig.Neutral, RangeConfig.LightBrightness, math.min(60, RangeConfig.LightRange * (scale or 1)), false
            light.Parent = p
        end
		-- Imported text, floor paint and small trims are for looks only.
		if name:find("Text") or name:find("FireLine") or name:find("FloorDistance") then p.CanQuery = false end
	end
end
return Appearance
