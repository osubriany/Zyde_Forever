-- /zyde inventory: a spreadsheet of every character's bags, bank and worn
-- gear, from the counts ItemCounts already saves. One row per item per
-- character. Those saves keep a total, not each stack, so the quantity is
-- bags + bank + worn added together.
--
-- Equipment rows include the slot, item level, and the stat lines from the
-- item tooltip, as plain text. The sheet opens in a window you can select
-- and copy. If this client allows writing a file, it is also saved as
-- ZydeForever-inventory.csv in the game folder.

local _, ns = ...

local P = "|cff66ccffZyde_Forever|r: "

local function clean(s)
	if ns.isSecret and ns.isSecret(s) then return end
	if type(s) ~= "string" then return end
	s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	s = s:gsub("|T.-|t", ""):gsub("|A.-|a", "")
	s = s:gsub("|H.-|h(.-)|h", "%1")
	s = s:match("^%s*(.-)%s*$")
	if not s or s == "" then return end
	return s
end

local function keyName(key)
	if type(key) ~= "string" or key == "" then return end
	local name, realm = key:match("^([^%-]+)%-(.+)$")
	if name and name ~= "" and realm and realm ~= "" then return name, realm end
	return key
end

local function realmCount(all, name)
	local n = 0
	if type(all) ~= "table" or type(name) ~= "string" then return 0 end
	for key in pairs(all) do
		local nm, realm = keyName(key)
		if nm == name and realm then n = n + 1 end
	end
	return n
end

local function whoLabel(key, row)
	local name = type(row) == "table" and row.name
	local realm = type(row) == "table" and row.realm
	if type(name) ~= "string" or name == "" then return key end
	if type(realm) == "string" and realm ~= "" then return name .. "-" .. realm end
	return name
end

-- The bank window's last visit, used when this character has no bank map yet.
local function bankMemory(name)
	local all = ZydeForeverDB and ZydeForeverDB.bankSeen
	local row = type(all) == "table" and all[name]
	if type(row) ~= "table" or type(row.items) ~= "table" then return nil end
	local map = {}
	for _, it in ipairs(row.items) do
		if type(it) == "table" then
			local id = it.id
			if type(id) == "number" then
				local n = it.n
				if type(n) ~= "number" or n < 1 then n = 1 end
				map[id] = (map[id] or 0) + n
			end
		end
	end
	if not next(map) then return nil end
	return map
end

local function addInto(dst, src)
	if type(src) ~= "table" then return end
	for id, n in pairs(src) do
		id = tonumber(id) or id
		if type(id) == "number" and type(n) == "number" and n > 0 then
			dst[id] = (dst[id] or 0) + n
		end
	end
end

