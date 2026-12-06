-- Builds the 3D model for any item: guns, melee weapons and utility items.
-- The same models are used in the player's hands, on the ground and in menus.
local Config = require(script.Parent.WeaponVisualConfig)
local FirearmGeometry = require(script.Parent.FirearmGeometry)
local WeaponModels = {}

-- Adds the glowing pad under an item lying on the ground.
function WeaponModels.AddGroundBase(parent, color, size, frame)
	local settings = Config.GroundDisplay
	local base = Instance.new("Part")
	base.Name, base.Anchored = "WeaponDisplayBase", true
	base.Size, base.CFrame = Vector3.new(size.X, settings.Thickness, size.Z), frame
	base.Material, base.Color, base.Transparency = Enum.Material.Neon, color, settings.Transparency
	base.CanCollide, base.CanTouch, base.CanQuery, base.CastShadow = false, false, false, false
	base.Parent = parent
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Brightness, light.Range = "PickupGlow", color, settings.Brightness, settings.LightRange
	light.Shadows, light.Parent = false, base
	return base
end

-- Builds the model for an item. `withArms` is for the first-person view, `leftHanded` mirrors it.
function WeaponModels.Build(itemId, withArms, leftHanded)
	local model = Instance.new("Model")
	model.Name = itemId .. (withArms and "ViewModel" or "Model")
	local finishes = Config.Finishes
	-- Makes one part of the model.
	local function block(name, size, cf, finish, material, shape, className)
		local part = Instance.new(className or "Part")
		part.Name = name
		part.Size = size
		part.CFrame = cf
		part.Color = finishes[finish or "Metal"]
		part.Material = material or Enum.Material.Metal
		if part:IsA("Part") then part.Shape = shape or Enum.PartType.Block end
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = not withArms
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		return part
	end
	-- Makes one round, barrel-shaped part.
	local function tube(name, radius, length, position, finish)
		return block(name, Vector3.new(length, radius * 2, radius * 2),
			CFrame.new(position) * CFrame.Angles(0, math.pi / 2, 0), finish, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	local profile = Config.Profiles[itemId]
	if profile then
		FirearmGeometry.Build(model, itemId, block, tube)
	elseif itemId == "Fist" then
        local fist = block("BlockyFist", Vector3.new(1, 1, 2),
            CFrame.new(0, -0.08, 0.1), "Steel", Enum.Material.SmoothPlastic)
        fist.Color = Color3.fromRGB(245, 205, 48)
	elseif itemId == "Scythe" then
		block("Shaft", Vector3.new(0.11, 0.12, 2.5), CFrame.new(0, 0, -0.6), "Wood", Enum.Material.Wood)
		block("LowerGrip", Vector3.new(0.16, 0.17, 0.55), CFrame.new(0, 0, 0.23), "Dark", Enum.Material.Rubber)
		block("UpperGrip", Vector3.new(0.16, 0.17, 0.4), CFrame.new(0, 0, -0.75), "Dark", Enum.Material.Rubber)
		block("BladeMount", Vector3.new(0.2, 0.16, 0.26), CFrame.new(0, 0, -1.84), "Metal")
		block("CrescentHeel", Vector3.new(0.82, 0.075, 0.3),
			CFrame.new(0.34, 0, -1.96) * CFrame.Angles(0, math.rad(18), 0), "Steel")
		block("CrescentBlade", Vector3.new(0.68, 0.065, 0.24),
			CFrame.new(1.0, 0, -2.0) * CFrame.Angles(0, math.rad(-22), 0), "Steel")
		block("HookPoint", Vector3.new(0.055, 0.45, 0.62),
			CFrame.new(1.45, 0, -1.8) * CFrame.Angles(0, math.rad(-35), math.pi / 2),
			"Steel", Enum.Material.Metal, nil, "WedgePart")
	elseif itemId == "Knife" then
		block("FullTang", Vector3.new(0.12, 0.1, 0.76), CFrame.new(0, 0, 0.12), "Steel")
		block("TexturedHandle", Vector3.new(0.24, 0.21, 0.65), CFrame.new(0, 0, 0.15), "Dark", Enum.Material.Rubber)
		for index = 1, 5 do
			block("GripGroove" .. index, Vector3.new(0.255, 0.22, 0.025), CFrame.new(0, 0, -0.12 + index * 0.105), "Metal")
		end
		block("Pommel", Vector3.new(0.27, 0.24, 0.08), CFrame.new(0, 0, 0.5), "Metal")
		block("Guard", Vector3.new(0.52, 0.12, 0.09), CFrame.new(0, 0, -0.22), "Metal")
		block("Blade", Vector3.new(0.32, 0.055, 0.82), CFrame.new(0, 0, -0.67), "Steel")
		block("SharpenedEdge", Vector3.new(0.035, 0.023, 0.82), CFrame.new(0.169, 0, -0.67), "Metal")
		block("BladeFuller", Vector3.new(0.055, 0.006, 0.6), CFrame.new(-0.035, 0.031, -0.65), "Metal")
		block("ClipPoint", Vector3.new(0.055, 0.32, 0.42),
			CFrame.new(0, 0, -1.29) * CFrame.Angles(0, 0, math.pi / 2), "Steel", Enum.Material.Metal, nil, "WedgePart")
	elseif itemId:match("Ammo$") then
		block("AmmoBox", Vector3.new(0.84, 0.34, 0.54), CFrame.new(), "Olive", Enum.Material.Metal)
		block("BoxRim", Vector3.new(0.89, 0.06, 0.59), CFrame.new(0, 0.16, 0), "Dark")
		block("OpenLid", Vector3.new(0.88, 0.33, 0.045), CFrame.new(0, 0.33, 0.27) * CFrame.Angles(-0.2, 0, 0), "Olive")
		local rounds = itemId == "ExplosiveAmmo" and 2 or (itemId == "HeavyAmmo" and 3 or 5)
		for index = 1, rounds do
			local x = (index - (rounds + 1) / 2) * (0.66 / rounds)
			local diameter = rounds == 2 and 0.18 or 0.1
			block("Cartridge" .. index, Vector3.new(0.31, diameter, diameter),
				CFrame.new(x, 0.28, -0.04) * CFrame.Angles(0, 0, math.pi / 2), "Brass", Enum.Material.Metal, Enum.PartType.Cylinder)
			block("Projectile" .. index, Vector3.new(diameter, diameter * 1.4, diameter),
				CFrame.new(x, 0.46, -0.04), "Copper", Enum.Material.Metal, Enum.PartType.Ball)
		end
	elseif itemId == "Notebook" then
		block("Cover", Vector3.new(0.65, 0.88, 0.12), CFrame.new(), "Wood", Enum.Material.Fabric)
		block("Pages", Vector3.new(0.59, 0.8, 0.08), CFrame.new(0.025, 0, -0.025), "Steel", Enum.Material.SmoothPlastic)
		block("Spine", Vector3.new(0.07, 0.88, 0.14), CFrame.new(-0.31, 0, 0), "Dark", Enum.Material.Fabric)
	elseif itemId == "HeartbeatSensor" then
		block("Housing", Vector3.new(0.85, 0.58, 0.2), CFrame.new(), "Dark", Enum.Material.Rubber)
		block("DisplayRim", Vector3.new(0.74, 0.47, 0.06), CFrame.new(0, 0.03, 0.12), "Metal")
		block("Display", Vector3.new(0.65, 0.36, 0.02), CFrame.new(0, 0.03, 0.16), "Olive")
		block("Antenna", Vector3.new(0.06, 0.42, 0.06), CFrame.new(-0.32, 0.48, 0), "Dark")
		block("PowerKey", Vector3.new(0.12, 0.045, 0.035), CFrame.new(0.26, -0.22, 0.13), "Steel")
	elseif itemId == "Medkit" then
		block("Pouch", Vector3.new(0.65, 0.48, 0.35), CFrame.new(), "Olive", Enum.Material.Fabric)
		block("Strap", Vector3.new(0.08, 0.5, 0.36), CFrame.new(0.2, 0, 0), "Dark", Enum.Material.Fabric)
		block("MedicalMark", Vector3.new(0.3, 0.07, 0.015), CFrame.new(0, 0.06, 0.182), "Steel")
		block("MedicalMarkVertical", Vector3.new(0.07, 0.26, 0.015), CFrame.new(0, 0.06, 0.182), "Steel")
	else
		model:Destroy()
		return nil
	end
	if withArms then
		if leftHanded then
			-- Flip every part left-to-right for left-handed players.
			for _, part in model:GetChildren() do
				if not part:IsA("BasePart") then continue end
				local cf = part.CFrame
				local p, r, u = cf.Position, cf.RightVector, cf.UpVector
				part.CFrame = CFrame.fromMatrix(Vector3.new(-p.X, p.Y, p.Z),
					Vector3.new(r.X, -r.Y, -r.Z), Vector3.new(-u.X, u.Y, u.Z))
			end
		end
	end
	-- Every model has the same centre point, so hands and sizes line up wherever it is used.
	model.WorldPivot = CFrame.new()
	return model
end

return WeaponModels
