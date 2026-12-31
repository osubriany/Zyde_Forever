-- Reputation tracker: the factions you pick, each with its standing and how far
-- you are through that standing. Pick opens the factions you know. Click a
-- watched line to take it off. The list is kept for this character.
local _, ns = ...

local ROW_H = 38
local WIN_W = 240
local HEAD_H = 24
local PAD = 10
local LIST_ROW = 22

local win, list, listOpen
local paintWin, fillList, showTracker

local function on() return ns.F and ns.F("reputation") end
local function secret(v) return ns.isSecret and ns.isSecret(v) end
local function plain(v)
	if secret(v) or v == nil then return nil end
	return v
end

local function db()
	ZydeForeverDB = ZydeForeverDB or {}
	return ZydeForeverDB
end

local function charKey()
	local name = UnitName("player")
	local realm = GetRealmName and GetRealmName()
	if secret(name) or type(name) ~= "string" or name == "" then return nil end
	if secret(realm) or type(realm) ~= "string" then realm = "" end
	return name .. "-" .. realm
end

local function watched()
	local key = charKey()
	local all = db().repWatch
	if type(all) ~= "table" then
		all = {}
		db().repWatch = all
	end
	if not key then return {} end
	local t = all[key]
	if type(t) ~= "table" then
		t = {}
		all[key] = t
	end
	local i = 1
	while i <= #t do
		if type(t[i]) ~= "number" or secret(t[i]) then table.remove(t, i) else i = i + 1 end
	end
	return t
end

local function watchedAt(id)
	for i, v in ipairs(watched()) do
		if v == id then return i end
	end
end