-- One total per item per character. A leftover name-only row is skipped once
-- that character is stored as Name-Realm, so the same bags are not listed twice.
local function gather()
	local all = ZydeForeverDB and ZydeForeverDB.itemCounts
	local rows, missingBank = {}, {}
	if type(all) ~= "table" then return rows, missingBank end
	local keys = {}
	for key, row in pairs(all) do
		if type(key) == "string" and type(row) == "table" then keys[#keys + 1] = key end
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local row = all[key]
		local nm, realm = keyName(key)
		if realm or realmCount(all, nm) == 0 then
			local counts = {}
			addInto(counts, row.backpack)
			addInto(counts, row.bags)
			addInto(counts, row.worn)
			local bankKnown = row.bankSeen and type(row.bank) == "table"
			if bankKnown then
				addInto(counts, row.bank)
			else
				local mem = bankMemory(nm)
				if mem and realmCount(all, nm) <= 1 then
					addInto(counts, mem)
					bankKnown = true
				end
			end
			local who = whoLabel(key, row)
			if not bankKnown then missingBank[#missingBank + 1] = who end
			for id, n in pairs(counts) do
				rows[#rows + 1] = { who = who, id = id, qty = n }
			end
		end
	end
	return rows, missingBank
end

local function itemInfo(id)
	local getter = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not getter then return end
	local ok, name, link, _, ilvl, _, _, _, _, equipLoc, _, _, classID = pcall(getter, id)
	if not ok then return end
	name = clean(name)
	if not name then return end
	if ns.isSecret and (ns.isSecret(link) or ns.isSecret(equipLoc) or ns.isSecret(classID) or ns.isSecret(ilvl)) then
		link, equipLoc, classID, ilvl = nil, nil, nil, nil
	end
	if type(link) ~= "string" then link = "item:" .. id end
	if type(equipLoc) ~= "string" then equipLoc = "" end
	if type(classID) ~= "number" then classID = nil end
	if type(ilvl) ~= "number" then ilvl = nil end
	return name, link, equipLoc, classID, ilvl
end

local function request(id)
	if C_Item and C_Item.RequestLoadItemDataByID then
		pcall(C_Item.RequestLoadItemDataByID, id)
	end
end

local function isEquipment(equipLoc, classID)
	if equipLoc == "" then return false end
	if equipLoc == "INVTYPE_BAG" or equipLoc == "INVTYPE_NON_EQUIP" or equipLoc == "INVTYPE_NON_EQUIP_IGNORE" then
		return false
	end
	-- Weapons and armor, including rings, trinkets, cloaks and shields.
	if classID == nil then return true end
	return classID == 2 or classID == 4
end

local tip
local function scanner()
	if tip then return tip end
	local ok, frame = pcall(CreateFrame, "GameTooltip", "ZydeInventoryCsvTip", nil, "GameTooltipTemplate")
	if not ok or not frame then return end
	frame:SetOwner(UIParent, "ANCHOR_NONE")
	tip = frame
	return tip
end

-- The lines an item lists as stats or effects. Flavor text and binding stay out.
local function keepLine(text)
	local t = text:lower()
	if t:find("retrieving item", 1, true) then return false end
	if t:find("^equip:") or t:find("^use:") or t:find("^chance on hit") or t:find("^set:") then return true end
	if t:find("^%+%d") or t:find("^%-%d") or t:find("^%+%s") then return true end
	if t:find("armor", 1, true) or t:find("damage", 1, true) or t:find("speed", 1, true) then return true end
	if t:find("resistance", 1, true) or t:find("per second", 1, true) then return true end
	if t:find("^requires level") or t:find("^classes:") then return true end
	return false
end

local function tooltipLines(link)
	local scan = scanner()
	if not scan or type(link) ~= "string" then return {} end
	scan:ClearLines()
	local ok = pcall(scan.SetHyperlink, scan, link)
	if not ok then return {} end
	local name = scan:GetName() or "ZydeInventoryCsvTip"
	local n = scan:NumLines()
	if type(n) ~= "number" then return {} end
	local lines = {}
	for i = 2, n do
		local left = _G[name .. "TextLeft" .. i] or scan["TextLeft" .. i]
		local right = _G[name .. "TextRight" .. i] or scan["TextRight" .. i]
		local l = clean(left and left.GetText and left:GetText())
		local r = clean(right and right.GetText and right:GetText())
		local text = l or ""
		if r then text = text ~= "" and (text .. " " .. r) or r end
		if text ~= "" and keepLine(text) then lines[#lines + 1] = text end
	end
	return lines
end

local statCache = {}
local function statsFor(id)
	local cached = statCache[id]
	if cached ~= nil then return cached end
	local _, link, equipLoc, classID, ilvl = itemInfo(id)
	if not isEquipment(equipLoc or "", classID) then
		statCache[id] = ""
		return ""
	end
	local parts = {}
	local slot = _G[equipLoc]
	if type(slot) == "string" and slot ~= "" and slot ~= equipLoc then
		parts[#parts + 1] = slot
	end
	if ilvl then parts[#parts + 1] = "Item Level " .. ilvl end
	for _, line in ipairs(tooltipLines(link)) do
		parts[#parts + 1] = line
	end
	local text = table.concat(parts, " | ")
	statCache[id] = text
	return text
end

local function csvField(s)
	s = tostring(s or ""):gsub("[\r\n]+", " ")
	return '"' .. s:gsub('"', '""') .. '"'
end

local function build(rows)
	local named = {}
	for _, r in ipairs(rows) do
		local name = itemInfo(r.id)
		named[#named + 1] = {
			who = r.who,
			name = name or ("Item " .. r.id),
			qty = r.qty,
			stats = statsFor(r.id),
			id = r.id,
		}
	end
	table.sort(named, function(a, b)
		if a.who ~= b.who then return a.who < b.who end
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
	local out = { "character,item,quantity,stats" }
	for _, r in ipairs(named) do
		out[#out + 1] = csvField(r.who) .. "," .. csvField(r.name) .. "," .. tostring(r.qty) .. "," .. csvField(r.stats)
	end
	return table.concat(out, "\n")
end

local function tryWrite(text)
	if type(io) ~= "table" or type(io.open) ~= "function" then return end
	local path = "ZydeForever-inventory.csv"
	local ok, file = pcall(io.open, path, "w")
	if not ok or not file then return end
	local wrote = pcall(function()
		file:write(text)
		file:close()
	end)
	if not wrote then
		pcall(function() file:close() end)
		return
	end
	return path
end

local win
local function setText(text)
	local edit = win.edit
	edit:SetText(text or "")
	local lines = 1
	for _ in tostring(text or ""):gmatch("\n") do lines = lines + 1 end
	edit:SetHeight(math.max(240, lines * 14 + 12))
	edit:SetCursorPosition(0)
end

local function ensure()
	if win then return win end
	local PURPLE = { 0.69, 0.35, 1 }
	win = CreateFrame("Frame", "ZydeForeverInventoryCsv", UIParent, "BackdropTemplate")
	win:SetSize(640, 480)
	win:SetPoint("CENTER")
	win:SetFrameStrata("DIALOG")
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	win:SetClampedToScreen(true)
	win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	win:SetBackdropColor(0.07, 0.07, 0.08, 0.97)
	win:SetBackdropBorderColor(PURPLE[1], PURPLE[2], PURPLE[3], 0.9)
	tinsert(UISpecialFrames, "ZydeForeverInventoryCsv")
	local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 14, -12)
	title:SetText("Inventory")
	title:SetTextColor(PURPLE[1], PURPLE[2], PURPLE[3])
	win.note = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	win.note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
	win.note:SetPoint("RIGHT", win, "RIGHT", -28, 0)
	win.note:SetJustifyH("LEFT")
	win.note:SetText("Ctrl+A selects it all, then Ctrl+C copies.")
	local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	local scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 12, -48)
	scroll:SetPoint("BOTTOMRIGHT", -30, 44)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject(GameFontHighlightSmall)
	edit:SetWidth(580)
	edit:SetTextInsets(6, 6, 4, 4)
	pcall(edit.SetMaxLetters, edit, 500000)
	if edit.SetMaxBytes then pcall(edit.SetMaxBytes, edit, 500000) end
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	edit:SetScript("OnKeyDown", function(self, key)
		if key == "A" and IsControlKeyDown() and not IsAltKeyDown() then
			self:HighlightText()
			if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
		elseif self.SetPropagateKeyboardInput then
			self:SetPropagateKeyboardInput(true)
		end
	end)
	scroll:SetScrollChild(edit)
	win.edit = edit
	local btn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
	btn:SetSize(110, 22)
	btn:SetPoint("BOTTOMLEFT", 12, 12)
	btn:SetText("Select all")
	btn:SetScript("OnClick", function()
		edit:SetFocus()
		edit:HighlightText()
	end)
	win:Hide()
	return win
end

local session = 0
local function export()
	session = session + 1
	local mine = session
	wipe(statCache)
	ensure()
	win:Show()
	win:Raise()
	local rows, missing = gather()
	local function note(extra)
		local text = "One row per item per character. Quantity is bags, bank and worn together. Ctrl+A, then Ctrl+C."
		if extra and extra ~= "" then text = text .. " " .. extra end
		win.note:SetText(text)
	end
	if #rows == 0 then
		note()
		setText("No saved inventories yet.\nLog each character in so bags and worn gear are remembered.\nOpen the bank once on each character to include it.")
		print(P .. "no saved inventories yet. Log each character in, and open the bank once, then /zyde inventory")
		return
	end
	local ids = {}
	for _, r in ipairs(rows) do ids[r.id] = true end
	for id in pairs(ids) do request(id) end
	local function finish()
		if mine ~= session then return end
		local csv = build(rows)
		setText(csv)
		local path = tryWrite(csv)
		local bankNote = ""
		if #missing > 0 then
			bankNote = "Bank not saved yet for " .. table.concat(missing, ", ") .. "."
		end
		if path then
			note("Also saved as " .. path .. " in the game folder. " .. bankNote)
			print(P .. "inventory is in the window, and saved as " .. path .. ". " .. bankNote)
		else
			note(bankNote)
			print(P .. "inventory is in the window. Select all, then copy. " .. bankNote)
		end
	end
	local tries = 0
	local function poll()
		if mine ~= session then return end
		tries = tries + 1
		local waiting = 0
		for id in pairs(ids) do
			if not itemInfo(id) then
				waiting = waiting + 1
				request(id)
			end
		end
		if waiting == 0 or tries >= 20 then
			finish()
		else
			note()
			setText("Loading item names (" .. waiting .. " left)...")
			if C_Timer and C_Timer.After then C_Timer.After(0.25, poll) else finish() end
		end
	end
	note()
	setText("Loading item names...")
	poll()
end

ns.InventoryCsv = export
