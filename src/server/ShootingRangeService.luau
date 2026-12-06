-- Runs the shooting range: going in and out, picking up practice weapons, and clearing
-- practice gear when a player leaves.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.ShootingRangeConfig)
local Items = require(Shared.ItemConfig)
local Inventory = require(script.Parent.InventoryStore)
local Display = require(script.Parent.ShootingRangeDisplay)
local Registry = require(script.Parent.MapRegistry)
local Geometry = require(Shared.MapGeometry)
local Appearance = require(script.Parent.ShootingRangeAppearance)
local Targets = require(script.Parent.RangeTargets)
local Connection = require(script.Parent.RangeConnection)
local Range = { Displays = {}, Cooldowns = {} }

-- True if a position is inside the range.
function Range.Contains(position)
	local layout = Range.Layout
	if not layout then return false end
	local p = layout.Frame:PointToObjectSpace(position)
	if layout.New then
		local inHallway = p.Z > layout.EntryZ + 0.2 and math.abs(p.X) <= Geometry.Span(layout.Entrance, layout.Frame.RightVector) / 2 + 1
		return not inHallway and Vector3.new(p.X, 0, p.Z).Magnitude <= layout.Radius * 1.15
			and p.Y >= -3 and p.Y <= layout.Height + 8
	end
	return math.abs(p.X) <= Config.SourceWidth / 2 * layout.Width and math.abs(p.Z) <= Config.SourceDepth / 2 * layout.Depth
		and p.Y >= -3 and p.Y <= math.max(80 * layout.Scale, 12)
end

-- Marks a player as in or out of the range, and gives or clears their practice gear.
function Range.SetMode(player, enabled)
	if player:GetAttribute("InRound") == true then return false end
	if (player:GetAttribute("InShootingRange") == true) == enabled then return false end
	Inventory.ResetForRound(player)
	player:SetAttribute("InShootingRange", enabled)
	player:SetAttribute("Queued", false)
	player:SetAttribute("QueuePosition", nil)
	return true
end

-- Teleports a player into the range or back to the lobby.
function Range.Teleport(player, enter, now)
	if not Range.Layout then return false, "Range unavailable. Keep the four-floor range model in Workspace and restart Play." end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local body = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not body then return false, "Your character is still loading. Wait a moment, then try again." end
	if body.Health <= 0 then return false, "Waiting for your character to respawn." end
	if player:GetAttribute("InRound") == true then return false, "Finish your raid before visiting the range." end
	if now < (Range.Cooldowns[player] or 0) then return false, "Please wait a moment before travelling again." end
	Range.Cooldowns[player] = now + Config.TeleportCooldown
	Range.LeaveQueue(player)
	Range.SetMode(player, enter)
	Range.Move(player, enter and Range.Arrival or Range.Arena.GetLobbyCFrame(player))
	Range.Push(player)
	return true
end

-- A player picks up a practice weapon from a display table.
function Range.Pickup(player, display)
	local id = Range.Displays[display]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local body = character and character:FindFirstChildOfClass("Humanoid")
	if not id or not display.Parent or player:GetAttribute("InShootingRange") ~= true
		or player:GetAttribute("InRound") == true or not root or not body or body.Health <= 0
		or not Range.Contains(root.Position) or (root.Position - display.Position).Magnitude > Items.PickupDistance then return false end
	local head = character:FindFirstChild("Head") or root
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { character }
	local hit = Workspace:Raycast(head.Position, display.Position - head.Position, params)
	if hit and hit.Instance ~= display and not hit.Instance:IsDescendantOf(display) then return false end
	-- The player gets their own copy of the weapon. The one on the table stays for everyone,
	-- and practice gear that gets replaced simply disappears instead of dropping.
	return Inventory.AddPickup(player, id)
end

-- True if a character is standing on a pad.
local function onPad(root, pad)
	if not pad then return false end
	local p = pad.CFrame:PointToObjectSpace(root.Position)
	return math.abs(p.X) <= pad.Size.X / 2 and math.abs(p.Z) <= pad.Size.Z / 2 and p.Y >= -1 and p.Y <= 5
end

-- Runs many times a second. Notices players walking in or out of the range.
function Range.Tick(now)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InRound") == true then continue end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not root or not body or body.Health <= 0 then continue end
		if onPad(root, Range.LobbyPad) then Range.Teleport(player, true, now)
		elseif onPad(root, Range.ReturnPad) then Range.Teleport(player, false, now)
		elseif player:GetAttribute("InShootingRange") == true and not Range.Contains(root.Position) then
			-- Walking or dashing out also clears practice gear. There are no invisible walls.
			Range.SetMode(player, false); Range.Push(player)
		elseif player:GetAttribute("InShootingRange") ~= true and Range.Contains(root.Position) then
			Range.LeaveQueue(player); Range.SetMode(player, true); Range.Push(player)
		end
	end
end

