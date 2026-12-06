-- Keeps track of which menus are open. One place owns the mouse cursor and the controls,
-- so closing one menu can never unlock the controls while another is still open.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Menu = { Active = {}, CursorEnabled = false, Opening = Instance.new("BindableEvent"), Changed = Instance.new("BindableEvent") }

-- Remembers the input and camera scripts so they can be switched off while a menu is open.
function Menu.Bind(input, camera)
	Menu.Input, Menu.Camera = input, camera
	GuiService.MenuOpened:Connect(function() Menu.Set("Roblox", true) end)
	GuiService.MenuClosed:Connect(function() Menu.Set("Roblox", false) end)
	Menu.Refresh()
end

-- The name of the main menu that is open, if any.
function Menu.Panel()
	for _, name in { "Help", "Title", "Results", "MapVote", "Settings", "Inventory", "Lobby" } do if Menu.Active[name] then return name end end
	return nil
end

-- Turns the gameplay controls on or off to match what is open.
function Menu.Refresh()
	local open = next(Menu.Active) ~= nil
	if Menu.Input then Menu.Input:SetInventoryOpen(open) end
	if Menu.Camera then Menu.Camera:SetLookEnabled(not open) end
end

-- Marks a menu as open or closed.
function Menu.Set(name, open)
	if open and name ~= "Cursor" then Menu.Active.Cursor = nil end
	Menu.Active[name] = open and true or nil
	if open and name ~= "Cursor" then Menu.Opening:Fire(name) end
	Menu.Refresh()
	Menu.Changed:Fire(name, open)
end

-- True when a menu or the manual cursor is using the controls.
function Menu.IsOpen()
	return next(Menu.Active) ~= nil
end

-- Frees the mouse cursor during play, or locks it again.
function Menu.ToggleCursor()
	local player = Players.LocalPlayer
	if Menu.CursorEnabled and not Menu.Panel() and not Menu.Active.Roblox
		and (player:GetAttribute("InRound") == true or player:GetAttribute("InShootingRange") == true) then
		Menu.Set("Cursor", not Menu.Active.Cursor)
	end
end

return Menu
