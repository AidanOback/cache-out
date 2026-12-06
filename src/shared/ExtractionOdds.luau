-- Works out the chance of getting each reward from a Golden Cache.
-- Owning more Rebirth Coins raises a player's "power", which makes rare items more likely.
local Catalog = require(script.Parent.ExtractionCatalog)
local Odds = { CurveConstant = 54 / math.sqrt(3000) }

-- A player's luck. It starts at 1 and grows with the number of Rebirth Coins they own.
function Odds.Power(rebirths) return 1 + Odds.CurveConstant * math.sqrt(math.max(0, rebirths)) end

-- The chance of getting one particular item at a given power.
-- It is multiplied by 0.99 because 1% of all rolls are set aside for the Rebirth Coin.
function Odds.ItemChance(index, power)
	return 0.99 * (Catalog.Cumulative[index] ^ power - (Catalog.Cumulative[index - 1] or 0) ^ power)
end

-- The chance of getting nothing.
function Odds.VoidChance(power) return 0.99 * (1 - Catalog.Total ^ power) end

-- The chance of getting any item from number 100 upwards (the rare half of the list).
function Odds.RareChance(power)
	return 0.99 * (Catalog.Total ^ power - Catalog.Cumulative[99] ^ power)
end

-- Shows a chance as text: a percentage, or "~1 in N" when it is very small.
function Odds.FormatChance(chance)
	if chance <= 0 then return "< 0.000001%" end
	return chance >= 0.0001 and string.format("%.4f%%", chance * 100) or string.format("~1 in %.0f", 1 / chance)
end

return Odds
