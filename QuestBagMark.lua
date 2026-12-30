-- Quest borders on bag slots. Item objectives in the log have no item id.
-- Questie's database supplies ids when it is loaded. A Forever quest Questie
-- does not know still matches: any log line for a quest in the log, whatever
-- its type, and the quest title. "Boar Ribs: 2/8" matches that item. A
-- sentence such as "Take Hol'anyee's Big Book of Big Lizards to ..." matches
-- because it contains the item name. The reagent bag and the keyring use the
-- same item id. Pink: the quest is in the log. Light purple: a quest item or
-- a starter for a quest that is not in the log. Not as important keeps its
-- own purple and is drawn by BagWindow, not here.

local _, ns = ...

local HAVE_R, HAVE_G, HAVE_B = 1, 0.35, 0.6
local LIGHT_R, LIGHT_G, LIGHT_B = 0.84, 0.74, 1
local SELL_R, SELL_G, SELL_B = 0.2, 0.9, 0.95
local THICK = 2

ns.BagQuestColors = {
	have = { HAVE_R, HAVE_G, HAVE_B },
	light = { LIGHT_R, LIGHT_G, LIGHT_B },
	discard = { SELL_R, SELL_G, SELL_B },
}

local haveIds, haveNames, haveTexts = {}, {}, {}
local needNames = false

local function norm(text)
	if type(text) ~= "string" or text == "" or ns.isSecret(text) then return nil end
	local s = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	s = s:lower()
	s = s:gsub("\226\128\152", "'"):gsub("\226\128\153", "'")
	s = s:gsub("`", "'"):gsub("´", "'")
	s = s:gsub("%s+", " ")
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" then return nil end
	return s
end

local function addName(text)
	local s = norm(text)
	if not s then return end
	haveTexts[#haveTexts + 1] = s
	local name = s:match("^(.-):%s*%d+%s*/%s*%d+") or s:match("^%s*%d+%s*/%s*%d+%s+(.-)%s*$")
	if not name then return end
	name = name:gsub("^%s+", ""):gsub("%s+$", "")
	if name ~= "" then haveNames[name] = true end
end

local function textNamesItem(item)
	if type(item) ~= "string" or #item < 8 then return false end
	for i = 1, #haveTexts do
		local text, from = haveTexts[i], 1
		while true do
			local s, e = text:find(item, from, true)
			if not s then break end
			local prev = s > 1 and text:sub(s - 1, s - 1) or ""
			local nxt = text:sub(e + 1, e + 1)
			if (prev == "" or not prev:match("%a")) and (nxt == "" or not nxt:match("%a")) then return true end
			from = e + 1
		end
	end
	return false
end

local function rememberName(id)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local name = get and ns.safe(get, id)
	if type(name) == "string" and name ~= "" and not ns.isSecret(name) then
		local n = norm(name)
		if n then haveNames[n] = true end
		return
	end
	if QuestieLoader and QuestieLoader.ImportModule then
		local okDB, DB = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
		if okDB and DB and DB.QueryItemSingle then
			local ok, qname = pcall(DB.QueryItemSingle, id, "name")
			if ok and type(qname) == "string" and qname ~= "" then
				local n = norm(qname)
				if n then haveNames[n] = true end
				return
			end
		end
	end
	needNames = true
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id)
	elseif RequestLoadItemDataByID then pcall(RequestLoadItemDataByID, id) end
end

local function addId(id)
	if type(id) ~= "number" or id <= 0 or ns.isSecret(id) or haveIds[id] then return end
	haveIds[id] = true
	rememberName(id)
end

local function questieQuest(questID)
	if not (QuestieLoader and QuestieLoader.ImportModule) then return nil end
	local okDB, DB = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
	if not (okDB and DB and DB.GetQuest) then return nil end
	local ok, quest = pcall(DB.GetQuest, questID)
	if ok and type(quest) == "table" then return quest end
end

