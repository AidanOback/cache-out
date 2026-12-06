-- The player marketplace: list an extracted item for coins, buy someone else's, or cancel a listing.
-- Every step is saved in a way that can be safely repeated, so a crash or a failed save can
-- never lose an item, lose coins, or hand either out twice.
local HttpService = game:GetService("HttpService")
local Storage = require(script.Parent.StorageService)
local Backend = require(script.Parent.MarketBackend)
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.ProgressionConfig)
local Rules = require(Shared.ProgressionRules)
local Market = {}

-- Saves a change to a player's account, and stops with an error if the save did not go through.
local function updateAccount(id, callback)
	local ok, result = Storage.UpdateAccount(id, callback)
	if not ok then error("Account save pending; retry to finish this transaction.") end
	return result
end

-- Adds an item to an account unless that exact item is already there.
local function addItem(account, item)
	for _, saved in account.Items do if saved.Uid == item.Uid then return end end
	table.insert(account.Items, Rules.Copy(item))
end

-- Reads a listing.
local function readListing(id, temporary)
	return Backend.Update(id, temporary, function(current) return current end)
end

-- Puts a seller's offer on the public market.
local function publish(id, seller, offer, temporary)
	local listing = Backend.Update(id, temporary, function(current)
		return current or { Id = id, Seller = seller, Item = offer.Item, Price = offer.Price, CreatedAt = offer.CreatedAt, Status = "Open" }
	end)
	if listing.Status == "Open" or listing.Status == "Reserved" or listing.Status == "Canceling" then
		Backend.Index(id, temporary, listing.CreatedAt, false)
	end
	return listing
end

-- Carries a sale through to the end. A listing is held for one buyer at a time. The buyer's
-- coins are taken and the item is given in a single save, and each later step leaves a
-- receipt, so running this again never repeats a step.
function Market.Settle(id, temporary)
	local listing = readListing(id, temporary)
	if not listing then return end
	if listing.Status == "Reserved" then
		local buyer = updateAccount(listing.Buyer, function(account)
			local profile = account.Progression
			if profile.TradeReceipts[id] then return end
			local intent = profile.Purchases[id]
			if not intent or intent.Token ~= listing.Token or intent.Declined then return end
			if profile.Coins < listing.Price then intent.Declined = true; return end
			profile.Coins -= listing.Price
			addItem(account, listing.Item)
			profile.TradeReceipts[id] = "Bought"
		end)
		if buyer.Progression.TradeReceipts[id] ~= "Bought" then
			Backend.Update(id, temporary, function(current)
				if current and current.Status == "Reserved" and current.Token == listing.Token then
					current.Status, current.Buyer, current.Token = "Open", nil, nil
				end
				return current
			end)
			updateAccount(listing.Buyer, function(account)
				local intent = account.Progression.Purchases[id]
				if intent and intent.Token == listing.Token then account.Progression.Purchases[id] = nil end
			end)
			return "Insufficient coins or purchase canceled."
		end
		updateAccount(listing.Seller, function(account)
			local profile = account.Progression
			if profile.TradeReceipts[id] ~= "Sold" then
				profile.Coins += listing.Price; profile.TradeReceipts[id] = "Sold"
			end
		end)
		listing = Backend.Update(id, temporary, function(current)
			if current and current.Status == "Reserved" and current.Token == listing.Token then current.Status = "Sold" end
			return current
		end)
	elseif listing.Status == "Canceling" then
		updateAccount(listing.Seller, function(account)
			if account.Progression.TradeReceipts[id] ~= "Returned" then
				addItem(account, listing.Item); account.Progression.TradeReceipts[id] = "Returned"
			end
		end)
		listing = Backend.Update(id, temporary, function(current)
			if current and current.Status == "Canceling" then current.Status = "Canceled" end
			return current
		end)
	end
	if listing.Status == "Sold" or listing.Status == "Canceled" then
		-- The finished listing is kept as a receipt. It is only taken off the public list.
		Backend.Index(id, temporary, 0, true)
		updateAccount(listing.Seller, function(account) account.Progression.Offers[id] = nil end)
		if listing.Buyer then updateAccount(listing.Buyer, function(account) account.Progression.Purchases[id] = nil end) end
	end
	return listing.Status
end

