-- The targets at the shooting range: boards, moving practice dummies, and flying targets.
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Config = require(game:GetService("ReplicatedStorage").Shared.ShootingRangeConfig)
local Registry = require(script.Parent.MapRegistry)
local Targets = { States = {}, Buttons = {}, StrafeButtons = {}, Sessions = {}, ButtonTimes = {} }
local random = Random.new()

-- Hides the "start" buttons while someone's flying targets are out, and shows them again after.
function Targets.RefreshButtons()
	local visible = next(Targets.Sessions) == nil
	for button in Targets.Buttons do
		if not button.Parent then Targets.Buttons[button] = nil; continue end
		button.Transparency, button.CanQuery = visible and 0 or 1, visible
		for _, child in button:GetChildren() do if child:IsA("BillboardGui") then child.Enabled = visible end end
	end
end

-- Removes one flying target and tidies up after it.
function Targets.FinishFlight(state)
	local session = Targets.Sessions[state.Owner]
	if session then
		local index = table.find(session, state.Model)
		if index then table.remove(session, index) end
		if #session == 0 then Targets.Sessions[state.Owner] = nil end
	end
	Targets.States[state.Model] = nil
	state.Model:Destroy()
	Targets.RefreshButtons()
end

-- Makes one part of a target.
local function targetPart(model, name, size, cf, color)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow = true, false, false, false
	p.Material, p.Parent = Enum.Material.SmoothPlastic, model
	return p
end

-- Brings a broken target back.
function Targets.Respawn(state)
	if not state.Model.Parent then Targets.States[state.Model] = nil; return end
	if state.Motion then
		state.Motion.StartedAt = Workspace:GetServerTimeNow()
		state.Model:PivotTo(state.Motion.Home)
	end
	if state.Body then state.Body:Destroy() end
	for _, snapshot in state.Parts do
		snapshot.Part.Transparency, snapshot.Part.CanQuery = snapshot.Transparency, true
	end
	for mark in state.Marks do
		if mark.Parent then mark.Transparency = 0 else state.Marks[mark] = nil end
	end
	local body = Instance.new("Humanoid")
	body.RequiresNeck, body.BreakJointsOnDeath = false, false
	body.MaxHealth, body.Health = state.Health, state.Health
	body.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	body.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	body.Parent, state.Body, state.Broken = state.Model, body, false
	state.Model:SetAttribute("TargetActive", true)
	body.Died:Connect(function() Targets.Break(state) end)
end

-- Makes a target slide back and forth along a line.
function Targets.SetMotion(state, axis, distance, period, phase)
	state.Motion = { Home = state.Home or state.Model:GetPivot(), Axis = axis.Unit, Distance = distance, Period = period, Phase = phase or 0, StartedAt = Workspace:GetServerTimeNow() }
	state.Model:SetAttribute("MovingTarget", true)
end

-- How far along its line a moving target is at this moment.
function Targets.MotionOffset(motion, now)
	local elapsed = math.max(0, now - motion.StartedAt)
	return motion.Axis * (math.sin(elapsed * math.pi * 2 / motion.Period + (motion.Phase or 0)) * motion.Distance * math.min(1, elapsed / 0.3))
end

-- A player shot the "strafe" button: starts or stops that lane's dummy moving side to side.
function Targets.ToggleStrafe(player, part, now)
	local button = Targets.StrafeButtons[part]
	local station = button and (button.Station or button)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not station or not part.Parent or not root or player:GetAttribute("InShootingRange") ~= true
		or player:GetAttribute("InRound") == true or now < (station.NextToggle or 0) then return false end
	local relative = station.Frame:PointToObjectSpace(root.Position)
	if relative.Y < 0 or relative.Y > math.max(8, 10 * station.Scale)
		or Vector2.new(relative.X, relative.Z).Magnitude > Config.New.SourceRadius * station.Scale then return false end
	station.NextToggle, station.Active = now + Config.New.ButtonCooldown, not button.Reset and not station.Active
	for model, state in Targets.States do
		if model:IsDescendantOf(station.Model) and state.StrafePattern then
			if station.Active then
				local pattern = state.StrafePattern
				Targets.SetMotion(state, state.Home.RightVector, pattern.Distance * station.Scale, pattern.Period, pattern.Phase)
			elseif state.Motion then
				model:PivotTo(state.Motion.Home)
				state.Motion = nil
				model:SetAttribute("MovingTarget", false)
			end
			if button.Reset then
				model:PivotTo(state.Home)
				for mark in state.Marks do mark:Destroy() end
				table.clear(state.Marks)
				Targets.Respawn(state)
			end
		end
	end
	station.Button.Color = station.Active and Color3.fromRGB(50, 229, 170) or Color3.fromRGB(245, 190, 70)
	station.Label.Text = "BOT STRAFE / " .. (station.Active and "ON" or "OFF")
	return true
