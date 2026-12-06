-- Builds every wearable item out of basic Roblox parts, so no uploaded models are needed.
-- Part positions are measured from the body part the item attaches to (see CosmeticConfig.SlotAttach).
-- The character faces -Z, +X is its right side and +Y is up.
local Config = require(script.Parent.CosmeticConfig)
local Models = {}

local TEXTURES = {
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
}
local TURN = math.pi * 2

local Shapes = {}

-- The parts that make up each style. `piece` adds one part. First, a visor across the eyes.
function Shapes.Visor(piece)
	piece("Lens", Vector3.new(1.3, 0.3, 0.1), CFrame.new(0, 0.12, -0.66), "Glow")
	piece("Frame", Vector3.new(1.36, 0.08, 0.16), CFrame.new(0, 0.3, -0.65), "Primary")
	piece("LowerFrame", Vector3.new(1.36, 0.06, 0.14), CFrame.new(0, -0.05, -0.65), "Primary")
	for side = -1, 1, 2 do
		piece("Arm", Vector3.new(0.08, 0.2, 0.75), CFrame.new(side * 0.67, 0.14, -0.3), "Secondary")
	end
	return CFrame.new(0, 0.12, -0.7), Vector3.new(1.3, 0.3, 0.1)
end

-- A helmet: a shell with cheek guards, a brim and a crest on top.
function Shapes.Helm(piece)
	piece("Shell", Vector3.new(1.4, 0.46, 1.4), CFrame.new(0, 0.5, 0), "Primary")
	piece("BackGuard", Vector3.new(1.4, 0.7, 0.12), CFrame.new(0, -0.08, 0.68), "Primary")
	for side = -1, 1, 2 do
		piece("CheekGuard", Vector3.new(0.12, 0.7, 0.95), CFrame.new(side * 0.68, -0.08, 0.2), "Primary")
	end
	piece("Brim", Vector3.new(1.4, 0.08, 0.28), CFrame.new(0, 0.3, -0.8), "Secondary")
	piece("Crest", Vector3.new(0.14, 0.26, 1.2), CFrame.new(0, 0.86, 0.05), "Glow")
	return CFrame.new(0, 0.9, 0.05), Vector3.new(0.3, 0.2, 1.2)
end

-- A cape hanging from the shoulders in panels.
function Shapes.Cape(piece)
	piece("Collar", Vector3.new(2.1, 0.22, 0.34), CFrame.new(0, 0.78, 0.42), "Secondary")
	for side = -1, 1, 2 do
		piece("Pin", Vector3.new(0.22, 0.22, 0.22), CFrame.new(side * 0.85, 0.84, 0.3), "Glow", Enum.PartType.Ball)
	end
	-- Each panel leans back a little more than the last, so the cape flares away from the legs.
	piece("UpperPanel", Vector3.new(1.9, 1.15, 0.08), CFrame.new(0, 0.15, 0.6) * CFrame.Angles(math.rad(-8), 0, 0), "Primary")
	piece("LowerPanel", Vector3.new(2, 1.3, 0.08), CFrame.new(0, -1, 0.86) * CFrame.Angles(math.rad(-16), 0, 0), "Primary")
	piece("Hem", Vector3.new(2, 0.12, 0.1), CFrame.new(0, -1.62, 1.05) * CFrame.Angles(math.rad(-16), 0, 0), "Glow")
	return CFrame.new(0, -1.5, 1), Vector3.new(2, 0.3, 0.2)
end

-- A pair of horns, one on each side of the head.
function Shapes.Horns(piece)
	for side = -1, 1, 2 do
		local base = CFrame.new(side * 0.42, 0.6, -0.1) * CFrame.Angles(0, 0, -side * 0.55)
		piece("HornBase", Vector3.new(0.28, 0.36, 0.28), base * CFrame.new(0, 0.18, 0), "Secondary")
		local middle = base * CFrame.new(0, 0.36, 0) * CFrame.Angles(0, 0, side * 0.35)
		piece("HornMiddle", Vector3.new(0.22, 0.4, 0.22), middle * CFrame.new(0, 0.2, 0), "Primary")
		local tip = middle * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, side * 0.4)
		piece("HornTip", Vector3.new(0.14, 0.38, 0.14), tip * CFrame.new(0, 0.19, 0), "Glow")
	end
	return CFrame.new(0, 1.3, -0.1), Vector3.new(1.8, 0.4, 0.3)
