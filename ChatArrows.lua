-- Arrow keys in the chat box. The chat edit box is built to ignore them, so
-- Forever uses them to turn. While that box has focus, the arrows belong to
-- the text instead: left and right move the caret, up and down walk the lines
-- already sent (the box's own history). A slash-command name list still takes
-- up and down while it is open, which is how that list already works.
--
-- SetAltArrowKeyMode(false) is the switch. The edit box then eats the keys,
-- so they do not also turn the character. The name list turns the switch back
-- on when it closes, so it is put back each time the box is shown or focused.

local _, ns = ...

-- Option "chatArrows" (on until unticked). Off puts the game's own setting
-- back: the arrows turn you even while the box is open.
local function on() return not ns.F or ns.F("chatArrows") end

local function apply(edit)
	if edit and edit.SetAltArrowKeyMode then
		edit:SetAltArrowKeyMode(not on())
	end
end

local function arm(edit)
	if not edit or not edit.SetAltArrowKeyMode then return end
	apply(edit)
	if edit.zydeChatArrows then return end
	edit.zydeChatArrows = true
	edit:HookScript("OnShow", apply)
	edit:HookScript("OnEditFocusGained", apply)
end

local function armAll()
	local n = NUM_CHAT_WINDOWS or 10
	for i = 1, n do
		arm(_G["ChatFrame" .. i .. "EditBox"])
	end
	if type(CHAT_FRAMES) == "table" then
		for _, name in pairs(CHAT_FRAMES) do
			local frame = _G[name]
			if frame and frame.editBox then arm(frame.editBox) end
		end
	end
end

if type(AutoComplete_HideIfAttachedTo) == "function" then
	hooksecurefunc("AutoComplete_HideIfAttachedTo", function(parent)
		if parent and parent.zydeChatArrows then apply(parent) end
	end)
end

if ChatFrameUtil and type(ChatFrameUtil.ActivateChat) == "function" then
	hooksecurefunc(ChatFrameUtil, "ActivateChat", function(edit) arm(edit) end)
end
if type(ChatEdit_ActivateChat) == "function" then
	hooksecurefunc("ChatEdit_ActivateChat", function(edit) arm(edit) end)
end
if type(FCF_OpenNewWindow) == "function" then
	hooksecurefunc("FCF_OpenNewWindow", armAll)
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_LOGIN")
driver:RegisterEvent("ADDON_LOADED")
driver:SetScript("OnEvent", armAll)
armAll()

if ns.OnFeatureChanged then
	ns.OnFeatureChanged(function(key)
		if key == "chatArrows" then armAll() end
	end)
end
