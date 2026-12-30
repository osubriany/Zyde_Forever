-- Farm tracker: up to 3 items, picked from a scrolling list of what you are
-- carrying, or by clicking them in your bags while that list is open. The window
-- shows each name
-- and how many you have in bags, the bank, and your other characters, from the
-- inventories ItemCounts already saves. Nothing is added until you click it.
local _, ns = ...

local CAP = 3
local P = "|cff66ccffZyde_Forever|r: "

local function on() return ns.F and ns.F("farm") end
local function secret(v) return ns.isSecret and ns.isSecret(v) end

local function db()
	ZydeForeverDB = ZydeForeverDB or {}
	return ZydeForeverDB
end

local function watched()
	local t = db().farmItems
	if type(t) ~= "table" then
		t = {}
		db().farmItems = t
	end
	local i = 1
	while i <= #t do
		if type(t[i]) ~= "number" or secret(t[i]) then table.remove(t, i) else i = i + 1 end
	end
	while #t > CAP do table.remove(t) end
	return t
end

local function watchedAt(id)
	for i, v in ipairs(watched()) do
		if v == id then return i end
	end
end

local function addMap(n, map, id)
	if type(map) ~= "table" then return n end
	local v = map[id]
	if secret(v) or type(v) ~= "number" or v < 1 then return n end
	return n + v
end