local function addLogLines(questID, logIndex)
	local title
	if type(logIndex) == "number" and C_QuestLog and C_QuestLog.GetInfo then
		local info = ns.safe(C_QuestLog.GetInfo, logIndex)
		if type(info) == "table" then title = info.title end
	end
	if type(title) ~= "string" and GetQuestLogTitle and type(logIndex) == "number" then
		title = ns.safe(GetQuestLogTitle, logIndex)
	end
	addName(title)
	if C_QuestLog and C_QuestLog.GetQuestObjectives then
		local list = ns.safe(C_QuestLog.GetQuestObjectives, questID)
		if type(list) == "table" then
			for _, row in ipairs(list) do
				if type(row) == "table" then addName(row.text) end
			end
		end
	end
	if GetNumQuestLeaderBoards and GetQuestLogLeaderBoard and type(logIndex) == "number" then
		local n = ns.safe(GetNumQuestLeaderBoards, logIndex)
		if type(n) == "number" then
			for i = 1, n do addName(ns.safe(GetQuestLogLeaderBoard, i, logIndex)) end
		end
	end
end

local function noteQuest(questID, logIndex)
	addLogLines(questID, logIndex)
	local quest = questieQuest(questID)
	if quest and type(quest.ObjectiveData) == "table" then
		for _, objective in ipairs(quest.ObjectiveData) do
			if type(objective) == "table" and objective.Type == "item" then
				addId(objective.Id)
				addName(objective.Text)
			end
		end
	end
	if quest then
		addId(quest.sourceItemId)
		addId(quest.SpellItemId)
		if type(quest.requiredSourceItems) == "table" then
			for _, id in pairs(quest.requiredSourceItems) do addId(id) end
		end
	end
	local index = logIndex
	if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
		local got = ns.safe(C_QuestLog.GetLogIndexForQuestID, questID)
		if type(got) == "number" and not ns.isSecret(got) then index = got end
	end
	if GetQuestLogSpecialItemInfo and type(index) == "number" then
		local link, _, _, _, itemID = ns.safe(GetQuestLogSpecialItemInfo, index)
		if type(itemID) == "number" then addId(itemID) end
		if type(link) == "number" then addId(link)
		elseif type(link) == "string" then addId(tonumber(link:match("item:(%d+)"))) end
	end
end

local function rebuild()
	needNames = false
	wipe(haveIds)
	wipe(haveNames)
	wipe(haveTexts)
	if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
		local n = ns.safe(C_QuestLog.GetNumQuestLogEntries)
		if type(n) == "number" then
			for i = 1, n do
				local info = ns.safe(C_QuestLog.GetInfo, i)
				if type(info) == "table" and not info.isHeader and type(info.questID) == "number" and not ns.isSecret(info.questID) then
					noteQuest(info.questID, i)
				end
			end
		end
		return
	end
	if not (GetNumQuestLogEntries and GetQuestLogTitle) then return end
	local n = ns.safe(GetNumQuestLogEntries)
	if type(n) ~= "number" then return end
	for i = 1, n do
		local _, _, _, isHeader, _, _, _, questID = ns.safe(GetQuestLogTitle, i)
		if not isHeader and type(questID) == "number" and not ns.isSecret(questID) then noteQuest(questID, i) end
	end
end

local function slotInfo(bag, slot)
	if type(bag) ~= "number" or type(slot) ~= "number" then return nil end
	local info = C_Container and C_Container.GetContainerItemInfo and ns.safe(C_Container.GetContainerItemInfo, bag, slot)
	if type(info) ~= "table" or ns.isSecret(info) or not info.itemID or ns.isSecret(info.itemID) then return nil end
	return info
end

local function slotRecord(bag, slot)
	local fn = C_Container and C_Container.GetContainerItemQuestInfo
	if not fn then return nil end
	local a, b, c = ns.safe(fn, bag, slot)
	if type(a) == "table" then return a end
	if a == nil and b == nil then return nil end
	local id = b
	if type(id) ~= "number" then id = tonumber(id) end
	return { isQuestItem = a and true or false, questID = id, isActive = c and true or false }
