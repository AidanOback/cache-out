-- Keeps moving copies of other characters inside a small on-screen window.
-- Used by the sniper scope and the heartbeat sensor to draw enemies in their display.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CharacterViewport = {}
CharacterViewport.__index = CharacterViewport
-- Creates a viewport that puts its copies inside `world`.
function CharacterViewport.new(world) return setmetatable({ World = world, Characters = {} }, CharacterViewport) end
-- A part's location inside its character, written as text like "Head/Hat".
local function path(part, root)
	local names = {}
	while part and part ~= root do table.insert(names, 1, part.Name); part = part.Parent end
	return table.concat(names, "/")
end
-- Removes every copy.
function CharacterViewport:Clear()
	for _, record in self.Characters do record.Clone:Destroy() end
	table.clear(self.Characters)
end
-- Runs every frame. Copies each allowed character and moves the copies to match the real ones.
function CharacterViewport:Update(allowed, tint)
	local alive = {}
	-- Other players first, then bots. Bots have a negative BotId where players have a UserId.
	local subjects = {}
	for _, player in Players:GetPlayers() do
		if player ~= Players.LocalPlayer and player.Character then subjects[player.Character] = player.UserId end
	end
	local bots = Workspace:FindFirstChild("RaidBots")
	for _, model in bots and bots:GetChildren() or {} do
		local body = model:FindFirstChildOfClass("Humanoid")
		if model:GetAttribute("BotId") and body and body.Health > 0 then subjects[model] = model:GetAttribute("BotId") end
	end
	for character, id in subjects do
		if not character.Parent or (allowed and not allowed[id]) then continue end
		alive[character] = true
		local descendants = character:GetDescendants()
		local record = self.Characters[character]
		if not record or record.Count ~= #descendants then
			if record then record.Clone:Destroy() end
			local saved = { [character] = character.Archivable }
			character.Archivable = true
			for _, part in descendants do saved[part] = part.Archivable; part.Archivable = true end
			local clone = character:Clone()
			for part, value in saved do part.Archivable = value end
			local parts = {}
			for _, part in clone:GetDescendants() do
				if tint and (part:IsA("SurfaceAppearance") or part:IsA("Decal") or part:IsA("Clothing") or part:IsA("ShirtGraphic")) then part:Destroy(); continue end
				if part:IsA("LuaSourceContainer") or part:IsA("Animator") or part:IsA("BillboardGui") or part:IsA("Highlight") then part:Destroy()
				elseif part:IsA("BasePart") then
					part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
					part.LocalTransparencyModifier = 0
					if tint then
						part.Material = Enum.Material.Neon
						if part:IsA("MeshPart") then part.TextureID = "" end
					end
					parts[path(part, clone)] = part
				elseif part:IsA("Humanoid") then part.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				elseif tint and part:IsA("SpecialMesh") then part.TextureId = "" end
			end
			clone.Parent = self.World
			record = { Clone = clone, Parts = parts, Count = #descendants }
			self.Characters[character] = record
		end
		for _, source in descendants do
			if not source:IsA("BasePart") then continue end
			local copy = record.Parts[path(source, character)]
			if copy then copy.CFrame = source.CFrame; copy.Transparency = source.Transparency; copy.Color = tint or source.Color end
		end
	end
	for character, record in self.Characters do
		if not alive[character] then record.Clone:Destroy(); self.Characters[character] = nil end
	end
end
return CharacterViewport
