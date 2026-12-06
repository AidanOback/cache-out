-- Extras at the shooting range: the recoil guide drawn on the practice boards and the
-- endless-ammo switch.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Profile = require(Shared.RecoilProfile)
local Weapons = require(Shared.WeaponConfig)
local Theme = require(script.Parent.UITheme)
local Menu = require(script.Parent.MenuState)
local Controller = {}

-- Which face of a board points toward the middle of the range.
function Controller.BoardFace(part, center)
	local toward = part.CFrame:PointToObjectSpace(center)
	local size = part.Size
	if size.X < size.Y and size.X < size.Z then return toward.X > 0 and Enum.NormalId.Right or Enum.NormalId.Left end
	if size.Y < size.Z then return toward.Y > 0 and Enum.NormalId.Top or Enum.NormalId.Bottom end
	return toward.Z > 0 and Enum.NormalId.Back or Enum.NormalId.Front
end

-- Draws one straight line between two points.
local function line(parent, a, b, color)
	local delta = b - a
	local segment = Instance.new("Frame")
	segment.AnchorPoint, segment.Position = Vector2.new(0.5, 0.5), UDim2.fromOffset((a.X+b.X)/2, (a.Y+b.Y)/2)
	segment.Size, segment.Rotation = UDim2.fromOffset(delta.Magnitude, 5), math.deg(math.atan2(delta.Y, delta.X))
	segment.BorderSizePixel, segment.BackgroundColor3, segment.Parent = 0, color, parent
end

-- Draws the path a gun climbs through as it fires, so the player can learn to pull against it.
function Controller.Draw(gui, itemId, aiming)
	gui:ClearAllChildren()
	local weapon, points = Weapons.Weapons[itemId], Profile.Path(itemId, aiming)
	local panel = Theme.Panel(gui, UDim2.fromScale(1, 1), UDim2.new(), Theme.Colors.Background)
	Theme.Label(panel, weapon and (weapon.DisplayName .. (aiming and " / ADS" or " / Hip fire")) or "Equip a gun", UDim2.fromOffset(900, 52), UDim2.fromOffset(40, 10), 34)
	if not weapon then Theme.Icon(panel, "Weapons", 160, UDim2.fromOffset(420, 100), Theme.Colors.Cyan); return end
	Theme.Label(panel, "Kick", UDim2.fromOffset(350, 40), UDim2.fromOffset(50, 65), 25, Theme.Colors.Red)
	Theme.Label(panel, "Mouse pull", UDim2.fromOffset(350, 40), UDim2.fromOffset(550, 65), 25, Theme.Colors.Green)
	local extent = 1
	for _, point in points do extent = math.max(extent, math.abs(point.Control.X), math.abs(point.Control.Y)) end
	local scale = 175 / extent
	for _, graph in {{"Kick", Vector2.new(260, 292), Theme.Colors.Red}, {"Control", Vector2.new(760, 118), Theme.Colors.Green}} do
		local previous = graph[2]
		for index, point in points do
			local position = graph[2] + point[graph[1]] * scale
			line(panel, previous, position, graph[3])
			local dot = Theme.Label(panel, tostring(index), UDim2.fromOffset(28, 28), UDim2.fromOffset(position.X-14, position.Y-14), 18)
			dot.BackgroundColor3, dot.BackgroundTransparency, dot.TextXAlignment = graph[3], 0, Enum.TextXAlignment.Center
			Theme.Corner(dot, 14)
			previous = position
		end
	end
	Theme.Label(panel, string.format("%d shots / %.1f deg vertical / Recoil recovers after release", #points, extent), UDim2.fromOffset(900, 30), UDim2.fromOffset(40, 324), 18, Theme.Colors.Muted)
end

-- Sets up the boards and the endless-ammo key.
function Controller.new(input, inventory)
	local player, boards = Players.LocalPlayer, {}
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn, gui.Parent = "RangePracticeGui", 4, false, playerGui
	-- True while the player is at the range and not in a raid.
	local function active() return player:GetAttribute("InShootingRange") == true and player:GetAttribute("InRound") ~= true end
	-- Asks the server to switch endless ammo on or off.
	local function toggle()
		if active() and not Menu.Panel() then inventory:_request("RangeAmmo") end
	end
	local hint = Theme.Button(gui, "", UDim2.fromOffset(192, 40), UDim2.new(1, -204, 0.5, 44), toggle)
	hint.BackgroundTransparency = 0.35
	Theme.Icon(hint, "Ammo", 26, UDim2.fromOffset(8, 7), Theme.Colors.Gold)
	local padding = Instance.new("UIPadding"); padding.PaddingLeft, padding.Parent = UDim.new(0, 32), hint
	hint.TextSize = 14
	-- Updates the on-screen hint that shows the endless-ammo key.
	local function refresh()
		hint.Visible = active() and not Menu.Panel()
		local key = input:GetKeybind("RangeAmmo", 1)
		hint.Text = (key == Enum.KeyCode.Unknown and "Click" or key.Name) .. " / Infinite ammo " .. (player:GetAttribute("RangeInfiniteAmmo") and "ON" or "OFF")
		local item = inventory:GetEquippedItem()
		local hud = playerGui:FindFirstChild("GameplayHud")
		local aiming = hud and hud:GetAttribute("Aiming") == true
		local id = item and item.Id or ""
		local signature = id .. tostring(aiming)
		for part, record in boards do
			if not part:IsDescendantOf(Workspace) then record.Gui:Destroy(); boards[part] = nil; continue end
			if Workspace.CurrentCamera then record.Gui.Face = Controller.BoardFace(part, Workspace.CurrentCamera.CFrame.Position) end
			record.Gui.Enabled = active()
			if active() and record.Signature ~= signature then
				Controller.Draw(record.Gui, id, aiming); record.Signature = signature
			end
		end
	end
	-- Puts a recoil guide on a practice board.
	local function track(part)
		if not part:IsA("BasePart") or not part.Name:match("^L4_Blank_recoil_panel") or boards[part] then return end
		local surface = Instance.new("SurfaceGui")
		surface.Name, surface.Adornee, surface.CanvasSize = "RecoilCoach", part, Vector2.new(1000, 360)
		surface.SizingMode, surface.LightInfluence, surface.AlwaysOnTop, surface.MaxDistance = Enum.SurfaceGuiSizingMode.FixedSize, 0, false, 180
		local center = Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position or part.Position - part.CFrame.LookVector
		-- Use the big face of the board that is nearest the player, however the board was turned.
		surface.Face, surface.Parent = Controller.BoardFace(part, center), playerGui
		boards[part] = {Gui = surface}
	end
	for _, part in Workspace:GetDescendants() do track(part) end
	Workspace.DescendantAdded:Connect(track)
	input.ActionBegan:Connect(function(action) if action == "RangeAmmo" then toggle() end end)
	input.KeybindChanged:Connect(refresh)
	inventory.StateChanged:Connect(refresh)
	for _, attribute in {"InShootingRange", "InRound", "RangeInfiniteAmmo"} do player:GetAttributeChangedSignal(attribute):Connect(refresh) end
	Menu.Changed.Event:Connect(refresh)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt) elapsed += dt; if elapsed >= 0.2 then elapsed = 0; refresh() end end)
	refresh()
	return {Gui = gui, Boards = boards}
end

return Controller