end

-- Runs many times a second. Moves targets, flies the flying ones, and brings back broken ones.
function Targets.Update(now)
	if now < (Targets.NextMotionAt or 0) then return end
	Targets.NextMotionAt = now + Config.MotionRate
	for model, state in Targets.States do
		if not model.Parent then Targets.States[model] = nil; continue end
		if state.Flight then
			local flight, owner = state.Flight, state.Owner
			local root = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
			local body = owner.Character and owner.Character:FindFirstChildOfClass("Humanoid")
			if not owner.Parent or owner:GetAttribute("InShootingRange") ~= true or owner:GetAttribute("InRound") == true
				or not root or not body or body.Health <= 0 or now >= flight.ExpiresAt then
				Targets.FinishFlight(state); continue
			end
			if state.Broken then continue end
			if now >= flight.NextGoal then
				local angle, radius = random:NextNumber(0, math.pi * 2), random:NextNumber(8, Config.New.FlightRadius)
				flight.Goal = flight.Frame:PointToWorldSpace(Vector3.new(math.cos(angle) * radius,
					random:NextNumber(Config.New.FlightMinHeight, Config.New.FlightMaxHeight), math.sin(angle) * radius) * flight.Scale)
				flight.NextGoal = now + random:NextNumber(0.5, 1.4)
			end
			local current = model:GetPivot().Position
			local difference = flight.Goal - current
			local step = math.min(difference.Magnitude, Config.New.FlightSpeed * flight.Scale * math.min(now - flight.LastAt, 0.1))
			local position = difference.Magnitude > 0.001 and current + difference.Unit * step or current
			flight.LastAt = now
			local head = owner.Character:FindFirstChild("Head") or root
			if (head.Position - position).Magnitude > 0.01 then model:PivotTo(CFrame.lookAt(position, head.Position)) end
			continue
		end
		if state.Motion and not state.Broken then
			-- Move the whole target together, so its hit areas, health label and bullet marks all follow.
			model:PivotTo(state.Motion.Home + Targets.MotionOffset(state.Motion, now))
		end
	end
end

-- A target ran out of health: hide it, then bring it back after a short wait.
function Targets.Break(state)
	if state.Broken then return end
	if state.Flight then state.Broken = true; Targets.FinishFlight(state); return end
	state.Broken = true
	state.Model:SetAttribute("TargetActive", false)
	for _, snapshot in state.Parts do
		snapshot.Part.Transparency, snapshot.Part.CanQuery = 1, false
	end
	for mark in state.Marks do if mark.Parent then mark.Transparency = 1 end end
	local source = state.Parts[1].Part
	for index = 1, 4 do
		local shard = targetPart(state.Model.Parent, "TargetFragment", Vector3.new(0.35, 0.45, 0.12), source.CFrame, source.Color)
		shard.CanQuery = false
		TweenService:Create(shard, TweenInfo.new(Config.TargetRespawnTime), {
			CFrame = shard.CFrame * CFrame.new((index - 2.5) * 0.8, -2, 0.7) * CFrame.Angles(index, index * 0.4, 0),
			Transparency = 1,
		}):Play()
		Debris:AddItem(shard, Config.TargetRespawnTime)
	end
	local body = state.Body
	task.delay(Config.TargetRespawnTime, function() if state.Broken and state.Body == body then Targets.Respawn(state) end end)
end

