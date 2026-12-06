-- Builds the small 3D previews shown on the map vote cards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CityStyles = require(ReplicatedStorage.Shared.CityAppearanceConfig)
local Preview = {}
-- Makes a tiny model of each map and stores it where players' screens can find it.
function Preview.Build(records)
	local old = ReplicatedStorage:FindFirstChild("MapPreviews")
	if old then old:Destroy() end
	local folder = Instance.new("Folder"); folder.Name, folder.Parent = "MapPreviews", ReplicatedStorage
	local seen = {}
	for _, record in records do
		local id = record.Definition.Id
		if seen[id] then continue end
		seen[id] = true
		local candidates = {}
		local layoutOnly = record.Definition.PreviewStyle == "Layout"
		for _, part in record.Model:GetDescendants() do
			if not part:IsA("BasePart") then continue end
			local name = part.Name:lower()
			if layoutOnly then
				-- The preview is made from a few simple shapes. That shows the layout without making a
				-- player's device download the full map just for a small voting card.
				if not part.CanCollide or part:IsA("MeshPart") or not (name:find("floor") or name:find("wall")) then continue end
			elseif part.Transparency >= 0.5 then continue end
			if name:find("collision") or name:find("glass") or name:find("domeshell") or name:find("label") or name:match("^city skyline") then continue end
			local excluded = false
			for _, prefix in record.Definition.PreviewExcludePrefixes or {} do
				if part.Name:sub(1, #prefix) == prefix then excluded = true; break end
			end
			if excluded then continue end
			table.insert(candidates, part)
		end
		table.sort(candidates, function(a,b) return a.Size.X*a.Size.Y*a.Size.Z > b.Size.X*b.Size.Y*b.Size.Z end)
		local model = Instance.new("Model"); model.Name = id
		for index = 1, math.min(record.Definition.PreviewPartLimit or 220, #candidates) do
			local part
			if layoutOnly then
				part = Instance.new("Part")
				part.Name, part.Size, part.CFrame = candidates[index].Name, candidates[index].Size, candidates[index].CFrame
				part.Color = Color3.fromRGB(184, 169, 114)
				part.Material = Enum.Material.SmoothPlastic
			else part = candidates[index]:Clone() end
			if record.Definition.PreserveAppearance and not layoutOnly then
				for _, child in part:GetChildren() do if not child:IsA("SurfaceAppearance") then child:Destroy() end end
			else part:ClearAllChildren() end
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
			if record.Definition.Theme == "City" and not record.Definition.Optimized then
				local style = CityStyles.Styles[CityStyles.Materials[part.Name]]
				if style then part.Color, part.Material = style.Color, style.Material end
			end
			part.Parent = model
		end
		if #model:GetChildren() > 0 then
			local bounds = model:GetBoundingBox()
			model:PivotTo(model:GetPivot() + -bounds.Position)
			model.Parent = folder
		else model:Destroy() end
	end
end
return Preview
