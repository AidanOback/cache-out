-- The small object shown in the player's hand in the lobby in first person.
-- It changes to match the menu button that is highlighted.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Models = require(game:GetService("ReplicatedStorage").Shared.WeaponModels)
local Menu = require(script.Parent.MenuState)
local Held = {}
Held.__index = Held

-- Builds the object for a menu button. Two of the buttons show a real item (the notebook and the pistol).
function Held.Build(index, queued, left)
	if index == 4 or index == 5 then return Models.Build(index == 4 and "Notebook" or "Pistol", true, left) end
	local model = Instance.new("Model")
	model.Name, model.WorldPivot = "LobbyAction" .. index, CFrame.new()
	-- Makes one part of the object.
	local function part(name, size, frame, color, shape)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color, p.Shape = name, size, frame, color, shape or Enum.PartType.Block
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material, p.Parent = Enum.Material.SmoothPlastic, model
		return p
	end
	local cyan, green, gold = Color3.fromRGB(64, 215, 222), Color3.fromRGB(53, 218, 106), Color3.fromRGB(224, 173, 68)
	if index == 1 or index == 2 then
		local color = index == 2 and cyan or queued and Color3.fromRGB(230, 77, 84) or green
		local face = part("ActionButton", Vector3.new(1, 0.76, 0.16), CFrame.new(), color)
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.CanvasSize, gui.LightInfluence, gui.Parent = Enum.NormalId.Back, Vector2.new(220, 160), 0, face
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency, text.Size, text.Font = 1, UDim2.fromScale(1, 1), Enum.Font.BuilderSansBold
		text.Text, text.TextColor3, text.TextScaled, text.Parent = index == 2 and "EVENTS" or queued and "STOP" or utf8.char(0x25B6), Color3.new(1, 1, 1), true, gui
		if index == 2 then
			for x = -1, 1 do for y = -1, 0 do
				part("CalendarSquare", Vector3.new(0.16, 0.09, 0.04), CFrame.new(x * 0.25, y * 0.16 - 0.1, 0.1), Color3.new(1, 1, 1))
			end end
		end
	elseif index == 3 then
		for i, radius in {0.9, 0.63, 0.32} do
			part("TargetRing", Vector3.new(0.055, radius, radius), CFrame.new(0, 0, i * 0.045) * CFrame.Angles(0, math.pi / 2, 0),
				i % 2 == 1 and cyan or Color3.fromRGB(30, 44, 55), Enum.PartType.Cylinder)
		end
	elseif index == 6 then
		for i = 1, 4 do
			part("Coin", Vector3.new(0.1, 0.65, 0.65), CFrame.new((i % 2) * 0.18, (i - 2) * 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2), gold, Enum.PartType.Cylinder)
		end
	elseif index == 7 then
		part("BrushHandle", Vector3.new(0.19, 0.85, 0.18), CFrame.new(0, -0.12, 0), gold)
		part("BrushFerrule", Vector3.new(0.55, 0.23, 0.23), CFrame.new(0, 0.38, 0), cyan)
		part("BrushBristles", Vector3.new(0.52, 0.3, 0.2), CFrame.new(0, 0.62, 0), Color3.fromRGB(222, 98, 187))
	end
	part("Glove", Vector3.new(0.32, 0.32, 0.34), CFrame.new(0, -0.43, 0.1), Color3.fromRGB(57, 65, 72))
	local hand, elbow = Vector3.new(0, -0.48, 0.15), Vector3.new(0.35, -0.9, 1)
	part("Sleeve", Vector3.new(0.33, 0.34, (elbow - hand).Magnitude), CFrame.lookAt((hand + elbow) / 2, hand), Color3.fromRGB(39, 48, 58))
	if left then
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then local pos = p.Position; p.CFrame += Vector3.new(-2 * pos.X, 0, 0) end
		end
	end
	return model
end

-- Shows the object in front of the camera every frame, with a gentle bob.
function Held.new(camera)
	local self = setmetatable({Camera = camera, Index = 1}, Held)
	RunService:BindToRenderStep("CacheOut_LobbyItem", Enum.RenderPriority.Camera.Value + 4, function()
		local player, current = Players.LocalPlayer, Workspace.CurrentCamera
		local hidden = player:GetAttribute("InRound") or player:GetAttribute("InShootingRange") or Menu.Panel() ~= nil
		local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not current or hidden or not body or body.Health <= 0 or camera:GetPerspective() ~= "FirstPerson" then
			if self.Model then self.Model.Parent = nil end; return
		end
		local key = self.Index .. tostring(player:GetAttribute("Queued")) .. tostring(camera:GetLeftHanded())
		if key ~= self.Key then
			if self.Model then self.Model:Destroy() end
			self.Key, self.Model = key, Held.Build(self.Index, player:GetAttribute("Queued") == true, camera:GetLeftHanded())
		end
		local side = camera:GetLeftHanded() and -1 or 1
		self.Model.Parent = current
		self.Model:PivotTo(current.CFrame * CFrame.new(side * 1.05, -0.72 + math.sin(os.clock() * 2.5) * 0.018, -2.2) * CFrame.Angles(0, -side * 0.16, 0))
	end)
	return self
end

return Held