-- Adds a target to the list the game keeps track of.
function Targets.Register(model, parts, health, dummy)
	local state = { Model = model, Parts = {}, Marks = {}, Health = health, Dummy = dummy }
	model:SetAttribute("RangeTarget", true)
	for _, p in parts do
		p.CanCollide, p.CanTouch = false, false
		table.insert(state.Parts, { Part = p, Transparency = p.Transparency })
	end
	Targets.States[model] = state
	Targets.Respawn(state)
	return state
end

-- Leaves a bullet mark where a shot hit a target.
function Targets.MarkHit(model, result)
	local state = Targets.States[model]
	if not state or state.Broken or not result.Position or not result.Normal then return end
	local count = 0
	for mark in state.Marks do if mark.Parent then count += 1 else state.Marks[mark] = nil end end
	if count >= 128 then return end
	local mark = targetPart(model, "BulletMark", Vector3.one * 0.12,
		CFrame.new(result.Position + result.Normal * 0.015), Color3.fromRGB(17, 20, 20))
	mark.Shape, mark.CanQuery = Enum.PartType.Ball, false
	state.Marks[mark] = true
	task.delay(Config.BulletMarkLifetime, function() state.Marks[mark] = nil; mark:Destroy() end)
end

-- Builds one practice dummy shaped like a player.
local function bot(parent, cf, group, index)
    local model = Instance.new("Model"); model.Name, model.Parent = group .. "TrainingBot" .. index, parent
    model:SetAttribute("PracticeDistanceBand", group)
    local parts = {
        targetPart(model, "Torso", Vector3.new(2, 2, 1), cf, Color3.fromRGB(101, 120, 120)),
        targetPart(model, "Head", Vector3.new(1.5, 1.5, 1.5), cf * CFrame.new(0, 1.75, 0), Color3.fromRGB(169, 182, 174)),
    }
    for _, side in { -1, 1 } do
        table.insert(parts, targetPart(model, "Arm", Vector3.new(0.8, 2, 0.8), cf * CFrame.new(side * 1.4, 0, 0), Color3.fromRGB(113, 131, 128)))
        table.insert(parts, targetPart(model, "Leg", Vector3.new(0.9, 2, 0.9), cf * CFrame.new(side * 0.55, -2, 0), Color3.fromRGB(65, 79, 79)))
    end
    local root = targetPart(model, "HumanoidRootPart", Vector3.one, cf, Color3.new())
    root.Transparency, root.CanQuery, model.PrimaryPart = 1, false, root
    return Targets.Register(model, parts, Config.DummyHealth, true)
end

