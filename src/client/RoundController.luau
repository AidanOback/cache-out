-- Everything on screen about the raid itself: the status line, the timer, the minimap and
-- the extraction progress bar. It only shows what the server reports.
local Theme = require(script.Parent.UITheme)
local ResultToast = require(script.Parent.ResultToast)
local Audio = require(script.Parent.GameAudio)
local C = Theme.Colors
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local RoundConfig = require(ReplicatedStorage.Shared.RoundConfig)
local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local ScanSweep = require(ReplicatedStorage.Shared.ScanSweep)

local RoundController = {}
RoundController.__index = RoundController

local MAP_FIELD_OF_VIEW = 48
local MAP_EDGE_RADIUS = 0.46
local MAP_CAMERA_HEIGHT = (RoundConfig.MapWorldSize * 0.5) / math.tan(math.rad(MAP_FIELD_OF_VIEW * 0.5))
local MAP_PART_PROPERTIES = { CFrame = true, Size = true, Color = true, Material = true, Transparency = true, TextureID = true }

-- Makes a simplified copy of one map part to draw on the minimap. Roofs and ceilings are left out.
function RoundController.CopyMapPart(source, layoutOnly)
	if not source:IsA("BasePart") then return nil end
	local name = source.Name:lower()
	if name:find("dome") or name:find("collision") or name:match("^water_") or name:find("roof") or name:find("ceiling") then return nil end
	local clone
	if layoutOnly then
		if source:IsA("MeshPart") or not source.CanCollide or not (name:find("wall") or name:find("floor")) then return nil end
		clone = Instance.new("Part")
		clone.Name, clone.Size, clone.CFrame = source.Name, source.Size, source.CFrame
		clone.Color, clone.Material = Color3.fromRGB(184,169,114), Enum.Material.SmoothPlastic
	else
		if source.Transparency >= .5 then return nil end
		local archivable = source.Archivable
		source.Archivable = true
		clone = source:Clone()
		source.Archivable = archivable
		for _, child in clone:GetChildren() do
			if not child:IsA("DataModelMesh") and not child:IsA("Decal") and not child:IsA("SurfaceAppearance") then child:Destroy() end
		end
	end
	clone.Anchored, clone.CanCollide, clone.CanTouch, clone.CanQuery, clone.LocalTransparencyModifier = true, false, false, false, 0
	return clone
end

-- Makes a dot for the minimap.
local function makeDot(parent, color, size)
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5); dot.BackgroundColor3 = color; dot.BorderSizePixel = 0; dot.Size = UDim2.fromOffset(size, size); dot.Parent = parent
	local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(1, 0); corner.Parent = dot
	return dot
end

-- Creates the raid screens and starts listening to the server.
function RoundController.new(inventoryController)
	local self = setmetatable({}, RoundController)
	self._inventoryController = inventoryController
	self._roundEvent = ReplicatedStorage:WaitForChild("RoundEvent", 10)
	self._radarDots = {}
	self._radarPositions = {}
	self._mapForward = -Vector3.zAxis
	self:_createInterface()
	self._results = ResultToast.new()
	self:_connect()
	return self
end

