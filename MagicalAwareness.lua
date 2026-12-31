-- Magical Awareness. At level 60, while the buff is missing, the Elemental
-- Attractor (or the Arcane Censer, which gives the same buff) is used to put
-- it back on. The buff lasts 2 hours. The game blocks an addon from using
-- the item by itself, so a small button appears and one click uses it.
local _, ns = ...

local BUFF_SPELL = 1297774
local BUFF_NAME = "Magical Awareness"
local ITEMS = {
	{ id = 281371, name = "Elemental Attractor" },
	{ id = 275730, name = "Arcane Censer" },
}
local RETRY = 5

local button, ticker
local refresh

local function on()
	return ns.F and ns.F("magicalAwareness") and true or false
end

local function secret(v) return ns.isSecret and ns.isSecret(v) end

local function safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
	return nil
end

local function levelOK()
	local level = UnitLevel and UnitLevel("player")
	return not secret(level) and level == 60
end

-- true when the buff is on, false when it is missing, nil when it can't be read.
local function buffUp()
	if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
		local aura = safe(C_UnitAuras.GetPlayerAuraBySpellID, BUFF_SPELL)
		if type(aura) == "table" then return true end
	end
	if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
		local aura = safe(C_UnitAuras.GetAuraDataBySpellName, "player", BUFF_NAME, "HELPFUL")
		if type(aura) == "table" then return true end
	end
	-- Older aura read, in case the client lacks the calls above.
	if UnitBuff then
		for i = 1, 40 do
			local name = safe(UnitBuff, "player", i)
			if name == nil then break end
			if not secret(name) and name == BUFF_NAME then return true end
		end
	end
	if InCombatLockdown and InCombatLockdown() then return nil end
	return false
end

-- The first of the two items in the bags, or nil.
local function carried()
	local count = (C_Item and C_Item.GetItemCount) or GetItemCount
	for _, item in ipairs(ITEMS) do
		local n = safe(count, item.id)
		if not secret(n) and type(n) == "number" and n > 0 then return item end
	end
	return nil
end

local function cooling(id)
	local fn = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
	local start, duration = safe(fn, id)
	if secret(start) or secret(duration) or type(start) ~= "number" or type(duration) ~= "number" then return false end
	return start > 0 and duration > 1.5 and start + duration > GetTime()
end

local function busy()
	if InCombatLockdown and InCombatLockdown() then return true end
	if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return true end
	if UnitCastingInfo and UnitCastingInfo("player") then return true end
	if UnitChannelInfo and UnitChannelInfo("player") then return true end
	if CursorHasItem and CursorHasItem() then return true end
	if SpellIsTargeting and SpellIsTargeting() then return true end
	return false
end

local function hideButton()
	if button and button:IsShown() and not InCombatLockdown() then button:Hide() end
end

local function showButton(item)
	if InCombatLockdown() then return end
	if not button then
		button = CreateFrame("Button", "ZydeForeverMagicalAwareness", UIParent, "SecureActionButtonTemplate, BackdropTemplate")
		button:SetSize(200, 28)
		button:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
		button:SetFrameStrata("HIGH")
		button:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
		button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		button:SetBackdropColor(0.05, 0.05, 0.06, 0.92)
		button:SetBackdropBorderColor(0, 0, 0, 1)
		button:SetAttribute("type", "item")
		button.icon = button:CreateTexture(nil, "ARTWORK")
		button.icon:SetSize(22, 22)
		button.icon:SetPoint("LEFT", 3, 0)
		button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		button.label:SetPoint("LEFT", button.icon, "RIGHT", 6, 0)
		button.label:SetPoint("RIGHT", -6, 0)
		button.label:SetJustifyH("LEFT")
		button:Hide()
	end
	local icon
	if C_Item and C_Item.GetItemIconByID then icon = safe(C_Item.GetItemIconByID, item.id) end
	if (not icon or secret(icon)) and GetItemIcon then icon = safe(GetItemIcon, item.id) end
	button.icon:SetTexture((icon and not secret(icon)) and icon or "Interface\\Icons\\INV_Misc_QuestionMark")
	button:SetAttribute("item", "item:" .. item.id)
	button.label:SetText("Use " .. item.name)
	button:Show()
end

-- Look again soon. The button cannot be shown or hidden during a fight.
local function askLater()
	if ticker then return end
	ticker = C_Timer.NewTimer(RETRY, function()
		ticker = nil
		refresh()
	end)
end

refresh = function()
	if not on() or not levelOK() then hideButton() return end
	local up = buffUp()
	if up ~= false then
		if up then hideButton() end
		return
	end
	local item = carried()
	if not item then hideButton() return end
	-- Showing the button is blocked in combat, and the item is on cooldown
	-- or you are busy. Check again shortly.
	if busy() or cooling(item.id) then askLater() return end
	showButton(item)
end

local ev = CreateFrame("Frame")
for _, event in ipairs({
	"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
	"UNIT_AURA", "BAG_UPDATE_DELAYED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
}) do
	pcall(ev.RegisterEvent, ev, event)
end
ev:SetScript("OnEvent", function(_, event, unit)
	if event == "UNIT_AURA" and unit ~= "player" then return end
	if event == "UNIT_AURA" and buffUp() then
		hideButton()
		return
	end
	refresh()
end)

ns.OnFeatureChanged(function(key)
	if key ~= "magicalAwareness" then return end
	if on() then refresh() else hideButton() end
end)
