-- Small icons for buttons, drawn from simple lines and circles. Nothing is uploaded and no special font is needed.
local Icons = {}
local paths = {
	Damage = {{{12, 2}, {15, 9}, {22, 12}, {15, 15}, {12, 22}, {9, 15}, {2, 12}, {9, 9}, {12, 2}}},
	Speed = {{{14, 2}, {5, 13}, {11, 13}, {9, 22}, {20, 9}, {13, 9}, {14, 2}}},
	Ammo = {{{5, 8}, {8, 3}, {11, 8}, {11, 21}, {5, 21}, {5, 8}}, {{14, 8}, {17, 3}, {20, 8}, {20, 21}, {14, 21}, {14, 8}}},
	Clock = {{{12, 3}, {19, 6}, {22, 12}, {19, 19}, {12, 22}, {5, 19}, {2, 12}, {5, 6}, {12, 3}}, {{12, 7}, {12, 12}, {17, 12}}},
	Camera = {{{3, 7}, {7, 7}, {9, 4}, {15, 4}, {17, 7}, {21, 7}, {21, 21}, {3, 21}, {3, 7}}, {{12, 10}, {16, 14}, {12, 18}, {8, 14}, {12, 10}}},
	Controls = {{{3, 6}, {21, 6}, {21, 20}, {3, 20}, {3, 6}}, {{6, 10}, {8, 10}}, {{11, 10}, {13, 10}}, {{16, 10}, {18, 10}}, {{7, 16}, {17, 16}}},
	Sky = {{{7, 9}, {12, 5}, {17, 9}, {17, 15}, {12, 19}, {7, 15}, {7, 9}}, {{12, 0}, {12, 3}}, {{12, 21}, {12, 24}}, {{0, 12}, {4, 12}}, {{20, 12}, {24, 12}}},
	Add = {{{12, 4}, {12, 20}}, {{4, 12}, {20, 12}}},
	Check = {{{4, 12}, {10, 18}, {21, 5}}},
	Play = {{{7, 4}, {20, 12}, {7, 20}, {7, 4}}},
	Events = {{{4, 6}, {20, 6}, {20, 21}, {4, 21}, {4, 6}}, {{4, 10}, {20, 10}}, {{8, 3}, {8, 7}}, {{16, 3}, {16, 7}}, {{8, 15}, {10, 15}}, {{14, 15}, {16, 15}}},
	Gear = {{{5, 8}, {19, 8}, {21, 21}, {3, 21}, {5, 8}}, {{8, 8}, {8, 4}, {16, 4}, {16, 8}}, {{8, 13}, {16, 13}}},
	Weapons = {{{3, 8}, {20, 8}, {20, 12}, {11, 12}, {9, 19}, {5, 19}, {6, 12}, {3, 12}, {3, 8}}, {{13, 12}, {13, 16}, {10, 16}}},
	Customize = {{{6, 16}, {17, 3}, {21, 7}, {10, 19}}, {{6, 16}, {3, 21}, {9, 21}, {10, 19}, {6, 16}}},
	Stats = {{{4, 3}, {4, 21}, {22, 21}}, {{8, 17}, {8, 12}}, {{13, 17}, {13, 8}}, {{18, 17}, {18, 4}}},
	Notebook = {{{4, 3}, {20, 3}, {20, 21}, {4, 21}, {4, 3}}, {{8, 3}, {8, 21}}, {{11, 8}, {17, 8}}, {{11, 12}, {17, 12}}},
	Win = {{{7, 3}, {17, 3}, {17, 10}, {14, 14}, {10, 14}, {7, 10}, {7, 3}}, {{7, 5}, {3, 5}, {3, 10}, {8, 12}}, {{17, 5}, {21, 5}, {21, 10}, {16, 12}}, {{12, 14}, {12, 20}}, {{7, 21}, {17, 21}}},
	Close = {{{6, 6}, {18, 18}}, {{18, 6}, {6, 18}}},
	Back = {{{11, 5}, {4, 12}, {11, 19}}, {{4, 12}, {21, 12}}},
	Health = {{{9, 3}, {15, 3}, {15, 9}, {21, 9}, {21, 15}, {15, 15}, {15, 21}, {9, 21}, {9, 15}, {3, 15}, {3, 9}, {9, 9}, {9, 3}}},
	Collection = {{{3, 7}, {12, 3}, {21, 7}, {21, 18}, {12, 22}, {3, 18}, {3, 7}, {12, 11}, {21, 7}}, {{12, 11}, {12, 22}}},
}

-- Draws the icon with the given name.
function Icons.Draw(parent, name, size, position, color)
	local root = Instance.new("Frame")
	root.Name, root.BackgroundTransparency = "Icon" .. name, 1
	root.Size, root.Position, root.Parent = UDim2.fromOffset(size, size), position or UDim2.new(), parent
	root.ZIndex = parent.ZIndex + 1
	-- Draws one straight stroke of an icon.
	local function line(a, b)
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local part = Instance.new("Frame")
		part.AnchorPoint, part.Position = Vector2.new(0.5, 0.5), UDim2.fromScale((a[1] + b[1]) / 48, (a[2] + b[2]) / 48)
		part.Size, part.Rotation = UDim2.new(math.sqrt(dx * dx + dy * dy) / 24, 1, 0, math.max(2, size / 12)), math.deg(math.atan2(dy, dx))
		part.BackgroundColor3, part.BorderSizePixel, part.ZIndex, part.Parent = color, 0, root.ZIndex, root
		local corner = Instance.new("UICorner"); corner.CornerRadius, corner.Parent = UDim.new(1, 0), part
	end
	-- Draws one ring of an icon.
	local function ring(radius)
		local part = Instance.new("Frame")
		part.AnchorPoint, part.Position, part.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(radius, radius)
		part.BackgroundTransparency, part.ZIndex, part.Parent = 1, root.ZIndex, root
		local corner = Instance.new("UICorner"); corner.CornerRadius, corner.Parent = UDim.new(1, 0), part
		local stroke = Instance.new("UIStroke"); stroke.Color, stroke.Thickness, stroke.Parent = color, math.max(2, size / 12), part
	end
	if name == "Range" then
		ring(0.75); ring(0.33); line({12, 0}, {12, 5}); line({19, 12}, {24, 12})
	elseif name == "Market" then
		ring(0.78); line({12, 6}, {12, 18}); line({9, 8}, {15, 8}); line({9, 16}, {15, 16})
	elseif name == "Settings" then
		ring(0.55); ring(0.14)
		for i = 0, 7 do
			local a = i * math.pi / 4
			line({12 + math.cos(a) * 8, 12 + math.sin(a) * 8}, {12 + math.cos(a) * 11, 12 + math.sin(a) * 11})
		end
	else
		for _, path in paths[name] or paths.Collection do for i = 2, #path do line(path[i - 1], path[i]) end end
	end
	return root
end

return Icons
