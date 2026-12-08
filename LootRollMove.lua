-- Move loot rolls: drag the roll windows themselves, or /zyde rolls for a box
-- to drag when no roll is up (a drag on the roll itself didn't always take).
-- One saved spot for the stack.
local _, ns = ...

local dragging = false
local placing = false
local armed = {}

local function db()
	ZydeForeverDB = ZydeForeverDB or {}
	return ZydeForeverDB
end

local function secret(v) return ns.isSecret and ns.isSecret(v) end

local function frameCount()
	local n = NUM_GROUP_LOOT_FRAMES
	if type(n) ~= "number" or n < 1 then return 4 end
	return n
end

local function shownFrames()
	local list = {}
	for i = 1, frameCount() do
		local f = _G["GroupLootFrame" .. i]
		if f and f.IsShown and f:IsShown() then list[#list + 1] = f end
	end
	return list
end

local function stride(frame)
	local h = frame:GetHeight()
	if secret(h) or type(h) ~= "number" or h < 10 then return 68 end
	return h + 4
end

local function saved()
	local p = db().rollPos
	if type(p) ~= "table" or type(p.x) ~= "number" or type(p.y) ~= "number" then return nil end
	return p
end

-- Put every open roll window in the remembered spot, stacked downward.
local function placeShown()
	if placing or dragging or not ns.F("rollMove") then return end
	local p = saved()
	if not p then return end
	local list = shownFrames()
	if #list == 0 then return end
	placing = true
	local y = p.y
	for _, frame in ipairs(list) do
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x, y)
		y = y - stride(frame)
	end
	placing = false
end

-- The dragged window's screen spot becomes the top of the stack.
local function saveFrom(frame)
	local left, top = frame:GetLeft(), frame:GetTop()
	if secret(left) or secret(top) or type(left) ~= "number" or type(top) ~= "number" then return end
	local index = 1
	for i, f in ipairs(shownFrames()) do
		if f == frame then index = i break end
	end
	db().rollPos = { x = left, y = top + (index - 1) * stride(frame) }
end

-- The toast is not a mouse frame. Only the icon and the roll buttons take clicks,
-- so a drag on the window itself never started. Mouse stays off until the option is on.
local function useMouse(frame, on)
	if not frame or not frame.EnableMouse then return end
	if on then
		frame:EnableMouse(true)
		if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(true) end
		if frame.SetMouseMotionEnabled then frame:SetMouseMotionEnabled(true) end
		frame.zydeRollMouse = true
	elseif frame.zydeRollMouse then
		frame:EnableMouse(false)
		if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(false) end
		frame.zydeRollMouse = nil
	end
end

-- Once a roll's item has been handed out, that toast is finished. The game
-- keeps it (and the empty roll container) up until the timer ends.
local function tuckContainer()
	if #shownFrames() > 0 then return end
	local box = GroupLootContainer
	if not box then return end
	if box:IsShown() then box:Hide() end
	-- Moved rolls leave this container where it was, still taking clicks.
	if ns.F("rollMove") and box.EnableMouse then box:EnableMouse(false) end
end

local function itemID(link)
	link = secret(link) and nil or link
	if type(link) ~= "string" then return nil end
	return link:match("item:(%d+)")
end

local function hideRoll(frame)
	if not frame or not frame.IsShown or not frame:IsShown() then return end
	if GroupLootFrame_Remove then pcall(GroupLootFrame_Remove, frame) end
	if frame:IsShown() then frame:Hide() end
end

local function hideRollsFor(id)
	if not id then return end
	local hid = false
	for i = 1, frameCount() do
		local frame = _G["GroupLootFrame" .. i]
		local rollID = frame and frame.rollID
		local link
		if frame and frame:IsShown() and GetLootRollItemLink and not secret(rollID) then
			link = GetLootRollItemLink(rollID)
		end
		if itemID(link) == id then
			hideRoll(frame)
			hid = true
		end
	end
	if hid then tuckContainer() end
end

local function rollPattern(fmt)
	if type(fmt) ~= "string" then return nil end
	fmt = fmt:gsub("|HlootHistory:.-|h.-|h:?%s*", "")
	local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
	p = p:gsub("%%%d%$s", "(.+)"):gsub("%%s", "(.+)")
	p = p:gsub("%%%d%$d", "(%%d+)"):gsub("%%d", "(%%d+)")
	return "^" .. p
end

local donePatterns
local function rollDone(msg)
	if not donePatterns then
		donePatterns = {}
		local names = { "LOOT_ROLL_YOU_WON", "LOOT_ROLL_WON", "LOOT_ROLL_ALL_PASSED", "LOOT_ITEM", "LOOT_ITEM_MULTIPLE" }
		for _, kind in ipairs({ "NEED", "GREED", "DE", "TRANSMOG" }) do
			names[#names + 1] = "LOOT_ROLL_YOU_WON_NO_SPAM_" .. kind
			names[#names + 1] = "LOOT_ROLL_WON_NO_SPAM_" .. kind
		end
		for _, name in ipairs(names) do
			local p = rollPattern(_G[name])
			if p then donePatterns[#donePatterns + 1] = p end
		end
	end
	for _, p in ipairs(donePatterns) do
		if msg:match(p) then return true end
	end
end

local rollWatch = CreateFrame("Frame")
rollWatch:RegisterEvent("CHAT_MSG_LOOT")
rollWatch:SetScript("OnEvent", function(_, _, msg)
	if secret(msg) or type(msg) ~= "string" then return end
	if not rollDone(msg) then return end
	hideRollsFor(msg:match("item:(%d+)"))
end)

local function arm(frame)
	if not frame or armed[frame] or not frame.HookScript then return end
	armed[frame] = true
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	useMouse(frame, ns.F("rollMove"))
	-- The group loot container anchors every roll to itself. Put them back
	-- on the saved spot after that, or a drag never sticks.
	if frame.SetPoint and not frame.zydeRollPoints then
		frame.zydeRollPoints = true
		hooksecurefunc(frame, "SetPoint", function(self)
			if placing or dragging or not ns.F("rollMove") or not saved() then return end
			if self.zydeRollQueued then return end
			self.zydeRollQueued = true
			C_Timer.After(0, function()
				self.zydeRollQueued = nil
				placeShown()
			end)
		end)
	end
	local prevStart = frame:GetScript("OnDragStart")
	local prevStop = frame:GetScript("OnDragStop")
	frame:SetScript("OnDragStart", function(self)
		if prevStart then prevStart(self) end
		if not ns.F("rollMove") then return end
		dragging = true
		if not pcall(self.StartMoving, self) then dragging = false end
	end)
	frame:SetScript("OnDragStop", function(self)
		pcall(self.StopMovingOrSizing, self)
		dragging = false
		if ns.F("rollMove") then saveFrom(self) end
		if prevStop then prevStop(self) end
		if ns.F("rollMove") then placeShown() end
	end)
	pcall(frame.HookScript, frame, "OnShow", function() C_Timer.After(0, placeShown) end)
	pcall(frame.HookScript, frame, "OnHide", function() C_Timer.After(0, function()
		placeShown()
		if #shownFrames() == 0 then tuckContainer() end
	end) end)
	-- The item icon is its own button, so a drag that starts there moves the roll too.
	local icon = frame.IconFrame or frame.Icon
	if icon and icon.RegisterForDrag and not icon.zydeRollDrag then
		icon.zydeRollDrag = true
		icon:RegisterForDrag("LeftButton")
		local start, stop = frame:GetScript("OnDragStart"), frame:GetScript("OnDragStop")
		icon:SetScript("OnDragStart", function() if start then start(frame) end end)
		icon:SetScript("OnDragStop", function() if stop then stop(frame) end end)
	end
end

local function armAll()
	for i = 1, frameCount() do arm(_G["GroupLootFrame" .. i]) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("START_LOOT_ROLL")
events:SetScript("OnEvent", function()
	armAll()
	C_Timer.After(0, placeShown)
end)

-- /zyde rolls: a box where the rolls open. Drag it, then /zyde rolls (or its
-- Done) to put it away.
local mover
local function makeMover()
	if mover then return mover end
	mover = CreateFrame("Frame", "ZydeForeverRollMover", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	mover:SetSize(260, 64)
	mover:SetFrameStrata("DIALOG")
	mover:SetClampedToScreen(true)
	mover:SetMovable(true)
	mover:EnableMouse(true)
	mover:RegisterForDrag("LeftButton")
	if mover.SetBackdrop then
		mover:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		mover:SetBackdropColor(0.1, 0.1, 0.12, 0.85)
		mover:SetBackdropBorderColor(1, 0.82, 0.2, 1)
	end
	local text = mover:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	text:SetPoint("CENTER", 0, 6)
	text:SetText("Loot rolls open here")
	local hint = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("TOP", text, "BOTTOM", 0, -4)
	hint:SetText("Drag me. Click to finish.")
	mover:SetScript("OnDragStart", function(self) self.dragged = true self:StartMoving() end)
	mover:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local left, top = self:GetLeft(), self:GetTop()
		if not secret(left) and not secret(top) and type(left) == "number" and type(top) == "number" then
			db().rollPos = { x = left, y = top }
			placeShown()
		end
	end)
	mover:SetScript("OnMouseUp", function(self, button)
		if self.dragged then self.dragged = nil return end -- (the end of a drag, not a click)
		if button == "LeftButton" then self:Hide() end
	end)
	mover:SetScript("OnHide", function(self) self:StopMovingOrSizing() end)
	mover:Hide()
	return mover
end

function ns.RollMover()
	if not ns.F("rollMove") then
		print("|cff66ccffZyde_Forever|r: tick Move loot rolls in /zyde first")
		return
	end
	local m = makeMover()
	if m:IsShown() then m:Hide() return end
	m:ClearAllPoints()
	local p = saved()
	if p then m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x, p.y)
	else m:SetPoint("CENTER", 0, 120) end
	m:Show()
end

ns.OnFeatureChanged(function(key)
	if key ~= "rollMove" then return end
	if not ns.F("rollMove") then
		if mover then mover:Hide() end
		if GroupLootContainer and GroupLootContainer.EnableMouse then GroupLootContainer:EnableMouse(true) end
	end
	local on = ns.F("rollMove")
	armAll()
	for i = 1, frameCount() do
		local frame = _G["GroupLootFrame" .. i]
		if frame then useMouse(frame, on) end
	end
	if on then placeShown() end
end)