end

-- A mask over the lower face.
function Shapes.Mask(piece)
	piece("Plate", Vector3.new(1.06, 0.66, 0.1), CFrame.new(0, -0.27, -0.66), "Primary")
	piece("Ridge", Vector3.new(0.18, 0.5, 0.12), CFrame.new(0, -0.2, -0.74), "Secondary")
	for side = -1, 1, 2 do
		local filter = CFrame.new(side * 0.36, -0.42, -0.78) * CFrame.Angles(0, math.pi / 2, 0)
		piece("Filter", Vector3.new(0.24, 0.32, 0.32), filter, "Secondary", Enum.PartType.Cylinder)
		piece("FilterCap", Vector3.new(0.05, 0.22, 0.22), filter * CFrame.new(0.14, 0, 0), "Glow", Enum.PartType.Cylinder)
		piece("Strap", Vector3.new(0.06, 0.14, 0.7), CFrame.new(side * 0.66, -0.2, -0.3), "Secondary")
	end
	return CFrame.new(0, -0.42, -0.95), Vector3.new(1, 0.3, 0.1)
end

-- A jetpack: two tanks on the back, each with a glowing nozzle.
function Shapes.Jetpack(piece)
	piece("Frame", Vector3.new(0.6, 1.1, 0.36), CFrame.new(0, 0.05, 0.7), "Secondary")
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	for side = -1, 1, 2 do
		local x = side * 0.42
		piece("Tank", Vector3.new(1.2, 0.56, 0.56), CFrame.new(x, 0.1, 0.84) * upright, "Primary", Enum.PartType.Cylinder)
		piece("TankCap", Vector3.new(0.56, 0.56, 0.56), CFrame.new(x, 0.7, 0.84), "Primary", Enum.PartType.Ball)
		piece("Nozzle", Vector3.new(0.26, 0.42, 0.42), CFrame.new(x, -0.62, 0.84) * upright, "Secondary", Enum.PartType.Cylinder)
		piece("Thrust", Vector3.new(0.1, 0.3, 0.3), CFrame.new(x, -0.78, 0.84) * upright, "Glow", Enum.PartType.Cylinder)
	end
	return CFrame.new(0, -0.9, 0.84), Vector3.new(1.2, 0.1, 0.4)
end

-- A halo: a ring of small segments floating above the head.
function Shapes.Halo(piece)
	local segments = 14
	for index = 1, segments do
		local ring = CFrame.new(0, 1.08, 0) * CFrame.Angles(0, (index - 1) * TURN / segments, 0) * CFrame.new(0, 0, -0.62)
		piece("Ring", Vector3.new(0.3, 0.09, 0.09), ring, "Accent")
	end
	return CFrame.new(0, 1.08, 0), Vector3.new(1.3, 0.1, 1.3)
end

-- Two swords crossed on the back.
function Shapes.Blades(piece)
	for side = -1, 1, 2 do
		local base = CFrame.new(0, 0.15, 0.62 + (side > 0 and 0.09 or 0)) * CFrame.Angles(0, 0, side * 0.62)
		piece("Blade", Vector3.new(0.2, 2.2, 0.05), base * CFrame.new(0, -0.45, 0), "Primary")
		piece("Edge", Vector3.new(0.05, 2.2, 0.06), base * CFrame.new(0.1, -0.45, 0), "Glow")
		piece("Guard", Vector3.new(0.6, 0.1, 0.12), base * CFrame.new(0, 0.7, 0), "Secondary")
		piece("Grip", Vector3.new(0.12, 0.5, 0.1), base * CFrame.new(0, 1, 0), "Secondary")
		piece("Pommel", Vector3.new(0.2, 0.2, 0.2), base * CFrame.new(0, 1.3, 0), "Accent", Enum.PartType.Ball)
	end
	return CFrame.new(0, 0, 0.72), Vector3.new(1.6, 2, 0.1)
end

