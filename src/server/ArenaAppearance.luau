-- Sets how a map or the lobby looks once it has loaded: materials, colours and lamps.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.GreyboxConfig)
local LobbyConfig = require(Shared.LobbyAppearanceConfig)
local DecorConfig = require(Shared.LobbyDecorConfig)
local Geometry = require(Shared.MapGeometry)
local Workspace = game:GetService("Workspace")
local Lobby2Appearance = require(script.Parent.Lobby2Appearance)
local Practical = require(script.Parent.PracticalLighting)
local LightConfig = require(Shared.LightingPresets).Practical
local ArenaAppearance = { CheckerTexture = Config.CheckerTexture }

-- Looks for the grey checker picture inside an imported map, to reuse it on floors.
function ArenaAppearance.FindChecker(root)
    if ArenaAppearance.CheckerTexture ~= "" then return end
    for _, part in root:GetDescendants() do
        if part:IsA("MeshPart") and part.Name:match("__Gray") then
            local surface = part:FindFirstChildOfClass("SurfaceAppearance")
            local texture = surface and surface.ColorMap ~= "" and surface.ColorMap or part.TextureID
            if texture ~= "" then ArenaAppearance.CheckerTexture = texture; return end
        end
    end
end

-- A short text that describes a part's shape and place. Two parts with the same text are exact copies.
local function fingerprint(part)
    local values = { part:IsA("MeshPart") and part.MeshId or part.ClassName }
    for _, point in { part.Position, part.Size, part.CFrame:PointToWorldSpace(Vector3.xAxis), part.CFrame:PointToWorldSpace(Vector3.yAxis) } do
        table.insert(values, string.format("%.4f,%.4f,%.4f", point.X, point.Y, point.Z))
    end
    return table.concat(values, ":")
end

-- Hides small floor pieces that lie exactly on top of a bigger floor. Two surfaces at the
-- same height flicker, so only the bigger one is shown.
local function hideCoveredFloors(root)
    local floors = {}
    for _, part in root:GetDescendants() do
        local name = part.Name:lower()
        if not part:IsA("BasePart") or part.Transparency >= 1 or not part.CanQuery
            or not (name:find("floor") or name:find("platform") or name:find("inlay") or name:find("pad")) then continue end
        local low, high = Geometry.Bounds(part)
        local size = high - low
        if size.Y < math.min(size.X, size.Z) * 0.08 then
            table.insert(floors, { Part = part, Low = low, High = high, Area = size.X * size.Z })
        end
    end
    table.sort(floors, function(a, b) return a.Area > b.Area end)
    -- Checks whether a part has a flat top surface at this point.
    local function sample(part, point)
        local params = RaycastParams.new()
        params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { part }
        return Workspace:Raycast(point + Vector3.yAxis * 0.1, -Vector3.yAxis * 0.25, params)
    end
    for index, small in floors do
        for otherIndex = 1, index - 1 do
            local large = floors[otherIndex]
            if large.Part.Transparency >= 1 or math.abs(small.High.Y - large.High.Y) > 0.02
                or small.Low.X < large.Low.X or small.High.X > large.High.X
                or small.Low.Z < large.Low.Z or small.High.Z > large.High.Z then continue end
            local covered, samples = true, 0
            for _, x in { 0.05, 0.5, 0.95 } do
                for _, z in { 0.05, 0.5, 0.95 } do
                    local point = Vector3.new(small.Low.X + (small.High.X - small.Low.X) * x, small.High.Y,
                        small.Low.Z + (small.High.Z - small.Low.Z) * z)
                    local hit = sample(small.Part, point)
                    if hit and hit.Position and hit.Normal and hit.Normal.Y > 0.99 then
                        samples += 1
                        local underneath = sample(large.Part, point)
                        if not underneath or not underneath.Position or not underneath.Normal or underneath.Normal.Y < 0.99
                            or math.abs(underneath.Position.Y - hit.Position.Y) > 0.02 then covered = false end
                    end
                end
            end
            if covered and samples >= 5 then
                small.Part.Transparency = 1
                small.Part:SetAttribute("GreyboxCoplanarHidden", true)
                break
            end
        end
    end
end

