-- Feed pet picker. When Feed Pet starts (from the ring, an action bar or a
-- key) and the game is waiting for you to pick a food, a small window opens
-- at your mouse: your pet's name and mood, then every food in your bags it
-- should eat, best first: plain food before buff ("well fed") food, then the
-- cheapest, then what you have the fewest of. Each line shows the food, how many you have and
-- how much it will help (Full / Less / Little). Click one to feed it.
-- Right-click, Escape, or cancelling the spell closes it.
--
-- The food list is PetCare's (diet guess plus what your pet ate before),
-- so foods it refused are already left out. Feeding from here teaches it
-- the same way the Feed pet key does.
--
-- Feed Pet cannot be cast in a fight, so the window only opens out of
-- combat; that is also when its buttons are allowed to change.

local _, ns = ...

local _, playerClass = UnitClass("player")
if playerClass ~= "HUNTER" then return end

local isSecret, safe = ns.isSecret, ns.safe
local FEED_PET = 6991
local MAX_ROWS = 8
local W, ROW_H, HEAD_H, FOOT_H = 250, 28, 40, 20
local FONT = "Fonts\\FRIZQT__.TTF"

local function on() return ns.F("petCare") end
local function plain(v) if isSecret(v) then return nil end return v end

local function font(fs, size)
	if not fs:SetFont(FONT, size, "OUTLINE") then fs:SetFontObject("GameFontNormalSmall") end
end

local function spellName(id)
	local n = (C_Spell and C_Spell.GetSpellName and safe(C_Spell.GetSpellName, id))
		or (GetSpellInfo and safe(GetSpellInfo, id))
	return plain(n)
end

local function feeding()
	local cur = C_Spell and C_Spell.IsCurrentSpell or IsCurrentSpell
	local yes = cur and safe(cur, FEED_PET)
	if isSecret(yes) or not yes then return false end
	local t = SpellIsTargeting and safe(SpellIsTargeting)
	return not isSecret(t) and t and true or false
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local win = CreateFrame("Frame", "ZydeForeverFeedPicker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
win:SetSize(W, HEAD_H + ROW_H + FOOT_H)
win:SetFrameStrata("DIALOG")
win:SetClampedToScreen(true)
win:EnableMouse(true)
win:Hide()
if win.SetBackdrop then
	win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	win:SetBackdropColor(0.06, 0.06, 0.07, 0.95)
	win:SetBackdropBorderColor(0, 0, 0, 1)
end
tinsert(UISpecialFrames, "ZydeForeverFeedPicker") -- Escape closes it

win.portrait = win:CreateTexture(nil, "ARTWORK")
win.portrait:SetSize(28, 28)
win.portrait:SetPoint("TOPLEFT", 8, -6)
win.name = win:CreateFontString(nil, "OVERLAY")
font(win.name, 13)
win.name:SetPoint("TOPLEFT", win.portrait, "TOPRIGHT", 8, -1)
win.name:SetTextColor(1, 0.84, 0.35)
win.mood = win:CreateFontString(nil, "OVERLAY")
font(win.mood, 11)
win.mood:SetPoint("TOPLEFT", win.name, "BOTTOMLEFT", 0, -2)
win.rule = win:CreateTexture(nil, "BORDER")
win.rule:SetHeight(1)
win.rule:SetPoint("TOPLEFT", 1, -HEAD_H + 1)
win.rule:SetPoint("TOPRIGHT", -1, -HEAD_H + 1)
win.rule:SetColorTexture(1, 1, 1, 0.12)
win.empty = win:CreateFontString(nil, "OVERLAY")
font(win.empty, 12)
win.empty:SetPoint("TOPLEFT", 10, -(HEAD_H + 6))
win.empty:SetPoint("RIGHT", -10, 0)
win.empty:SetJustifyH("LEFT")
win.empty:SetTextColor(1, 0.45, 0.38)
win.hint = win:CreateFontString(nil, "OVERLAY")
font(win.hint, 10)
win.hint:SetPoint("BOTTOMLEFT", 10, 6)
win.hint:SetTextColor(0.55, 0.55, 0.55)
win.hint:SetText("Click a food  -  right-click or Esc to cancel")

win:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then self:Hide() end end)
win:SetScript("OnHide", function()
	-- Closing the window also drops the waiting Feed Pet cursor.
	if feeding() and SpellStopTargeting then pcall(SpellStopTargeting) end
end)