-- A crown: a band with points around it.
function Shapes.Crown(piece)
	local points = 8
	for index = 1, points do
		local ring = CFrame.new(0, 0.72, 0) * CFrame.Angles(0, (index - 1) * TURN / points, 0) * CFrame.new(0, 0, -0.64)
		local tall = index % 2 == 1
		piece("Band", Vector3.new(0.54, 0.22, 0.08), ring, "Primary")
		piece("Point", Vector3.new(0.2, tall and 0.4 or 0.22, 0.08), ring * CFrame.new(0, tall and 0.31 or 0.22, 0), "Primary")
		if tall then piece("Gem", Vector3.new(0.16, 0.16, 0.16), ring * CFrame.new(0, 0.02, -0.06), "Glow", Enum.PartType.Ball) end
	end
	return CFrame.new(0, 1, 0), Vector3.new(1.3, 0.3, 1.3)
end

-- A pair of wings, one on each side of the back.
function Shapes.Wings(piece)
	for side = -1, 1, 2 do
		piece("Joint", Vector3.new(0.36, 0.5, 0.3), CFrame.new(side * 0.3, 0.3, 0.62), "Secondary")
		for feather, length in { 2.2, 2.6, 2.2, 1.6 } do
			local root = CFrame.new(side * 0.3, 0.3, 0.66 + feather * 0.03) * CFrame.Angles(0, 0, -side * (0.45 + feather * 0.38))
			piece("Feather", Vector3.new(0.44, length, 0.07), root * CFrame.new(0, length / 2, 0), "Primary")
			piece("Tip", Vector3.new(0.44, 0.26, 0.09), root * CFrame.new(0, length - 0.13, 0), "Glow")
		end
	end
	return CFrame.new(0, 0.7, 0.74), Vector3.new(4.4, 1.6, 0.1)
end

-- Turns a list of colours into a smooth blend from the first to the last.
local function sequence(colors)
	if #colors == 1 then return ColorSequence.new(colors[1]) end
	local points = {}
	for index, color in colors do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / (#colors - 1), color))
	end
	return ColorSequence.new(points)
end

-- A see-through amount that changes from one value to another over a particle's life.
local function fade(from, to)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, to) })
end

-- Adds a particle effect (sparks, stars and so on) to an item.
local function addParticles(core, settings)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "CosmeticParticles"
	emitter.Color, emitter.Rate = sequence(settings.Colors), settings.Rate
	emitter.SpreadAngle, emitter.Rotation, emitter.LockedToPart = Vector2.new(180, 180), NumberRange.new(0, 360), false
	if settings.Kind == "Mist" or settings.Kind == "Void" then
		local void = settings.Kind == "Void"
		emitter.Texture = TEXTURES.Smoke
		emitter.Size, emitter.Transparency = fade(0.35, void and 0.9 or 1.2), fade(void and 0.35 or 0.6, 1)
		emitter.Lifetime, emitter.Speed = NumberRange.new(0.9, 1.5), NumberRange.new(0.2, 0.6)
		emitter.Acceleration, emitter.LightEmission = Vector3.new(0, void and 2 or -1, 0), void and 0 or 0.3
	else
		local star, ember = settings.Kind == "Star", settings.Kind == "Ember"
		emitter.Texture = TEXTURES.Sparkle
		emitter.Size, emitter.Transparency = fade(star and 0.42 or 0.26, 0), fade(0, 1)
		emitter.Lifetime, emitter.Speed = NumberRange.new(0.6, 1.2), NumberRange.new(ember and 1 or 0.3, ember and 2 or 1)
		emitter.Acceleration, emitter.LightEmission = Vector3.new(0, ember and 3 or 0, 0), 1
		emitter.RotSpeed = NumberRange.new(-90, 90)
	end
	emitter:SetAttribute(Config.PartAttribute, true)
	emitter.Parent = core
end

