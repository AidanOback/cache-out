-- Small fix for how characters look under the game's lighting.
local Appearance = {}

-- Removes the mirror-like shine from a body part. Cosmetic items are left alone.
function Appearance.Apply(instance)
	if not instance:IsA("BasePart") or instance:GetAttribute("CacheOutCosmetic") then return end
	instance.Reflectance = 0
	-- Everything else about the avatar (materials, colours and textures) is kept as the player made it.
	if instance.Material == Enum.Material.Neon then
		local physics = instance.CurrentPhysicalProperties
		instance.Material = Enum.Material.SmoothPlastic
		instance.CustomPhysicalProperties = physics
	end
end

return Appearance
