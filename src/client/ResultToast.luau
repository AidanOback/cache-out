-- The pop-up at the end of a raid that says whether the player won or lost, and what they got.
local Players = game:GetService("Players")
local Theme = require(script.Parent.UITheme)
local Menu = require(script.Parent.MenuState)
local C = Theme.Colors
local ResultToast = {}
ResultToast.__index = ResultToast

-- Chooses the title, message, colour and icon for a result.
function ResultToast.Describe(result)
	if result.Won == true then return "Victory!", "You extracted the cache.", C.Green, "Win" end
	if result.Reason == "Timeout" then return "Time's up", "Try again!", C.Gold, "Events" end
	if result.Reason == "Eliminated" then return "Eliminated", "Ready for another?", C.Red, "Close" end
	return "Raid lost", result.Text or "Another player extracted the cache.", C.Red, "Close"
end

-- The headline for a result: "YOU WIN" or "YOU LOSE", and its colour.
function ResultToast.Outcome(result)
	if result.Won == true then return "YOU WIN", C.Green end
	return "YOU LOSE", C.Red
end

-- Builds the pop-up.
function ResultToast.new()
	local self = setmetatable({}, ResultToast)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "ResultsGui", 30, false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local overlay = Instance.new("Frame")
	overlay.BackgroundColor3, overlay.BackgroundTransparency, overlay.Size = C.Background, 0.2, UDim2.fromScale(1, 1)
	overlay.BorderSizePixel, overlay.Visible, overlay.Parent = 0, false, gui
	local root = Theme.Panel(overlay, UDim2.fromOffset(560, 450), UDim2.fromScale(0.5, 0.5))
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	Theme.Fit(root, 560, 450, overlay)
	self.Overlay, self.Root = overlay, root
	self.Badge = Theme.Panel(root, UDim2.fromOffset(100, 100), UDim2.new(0.5, -50, 0, 14), C.Green)
	-- The big line that says plainly whether the raid was won or lost.
	self.Outcome = Theme.Label(root, "", UDim2.new(1, -48, 0, 46), UDim2.fromOffset(24, 116), 40)
	self.Outcome.Font, self.Outcome.TextXAlignment = Enum.Font.BuilderSansBold, Enum.TextXAlignment.Center
	self.Title = Theme.Label(root, "", UDim2.new(1, -48, 0, 30), UDim2.fromOffset(24, 162), 24)
	self.Title.Font, self.Title.TextXAlignment = Enum.Font.BuilderSansBold, Enum.TextXAlignment.Center
	self.Detail = Theme.Label(root, "", UDim2.new(1, -64, 0, 44), UDim2.fromOffset(32, 192), 17, C.Muted)
	self.Detail.TextXAlignment = Enum.TextXAlignment.Center
	self.Summary = Theme.Label(root, "", UDim2.new(1, -64, 0, 112), UDim2.fromOffset(32, 240), 16)
	self.Summary.TextXAlignment = Enum.TextXAlignment.Center
	Theme.Button(root, "Continue", UDim2.new(1, -64, 0, 50), UDim2.fromOffset(32, 358), function() self:Close() end, C.Blue)
	Theme.Close(root, function() self:Close() end)
	Menu.Opening.Event:Connect(function(name) if name ~= "Results" then self:Close() end end)
	Players.LocalPlayer:GetAttributeChangedSignal("InRound"):Connect(function()
		if Players.LocalPlayer:GetAttribute("InRound") then self:Close() end
	end)
	return self
end

-- Hides the pop-up.
function ResultToast:Close()
	if not self.Overlay.Visible then return end
	self.Overlay.Visible = false
	Menu.Set("Results", false)
end

-- Shows the pop-up for a result.
function ResultToast:Show(result)
	if type(result) ~= "table" then return end
	local title, detail, color, icon = ResultToast.Describe(result)
	self.Title.Text, self.Detail.Text, self.Badge.BackgroundColor3 = title, detail, color
	self.Outcome.Text, self.Outcome.TextColor3 = ResultToast.Outcome(result)
	if self.Icon then self.Icon:Destroy() end
	self.Icon = Theme.Icon(self.Badge, icon, 72, UDim2.fromOffset(14, 14))
	local text = result.Won and "Saved to Gear!" or "Your collection is safe."
	local reward = result.Won and type(result.Reward) == "table" and result.Reward or nil
	if reward and reward.RarityOdds == 0 then text = "The cache held only the Void."
	elseif reward then
		text = string.format("You extracted %s (1 in %.0f)", tostring(reward.DisplayName), reward.RarityOdds)
		if reward.Wearable then text ..= "\nWear it from Customize in the lobby." end
	end
	if result.Won and result.UnlockedOdds then
		text ..= reward and "\nNew discovery!" or "\nNew discovery: 1 in " .. string.format("%.0f", result.UnlockedOdds)
	end
	if type(result.Event) == "string" then text ..= "\n" .. result.Event .. " bonuses applied." end
	if result.Stats then text ..= string.format("\nLevel %d  /  %d wins  /  %d coins", result.Stats.Level, result.Stats.Wins, result.Stats.Coins) end
	self.Summary.Text, self.Overlay.Visible = text, true
	Menu.Set("Results", true)
end

return ResultToast
