-- Chat in Zyde's look, whisper alerts, and timestamps.
--
-- chatSkin: each chat window gets a flat dark panel with a thin black edge
-- (like the unit frames), flat tabs (gold for the one you are on, gray for
-- the rest), and a flat input box. The column of chat buttons (social,
-- channels, scroll arrows) is hidden: the mouse wheel scrolls, and the tab's
-- right-click menu has the rest. Needs a /reload to turn off.
--
-- Channel names stay as the game writes them. Writing a shorter name into
-- CHAT_PARTY_GET and the other CHAT_*_GET strings taints those globals.
-- In a dungeon, and while you are dead, the names in a chat line are hidden
-- from addons, and the game then drops the line instead of drawing it.
-- Taking a drawn line off the window and adding a shorter copy did the same.
--
-- chatWhisper: a whisper that comes in while you are not typing turns the
-- tab holding it pink and pulsing until you look at it (click the tab or
-- start typing), and flashes the game's taskbar icon when the game is in the
-- background.
--
-- chatTime: the game's own chat timestamps, hour and minute. The lines are
-- not rewritten. Rewriting a drawn line drops it in a dungeon and while dead.

local _, ns = ...

local function skinOn() return ns.F("chatSkin") end
local function whisperOn() return ns.F("chatWhisper") end
local function timeOn() return ns.F("chatTime") end

local TIME_FORMAT = "%H:%M"

local function stampChat()
	local get = C_CVar and C_CVar.GetCVar or GetCVar
	local set = C_CVar and C_CVar.SetCVar
	if not get or not set then return end
	local ok, cur = pcall(get, "showTimestamps")
	if not ok or (ns.isSecret and ns.isSecret(cur)) then return end
	if timeOn() then
		if cur == nil or cur == "" or cur == "none" then
			pcall(set, "showTimestamps", TIME_FORMAT)
		end
	elseif cur == TIME_FORMAT then
		pcall(set, "showTimestamps", "none")
	end
end

local FLAT = "Interface\\Buttons\\WHITE8X8"
local GOLD = { 1, 0.84, 0.35 }
local GRAY = { 0.6, 0.6, 0.62 }
local PINK = { 1, 0.5, 0.95 }

local hider = CreateFrame("Frame")
hider:Hide()

-- Zyde state stays in this table. Writing a field onto a chat frame, tab, or
-- edit box taints that frame. A tainted chat click runs SetItemRef tainted,
-- and a profession link then does not open. Item links can still show a tip.
local mark = {}
local function flagged(obj, key)
	local row = obj and mark[obj]
	return row and row[key]
end
local function flag(obj, key, value)
	if not obj then return end
	local row = mark[obj]
	if not row then
		row = {}
		mark[obj] = row
	end
	row[key] = value
end

-- Kept hidden even when the game shows it again.
local function bury(obj)
	if not obj or flagged(obj, "buried") then return end
	flag(obj, "buried", true)
	if obj.Hide then obj:Hide() end
	if obj.HookScript and obj.GetScript then
		pcall(obj.HookScript, obj, "OnShow", function(self) self:Hide() end)
	elseif obj.Show then
		hooksecurefunc(obj, "Show", function(self) self:Hide() end)
	end
end

local function flatPanel(parent, inset, alpha)
	local p = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	p:SetPoint("TOPLEFT", -inset, inset)
	p:SetPoint("BOTTOMRIGHT", inset, -inset)
	p:SetFrameLevel(math.max(0, parent:GetFrameLevel() - 1))
	if p.SetBackdrop then
		p:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
		p:SetBackdropColor(0.05, 0.05, 0.06, alpha)
		p:SetBackdropBorderColor(0, 0, 0, 0.95)
	end
	-- The panel sits on the chat window. It must not take the click that
	-- opens a link.
	p:EnableMouse(false)
	if p.SetMouseClickEnabled then p:SetMouseClickEnabled(false) end
	return p
end

---------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------
local alerted = {} -- chat frame -> true while a whisper on it is unseen