-- Builds the status line, the timer and the minimap.
function RoundController:_createInterface()
	local gui = Instance.new("ScreenGui")
	gui.Name = "RoundGui"; gui.DisplayOrder = 3; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local status = Instance.new("TextLabel")
	status.AnchorPoint = Vector2.new(0.5, 0); status.BackgroundColor3 = C.Panel; status.BackgroundTransparency = 0.55
	status.Position = UDim2.new(0.5, 0, 0, 88); status.Size = UDim2.new(0.48, 0, 0, 54); status.Font = Enum.Font.BuilderSansBold; status.TextColor3 = Color3.new(1, 1, 1); status.TextSize = 14
	status.TextWrapped = true
	status.TextScaled = true
	local statusSize = Instance.new("UITextSizeConstraint"); statusSize.MinTextSize = 10; statusSize.MaxTextSize = 14; statusSize.Parent = status
	Theme.Surface(status)
	status.Text = "Hit Play to join a raid"; status.Parent = gui; self._status = status

	local timer = Instance.new("TextLabel")
    timer.BackgroundTransparency, timer.Size, timer.Position = 1, UDim2.fromOffset(160, 26), UDim2.new(0.5, -80, 0, 12)
    timer.Font, timer.TextSize, timer.TextColor3, timer.TextStrokeTransparency = Enum.Font.BuilderSansBold, 19, Color3.new(1, 1, 1), 0.4
    timer.Visible, timer.Parent, self._timer = false, gui, timer
	Theme.Surface(timer)
	timer.TextStrokeTransparency = 1
	timer.Position = UDim2.new(0.5, -66, 0, 46)
	timer.Size = UDim2.fromOffset(132, 34)

	local map = Instance.new("Frame")
	map.AnchorPoint = Vector2.new(1, 0); map.BackgroundColor3 = C.Panel; map.BorderSizePixel = 0; map.BackgroundTransparency = 0.05
	map.ClipsDescendants = true; map.Position = UDim2.new(1, -18, 0, 110); map.Size = UDim2.fromOffset(150, 150); map.Visible = false; map.Parent = gui; self._map = map
	local mapCorner = Instance.new("UICorner"); mapCorner.CornerRadius = UDim.new(1, 0); mapCorner.Parent = map
	local mapStroke = Instance.new("UIStroke"); mapStroke.Color = C.Border; mapStroke.Thickness = 2; mapStroke.Parent = map
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundColor3 = C.Background; viewport.BackgroundTransparency = 0.4; viewport.ImageTransparency = 0.12; viewport.BorderSizePixel = 0; viewport.Size = UDim2.fromScale(1, 1); viewport.Parent = map
	viewport.Ambient = Color3.fromRGB(200, 207, 203)
	viewport.LightColor = Color3.fromRGB(235, 235, 224)
	viewport.LightDirection = Vector3.new(-1, -1, -0.5)
	local viewportCorner = Instance.new("UICorner"); viewportCorner.CornerRadius = UDim.new(1, 0); viewportCorner.Parent = viewport
	local world = Instance.new("WorldModel"); world.Parent = viewport
	self._mapCopies = {}
	local mapPartConnections = {}
	self._mapAppearanceConnections = {}
	self._mapCopyCount = 0
	-- Removes a part from the minimap.
	local function removeMapPart(source)
		local partConnection = mapPartConnections[source]
		if partConnection then partConnection:Disconnect(); mapPartConnections[source] = nil end
		local connection = self._mapAppearanceConnections[source]
		if connection then connection:Disconnect(); self._mapAppearanceConnections[source] = nil end
		local clone = self._mapCopies[source]
		if clone then clone:Destroy(); self._mapCopies[source] = nil; self._mapCopyCount -= 1 end
	end
	-- Adds a part to the minimap.
	local function addMapPart(source)
		if self._mapCopies[source] or self._mapCopyCount >= 400 then return end
		local clone = RoundController.CopyMapPart(source, self._layoutMap)
		if not clone then return end
		clone.Parent = world
		self._mapCopies[source] = clone
		self._mapCopyCount += 1
		local layoutOnly = self._layoutMap
		mapPartConnections[source] = source.Changed:Connect(function(property)
			if not MAP_PART_PROPERTIES[property] then return end
			if layoutOnly and property ~= "CFrame" and property ~= "Size" then return end
			clone[property] = source[property]
		end)
		local appearance = source:FindFirstChildOfClass("SurfaceAppearance")
		if appearance and not self._layoutMap then
			self._mapAppearanceConnections[source] = appearance.Changed:Connect(function()
				if not clone.Parent or not appearance.Parent then return end
				local previous = clone:FindFirstChildOfClass("SurfaceAppearance")
				if previous then previous:Destroy() end
				appearance:Clone().Parent = clone
			end)
		end
	end
	task.spawn(function()
		local reference = Workspace:WaitForChild("CacheOutWorld"):WaitForChild("ArenaReference")
		-- Rebuilds the minimap when the map changes.
		local function attach()
			local arena = reference.Value
			if arena == self._mapSource then return end
			if self._mapAdded then self._mapAdded:Disconnect() end
			if self._mapRemoved then self._mapRemoved:Disconnect() end
			for _, connection in mapPartConnections do connection:Disconnect() end
			table.clear(mapPartConnections)
			for _, connection in self._mapAppearanceConnections do connection:Disconnect() end
			table.clear(self._mapAppearanceConnections)
			world:ClearAllChildren(); table.clear(self._mapCopies); self._mapCopyCount = 0
			self._mapSource = arena
			if not arena then return end
			self._layoutMap = arena:GetAttribute("MapPreviewStyle") == "Layout"
			self._mapRemoved = arena.DescendantRemoving:Connect(removeMapPart)
			self._mapAdded = arena.DescendantAdded:Connect(function(source)
				if source:IsA("BasePart") then addMapPart(source)
				elseif source:IsA("SurfaceAppearance") or source:IsA("Decal") then
					local part = source.Parent
					if self._mapCopies[part] then removeMapPart(part); addMapPart(part) end
				end
			end)
			local candidates = {}
			for _, source in arena:GetDescendants() do if source:IsA("BasePart") then table.insert(candidates, source) end end
			table.sort(candidates, function(a,b) return a.Size.X*a.Size.Y*a.Size.Z > b.Size.X*b.Size.Y*b.Size.Z end)
			for _, source in candidates do addMapPart(source) end
		end
		reference:GetPropertyChangedSignal("Value"):Connect(attach)
		attach()
	end)
	local camera = Instance.new("Camera"); camera.CFrame = CFrame.lookAt(Vector3.new(0, 105, 0), Vector3.zero, -Vector3.zAxis); camera.FieldOfView = MAP_FIELD_OF_VIEW; camera.Parent = viewport; viewport.CurrentCamera = camera; self._mapCamera = camera
	self._dotLayer = Instance.new("Frame"); self._dotLayer.BackgroundTransparency = 1; self._dotLayer.ClipsDescendants = true; self._dotLayer.Size = UDim2.fromScale(1, 1); self._dotLayer.ZIndex = 2; self._dotLayer.Parent = map
	local dotLayerCorner = Instance.new("UICorner"); dotLayerCorner.CornerRadius = UDim.new(1, 0); dotLayerCorner.Parent = self._dotLayer
	self._playerDot = makeDot(self._dotLayer, Color3.fromRGB(80, 210, 255), 8)
	self._playerDot.Position = UDim2.fromScale(0.5, 0.5)
	self._objectiveDot = makeDot(self._dotLayer, Color3.fromRGB(255, 222, 85), 9)
	self._exfilDot = makeDot(self._dotLayer, Color3.fromRGB(255, 150, 58), 11)
	self._exfilDot.Visible = false
	local sweep = Instance.new("Frame")
	sweep.AnchorPoint = Vector2.new(0.5, 0.5); sweep.Position = UDim2.fromScale(0.5, 0)
	sweep.Size = UDim2.new(1, 0, 0, 2); sweep.BackgroundColor3 = Color3.fromRGB(101, 215, 162)
	sweep.BorderSizePixel = 0; sweep.ZIndex = 3; sweep.Visible = false; sweep.Parent = self._dotLayer
	self._sweep, self._sweepStarted = sweep, -math.huge

	local progressBack = Instance.new("Frame")
	progressBack.BackgroundTransparency = 0.55; progressBack.AnchorPoint = Vector2.new(0.5, 0); progressBack.BackgroundColor3 = C.Panel; progressBack.Position = UDim2.new(0.5, 0, 0, 140); progressBack.Size = UDim2.new(0.5, 0, 0, 30); progressBack.Visible = false; progressBack.Parent = gui
	local progress = Instance.new("Frame"); progress.BackgroundColor3 = Color3.fromRGB(65, 190, 220); progress.Size = UDim2.fromScale(0, 1); progress.Parent = progressBack
	local text = Instance.new("TextLabel"); text.BackgroundTransparency = 1; text.Font = Enum.Font.BuilderSansBold; text.Size = UDim2.fromScale(1, 1); text.Text = "EXTRACTING"; text.TextColor3 = Color3.new(1, 1, 1); text.TextSize = 13; text.ZIndex = 2; text.Parent = progressBack
	self._progressBack = progressBack; self._progress = progress
	self._progressText = text
	Theme.Surface(progressBack)
	Theme.Corner(progress, 10)
	progress.BorderSizePixel = 0
