-- Keeps track of which menus are open. One place owns the mouse cursor and the controls,
-- so closing one menu can never unlock the controls while another is still open.
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Menu = { Active = {}, CursorEnabled = true, Opening = Instance.new("BindableEvent"), Changed = Instance.new("BindableEvent") }

-- Remembers the input and camera scripts so they can be switched off while a menu is open.
function Menu.Bind(input, camera)
	Menu.Input, Menu.Camera = input, camera
end

-- The name of the main menu that is open, if any.
function Menu.Panel()
	for _, name in { "Help", "Title", "Results", "MapVote", "Settings", "Inventory", "Lobby" } do if Menu.Active[name] then return name end end
	return nil
end

-- Frees or locks the mouse and turns the controls on or off to match what is open.
function Menu.Refresh()
	local open = next(Menu.Active) ~= nil
	local player = Players.LocalPlayer
	local field = player:GetAttribute("InRound") == true or player:GetAttribute("InShootingRange") == true
	if Menu.Input then Menu.Input:SetInventoryOpen(open) end
	if Menu.Camera then Menu.Camera:SetLookEnabled(not open) end
	UserInputService.MouseBehavior = (open or not field) and Enum.MouseBehavior.Default or Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = open or not field
end

-- Marks a menu as open or closed.
function Menu.Set(name, open)
	if open and name ~= "Cursor" then Menu.Opening:Fire(name) end
	Menu.Active[name] = open and true or nil
	Menu.Refresh()
	Menu.Changed:Fire(name, open)
end

-- Frees the mouse cursor during play, or locks it again.
function Menu.ToggleCursor()
	local player = Players.LocalPlayer
	if Menu.CursorEnabled and (player:GetAttribute("InRound") == true or player:GetAttribute("InShootingRange") == true) then
		Menu.Set("Cursor", not Menu.Active.Cursor)
	end
end

return Menu
