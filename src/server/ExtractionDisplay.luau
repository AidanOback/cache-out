-- Builds what the Golden Cache looks like while it lies in the raid: the real reward inside it
-- (a wearable item, a Rebirth Coin or the Void) instead of a plain cube.
local Shared = game:GetService("ReplicatedStorage").Shared
local CosmeticModels = require(Shared.CosmeticModels)
local Display = {}

local COIN_RIM, COIN_FACE = Color3.fromRGB(176, 122, 28), Color3.fromRGB(255, 205, 64)
local VOID_SHELL, VOID_CORE = Color3.fromRGB(14, 10, 24), Color3.fromRGB(150, 70, 255)

-- `reward` is the information a cache carries: its Kind ("Item", "RebirthCoin" or "Void") and item number.
-- Returns a model centred on the origin and not yet placed in the world, or nothing for an unknown reward.
function Display.Build(reward)
	if type(reward) ~= "table" then return nil end
	if reward.Kind == "Item" then
		return (CosmeticModels.Build(reward.ItemIndex, { Effects = true }))
	end
	local model = Instance.new("Model")
	-- Makes one part of the coin or the Void.
	local function part(name, size, color, material, shape)
		local piece = Instance.new("Part")
		piece.Name, piece.Size, piece.CFrame, piece.Shape = name, size, CFrame.new(), shape
		piece.Color, piece.Material = color, material
		piece.Anchored, piece.Massless = true, true
		piece.CanCollide, piece.CanTouch, piece.CanQuery = false, false, false
		piece.TopSurface, piece.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		piece.CastShadow = material ~= Enum.Material.Neon
		piece.Parent = model
		return piece
	end
	if reward.Kind == "RebirthCoin" then
		-- A cylinder's round faces point sideways, so the coin stands on its edge and shows
		-- both faces as it turns.
		model.Name = "RebirthCoinDisplay"
		part("CoinRim", Vector3.new(0.16, 1.5, 1.5), COIN_RIM, Enum.Material.Metal, Enum.PartType.Cylinder)
		part("CoinFace", Vector3.new(0.2, 1.24, 1.24), COIN_FACE, Enum.Material.Neon, Enum.PartType.Cylinder)
		part("CoinStamp", Vector3.new(0.24, 0.5, 0.5), COIN_RIM, Enum.Material.Metal, Enum.PartType.Cylinder)
	elseif reward.Kind == "Void" then
		model.Name = "VoidDisplay"
		local shell = part("VoidShell", Vector3.new(1.5, 1.5, 1.5), VOID_SHELL, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		shell.Transparency = 0.25
		part("VoidCore", Vector3.new(0.7, 0.7, 0.7), VOID_CORE, Enum.Material.Neon, Enum.PartType.Ball)
	else
		model:Destroy()
		return nil
	end
	model.WorldPivot = CFrame.new()
	return model
end

return Display
