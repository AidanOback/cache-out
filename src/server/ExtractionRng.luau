-- Rolls what a Golden Cache contains. Only the server rolls, so players cannot pick their reward.
local Catalog = require(game:GetService("ReplicatedStorage").Shared.ExtractionCatalog)
local Odds = require(game:GetService("ReplicatedStorage").Shared.ExtractionOdds)
local Rng = { CurveConstant = Odds.CurveConstant }

-- A player's luck, from how many Rebirth Coins they own.
function Rng.Power(rebirths) return Odds.Power(rebirths) end

-- Turns a random number between 0 and 1 into an item. Small numbers give common items.
function Rng.Map(value)
	-- The odds do not add up to 1 on purpose. The part left over is the Void (no reward).
	for index, cumulative in Catalog.Cumulative do
		if value <= cumulative then return table.clone(Catalog.Items[index]) end
	end
	return table.clone(Catalog.Void)
end

-- Rolls one reward. 1 in 100 is a Rebirth Coin. Otherwise the best luck in the raid
-- decides how likely the rare items are.
function Rng.Roll(highestRebirths, randomFloat)
	local random = randomFloat or math.random
	if random() <= 0.01 then return table.clone(Catalog.Coin) end
	return Rng.Map(random() ^ (1 / Rng.Power(highestRebirths)))
end
return Rng
