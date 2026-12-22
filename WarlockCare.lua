-- Zyde_Forever: warlock care, the warlock's side of hunter ammo and pet care.
--   Soul shards (option soulShards)
--     * How many you carry, as an extra line in the XP readout (yellow under 3, red at 0).
--     * A warning when you leave a town or inn low on them.
--   Demon care (option demonCare)
--     * "Summon demon" key: the demon you summoned last (else the best you know), or your
--       Imp with no shard for it. In a fight Fel Domination goes first, if you know it.
--     * "Healthstone" key: uses the best one you carry, or makes one when you have none.
--     * Torment reminder: on autocast in a group it pulls mobs off your tank; off when
--       solo, your Voidwalker doesn't hold them.
-- Set the keys in Options > Keybindings > Zyde Forever. The fight tiles (Nightfall, Spell
-- Lock, Health Funnel...) are in Reminders.lua.
--
-- /zyde shardwarn <number> - warn when leaving town with fewer shards than this

local ADDON, ns = ...

local DEMON_BIND = "CLICK ZydeForeverSummonDemon:LeftButton"
local STONE_BIND = "CLICK ZydeForeverHealthstone:LeftButton"
_G["BINDING_NAME_" .. DEMON_BIND] = "Summon demon (warlock)"
_G["BINDING_NAME_" .. STONE_BIND] = "Use or make a Healthstone (warlock)"

local _, playerClass = UnitClass("player")
if playerClass ~= "WARLOCK" then return end

local P = "|cff66ccffZyde_Forever|r: "
local SOUL_SHARD = 6265
local WARN_DEFAULT = 3
local FEL_DOMINATION, DRAIN_SOUL = 18708, 1120
local IMP = 688
local DEMONS = { -- best first: { summon spell, name }. All but the Imp take a shard.
	{ 691, "Felhunter" }, { 712, "Succubus" }, { 697, "Voidwalker" }, { IMP, "Imp" },
}
local CREATE_HEALTHSTONE = { 6201, 6202, 5699, 11729, 11730 }
-- Weakest first. The improved ones have their own IDs.
local HEALTHSTONES = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013 }
local TORMENT = 3716
local TORMENT_IDS = { [3716] = true, [7809] = true, [7810] = true, [7811] = true, [11774] = true, [11775] = true }

local safe, isSecret = ns.safe, ns.isSecret
local function plain(v) if isSecret(v) then return nil end return v end
local function db() ZydeForeverDB = ZydeForeverDB or {} return ZydeForeverDB end

local function spellName(id)
	return plain((C_Spell and C_Spell.GetSpellName and safe(C_Spell.GetSpellName, id))
		or (GetSpellInfo and safe(GetSpellInfo, id)))
end
local function knows(id)
	return (IsPlayerSpell and plain(safe(IsPlayerSpell, id))) or (IsSpellKnown and plain(safe(IsSpellKnown, id))) or false
end
local function itemCount(id)
	local f = (C_Item and C_Item.GetItemCount) or GetItemCount
	return tonumber(plain(safe(f, id))) or 0
end
local function keyText(binding)
	local key = GetBindingKey(binding)
	if not key then return "" end
	return " [" .. (GetBindingText and GetBindingText(key, "KEY_") or key) .. "]"
end
local function demonOut()
	return plain(UnitExists("pet")) and not plain(UnitIsDead("pet")) and true or false
end

---------------------------------------------------------------------------
-- What you carry. A stone Forever gave a new item ID is found by its name.
---------------------------------------------------------------------------
local function bagItem(word)
	for _, info in ipairs(ns.Bags.items()) do
		local link = plain(info.hyperlink)
		local name = type(link) == "string" and link:match("%[(.-)%]")
		if name and name:lower():find(word, 1, true) and not name:lower():find("create", 1, true) then return info.itemID end
	end
end
local function healthstone()
	for i = #HEALTHSTONES, 1, -1 do
		if itemCount(HEALTHSTONES[i]) > 0 then return HEALTHSTONES[i] end
	end
	return bagItem("healthstone")
end

local W = {}
ns.Warlock = W
W.BagItem, W.Healthstone = bagItem, healthstone
function W.Shards() return itemCount(SOUL_SHARD) end

