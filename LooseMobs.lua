-- Loose mobs: a clickable list of the enemies around you, for the tank.
-- Shown with the Tank threat list (tank role in a party or raid). Each row is
-- one enemy nameplate; click a row to target that mob. Rows are red while
-- the mob is in the fight and not on you, amber while it is about to leave
-- you, gray while it is on you, and dim while it is not fighting.
--
-- The game will not let an addon change a button's action, or show, hide or
-- move it, during a fight. So each row is tied to one nameplate slot
-- (nameplate1, nameplate2 ...) ahead of time, and the game itself shows the
-- rows whose slot holds a living enemy and stacks them with no gaps (a state
-- driver and a secure snippet, both allowed in combat). This file only
-- paints the text and colours, which is allowed at any time. That is why the
-- rows do not re-sort in a fight: a loose mob turns red where it is.
--
-- The click is a "/tar Name" macro. Forever ignores targeting by nameplate
-- slot from an addon (/tar [@nameplate1] does nothing; tested 2026-12-04),
-- and plain /tar Name is the one form that works. The name can only be set
-- out of combat, so a mob that shows up mid-fight is listed and coloured but
-- its row is faded and does nothing until the fight ends. When its slot
-- empties in a fight, the secure snippet clears that row's macro so it can
-- never target a different mob later in the same fight.
--
-- Whether a mob is on you comes from your threat on it. When the game hides
-- that (some dungeons), the mob's own target is used. When both are hidden,
-- the row stays plain: it still targets on click. Every row takes the click,
-- loose or not. A fully clear button does not take clicks on this client, so
-- each row keeps a solid plate under its colour.

local _, ns = ...

local isSecret, safe = ns.isSecret, ns.safe

local SLOTS = 40      -- nameplate tokens watched
local MAX_SHOWN = 12  -- rows drawn at most
local W, TITLE_H, ROW_H = 210, 20, 18
local FONT = "Fonts\\ARIALN.TTF"

local function on() return ns.F("threatBox") and ns.F("looseMobs") end

local function font(fs, size)
	if not fs:SetFont(FONT, size, "OUTLINE") then fs:SetFontObject("GameFontNormalSmall") end
end

local function plainTrue(v)
	return not isSecret(v) and v == true
end

---------------------------------------------------------------------------
-- The secure list
---------------------------------------------------------------------------
local list = CreateFrame("Frame", "ZydeForeverLooseMobs", UIParent, "SecureHandlerStateTemplate")
list:SetSize(W, TITLE_H + 3)
list:SetFrameStrata("MEDIUM")
list:SetClampedToScreen(true)
list:SetMovable(true)
list:Hide()

list.bg = list:CreateTexture(nil, "BACKGROUND")
list.bg:SetAllPoints()
list.bg:SetColorTexture(0.07, 0.07, 0.07, 0.88)
if ns.newEdges and ns.placeEdges then
	list.edges = ns.newEdges(list, "OVERLAY", 1)
	ns.placeEdges(list.edges, list, -1, 1)
	for _, t in ipairs(list.edges) do t:SetColorTexture(0, 0, 0, 0.95) end
end

local title = CreateFrame("Frame", nil, list)
title:SetPoint("TOPLEFT", 1, -1)
title:SetPoint("TOPRIGHT", -1, -1)
title:SetHeight(TITLE_H - 1)
title:EnableMouse(true)
title:RegisterForDrag("LeftButton")
title.bg = title:CreateTexture(nil, "BACKGROUND")
title.bg:SetAllPoints()
title.bg:SetColorTexture(0.14, 0.14, 0.16, 1)
title.text = title:CreateFontString(nil, "OVERLAY")
font(title.text, 12)
title.text:SetPoint("LEFT", 6, 0)
title.text:SetText("Loose mobs")
title.text:SetTextColor(1, 0.84, 0.35)
title.count = title:CreateFontString(nil, "OVERLAY")
font(title.count, 12)
title.count:SetPoint("RIGHT", -6, 0)
title.count:SetTextColor(1, 0.45, 0.38)

title:SetScript("OnDragStart", function()
	if InCombatLockdown() then return end
	list:StartMoving()
end)
title:SetScript("OnDragStop", function()
	list:StopMovingOrSizing()
	local point, _, _, x, y = list:GetPoint()
	if type(point) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then return end
	ZydeForeverDB = ZydeForeverDB or {}
	ZydeForeverDB.looseMobsPos = { point = point, x = x, y = y }
end)
title:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:AddLine("Loose mobs")
	GameTooltip:AddLine("Click a mob to target it. A faded row came in after the fight started and can be clicked once it ends.", 1, 1, 1, true)
	GameTooltip:AddLine("Red: fighting, not on you. Amber: about to leave you. Gray: on you. Dim: not fighting.", 0.8, 0.8, 0.8, true)
	GameTooltip:AddLine("Drag here to move (out of combat).", 0.7, 0.7, 0.7, true)
	GameTooltip:Show()
