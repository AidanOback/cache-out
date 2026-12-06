-- The Customize pad in the lobby. Stepping on it opens the wardrobe menu for that player.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Display = require(script.Parent.ShootingRangeDisplay)
local Registry = require(script.Parent.MapRegistry)
local Customize = { OnPad = {} }

-- An optional wardrobe room: a model in Workspace named CacheOut_CustomizeRoom with a part named CustomizeSpawn.
function Customize.Destination()
	for _, model in Workspace:GetDescendants() do
		if (model:IsA("Model") or model:IsA("Folder")) and Registry.Name(model.Name) == "CacheOut_CustomizeRoom" then
			local spawn = Registry.FindPart(model, "CustomizeSpawn")
			if spawn then return spawn.CFrame + Vector3.yAxis * 3 end
		end
	end
	return nil
end

-- Moves a player into the wardrobe room, if there is one.
function Customize.Enter(player)
	local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not Customize.Move or not body or body.Health <= 0 or player:GetAttribute("InRound") or player:GetAttribute("InShootingRange") then return false end
	local destination = Customize.Destination()
	if not destination then return false, "Open Customize from the lobby dock to change your look." end
	Customize.LeaveQueue(player)
	Customize.Move(player, destination)
	return true
end

-- The wardrobe is a menu on the player's own screen. The pad just asks their device to open it.
function Customize.Open(player)
	local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not body or body.Health <= 0 or player:GetAttribute("InRound") or player:GetAttribute("InShootingRange") then return false end
	player:SetAttribute("CustomizeRequest", (player:GetAttribute("CustomizeRequest") or 0) + 1)
	return true
end

-- Builds the Customize pad in the lobby and wires it up.
function Customize.Initialize(arena, move, leaveQueue, _notice, rangePad)
	Customize.Move, Customize.LeaveQueue = move, leaveQueue
	local frame = arena.LobbyFrames[1]
	local direction = rangePad and (rangePad.Position - arena.LobbyCenter) or frame.RightVector
	direction = Vector3.new(direction.X, 0, direction.Z).Unit
	local position = arena.LobbyCenter - direction * (12 * arena.LobbyScale) - Vector3.yAxis * 3.85
	Customize.Pad = Display.Pad(arena.World, "ToCustomize", CFrame.lookAt(position, position + frame.LookVector),
		5 * arena.LobbyScale, 5 * arena.LobbyScale, "CUSTOMIZE\nStep on to change your look")
	Customize.Pad.Color = Color3.fromRGB(169, 94, 202)
	Customize.Pad.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		-- Ask once per visit, so the menu does not reopen while the player is still standing on the pad.
		if not player or Customize.OnPad[player] then return end
		Customize.OnPad[player] = true
		Customize.Enter(player)
		Customize.Open(player)
	end)
	Players.PlayerRemoving:Connect(function(player) Customize.OnPad[player] = nil end)
	-- Ready to ask again once the player has walked away. This is checked on a timer because Roblox's "stopped touching" signal is unreliable.
	local reach, nextCheck = Customize.Pad.Size.Magnitude / 2 + 4, 0
	RunService.Heartbeat:Connect(function()
		if not next(Customize.OnPad) or os.clock() < nextCheck then return end
		nextCheck = os.clock() + 0.5
		for player in Customize.OnPad do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not root or (root.Position - Customize.Pad.Position).Magnitude > reach then Customize.OnPad[player] = nil end
		end
	end)
end

return Customize
