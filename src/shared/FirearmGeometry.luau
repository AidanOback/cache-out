-- Builds the look of every gun out of basic Roblox parts. This is appearance only;
-- damage and other gun numbers live in WeaponConfig.
-- The gun points along -Z, and the sights stay centred on X = 0 so aiming lines up.
local Sights = require(script.Parent.WeaponSightConfig)
local Geometry = {}

-- Builds the gun with the given id inside `model`. `block` and `tube` make one part each.
function Geometry.Build(model, id, block, tube)
	-- Makes a box-shaped part from plain numbers: size, position, colour and tilt.
	local function box(name, x, y, z, px, py, pz, finish, angle)
		return block(name, Vector3.new(x, y, z), CFrame.new(px, py, pz) * CFrame.Angles(math.rad(angle or 0), 0, 0),
			finish or "Dark", finish == "Wood" and Enum.Material.Wood or Enum.Material.Metal)
	end
	-- Makes a body section with slanted top edges so it does not look like a plain brick.
	local function bevel(name, width, height, length, y, z, finish)
		-- The slanted shoulders catch the light, so the gun has shape without extra decoration.
		box(name, width, height * 0.72, length, 0, y - height * 0.14, z, finish)
		box(name .. "Crown", width * 0.7, height * 0.28, length, 0, y + height * 0.36, z, finish)
		for _, side in { -1, 1 } do
			block(name .. "Bevel", Vector3.new(width * 0.21, height * 0.28, length),
				CFrame.new(side * width * 0.35, y + height * 0.24, z) * CFrame.Angles(0, 0, side * math.rad(35)), finish)
		end
	end
	-- Makes the hand grip.
	local function grip(z, width, height, finish)
		box("GripTang", width * 0.9, 0.19, 0.25, 0, -0.19, z - 0.06, finish or "Dark", -14)
		box("PistolGrip", width, height, 0.3, 0, -0.24 - height / 2, z, finish or "Dark", -14)
		box("GripHeel", width + 0.025, 0.055, 0.32, 0, -0.24 - height, z + 0.07, "Dark", -14)
	end
	-- Makes the trigger and the guard around it.
	local function trigger(z, finish)
		box("TriggerGuardBottom", 0.085, 0.045, 0.34, 0, -0.45, z, finish)
		box("TriggerGuardFront", 0.085, 0.24, 0.045, 0, -0.33, z - 0.17, finish, -12)
		box("Trigger", 0.045, 0.14, 0.04, 0, -0.29, z + 0.035, "Metal", -18)
	end
	-- Makes the magazine. `curved` gives it the banana shape.
	local function magazine(z, width, depth, curved, height)
		height = height or 0.66
		if curved then
			for index = 0, 11 do
				local t = index / 11
				local cf = CFrame.new(0, -0.2 - (index + 0.5) * height / 12, z - t * t * 0.2)
					* CFrame.Angles(math.rad(4 + t * 27), 0, 0)
				block("MagazineSegment" .. index, Vector3.new(width, height / 12 + 0.065, depth), cf, "Dark")
			end
		else
			box("Magazine", width, height, depth, 0, -0.25 - height / 2, z, "Dark", 4)
			box("MagazineBase", width + 0.03, 0.045, depth + 0.025, 0, -0.25 - height, z - 0.03, "Metal", 4)
		end
	end
	-- Makes the shoulder stock. `skeleton` makes a thin open frame instead of a solid one.
	local function stock(z, length, finish, skeleton)
		if skeleton then
			for _, side in { -1, 1 } do box("StockRod", 0.045, 0.055, length, side * 0.12, 0, z, "Metal") end
		else
			bevel("Stock", 0.31, 0.38, length, -0.13, z, finish)
		end
		box("Buttpad", 0.34, 0.48, 0.07, 0, -0.15, z + length / 2, "Dark")
	end
	local sight = Sights[id]
	local muzzle, rear, front = -1.8, 0.4, -1.65
	local pistol = id == "Pistol" or id == "Deagle"
	if pistol then
		local heavy = id == "Deagle"
		local width, length = heavy and 0.36 or 0.29, heavy and 1.52 or 1.16
		local finish = heavy and "Silver" or "Dark"
		muzzle, rear = -length * 0.66, length * 0.34 - 0.06
		front = muzzle + 0.075
		box("Receiver", width * 0.94, 0.21, length * 0.83, 0, -0.08, -length * 0.06, finish)
		bevel("UpperSlide", width, heavy and 0.3 or 0.23, length, 0.16, -length * 0.16, finish)
		grip(length * 0.29, heavy and 0.31 or 0.27, heavy and 0.7 or 0.59)
		trigger(-0.04, heavy and "Silver" or "Dark")
		if heavy then
			bevel("FixedBarrel", 0.29, 0.23, 0.63, 0.21, muzzle + 0.31, "Silver")
			box("BarrelRib", 0.17, 0.035, 0.64, 0, 0.343, muzzle + 0.32, "Steel")
			box("Hammer", 0.12, 0.16, 0.09, 0, 0.12, rear + 0.13, "Metal", -25)
			for _, side in { -1, 1 } do
				box("SafetyLever", 0.035, 0.055, 0.16, side * 0.195, 0.15, rear - 0.03, "Metal", -12)
				box("GripPanel", 0.02, 0.52, 0.27, side * 0.166, -0.58, length * 0.29 + 0.02, "Dark", -14)
			end
		else
			box("AccessoryRail", 0.23, 0.045, 0.32, 0, -0.2, -0.34, "Dark")
			box("SlideStop", 0.025, 0.055, 0.1, -0.156, -0.02, 0.18, "Metal")
		end
		box("EjectionPort", 0.012, 0.11, 0.23, width / 2 + 0.004, 0.15, -0.05, "Metal")
		for index = 1, heavy and 7 or 5 do
			for _, side in { -1, 1 } do box("SlideSerration", 0.01, 0.14, 0.013, side * (width / 2 + 0.005), 0.12, rear - index * 0.034, "Metal", 9) end
		end
		tube("BarrelCrown", heavy and 0.095 or 0.075, 0.018, Vector3.new(0, 0.14, muzzle - 0.01), "Steel")
		tube("Bore", heavy and 0.063 or 0.045, 0.02, Vector3.new(0, 0.14, muzzle - 0.025), "Dark")
	elseif id == "HeavyAR" then
		muzzle, rear, front = -2.05, -0.28, -1.87
		box("Receiver", 0.32, 0.32, 1.1, 0, -0.02, 0.12, "Metal")
		bevel("UpperSlide", 0.31, 0.16, 0.95, 0.21, 0.17, "Metal")
		bevel("LowerHandguard", 0.37, 0.25, 0.65, -0.015, -0.8, "Wood")
		bevel("UpperHandguard", 0.25, 0.14, 0.52, 0.22, -0.79, "Wood")
		tube("GasTube", 0.066, 0.5, Vector3.new(0, 0.2, -1.26), "Metal")
		box("GasBlock", 0.14, 0.23, 0.12, 0, 0.15, -1.5, "Metal", -18)
		grip(0.5, 0.24, 0.51, "Wood"); trigger(0.22); magazine(-0.22, 0.25, 0.4, true, 0.84)
		stock(1.03, 0.74, "Wood")
		box("SafetySelector", 0.024, 0.055, 0.48, 0.175, 0.015, 0.24, "Steel", -9)
		box("ChargingHandle", 0.16, 0.055, 0.065, 0.22, 0.16, -0.13, "Metal")
		for _, z in { -0.32, 0.39, 0.53 } do box("ReceiverRivet", 0.335, 0.035, 0.035, 0, -0.075, z, "Steel") end
	elseif id == "BalancedAR" then
		muzzle, front = -2.05, -1.6
		box("Receiver", 0.3, 0.3, 0.97, 0, 0, 0.12, "Metal")
		bevel("UpperSlide", 0.3, 0.15, 1, 0.21, 0.1, "Metal")
		bevel("Handguard", 0.33, 0.32, 0.93, 0.035, -0.89, "Dark")
		grip(0.46, 0.23, 0.52); trigger(0.18); magazine(-0.2, 0.24, 0.34, true, 0.6)
		tube("BufferTube", 0.09, 0.46, Vector3.new(0, 0.1, 0.8), "Metal")
		stock(1.02, 0.57, "Dark")
		box("CarryHandleBridge", 0.12, 0.06, 0.67, 0, 0.41, 0.04, "Dark")
		for _, z in { -0.27, 0.35 } do box("CarryHandleFoot", 0.12, 0.13, 0.09, 0, 0.34, z, "Dark") end
		box("ForwardAssist", 0.13, 0.09, 0.13, 0.19, 0.15, 0.38, "Metal", -20)
		box("EjectionPort", 0.013, 0.09, 0.29, 0.159, 0.12, 0.06, "Dark")
		for index = 1, 8 do box("HandguardRib", 0.345, 0.34, 0.026, 0, 0.035, -0.43 - index * 0.098, "Metal") end
	elseif id == "FastAR" then
		muzzle, rear, front = -1.62, 0.67, -0.94
		bevel("Receiver", 0.36, 0.36, 1.72, -0.02, 0.05, "Dark")
		box("UpperSlide", 0.24, 0.11, 1.58, 0, 0.23, 0.06, "Metal")
		stock(0.87, 0.43, "Dark")
		grip(-0.39, 0.24, 0.5); trigger(-0.61); magazine(0.49, 0.22, 0.31, false, 0.57)
		box("CarryHandleBridge", 0.21, 0.1, 1.7, 0, 0.43, -0.05, "Dark")
		for _, z in { -0.83, 0.7 } do box("CarryHandlePillar", 0.21, 0.23, 0.11, 0, 0.33, z, "Dark") end
		for _, side in { -1, 1 } do
			box("FoldedBipod", 0.055, 0.08, 0.82, side * 0.22, -0.015, -0.33, "Metal", -5)
			box("EjectionCover", 0.012, 0.14, 0.3, side * 0.185, 0.06, 0.48, "Metal")
		end
	elseif id == "ReliableSMG" then
		muzzle, rear, front = -1.47, 0.45, -1.2
		bevel("Receiver", 0.27, 0.29, 1.13, 0, 0.04, "Metal")
		box("UpperSlide", 0.2, 0.12, 1.06, 0, 0.21, 0.04, "Metal")
		bevel("Handguard", 0.36, 0.31, 0.66, -0.07, -0.79, "Dark")
		tube("ChargingTube", 0.052, 0.64, Vector3.new(0, 0.21, -0.82), "Metal")
		box("ChargingHandle", 0.17, 0.055, 0.075, -0.12, 0.23, -0.97, "Metal")
		grip(0.44, 0.23, 0.49); trigger(0.2); magazine(-0.22, 0.17, 0.25, true, 0.68)
		stock(0.94, 0.63, "Dark")
	elseif id == "CloseSMG" then
		muzzle, rear, front = -1.07, 0.44, -0.62
		box("Receiver", 0.37, 0.34, 1.23, 0, 0.02, 0, "Metal")
		box("UpperSlide", 0.32, 0.07, 1.22, 0, 0.225, 0, "Dark")
		box("TopChargingHandle", 0.16, 0.055, 0.2, 0, 0.29, -0.05, "Metal")
		grip(0.17, 0.27, 0.48); trigger(-0.12); magazine(0.21, 0.2, 0.24, false, 0.94)
		bevel("Foregrip", 0.37, 0.17, 0.35, -0.23, -0.47, "Dark")
		stock(0.94, 0.65, "Metal", true)
		for index = 1, 5 do box("ForegripRib", 0.385, 0.18, 0.022, 0, -0.23, -0.65 + index * 0.058, "Metal") end
	elseif id == "Shotgun" then
		muzzle, rear, front = -2.3, 0.4, -2.2
		bevel("Receiver", 0.32, 0.31, 0.95, 0, 0.08, "Metal")
		box("UpperSlide", 0.24, 0.06, 0.92, 0, 0.19, 0.08, "Metal")
		stock(1.02, 0.82, "Wood")
		box("StockWrist", 0.23, 0.23, 0.43, 0, -0.11, 0.58, "Wood", 16); trigger(0.25)
		tube("MagazineTube", 0.084, 1.48, Vector3.new(0, -0.08, -1.05), "Metal")
		bevel("Pump", 0.36, 0.28, 0.68, -0.07, -1.07, "Wood")
		for index = 1, 9 do box("PumpGroove", 0.365, 0.023, 0.024, 0, -0.21, -1.4 + index * 0.067, "Dark") end
		box("EjectionPort", 0.014, 0.15, 0.34, 0.168, 0.02, 0, "Dark")
	elseif id == "Sniper" then
		muzzle, rear, front = -2.65, 0.615, -2.5
		bevel("Chassis", 0.4, 0.3, 2.05, -0.13, -0.2, "Olive")
		box("Receiver", 0.26, 0.2, 1.16, 0, 0.1, 0.13, "Metal")
		box("UpperSlide", 0.2, 0.09, 1.08, 0, 0.24, 0.13, "Dark")
		grip(0.5, 0.23, 0.42); trigger(0.22); magazine(-0.18, 0.25, 0.36, false, 0.29)
		-- A thumbhole stock: there is a real gap behind the grip.
		box("StockComb", 0.37, 0.19, 0.76, 0, 0, 1.02, "Olive")
		box("StockHeel", 0.37, 0.48, 0.24, 0, -0.18, 1.3, "Olive")
		box("StockLower", 0.29, 0.12, 0.67, 0, -0.42, 0.99, "Olive", 8)
		box("CheekRest", 0.32, 0.1, 0.46, 0, 0.145, 1.08, "Dark")
		box("Buttpad", 0.4, 0.53, 0.08, 0, -0.18, 1.46, "Dark")
		box("BoltHandle", 0.26, 0.055, 0.06, 0.22, 0.13, 0.47, "Steel")
		block("BoltKnob", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0.37, 0.1, 0.47), "Dark", nil, Enum.PartType.Ball)
		for _, z in { -0.25, 0.26 } do
			box("ScopeMount", 0.16, 0.2, 0.1, 0, 0.38, z, "Dark")
			tube("ScopeRing", 0.143, 0.085, Vector3.new(0, sight.Height, z), "Metal")
		end
		tube("ScopeTube", 0.12, 1.12, Vector3.new(0, sight.Height, -0.02), "Dark")
		tube("ObjectiveBell", 0.21, 0.32, Vector3.new(0, sight.Height, -0.65), "Dark")
		tube("Eyepiece", 0.16, 0.2, Vector3.new(0, sight.Height, 0.51), "Dark")
		tube("FrontLens", 0.185, 0.008, Vector3.new(0, sight.Height, -0.814), "Lens")
		box("ElevationTurret", 0.15, 0.14, 0.15, 0, sight.Height + 0.16, 0, "Metal")
		box("WindageTurret", 0.12, 0.14, 0.14, 0.16, sight.Height, 0, "Metal")
	end
	if not pistol then
		tube("Barrel", id == "Sniper" and 0.082 or 0.067, -muzzle - 0.25, Vector3.new(0, 0.12, (muzzle - 0.25) / 2), "Metal")
		tube("Muzzle", id == "Shotgun" and 0.085 or 0.093, 0.12, Vector3.new(0, 0.12, muzzle), "Metal")
		tube("Bore", id == "Shotgun" and 0.066 or 0.045, 0.009, Vector3.new(0, 0.12, muzzle - 0.065), "Dark")
	end
	model:SetAttribute("SightHeight", sight.Height)
	model:SetAttribute("SightRearZ", rear)
	if id == "Sniper" then return end
	local h = sight.Height
	if id == "Shotgun" then
		box("SightRib", 0.06, 0.025, rear - front, 0, h - 0.045, (rear + front) / 2, "Metal")
		for index = 0, 6 do
			box("RibSupport", 0.04, h - 0.245, 0.05, 0, (h - 0.0575 + 0.1875) / 2, front + (rear - front) * index / 6, "Metal")
		end
		block("FrontBead", Vector3.new(0.024, 0.024, 0.045), CFrame.new(0, h - 0.012, front), "Silver", Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		box("BeadMount", 0.04, 0.035, 0.075, 0, h - 0.035, front, "Dark")
		box("MidBead", 0.012, 0.008, 0.012, 0, h - 0.026, (front + rear) / 2, "Silver")
		return
	end
	if sight.Style == "OpenIron" then
		-- A wide open rear sight. Nothing sits above the aiming line, so the view stays clear.
		box("RearSightBase", 0.30, 0.035, 0.16, 0, h - 0.10, rear, "Dark")
		for _, side in { -1, 1 } do
			box("RearIron", 0.035, 0.065, 0.075, side * 0.12, h - 0.0325, rear, "Dark")
			block("FrontGuard", Vector3.new(0.017, 0.09, 0.05),
				CFrame.new(side * 0.085, h - 0.075, front) * CFrame.Angles(0, 0, side * math.rad(-25)), "Dark")
		end
		box("FrontSightBase", 0.11, h - 0.25, 0.095, 0, (h - 0.1 + 0.15) / 2, front, "Metal")
		box("FrontPost", 0.021, 0.09, 0.045, 0, h - 0.045, front, "Dark")
		box("FrontIndex", 0.013, 0.008, 0.006, 0, h - 0.004, front + 0.026, "Silver")
		return
	elseif id == "HeavyAR" then
		-- A low rear sight with a wide, shallow U-shaped notch. Nothing crosses the aiming gap.
		box("TangentLeaf", 0.2, 0.035, 0.32, 0, h - 0.1, rear - 0.1, "Metal")
		box("RearSightBase", 0.25, 0.028, 0.085, 0, h - 0.073, rear, "Dark")
		for _, side in { -1, 1 } do
			box("RearIron", 0.041, 0.058, 0.065, side * 0.085, h - 0.029, rear, "Dark")
			block("FrontGuard", Vector3.new(0.018, 0.1, 0.05),
				CFrame.new(side * 0.078, h - 0.065, front) * CFrame.Angles(0, 0, side * math.rad(-22)), "Dark")
		end
		box("FrontSightBase", 0.105, h - 0.25, 0.09, 0, (h - 0.1 + 0.15) / 2, front, "Metal")
		box("FrontPost", 0.022, 0.1, 0.042, 0, h - 0.05, front, "Dark")
		box("FrontIndex", 0.014, 0.008, 0.006, 0, h - 0.004, front + 0.024, "Metal")
		return
	end
	local gap = id == "Deagle" and 0.063 or 0.052
	box("RearSightBase", 0.28, 0.035, 0.1, 0, h - 0.115, rear, "Dark")
	for _, side in { -1, 1 } do
		box("RearIron", 0.065, 0.095, 0.1, side * (gap + 0.0325), h - 0.0475, rear, "Dark")
		if id == "Pistol" then box("RearIndex", 0.016, 0.012, 0.007, side * (gap + 0.028), h - 0.025, rear + 0.055, "Silver") end
	end
	box("FrontSightBase", 0.13, math.max(0.08, h - 0.23), 0.09, 0, (h + 0.07) / 2, front, "Metal")
	box("FrontPost", 0.03, 0.1, 0.055, 0, h - 0.05, front, "Dark")
	box("FrontIndex", 0.018, 0.012, 0.006, 0, h - 0.006, front + 0.03, pistol and "Silver" or "Metal")

end

return Geometry
