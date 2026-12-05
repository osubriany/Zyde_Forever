-- Loot feed and fast loot.
--
-- Loot feed: what you just looted shows beside your character as a short
-- stack of lines ("+3 Runecloth"), each fading in, staying a few seconds and
-- fading out. The same item looted again while its line is up adds to that
-- line. Quest items are gold with a "!" and a Quest tag; an item that starts
-- a quest gets the same "!"; gear that is an upgrade for you gets a green
-- arrow and its gain. Shift-drag a line to move the stack.
-- It sits left of your character (the reminder icons are on the right), so
-- each line reads toward you: the icon is on the right, nearest you.
--
-- Fast loot: when a loot window opens, everything is taken at once, so the
-- window only flashes (or stays, when your bags are full or an item needs a
-- bind confirmation). Hold Shift (the game's auto loot key) while opening
-- to get the normal window instead.

local _, ns = ...

local isSecret, safe = ns.isSecret, ns.safe

local function feedOn() return ns.F("lootFeed") end
local function fastOn() return ns.F("fastLoot") end

local FONT = "Fonts\\FRIZQT__.TTF"
local MAX_LINES = 6
local LINE_H = 24
local FADE_IN, HOLD, FADE_OUT = 0.2, 4, 1

local function plain(v)
	if v == nil or isSecret(v) then return nil end
	return v
end

---------------------------------------------------------------------------
-- Fast loot
---------------------------------------------------------------------------
local lastFast = 0
local function fastLoot()
	if not fastOn() then return end
	if IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE") then return end
	local now = GetTime()
	if now - lastFast < 0.3 then return end
	lastFast = now
	local n = plain(safe(GetNumLootItems)) or 0
	for slot = n, 1, -1 do
		local locked = select(6, safe(GetLootSlotInfo, slot))
		if isSecret(locked) or not locked then pcall(LootSlot, slot) end
	end
end

---------------------------------------------------------------------------
-- The feed
---------------------------------------------------------------------------
local holder = CreateFrame("Frame", "ZydeForeverLootFeed", UIParent)
holder:SetSize(260, MAX_LINES * LINE_H)
holder:SetFrameStrata("MEDIUM")
holder:SetClampedToScreen(true)
holder:SetMovable(true)

local function place()
	holder:ClearAllPoints()
	local p = ZydeForeverDB and ZydeForeverDB.lootFeedPos
	if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then
		holder:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", p.x, p.y)
	else
		holder:SetPoint("RIGHT", UIParent, "CENTER", -110, 40)
	end
end

local lines = {}   -- shown, oldest first
local spare = {}

local function savePos()
	holder:StopMovingOrSizing()
	local x, y = holder:GetRight(), holder:GetTop()
	if isSecret(x) or isSecret(y) or type(x) ~= "number" or type(y) ~= "number" then return end
	ZydeForeverDB = ZydeForeverDB or {}
	ZydeForeverDB.lootFeedPos = { x = x, y = y }
end

local function newLine()
	local l = table.remove(spare)
	if l then return l end
	l = CreateFrame("Frame", nil, holder)
	l:SetSize(260, LINE_H)
	l:EnableMouse(true)
	l:RegisterForDrag("LeftButton")
	l:SetScript("OnDragStart", function()
		if IsShiftKeyDown() and not InCombatLockdown() then holder:StartMoving() end
	end)
	l:SetScript("OnDragStop", savePos)
	l:SetScript("OnEnter", function(self)
		if not self.link then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
		GameTooltip:AddLine("Shift-drag to move these lines.", 0.6, 0.6, 0.6)
		GameTooltip:Show()
		self.hover = true
	end)
	l:SetScript("OnLeave", function(self)
		GameTooltip:Hide()
		self.hover = false
	end)
	l.bg = l:CreateTexture(nil, "BACKGROUND")
	l.bg:SetPoint("TOPRIGHT", 0, -1)
	l.bg:SetPoint("BOTTOMRIGHT", 0, 1)
	l.bg:SetWidth(240)
	l.bg:SetColorTexture(1, 1, 1, 1)
	if l.bg.SetGradient and CreateColor then
		l.bg:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.55))
	else
		l.bg:SetColorTexture(0, 0, 0, 0.35)
	end
	l.icon = l:CreateTexture(nil, "ARTWORK")
	l.icon:SetSize(20, 20)
	l.icon:SetPoint("RIGHT", -2, 0)
	l.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	l.badge = l:CreateTexture(nil, "OVERLAY")
	l.badge:SetSize(14, 14)
	l.badge:SetPoint("TOPRIGHT", l.icon, "TOPRIGHT", 5, 5)
	l.text = l:CreateFontString(nil, "OVERLAY")
	if not l.text:SetFont(FONT, 14, "OUTLINE") then l.text:SetFontObject("GameFontNormal") end
	l.text:SetPoint("RIGHT", l.icon, "LEFT", -6, 0)
	l.text:SetJustifyH("RIGHT")
	l.text:SetWordWrap(false)
	l.tag = l:CreateFontString(nil, "OVERLAY")
	if not l.tag:SetFont(FONT, 11, "OUTLINE") then l.tag:SetFontObject("GameFontNormalSmall") end
	l.tag:SetPoint("RIGHT", l.text, "LEFT", -6, 0)
	l.tag:SetJustifyH("RIGHT")
	return l
