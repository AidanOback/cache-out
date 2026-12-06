-- Makes the shooting range solid: its floors, stairs and walls.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.RangeCollisionConfig)
local Registry = require(script.Parent.MapRegistry)
local Collision = {}

-- Builds a solid triangle. Roblox has no triangle part, so it is made from two wedge parts side by side.
function Collision.Triangle(parent, a, b, c, thickness)
	local ab, ac, bc = b-a, c-a, c-b
	if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then c, a = a, c
	elseif ac:Dot(ac) > bc:Dot(bc) then a, b = b, a end
	ab, ac, bc = b-a, c-a, c-b
	local normal = ac:Cross(ab)
	if normal.Magnitude < 0.00001 then return end
	local right, back = normal.Unit, bc.Unit
	local up = back:Cross(right).Unit
	local height = math.abs(ab:Dot(up))
	for _, entry in {{(a+b)/2, right, up, back, math.abs(ab:Dot(back))}, {(a+c)/2, -right, up, -back, math.abs(ac:Dot(back))}} do
		if entry[5] < 0.0001 or height < 0.0001 then continue end
		local wedge = Instance.new("WedgePart")
		wedge.Name, wedge.Size = "SurfaceCollision", Vector3.new(thickness, height, entry[5])
		-- The thin wedge goes just under the floor, so it does not lift the surface players walk on.
		local offset = math.abs(right.Y) > 0.99 and -Vector3.yAxis * thickness/2 or Vector3.zero
		wedge.CFrame = CFrame.fromMatrix(entry[1] + offset, entry[2], entry[3], entry[4])
		wedge.Anchored, wedge.Transparency, wedge.CanCollide, wedge.CanQuery, wedge.CanTouch = true, 1, true, true, false
		wedge.Parent = parent
	end
end

-- Sets which parts of the range are solid and which are for looks only.
function Collision.Apply(model, layout)
	local wide = model.Name:find("WideStairs") ~= nil
	for _, part in model:GetDescendants() do if part.Name:lower():find("wide_step") then wide = true; break end end
	require(script.Parent.RailCollision).Build(model, wide and "Wide" or "Earlier", function(cf)
		return layout.Frame * CFrame.fromMatrix(cf.Position * layout.Scale, cf.RightVector, cf.UpVector, -cf.LookVector)
	end, layout.Scale)
	local folder = model:FindFirstChild("RangeSurfaceCollision")
	if folder then return end
	local surfaces = Config[wide and "Wide" or "Earlier"]
	folder = Instance.new("Folder"); folder.Name, folder.Parent = "RangeSurfaceCollision", model
	local applied = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local name, lower = Registry.Name(part.Name), part.Name:lower()
		if surfaces[name] then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			if not applied[name] then
				applied[name] = true
				for _, tri in surfaces[name] do
					local points = {}
					for index = 1, 9, 3 do points[#points+1] = layout.Frame:PointToWorldSpace(Vector3.new(tri[index], tri[index+1], tri[index+2]) * layout.Scale) end
					Collision.Triangle(folder, points[1], points[2], points[3], 0.12 * layout.Scale)
				end
			end
		elseif name == "Shell_Unified_structural_frame" or lower:find("railing") or lower:find("handrail") or lower:find("fascia") or lower:find("underslung") then
			-- Decorative frames joined into one piece can end up blocking both doorways,
			-- so they are made walk-through. The separate wall panels stay solid.
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
	model:SetAttribute("RangeCollisionRepaired", true)
end
return Collision