local function tabOf(cf) return cf and _G[cf:GetName() .. "Tab"] end

local function isSelected(cf)
	if SELECTED_CHAT_FRAME == cf then return true end
	if GENERAL_CHAT_DOCK and FCFDock_GetSelectedWindow then
		return FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) == cf
	end
	return false
end

-- The tab name pulses while a whisper is unseen (with or without the skin).
local function pulseFor(tab, fs)
	if flagged(tab, "pulse") then return flagged(tab, "pulse") end
	local g = fs:CreateAnimationGroup()
	g:SetLooping("BOUNCE")
	local a = g:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.35)
	a:SetDuration(0.6)
	flag(tab, "pulse", g)
	return g
end

local function paintTab(cf)
	local tab = tabOf(cf)
	if not tab then return end
	local fs = tab.GetFontString and tab:GetFontString() or _G[tab:GetName() .. "Text"]
	if not fs then return end
	if not flagged(tab, "skinned") and not alerted[cf] and not flagged(tab, "pulse") then return end -- (the game's own look)
	if alerted[cf] then pulseFor(tab, fs) end
	local c = alerted[cf] and PINK or (isSelected(cf) and GOLD or GRAY)
	if flagged(tab, "skinned") or alerted[cf] then fs:SetTextColor(c[1], c[2], c[3]) end
	local line = flagged(tab, "line")
	if line then
		line:SetShown(isSelected(cf) or alerted[cf] and true or false)
		line:SetColorTexture(c[1], c[2], c[3], 0.9)
	end
	local pulse = flagged(tab, "pulse")
	if pulse then
		if alerted[cf] then
			if not pulse:IsPlaying() then pulse:Play() end
		elseif pulse:IsPlaying() then
			pulse:Stop()
			fs:SetAlpha(1)
			-- Unskinned: back to the game's tab colour.
			if not flagged(tab, "skinned") and NORMAL_FONT_COLOR then fs:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b) end
		end
	end
end

local function paintAllTabs()
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local cf = _G["ChatFrame" .. i]
		if cf then paintTab(cf) end
	end
	if CHAT_FRAMES then
		for _, name in ipairs(CHAT_FRAMES) do
			local cf = _G[name]
			if cf then paintTab(cf) end
		end
	end
end

local function skinTab(cf)
	local tab = tabOf(cf)
	if not tab or flagged(tab, "skinned") then return end
	flag(tab, "skinned", true)
	local fs = tab.GetFontString and tab:GetFontString() or _G[tab:GetName() .. "Text"]
	-- Every texture on the tab goes, except the game's own new-message glow.
	for _, r in ipairs({ tab:GetRegions() }) do
		if r.GetObjectType and r:GetObjectType() == "Texture" and r ~= tab.glow then
			r:SetTexture(nil)
			r:SetAlpha(0)
		end
	end
	for _, key in ipairs({ "Left", "Middle", "Right", "SelectedLeft", "SelectedMiddle", "SelectedRight",
		"HighlightLeft", "HighlightMiddle", "HighlightRight", "ActiveLeft", "ActiveMiddle", "ActiveRight" }) do
		local t = tab[key] or _G[tab:GetName() .. key]
		if t and t.SetTexture then t:SetTexture(nil) t:SetAlpha(0) end
	end
	-- A thin line under the tab you are on (pink while a whisper is unseen).
	local line = tab:CreateTexture(nil, "OVERLAY")
	flag(tab, "line", line)
	line:SetHeight(2)
	line:SetPoint("BOTTOMLEFT", 6, 2)
	line:SetPoint("BOTTOMRIGHT", -6, 2)
	line:Hide()
	if fs then
		fs:SetShadowColor(0, 0, 0, 1)
		fs:SetShadowOffset(1, -1)
	end
	paintTab(cf)
end

---------------------------------------------------------------------------
-- Chat windows
---------------------------------------------------------------------------
local BUTTONS = { "ChatFrameMenuButton", "ChatFrameChannelButton", "FriendsMicroButton", "QuickJoinToastButton",
	"ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton", "TextToSpeechButton" }

