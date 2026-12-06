-- Colours and materials for the older version of the city map.
local Shared = game:GetService("ReplicatedStorage").Shared
local Styles = require(Shared.CityAppearanceConfig)
local Registry = require(script.Parent.MapRegistry)
local City = {}
-- Paints every part of the city from the saved list of materials.
function City.Apply(model)
	-- The newer city model already has its colours built in, so it is left alone.
	-- The invisible collision parts must never be painted either.
	if model:GetAttribute("City1Optimized") then return end
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local name = part.Name
		local key = Styles.Materials[name] or Styles.Materials[Registry.Name(name)]
		local style = key and Styles.Styles[key]
		if style then
			part.Material, part.Color, part.MaterialVariant = style.Material, style.Color, ""
			part.Transparency = style.Transparency
			if part:IsA("MeshPart") then part.TextureID = "" end
			for _, child in part:GetChildren() do if child:IsA("SurfaceAppearance") or child:IsA("Texture") then child:Destroy() end end
		end
		local lower = name:lower()
		if name == "EXTRACTION ITEM | spawn placeholder" then part.Transparency = 1 end
		if name == "ARENA | continuous glass wall and sealed roof" or lower:find("label") or lower:find("legend")
			or lower:find("marking") or lower:find("perimeter") or name == "EXTRACTION ITEM | spawn placeholder" then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
end
return City