-- Adds a glowing trail that follows the item as its wearer moves.
local function addTrail(core, color)
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Name, bottom.Name = "TrailTop", "TrailBottom"
	top.Position, bottom.Position = Vector3.new(0, core.Size.Y / 2, 0), Vector3.new(0, -core.Size.Y / 2, 0)
	top.Parent, bottom.Parent = core, core
	local trail = Instance.new("Trail")
	trail.Name, trail.Attachment0, trail.Attachment1 = "CosmeticTrail", top, bottom
	trail.Color, trail.Transparency, trail.WidthScale = ColorSequence.new(color), fade(0.35, 1), fade(1, 0.2)
	trail.Lifetime, trail.LightEmission, trail.FaceCamera = 0.45, 1, true
	trail:SetAttribute(Config.PartAttribute, true)
	trail.Parent = core
end

-- Builds one cosmetic item as a model.
-- options.Effects adds lights, particles and trails (only for worn items; preview windows cannot draw them).
-- options.Mannequin adds a plain body shape so a preview shows where the item sits.
function Models.Build(index, options)
	local info = Config.Describe(index)
	if not info then return nil end
	options = options or {}
	local finish = info.Finish
	local model = Instance.new("Model")
	model.Name = "Cosmetic" .. info.Style.Id
	local count = 0
	-- Makes one plain part of the item.
	local function part(name, size, cf, shape)
		count += 1
		local instance = Instance.new("Part")
		-- Every part gets its own name so other code can find one particular part.
		instance.Name = string.format("%s_%s%d", info.Slot, name, count)
		instance.Size, instance.CFrame, instance.Shape = size, cf, shape or Enum.PartType.Block
		instance.Anchored, instance.Massless = true, true
		instance.CanCollide, instance.CanTouch, instance.CanQuery = false, false, false
		instance.TopSurface, instance.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		return instance
	end
	-- Makes one part and colours it by its role: main colour, second colour or glow.
	local function piece(name, size, cf, role, shape)
		local instance = part(name, size, cf, shape)
		if finish.Glow and (role == "Glow" or role == "Accent") then
			instance.Color, instance.Material = finish.Glow, Enum.Material.Neon
		elseif role == "Primary" or role == "Accent" then
			instance.Color, instance.Material = finish.Primary, Enum.Material[finish.Material]
			instance.Reflectance, instance.Transparency = finish.Reflectance or 0, finish.Transparency or 0
		else
			instance.Color, instance.Material = finish.Secondary, Enum.Material[finish.SecondaryMaterial or "SmoothPlastic"]
		end
		instance.CastShadow = instance.Material ~= Enum.Material.Neon
		instance:SetAttribute(Config.PartAttribute, true)
		instance.Parent = model
		return instance
	end
	local coreFrame, coreSize = Shapes[info.Style.Id](piece)
	if options.Effects and (finish.Light or finish.Particles or finish.Trail) then
		local core = part("EffectCore", coreSize, coreFrame)
		core.Transparency, core.CastShadow = 1, false
		core:SetAttribute(Config.PartAttribute, true)
		if finish.Light then
			local light = Instance.new("PointLight")
			light.Name, light.Color, light.Shadows = "CosmeticGlow", finish.Glow or finish.Primary, false
			light.Brightness, light.Range = finish.Light.Brightness, finish.Light.Range
			light:SetAttribute(Config.PartAttribute, true)
			light.Parent = core
		end
		if finish.Particles then addParticles(core, finish.Particles) end
		if finish.Trail and info.Slot == "Back" then addTrail(core, finish.Trail) end
		core.Parent = model
	end
	if options.Mannequin then
		local skin = Color3.fromRGB(196, 200, 208)
		-- Makes one grey body part for the preview mannequin.
		local function body(name, size, cf)
			local instance = part("Mannequin" .. name, size, cf)
			instance.Color, instance.Material = skin, Enum.Material.SmoothPlastic
			instance.Parent = model
		end
		if info.Slot == "Back" then
			body("Torso", Vector3.new(2, 2, 1), CFrame.new(0, -0.2, 0))
			body("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 1.4, 0))
		else
			body("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new())
		end
	end
	model:SetAttribute("Slot", info.Slot)
	model.WorldPivot = CFrame.new()
	return model, info
end

-- Which way the preview camera should look from, so each item is seen from its best side.
function Models.PreviewDirection(slot)
	return slot == "Back" and Vector3.new(0.75, 0.3, 1) or Vector3.new(0.6, 0.3, -1)
end

return Models