-- Builds every target for the range.
function Targets.Build(rangeModel, layout, parent)
	if layout.New then Targets.BuildNew(rangeModel, layout); return end
	local all = rangeModel:GetDescendants()
	local named = {}
	for _, p in all do if p:IsA("BasePart") then named[Registry.Name(p.Name)] = p end end
	for name, p in named do
		local base = name:match("^(.*Target.*)_Body$")
		if not base and not name:match("^TrackingWallTarget_%d+_%d+$") and not name:match("^TrackingHangingTarget_%d+$") then continue end
		local model = Instance.new("Model")
		model.Name, model.Parent = (base or name) .. "Interactive", rangeModel
		local parts = { p }; p.Parent = model
		local aim = base and named[base .. "_Aim"]
		if aim then aim.Parent = model; aim:SetAttribute("RangeHeadshot", true); table.insert(parts, aim) end
		local root = targetPart(model, "HumanoidRootPart", Vector3.one, p.CFrame, p.Color)
		root.Transparency, root.CanQuery, model.PrimaryPart = 1, false, root
        local head = targetPart(model, "Head", Vector3.one * 0.2, p.CFrame, p.Color)
        head.Transparency, head.CanQuery = 1, false
		local state = Targets.Register(model, parts, Config.TargetHealth, false)
		model:SetAttribute("AuthoredRangeTarget", true)
		local index = tonumber((base or name):match("(%d+)$")) or 0
		if index % 2 == 1 then
			Targets.SetMotion(state, layout.Frame.RightVector, Config.TargetMotionDistance * layout.Width, Config.MotionPeriod + index % 3)
		end
	end
    -- Dummies are always built from the floor layout. They do not depend on the imported model
    -- having target shapes with the right names.
    local practice = Instance.new("Folder")
    practice.Name, practice.Parent = "PracticeTargets", rangeModel
    local boardOffset = math.max(Config.MinimumBoardOffset, Config.PracticeBoardOffset * layout.Width)
    local motionDistance = Config.BotMotionDistance * layout.Width
    local halfWidth = Config.SourceWidth / 2 * layout.Width
    -- Leave room at both walls for each dummy, its board, and its full side-to-side movement.
    local spacing = math.min(math.max(Config.MinimumLaneSpacing, Config.PracticeLaneSpacing * layout.Width),
        math.max(1, (halfWidth - Config.PracticeEdgeMargin - boardOffset - motionDistance - 2) / (2.5 + 1 / 3)))
    local usableDepth = (Config.SourceDepth / 2 + Config.DisplayLocalZ) * layout.Depth - Config.PracticeEdgeMargin
    for groupIndex, group in Config.PracticeBands do
        for index = 1, 6 do
            local x = (index - 3.5) * spacing + (groupIndex - 2) * spacing / 3
            local distance = usableDepth * group.DepthFraction
            local position = layout.Frame:PointToWorldSpace(Vector3.new(x, 0, Config.DisplayLocalZ * layout.Depth - distance))
            local params = RaycastParams.new()
            params.FilterType, params.FilterDescendantsInstances, params.RespectCanCollide = Enum.RaycastFilterType.Include, {rangeModel}, true
            local hit = Workspace:Raycast(position + Vector3.yAxis * 12, -Vector3.yAxis * 100, params)
            position = Vector3.new(position.X, (hit and hit.Position and hit.Position.Y or layout.Frame.Position.Y) + 3, position.Z)
            local cf = CFrame.lookAt(position, position - layout.Frame.LookVector)
            local state = bot(practice, cf, group.Name, index)
            if index % 2 == 0 then Targets.SetMotion(state, layout.Frame.RightVector, motionDistance, Config.MotionPeriod + index % 3) end
            local board = Instance.new("Model")
            board.Name, board.Parent = group.Name .. "PracticeBoard" .. index, practice
            board:SetAttribute("GeneratedRangeTarget", true)
            local boardFrame = cf + layout.Frame.RightVector * boardOffset
            local body = targetPart(board, "HumanoidRootPart", Vector3.new(2.3, 3.4, 0.25), boardFrame, Color3.fromRGB(155, 173, 175))
            local aim = targetPart(board, "Head", Vector3.new(1.2, 1.2, 0.08), boardFrame * CFrame.new(0, 0.65, -0.18), Color3.fromRGB(60, 191, 159))
            aim:SetAttribute("RangeHeadshot", true)
            board.PrimaryPart = body
            local boardState = Targets.Register(board, {body, aim}, Config.TargetHealth, false)
            if index % 2 == 1 then Targets.SetMotion(boardState, layout.Frame.RightVector, 1.5 * layout.Width, Config.MotionPeriod + index % 3) end
        end
    end
    local bots, boards = 0, 0
    for model, state in Targets.States do
        if model:IsDescendantOf(rangeModel) then if state.Dummy then bots += 1 else boards += 1 end end
    end
    rangeModel:SetAttribute("PracticeBots", bots); rangeModel:SetAttribute("PracticeBoards", boards)
    Workspace:SetAttribute("ShootingRangeBots", bots); Workspace:SetAttribute("ShootingRangeTargets", boards)
    print(string.format("Cache Out range ready: %d bots, %d damageable targets in %s", bots, boards, rangeModel.Name))
end

