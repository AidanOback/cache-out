-- The test buttons shown in Settings when running in Roblox Studio. They do nothing in the live game.
local Theme = require(script.Parent.UITheme)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Panel = {}

-- Builds the panel.
function Panel.Create(parent)
	local row = Instance.new("Frame")
	row.BackgroundColor3 = Theme.Colors.Panel
	row.BackgroundTransparency = 0.55
	row.Size = UDim2.new(1, -16, 0, 118)
	row.LayoutOrder = -1
	row.ZIndex = 4
	row.Parent = parent
	-- Makes one line of text.
	local function label(text, y)
		local value = Instance.new("TextLabel")
		value.BackgroundTransparency = 1
		value.Position = UDim2.fromOffset(10, y)
		value.Size = UDim2.new(1, -20, 0, 25)
		value.Font = Enum.Font.BuilderSans
		value.TextSize = 13
		value.TextXAlignment = Enum.TextXAlignment.Left
		value.TextColor3 = Color3.fromRGB(203, 220, 225)
		value.Text = text
		value.ZIndex = 5
		value.Parent = row
		return value
	end
	label("STUDIO TESTING / temporary counts and rewards", 5)
	local message = label("Set your coin count, collect a coin, force the next raid objective, or grant test cosmetics (item # or blank).", 84)
	local count = Instance.new("TextBox")
	count.Position = UDim2.fromOffset(10, 38)
	count.Size = UDim2.fromOffset(130, 34)
	count.PlaceholderText = "Count / item #"
	count.Text = ""
	count.TextSize = 16
	count.Font = Enum.Font.BuilderSans
	count.TextColor3 = Color3.new(1, 1, 1)
	count.BackgroundColor3 = Theme.Colors.Background
	count.BackgroundTransparency = 0.45
	count.ClearTextOnFocus = false
	count.ZIndex = 5
	count.Parent = row
	for index, option in { {"Set", "Set count"}, {"Spawn", "Spawn coin"}, {"NextCoin", "Next raid: coin"}, {"Grant", "Grant cosmetics"}, {"Reset", "Reset test"} } do
		local button = Instance.new("TextButton")
		button.Position = UDim2.new(0, 150 + (index - 1) * 118, 0, 38)
		button.Size = UDim2.fromOffset(112, 34)
		button.Text = option[2]
		button.TextSize = 13
		button.Font = Enum.Font.BuilderSansBold
		button.TextColor3 = Color3.fromRGB(224, 241, 234)
		button.BackgroundColor3 = Color3.fromRGB(50, 83, 74)
		button.BackgroundTransparency = 0.45
		button.ZIndex = 5
		button.Parent = row
		button.Activated:Connect(function()
			local remote = ReplicatedStorage:FindFirstChild("RebirthTestRequest")
			if not remote then message.Text = "Studio test service is not ready."; return end
			local success, reply = pcall(function() return remote:InvokeServer(option[1], tonumber(count.Text)) end)
			if row.Parent then message.Text = success and reply or "Test request failed. Check Output." end
		end)
	end
	Theme.Surface(row)
	Theme.Controls(row)
	return row
end

return Panel