end

local function layout()
	-- Newest at the bottom, like the screenshot of the idea.
	for i, l in ipairs(lines) do
		l:ClearAllPoints()
		l:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, -(i - 1) * LINE_H)
	end
end

local function drop(l)
	for i, x in ipairs(lines) do
		if x == l then table.remove(lines, i) break end
	end
	l:Hide()
	l.link, l.id, l.count = nil, nil, 0
	spare[#spare + 1] = l
	layout()
end

local function tick(l, dt)
	l.age = l.age + dt
	local a
	if l.age < FADE_IN then
		a = l.age / FADE_IN
	elseif l.age < FADE_IN + HOLD or l.hover then
		a = 1
		if l.hover then l.age = math.min(l.age, FADE_IN + HOLD) end
	else
		a = 1 - (l.age - FADE_IN - HOLD) / FADE_OUT
	end
	if a <= 0 then drop(l) return end
	l:SetAlpha(a)
end

holder:SetScript("OnUpdate", function(_, dt)
	for i = #lines, 1, -1 do
		local l = lines[i]
		if l then tick(l, dt) end
	end
end)

-- What sort of item: "quest", "starter", an upgrade percent/gain, or nil.
local STARTS = ITEM_STARTS_QUEST or "This Item Begins a Quest"

local function startsQuest(link)
	if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return false end
	local data = safe(C_TooltipInfo.GetHyperlink, link)
	if type(data) ~= "table" or type(data.lines) ~= "table" then return false end
	for _, line in ipairs(data.lines) do
		local t = line.leftText
		if type(t) == "string" and not isSecret(t) and t == STARTS then return true end
	end
	return false
end

local function upgradeOf(link)
	local GA = GearAdvisorAPI
	if GA and GA.Compare then
		local r = safe(GA.Compare, link)
		if type(r) == "table" and r.kind == "upgrade" then
			local pct = plain(r.pct)
			return type(pct) == "number" and ("+" .. math.floor(pct + 0.5) .. "%") or "Upgrade"
		end
	end
	return nil
end

local function judge(l)
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local name, _, quality, _, _, _, _, _, equipLoc, icon, _, classID = safe(getInfo, l.link)
	name, quality, equipLoc, icon, classID = plain(name), plain(quality), plain(equipLoc), plain(icon), plain(classID)
	l.icon:SetTexture(icon or (C_Item and C_Item.GetItemIconByID and plain(safe(C_Item.GetItemIconByID, l.id))) or 134400)
	local r, g, b = 1, 1, 1
	if type(quality) == "number" and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] then
		local c = ITEM_QUALITY_COLORS[quality]
		r, g, b = c.r, c.g, c.b
	end
	l.badge:Hide()
	l.tag:SetText("")
	local quest = classID == 12
	if quest or startsQuest(l.link) then
		r, g, b = 1, 0.82, 0
		l.badge:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
		l.badge:Show()
		l.tag:SetText(quest and "Quest" or "Starts a quest")
		l.tag:SetTextColor(1, 0.82, 0)
	elseif type(equipLoc) == "string" and equipLoc ~= "" then
		local up = upgradeOf(l.link)
		if up then
			l.badge:SetTexture("Interface\\Buttons\\UI-MicroStream-Green")
			l.badge:Show()
			l.tag:SetText(up == "Upgrade" and "Upgrade" or ("Upgrade " .. up))
			l.tag:SetTextColor(0.2, 1, 0.3)
		end
	end
	local label = name or l.linkName or "Item"
	local count = l.count > 1 and ("+" .. l.count .. " ") or "+"
	l.text:SetText(count .. label)
	l.text:SetTextColor(r, g, b)
	return name ~= nil