end)
title:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- Runs in the game's secure code whenever a slot gains or loses an enemy,
-- in combat too. Stacks the rows whose slot holds one.
local LAYOUT = [[
	local n = self:GetAttribute("rowCount") or 0
	local max = self:GetAttribute("maxShown") or 12
	local top = self:GetAttribute("topH") or 20
	local h = self:GetAttribute("rowH") or 18
	local shown = 0
	for i = 1, n do
		local r = self:GetFrameRef("row" .. i)
		if r then
			if self:GetAttribute("state-s" .. i) == "1" and shown < max then
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", self, "TOPLEFT", 1, -(top + shown * h))
				r:SetPoint("TOPRIGHT", self, "TOPRIGHT", -1, -(top + shown * h))
				r:Show()
				shown = shown + 1
			else
				r:Hide()
				if self:GetAttribute("state-s" .. i) ~= "1" then r:SetAttribute("macrotext", "") end
			end
		end
	end
	self:SetHeight(top + shown * h + 3)
]]

list:SetAttribute("rowCount", SLOTS)
list:SetAttribute("maxShown", MAX_SHOWN)
list:SetAttribute("topH", TITLE_H)
list:SetAttribute("rowH", ROW_H)

local rows = {}
for i = 1, SLOTS do
	local unit = "nameplate" .. i
	local r = CreateFrame("Button", "ZydeForeverLooseMob" .. i, list, "SecureActionButtonTemplate")
	r:SetHeight(ROW_H)
	r:SetAttribute("type", "macro")
	r:SetAttribute("macrotext", "")
	r:RegisterForClicks("LeftButtonDown", "LeftButtonUp", "RightButtonDown", "RightButtonUp")
	r.unit = unit
	r:EnableMouse(true)
	if r.SetMouseClickEnabled then r:SetMouseClickEnabled(true) end
	r:SetFrameLevel(list:GetFrameLevel() + 20)
	-- Under the colour. Idle and "on you" rows used to be fully clear, and
	-- this client ignores a click on a button with no art.
	r.plate = r:CreateTexture(nil, "BACKGROUND", nil, -8)
	r.plate:SetAllPoints()
	r.plate:SetColorTexture(0.07, 0.07, 0.08, 0.95)
	r.bg = r:CreateTexture(nil, "BACKGROUND")
	r.bg:SetAllPoints()
	r.bg:SetColorTexture(0, 0, 0, 0)
	r.mark = r:CreateTexture(nil, "ARTWORK")
	r.mark:SetSize(2, ROW_H - 4)
	r.mark:SetPoint("LEFT", 1, 0)
	r.mark:SetColorTexture(1, 0.84, 0.35, 1)
	r.mark:Hide()
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(12, 12)
	r.icon:SetPoint("LEFT", 5, 0)
	r.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	r.icon:Hide()
	r.name = r:CreateFontString(nil, "OVERLAY")
	font(r.name, 12)
	r.name:SetPoint("LEFT", 20, 0)
	r.name:SetWidth(112)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.on = r:CreateFontString(nil, "OVERLAY")
	font(r.on, 11)
	r.on:SetPoint("RIGHT", -5, 0)
	r.on:SetWidth(70)
	r.on:SetJustifyH("RIGHT")
	r.on:SetWordWrap(false)
	r.hl = r:CreateTexture(nil, "HIGHLIGHT")
	r.hl:SetAllPoints()
	r.hl:SetColorTexture(1, 1, 1, 0.1)
	r:Hide()
	rows[i] = r
	list:SetFrameRef("row" .. i, r)
	list:SetAttribute("_onstate-s" .. i, LAYOUT)
	RegisterStateDriver(list, "s" .. i, "[@" .. unit .. ",harm,nodead] 1; 0")
end

---------------------------------------------------------------------------
-- Painting (allowed in combat: text and colours only)
---------------------------------------------------------------------------
-- "loose", "slipping", "mine", "idle", or "unknown" when the game hides it.
local function stateOf(unit)
	local fighting = safe(UnitAffectingCombat, unit)
	if not isSecret(fighting) and not fighting then return "idle" end
	local st = safe(UnitThreatSituation, "player", unit)
	if not isSecret(st) then
		if st == nil then return "loose" end
		if st >= 3 then return "mine" end
		if st == 2 then return "slipping" end
		return "loose"
	end
	-- Threat is hidden: who the mob is hitting says the same thing.
	local tu = unit .. "target"
	local exists = safe(UnitExists, tu)
	if isSecret(exists) or not exists then return "unknown" end
	local me = safe(UnitIsUnit, tu, "player")
	if isSecret(me) then return "unknown" end
	return me and "mine" or "loose"