---------------------------------------------------------------------------
-- Soul shards: the line in the XP readout, its tooltip, leaving town low
---------------------------------------------------------------------------
local function shardsOn() return ns.F("soulShards") end
-- Before you can make or spend one, the count means nothing.
local function usesShards() return knows(DRAIN_SOUL) or knows(697) or ns.knownRank(CREATE_HEALTHSTONE) ~= nil end

-- text, r, g, b - or nil when there's nothing to show.
function W.Line()
	if not shardsOn() or not usesShards() then return nil end
	local n = W.Shards()
	local r, g, b = 0.78, 0.6, 1
	if n == 0 then r, g, b = 1, 0.25, 0.2 elseif n < 3 then r, g, b = 1, 0.82, 0 end
	return "Shards " .. n, r, g, b
end

function W.Tooltip(tt)
	tt:AddLine("Soul Shards", 0.78, 0.6, 1)
	tt:AddDoubleLine("In your bags", W.Shards(), 1, 1, 1, 1, 1, 1)
	local function row(label, has)
		tt:AddDoubleLine(label, has and "yes" or "none", 1, 1, 1, has and 0.4 or 1, has and 1 or 0.4, 0.4)
	end
	if ns.knownRank(CREATE_HEALTHSTONE) then row("Healthstone", healthstone()) end
	if W.knowsSoulstone and W.knowsSoulstone() then row("Soulstone", bagItem("soulstone")) end
	tt:AddLine("Kill a mob with Drain Soul on it for a shard. Mobs that give no XP give none.", 0.6, 0.6, 0.6, true)
end

local readoutQueued = false
local function readoutSoon()
	if readoutQueued then return end
	readoutQueued = true
	C_Timer.After(0.3, function()
		readoutQueued = false
		if ns.UpdateXP then ns.UpdateXP() end
	end)
end

function W.GetWarn() return db().shardWarn or WARN_DEFAULT end

local wasResting, lastWarn = nil, -math.huge
local function warnIfLow()
	if not shardsOn() or not usesShards() or GetTime() - lastWarn < 300 then return end
	local n = W.Shards()
	if n >= W.GetWarn() then return end
	lastWarn = GetTime()
	local msg = n == 0 and "Leaving town with no Soul Shards!"
		or ("Leaving town with only %d Soul Shard%s"):format(n, n == 1 and "" or "s")
	if RaidNotice_AddMessage and RaidWarningFrame then
		RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo and ChatTypeInfo.RAID_WARNING or { r = 1, g = 0.3, b = 0.2 })
	end
	if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
	print(P .. msg)
end

function W.SetWarn(n, quiet)
	if not n then
		print(P .. ("leaving-town shard warning below %d. Use /zyde shardwarn <number> to change it (0 turns it off)")
			:format(W.GetWarn()))
		return
	end
	db().shardWarn = n
	if quiet then return end
	print(P .. (n > 0 and ("will warn when leaving town with fewer than %d Soul Shards"):format(n) or "leaving-town shard warning off"))
end

---------------------------------------------------------------------------
-- Demon care: which demon, and the two keys
---------------------------------------------------------------------------
local function careOn() return ns.F("demonCare") end

-- The options are shared by the account, so each warlock keeps their own demon.
local function me() return tostring(plain(UnitName("player"))) .. "-" .. tostring(GetRealmName and GetRealmName()) end
local function lastDemon() local t = db().lockDemon return type(t) == "table" and t[me()] or nil end

-- Summon spell and a short name for the demon the key brings out, or nil.
function W.Demon()
	local shards = W.Shards()
	local function can(id) return knows(id) and (id == IMP or shards > 0) end
	if careOn() then
		local last = lastDemon()
		if last and can(last) then
			for _, d in ipairs(DEMONS) do if d[1] == last then return last, d[2] end end
			return last, ((spellName(last) or "Demon"):gsub("^Summon ", ""))
		end
	end
	for _, d in ipairs(DEMONS) do if can(d[1]) then return d[1], d[2] end end
end
-- " [KEY]" for the reminder tiles, while the keys do something.
function W.DemonKey() return careOn() and keyText(DEMON_BIND) or "" end
function W.StoneKey() return careOn() and keyText(STONE_BIND) or "" end

local function secureButton(name)
	local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
	b:SetSize(1, 1)
	b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
	b:SetAlpha(0)
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", "")
	return b
end
local demonButton = secureButton("ZydeForeverSummonDemon")
local stoneButton = secureButton("ZydeForeverHealthstone")

