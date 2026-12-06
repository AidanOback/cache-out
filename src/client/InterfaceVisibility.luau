-- Hides every other screen while a full-screen menu is open, and brings them back afterwards.
local Players = game:GetService("Players")
local Menu = require(script.Parent.MenuState)
local Visibility = {}

-- Hides or restores screens to match whichever menu is open.
function Visibility.Refresh(player, guis, saved)
	local active = Menu.Panel()
	local owner = active and ({Help = "HelpGui", Title = "TitleGui", Results = "ResultsGui", MapVote = "MapVoteGui", Inventory = "InventoryGui", Settings = "SettingsGui", Lobby = "LobbyGui"})[active]
	for _, gui in guis do
		if not gui:IsA("ScreenGui") then continue end
		if owner and gui.Name ~= owner and gui.Name ~= "CursorHintGui" then
			if saved[gui] == nil then saved[gui] = gui.Enabled end
			gui.Enabled = false
		elseif owner and gui.Name == owner then
			-- The screen that is open looks after itself. It is brought back if it was hidden
			-- earlier, but an old "was off" note must never switch it off just as it opens.
			if saved[gui] == true then gui.Enabled = true end
			saved[gui] = nil
		elseif saved[gui] ~= nil then gui.Enabled = saved[gui]; saved[gui] = nil end
	end
end

-- Starts watching for menus opening and closing.
function Visibility.Start()
	local player = Players.LocalPlayer
	local playerGui, saved = player:WaitForChild("PlayerGui"), {}
	-- Re-checks which screens should be hidden.
	local function refresh() Visibility.Refresh(player, playerGui:GetChildren(), saved) end
	Menu.Changed.Event:Connect(refresh)
	playerGui.ChildAdded:Connect(refresh)
	playerGui.ChildRemoved:Connect(function(gui) saved[gui] = nil end)
	player:GetAttributeChangedSignal("InRound"):Connect(refresh)
	player:GetAttributeChangedSignal("InShootingRange"):Connect(refresh)
	refresh()
end

return Visibility