-- Builds the targets for the newer round range.
function Targets.BuildNew(rangeModel, layout)
	local Geometry = require(game:GetService("ReplicatedStorage").Shared.MapGeometry)
	local practice = Instance.new("Folder")
	practice.Name, practice.Parent = "PracticeTargets", rangeModel
	local bots = 0
	for _, marker in rangeModel:GetDescendants() do
		if not marker:IsA("BasePart") then continue end
		local name = Registry.Name(marker.Name)
		local first = name:match("^L1_Empty_bot_placement_zone")
		local second = name:match("^L2_Long_lane_firing_threshold")
		if not first and not second then continue end
		local _, high = Geometry.Bounds(marker)
		local position = Vector3.new(marker.Position.X, high.Y + 3, marker.Position.Z)
		local localPoint = layout.Frame:PointToObjectSpace(position)
		local direction = first and (localPoint.Z > 0 and -layout.Frame.LookVector or layout.Frame.LookVector)
			or (localPoint.X > 0 and -layout.Frame.RightVector or layout.Frame.RightVector)
		if second then position -= direction * 2 * layout.Scale end
		bots += 1
		local state = bot(practice, CFrame.lookAt(position, position + direction), first and "Floor1" or "Floor2", bots)
		state.Model:SetAttribute("PracticeFloor", first and 1 or 2)
		state.Home = state.Model:GetPivot()
		state.StrafePattern = {Distance = Config.New.BotStrafeDistance * (first and 1 or 0.4) * (0.6 + (bots * 7 % 13) / 30),
			Period = Config.New.BotStrafePeriod * (0.75 + (bots * 11 % 19) / 25), Phase = bots * 2.399963}
	end
	local toggle = targetPart(practice, "BotStrafeButton", Vector3.one * math.max(1.5, 2.4 * layout.Scale),
		layout.Frame * CFrame.new(Config.New.StrafeButtonOffset * layout.Scale), Color3.fromRGB(245, 190, 70))
	toggle.Shape, toggle.Material = Enum.PartType.Ball, Enum.Material.Neon
	toggle:SetAttribute("RangeStrafeButton", true)
	local toggleGui = Instance.new("BillboardGui")
	toggleGui.Size, toggleGui.StudsOffset, toggleGui.MaxDistance, toggleGui.Parent = UDim2.fromOffset(170, 30), Vector3.new(0, 2, 0), 60, toggle
	local toggleLabel = Instance.new("TextLabel")
	toggleLabel.Size, toggleLabel.BackgroundTransparency, toggleLabel.Text = UDim2.fromScale(1, 1), 1, "BOT STRAFE / OFF"
	toggleLabel.Font, toggleLabel.TextSize, toggleLabel.TextColor3, toggleLabel.Parent = Enum.Font.BuilderSansBold, 14, Color3.fromRGB(255, 231, 179), toggleGui
	local station = {Model = rangeModel, Frame = layout.Frame, Scale = layout.Scale, Label = toggleLabel, Button = toggle, Active = false}
	Targets.StrafeButtons[toggle] = station
	local reset = targetPart(practice, "BotResetButton", toggle.Size, toggle.CFrame + layout.Frame.RightVector * (5 * layout.Scale), Color3.fromRGB(115, 176, 230))
	reset.Shape, reset.Material = Enum.PartType.Ball, Enum.Material.Neon
	local resetGui = toggleGui:Clone(); resetGui.Parent = reset
	resetGui:FindFirstChildOfClass("TextLabel").Text = "RESET BOTS / STOP"
	Targets.StrafeButtons[reset] = {Station = station, Reset = true}
	local floor = Registry.FindPart(rangeModel, Config.New.Floor3)
	local _, top = Geometry.Bounds(floor)
	local floorFrame = layout.Frame + Vector3.yAxis * (top.Y - layout.Frame.Position.Y)
	for side = 1, 4 do
		local angle = (side - 1) * math.pi / 2
		local position = floorFrame:PointToWorldSpace(Vector3.new(math.cos(angle) * Config.New.ButtonRadius, 5, math.sin(angle) * Config.New.ButtonRadius) * layout.Scale)
		local button = targetPart(practice, "AirTargetButton" .. side, Vector3.one * math.max(1.5, 2.4 * layout.Scale), CFrame.new(position), Color3.fromRGB(50, 229, 170))
		button.Shape, button.Material = Enum.PartType.Ball, Enum.Material.Neon
		button:SetAttribute("RangeSpawnButton", true)
		Targets.Buttons[button] = {Frame = floorFrame, Scale = layout.Scale, Parent = practice}
		local gui = Instance.new("BillboardGui")
		gui.Size, gui.StudsOffset, gui.MaxDistance, gui.Parent = UDim2.fromOffset(120, 28), Vector3.new(0, 2, 0), 45, button
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency, label.Text = UDim2.fromScale(1, 1), 1, "SHOOT TO START"
		label.Font, label.TextSize, label.TextColor3, label.Parent = Enum.Font.BuilderSansBold, 14, Color3.fromRGB(183, 255, 225), gui
	end
	rangeModel:SetAttribute("PracticeBots", bots)
	Workspace:SetAttribute("ShootingRangeBots", bots)