local function toggleWatch(id)
	if type(id) ~= "number" or secret(id) then return end
	local t = watched()
	local at = watchedAt(id)
	if at then table.remove(t, at) else t[#t + 1] = id end
	if paintWin then paintWin() end
	if listOpen and fillList then fillList(false) end
end

local STANDING = {
	"Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted",
}

local function standingName(id)
	if type(id) ~= "number" then return "?" end
	local sex = UnitSex and plain(UnitSex("player"))
	local text = GetText and GetText("FACTION_STANDING_LABEL" .. id, sex or 2)
	if type(text) == "string" and text ~= "" and not secret(text) then return text end
	return STANDING[id] or "?"
end

local function barColor(standing)
	local c = type(FACTION_BAR_COLORS) == "table" and FACTION_BAR_COLORS[standing]
	if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
	return 0.8, 0.8, 0.8
end

-- The game's standing colors are dark on this background. Lift them for text.
local function textColor(standing)
	local r, g, b = barColor(standing)
	return r + (1 - r) * 0.35, g + (1 - g) * 0.35, b + (1 - b) * 0.35
end

local function commas(n)
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^(-?),", "%1"))
end

-- name, standing, bar min/max/value, description. Nil when the faction can't be read.
local function readFaction(id)
	if type(id) ~= "number" or secret(id) then return nil end
	if C_Reputation and C_Reputation.GetFactionDataByID then
		local ok, data = pcall(C_Reputation.GetFactionDataByID, id)
		if ok and type(data) == "table" and not secret(data) then
			local name = plain(data.name)
			local standing = plain(data.reaction)
			if type(name) == "string" and name ~= "" and type(standing) == "number" then
				return {
					id = id,
					name = name,
					standing = standing,
					min = plain(data.currentReactionThreshold),
					max = plain(data.nextReactionThreshold),
					value = plain(data.currentStanding),
					desc = plain(data.description),
				}
			end
		end
	end
	if GetFactionInfoByID then
		local ok, name, desc, standing, barMin, barMax, barValue = pcall(GetFactionInfoByID, id)
		name, desc, standing = plain(name), plain(desc), plain(standing)
		if ok and type(name) == "string" and name ~= "" and type(standing) == "number" then
			return {
				id = id,
				name = name,
				standing = standing,
				min = plain(barMin),
				max = plain(barMax),
				value = plain(barValue),
				desc = desc,
			}
		end
	end
	return nil
end

local function progress(info)
	if not info then return 0, 1, "" end
	local minV, maxV, value = info.min, info.max, info.value
	-- Exalted still has 1,000 points the game's own bar hides. Show them, so
	-- the bar is only full once the faction is capped.
	if info.standing >= 8 and (type(minV) ~= "number" or type(maxV) ~= "number" or maxV <= minV) then
		minV, maxV = 42000, 43000
	end
	if type(minV) ~= "number" or type(maxV) ~= "number" or type(value) ~= "number" or maxV <= minV then
		return 0, 1, ""
	end
	local into, span = value - minV, maxV - minV
	-- The last point of Exalted (42,999) is the cap. The game never gives 43,000.
	if info.standing >= 8 and value >= maxV - 1 then into = span end
	if into < 0 then into = 0 end
	if into > span then into = span end
	return into, span, commas(into) .. " / " .. commas(span)
end

---------------------------------------------------------------------------
-- Every faction you know. Collapsed headers hide their factions, so the
-- headers are opened for the read and put back afterward.
---------------------------------------------------------------------------
local function factionCount()
	if C_Reputation and C_Reputation.GetNumFactions then
		local n = plain(C_Reputation.GetNumFactions())
		if type(n) == "number" then return n end
	end
	if GetNumFactions then
		local n = plain(GetNumFactions())
		if type(n) == "number" then return n end
	end
	return 0
end

local function factionAt(index)
	if C_Reputation and C_Reputation.GetFactionDataByIndex then
		local ok, data = pcall(C_Reputation.GetFactionDataByIndex, index)
		if ok and type(data) == "table" and not secret(data) then
			return {
				id = plain(data.factionID),
				name = plain(data.name),
				header = plain(data.isHeader) and true or false,
				headerRep = plain(data.isHeaderWithRep) and true or false,
				collapsed = plain(data.isCollapsed) and true or false,
				standing = plain(data.reaction),
			}
		end
	end
	if GetFactionInfo then
		local ok, name, _, standing, _, _, _, _, _, isHeader, isCollapsed, hasRep, _, _, factionID = pcall(GetFactionInfo, index)
		if ok then
			return {
				id = plain(factionID),
				name = plain(name),
				header = plain(isHeader) and true or false,
				headerRep = plain(hasRep) and true or false,
				collapsed = plain(isCollapsed) and true or false,
				standing = plain(standing),
			}
		end
	end
	return nil
end

local function expandAll()
	if C_Reputation and C_Reputation.ExpandAllFactionHeaders then
		pcall(C_Reputation.ExpandAllFactionHeaders)
	elseif ExpandAllFactionHeaders then
		pcall(ExpandAllFactionHeaders)
	end
end

local function collapseHeader(index)
	if C_Reputation and C_Reputation.CollapseFactionHeader then
		pcall(C_Reputation.CollapseFactionHeader, index)
	elseif CollapseFactionHeader then
		pcall(CollapseFactionHeader, index)
	end
end

-- Expanding or collapsing a header fires UPDATE_FACTION. That must not start
-- another scan, or the two keep setting each other off until the game stops the addon.
local scanning = false
local knownCache

local function knownFactions(rescan)
	if knownCache and not rescan then return knownCache end
	if scanning then return knownCache or {} end
	scanning = true
	local out = {}
	local ok = pcall(function()
		local collapsed = {}
		for i = 1, factionCount() do
			local row = factionAt(i)
			if row and row.header and row.collapsed and type(row.name) == "string" then
				collapsed[row.name] = true
			end
		end
		expandAll()
		local seen = {}
		for i = 1, factionCount() do
			local row = factionAt(i)
			if row and type(row.id) == "number" and type(row.name) == "string" and row.name ~= "" then
				if (not row.header or row.headerRep) and not seen[row.id] then
					seen[row.id] = true
					local info = readFaction(row.id)
					out[#out + 1] = info or { id = row.id, name = row.name, standing = row.standing }
				end
			end
		end
		-- Collapse from the bottom so the rows above keep their places.
		for i = factionCount(), 1, -1 do
			local row = factionAt(i)
			if row and row.header and type(row.name) == "string" and collapsed[row.name] then
				collapseHeader(i)
			end
		end
		table.sort(out, function(a, b)
			if a.name ~= b.name then return a.name < b.name end
			return a.id < b.id
		end)
	end)
	scanning = false
	if ok then knownCache = out end
	return knownCache or out
end

---------------------------------------------------------------------------
-- The watch window
---------------------------------------------------------------------------
win = CreateFrame("Frame", "ZydeForeverReputation", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
win:SetSize(WIN_W, 52)
win:SetFrameStrata("MEDIUM")
win:SetClampedToScreen(true)
win:EnableMouse(true)
win:SetMovable(true)
win:RegisterForDrag("LeftButton")
win:SetPoint("CENTER", UIParent, "CENTER", -280, 80)
local function skin(f, alpha)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		f:SetBackdropColor(0.05, 0.05, 0.06, alpha)
		f:SetBackdropBorderColor(0, 0, 0, 1)
	end
	local head = f:CreateTexture(nil, "BORDER")
	head:SetPoint("TOPLEFT", 1, -1)
	head:SetPoint("TOPRIGHT", -1, -1)
	head:SetHeight(HEAD_H - 1)
	head:SetColorTexture(0.12, 0.12, 0.14, 1)
	local rule = f:CreateTexture(nil, "ARTWORK")
	rule:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
	rule:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT")
	rule:SetHeight(1)
	rule:SetColorTexture(1, 0.82, 0, 0.25)
	return head
end

win.head = skin(win, 0.9)
win:Hide()

win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
win.title:SetPoint("LEFT", win.head, "LEFT", PAD - 1, 0)
win.title:SetText("Reputation")

win.pick = CreateFrame("Button", nil, win)
win.pick:SetSize(42, 16)
win.pick:SetPoint("RIGHT", win.head, "RIGHT", -(PAD - 1), 0)
win.pick.bg = win.pick:CreateTexture(nil, "BACKGROUND")
win.pick.bg:SetAllPoints()
win.pick.bg:SetColorTexture(1, 1, 1, 0.08)
win.pick.hl = win.pick:CreateTexture(nil, "HIGHLIGHT")
win.pick.hl:SetAllPoints()
win.pick.hl:SetColorTexture(1, 1, 1, 0.12)
win.pick:SetScript("OnClick", function()
	if listOpen then
		list:Hide()
	else
		list:ClearAllPoints()
		list:SetPoint("TOPLEFT", win, "TOPRIGHT", 6, 0)
		if list.scroll.SetVerticalScroll then list.scroll:SetVerticalScroll(0) end
		fillList(true)
		listOpen = true
		list:Show()
	end
end)
win.pick.label = win.pick:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
win.pick.label:SetPoint("CENTER")
win.pick.label:SetText("Pick")
win.pick.label:SetTextColor(1, 0.84, 0.35)

win.empty = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
win.empty:SetPoint("TOPLEFT", PAD, -(HEAD_H + 10))
win.empty:SetPoint("RIGHT", -PAD, 0)
win.empty:SetJustifyH("LEFT")
win.empty:SetText("Pick a reputation to watch.")

local rows = {}
local function watchRow(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, win)
	r:SetSize(WIN_W - PAD * 2, ROW_H - 8)
	r:RegisterForClicks("LeftButtonUp")
	r.standing = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.standing:SetPoint("TOPRIGHT", 0, 0)
	r.standing:SetJustifyH("RIGHT")
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.name:SetPoint("TOPLEFT", 0, 0)
	r.name:SetPoint("RIGHT", r.standing, "LEFT", -8, 0)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.bar = CreateFrame("StatusBar", nil, r)
	r.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	r.bar:SetPoint("BOTTOMLEFT", 1, 1)
	r.bar:SetPoint("BOTTOMRIGHT", -1, 1)
	r.bar:SetHeight(14)
	r.bar.edge = r.bar:CreateTexture(nil, "BACKGROUND", nil, -1)
	r.bar.edge:SetPoint("TOPLEFT", -1, 1)
	r.bar.edge:SetPoint("BOTTOMRIGHT", 1, -1)
	r.bar.edge:SetColorTexture(0, 0, 0, 1)
	r.bar.bg = r.bar:CreateTexture(nil, "BACKGROUND")
	r.bar.bg:SetAllPoints()
	r.bar.bg:SetColorTexture(0.13, 0.13, 0.15, 1)
	r.amount = r.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.amount:SetPoint("CENTER", r.bar, "CENTER", 0, 0)
	r.amount:SetShadowColor(0, 0, 0, 1)
	r.amount:SetShadowOffset(1, -1)
	r.hl = r.bar:CreateTexture(nil, "OVERLAY", nil, -1)
	r.hl:SetAllPoints()
	r.hl:SetColorTexture(1, 1, 1, 0.08)
	r.hl:Hide()
	r:SetScript("OnClick", function(self)
		if self.factionID then toggleWatch(self.factionID) end
	end)
	r:SetScript("OnEnter", function(self)
		if not self.factionID then return end
		self.hl:Show()
		local info = readFaction(self.factionID)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(info and info.name or "Reputation", 1, 1, 1)
		if info then
			local into, span, text = progress(info)
			GameTooltip:AddLine(standingName(info.standing) .. (text ~= "" and ("  " .. text) or ""), 0.9, 0.9, 0.9)
			if info.desc and info.desc ~= "" then GameTooltip:AddLine(info.desc, 0.7, 0.7, 0.7, true) end
		end
		GameTooltip:AddLine("Click to stop watching this.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function(self)
		self.hl:Hide()
		GameTooltip:Hide()
	end)
	r:SetScript("OnHide", function(self) self.hl:Hide() end)
	rows[i] = r
	return r
end

paintWin = function()
	if not on() then win:Hide() return end
	local t = watched()
	for i, id in ipairs(t) do
		local r = watchRow(i)
		local info = readFaction(id)
		r.factionID = id
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", PAD, -(HEAD_H + 8 + (i - 1) * ROW_H))
		if info then
			local into, span, text = progress(info)
			local cr, cg, cb = barColor(info.standing)
			r.name:SetText(info.name)
			r.standing:SetText(standingName(info.standing))
			r.standing:SetTextColor(textColor(info.standing))
			r.bar:SetMinMaxValues(0, span)
			r.bar:SetValue(into)
			-- Dimmed so the white numbers on top stay readable.
			r.bar:SetStatusBarColor(cr * 0.75, cg * 0.75, cb * 0.75, 1)
			r.amount:SetText(text)
		else
			r.name:SetText("Faction " .. id)
			r.standing:SetText("")
			r.bar:SetMinMaxValues(0, 1)
			r.bar:SetValue(0)
			r.amount:SetText("")
		end
		r:Show()
	end
	for i = #t + 1, #rows do
		rows[i].factionID = nil
		rows[i]:Hide()
	end
	win.empty:SetShown(#t == 0)
	if #t == 0 then
		win:SetHeight(HEAD_H + 32)
	else
		win:SetHeight(HEAD_H + 8 + #t * ROW_H - 8 + PAD)
	end
	win:Show()
end

local function placeWin()
	local p = db().repPos
	win:ClearAllPoints()
	if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x, p.y)
	else
		win:SetPoint("CENTER", UIParent, "CENTER", -280, 80)
	end
end

win:SetScript("OnDragStart", function(self) self:StartMoving() end)
win:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local x, y = self:GetLeft(), self:GetTop()
	if secret(x) or secret(y) or type(x) ~= "number" or type(y) ~= "number" then return end
	db().repPos = { x = x, y = y }
end)

---------------------------------------------------------------------------
-- Pick list
---------------------------------------------------------------------------
list = CreateFrame("Frame", "ZydeForeverReputationList", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
list:SetSize(280, 300)
list:SetFrameStrata("DIALOG")
list:SetClampedToScreen(true)
list:EnableMouse(true)
list:Hide()
list.head = skin(list, 0.97)
list.title = list:CreateFontString(nil, "OVERLAY", "GameFontNormal")
list.title:SetPoint("LEFT", list.head, "LEFT", PAD - 1, 0)
list.title:SetText("Pick a reputation")
list.note = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
list.note:SetPoint("TOPLEFT", PAD, -(HEAD_H + 7))
list.note:SetPoint("RIGHT", -PAD, 0)
list.note:SetJustifyH("LEFT")
list.note:SetWordWrap(false)
list.close = CreateFrame("Button", nil, list)
list.close:SetSize(20, 20)
list.close:SetPoint("RIGHT", list.head, "RIGHT", -4, 0)
list.close.label = list.close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
list.close.label:SetPoint("CENTER")
list.close.label:SetText("x")
list.close.label:SetTextColor(0.7, 0.7, 0.7)
list.close:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 0.4, 0.35) end)
list.close:SetScript("OnLeave", function(self) self.label:SetTextColor(0.7, 0.7, 0.7) end)
list.close:SetScript("OnClick", function() list:Hide() end)
list.scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
list.scroll:SetPoint("TOPLEFT", 6, -(HEAD_H + 24))
list.scroll:SetPoint("BOTTOMRIGHT", -28, 8)
list.child = CreateFrame("Frame", nil, list.scroll)
list.child:SetSize(230, 10)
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
	b:SetSize(230, LIST_ROW)
	b:SetPoint("TOPLEFT", 0, -(i - 1) * LIST_ROW)
	b:RegisterForClicks("LeftButtonUp")
	b.standing = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.standing:SetPoint("RIGHT", -4, 0)
	b.standing:SetJustifyH("RIGHT")
	b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.name:SetPoint("LEFT", 4, 0)
	b.name:SetPoint("RIGHT", b.standing, "LEFT", -8, 0)
	b.name:SetJustifyH("LEFT")
	b.name:SetWordWrap(false)
	b.mark = b:CreateTexture(nil, "BACKGROUND")
	b.mark:SetAllPoints()
	b.mark:SetColorTexture(1, 0.82, 0, 0.1)
	b.hl = b:CreateTexture(nil, "HIGHLIGHT")
	b.hl:SetAllPoints()
	b.hl:SetColorTexture(1, 1, 1, 0.08)
	b:SetScript("OnClick", function(self)
		if self.factionID then toggleWatch(self.factionID) end
	end)
	b:SetScript("OnEnter", function(self)
		if not self.factionID then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.name:GetText() or "Reputation", 1, 1, 1)
		if watchedAt(self.factionID) then
			GameTooltip:AddLine("Click to stop watching this.", 0.7, 0.7, 0.7, true)
		else
			GameTooltip:AddLine("Click to watch this.", 0.7, 0.7, 0.7, true)
		end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	slots[i] = b
	return b
end

fillList = function(rescan)
	local known = knownFactions(rescan)
	for i, info in ipairs(known) do
		local b = listRow(i)
		b.factionID = info.id
		b.name:SetText(info.name)
		b.standing:SetText(info.standing and standingName(info.standing) or "")
		local watching = watchedAt(info.id)
		local r, g, bl = watching and 1 or 0.9, watching and 0.84 or 0.9, watching and 0.35 or 0.9
		b.name:SetTextColor(r, g, bl)
		b.standing:SetTextColor(textColor(info.standing))
		b.mark:SetShown(watching ~= nil)
		b:Show()
	end
	for i = #known + 1, #slots do
		slots[i].factionID = nil
		slots[i]:Hide()
	end
	list.child:SetHeight(math.max(10, #known * LIST_ROW))
	if #known == 0 then
		list.note:SetText("No factions to show yet.")
	else
		list.note:SetText(#known .. (#known == 1 and " faction" or " factions") .. ". Gold means watched.")
	end
	if list.scroll.UpdateScrollChildRect then list.scroll:UpdateScrollChildRect() end
end

list:SetScript("OnHide", function() listOpen = false end)

showTracker = function()
	placeWin()
	paintWin()
end

if ns.OnFeatureChanged then
	ns.OnFeatureChanged(function(key)
		if key ~= "reputation" then return end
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
ev:RegisterEvent("UPDATE_FACTION")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(ev.RegisterEvent, ev, "FACTION_STANDING_CHANGED")
ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		if on() then showTracker() end
		return
	end
	if scanning then return end
	if win:IsShown() then paintWin() end
	if list:IsShown() then fillList(false) end
end)
