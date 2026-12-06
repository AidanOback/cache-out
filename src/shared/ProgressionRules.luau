-- The rules for XP, levels and a player's saved profile.
-- XP is stored as text made of digits (for example "12345") so it can grow without any limit.
local Config = require(script.Parent.ProgressionConfig)
local Rules = {}

-- Adds two whole numbers written as text, one digit at a time, the way you would on paper.
function Rules.Add(a, b)
	a, b = tostring(a), tostring(b)
	local digits, carry, i, j = {}, 0, #a, #b
	while i > 0 or j > 0 or carry > 0 do
		local sum = (i > 0 and tonumber(a:sub(i, i)) or 0) + (j > 0 and tonumber(b:sub(j, j)) or 0) + carry
		table.insert(digits, 1, tostring(sum % 10)); carry = math.floor(sum / 10); i -= 1; j -= 1
	end
	return table.concat(digits)
end

-- True if number `a` is at least as big as `b` (both written as text).
local function compare(a, b) return #a == #b and a >= b or #a > #b end
-- Takes `b` away from `a` (both written as text, `a` must be the larger).
local function subtract(a, b)
	local digits, borrow, j = {}, 0, #b
	for i = #a, 1, -1 do
		local digit = tonumber(a:sub(i, i)) - (j > 0 and tonumber(b:sub(j, j)) or 0) - borrow
		borrow = digit < 0 and 1 or 0; if digit < 0 then digit += 10 end
		table.insert(digits, 1, tostring(digit)); j -= 1
	end
	local result = table.concat(digits):gsub("^0+", "")
	return result == "" and "0" or result
end

-- Works out a level from total XP. The first level costs 5 XP and each level after costs double.
function Rules.Level(xp)
	local level, cost, remaining = 0, "5", xp
	while compare(remaining, cost) do remaining = subtract(remaining, cost); cost = Rules.Add(cost, cost); level += 1 end
	return level, remaining, cost
end

-- Shortens very long numbers for display, for example "1.23e15".
function Rules.Format(value)
	local text = tostring(value)
	return #text <= 12 and text or (text:sub(1, 1) .. "." .. text:sub(2, 3) .. "e" .. (#text - 1))
end

-- Finds a weapon's unlock details by its id.
function Rules.Weapon(id)
	for _, weapon in Config.Weapons do if weapon.Id == id then return weapon end end
end

-- A brand new player's profile.
function Rules.New()
	return { XP = "0", Coins = 0, Games = 0, Wins = 0, Losses = 0, Kills = 0, Deaths = 0,
		Claimed = { Fist = true, Pistol = true }, Loadout = { Melee = "Fist", Gun = "Pistol" }, Cosmetics = {},
		Receipts = {}, Removed = {}, Offers = {}, Purchases = {}, TradeReceipts = {} }
end

-- Makes a full copy of a table, including the tables inside it.
function Rules.Copy(value)
	if type(value) ~= "table" then return value end
	local result = {}; for key, child in value do result[key] = Rules.Copy(child) end; return result
end

-- Checks that saved data is valid and returns a copy that is safe to change.
function Rules.Decode(value)
	if value == nil then return Rules.New() end
	assert(type(value) == "table" and type(value.XP) == "string" and value.XP:match("^%d+$"), "Invalid progression data")
	local result = Rules.Copy(value)
	for _, key in { "Coins", "Games", "Wins", "Losses", "Kills", "Deaths" } do
		assert(type(result[key]) == "number" and result[key] >= 0 and result[key] % 1 == 0 and result[key] < math.huge, "Invalid player stats")
	end
	for _, key in { "Claimed", "Loadout", "Receipts", "Removed", "Offers", "Purchases", "TradeReceipts" } do
		assert(type(result[key]) == "table", "Invalid progression records")
	end
	-- Cosmetics were added later. Profiles saved before then start with nothing equipped.
	if type(result.Cosmetics) ~= "table" then result.Cosmetics = {} end
	return result
end

-- Cleans up a weekly-event multiplier: it must be a whole number of at least 1, and no more than the limit.
-- The multiplier is saved with the raid result, so saving twice can never pay out twice.
local function multiplier(value)
	if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < 1 then return 1 end
	return math.min(value, Config.MaxEventMultiplier)
end

-- Applies one result (a raid or a kill) to a profile. Each result has its own id, and an id
-- that has already been applied is skipped, so nothing is ever counted twice.
function Rules.Apply(profile, id, operation)
	if profile.Receipts[id] then return end
	if operation.Kind == "Raid" then
		profile.Games += 1; profile.Wins += operation.Won and 1 or 0; profile.Losses += operation.Won and 0 or 1
		profile.Deaths += operation.Died and 1 or 0
		profile.XP = Rules.Add(profile.XP, (Config.RaidXP + (operation.Won and Config.ExtractionXP or 0)) * multiplier(operation.XPMultiplier))
		profile.Coins += (Config.RaidCoins + (operation.Won and Config.ExtractionCoins or 0)) * multiplier(operation.CoinMultiplier)
	elseif operation.Kind == "Kill" then profile.Kills += 1
	else error("Unknown progression operation") end
	profile.Receipts[id] = true
end

return Rules