-- This character's bags, read now. Nil when a slot is hidden, so the caller
-- keeps the last saved count instead of a short one.
local function readBags()
	if InCombatLockdown and InCombatLockdown() then return nil end
	if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return nil end
	local counts = {}
	local function take(bag)
		if type(bag) ~= "number" then return true end
		local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
		if secret(n) then return false end
		if not ok or type(n) ~= "number" or n <= 0 then return true end
		for slot = 1, n do
			local okInfo, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
			if not okInfo or secret(info) then return false end
			if type(info) == "table" then
				local id = info.itemID
				if secret(id) or secret(info.hyperlink) or secret(info.stackCount) then return false end
				if type(id) ~= "number" and type(info.hyperlink) == "string" then
					id = tonumber(info.hyperlink:match("item:(%d+)"))
				end
				if type(id) ~= "number" then
					local occupied = info.iconFileID or info.icon or info.hasLoot
						or (type(info.stackCount) == "number" and info.stackCount > 0)
					if occupied then return false end
				else
					local c = info.stackCount
					if type(c) ~= "number" or c < 1 then c = 1 end
					counts[id] = (counts[id] or 0) + c
				end
			end
		end
		return true
	end
	if not take(0) then return nil end
	local last = NUM_BAG_SLOTS or 4
	for bag = 1, last do
		if not take(bag) then return nil end
	end
	local reagent = (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or REAGENTBAG_CONTAINER
	if type(reagent) == "number" and (reagent < 0 or reagent > last) and not take(reagent) then return nil end
	local keyring = (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or KEYRING_CONTAINER
	if type(keyring) == "number" and keyring ~= reagent and (keyring < 0 or keyring > last) and not take(keyring) then return nil end
	return counts
end

local function mine()
	local name = UnitName("player")
	if secret(name) or type(name) ~= "string" or name == "" then return end
	local realm = GetRealmName and GetRealmName()
	if secret(realm) or type(realm) ~= "string" then realm = "" end
	return name, realm
end

local function isMine(key, row, name, realm)
	if type(row) == "table" and row.name == name then
		if realm == "" or row.realm == nil or row.realm == "" or row.realm == realm then return true end
	end
	if type(key) ~= "string" then return false end
	if realm ~= "" and key == name .. "-" .. realm then return true end
	return key == name
end

-- Bags + bank for every character ItemCounts has stored. Worn gear is not
-- part of a farm count. A bank snapshot kept under the old name is used only
-- when that character has no bank of its own in itemCounts. live, when it
-- is a full bag read, replaces this character's saved bag count.
local function total(id, live, name, realm)
	local n = 0
	local seen = {}
	local usedLive = false
	local all = db().itemCounts
	if type(all) == "table" then
		for key, row in pairs(all) do
			if type(row) == "table" then
				if live and isMine(key, row, name, realm) then
					if not usedLive then
						n = n + (live[id] or 0)
						usedLive = true
					end
				else
					n = addMap(n, row.backpack, id)
					n = addMap(n, row.bags, id)
				end
				if type(row.bank) == "table" then
					n = addMap(n, row.bank, id)
					seen[key] = true
					if type(row.name) == "string" then seen[row.name] = true end
				end
			end
		end
	end
	local banks = db().bankSeen
	if type(banks) == "table" then
		for key, rec in pairs(banks) do
			if not seen[key] and type(rec) == "table" and type(rec.items) == "table" then
				for _, it in ipairs(rec.items) do
					if type(it) == "table" and it.id == id and not secret(it.id) then
						local c = it.n
						if secret(c) or type(c) ~= "number" or c < 1 then c = 1 end
						n = n + c
					end
				end
			end
		end
	end
	if live and name and not usedLive then n = n + (live[id] or 0) end
	return n
end

local function itemName(id)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local name = get and select(1, get(id))
	if secret(name) or type(name) ~= "string" or name == "" then
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
		return "item " .. id
	end
	return name
end

local function itemIcon(id)
	local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	local tex = get and get(id)
	if secret(tex) or (type(tex) ~= "number" and type(tex) ~= "string") then return 134400 end
	return tex
end

local win, list, listOpen
local paintWin, fillList

local function addItem(id)
	if type(id) ~= "number" or secret(id) then return end
	local t = watched()
	local at = watchedAt(id)
	if at then
		table.remove(t, at)
		paintWin()
		if listOpen then fillList() end
		return
	end
	if #t >= CAP then
		print(P .. "farm tracker holds 3 items. Click one in the window to take it off.")
		return
	end
	t[#t + 1] = id
	paintWin()
	if listOpen then fillList() end
end

-- Left-click in the bag window while the pick list is open adds this item.
-- Ctrl-click is the game's item preview, so it is left alone. A normal click
-- with the list closed still picks the item up.
function ns.FarmListOpen()
	return listOpen and true or false
end

function ns.FarmWatchClick(btn)
	if not on() or not btn or btn.empty then return false end
	local ctrl = IsControlKeyDown()
	if secret(ctrl) then ctrl = false end
	if ctrl or not listOpen then return false end
	local bag = btn.bagID
	if type(bag) ~= "number" and btn.GetParent and btn:GetParent() and btn:GetParent().GetID then
		bag = btn:GetParent():GetID()
	end
	local slot = btn.GetID and btn:GetID()
	if secret(bag) or secret(slot) or type(bag) ~= "number" or type(slot) ~= "number" then return false end
	if not (C_Container and C_Container.GetContainerItemInfo) then return false end
	local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
	if not ok or type(info) ~= "table" or secret(info) then return false end
	local id = info.itemID
	if secret(id) or type(id) ~= "number" then return false end
	addItem(id)
	return true
end

---------------------------------------------------------------------------
-- The count window.
---------------------------------------------------------------------------
local ROW_H = 22

win = CreateFrame("Frame", "ZydeForeverFarm", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
win:SetSize(220, 36 + CAP * ROW_H + 8)
win:SetFrameStrata("MEDIUM")
win:SetClampedToScreen(true)
win:EnableMouse(true)
win:SetMovable(true)
win:RegisterForDrag("LeftButton")
win:SetPoint("CENTER", UIParent, "CENTER", 280, 80)
if win.SetBackdrop then
	win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	win:SetBackdropColor(0.06, 0.06, 0.07, 0.94)
	win:SetBackdropBorderColor(0, 0, 0, 1)
end
win:Hide()

win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
win.title:SetPoint("TOPLEFT", 10, -8)
win.title:SetText("Farm")

win.pick = CreateFrame("Button", nil, win)
win.pick:SetSize(40, 18)
win.pick:SetPoint("TOPRIGHT", -8, -6)
win.pick:SetScript("OnClick", function()
	if listOpen then
		list:Hide()
		listOpen = false
	else
		list:ClearAllPoints()
		list:SetPoint("TOPLEFT", win, "TOPRIGHT", 6, 0)
		if list.scroll.SetVerticalScroll then list.scroll:SetVerticalScroll(0) end
		fillList()
		listOpen = true
		list:Show()
	end
	if ns.BagUsesRefresh then ns.BagUsesRefresh() end
end)
win.pick.label = win.pick:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
win.pick.label:SetPoint("CENTER")
win.pick.label:SetText("Pick")
win.pick.label:SetTextColor(1, 0.84, 0.35)

local rows = {}
for i = 1, CAP do
	local r = CreateFrame("Button", nil, win)
	r:SetSize(204, ROW_H)
	r:SetPoint("TOPLEFT", 8, -(28 + (i - 1) * ROW_H))
	r:RegisterForClicks("LeftButtonUp")
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(16, 16)
	r.icon:SetPoint("LEFT", 2, 0)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
	r.name:SetPoint("RIGHT", -36, 0)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.count = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	r.count:SetPoint("RIGHT", -2, 0)
	r.count:SetJustifyH("RIGHT")
	r.count:SetTextColor(1, 0.84, 0.35)
	r:SetScript("OnClick", function(self)
		if self.itemID then addItem(self.itemID) end
	end)
	r:SetScript("OnEnter", function(self)
		if not self.itemID then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink("item:" .. self.itemID)
		GameTooltip:AddLine("Click to take this off the farm tracker.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	rows[i] = r
end

paintWin = function()
	if not on() then win:Hide() return end
	local t = watched()
	local live = readBags()
	local name, realm = mine()
	for i = 1, CAP do
		local r = rows[i]
		local id = t[i]
		if id then
			r.itemID = id
			r.icon:SetTexture(itemIcon(id))
			r.name:SetText(itemName(id))
			r.count:SetText(total(id, live, name, realm))
			r:Show()
		else
			r.itemID = nil
			r:Hide()
		end
	end
	win:Show()
end

local function placeWin()
	local p = db().farmPos
	win:ClearAllPoints()
	if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x, p.y)
	else
		win:SetPoint("CENTER", UIParent, "CENTER", 280, 80)
	end
end

win:SetScript("OnDragStart", function(self) self:StartMoving() end)
win:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local x, y = self:GetLeft(), self:GetTop()
	if secret(x) or secret(y) or type(x) ~= "number" or type(y) ~= "number" then return end
	db().farmPos = { x = x, y = y }
end)

---------------------------------------------------------------------------
-- The pick list. Every item you are carrying, in a list you can scroll.
-- The count in the window still comes from the saved bags, bank, and alts.
---------------------------------------------------------------------------
local LIST_ROW = 22

list = CreateFrame("Frame", "ZydeForeverFarmList", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
list:SetSize(260, 280)
list:SetFrameStrata("DIALOG")
list:SetClampedToScreen(true)
list:EnableMouse(true)
list:Hide()
if list.SetBackdrop then
	list:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	list:SetBackdropColor(0.06, 0.06, 0.07, 0.97)
	list:SetBackdropBorderColor(0, 0, 0, 1)
end
list.title = list:CreateFontString(nil, "OVERLAY", "GameFontNormal")
list.title:SetPoint("TOPLEFT", 10, -8)
list.title:SetText("Pick")
list.note = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
list.note:SetPoint("TOPLEFT", list.title, "BOTTOMLEFT", 0, -1)
list.note:SetPoint("RIGHT", -28, 0)
list.note:SetJustifyH("LEFT")
list.note:SetWordWrap(false)
list.close = CreateFrame("Button", nil, list, "UIPanelCloseButton")
list.close:SetPoint("TOPRIGHT", 2, 2)
list.close:SetScript("OnClick", function() list:Hide() end)
list.scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
list.scroll:SetPoint("TOPLEFT", 8, -36)
list.scroll:SetPoint("BOTTOMRIGHT", -28, 8)
list.child = CreateFrame("Frame", nil, list.scroll)
list.child:SetSize(210, 10)
list.scroll:SetScrollChild(list.child)
list.scroll:EnableMouseWheel(true)
list.scroll:SetScript("OnMouseWheel", function(self, delta)
	local cur = self:GetVerticalScroll() or 0
	local max = self:GetVerticalScrollRange() or 0
	self:SetVerticalScroll(math.min(max, math.max(0, cur - delta * LIST_ROW)))
end)

local slots = {}
local function listRow(i)
	local b = slots[i]
	if b then return b end
	b = CreateFrame("Button", nil, list.child)
	b:SetSize(210, LIST_ROW)
	b:SetPoint("TOPLEFT", 0, -(i - 1) * LIST_ROW)
	b:RegisterForClicks("LeftButtonUp")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(16, 16)
	b.icon:SetPoint("LEFT", 2, 0)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.name:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
	b.name:SetPoint("RIGHT", -36, 0)
	b.name:SetJustifyH("LEFT")
	b.name:SetWordWrap(false)
	b.count = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.count:SetPoint("RIGHT", -2, 0)
	b.count:SetJustifyH("RIGHT")
	b.hl = b:CreateTexture(nil, "HIGHLIGHT")
	b.hl:SetAllPoints()
	b.hl:SetColorTexture(1, 1, 1, 0.08)
	b:SetScript("OnClick", function(self) if self.itemID then addItem(self.itemID) end end)
	b:SetScript("OnEnter", function(self)
		if not self.itemID then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink("item:" .. self.itemID)
		if watchedAt(self.itemID) then
			GameTooltip:AddLine("Click to take this off the farm tracker.", 0.7, 0.7, 0.7, true)
		else
			GameTooltip:AddLine("Click to watch this. The tracker holds 3.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	slots[i] = b
	return b
end

local function carried()
	local counts = {}
	local last = NUM_BAG_SLOTS or 4
	local bags = { 0 }
	for i = 1, last do bags[#bags + 1] = i end
	local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
	if type(reagent) == "number" then bags[#bags + 1] = reagent end
	if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return counts end
	for _, bag in ipairs(bags) do
		local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
		if ok and type(n) == "number" and not secret(n) and n > 0 then
			for slot = 1, n do
				local ok2, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
				if ok2 and type(info) == "table" and not secret(info) then
					local id = info.itemID
					if type(id) == "number" and not secret(id) then
						local c = info.stackCount
						if secret(c) or type(c) ~= "number" or c < 1 then c = 1 end
						counts[id] = (counts[id] or 0) + c
					end
				end
			end
		end
	end
	return counts
end

fillList = function()
	local counts = carried()
	for _, id in ipairs(watched()) do
		if counts[id] == nil then counts[id] = 0 end
	end
	local rows = {}
	for id, n in pairs(counts) do rows[#rows + 1] = { id = id, n = n, name = itemName(id) } end
	table.sort(rows, function(a, b)
		local aw, bw = watchedAt(a.id) and 1 or 0, watchedAt(b.id) and 1 or 0
		if aw ~= bw then return aw > bw end
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
	for i, e in ipairs(rows) do
		local b = listRow(i)
		b.itemID = e.id
		b.icon:SetTexture(itemIcon(e.id))
		b.name:SetText(e.name)
		b.count:SetText(e.n)
		local watching = watchedAt(e.id)
		local r, g, bl = watching and 1 or 0.9, watching and 0.84 or 0.9, watching and 0.35 or 0.9
		b.name:SetTextColor(r, g, bl)
		b.count:SetTextColor(r, g, bl)
		b:Show()
	end
	for i = #rows + 1, #slots do slots[i]:Hide() end
	list.child:SetHeight(math.max(10, #rows * LIST_ROW))
	if #rows == 0 then
		list.note:SetText("Nothing in your bags.")
	else
		list.note:SetText(#rows .. (#rows == 1 and " item" or " items") .. ". Click one. The tracker holds 3.")
	end
	if list.scroll.UpdateScrollChildRect then list.scroll:UpdateScrollChildRect() end
end

list:SetScript("OnHide", function()
	listOpen = false
	if ns.BagUsesRefresh then ns.BagUsesRefresh() end
end)

local function showTracker()
	placeWin()
	paintWin()
end

if ns.OnFeatureChanged then
	ns.OnFeatureChanged(function(key)
		if key ~= "farm" then return end
		if on() then showTracker()
		else
			win:Hide()
			list:Hide()
			listOpen = false
		end
	end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("BAG_UPDATE")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("LOOT_CLOSED")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("BANKFRAME_OPENED")
ev:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
-- The bag count is often still hidden for a moment after loot or a fight.
-- Redraw a few times so a later read can land. A second burst queues if
-- more loot arrives while this one is running.
local pending, again = false, false
local function paintShown()
	if win:IsShown() then paintWin() end
	if list:IsShown() then fillList() end
end
local function repaintSoon()
	if pending then again = true return end
	pending = true
	local delays = { 0.3, 0.8, 1.6, 3 }
	for i, delay in ipairs(delays) do
		local step = i
		C_Timer.After(delay, function()
			paintShown()
			if step == #delays then
				pending = false
				if again then
					again = false
					repaintSoon()
				end
			end
		end)
	end
end
ns.BagCountsSaved = paintShown

ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		if on() then showTracker() end
		return
	end
	if event == "GET_ITEM_INFO_RECEIVED" then
		if win:IsShown() then paintWin() end
		if list:IsShown() then fillList() end
		return
	end
	repaintSoon()
end)
