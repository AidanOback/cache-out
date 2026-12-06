local controller = setmetatable({
	_inRound = false, _isOpen = false, _items = {}, _securedItems = {{Uid = "saved-cache"}}, _saveStatus = "Saved",
	_gearTabButtons = {Collection = {}, Notebook = {}},
	_finishDrag = function() end, _updateHotbarScale = function() end, _rebuildHotbar = function() end,
	_request = function(self, action) self.LastRequest = action end,
	_rebuildStorage = function(self, items, status)
		self.RenderedItems, self.RenderedStatus, self.RenderedNotebook = items, status, self._notebookMode
	end,
}, modules.InventoryController)
for _, field in {"_overlay", "_modal", "_title", "_subtitle", "_ammoPanel", "_equipmentPanel", "_extractionPanel",
	"_storagePanel", "_storageStatus", "_gearTabs", "_hotbar", "_screenGui", "_search"} do controller[field] = object("Frame") end
controller:ToggleFieldInventory()
controller:SetOpen(true)
check(not controller._isOpen, "E and direct inventory opening cannot open lobby extraction storage")
controller:OpenGear()
check(controller._isOpen and controller._gearTabs.Visible and controller.RenderedItems == controller._securedItems
	and controller.RenderedStatus == "Saved" and not controller.RenderedNotebook and controller.LastRequest == "Get",
	"Gear opens the saved collection and refreshes its server state")
controller:SetGearTab("Notebook")
check(controller.RenderedNotebook and controller.RenderedItems == controller._securedItems,
	"Gear's Notebook tab uses the same extracted collection as its Collection tab")
controller:ToggleFieldInventory()
check(controller._isOpen and controller._notebookMode, "E has no lobby action while Gear is open")
controller:SetGearTab("Collection")
check(not controller.RenderedNotebook and controller._isOpen, "Returning to Collection keeps the consolidated Gear menu open")
controller:SetOpen(false)
check(not controller._gearMode and not controller._notebookMode, "Closing Gear clears its entry mode")
for _, range in {false, true} do
	controller._inRound, controller._inShootingRange = true, range
	controller:ToggleFieldInventory()
	check(controller._isOpen and not controller._gearTabs.Visible and not controller._storagePanel.Visible
		and controller._title.Text == (range and "Range loadout" or "Inventory"),
		"E retains the correct carried inventory in " .. (range and "the range" or "a raid"))
	controller:OpenGear()
	check(not controller._gearMode, "Gear cannot expose lobby storage during field play")
	controller:ToggleFieldInventory()
end