-- Do not call SetClampRectInsets on the chat frame. That call taints the
-- frame. A tainted chat frame does not draw lines whose names the game is
-- hiding: in a dungeon, and while you are dead. The game's own inset stays.

-- The input box sits over the tab row while you type (the tabs aren't
-- needed then), instead of under the window, so nothing hangs below it.
local function placeEditBox(cf, eb)
	flag(eb, "placing", true)
	eb:ClearAllPoints()
	eb:SetPoint("BOTTOMLEFT", cf, "TOPLEFT", -4, 3)
	eb:SetPoint("BOTTOMRIGHT", cf, "TOPRIGHT", 4, 3)
	eb:SetHeight(26)
	flag(eb, "placing", false)
end

-- Not typing: the input box is invisible and sits behind the tab row.
-- The game keeps that box on screen in the IM chat style and turns its
-- mouse back on after each fade, which put an invisible bar over the tabs.
local function quietEditBox(eb)
	local typing = eb:HasFocus()
	flag(eb, "fading", true)
	eb:SetAlpha(typing and 1 or 0)
	flag(eb, "fading", false)
	flag(eb, "mouse", true)
	eb:EnableMouse(typing)
	if eb.SetMouseClickEnabled then eb:SetMouseClickEnabled(typing) end
	flag(eb, "mouse", false)
	local strata = typing and "DIALOG" or "BACKGROUND"
	if eb:GetFrameStrata() ~= strata then pcall(eb.SetFrameStrata, eb, strata) end
end

local function skinFrame(cf)
	if not cf or flagged(cf, "skinned") then return end
	flag(cf, "skinned", true)
	local name = cf:GetName()
	-- The game's background and its corner pieces.
	for _, tex in ipairs(CHAT_FRAME_TEXTURES or { "Background", "TopLeftTexture", "BottomLeftTexture",
		"TopRightTexture", "BottomRightTexture", "LeftTexture", "RightTexture", "BottomTexture", "TopTexture" }) do
		local t = _G[name .. tex]
		if t and t.SetTexture then t:SetTexture(nil) end
	end
	flag(cf, "panel", flatPanel(cf, 4, 0.6))
	bury(_G[name .. "ButtonFrame"] or cf.buttonFrame)
	-- The input box: flat, one shade darker.
	local eb = _G[name .. "EditBox"] or cf.editBox
	if eb and not flagged(eb, "skinned") then
		flag(eb, "skinned", true)
		for _, part in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
			local t = _G[eb:GetName() .. part] or eb[part]
			if t and t.SetTexture then t:SetTexture(nil) t:SetAlpha(0) end
		end
		local p = flatPanel(eb, -2, 0.85)
		p:SetPoint("TOPLEFT", 2, -2)
		p:SetPoint("BOTTOMRIGHT", -2, 2)
		flag(eb, "panel", p)
		placeEditBox(cf, eb)
		-- The game re-anchors it now and then (chat style changes, docking).
		hooksecurefunc(eb, "SetPoint", function(self)
			if not flagged(self, "placing") then placeEditBox(cf, self) end
		end)
		hooksecurefunc(eb, "EnableMouse", function(self, enabled)
			if flagged(self, "mouse") or self:HasFocus() or not enabled then return end
			flag(self, "mouse", true)
			self:EnableMouse(false)
			if self.SetMouseClickEnabled then self:SetMouseClickEnabled(false) end
			flag(self, "mouse", false)
		end)
		eb:HookScript("OnEditFocusGained", quietEditBox)
		eb:HookScript("OnEditFocusLost", quietEditBox)
		eb:HookScript("OnShow", quietEditBox)
		-- The game fades it back in on its own: keep it at 0 unless typing.
		hooksecurefunc(eb, "SetAlpha", function(self)
			if not flagged(self, "fading") and not self:HasFocus() then quietEditBox(self) end
		end)
		quietEditBox(eb)
	end
	skinTab(cf)
