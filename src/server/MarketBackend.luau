-- Reads and writes marketplace listings in Roblox's saved-data stores.
-- `temporary` means "keep it in memory only". That is used in Studio test sessions, so tests never touch real data.
local DataStoreService = game:GetService("DataStoreService")
local Config = require(game:GetService("ReplicatedStorage").Shared.ProgressionConfig)
local Rules = require(game:GetService("ReplicatedStorage").Shared.ProgressionRules)
local Backend = { Local = {}, LocalIndex = {} }
local store, index

-- Changes one listing safely, even if two servers try at the same moment.
function Backend.Update(id, temporary, callback)
	if temporary then
		local result = callback(Rules.Copy(Backend.Local[id]))
		if result then Backend.Local[id] = result end
		return Rules.Copy(result or Backend.Local[id])
	end
	store = store or DataStoreService:GetDataStore(Config.MarketStore)
	return store:UpdateAsync(id, callback)
end

-- Reads one listing.
function Backend.Read(id, temporary)
    if temporary then return Rules.Copy(Backend.Local[id]) end
    store = store or DataStoreService:GetDataStore(Config.MarketStore)
    return store:GetAsync(id)
end

-- Adds a listing to the public list that players browse, or removes it.
function Backend.Index(id, temporary, createdAt, remove)
	if temporary then Backend.LocalIndex[id] = not remove and createdAt or nil; return end
	index = index or DataStoreService:GetOrderedDataStore(Config.MarketIndex)
	if remove then index:RemoveAsync(id) else index:SetAsync(id, createdAt) end
end

-- Returns one page of listings, newest first.
function Backend.Page(temporary, page)
	if temporary then
		local all = {}
		for id, at in Backend.LocalIndex do table.insert(all, {key = id, value = at}) end
		table.sort(all, function(a, b) return a.value > b.value or (a.value == b.value and a.key < b.key) end)
		local result = {}
		for i = (page - 1) * Config.PageSize + 1, math.min(page * Config.PageSize, #all) do table.insert(result, all[i]) end
		return result, page * Config.PageSize < #all
	end
	index = index or DataStoreService:GetOrderedDataStore(Config.MarketIndex)
	local pages = index:GetSortedAsync(false, Config.PageSize)
	for _ = 2, page do if pages.IsFinished then return {}, false end; pages:AdvanceToNextPageAsync() end
	return pages:GetCurrentPage(), not pages.IsFinished
end

return Backend
