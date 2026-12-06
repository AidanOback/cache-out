-- Builds the bodies that bots walk around in. Normally that is a blocky body copied from a
-- ready-made one. If that could not be made, a simple figure made of blocks is used instead.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.BotConfig)
local ItemConfig = require(Shared.ItemConfig)
local WeaponModels = require(Shared.WeaponModels)
local Rig = {}

-- Roblox's standard idle and run animations.
local IDLE_ANIMATION, RUN_ANIMATION = "rbxassetid://507766388", "rbxassetid://507767714"
local SKIN_PARTS = { Head = true, LeftHand = true, RightHand = true }
local ACCENT_PARTS = { UpperTorso = true }

-- Makes the ready-made body. This can take a moment, so it is called once at startup in the background.
function Rig.Prepare()
	if Rig.Template or Rig.Preparing then return end
	Rig.Preparing = true
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	Rig.Preparing = false
	if ok and model and model:FindFirstChild("HumanoidRootPart") and model:FindFirstChildOfClass("Humanoid") then
		for _, child in model:GetDescendants() do
			if child:IsA("LuaSourceContainer") or child:IsA("BodyColors") then child:Destroy() end
		end
		Rig.Template = model
	else
		warn("Cache Out bots will use block bodies: the R15 template could not be created (" .. tostring(model) .. ").")
	end
end

-- The backup body: a head, torso, arms and legs made of plain blocks stuck together.
local function blockRig()
	local model = Instance.new("Model")
	-- Makes one block of the backup body.
	local function part(name, size, offset, collide)
		local piece = Instance.new("Part")
		piece.Name, piece.Size, piece.CFrame = name, size, CFrame.new(offset)
		piece.Anchored, piece.CanCollide, piece.CanTouch = false, collide, false
		piece.TopSurface, piece.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		piece.Material, piece.Parent = Enum.Material.SmoothPlastic, model
		return piece
	end
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, false)
	root.Transparency, root.CanQuery = 1, false
	part("UpperTorso", Vector3.new(2, 2, 1), Vector3.zero, true)
	part("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0), true)
	part("LeftUpperArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), false)
	part("RightUpperArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), false)
	part("LeftUpperLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), false)
	part("RightUpperLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), false)
	for _, piece in model:GetChildren() do
		if piece ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = root, piece, piece
		end
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType, humanoid.HipHeight = Enum.HumanoidRigType.R15, 2
	humanoid.RequiresNeck, humanoid.BreakJointsOnDeath = false, false
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

-- Returns a new bot body that is not in the world yet. `palette` is one colour set from BotConfig.Palettes.
function Rig.Build(name, palette)
	local model = Rig.Template and Rig.Template:Clone() or blockRig()
	model.Name = name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayName = name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local legs = palette.Body:Lerp(Color3.new(0, 0, 0), 0.35)
	for _, piece in model:GetDescendants() do
		if not piece:IsA("BasePart") or piece.Name == "HumanoidRootPart" then continue end
		piece.Color = SKIN_PARTS[piece.Name] and Config.SkinColor or ACCENT_PARTS[piece.Name] and palette.Accent
			or (piece.Name:find("Leg") or piece.Name:find("Foot")) and legs or palette.Body
	end
	return model
end

-- Puts a copy of the gun in the bot's hands. It is for looks only: it never blocks movement or shots.
function Rig.Arm(model, weaponId)
	local visual = WeaponModels.Build(weaponId, false)
	local definition = ItemConfig.Items[weaponId]
	if not visual or not definition then return nil end
	local hand = model:FindFirstChild("RightHand")
	local upperArm = hand and model:FindFirstChild("RightUpperArm")
	local shoulder = upperArm and upperArm:FindFirstChild("RightShoulder")
	-- Raise the right arm so the hand, and the gun in it, point forward. Newer Roblox bodies do not
	-- let scripts move their joints. Those bots carry the gun in front of the chest instead.
	-- The arm is only raised once, even when the bot later swaps to another gun.
	local raised = model:GetAttribute("ArmRaised") == true
	if not raised and shoulder ~= nil and shoulder:IsA("Motor6D") then
		raised = pcall(function() shoulder.C0 *= CFrame.Angles(math.rad(90), 0, 0) end)
		model:SetAttribute("ArmRaised", raised)
	end
	local mount, grip
	if raised then
		mount, grip = hand, CFrame.new(0, -0.25, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	else
		mount, grip = model:FindFirstChild("UpperTorso") or model.PrimaryPart, CFrame.new(0.9, 0.1, -1.2)
	end
	local _, size = visual:GetBoundingBox()
	local scale = definition.GroundSize.X / math.max(size.X, size.Z, 0.01)
	for _, piece in visual:GetDescendants() do
		if not piece:IsA("BasePart") then continue end
		local frame = piece.CFrame
		piece.Size *= scale
		piece.CFrame = mount.CFrame * grip * (CFrame.new(frame.Position * scale) * (frame - frame.Position))
		piece.Anchored, piece.Massless = false, true
		piece.CanCollide, piece.CanTouch, piece.CanQuery = false, false, false
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = mount, piece, piece
	end
	visual.Name = "BotWeapon"
	visual.Parent = model
	return visual
end

-- Plays the standing and running animations. The server plays them so every player sees them.
function Rig.Animate(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or not model:FindFirstChild("LowerTorso") then return end
	local ok = pcall(function()
		local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = humanoid
		-- Loads one animation so it is ready to play.
		local function track(id)
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			return animator:LoadAnimation(animation)
		end
		local idle, run = track(IDLE_ANIMATION), track(RUN_ANIMATION)
		idle:Play()
		humanoid.Running:Connect(function(speed)
			if speed > 0.75 then
				if not run.IsPlaying then run:Play(0.15) end
				run:AdjustSpeed(speed / 16)
			elseif run.IsPlaying then
				run:Stop(0.15)
			end
		end)
	end)
	if not ok then warn("Cache Out bot animations could not be loaded; the bot will move without them.") end
end

return Rig