end

local LOOK = {
	--          background rgba             text rgb
	loose    = { 0.55, 0.08, 0.06, 0.55,  1, 0.92, 0.9 },
	slipping = { 0.55, 0.38, 0.02, 0.45,  1, 0.95, 0.75 },
	mine     = { 1, 1, 1, 0.03,           0.62, 0.62, 0.62 },
	idle     = { 0, 0, 0, 0,              0.42, 0.42, 0.42 },
	unknown  = { 1, 1, 1, 0.05,           0.9, 0.88, 0.8 },
}

-- Out of combat: point each row's macro at the mob now in its slot.
local function plainName(unit)
	local name = safe(UnitName, unit)
	if isSecret(name) or type(name) ~= "string" or name == "" then return nil end
	return name
end

local function macroFor(unit)
	local name = plainName(unit)
	if not name then return "" end
	return "/tar " .. name
end

local function arm()
	if InCombatLockdown() then return end
	for _, r in ipairs(rows) do
		local want = macroFor(r.unit)
		if r:GetAttribute("macrotext") ~= want then r:SetAttribute("macrotext", want) end
	end
end

-- The row's macro still names the mob now in its slot.
local function clickable(r)
	local have = r:GetAttribute("macrotext")
	if type(have) ~= "string" or have == "" then return false end
	return have == macroFor(r.unit)
end

local function paintRow(r)
	local unit = r.unit
	r:SetAlpha(clickable(r) and 1 or 0.4)
	-- A hidden name can be drawn but not tested, so it goes straight in.
	local name = safe(UnitName, unit)
	if isSecret(name) then r.name:SetText(name) else r.name:SetText(name or "") end
	local who = safe(UnitName, unit .. "target")
	if isSecret(who) then r.on:SetText(who) else r.on:SetText(who or "") end
	local state = stateOf(unit)
	local look = LOOK[state]
	r.bg:SetColorTexture(look[1], look[2], look[3], look[4])
	r.name:SetTextColor(look[5], look[6], look[7])
	r.on:SetTextColor(look[5] * 0.85, look[6] * 0.85, look[7] * 0.85)
	r.mark:SetShown(plainTrue(safe(UnitIsUnit, unit, "target")))
	local idx = GetRaidTargetIndex and safe(GetRaidTargetIndex, unit)
	if not isSecret(idx) and type(idx) == "number" and SetRaidTargetIconTexture then
		SetRaidTargetIconTexture(r.icon, idx)
		r.icon:Show()
	else
		r.icon:Hide()
	end
	return state
end

local function paint()
	local loose = 0
	for _, r in ipairs(rows) do
		if r:IsShown() and paintRow(r) == "loose" then loose = loose + 1 end
	end
	title.count:SetText(loose > 0 and (loose .. " loose") or "")
end

local elapsed = 0
local painter = CreateFrame("Frame")
painter:SetScript("OnUpdate", function(_, dt)
	elapsed = elapsed + dt
	if elapsed < 0.2 then return end
	elapsed = 0
	if list:IsShown() then
		arm()
		paint()
	end
end)

---------------------------------------------------------------------------
-- When to show it. The list itself can only be shown or hidden out of
-- combat; a change asked for in a fight waits for the fight to end.
---------------------------------------------------------------------------
local function place()
	list:ClearAllPoints()
	local p = ZydeForeverDB and ZydeForeverDB.looseMobsPos
	if type(p) == "table" and type(p.point) == "string" and type(p.x) == "number" and type(p.y) == "number" then
		list:SetPoint(p.point, UIParent, p.point, p.x, p.y)
	else
		list:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24, -420)
	end
end

local pending = false
local function apply()
	if InCombatLockdown() then pending = true return end
	pending = false
	local want = on() and ns.IsTankRole and ns.IsTankRole()
	if want then
		if not list:GetPoint() then place() end
		list:Show()
		arm()
		paint()
	else
		list:Hide()
	end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({
	"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA",
}) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then place() end
	if event == "PLAYER_REGEN_ENABLED" and not pending then return end
	apply()
end)

ns.OnFeatureChanged(function(key)
	if key == "threatBox" or key == "looseMobs" then apply() end
end)