-- A player lists one of their items for sale at a price.
function Market.Create(player, uid, price)
	if type(uid) ~= "string" or #uid > 100 or type(price) ~= "number" or price ~= price or price % 1 ~= 0 or price < 1 or price > Config.MaxPrice then
		return false, "Enter a whole coin price between 1 and " .. Config.MaxPrice .. "."
	end
	local id = HttpService:GenerateGUID(false)
	local temporary = Storage.IsSessionOnly(player)
	local saved = updateAccount(player.UserId, function(account)
		local profile = account.Progression
		local count = 0; for _ in profile.Offers do count += 1 end
		if count >= Config.MaxListings then return end
		for index, item in account.Items do
			if item.Uid == uid then
				profile.Offers[id] = { Item = Rules.Copy(item), Price = price, CreatedAt = os.time() }
				profile.Removed[uid] = true
				table.remove(account.Items, index)
				return
			end
		end
	end)
	local offer = saved.Progression.Offers[id]
	if not offer then return false, "Item unavailable, or all ten listing slots are in use. Test rewards cannot be listed." end
	publish(id, player.UserId, offer, temporary)
	return true, "Item listed for " .. price .. " coins."
end

-- A player buys a listing.
function Market.Buy(player, id)
	if type(id) ~= "string" or #id > 100 then return false, "Invalid listing." end
	local temporary, token = Storage.IsSessionOnly(player), HttpService:GenerateGUID(false)
	local preview = readListing(id, temporary)
	if not preview or preview.Seller == player.UserId or (preview.Status ~= "Open" and preview.Buyer ~= player.UserId) then return false, "Listing is no longer available." end
	local intentAccount = updateAccount(player.UserId, function(account)
		local profile = account.Progression
		if not profile.Purchases[id] and not profile.TradeReceipts[id] then profile.Purchases[id] = {Token = token} end
	end)
	local intent = intentAccount.Progression.Purchases[id]
	if not intent then return false, "This purchase is already complete." end
	token = intent.Token
	local listing = Backend.Update(id, temporary, function(current)
		if current and current.Status == "Open" then current.Status, current.Buyer, current.Token = "Reserved", player.UserId, token end
		return current
	end)
	if not listing or listing.Buyer ~= player.UserId or listing.Token ~= token then
		updateAccount(player.UserId, function(account) account.Progression.Purchases[id] = nil end)
		return false, "Another player bought this listing."
	end
	local result = Market.Settle(id, temporary)
	return result == "Sold", result == "Sold" and "Purchased. The item is in your extracted storage." or result
end

-- A seller takes their listing down and gets the item back.
function Market.Cancel(player, id)
	if type(id) ~= "string" or #id > 100 then return false, "Invalid listing." end
	local temporary = Storage.IsSessionOnly(player)
	local listing = Backend.Update(id, temporary, function(current)
		if current and current.Seller == player.UserId and current.Status == "Open" then current.Status = "Canceling" end
		return current
	end)
	if not listing or listing.Seller ~= player.UserId or (listing.Status ~= "Canceling" and listing.Status ~= "Canceled") then return false, "This listing is being purchased or is already closed." end
	Market.Settle(id, temporary)
	return true, "Listing canceled. Your item is back in storage."
end

-- Finishes any of a player's trades that were cut off part-way (for example by a failed save).
function Market.Recover(player)
	if not Storage.IsLoaded(player) then return end
	-- A save can succeed without the server hearing back. Load the saved trades again before finishing them.
	if player:GetAttribute("StorageStatus") == "Retrying" then updateAccount(player.UserId, function() end) end
	local profile = Storage.GetProgression(player)
	local temporary = Storage.IsSessionOnly(player)
	for id, offer in profile.Offers do
		publish(id, player.UserId, offer, temporary)
		Market.Settle(id, temporary)
	end
	for id in profile.Purchases do
		local listing = readListing(id, temporary)
		if listing and listing.Buyer == player.UserId then Market.Settle(id, temporary)
		else updateAccount(player.UserId, function(account) account.Progression.Purchases[id] = nil end) end
	end
end

-- Returns one page of listings for the market screen.
function Market.Browse(player, page)
	page = type(page) == "number" and page == page and math.clamp(math.floor(page), 1, 50) or 1
	local temporary = Storage.IsSessionOnly(player)
	local entries, more = Backend.Page(temporary, page)
	local rows, seen = {}, {}
	for _, entry in entries do
		local listing = Backend.Read(entry.key, temporary)
		if listing and listing.Status == "Open" then table.insert(rows, listing); seen[listing.Id] = true end
	end
	for id, offer in Storage.GetProgression(player).Offers do
		if not seen[id] then
			local listing = Backend.Read(id, temporary)
			if listing then table.insert(rows, listing) end
		end
	end
	return { Listings = rows, Page = page, More = more, Temporary = temporary }
end

return Market