local function updateButtons()
	if InCombatLockdown() then return end -- they can't change in combat
	local down = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")
	demonButton:RegisterForClicks(down and "AnyDown" or "AnyUp")
	stoneButton:RegisterForClicks(down and "AnyDown" or "AnyUp")
	local demon, stone = "", ""
	if careOn() then
		local id = W.Demon()
		local summon = id and spellName(id)
		if summon then
			local fel = knows(FEL_DOMINATION) and spellName(FEL_DOMINATION)
			demon = (fel and ("/cast [combat,nopet][combat,@pet,dead] " .. fel .. "\n") or "")
				.. "/cast [nopet][@pet,dead] " .. summon
		end
		local have, make = healthstone(), ns.knownRank(CREATE_HEALTHSTONE)
		if have then stone = "/use item:" .. have
		elseif make and spellName(make) then stone = "/cast " .. spellName(make) end
	end
	if demon ~= demonButton.text then demonButton:SetAttribute("macrotext", demon) demonButton.text = demon end
	if stone ~= stoneButton.text then stoneButton:SetAttribute("macrotext", stone) stoneButton.text = stone end
end

---------------------------------------------------------------------------
-- Torment on the pet bar: on autocast or not (nil: no Torment there)
---------------------------------------------------------------------------
local tormentState, tormentAt = nil, -1
local function readTorment()
	local torment = spellName(TORMENT)
	for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
		local r = { safe(GetPetActionInfo, i) }
		local name = plain(r[1])
		-- Newer clients: ..., autoCastEnabled (6), spellID (7). Older: one more field before.
		local seven = plain(r[7])
		local spellID, auto
		if type(seven) == "number" then spellID, auto = seven, plain(r[6]) else auto = seven end
		if (spellID and TORMENT_IDS[spellID]) or (name and torment and name == torment) then return auto and true or false end
	end
	return nil
end
local function tormentAutocast()
	if GetTime() - tormentAt >= 1 then tormentState, tormentAt = readTorment(), GetTime() end
	return tormentState
end

ns.AddReminder("lockTorment", "ZydeForeverLockTorment", ns.spellTexture(TORMENT, "Interface\\Icons\\Spell_Shadow_GatherShadows"),
	function(preview)
		if preview then return true, "Torment is on in a group" end
		if not ns.F("reminders") or not careOn() or not demonOut() then return false end
		local auto = tormentAutocast()
		if auto == nil then return false end
		local _, instance = IsInInstance()
		local grouped = IsInGroup() or instance == "party" or instance == "raid"
		if grouped and auto then
			return true, "Torment is on - right-click it on the pet bar so your demon doesn't steal the tank's mobs"
		end
		if not grouped and not auto and not InCombatLockdown() then
			return true, "Torment autocast is off - right-click it on the pet bar"
		end
		return false
	end)

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local queued = false
local function refreshSoon()
	readoutSoon()
	if queued then return end
	queued = true
	C_Timer.After(0.3, function() queued = false updateButtons() end)
end

local SUMMONS = {}
for _, d in ipairs(DEMONS) do SUMMONS[d[1]] = true end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, _, _, spellID)
	if event == "PLAYER_LOGIN" then
		for _, e in ipairs({ "BAG_UPDATE_DELAYED", "SPELLS_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
			"PLAYER_UPDATE_RESTING" }) do
			pcall(ev.RegisterEvent, ev, e)
		end
		pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")
		pcall(ev.RegisterUnitEvent, ev, "UNIT_PET", "player")
		wasResting = plain(IsResting()) and true or false
	elseif event == "PLAYER_UPDATE_RESTING" then
		local now = plain(IsResting()) and true or false
		if wasResting and not now then warnIfLow() end
		wasResting = now
		return
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local id = plain(spellID)
		if type(id) ~= "number" then return end
		-- (the Incubus shares the Succubus's slot; its spell is only known by name here)
		if not SUMMONS[id] and spellName(id) ~= "Summon Incubus" then return end
		local d = db()
		if type(d.lockDemon) ~= "table" then d.lockDemon = {} end
		d.lockDemon[me()] = id
	end
	refreshSoon()
end)

ns.OnFeatureChanged(function(key)
	if key == "soulShards" or key == "demonCare" then refreshSoon() end
end)