-- Puts the lobby's own materials and colours back.
local function restoreLobby(root, scale)
    for _, part in root:GetDescendants() do
        if not part:IsA("BasePart") or not part.Anchored then continue end
        local name = LobbyConfig.Materials[part.Name] and part.Name or part.Name:gsub("%.%d+$", "")
        local surface = part:FindFirstChildOfClass("SurfaceAppearance")
        local mesh = part:FindFirstChildOfClass("SpecialMesh")
        local textured = surface or (part:IsA("MeshPart") and part.TextureID ~= "")
            or (mesh and mesh.TextureId ~= "") or part:FindFirstChildOfClass("Decal")
            or part:FindFirstChildOfClass("Texture")
        local style = LobbyConfig.Materials[name]
        if style and not textured then
            local physics = part.CurrentPhysicalProperties
            part.Material, part.Color = style.Material, style.Color
            part.CustomPhysicalProperties = physics
            if style.Material == Enum.Material.Glass then part.Transparency = 0.65 end
        end
        if LobbyConfig.NonColliding[name] then part.CanCollide = false; part.CanTouch = false end
        local lower = name:lower()
        if lower:find("diffuser") or lower:find("_lens") then
            local light = part:FindFirstChild("CacheOutPractical") or Instance.new("PointLight")
            local accent = (lower:find("vault") or lower:find("prestige") or lower:find("exchange")) and DecorConfig.Violet or DecorConfig.Cyan
            light.Name, light.Color = "CacheOutPractical", LightConfig.Neutral
            part.Color = accent
            light.Brightness, light.Range, light.Shadows = LightConfig.Brightness, math.min(60, LightConfig.Range * (scale or 1)), false
            light.Parent = part
        end
    end
    local fixtures = Practical.Folder(root, "LobbyRoomLighting")
    Practical.Ceilings(root, fixtures, { "^Armory_RoomRoof$", "^Vault_RoomRoof$" }, scale)
end

-- Adds lamps to a map so no area is too dark.
function ArenaAppearance.BuildLighting(parent, layout, surfaces, root, theme)
    local folder = Practical.Folder(parent, "ArenaLighting")
    folder:SetAttribute("LightingMode", "Practical")
    root = root or parent
    local scale = math.clamp(layout.Radius / (theme == "City" and 160 or theme == "Castle" and 110 or 33), 0.5, 3)
    Practical.ExtraMapLights(folder, root, surfaces[1], layout, scale)
    Practical.Ceilings(root, folder, theme == "City" and { " | Floor ", " | Roof" } or theme == "Castle" and { "^GalleryFloor_%d+_Inner$", "^GalleryCrossLanding_" }
        or { "^Outpost%d+_BrokenRoof$", "^Treehouse%d+_MossRoof$" }, scale)
    for _, surface in surfaces do
        if surface ~= surfaces[1] then Practical.Post(folder, surface, layout.Center, scale) end
    end
    for _, surface in root:GetDescendants() do
        if not surface:IsA("BasePart") or surface.Transparency >= 1 then continue end
        local name = surface.Name:gsub("__.*$", ""):gsub("%.%d+$", "")
        if name:match("^Spawn%d+_Pad$") or name:match("^GalleryCrossLanding_") then
            Practical.Post(folder, surface, layout.Center, scale)
        end
    end
    return folder
end

-- Styles a whole map or lobby to match its theme (City, Lobby, Castle and so on).
function ArenaAppearance.Apply(root, theme, scale)
	if theme == "City" then require(script.Parent.CityAppearance).Apply(root); return end
    if theme == "Lobby" then
        Lobby2Appearance.Apply(root, scale)
        if root:GetAttribute("Lobby2Styled") then return end
        restoreLobby(root, scale)
        return
    end
    local seen = {}
    for _, part in root:GetDescendants() do
        if part:IsA("Light") then require(Shared.EnvironmentLighting).ConfigureLight(part) end
        if not part:IsA("BasePart") or part.Transparency >= 1 or not part.Anchored then continue end
        local key = fingerprint(part)
        if seen[key] then
            -- Hide parts that are exact copies of another part. The floor can still be walked on.
            part.Transparency = 1
            part:SetAttribute("GreyboxDuplicateHidden", true)
            continue
        end
        seen[key] = part
        local physics = part.CurrentPhysicalProperties
        part.Material, part.MaterialVariant, part.Color = Config.Material, "", Config.Color
        part.Reflectance = 0
        part.CustomPhysicalProperties = physics
        for _, child in part:GetChildren() do
            if child:IsA("SurfaceAppearance") or child:IsA("Decal") then child:Destroy()
            elseif child:IsA("SpecialMesh") then child.TextureId = ArenaAppearance.CheckerTexture end
        end
        if part:IsA("MeshPart") then
            part.TextureID = ArenaAppearance.CheckerTexture
        elseif ArenaAppearance.CheckerTexture ~= "" then
            for _, face in Enum.NormalId:GetEnumItems() do
                local texture = Instance.new("Texture")
                texture.Name, texture.Texture, texture.Face = "GreyboxChecker", ArenaAppearance.CheckerTexture, face
                texture.StudsPerTileU, texture.StudsPerTileV = Config.TileSize, Config.TileSize
                texture.Parent = part
            end
        end
        local name = part.Name:gsub("%.%d+$", "")
        -- Painted floor markings are not needed on a plain grey test map.
        local lower = name:lower()
        if lower:find("floorlabel") or lower:find("floor_label") or lower:find("chestplaceholder") then part.Transparency = 1 end
    end
    hideCoveredFloors(root)
end
return ArenaAppearance