end

-- A player shot a button. The start button releases a set of flying targets just for them.
function Targets.HitButton(player, part, now)
	if Targets.StrafeButtons[part] then return Targets.ToggleStrafe(player, part, now) end
	local station = Targets.Buttons[part]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local relativeY = root and station and station.Frame:PointToObjectSpace(root.Position).Y
	if not station or not part.Parent or player:GetAttribute("InShootingRange") ~= true or player:GetAttribute("InRound") == true
		or next(Targets.Sessions) ~= nil
		or not root or relativeY < 0 or relativeY > math.max(5, 6 * station.Scale)
		or now < (Targets.ButtonTimes[player] or 0) then return false end
	Targets.ButtonTimes[player] = now + Config.New.ButtonCooldown
	local previous = Targets.Sessions[player]
	if previous then for _, model in previous do Targets.States[model] = nil; model:Destroy() end end
	local session = {}
	Targets.Sessions[player] = session
	for index = 1, Config.New.TargetsPerPlayer do
		local model = Instance.new("Model")
		model.Name, model.Parent = "AirTarget" .. index, station.Parent
		model:SetAttribute("RangeTargetOwner", player.UserId)
		local angle = (index - 1) / Config.New.TargetsPerPlayer * math.pi * 2
		local position = station.Frame:PointToWorldSpace(Vector3.new(math.cos(angle) * 28, 12, math.sin(angle) * 28) * station.Scale)
		local cf = CFrame.lookAt(position, root.Position)
		local size = math.clamp(2.4 * station.Scale, 1.4, 3) * Config.New.TargetSizeMultiplier
		local body = targetPart(model, "HumanoidRootPart", Vector3.new(size, size, 0.24), cf, Color3.fromRGB(57, 176, 244))
		local aim = targetPart(model, "Head", Vector3.new(size * 0.42, size * 0.42, 0.12), cf * CFrame.new(0, 0, -0.18), Color3.fromRGB(255, 208, 72))
		model.PrimaryPart = body
		local state = Targets.Register(model, {body, aim}, Config.New.AirTargetHealth, false)
		state.Owner = player
		state.Flight = {Frame = station.Frame, Scale = station.Scale, NextGoal = 0, LastAt = now, ExpiresAt = now + Config.New.SessionDuration}
		table.insert(session, model)
	end
	Targets.RefreshButtons()
	return true
end

-- Removes a player's flying targets when they leave.
function Targets.RemovePlayer(player)
	for _, model in Targets.Sessions[player] or {} do Targets.States[model] = nil; model:Destroy() end
	Targets.Sessions[player], Targets.ButtonTimes[player] = nil, nil
	Targets.RefreshButtons()
end

-- Leaves a bullet mark on a recoil practice board.
function Targets.MarkBoard(player, result)
	if player:GetAttribute("InShootingRange") ~= true or player:GetAttribute("InRound") == true
		or result.Instance:GetAttribute("RangeRecoilBoard") ~= true or not result.Position or not result.Normal then return end
	local board = result.Instance
	local count = 0
	for _, child in board:GetChildren() do if child.Name == "PracticeImpact" then count += 1 end end
	if count >= 128 then return end
	local mark = targetPart(board, "PracticeImpact", Vector3.one * 0.16,
		CFrame.new(result.Position + result.Normal * 0.025), Color3.fromRGB(240, 70, 85))
	mark.Shape, mark.CanQuery = Enum.PartType.Ball, false
	Debris:AddItem(mark, Config.BulletMarkLifetime)
end

return Targets
