-- Adds solid shapes for the small details of the city map (ledges, steps, rails) from a saved list.
local Data = require(script.Parent.CityDetailData)
local Glass = require(script.Parent.BreakableGlass)
local Details = {}

-- Turns one saved row of numbers into a position and rotation.
function Details.Frame(row)
	local cf = row[3]
	return CFrame.fromMatrix(Vector3.new(cf[1], cf[2], cf[3]), Vector3.new(cf[4], cf[7], cf[10]),
		Vector3.new(cf[5], cf[8], cf[11]), Vector3.new(cf[6], cf[9], cf[12]))
end

-- Creates the detail collision parts, if they have not been made already.
function Details.Prepare(model, transform, scale)
	local existing = model:FindFirstChild("CityDetailCollision")
	if existing and existing:GetAttribute("Version") == 3 then return end
	if existing then existing:Destroy() end
	local folder = Instance.new("Folder"); folder.Name, folder.Parent = "CityDetailCollision", model
	folder:SetAttribute("Version", 3)
	for _, row in Data.Buildings or {} do
		local part = Instance.new("Part")
		part.Name, part.Size = row[1], Vector3.new(row[2][1], row[2][2], row[2][3]) * scale
		part.CFrame, part.Anchored, part.Transparency = transform(Details.Frame(row)), true, 1
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, true, false, false
		part:SetAttribute("CityCollider", true)
		part:SetAttribute("CityWalkable", row[4] == "Walkable")
		part:SetAttribute("CityTower", true)
		part.Parent = folder
		if row[4] == "ExteriorLight" then
			part.CanCollide, part.CanQuery, part.Transparency = false, false, 0
			part:SetAttribute("CityCollider", nil); part:SetAttribute("CityTower", nil)
			part.Material, part.Color = Enum.Material.Neon, Color3.fromRGB(255, 223, 171)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = part.Color, math.min(60, 30 * scale), 0.8, false
			light.Parent = part
		end
		if row[4] == "Glass" then
			part:SetAttribute("BreakableGlass", true); part:SetAttribute("CityScale", scale)
			Glass.Restore(part)
		end
	end
	for _, row in Data.Frames do
		local frame = Instance.new("Part")
		frame.Name, frame.Size = row[1], Vector3.new(row[2][1], row[2][2], row[2][3]) * scale
		frame.CFrame, frame.Anchored, frame.Transparency = transform(Details.Frame(row)), true, 1
		frame.CanCollide, frame.CanQuery, frame.CanTouch = true, true, false
		frame.Parent = folder
	end
	for _, row in Data.Windows do
		local pane = Instance.new("Part")
		pane.Name, pane.Size = row[1], Vector3.new(row[2][1], row[2][2], row[2][3]) * scale
		pane.CFrame, pane.Anchored, pane.Parent = transform(Details.Frame(row)), true, folder
		pane:SetAttribute("BreakableGlass", true); pane:SetAttribute("CityScale", scale)
		Glass.Restore(pane)
	end
	local ball, row = Instance.new("Part"), Data.WreckingBall
	ball.Name, ball.Shape = "WreckingBallCollision", Enum.PartType.Ball
	ball.Size, ball.CFrame = Vector3.new(row[2][1], row[2][2], row[2][3]) * scale, transform(Details.Frame(row))
	ball.Anchored, ball.Transparency, ball.CanCollide, ball.CanQuery, ball.CanTouch = true, 1, true, true, false
	ball.Parent = folder
end

return Details
