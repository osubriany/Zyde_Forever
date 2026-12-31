-- Zyde_Forever: a tidier quest tracker (replaces the game's objective tracker).
--   Ready to turn in  - finished quests, by level
--   This zone         - quests with an objective here, by level
--   Other zones       - everything else, folded away (click the heading)
-- The mark on a heading cycles that list: nearest, highest level, lowest level.
-- Finished objective lines are hidden; only what's left to do shows.
-- Each quest has a level badge in its difficulty color.
-- Dims in combat.
-- "Nearest" uses Questie's locations of the mobs, objects and turn-in NPCs
-- (falls back to the quest log's zone headings without Questie).
-- Left-click a quest to open the map, right-click to open the quest log.
-- A fight uses a click cover that presses the game's own map and quest log
-- buttons, because the quest row cannot open those then. The list still
-- shows and scrolls during a fight, including in a dungeon and after a reload. Shift-click
-- pastes the quest into chat. A quest that needs an item from your bags
-- gets that item on the row: click it to use it, including during a fight.
-- Shift-drag the title to move.

local ADDON, ns = ...

local WIDTH = 250
local P = "|cff66ccffZyde_Forever|r: "

local function on() return ns.F("questTracker") end
local function db() ZydeForeverDB = ZydeForeverDB or {} return ZydeForeverDB end
local safe, isSecret = ns.safe, ns.isSecret
local function plain(v) if isSecret(v) then return nil end return v end

local DB, ZDB -- QuestieDB, ZoneDB

---------------------------------------------------------------------------
-- Where you are: Questie's area ID, the map, and your position (0-100)
---------------------------------------------------------------------------
local function playerZone()
	local map = safe(C_Map.GetBestMapForUnit, "player")
	for _ = 1, 3 do -- caves and city districts: step up to their zone
		local info = map and safe(C_Map.GetMapInfo, map)
		if not info or not Enum or not Enum.UIMapType or (info.mapType or 0) <= Enum.UIMapType.Zone then break end
		if not info.parentMapID or info.parentMapID == 0 then break end
		map = info.parentMapID
	end
	if not map then return nil end
	local area = ZDB and ZDB.GetAreaIdByUiMapId and safe(ZDB.GetAreaIdByUiMapId, ZDB, map)
	local px, py
	local pos = safe(C_Map.GetPlayerMapPosition, map, "player")
	if pos and pos.GetXY then
		local x, y = pos:GetXY()
		if type(x) == "number" and not isSecret(x) and not isSecret(y) then px, py = x * 100, y * 100 end
	end
	local w, h -- the map's size in yards (nil if the game doesn't say)
	if C_Map.GetMapWorldSize then w, h = safe(C_Map.GetMapWorldSize, map) end
	if not (type(w) == "number" and w > 0 and type(h) == "number" and h > 0) then w, h = nil, nil end
	return area, px, py, map, w, h
end

-- Distance in yards (or map units if the map size is unknown) to the
-- nearest of `points` ({ {x, y}, ... } in 0-100).
local function nearest(points, px, py, w, h)
	local best, bestPt
	for _, pt in ipairs(points) do
		local x, y = pt[1], pt[2]
		if type(x) == "number" and type(y) == "number" and x > 0 then
			local dx, dy = (x - px) / 100 * (w or 100), (y - py) / 100 * (h or 100)
			local d = dx * dx + dy * dy
			if not best or d < best then best, bestPt = d, pt end
		end
	end
	return best and math.sqrt(best) or nil, bestPt
end

-- Spawn points of an NPC (or object) in an area, from Questie.
local function spawnsOf(kind, id, area)
	if not (DB and id) then return nil end
	local q = kind == "object" and DB.QueryObjectSingle or DB.QueryNPCSingle
	local spawns = q and safe(q, id, "spawns")
	return type(spawns) == "table" and spawns[area] or nil
end

---------------------------------------------------------------------------
-- The quest log, sorted into groups
---------------------------------------------------------------------------
local function objectivesOf(questID, logIndex)
	local out = {}
	local list = C_QuestLog.GetQuestObjectives and safe(C_QuestLog.GetQuestObjectives, questID)
	if type(list) == "table" then
		for _, o in ipairs(list) do
			if type(o.text) == "string" and not isSecret(o.text) then
				out[#out + 1] = { text = o.text, done = o.finished and true or false }
			end
		end
	elseif GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
		for i = 1, (safe(GetNumQuestLeaderBoards, logIndex) or 0) do
			local text, _, finished = GetQuestLogLeaderBoard(i, logIndex)
			if type(text) == "string" then out[#out + 1] = { text = text, done = finished and true or false } end
		end
	end
	return out
end

local function isComplete(questID, completeFlag, objectives)
	if completeFlag == 1 or completeFlag == true then return true end
	if C_QuestLog.IsComplete and safe(C_QuestLog.IsComplete, questID) == true then return true end
	if C_QuestLog.ReadyForTurnIn and safe(C_QuestLog.ReadyForTurnIn, questID) == true then return true end
	return false
end

-- Distance to what's left: the turn-in NPC when ready, otherwise the
-- nearest spawn of any unfinished objective. nil = nothing in this zone.
local function questDistance(questID, ready, area, px, py, w, h)
	if not (DB and area and px) then return nil end
	local quest = safe(DB.GetQuest, questID)
	if type(quest) ~= "table" then return nil end
	local best, bestPt
	local function consider(points)
		if not points then return end
		local d, pt = nearest(points, px, py, w, h)
		if d and (not best or d < best) then best, bestPt = d, pt end
	end
	if ready then
		local f = quest.Finisher or {}
		if type(f.NPC) == "table" then for _, id in ipairs(f.NPC) do consider(spawnsOf("npc", id, area)) end end
		if type(f.GameObject) == "table" then for _, id in ipairs(f.GameObject) do consider(spawnsOf("object", id, area)) end end
		return best, bestPt
	end
	for _, list in ipairs({ quest.Objectives or {}, quest.SpecialObjectives or {} }) do
		for _, obj in pairs(list) do
			if not obj.Completed and type(obj.spawnList) == "table" then
				for _, spawnData in pairs(obj.spawnList) do
					consider(type(spawnData.Spawns) == "table" and spawnData.Spawns[area] or nil)
				end
			end
		end
	end
	return best, bestPt
end

-- An elite (group) quest: the game's quest tag, its "suggested group" size, or Questie's data.
local QuestieDB
local function isElite(questID, info, tag)
	if type(tag) == "string" and tag ~= "" then return true end -- classic log: "Elite", "Group", "Dungeon"...
	if info and (plain(info.suggestedGroup) or 0) > 1 then return true end
	if C_QuestLog.GetQuestTagInfo then
		local t = safe(C_QuestLog.GetQuestTagInfo, questID)
		if t and (plain(t.isElite) or plain(t.tagID) == 1 or plain(t.tagName) == (ELITE or "Elite")) then return true end
	end
	if QuestieDB == nil then
		QuestieDB = QuestieLoader and QuestieLoader.ImportModule and safe(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB") or false
	end
	if QuestieDB and QuestieDB.IsGroupQuest and safe(QuestieDB.IsGroupQuest, questID) then return true end
	return false
end

local function readLog()
	local quests = {}
	local area, px, py, map, w, h = playerZone()
	local zoneName = GetRealZoneText and GetRealZoneText()
	local header
	local n = C_QuestLog.GetNumQuestLogEntries and (safe(C_QuestLog.GetNumQuestLogEntries) or 0) or (safe(GetNumQuestLogEntries) or 0)
	for i = 1, n do
		local title, level, isHeader, completeFlag, questID, info, tag
		if C_QuestLog.GetInfo then
			info = safe(C_QuestLog.GetInfo, i)
			if info then
				title, level, isHeader, questID = info.title, info.level, info.isHeader, info.questID
				if info.isHidden then title = nil end
			end
		else
			local t, l, tg, h2, _, c, _, id = GetQuestLogTitle(i)
			title, level, isHeader, completeFlag, questID, tag = t, l, h2, c, id, tg
			-- (third value: the tag, or the suggested group size on some clients)
			if type(tag) == "number" then info, tag = { suggestedGroup = tag }, nil end
		end
		if isHeader then
			header = title
		elseif title and questID then
			local objectives = objectivesOf(questID, i)
			local ready = isComplete(questID, completeFlag, objectives)
			local dist, pt = questDistance(questID, ready, area, px, py, w, h)
			-- The log writes an elite as "29+". The number is the level; the + is only the badge.
			local elite = isElite(questID, info, tag)
			if not isSecret(level) and type(level) == "string" then
				if level:find("+", 1, true) then elite = true end
				local digits = level:match("^(%d+)")
				level = digits and tonumber(digits) or level
			end
			quests[#quests + 1] = {
				index = i, questID = questID, title = title, level = level, ready = ready,
				elite = elite,
				objectives = objectives, dist = dist, map = pt and map, x = pt and pt[1], y = pt and pt[2],
				here = dist ~= nil or (header ~= nil and header == zoneName),
			}
		end
	end
	local groups = { ready = {}, here = {}, other = {} }
	for _, q in ipairs(quests) do
		local g = q.ready and groups.ready or (q.here and groups.here or groups.other)
		g[#g + 1] = q
	end
	return groups, #quests
end

-- Level first. Same level: the closer quest stays above. A secret level
-- cannot be compared, so it sorts after a plain one.
local function questLevel(q)
	local n = q.level
	if isSecret(n) or type(n) ~= "number" then return nil end
	return n
end

local function byLevel(highFirst)
	return function(a, b)
		local al, bl = questLevel(a), questLevel(b)
		if al ~= nil and bl ~= nil and al ~= bl then
			if highFirst then return al > bl end
			return al < bl
		end
		-- Only when one quest has a level and the other does not. Saying
		-- "this one wins" for two equal levels makes the sort abort.
		if (al ~= nil) ~= (bl ~= nil) then return al ~= nil end
		if a.dist and b.dist then return a.dist < b.dist end
		if a.dist or b.dist then return a.dist ~= nil end
		if type(a.title) == "string" and type(b.title) == "string" then return a.title < b.title end
		return false
	end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
-- The game's own tracker fonts, by size.
local FONTS = {
	[14] = "GameFontNormalLarge", [13] = "GameFontHighlight", [12] = "GameFontNormal",
	[11] = "GameFontHighlightSmall", [10] = "GameFontHighlightSmall",
}
-- Text size (the slider in /zyde): the tracker's own copies of those fonts, scaled
-- from 13 (the quest titles' size); spacing and width scale with them.
local BASE_FONT = 13
local fontObjs = {}
local function fontSize() return tonumber(db().questTrackerFont) or BASE_FONT end
local scale = 1 -- (set by applyFonts)
local function Q(n) return math.floor(n * scale + 0.5) end
local function font(fs, size)
	local fo = fontObjs[size]
	if not fo then
		fo = CreateFont("ZydeForeverQuestFont" .. size)
		fo:CopyFontObject(FONTS[size] or "GameFontHighlight")
		fontObjs[size] = fo
	end
	fs:SetFontObject(fo)
	return fs
end
local GOLD = { 1, 0.82, 0 }

local frame = CreateFrame("Frame", "ZydeForeverQuestTracker", UIParent)
frame:SetSize(WIDTH, 40)
frame:SetFrameStrata("LOW")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:Hide()

local title = CreateFrame("Button", nil, frame)
title:SetPoint("TOPLEFT")
title:SetPoint("TOPRIGHT")
title:SetHeight(20)
title.text = font(title:CreateFontString(nil, "OVERLAY"), 14)
title.text:SetPoint("LEFT", 6, 0)
title.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
title.count = font(title:CreateFontString(nil, "OVERLAY"), 11)
title.count:SetPoint("LEFT", title.text, "RIGHT", 6, 0)
title.count:SetTextColor(0.6, 0.6, 0.65)
title.line = title:CreateTexture(nil, "ARTWORK")
title.line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)
title.line:SetHeight(1)
title.line:SetPoint("BOTTOMLEFT", 6, 0)
title.line:SetPoint("BOTTOMRIGHT", -40, 0)
title.text:SetText("Quests")
title:RegisterForDrag("LeftButton")
title:SetScript("OnDragStart", function()
	if InCombatLockdown() then return end
	if IsShiftKeyDown() then frame:StartMoving() end
end)
-- Always held by its top-right corner. (After a drag the game may anchor it by its bottom or centre;
-- then each refresh grew it upward, which made room for more, and it kept growing on every click.)
local function anchorTop(save)
	local right, top = frame:GetRight(), frame:GetTop()
	if not (right and top) then return end
	frame:ClearAllPoints()
	frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right, top)
	if save then db().questTrackerPos = { point = "TOPRIGHT", rel = "BOTTOMLEFT", x = right, y = top } end
end
title:SetScript("OnDragStop", function()
	frame:StopMovingOrSizing()
	anchorTop(true)
end)
title:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("Quests")
	GameTooltip:AddLine("Click a quest to open the map, right-click to open the quest log. Click a group heading to fold it.", 1, 1, 1, true)
	GameTooltip:AddLine("Shift-drag here to move the tracker.", 0.7, 0.7, 0.7, true)
	GameTooltip:AddLine("Mouse wheel over the list scrolls it when it's too long for the screen.", 0.7, 0.7, 0.7, true)
	GameTooltip:Show()
end)
title:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- Black wash behind the list. + and - on the header step it by 20%.
local trackerBg = frame:CreateTexture(nil, "BACKGROUND")
trackerBg:SetAllPoints()
trackerBg:SetColorTexture(0, 0, 0, 1)
local function trackerBgAlpha()
	local n = tonumber(db().questTrackerBg) or 0
	n = math.floor(n * 5 + 0.5) / 5
	if n < 0 then n = 0 end
	if n > 1 then n = 1 end
	return n
end
local function applyTrackerBg()
	local n = trackerBgAlpha()
	trackerBg:SetAlpha(n)
	trackerBg:SetShown(n > 0)
end
local function opacityButton(text, x, delta)
	local b = CreateFrame("Button", nil, title)
	b:SetSize(16, 16)
	b:SetPoint("RIGHT", x, 0)
	b.label = font(b:CreateFontString(nil, "OVERLAY"), 14)
	b.label:SetPoint("CENTER")
	b.label:SetText(text)
	b.label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	b:SetScript("OnClick", function()
		local n = trackerBgAlpha() + delta
		if n < 0 then n = 0 end
		if n > 1 then n = 1 end
		db().questTrackerBg = n
		applyTrackerBg()
	end)
	b:SetScript("OnEnter", function(self)
		local n = math.floor(trackerBgAlpha() * 100 + 0.5)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine(delta > 0 and "Darker" or "Lighter")
		GameTooltip:AddLine("Black background, " .. n .. "%. Each click changes it by 20%.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end
opacityButton("+", -4, 0.2)
opacityButton("-", -22, -0.2)

---------------------------------------------------------------------------
-- The list scrolls: the tracker grows with its quests until it would run off
-- the bottom of the screen, then the mouse wheel scrolls it (a thin bar on
-- the right shows where you are). It stops at two-thirds of the screen by default;
-- /zyde questheight <pixels> sets another cap (0 = down to the bottom of the screen).
---------------------------------------------------------------------------
local TOP_GAP, BOTTOM_MARGIN, MIN_VIEW = 24, 40, 120
local scroll = CreateFrame("ScrollFrame", nil, frame)
scroll:SetPoint("TOPLEFT", 0, -TOP_GAP)
scroll:SetPoint("TOPRIGHT", 0, -TOP_GAP)
scroll:SetHeight(1)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(WIDTH, 1)
scroll:SetScrollChild(content)

local bar = scroll:CreateTexture(nil, "OVERLAY")
bar:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.45)
bar:SetWidth(2)
bar:Hide()

-- Sizes and the scroll offset can be secret in a dungeon fight. Keep the
-- last plain numbers so the bar and the wheel still have something to use.
local lastView, lastList, lastPos = 1, 1, 0
local function plainNum(v)
	if isSecret(v) or type(v) ~= "number" then return nil end
	return v
end
local function rememberScroll()
	local view = plainNum(scroll:GetHeight())
	local list = plainNum(content:GetHeight())
	local pos = plainNum(scroll:GetVerticalScroll())
	if view then lastView = view end
	if list then lastList = list end
	if pos then lastPos = pos end
end
local function maxScroll()
	rememberScroll()
	return math.max(0, lastList - lastView)
end
local function updateBar()
	rememberScroll()
	local view, total = lastView, lastList
	if total <= view + 1 then bar:Hide() return end
	local span = maxScroll()
	if span <= 0 then bar:Hide() return end
	local h = math.max(16, view * view / total)
	local pos = (view - h) * (lastPos / span)
	bar:ClearAllPoints()
	bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -1, -pos)
	bar:SetHeight(h)
	bar:Show()
end
local placeShownItems -- (the use buttons sit above the list; scrolling moves them with it)
local function fightLocked()
	local locked = InCombatLockdown()
	if isSecret(locked) then return true end
	return locked and true or false
end
local function scrollTo(v)
	-- With secure buttons in the list the game refuses to scroll it in a fight.
	if fightLocked() and scroll.IsProtected and scroll:IsProtected() then return end
	local n = plainNum(v)
	if n then scroll:SetVerticalScroll(math.max(0, math.min(maxScroll(), n))) end
	rememberScroll()
	updateBar()
	if placeShownItems then placeShownItems() end
end
scroll:EnableMouse(true)
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(_, delta)
	local step = plainNum(delta) or 0
	rememberScroll()
	scrollTo(lastPos - step * 40)
end)
-- Rows, covers, and item buttons sit on top of the list, so the wheel has
-- to be passed back to the scroll frame.
local function passQuestWheel(_, delta)
	local wheel = scroll:GetScript("OnMouseWheel")
	if wheel then wheel(scroll, delta) end
end
content:EnableMouseWheel(true)
content:SetScript("OnMouseWheel", passQuestWheel)

-- How tall the list may be: down to near the bottom of the screen, or less.
local function viewLimit()
	local top = frame:GetTop()
	local room = top and (top - TOP_GAP - BOTTOM_MARGIN) or 500
	-- questTrackerMaxHeight: pixels; -1 = down to the bottom of the screen; unset = two-thirds of it
	local cap = tonumber(db().questTrackerMaxHeight)
	if not cap or cap == 0 then cap = math.floor((UIParent:GetHeight() or 900) * 2 / 3) end
	if cap > 0 then room = math.min(room, cap) end
	return math.max(MIN_VIEW, room)
end

local function place()
	local p = db().questTrackerPos
	frame:ClearAllPoints()
	if p then
		frame:SetPoint(p.point, UIParent, p.rel or p.point, p.x, p.y)
		-- a position saved by an older version (bottom/centre anchor): hold it by its top from now on
		if not (p.point == "TOPRIGHT" and p.rel == "BOTTOMLEFT") then anchorTop(true) end
	else
		frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -300)
	end
end

-- Row pools: group headings and quest rows (title + objective lines).
local heads, rows = {}, {}

local function folded(key) return (db().questFold or {})[key] end
local function setFold(key, v)
	db().questFold = db().questFold or {}
	db().questFold[key] = v and true or false
end

-- Each heading cycles nearest, then highest level, then lowest level.
local SORT_NEXT = { low = "dist", dist = "high", high = "low" }
-- (small game icons, not "•" "↓" "↑": the game's font has none of those and draws an empty box)
local SORT_MARK = {
	dist = "|TInterface\\COMMON\\Indicator-Gray:12:12|t",
	high = "|TInterface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up:14:14|t",
	low = "|TInterface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up:14:14|t",
}
local SORT_TIP = { dist = "Nearest first", high = "Highest level first", low = "Lowest level first" }
local SORT_NEXT_TIP = { dist = "Click for highest level", high = "Click for lowest level", low = "Click for nearest" }
local function sortMode(key)
	local v = (db().questLevelSort or {})[key]
	if v == "high" or v == "dist" then return v end
	return "low"
end
local function setSortMode(key, mode)
	db().questLevelSort = db().questLevelSort or {}
	db().questLevelSort[key] = mode
end

local refresh -- forward

local function headRow(i)
	local h = heads[i]
	if h then return h end
	h = CreateFrame("Button", nil, content)
	h.sort = CreateFrame("Button", nil, h)
	h.sort:SetSize(16, 16)
	h.sort:SetPoint("RIGHT", -2, 0)
	h.sort:RegisterForClicks("LeftButtonUp")
	h.sort.label = font(h.sort:CreateFontString(nil, "OVERLAY"), 12)
	h.sort.label:SetPoint("CENTER")
	h.sort.label:SetTextColor(1, 0.9, 0.55)
	h.sort:SetScript("OnClick", function(self)
		local key = self:GetParent().key
		setSortMode(key, SORT_NEXT[sortMode(key)])
		refresh()
	end)
	h.sort:SetScript("OnEnter", function(self)
		local mode = sortMode(self:GetParent().key)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(SORT_TIP[mode], 1, 0.9, 0.55)
		GameTooltip:AddLine(SORT_NEXT_TIP[mode], 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	h.sort:SetScript("OnLeave", function() GameTooltip:Hide() end)
	h.text = font(h:CreateFontString(nil, "OVERLAY"), 12)
	h.text:SetPoint("LEFT", 6, 0)
	h.text:SetPoint("RIGHT", h.sort, "LEFT", -2, 0)
	h.text:SetJustifyH("LEFT")
	h.text:SetWordWrap(false)
	h:SetScript("OnClick", function(self) setFold(self.key, not folded(self.key)) refresh() end)
	h:EnableMouseWheel(true)
	h:SetScript("OnMouseWheel", passQuestWheel)
	h.sort:EnableMouseWheel(true)
	h.sort:SetScript("OnMouseWheel", passQuestWheel)
	heads[i] = h
	return h
end

---------------------------------------------------------------------------
-- Left-click opens the map. Right-click opens that quest in the quest log.
-- During a fight a click cover does this, because the quest row cannot.
---------------------------------------------------------------------------
local function trackedQuest()
	local id = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and safe(C_SuperTrack.GetSuperTrackedQuestID)
	return plain(id)
end

local function toggleTrack(q)
	if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID) then return end
	if trackedQuest() == q.questID then
		pcall(C_SuperTrack.SetSuperTrackedQuestID, 0)
	else
		if C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, q.questID) end
		pcall(C_SuperTrack.SetSuperTrackedQuestID, q.questID)
	end
	if PlaySound and SOUNDKIT and SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_ON then
		PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_ON)
	end
	refresh()
end

-- The same link the quest log copies. Prefer the game's own link, and build
-- one only if that call doesn't know this client.
local function questLink(q)
	local id = plain(q.questID)
	if type(id) ~= "number" then return end
	local index = plain(q.index)
	if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
		local got = plain(safe(C_QuestLog.GetLogIndexForQuestID, id))
		if type(got) == "number" then index = got end
	end
	local function matches(link)
		return type(link) == "string" and link:find("|Hquest:" .. id .. ":", 1, true) ~= nil
	end
	if GetQuestLink then
		local byID = plain(safe(GetQuestLink, id))
		if matches(byID) then return byID end
		if type(index) == "number" then
			local byIndex = plain(safe(GetQuestLink, index))
			if matches(byIndex) then return byIndex end
		end
	end
	local title = plain(q.title)
	if type(title) ~= "string" or title == "" then return end
	local level = plain(q.level)
	if type(level) ~= "number" then level = 0 end
	local hex = "ffffff00"
	if level > 0 and GetQuestDifficultyColor then
		local c = safe(GetQuestDifficultyColor, level)
		local r = type(c) == "table" and plain(c.r)
		local g = type(c) == "table" and plain(c.g)
		local b = type(c) == "table" and plain(c.b)
		if type(r) == "number" and type(g) == "number" and type(b) == "number" then
			hex = format("ff%02x%02x%02x", r * 255, g * 255, b * 255)
		end
	end
	return format("|c%s|Hquest:%d:%d|h[%s]|h|r", hex, id, level, title)
end

local function linkQuest(q)
	local link = questLink(q)
	if not link then return end
	if ChatEdit_InsertLink and plain(safe(ChatEdit_InsertLink, link)) then return end
	if ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end

local function openInLog(q)
	-- Several ways, as clients differ; stop at the first that opens the log.
	local function logOpen()
		local f = _G.QuestLogFrame or _G.QuestLogExFrame
		if f and f:IsShown() then return true end
		local w = _G.WorldMapFrame
		return w and w:IsShown() and _G.QuestMapFrame and _G.QuestMapFrame:IsShown() or false
	end
	-- The quest's place in the log now (it moves as quests come and go).
	local index = q.index
	if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
		index = ns.safe(C_QuestLog.GetLogIndexForQuestID, q.questID) or index
	end
	-- Classic-style quest log: select the quest, then show the log.
	local f = _G.QuestLogFrame
	if f and SelectQuestLogEntry then
		pcall(SelectQuestLogEntry, index)
		if not f:IsShown() then
			if ShowUIPanel then pcall(ShowUIPanel, f) end
			if not f:IsShown() and ToggleQuestLog then pcall(ToggleQuestLog) end
		end
		if _G.QuestLog_SetSelection then pcall(_G.QuestLog_SetSelection, index) end
		if _G.QuestLog_Update then pcall(_G.QuestLog_Update) end
		if logOpen() then return end
	end
	if _G.QuestLog_OpenToQuest then
		pcall(_G.QuestLog_OpenToQuest, index)
		if logOpen() then return end
		pcall(_G.QuestLog_OpenToQuest, q.questID)
		if logOpen() then return end
	end
	-- Newer quest log on the map.
	if _G.QuestMapFrame_OpenToQuestDetails then
		pcall(_G.QuestMapFrame_OpenToQuestDetails, q.questID)
		if logOpen() then return end
	end
	if _G.OpenQuestLog then pcall(_G.OpenQuestLog, q.questID) end
end

local function questRow(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, content)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	-- Soft gold band behind the quest the game is following.
	r.sel = r:CreateTexture(nil, "BACKGROUND")
	r.sel:SetPoint("TOPLEFT", 2, 1)
	r.sel:SetPoint("BOTTOMRIGHT", -2, 1)
	r.sel:SetColorTexture(1, 0.82, 0, 0.14)
	r.sel:Hide()
	r.selBar = r:CreateTexture(nil, "ARTWORK")
	r.selBar:SetPoint("TOPLEFT", 2, 1)
	r.selBar:SetPoint("BOTTOMLEFT", 2, 1)
	r.selBar:SetWidth(2)
	r.selBar:SetColorTexture(1, 0.82, 0, 0.9)
	r.selBar:Hide()
	-- Level badge: a small box in the difficulty color with the level in it.
	r.badge = r:CreateTexture(nil, "ARTWORK")
	r.badge:SetSize(20, 13)
	r.badge:SetPoint("TOPLEFT", 10, 0)
	r.badgeText = font(r:CreateFontString(nil, "OVERLAY"), 10)
	r.badgeText:SetPoint("CENTER", r.badge, "CENTER", 0, 0)
	r.badgeText:SetTextColor(1, 1, 1)
	r.title = font(r:CreateFontString(nil, "OVERLAY"), 13)
	r.title:SetPoint("TOPLEFT", r.badge, "TOPRIGHT", 5, 0)
	r.title:SetPoint("RIGHT", -6, 0)
	r.title:SetJustifyH("LEFT")
	r.title:SetWordWrap(false)
	r.title:SetTextColor(1, 1, 1)
	r.lines = {}
	r:SetScript("OnClick", function(self, button)
		local q = self.quest
		if not q then return end
		if IsShiftKeyDown() then linkQuest(q) return end
		-- The click cover handles this when it is shown. This is the fallback
		-- when the cover is not up. A fight blocks these calls.
		if InCombatLockdown() then return end
		if button == "RightButton" then openInLog(q)
		elseif ToggleWorldMap then pcall(ToggleWorldMap) end
	end)
	r:SetScript("OnEnter", function(self)
		self.title:SetAlpha(0.75)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine(self.quest and self.quest.title or "Quest")
		if self.quest and self.quest.elite then GameTooltip:AddLine("Elite quest: a group is suggested", 1, 0.82, 0) end
		GameTooltip:AddLine("Click: open the map.", 1, 1, 1, true)
		GameTooltip:AddLine("Right-click: open the quest log.", 1, 1, 1, true)
		GameTooltip:AddLine("Shift-click: paste it into chat.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function(self) self.title:SetAlpha(1) GameTooltip:Hide() end)
	r:EnableMouseWheel(true)
	r:SetScript("OnMouseWheel", passQuestWheel)
	rows[i] = r
	return r
end

local function lineOf(r, j)
	local fs = r.lines[j]
	if fs then return fs end
	fs = font(r:CreateFontString(nil, "OVERLAY"), 11)
	fs:SetJustifyH("LEFT")
	fs:SetTextColor(0.8, 0.8, 0.8)
	r.lines[j] = fs
	return fs
end

local function levelColor(level)
	local c = level and GetQuestDifficultyColor and GetQuestDifficultyColor(level)
	if c then return c.r, c.g, c.b end
	return 1, 0.82, 0
end

local GROUPS = {
	{ key = "ready", label = "Ready to turn in", color = { 0.4, 1, 0.4 } },
	{ key = "here", label = "This zone", color = { 1, 0.82, 0 } },
	{ key = "other", label = "Other zones", color = { 0.7, 0.7, 0.7 }, foldByDefault = true },
}

-- True when the item has a Use effect. A quest item you only have to hold
-- or turn in does not, so it gets no button.
local function hasUse(link)
	local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
	local getSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
	if not getSpell then return false end
	if id and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
	local name = id and safe(getSpell, id)
	if isSecret(name) then return false end
	if type(name) == "string" and name ~= "" then return true end
	name = safe(getSpell, link)
	if isSecret(name) then return false end
	return type(name) == "string" and name ~= ""
end

-- The item the quest log puts on its own tracker (a bomb, a disguise, a
-- beacon). nil when this quest has none, or the item has no Use effect.
-- showDone: keep it once the quest is finished, which is how the game
-- treats a turn-in item that you still have to use.
local function questSpecialItem(q)
	local index = plain(q.index)
	if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
		local got = plain(safe(C_QuestLog.GetLogIndexForQuestID, q.questID))
		if type(got) == "number" then index = got end
	end
	if type(index) ~= "number" or not GetQuestLogSpecialItemInfo then return end
	local link, texture, charges, showDone = safe(GetQuestLogSpecialItemInfo, index)
	if isSecret(link) or type(link) ~= "string" or link == "" or not hasUse(link) then return end
	if isSecret(texture) then texture = nil end
	if isSecret(charges) or type(charges) ~= "number" then charges = nil end
	if isSecret(showDone) then showDone = false end
	return { link = link, texture = texture, charges = charges, showDone = showDone and true or false, index = index }
end

local function updateItemCooldown(b)
	if not b or not b.logIndex or not GetQuestLogSpecialItemCooldown or not b.cd then return end
	local start, duration = safe(GetQuestLogSpecialItemCooldown, b.logIndex)
	if isSecret(start) or isSecret(duration) or type(start) ~= "number" or type(duration) ~= "number" then return end
	if start > 0 and duration > 0 then b.cd:SetCooldown(start, duration)
	elseif b.cd.Clear then b.cd:Clear()
	else b.cd:SetCooldown(0, 0) end
end

-- Secure, and parented to the scrolling list so the button stays on its
-- quest when the list moves. A button parented to the quest row itself
-- never receives the click: the row takes it. This client uses an item
-- on the mouse press, not the release.
local itemSerial = 0
local function createQuestItem()
	itemSerial = itemSerial + 1
	local b = CreateFrame("Button", "ZydeForeverQuestItem" .. itemSerial, content, "SecureActionButtonTemplate")
	b:SetSize(22, 22)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(60)
	b:RegisterForClicks("LeftButtonDown")
	b:EnableMouse(true)
	b:EnableMouseWheel(true)
	b:SetScript("OnMouseWheel", passQuestWheel)
	if b.SetMouseClickEnabled then b:SetMouseClickEnabled(true) end
	b:SetAttribute("type", "item")
	b:SetAttribute("type1", "item")
	b:SetAttribute("*type1", "item")
	b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
	local hl = b:GetHighlightTexture()
	if hl then hl:SetVertexColor(1, 1, 1, 0.3) end
	b.edge = b:CreateTexture(nil, "BACKGROUND")
	b.edge:SetPoint("TOPLEFT", -1, 1)
	b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
	b.edge:SetColorTexture(0, 0, 0, 0.95)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.count = font(b:CreateFontString(nil, "OVERLAY"), 10)
	b.count:SetPoint("BOTTOMRIGHT", 1, 0)
	b.count:SetTextColor(1, 1, 1)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cd:SetAllPoints()
	if b.cd.SetDrawEdge then b.cd:SetDrawEdge(false) end
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		local shown
		if self.logIndex and GameTooltip.SetQuestLogSpecialItem then
			shown = pcall(GameTooltip.SetQuestLogSpecialItem, GameTooltip, self.logIndex)
		end
		if not shown and self.link then shown = pcall(GameTooltip.SetHyperlink, GameTooltip, self.link) end
		if not shown then GameTooltip:AddLine(self.link or "Quest item") end
		GameTooltip:AddLine("Click to use.", 1, 1, 1)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b.t = 0
	b:SetScript("OnUpdate", function(self, elapsed)
		self.t = self.t + elapsed
		if self.t < 0.2 then return end
		self.t = 0
		updateItemCooldown(self)
	end)
	b:Hide()
	return b
end

-- The button rides the scrolling list, so it stays on its quest. It shows
-- only while its row is in view: a row scrolled past the top or bottom, or
-- a hidden tracker, would leave a live button elsewhere.
-- Secure click covers ride the list too. A click on one presses the game's
-- own map or quest log button, which a fight allows. /run is blocked during
-- a fight, and a hidden button ignores /click. Out of combat the cover lets
-- the click through, so the row can open the map on the left and that quest
-- in the log on the right.
local clickSerial = 0
local function mapClickButton()
	local cluster = _G.MinimapCluster
	local candidates = {
		cluster and cluster.ZoneTextButton,
		_G.MinimapZoneTextButton,
		_G.WorldMapMicroButton,
		_G.MiniMapWorldMapButton,
	}
	for _, btn in ipairs(candidates) do
		if btn and btn.Click and btn.IsVisible and btn:IsVisible() then return btn end
	end
end
-- Hide micro menu parks the quest log button under a hidden frame, and a
-- click on that does nothing. Keep the button shown and invisible so a
-- fight can still press it.
local function questLogClickButton()
	local btn = _G.QuestLogMicroButton
	if not btn then return nil end
	if btn:IsVisible() then return btn end
	if InCombatLockdown() then return nil end
	pcall(btn.SetParent, btn, UIParent)
	pcall(btn.ClearAllPoints, btn)
	pcall(btn.SetPoint, btn, "TOPLEFT", UIParent, "TOPLEFT", -120, 120)
	pcall(btn.SetAlpha, btn, 0)
	pcall(btn.EnableMouse, btn, false)
	pcall(btn.Show, btn)
	if btn:IsVisible() then return btn end
end
-- A named button can be pressed with /click LeftButton. The minimap map
-- button often has no name, so that one is pressed by frame instead.
local function armOneClick(b, suffix, btn)
	b:SetAttribute("macrotext" .. suffix, nil)
	b:SetAttribute("*macrotext" .. suffix, nil)
	b:SetAttribute("clickbutton" .. suffix, nil)
	b:SetAttribute("*clickbutton" .. suffix, nil)
	if not btn then
		b:SetAttribute("type" .. suffix, nil)
		b:SetAttribute("*type" .. suffix, nil)
		return
	end
	local name = btn.GetName and btn:GetName()
	if type(name) == "string" and name ~= "" and not name:find("%s") then
		local macro = "/click " .. name .. " LeftButton"
		b:SetAttribute("type" .. suffix, "macro")
		b:SetAttribute("*type" .. suffix, "macro")
		b:SetAttribute("macrotext" .. suffix, macro)
		b:SetAttribute("*macrotext" .. suffix, macro)
	else
		b:SetAttribute("type" .. suffix, "click")
		b:SetAttribute("*type" .. suffix, "click")
		b:SetAttribute("clickbutton" .. suffix, btn)
		b:SetAttribute("*clickbutton" .. suffix, btn)
	end
end
local function armQuestClick(b)
	-- Run the press on release. The map and quest log buttons act on release.
	b:SetAttribute("useOnKeyDown", false)
	armOneClick(b, "1", mapClickButton())
	armOneClick(b, "2", questLogClickButton())
end
local function fighting()
	local locked = InCombatLockdown()
	if isSecret(locked) then return true end
	return locked and true or false
end
local function questClickTakesMouse()
	local shift = IsShiftKeyDown()
	if isSecret(shift) then shift = false end
	return fighting() and not shift
end
local function rowInView(r)
	if not (r and r:IsShown() and frame:IsVisible()) then return false end
	local top, bottom = plain(r:GetTop()), plain(r:GetBottom())
	local viewTop, viewBottom = plain(scroll:GetTop()), plain(scroll:GetBottom())
	-- A dungeon fight can hide these positions. Leave the cover on so the
	-- wheel and the click still reach it.
	if not (top and bottom and viewTop and viewBottom) then return true end
	return top > viewBottom and bottom < viewTop
end
local function setQuestClickMouse()
	-- The game blocks EnableMouse on secure buttons during a fight. The covers
	-- are switched on by PLAYER_REGEN_DISABLED, just before that starts.
	if fighting() then return end
	local take = questClickTakesMouse()
	for _, r in ipairs(rows) do
		local visible = rowInView(r)
		if r.click and r.click:IsShown() then
			local onMouse = take and visible
			r.click:EnableMouse(onMouse)
			if r.click.SetMouseClickEnabled then r.click:SetMouseClickEnabled(onMouse) end
		end
		if r.item and r.item:IsShown() then
			r.item:EnableMouse(visible)
			if r.item.SetMouseClickEnabled then r.item:SetMouseClickEnabled(visible) end
		end
	end
end
local function createQuestClick()
	clickSerial = clickSerial + 1
	local b = CreateFrame("Button", "ZydeForeverQuestClick" .. clickSerial, content, "SecureActionButtonTemplate")
	-- Above the quest row. A cover parented to the row never sees the click.
	b:SetFrameStrata("DIALOG")
	b:SetFrameLevel(80)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:EnableMouse(true)
	b:EnableMouseWheel(true)
	b:SetScript("OnMouseWheel", passQuestWheel)
	if b.SetMouseClickEnabled then b:SetMouseClickEnabled(true) end
	armQuestClick(b)
	b:EnableMouse(false)
	if b.SetMouseClickEnabled then b:SetMouseClickEnabled(false) end
	-- OnClick belongs to the secure template: setting it here would replace the
	-- click armed above. Shift-click runs no secure action, only this paste.
	b:SetAttribute("shift-type1", "")
	b:SetAttribute("shift-type2", "")
	b:SetScript("PostClick", function(self)
		local q = self.row and self.row.quest
		local shift = IsShiftKeyDown()
		if q and not isSecret(shift) and shift then linkQuest(q) end
	end)
	b:SetScript("OnEnter", function(self)
		local row = self.row
		if row and row:GetScript("OnEnter") then row:GetScript("OnEnter")(row) end
	end)
	b:SetScript("OnLeave", function(self)
		local row = self.row
		if row and row:GetScript("OnLeave") then row:GetScript("OnLeave")(row) end
	end)
	b:Hide()
	return b
end

local function placeQuestClick(r)
	local b = r.click
	if not b or InCombatLockdown() then return end
	if not (r:IsShown() and frame:IsVisible()) then b:Hide() return end
	local left, right, top, bottom = r:GetLeft(), r:GetRight(), r:GetTop(), r:GetBottom()
	local viewTop, viewBottom = scroll:GetTop(), scroll:GetBottom()
	if not (left and right and top and bottom and viewTop and viewBottom) then b:Hide() return end
	-- A tall quest can hang past the bottom of the list and still be clickable.
	if top < viewBottom or bottom > viewTop then b:Hide() return end
	if top > viewTop then top = viewTop end
	if bottom < viewBottom then bottom = viewBottom end
	-- Leave the quest item button uncovered.
	if r.itemWanted then right = right - (Q(22) + 4) end
	if right <= left or top <= bottom then b:Hide() return end
	armQuestClick(b)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", r, "TOPLEFT", 0, top - r:GetTop())
	b:SetPoint("BOTTOMRIGHT", r, "TOPLEFT", right - r:GetLeft(), bottom - r:GetTop())
	local onMouse = questClickTakesMouse() and rowInView(r)
	b:EnableMouse(onMouse)
	if b.SetMouseClickEnabled then b:SetMouseClickEnabled(onMouse) end
	b:Show()
end

local function placeQuestItem(r)
	local b = r.item
	if not b or InCombatLockdown() then return end
	if not (r.itemWanted and r:IsShown() and frame:IsVisible()) then b:Hide() return end
	local right, top = r:GetRight(), r:GetTop()
	local viewTop, viewBottom = scroll:GetTop(), scroll:GetBottom()
	if not (right and top and viewTop and viewBottom) then b:Hide() return end
	local size = b:GetHeight() or 22
	if top > viewTop + 2 or top - size < viewBottom - 2 then b:Hide() return end
	b:ClearAllPoints()
	b:SetPoint("TOPRIGHT", r, "TOPRIGHT", -2, 1)
	b:EnableMouse(true)
	b:Show()
end

placeShownItems = function()
	-- A fight cannot move these buttons. They are parented to the list, so
	-- scrolling still carries them, and the mouse is turned off for any
	-- button whose quest has scrolled out of view.
	if InCombatLockdown() then
		setQuestClickMouse()
		return
	end
	for _, r in ipairs(rows) do
		if r.item then placeQuestItem(r) end
		if r.click then placeQuestClick(r) end
	end
end
frame:HookScript("OnShow", function() placeShownItems() end)
-- Shift-click still pastes the quest. While Shift is held the click covers
-- step aside so the quest row gets the click.
frame:HookScript("OnUpdate", function()
	local shift = IsShiftKeyDown()
	if isSecret(shift) then shift = false end
	shift = shift and true or false
	if frame.zydeShift == shift then return end
	frame.zydeShift = shift
	setQuestClickMouse()
end)
frame:HookScript("OnHide", function()
	if InCombatLockdown() then return end
	for _, r in ipairs(rows) do
		if r.item then r.item:Hide() end
		if r.click then r.click:Hide() end
	end
end)

local function applyItem(r, q)
	local item = questSpecialItem(q)
	local show = item and not (q.ready and not item.showDone)
	local inset = show and -(Q(22) + 6) or -6
	r.title:SetPoint("RIGHT", r, "RIGHT", inset, 0)
	if not r.item then
		if not show or InCombatLockdown() then return false end
		r.item = createQuestItem()
	end
	if InCombatLockdown() then return r.itemWanted and true or false end
	local b = r.item
	r.itemWanted = show and true or false
	if not show then b:Hide() return false end
	b.logIndex = item.index
	b.link = item.link
	b.icon:SetTexture(item.texture or 134400)
	if item.charges and item.charges > 1 then b.count:SetText(item.charges) b.count:Show() else b.count:Hide() end
	b:SetSize(Q(22), Q(22))
	b:SetAttribute("type", "item")
	b:SetAttribute("type1", "item")
	b:SetAttribute("*type1", "item")
	b:SetAttribute("item", item.link)
	b:SetAttribute("item1", item.link)
	b:SetAttribute("*item1", item.link)
	updateItemCooldown(b)
	return true -- (placeQuestItem shows it once the row is laid out and in view)
end

-- Once the quest buttons exist, a fight cannot move the rows, so only the
-- words change. A reload during a fight has no buttons yet, and the list
-- can still be built and shown.
local function layoutLocked()
	if not fightLocked() then return false end
	if frame.IsProtected and frame:IsProtected() then return true end
	for _, r in ipairs(rows) do
		if r.click or r.item then return true end
	end
	return false
end

local function paintQuestText()
	local groups = readLog()
	local byID = {}
	for _, g in ipairs(GROUPS) do
		for _, q in ipairs(groups[g.key]) do
			if q.questID then byID[q.questID] = q end
		end
	end
	local total = 0
	for _, g in ipairs(GROUPS) do total = total + #groups[g.key] end
	title.count:SetFormattedText("%d/%d", total, MAX_QUESTLOG_QUESTS or 20)
	for _, r in ipairs(rows) do
		local q = r:IsShown() and r.quest and byID[r.quest.questID]
		if q then
			r.quest = q
			r.title:SetText(q.title or "")
			local n = 0
			for _, o in ipairs(q.objectives) do
				if not o.done and not q.ready then
					n = n + 1
					local fs = r.lines[n]
					if fs and fs:IsShown() then fs:SetText("- " .. o.text) end
				end
			end
		end
	end
end

refresh = function()
	if not on() then
		if not layoutLocked() then frame:Hide() end
		return
	end
	if layoutLocked() then paintQuestText() return end
	local groups, total = readLog()
	for _, g in ipairs(GROUPS) do
		local mode = sortMode(g.key)
		if mode == "dist" then
			table.sort(groups[g.key], function(a, b)
				if a.dist and b.dist then return a.dist < b.dist end
				if a.dist or b.dist then return a.dist ~= nil end
				local al, bl = questLevel(a), questLevel(b)
				if al and bl and al ~= bl then return al < bl end
				if type(a.title) == "string" and type(b.title) == "string" then return a.title < b.title end
				return false
			end)
		else
			table.sort(groups[g.key], byLevel(mode == "high"))
		end
	end
	local tracked = trackedQuest() -- the quest the game is following
	title.count:SetFormattedText("%d/%d", total, MAX_QUESTLOG_QUESTS or 20)
	local y = 0 -- (from the top of the scrolling list)
	local hi, ri = 0, 0
	for _, g in ipairs(GROUPS) do
		local list = groups[g.key]
		if #list > 0 then
			hi = hi + 1
			local h = headRow(hi)
			h.key = g.key
			local isFolded = folded(g.key)
			if isFolded == nil then isFolded = g.foldByDefault or false end
			h.text:SetFormattedText("%s %s (%d)", isFolded and "+" or "-", g.label, #list)
			h.text:SetTextColor(g.color[1], g.color[2], g.color[3])
			local mode = sortMode(g.key)
			h.sort:SetSize(Q(16), Q(16))
			h.sort.label:SetText(SORT_MARK[mode])
			h.sort:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine(SORT_TIP[mode], 1, 0.9, 0.55)
				GameTooltip:AddLine(SORT_NEXT_TIP[mode], 0.8, 0.8, 0.8)
				GameTooltip:Show()
			end)
			h:SetHeight(Q(18))
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
			h:SetPoint("RIGHT", content, "RIGHT")
			h:SetScript("OnClick", function()
				local cur = folded(g.key)
				if cur == nil then cur = g.foldByDefault or false end
				setFold(g.key, not cur)
				refresh()
			end)
			h:Show()
			y = y - Q(18)
			if not isFolded then
				for _, q in ipairs(list) do
					ri = ri + 1
					local r = questRow(ri)
					r.quest = q
					local isTracked = tracked == q.questID
					r.sel:SetShown(isTracked)
					r.selBar:SetShown(isTracked)
					local lr, lg, lb = levelColor(q.level)
					r.badge:SetColorTexture(lr * 0.75, lg * 0.75, lb * 0.75, 0.9)
					-- elite (group) quests: "30+", as the game writes it
					r.badgeText:SetText((q.level and tostring(q.level) or "?") .. (q.elite and "+" or ""))
					r.title:SetText(q.title)
					r.badge:SetSize(Q(q.elite and 25 or 20), Q(13))
					local hasItem = applyItem(r, q)
					local ly, shown, lineH = -Q(15), 0, Q(12)
					-- A fixed width, so a long objective wraps and its real height is known.
					-- The item sits on the right of the title, so the lines stop short of it.
					local lineW = Q(WIDTH) - 4 - (Q(20) + 16) - 4 - (hasItem and Q(26) or 0)
					for _, o in ipairs(q.objectives) do
						if not o.done and not q.ready then
							shown = shown + 1
							local fs = lineOf(r, shown)
							fs:ClearAllPoints()
							fs:SetPoint("TOPLEFT", r, "TOPLEFT", Q(20) + 16, ly)
							fs:SetWidth(lineW)
							fs:SetText("- " .. o.text)
							fs:Show()
							ly = ly - math.max(lineH, math.ceil(fs:GetStringHeight()) + 1)
						end
					end
					for j = shown + 1, #r.lines do r.lines[j]:Hide() end
					local height = -ly + 4
					r:SetHeight(height)
					r:ClearAllPoints()
					r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
					r:SetPoint("RIGHT", content, "RIGHT", -4, 0) -- (room for the scroll bar)
					r:Show()
					if not r.click and not InCombatLockdown() then
						r.click = createQuestClick()
						r.click.row = r
					end
					if r.click then placeQuestClick(r) end
					if r.item then placeQuestItem(r) end
					y = y - height
				end
			end
			y = y - 4
		end
	end
	for i = hi + 1, #heads do heads[i]:Hide() end
	for i = ri + 1, #rows do
		rows[i]:Hide()
		rows[i].itemWanted = false
		if rows[i].item and not layoutLocked() then rows[i].item:Hide() end
		if rows[i].click and not layoutLocked() then rows[i].click:Hide() end
	end
	local listH = math.max(1, -y)
	content:SetHeight(listH)
	local view = math.min(listH, viewLimit())
	scroll:SetHeight(view)
	frame:SetHeight(TOP_GAP + view + 4)
	scrollTo(scroll:GetVerticalScroll()) -- (keep the place, within the new length)
	frame:SetShown(total > 0)
end

---------------------------------------------------------------------------
-- Text size: the fonts, then everything sized from them.
local function applyFonts()
	scale = fontSize() / BASE_FONT
	for size, fo in pairs(fontObjs) do
		local src = _G[FONTS[size] or "GameFontHighlight"]
		local path, _, flags = src and src:GetFont()
		if path then fo:SetFont(path, Q(size), flags or "") end
	end
	title:SetHeight(Q(20))
	TOP_GAP = Q(20) + 4
	scroll:SetPoint("TOPLEFT", 0, -TOP_GAP)
	scroll:SetPoint("TOPRIGHT", 0, -TOP_GAP)
	frame:SetWidth(Q(WIDTH))
	content:SetWidth(Q(WIDTH))
end

---------------------------------------------------------------------------
-- In combat the tracker dims to 30% (mouse over it to read it), and comes
-- back 3 seconds after the fight.
---------------------------------------------------------------------------
-- Moved: the room below it changed, so fit the list again.
title:HookScript("OnDragStop", function() refresh() end)

local FIGHT_ALPHA, AFTER = 0.3, 3
local lastFight, alpha = 0, 1
local settled, idle = false, 0
frame:SetScript("OnUpdate", function(self, elapsed)
	-- Keep the fight covers armed even if the combat event was missed.
	if frame.zydeFight ~= fighting() then
		frame.zydeFight = fighting()
		setQuestClickMouse()
	end
	-- Nothing fading: look again 10 times a second, not every frame.
	if settled then
		idle = idle + elapsed
		if idle < 0.1 then return end
		idle = 0
	end
	if UnitAffectingCombat("player") then lastFight = GetTime() end
	local goal = (GetTime() - lastFight < AFTER and not self:IsMouseOver()) and FIGHT_ALPHA or 1
	settled = alpha == goal
	if settled then return end
	-- Dim gently, come back quickly.
	local step = elapsed * (goal > alpha and 5 or 2)
	alpha = goal > alpha and math.min(goal, alpha + step) or math.max(goal, alpha - step)
	self:SetAlpha(alpha)
end)

---------------------------------------------------------------------------
-- The game's own tracker steps aside while this one is on
---------------------------------------------------------------------------
local hideBlizzard
local hooked = {}
-- The game can put its tracker back after we hid it (its UI loads late, or gets moved back to the
-- screen on a /reload): hide it again whenever it's moved back or shown.
local function watch(f)
	if hooked[f] then return end
	hooked[f] = true
	local function again() C_Timer.After(0, hideBlizzard) end
	if f.SetParent then hooksecurefunc(f, "SetParent", function(_, parent)
		if parent ~= _G.ZydeForeverHidden then again() end
	end) end
	if f.HookScript then f:HookScript("OnShow", function(self)
		if self:GetParent() ~= _G.ZydeForeverHidden then again() end
	end) end
end

hideBlizzard = function()
	if InCombatLockdown() or not on() then return end
	for _, f in ipairs({ _G.ObjectiveTrackerFrame, _G.QuestWatchFrame, _G.WatchFrame }) do
		if f then
			ns.stash(f)
			watch(f)
		end
	end
end

local pending = false
local function refreshSoon()
	if pending then return end
	pending = true
	C_Timer.After(0.2, function() pending = false refresh() end)
end

-- Questie's own tracker: off while this one is on (Questie's "Enable Tracker"
-- setting). Turned back on only if Zyde was the one that turned it off.
local function setQuestieTracker(wantOff)
	local Q = rawget(_G, "Questie")
	local p = type(Q) == "table" and Q.db and Q.db.profile
	if type(p) ~= "table" then return end
	if wantOff then
		if p.trackerEnabled then
			p.trackerEnabled = false
			db().questieTrackerOff = true
		end
		-- (already built this session: its next update hides it; hide it now too)
		local ok, T = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieTracker")
		if ok and type(T) == "table" and T.started and T.Update then pcall(T.Update, T) end
		local base = rawget(_G, "Questie_BaseFrame")
		if base and base:IsShown() and not InCombatLockdown() then base:Hide() end
	elseif db().questieTrackerOff then
		p.trackerEnabled = true
		db().questieTrackerOff = nil
		print(P .. "Questie's quest tracker comes back after a /reload")
	end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		-- the game's tracker loading after login: hide it as it arrives
		if type(name) == "string" and name:find("^Blizzard_") and (name:find("Tracker") or name:find("Watch")) then
			C_Timer.After(0, hideBlizzard)
		end
		return
	end
	if event == "PLAYER_LOGIN" then
		if QuestieLoader then
			-- before Questie starts its tracker (it does so after login)
			pcall(setQuestieTracker, on())
		end
		if QuestieLoader and QuestieLoader.ImportModule then
			DB = select(2, pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB"))
			ZDB = select(2, pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB"))
			if type(DB) ~= "table" then DB = nil end
			if type(ZDB) ~= "table" then ZDB = nil end
		end
		applyFonts()
		applyTrackerBg()
		if not on() then return end
		place()
		for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_UPDATE", "UNIT_QUEST_LOG_CHANGED", "ZONE_CHANGED_NEW_AREA",
			"ZONE_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_LEVEL_UP", "SUPER_TRACKING_CHANGED",
			"GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do
			pcall(ev.RegisterEvent, ev, e)
		end
		-- Re-sort as you move, so two quests of the same level stay nearest-first.
		C_Timer.NewTicker(3, function() if on() then refresh() end end)
		hideBlizzard()
		refreshSoon()
		-- The minimap and the micro menu finish laying out after login.
		-- Arm the fight clicks again once those buttons have settled.
		C_Timer.After(1.5, function() if on() then refresh() end end)
		return
	end
	if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then hideBlizzard() end
	-- A fight cannot move the click covers, so they are placed beforehand and
	-- only take the mouse once the fight starts.
	if event == "PLAYER_REGEN_DISABLED" then
		frame.zydeFight = true
		for _, r in ipairs(rows) do
			if r.click and r.click:IsShown() then
				r.click:EnableMouse(true)
				if r.click.SetMouseClickEnabled then r.click:SetMouseClickEnabled(true) end
			end
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		frame.zydeFight = false
		setQuestClickMouse()
	end
	refreshSoon()
end)

ns.OnFeatureChanged(function(key)
	if key ~= "questTracker" then return end
	if on() then
		if not InCombatLockdown() then place() end
		applyTrackerBg()
		hideBlizzard()
		refresh()
	elseif not InCombatLockdown() then
		frame:Hide()
	end
	if QuestieLoader then pcall(setQuestieTracker, on()) end
end)

ns.QuestTracker = {
	-- The /zyde window's text size slider.
	GetFontSize = fontSize,
	SetFontSize = function(size)
		db().questTrackerFont = (size ~= BASE_FONT) and size or nil
		applyFonts()
		if on() then refresh() end
	end,
	-- /zyde questheight <pixels>: the tallest the list gets before it scrolls (0 = down to the screen's bottom).
	SetMaxHeight = function(px)
		if not px then
			local cap = tonumber(db().questTrackerMaxHeight)
			print(P .. "quest list height: " .. ((cap and cap > 0) and (cap .. " pixels")
				or (cap and cap < 0) and "down to the bottom of the screen" or "two-thirds of the screen (default)")
				.. ". /zyde questheight <pixels> to change it (0 = to the bottom of the screen)")
			return
		end
		db().questTrackerMaxHeight = px > 0 and px or -1
		refresh()
		print(P .. "quest list " .. (px > 0 and ("now scrolls past " .. px .. " pixels") or "now runs to the bottom of the screen"))
	end,
	ResetPosition = function()
		db().questTrackerPos = nil
		place()
		refresh()
		print(P .. "quest tracker moved back to its default spot")
	end,
}