-- Finds the range model in the place.
function Range.FindModel(workspace)
    -- If more than one range model is present, the prepared one is used.
    for _, candidate in workspace:GetDescendants() do
        if (candidate:IsA("Model") or candidate:IsA("Folder")) and Registry.Name(candidate.Name) == "ShootingRangeNew_Prepared" then
            local layout = Display.Layout(candidate)
            if layout and layout.New then return candidate end
        end
    end
    for _, candidate in workspace:GetDescendants() do
        if candidate:IsA("Model") or candidate:IsA("Folder") then
            local name = Registry.Name(candidate.Name)
            if name == Config.New.ModelName or name == "ShootingRangeNew_Roblox" or name == "ShootingRangeNew_Prepared"
                or name == "ShootingRangeNew_Roblox_WideStairs" then
                local layout = Display.Layout(candidate)
                if layout and layout.New then return candidate end
            end
        end
    end
    local anchor = Registry.FindPart(workspace, Config.New.Foundation)
    local root = anchor and Registry.CommonRoot(anchor, {Config.New.Entrance, Config.New.Floor2, Config.New.Floor3}, workspace)
    return root
end

-- Moves an old range model out of the world so only one range is used.
function Range.RetireLegacy(model)
    local storage = game:GetService("ServerStorage")
    local retired = storage:FindFirstChild("RetiredShootingRanges") or Instance.new("Folder")
    retired.Name, retired.Parent = "RetiredShootingRanges", storage
    for _, candidate in Workspace:GetDescendants() do
        if candidate == model or candidate:IsDescendantOf(model) or model:IsDescendantOf(candidate) then continue end
        local name = Registry.Name(candidate.Name)
        if (candidate:IsA("Model") or candidate:IsA("Folder")) and (name == Config.ModelName or name:match("^ShootingRangeNew")) then
            candidate.Parent = retired
        end
    end
    local anchor = Registry.FindPart(Workspace, Config.FrontFloor)
    local legacy = anchor and Registry.CommonRoot(anchor, {Config.BackFloor, Config.ForwardFloor}, Workspace)
    if legacy and legacy ~= model and not model:IsDescendantOf(legacy) then legacy.Parent = retired end
end

-- Sets up the range and connects it to the lobby.
function Range.Initialize(arena, move, leaveQueue, push)
	local model = Range.FindModel(Workspace)
	if not model or model == Workspace or model == arena.LobbyModel or arena.LobbyModel:IsDescendantOf(model) then
		warn("No complete four-floor range found in Workspace. Keep ShootingRangeNew_Roblox_WideStairs, ShootingRangeNew_Roblox, or ShootingRangeNew_Prepared with its imported mesh names."); return false
	end
	local layout = assert(Display.Layout(model))
	local connected = Connection.Build(model, layout, arena)
	-- The first lobby keeps its separate range, reached by teleport pads.
	local minimumX = math.huge
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then local low = Geometry.Bounds(p); minimumX = math.min(minimumX, low.X) end
	end
	local shift = connected and Vector3.zero or Vector3.new(arena.LobbyMaxX + 180 - minimumX, 0, 0)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame += shift
			local _, high = Geometry.Bounds(p); arena.LobbyMaxX = math.max(arena.LobbyMaxX, high.X)
		end
	end
	layout = Display.Layout(model)
	Appearance.Apply(model, layout.Scale)
	require(script.Parent.RangeCollision).Apply(model, layout)
	Range.RetireLegacy(model)
	model:SetAttribute("ActiveShootingRange", true)
	Range.Layout, Range.Arena, Range.Move, Range.LeaveQueue, Range.Push = layout, arena, move, leaveQueue, push
	local decor = Instance.new("Folder")
	decor.Name, decor.Parent = "ShootingRange", arena.World
	Range.Folder, Range.Displays = Display.BuildWeapons(layout, decor)
	Targets.Build(model, layout, decor)
	local toRange = layout.Frame.Position - arena.LobbyCenter
	local horizontal = Vector3.new(toRange.X, 0, toRange.Z).Unit
	local lobbyPosition = arena.LobbyCenter + horizontal * (12 * arena.LobbyScale) - Vector3.yAxis * 3.85
	Range.LobbyPad, Range.ReturnPad = nil, nil
	if not connected then
		Range.LobbyPad = Display.Pad(decor, "ToShootingRange", CFrame.lookAt(lobbyPosition, lobbyPosition + horizontal),
			5 * arena.LobbyScale, 5 * arena.LobbyScale, "SHOOTING RANGE\nWalk on to teleport")
		Range.ReturnPad = Display.Pad(decor, "ToLobby", layout.Frame * CFrame.new(15 * layout.Width, 0.15, layout.New and 128 * layout.Scale or 380 * layout.Depth),
			4 * layout.Width, 4 * layout.Depth, "RETURN TO LOBBY\nWalk on to teleport")
	end
	Range.Arrival = layout.Frame * CFrame.new(0, 4, layout.New and 128 * layout.Scale or 395 * layout.Depth)
	RunService.Heartbeat:Connect(function()
		local now = Workspace:GetServerTimeNow()
		Range.Tick(now)
		Targets.Update(now)
	end)
	Players.PlayerRemoving:Connect(function(player) Range.Cooldowns[player] = nil; Targets.RemovePlayer(player) end)
	return true
end

return Range