end

-- Where a position in the world goes on the minimap.
function RoundController:_mapPosition(position, center)
	local offset = ArenaLayout.MapOffset(position, center, self._mapForward, RoundConfig.MapWorldSize, MAP_EDGE_RADIUS)
	return UDim2.fromScale(0.5 + offset.X, 0.5 + offset.Y)
end

-- Listens for raid updates from the server and refreshes the screen.
function RoundController:_connect()
	-- Shows or hides the raid screens as the player enters or leaves a raid.
	local function updateRoundState()
		local inRound = Players.LocalPlayer:GetAttribute("InRound") == true
		if inRound and not self._wasInRound then Audio.Cue("Deploy") end
		self._wasInRound = inRound
		self._map.Visible = inRound
        local endsAt = Workspace:GetAttribute("RaidEndsAt")
        self._timer.Visible = inRound and endsAt ~= nil
        if endsAt then
            local remaining = math.max(0, math.ceil(endsAt - Workspace:GetServerTimeNow()))
            self._timer.Text = string.format("%d:%02d", math.floor(remaining / 60), remaining % 60)
            self._timer.TextColor3 = remaining <= 30 and Color3.fromRGB(255, 110, 100) or Color3.new(1, 1, 1)
        end

        if inRound then
            local carrier = Workspace:GetAttribute("MatchCarrierName") or ""
            if carrier ~= self._lastCarrier then
                self._lastCarrier = carrier
                if carrier ~= "" then
					Audio.Cue("Cache", carrier == Players.LocalPlayer.DisplayName and 1.08 or 0.9)
                    self._captureAlertUntil = os.clock() + 4
                    self._captureAlert = carrier == Players.LocalPlayer.DisplayName and "Cache secured! Reach extraction."
                        or carrier .. " CAPTURED THE ITEM!"
                end
            end
            self._status.Visible = carrier ~= "" and os.clock() < (self._captureAlertUntil or 0)
            self._status.AnchorPoint, self._status.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 88)
            self._status.Size, self._status.Text = UDim2.new(0.5, 0, 0, 42), self._captureAlert or ""
			if Workspace:GetAttribute("RaidClutch") == true then
				self._status.Visible = true
				self._status.Text = Workspace:GetAttribute("RaidClutchCarrier") == Players.LocalPlayer.UserId
					and "CLUTCH! Stay in extraction. Leaving ends the raid."
					or string.format("CLUTCH! Eliminate the carrier to add %d seconds.", RoundConfig.ClutchDeathBonus)
			end
			local startsAt = Workspace:GetAttribute("RaidStartsAt")
			if Players.LocalPlayer:GetAttribute("RaidStartLocked") == true then
				self._status.Visible = true
				self._status.Text = startsAt and ("RAID STARTS IN " .. math.max(1, math.ceil(startsAt - Workspace:GetServerTimeNow()))) or "DEPLOYING"
			end

		else
            self._status.Visible = Players.LocalPlayer:GetAttribute("InShootingRange") ~= true
            self._status.AnchorPoint, self._status.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -238)
            self._status.Size = UDim2.fromOffset(380, 46)
            local phase = Workspace:GetAttribute("RoundPhase")
			local count = Workspace:GetAttribute("QueueCount") or 0
			local position = Players.LocalPlayer:GetAttribute("QueuePosition")
			local queued = Players.LocalPlayer:GetAttribute("Queued") == true
			local own = queued and ("Your position: " .. (position or "…") .. " / Play to leave queue") or "Hit Play or walk onto the queue pad"
			local state = phase == "Voting" and "Choosing the next map" or (phase == "Countdown" or phase == "Deploying" or phase == "Active") and "Raid in progress"
				or Workspace:GetAttribute("ArenaError") and "Maps unavailable; lobby is open"
				or Workspace:GetAttribute("ArenaReady") == false and "Loading maps"
				or phase == "Loading" and "Preparing your gear"
				or queued and Players.LocalPlayer:GetAttribute("QueueFillAt") and string.format("Bots join in %ds",
					math.max(0, math.ceil(Players.LocalPlayer:GetAttribute("QueueFillAt") - Workspace:GetServerTimeNow())))
				or "Waiting for players"
			self._status.Text = string.format("%d queued  /  %s\n%s", count, state, own)
		end
		if not inRound then
			self._lastCarrier = nil
			self._progressBack.Visible = false
			for _, dot in self._radarDots do dot:Destroy() end
			table.clear(self._radarDots)
			table.clear(self._radarPositions)
		end
		if not inRound and os.clock() < (self._noticeUntil or 0) and Workspace:GetAttribute("RoundPhase") ~= "Countdown" then self._status.Text = self._notice end
		if Players.LocalPlayer:GetAttribute("InShootingRange") == true then
			self._status.AnchorPoint, self._status.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 48)
			self._status.Size = UDim2.new(0.48, 0, 0, 48)
			self._status.Text = "Range / Pick a weapon"
		end
	end
	Players.LocalPlayer:GetAttributeChangedSignal("InRound"):Connect(updateRoundState)
	Workspace:GetAttributeChangedSignal("ExfilRevealed"):Connect(updateRoundState)
	updateRoundState()
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= 0.1 then elapsed = 0; updateRoundState() end
	end)
	if self._roundEvent then
		self._roundEvent.OnClientEvent:Connect(function(action, value)
			if action == "RoundState" then
				updateRoundState()
			elseif action == "Notice" then
				self._notice, self._noticeUntil = value, os.clock() + 4
				self._status.Text = value
				task.delay(4, updateRoundState)
			elseif action == "ExfilProgress" then
				self._progressBack.Visible = value > 0; self._progress.Size = UDim2.fromScale(value, 1)
			elseif action == "ExtractionAlert" then
				self._progressBack.Visible = value ~= nil and Players.LocalPlayer:GetAttribute("InRound") == true
				if value then
					local own = value.UserId == Players.LocalPlayer.UserId
					self._progress.Size = UDim2.fromScale(value.Progress, 1)
					self._progress.BackgroundColor3 = own and Color3.fromRGB(76, 204, 152) or Color3.fromRGB(239, 85, 62)
					self._progressText.Text = string.format("%s  •  %.1fs%s", own and "EXTRACTING" or (value.Name .. " IS EXTRACTING"),
						(1 - value.Progress) * (value.Duration or RoundConfig.ExfilDuration), value.Inside and "" or "  /  DECAYING")
				end
			elseif action == "Result" then
				Audio.Cue(value.Won and "Extracted" or "Lost")
				self._results:Show(value)
			elseif action == "RadarPulse" then
				self._sweepStarted = os.clock()
				self._sweepPrevious = -0.001
				for _, dot in self._radarDots do dot:Destroy() end; table.clear(self._radarDots)
				self._radarPositions = value
				for _ in value do local dot = makeDot(self._dotLayer, Color3.fromRGB(235, 55, 55), 10); dot.Visible = false; table.insert(self._radarDots, dot) end
			elseif action == "InventoryState" then self._inventoryController:ApplyState(value) end
		end)
	end
	-- This runs just after the camera updates each frame, so the minimap matches the way the player is facing right now.
	RunService:BindToRenderStep("CacheOut_Minimap", Enum.RenderPriority.Camera.Value + 2, function()
		if not self._map.Visible then return end
		local sweepProgress = (os.clock() - self._sweepStarted) / 0.9
		self._sweep.Visible = sweepProgress >= 0 and sweepProgress <= 1
        self._sweep.Position = UDim2.fromScale(0.5, math.clamp(sweepProgress, 0, 1))
        self._sweep.Size = UDim2.new(ScanSweep.CircleWidth(sweepProgress), 0, 0, 2)
        self._sweep.BackgroundTransparency = 0.25
		local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if not root then return end

		local center = root.Position
		local camera = Workspace.CurrentCamera
		if camera then
			local look = camera.CFrame.LookVector
			local horizontal = Vector3.new(look.X, 0, look.Z)
			if horizontal.Magnitude > 0.001 then self._mapForward = horizontal.Unit end
		end
		local objective = Workspace:GetAttribute("ArenaCenter")
		local exfil = Workspace:GetAttribute("ExfilPosition")
		self._objectiveDot.Visible = objective ~= nil
		self._exfilDot.Visible = exfil ~= nil and Workspace:GetAttribute("ExfilRevealed") == true
		if objective then self._objectiveDot.Position = self:_mapPosition(objective, center) end
		if exfil then self._exfilDot.Position = self:_mapPosition(exfil, center) end
		self._mapCamera.CFrame = CFrame.lookAt(center + Vector3.new(0, MAP_CAMERA_HEIGHT, 0), center, self._mapForward)
		for index, dot in self._radarDots do
			dot.Position = self:_mapPosition(self._radarPositions[index], center)
            if ScanSweep.Crossed(self._sweepPrevious or -0.001, math.min(1, sweepProgress), dot.Position.Y.Scale) then dot.Visible = true end
        end
        self._sweepPrevious = math.min(1, sweepProgress)
	end)
end

return RoundController