end

local function show(link, count)
	if not feedOn() then return end
	local id = tonumber(link:match("item:(%-?%d+)"))
	if not id then return end
	if not holder:GetPoint() then place() end
	for _, l in ipairs(lines) do
		if l.id == id then
			l.count = l.count + count
			l.age = math.min(l.age, FADE_IN)
			judge(l)
			return
		end
	end
	if #lines >= MAX_LINES then drop(lines[1]) end
	local l = newLine()
	l.link, l.id, l.count, l.age = link, id, count, 0
	l.linkName = link:match("|h%[(.-)%]|h")
	l.hover = false
	l:SetAlpha(0)
	l:Show()
	lines[#lines + 1] = l
	layout()
	if not judge(l) then
		-- Item info not cached yet: try again shortly.
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
		C_Timer.After(0.4, function() if l.id == id then judge(l) end end)
	end
end

local function showMoney(copper)
	if not feedOn() or copper <= 0 then return end
	if not holder:GetPoint() then place() end
	if #lines >= MAX_LINES then drop(lines[1]) end
	local l = newLine()
	l.link, l.id, l.count, l.age = nil, nil, 0, 0
	l.hover = false
	l.icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
	l.badge:Hide()
	l.tag:SetText("")
	local text = GetCoinTextureString and GetCoinTextureString(copper) or tostring(copper)
	l.text:SetText("+" .. text)
	l.text:SetTextColor(1, 1, 1)
	l:SetAlpha(0)
	l:Show()
	lines[#lines + 1] = l
	layout()
end

---------------------------------------------------------------------------
-- Reading the chat lines the game sends for your own loot
---------------------------------------------------------------------------
local function toPattern(fmt)
	if type(fmt) ~= "string" then return nil end
	local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
	-- "%s" is the item link or coin text, "%d" a count.
	p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
	return "^" .. p .. "$"
end

local SELF_MULTI = {
	toPattern(LOOT_ITEM_SELF_MULTIPLE), toPattern(LOOT_ITEM_PUSHED_SELF_MULTIPLE),
}
local SELF_ONE = {
	toPattern(LOOT_ITEM_SELF), toPattern(LOOT_ITEM_PUSHED_SELF),
}

local function readLoot(msg)
	for _, p in ipairs(SELF_MULTI) do
		local link, n = msg:match(p)
		if link then return link, tonumber(n) or 1 end
	end
	for _, p in ipairs(SELF_ONE) do
		local link = msg:match(p)
		if link then return link, 1 end
	end
end

-- "You loot 1 Gold, 5 Silver, 3 Copper" in this client's words.
local function readMoney(msg)
	local total = 0
	local function add(fmt, mult)
		if type(fmt) ~= "string" then return end
		local p = fmt:gsub("%%d", "(%%d+)")
		local n = msg:match(p)
		if n then total = total + tonumber(n) * mult end
	end
	add(GOLD_AMOUNT, 10000)
	add(SILVER_AMOUNT, 100)
	add(COPPER_AMOUNT, 1)
	return total
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "LOOT_READY", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, msg)
	if event == "PLAYER_LOGIN" then place() return end
	if event == "LOOT_READY" then fastLoot() return end
	msg = plain(msg)
	if type(msg) ~= "string" then return end
	if event == "CHAT_MSG_LOOT" then
		local link, n = readLoot(msg)
		if link and link:find("|Hitem:", 1, true) then show(link, n) end
	elseif event == "CHAT_MSG_MONEY" then
		-- Only your own share: "You loot ..." or "Your share of the loot is ...".
		local own = (YOU_LOOT_MONEY and msg:match(toPattern(YOU_LOOT_MONEY) or "^$"))
			or (LOOT_MONEY_SPLIT and msg:match(toPattern(LOOT_MONEY_SPLIT) or "^$"))
		if own then showMoney(readMoney(msg)) end
	end
end)

ns.OnFeatureChanged(function(key)
	if key == "lootFeed" and not feedOn() then
		for i = #lines, 1, -1 do drop(lines[i]) end
	end
end)