end

function ns.BagQuestKind(bag, slot)
	local info = slotInfo(bag, slot)
	if not info then return nil end
	local id = info.itemID
	if haveIds[id] then return "have" end
	local link = info.hyperlink
	local name = type(link) == "string" and not ns.isSecret(link) and link:match("%[(.-)%]")
	if not name then
		local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
		name = get and ns.safe(get, id)
	end
	local named = norm(name)
	if named and (haveNames[named] or textNamesItem(named)) then return "have" end
	local q = slotRecord(bag, slot)
	if q and q.questID and q.questID ~= 0 and not ns.isSecret(q.questID) and q.isActive then return "have" end
	local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	local _, _, _, _, _, classID = instant and ns.safe(instant, id)
	if classID == 12 or (q and q.isQuestItem) or (q and q.questID and q.questID ~= 0 and not q.isActive) then
		return "light"
	end
end

local function ensure(b)
	if b.zydeQuestMark then return b.zydeQuestMark end
	local mark = CreateFrame("Frame", nil, b)
	mark:SetAllPoints(b)
	mark:EnableMouse(false)
	if mark.SetMouseClickEnabled then mark:SetMouseClickEnabled(false) end
	if mark.SetMouseMotionEnabled then mark:SetMouseMotionEnabled(false) end
	if ns.newEdges and ns.placeEdges then
		mark.edges = ns.newEdges(mark, "OVERLAY", 7)
		ns.placeEdges(mark.edges, mark, 0, THICK)
	end
	b.zydeQuestMark = mark
	return mark
end

local function paint(mark, r, g, b)
	if not mark.edges then return end
	for _, t in ipairs(mark.edges) do
		t:SetColorTexture(r, g, b, 1)
		t:Show()
	end
end

local function hideScrap(b)
	if b.zMarks and b.zMarks.scrapEdges then
		for _, t in ipairs(b.zMarks.scrapEdges) do t:Hide() end
	end
end

function ns.MarkBagQuest(b, bag, slot)
	if not b then return end
	local kind
	local function one(checkBag, checkSlot)
		return ns.BagQuestKind and ns.BagQuestKind(checkBag, checkSlot)
	end
	kind = one(bag, slot)
	if type(b.slots) == "table" then
		for _, s in ipairs(b.slots) do
			local got = s and one(s.bag, s.slot)
			if got == "have" then kind = "have" break
			elseif got == "light" and kind ~= "have" then kind = "light" end
		end
	end
	-- A hand-set mark and the green set border stay. The quest border does not cover them.
	if b.zydeImpColor or (b.zydeSetMark and b.zydeSetMark:IsShown()) then kind = nil end
	if kind ~= "have" and kind ~= "light" then
		b.zydeQuestColor = nil
		if b.zydeQuestMark then b.zydeQuestMark:Hide() end
		return
	end
	local r, g, bl = HAVE_R, HAVE_G, HAVE_B
	if kind == "light" then r, g, bl = LIGHT_R, LIGHT_G, LIGHT_B end
	b.zydeQuestColor = { r, g, bl }
	hideScrap(b)
	local mark = ensure(b)
	if b.GetFrameLevel then mark:SetFrameLevel((b:GetFrameLevel() or 0) + 4) end
	paint(mark, r, g, bl)
	mark:Show()
end

local ev = CreateFrame("Frame")
local wait
local function later()
	if wait then return end
	wait = true
	C_Timer.After(0.2, function()
		wait = false
		rebuild()
		if ns.BagWindowRepaint then ns.BagWindowRepaint() end
	end)
end
for _, event in ipairs({
	"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ADDON_LOADED", "QUEST_LOG_UPDATE",
	"QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "UNIT_QUEST_LOG_CHANGED",
	"BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED",
}) do
	pcall(ev.RegisterEvent, ev, event)
end
ev:SetScript("OnEvent", function(_, event)
	if event == "GET_ITEM_INFO_RECEIVED" and not needNames then return end
	later()
end)
later()