local TIER = {
	[3] = { "Full", 0.3, 1, 0.4 },
	[2] = { "Less", 1, 0.82, 0.2 },
	[1] = { "Little", 1, 0.55, 0.3 },
}

local rows = {}
for i = 1, MAX_ROWS do
	local r = CreateFrame("Button", "ZydeForeverFeedPickerRow" .. i, win, "SecureActionButtonTemplate")
	r:SetSize(W - 2, ROW_H)
	r:SetPoint("TOPLEFT", 1, -(HEAD_H + (i - 1) * ROW_H))
	r:SetAttribute("type1", "macro")
	r:SetAttribute("macrotext1", "")
	r.hl = r:CreateTexture(nil, "HIGHLIGHT")
	r.hl:SetAllPoints()
	r.hl:SetColorTexture(1, 1, 1, 0.08)
	r.stripe = r:CreateTexture(nil, "BACKGROUND")
	r.stripe:SetAllPoints()
	r.stripe:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(22, 22)
	r.icon:SetPoint("LEFT", 8, 0)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.count = r:CreateFontString(nil, "OVERLAY")
	font(r.count, 10)
	r.count:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 2, -1)
	r.name = r:CreateFontString(nil, "OVERLAY")
	font(r.name, 12)
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
	r.name:SetPoint("RIGHT", -64, 0)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.tier = r:CreateFontString(nil, "OVERLAY")
	font(r.tier, 11)
	r.tier:SetPoint("RIGHT", -10, 0)
	r.tier:SetJustifyH("RIGHT")
	r.best = r:CreateFontString(nil, "OVERLAY")
	font(r.best, 9)
	r.best:SetPoint("TOPRIGHT", -10, -2)
	r.best:SetTextColor(1, 0.84, 0.35)
	r:SetScript("OnEnter", function(self)
		if not self.food then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		pcall(GameTooltip.SetBagItem, GameTooltip, self.food.bag, self.food.slot)
		if self.food.good then GameTooltip:AddLine("Your pet has eaten this before.", 0.6, 0.9, 0.6) end
		if self.food.buff then GameTooltip:AddLine("Buff food: listed last, worth keeping for yourself.", 0.55, 0.75, 1, true) end
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- Out of combat only (the window never opens in one), so the macro can be
	-- set right here: just the food while Feed Pet is waiting, or cast it too.
	r:SetScript("PreClick", function(self, button)
		if InCombatLockdown() then return end
		if button == "RightButton" or not self.food then
			self:SetAttribute("macrotext1", "")
			if button == "RightButton" then win:Hide() end
			return
		end
		local use = ("/use %d %d"):format(self.food.bag, self.food.slot)
		local feed = spellName(FEED_PET)
		self:SetAttribute("macrotext1", (feeding() or not feed) and use or ("/cast " .. feed .. "\n" .. use))
		if ns.PetFoodTried then ns.PetFoodTried(self.food.id) end
	end)
	r:SetScript("PostClick", function(_, button)
		if button == "LeftButton" and not InCombatLockdown() then
			C_Timer.After(0, function() if not InCombatLockdown() then win:Hide() end end)
		end
	end)
	r:Hide()
	rows[i] = r
end

---------------------------------------------------------------------------
-- Filling and opening
---------------------------------------------------------------------------
local MOOD = {
	[3] = { "Happy", 0.3, 1, 0.4 },
	[2] = { "Content", 1, 0.82, 0.2 },
	[1] = { "Unhappy", 1, 0.35, 0.3 },
}

local function fill()
	if ns.PetFoodRefresh then ns.PetFoodRefresh() end
	local foods = ns.PetFoods and ns.PetFoods() or {}
	local pet = plain(safe(UnitName, "pet")) or "Your pet"
	if SetPortraitTexture then SetPortraitTexture(win.portrait, "pet") end
	win.name:SetText("Feed " .. pet)
	local happy = ns.PetHappiness and ns.PetHappiness()
	local m = MOOD[happy]
	if m then
		win.mood:SetText(m[1])
		win.mood:SetTextColor(m[2], m[3], m[4])
	else
		win.mood:SetText("")
	end
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local shown = math.min(#foods, MAX_ROWS)
	for i, r in ipairs(rows) do
		local f = foods[i]
		if i <= shown and f then
			r.food = f
			local name, _, quality, _, _, _, _, _, _, icon = safe(getInfo, f.link or f.id)
			name, quality, icon = plain(name), plain(quality), plain(icon)
			r.icon:SetTexture(icon or 134400)
			r.count:SetText((f.count or 1) > 1 and f.count or "")
			r.name:SetText(name or ("item " .. f.id))
			local c = type(quality) == "number" and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
			if c then r.name:SetTextColor(c.r, c.g, c.b) else r.name:SetTextColor(1, 1, 1) end
			local t = TIER[f.tier] or TIER[1]
			r.tier:SetText(t[1])
			r.tier:SetTextColor(t[2], t[3], t[4])
			if i == 1 then
				r.best:SetText("BEST")
				r.best:SetTextColor(1, 0.84, 0.35)
			elseif f.buff then
				r.best:SetText("BUFF FOOD")
				r.best:SetTextColor(0.55, 0.75, 1)
			else
				r.best:SetText("")
			end
			r:Show()
		else
			r.food = nil
			r:Hide()
		end
	end
	if shown == 0 then
		win.empty:SetText(UnitExists("pet") and ("No food in your bags that " .. pet .. " eats.") or "No pet out.")
		win.empty:Show()
		win:SetHeight(HEAD_H + ROW_H + FOOT_H)
	else
		win.empty:Hide()
		win:SetHeight(HEAD_H + shown * ROW_H + FOOT_H + 2)
	end
end

-- At the mouse, a little up and right of it, so the first food is right there.
local function placeAtMouse()
	local x, y = GetCursorPosition()
	local s = UIParent:GetEffectiveScale()
	if isSecret(x) or isSecret(y) or type(x) ~= "number" then
		win:ClearAllPoints()
		win:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
		return
	end
	win:ClearAllPoints()
	win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s + 16, y / s + HEAD_H + 6)
end

local function open()
	if InCombatLockdown() or not on() then return end
	-- One click each: down or up, whichever the game's "cast on key down"
	-- setting uses. Both would feed and then eat the food yourself.
	local down = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")
	for _, r in ipairs(rows) do r:RegisterForClicks(down and "LeftButtonDown" or "LeftButtonUp", "RightButtonUp") end
	fill()
	if not win:IsShown() then placeAtMouse() end
	win:Show()
end

ns.FeedPicker = { Open = open }

local ev = CreateFrame("Frame")
for _, e in ipairs({ "CURRENT_SPELL_CAST_CHANGED", "PLAYER_REGEN_DISABLED", "BAG_UPDATE_DELAYED", "UNIT_PET" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" then
		-- A fight: close now, while that is still allowed.
		win:Hide()
		return
	end
	if InCombatLockdown() then return end
	if event == "CURRENT_SPELL_CAST_CHANGED" then
		if feeding() then
			open()
		elseif win:IsShown() then
			-- The cursor was cancelled (right-click, Esc, or the food was picked).
			C_Timer.After(0.05, function()
				if not feeding() and not InCombatLockdown() and not win:IsMouseOver() then win:Hide() end
			end)
		end
		return
	end
	if win:IsShown() then fill() end
end)