end

local function skinAll()
	if not skinOn() then return end
	for i = 1, (NUM_CHAT_WINDOWS or 10) do skinFrame(_G["ChatFrame" .. i]) end
	if CHAT_FRAMES then
		for _, n in ipairs(CHAT_FRAMES) do skinFrame(_G[n]) end
	end
	for _, n in ipairs(BUTTONS) do bury(_G[n]) end
end

-- Do not assign CHAT_SAY_GET, CHAT_PARTY_GET, CHAT_WHISPER_GET, or the
-- other CHAT_*_GET strings. An addon write taints the global. The chat
-- window builds each line from those strings. In a dungeon, and while you
-- are dead, the name in the line is hidden from addons, and a tainted
-- format string makes the game drop the line. Putting the game's own
-- string back is still an addon write, so it stays tainted. Leave them.
--
-- Do not take a drawn line off the window and add a shorter copy
-- (RemoveMessagesByPredicate plus AddMessage). That copy never draws in a
-- dungeon or a fight, and the original is already gone. Do not call
-- SetClampRectInsets on the chat frame either: that taints the frame, and
-- a tainted chat frame drops those same lines, including while you are dead.

---------------------------------------------------------------------------
-- Whisper alerts
---------------------------------------------------------------------------
local WHISPER_EVENTS = { CHAT_MSG_WHISPER = "WHISPER", CHAT_MSG_BN_WHISPER = "BN_WHISPER" }

-- The chat windows that show whispers (usually just the main one).
local function whisperFrames()
	local list = {}
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local cf = _G["ChatFrame" .. i]
		if cf and cf.messageTypeList then
			for _, t in ipairs(cf.messageTypeList) do
				if t == "WHISPER" then list[#list + 1] = cf break end
			end
		end
	end
	if #list == 0 and ChatFrame1 then list[1] = ChatFrame1 end
	return list
end

local function typing()
	local eb = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
	return eb and eb:IsShown() and eb:HasFocus() or false
end

local function clearOnClick(cf)
	local tab = tabOf(cf)
	if not tab or flagged(tab, "clickHooked") then return end
	flag(tab, "clickHooked", true)
	tab:HookScript("OnClick", function()
		alerted[cf] = nil
		paintAllTabs()
	end)
end

local function onWhisper()
	if not whisperOn() then return end
	if FlashClientIcon then pcall(FlashClientIcon) end -- (only does anything while the game is in the background)
	if typing() then return end
	for _, cf in ipairs(whisperFrames()) do
		alerted[cf] = true
		clearOnClick(cf)
	end
	paintAllTabs()
end

local function seen()
	if not next(alerted) then return end
	wipe(alerted)
	paintAllTabs()
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------
if hooksecurefunc then
	if FCF_OpenTemporaryWindow then
		hooksecurefunc("FCF_OpenTemporaryWindow", function()
			C_Timer.After(0, function() skinAll() end)
		end)
	end
	if FCFTab_UpdateColors then hooksecurefunc("FCFTab_UpdateColors", function() paintAllTabs() end) end
	if FCF_Tab_OnClick then hooksecurefunc("FCF_Tab_OnClick", function() C_Timer.After(0, paintAllTabs) end) end
	if FCFDock_SelectWindow then hooksecurefunc("FCFDock_SelectWindow", function() C_Timer.After(0, paintAllTabs) end) end
	if ChatEdit_ActivateChat then hooksecurefunc("ChatEdit_ActivateChat", seen) end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "UPDATE_CHAT_WINDOWS", "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER" }) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
	if WHISPER_EVENTS[event] then onWhisper() return end
	stampChat()
	skinAll()
	paintAllTabs()
end)

ns.OnFeatureChanged(function(key)
	if key == "chatSkin" and skinOn() then skinAll() end
	if key == "chatWhisper" and not whisperOn() then seen() end
	if key == "chatTime" then stampChat() end
end)
