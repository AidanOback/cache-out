-- The list of everything a Golden Cache can turn into: 200 cosmetic items, a Rebirth Coin, or nothing ("Void").
-- Each item has odds such as "1 in 6". The higher the item number, the rarer it is.
local Cosmetics = require(script.Parent.CosmeticConfig)
local Catalog = { Items = {}, Cumulative = {}, Total = 0 }
-- Build the 200 items. The last 18 are secret and get rarer much faster.
for index = 1, 200 do
	local denominator = index <= 182 and index * (index + 1) or 33306 * 2 ^ (index - 182)
	local cosmetic = Cosmetics.Describe(index)
	-- An item's odds never change in saved data. Its name and slot only describe how it looks.
	local item = { Kind = "Item", ItemIndex = index, RarityOdds = denominator,
		DisplayName = cosmetic.Name, Slot = cosmetic.Slot, Secret = index > 182 }
	Catalog.Items[index] = item
	Catalog.Total += 1 / denominator
	Catalog.Cumulative[index] = Catalog.Total
end
-- The two results that are not cosmetics.
Catalog.Coin = { Kind = "RebirthCoin", ItemIndex = 0, RarityOdds = 100, DisplayName = "Rebirth Coin" }
Catalog.Void = { Kind = "Void", ItemIndex = 0, RarityOdds = 0, DisplayName = "Void" }

-- The odds as text, for example "1 in 42".
function Catalog.OddsText(item)
	return item.RarityOdds == 0 and "VOID" or "1 in " .. string.format("%.0f", item.RarityOdds)
end

-- The current name for any saved item, even one saved under an older name.
function Catalog.Name(item)
	local definition = item.Kind == "RebirthCoin" and Catalog.Coin or item.Kind == "Void" and Catalog.Void
		or item.ItemIndex and Catalog.Items[item.ItemIndex]
	return definition and definition.DisplayName or item.DisplayName or "Golden Cache"
end

-- The details the server attaches to a cache lying in the world, so players' screens can show what it is.
function Catalog.Attributes(item)
	return { Kind = item.Kind, ItemIndex = item.ItemIndex, RarityOdds = item.RarityOdds,
		DisplayText = item.RarityOdds == 0 and item.DisplayName or item.DisplayName .. " (" .. Catalog.OddsText(item) .. ")" }
end

-- Reads those details back off a cache in the world and returns the matching item.
function Catalog.FromAttributes(part)
	local index = part:GetAttribute("ItemIndex")
	local kind = part:GetAttribute("Kind")
	if kind == "RebirthCoin" then return table.clone(Catalog.Coin) end
	if kind == "Void" then return table.clone(Catalog.Void) end
	if index and Catalog.Items[index] then return table.clone(Catalog.Items[index]) end
	return { DisplayName = "Golden Cache", RarityOdds = part:GetAttribute("RarityOdds") or 2 }
end
return Catalog
