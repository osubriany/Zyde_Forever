-- Zyde_Forever: boss alerts. There is no Deadly Boss Mods here, so this
-- times the warnings itself. A few seconds before a boss ability (or as its
-- cast starts) its callout shows big in the middle of the screen with the
-- raid warning sound ("FLAMESTRIKE - MOVE IN 3"). Only you see it.
--
-- What sets a callout off (see BossAlertsData.lua):
--   * the boss starting the cast (matched by spell ID, else by name)
--   * a timer from the pull and between casts. Every time the boss is seen
--     casting it, the next one is timed from that cast, and the gaps are
--     learned (like the flight timer): your own pulls replace the numbers.
--   * the boss's health nearing a phase
--   * a debuff landing on you, or a boss emote
-- The game hides some of this from addons in places. Whatever it hides is
-- skipped, and the rest still works.
--
-- /ra (or /raids, or /zyde ra) opens a list of raids and dungeons. Click one
-- for its bosses, each callout and its timing. Click a callout to see it.

local _, ns = ...
local isSecret = ns.isSecret
local P = "|cff66ccffZyde_Forever|r: "
local DATA = ns.BossAlertData or {}
local GOLD = { 1, 0.82, 0.2 }
local PURPLE = { 0.69, 0.35, 1 }

local function on() return ns.F and ns.F("bossAlerts") end
local function plain(v) if isSecret(v) then return nil end return v end
local function low(s) return type(s) == "string" and s:lower() or nil end

local function db()
	ZydeForeverDB = ZydeForeverDB or {}
	local d = ZydeForeverDB
	if type(d.bossLearned) ~= "table" then d.bossLearned = {} end
	return d
end

---------------------------------------------------------------------------
-- Lookups: boss by name, and each call's key for what it has learned.
---------------------------------------------------------------------------
local byName = {}
for _, inst in ipairs(DATA) do
	for _, boss in ipairs(inst.bosses) do
		boss.inst = inst
		byName[boss.name:lower()] = boss
		for _, a in ipairs(boss.alias or {}) do byName[a:lower()] = boss end
		for i, c in ipairs(boss.calls) do
			c.boss = boss
			c.key = inst.name .. "|" .. boss.name .. "|" .. (c.spell or tostring(i))
			c.lead = c.lead or 5
		end
	end
end

local byKey = {}
for _, boss in pairs(byName) do byKey[boss.inst.name .. "|" .. boss.name] = boss end

local function learned(c)
	local L = db().bossLearned[c.key]
	return type(L) == "table" and L or nil
end
local function firstOf(c) local L = learned(c) return (L and L.first) or c.first end
local function everyOf(c) local L = learned(c) return (L and L.every) or c.every end

-- A running mean of the last few, as the flight timer keeps its times.
local function learn(c, field, value)
	if type(value) ~= "number" or value <= 0 then return end
	local all = db().bossLearned
	local L = all[c.key]
	if type(L) ~= "table" then L = {} all[c.key] = L end
	local nField = field .. "N"
	local n = math.min((L[nField] or 0) + 1, 5)
	L[nField] = n
	L[field] = L[field] and (L[field] + (value - L[field]) / n) or value
	L[field] = math.floor(L[field] * 10 + 0.5) / 10
end

---------------------------------------------------------------------------
-- The banner: up to three callouts stacked in the middle of the screen.
---------------------------------------------------------------------------
local holder = CreateFrame("Frame", "ZydeForeverBossAlerts", UIParent)
holder:SetSize(900, 150)
holder:SetFrameStrata("HIGH")
holder:SetMovable(true)
holder:SetClampedToScreen(true)
holder:EnableMouse(false)
holder:RegisterForDrag("LeftButton")
local function placeHolder()
	holder:ClearAllPoints()
	local p = db().bossAlertPos
	if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then
		holder:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p.x, p.y)
	else
		holder:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
	end
end
placeHolder()
holder:SetScript("OnDragStart", function(self) self:StartMoving() end)
holder:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local x, y = self:GetCenter()
	if type(x) == "number" and type(y) == "number" then db().bossAlertPos = { x = x, y = y } end
end)
holder.edge = holder:CreateTexture(nil, "BACKGROUND")
holder.edge:SetAllPoints()
holder.edge:SetColorTexture(PURPLE[1], PURPLE[2], PURPLE[3], 0.18)
holder.edge:Hide()

local LINES = 3
local bannerLines = {}
for i = 1, LINES do
	local fs = holder:CreateFontString(nil, "OVERLAY")
	if not fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", i == 1 and 40 or 30, "OUTLINE") then
		fs:SetFontObject("GameFontNormalHuge")
	end
	fs:SetPoint("TOP", holder, "TOP", 0, -(i - 1) * 46)
	fs:SetShadowOffset(2, -2)
	fs:Hide()
	bannerLines[i] = fs
end

local showing = {} -- { text, ends (GetTime), countTo (GetTime or nil), r, g, b, c, hidden }
local lastSound, lastOurs = 0, 0
-- Text from the game's own boss warnings can be hidden from addons. It can
-- still be shown and joined, never compared, so joining it goes through pcall.
local function join(a, b) return a .. b end

local function paintBanner()
	local now = GetTime()
	for i = #showing, 1, -1 do
		if showing[i].ends <= now then table.remove(showing, i) end
	end
	for i = 1, LINES do
		local s = showing[i]
		local fs = bannerLines[i]
		if s then
			local text = s.text
			if s.countTo then
				local left = math.ceil(s.countTo - now)
				local suffix = left > 0 and (" IN " .. left) or " NOW"
				if s.hidden then
					local ok, t = pcall(join, text, suffix)
					if ok then text = t end
				else
					text = text .. suffix
				end
			end
			fs:SetText(text)
			fs:SetTextColor(s.r, s.g, s.b)
			local fade = s.ends - now
			fs:SetAlpha(fade < 0.6 and math.max(0, fade / 0.6) or 1)
			fs:Show()
		else
			fs:Hide()
		end
	end
end

local function colorFor(c)
	if c.role == "tank" then return 0.45, 0.75, 1 end
	if c.role == "healer" then return 0.4, 1, 0.5 end
	if c.aura or c.me then return 1, 0.35, 0.3 end
	return 1, 0.82, 0.2
end

-- countTo: the moment it happens (a countdown). Otherwise it shows for secs.
local function announce(c, countTo, secs, extra)
	local r, g, b = colorFor(c)
	local text = c.say .. (extra or "")
	-- The same callout again replaces the line it already has.
	for i, s in ipairs(showing) do
		if s.c == c then table.remove(showing, i) break end
	end
	local ends = countTo and (countTo + 1) or (GetTime() + (secs or 4))
	table.insert(showing, 1, { text = text, ends = ends, countTo = countTo, r = r, g = g, b = b, c = c })
	while #showing > LINES do table.remove(showing) end
	local now = GetTime()
	lastOurs = now
	if now - lastSound > 1 then
		lastSound = now
		local kit = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959
		pcall(PlaySound, kit, "Master")
	end
	paintBanner()
end

---------------------------------------------------------------------------
-- Who the callout is for
---------------------------------------------------------------------------
-- A dungeon can hide your role from addons. Unknown shows every callout:
-- a healer must not lose the dispel call because the role was hidden.
local function myRole()
	if not UnitGroupRolesAssigned then return nil end
	local ok, r = pcall(UnitGroupRolesAssigned, "player")
	if not ok or isSecret(r) then return nil end
	if r == "TANK" or r == "HEALER" or r == "DAMAGER" then return r end
	return nil
end

local function forMe(c)
	if c.role == "tank" then
		local r = myRole()
		return r == nil or r == "TANK"
	end
	if c.role == "healer" then
		local r = myRole()
		return r == nil or r == "HEALER"
	end
	return true
end

---------------------------------------------------------------------------
-- The fight: which boss, when it was pulled, and the timers
---------------------------------------------------------------------------
local fight -- { boss, pull, next = { [call] = GetTime }, warned = {}, hpDone = {}, last = {}, seen = {}, auras = {} }

local function startFight(boss, pullAt)
	if fight and fight.boss == boss then return end
	fight = { boss = boss, pull = pullAt or GetTime(), next = {}, warned = {}, hpDone = {}, last = {}, seen = {}, auras = {}, started = {} }
	for _, c in ipairs(boss.calls) do
		local f = firstOf(c)
		if f then fight.next[c] = fight.pull + f end
	end
end

local function stopFight() fight = nil end

local function bossFor(name)
	name = low(plain(name))
	return name and byName[name] or nil
end

-- A unit token for this fight's boss, for its health.
local function bossUnit()
	if not fight then return nil end
	local names = { [fight.boss.name:lower()] = true }
	for _, a in ipairs(fight.boss.alias or {}) do names[a:lower()] = true end
	for _, u in ipairs({ "boss1", "boss2", "boss3", "boss4", "boss5", "target", "focus" }) do
		local ok, name = pcall(UnitName, u)
		name = ok and low(plain(name))
		if name and names[name] then return u end
	end
	-- Names hidden mid-fight: one boss frame up is this boss.
	local ok1, e1 = pcall(UnitExists, "boss1")
	local ok2, e2 = pcall(UnitExists, "boss2")
	if ok1 and not isSecret(e1) and e1 and ok2 and not isSecret(e2) and not e2 then return "boss1" end
	return nil
end

local function healthPct(unit)
	local ok, hp, maxHp = pcall(function() return UnitHealth(unit), UnitHealthMax(unit) end)
	if not ok or isSecret(hp) or isSecret(maxHp) then return nil end
	if type(hp) ~= "number" or type(maxHp) ~= "number" or maxHp <= 0 then return nil end
	return hp / maxHp * 100
end

-- Looks for a boss we know among the units that can show one.
local function findBoss()
	for _, u in ipairs({ "boss1", "boss2", "boss3", "boss4", "boss5", "target", "focus" }) do
		local ok, name = pcall(UnitName, u)
		local boss = ok and bossFor(name)
		if boss then return boss end
	end
	return nil
end

-- Encounter IDs, learned. Once a boss has been seen by name at a pull, its
-- encounter ID finds it again on a pull where the name is hidden.
local function rememberEncounter(id, boss)
	id = plain(id)
	if type(id) ~= "number" or not boss then return end
	local d = db()
	if type(d.bossEncounters) ~= "table" then d.bossEncounters = {} end
	d.bossEncounters[id] = boss.inst.name .. "|" .. boss.name
end
local function byEncounter(id)
	id = plain(id)
	local map = db().bossEncounters
	if type(id) ~= "number" or type(map) ~= "table" then return nil end
	return map[id] and byKey[map[id]] or nil
end

-- The last known boss seen out of combat (targeted, under the mouse, or its
-- nameplate). During the pull its name can be hidden; a boss frame or a
-- boss pull with no name then means this one.
local spotted, spottedAt
local function spot(unit)
	if InCombatLockdown() then return end
	local ok, name = pcall(UnitName, unit)
	local boss = ok and bossFor(name)
	if boss then spotted, spottedAt = boss, GetTime() end
end
local function recentlySpotted()
	if spotted and GetTime() - spottedAt < 180 then return spotted end
	return nil
end
local function bossFrameUp()
	local ok, e = pcall(UnitExists, "boss1")
	if not ok then return false end
	return isSecret(e) or e and true or false
end


---------------------------------------------------------------------------
-- Casts
---------------------------------------------------------------------------
local function castMatches(c, spellID, spellName)
	if c.id and spellID and c.id == spellID then return true end
	if c.spell and spellName and c.spell:lower() == spellName then return true end
	-- "Breath" stands for any of Chromaggus's breaths.
	if c.spell == "Breath" and spellName and spellName:find("breath", 1, true) and fight and fight.boss.name == "Chromaggus" then return true end
	return false
end

local function aimedAtMe(unit)
	local ok, me = pcall(UnitIsUnit, unit .. "target", "player")
	return ok and not isSecret(me) and me and true or false
end

local function castSeconds(unit)
	local ok, _, _, _, startMS, endMS = pcall(UnitCastingInfo, unit)
	if ok and not isSecret(startMS) and not isSecret(endMS) and type(startMS) == "number" and type(endMS) == "number" then
		return (endMS - startMS) / 1000
	end
	local okC, _, _, _, startC, endC = pcall(UnitChannelInfo, unit)
	if okC and not isSecret(startC) and not isSecret(endC) and type(startC) == "number" and type(endC) == "number" then
		return (endC - startC) / 1000
	end
	return nil
end

local function onCast(unit, castGUID, spellID, instant)
	if not fight then return end
	unit = plain(unit)
	if type(unit) ~= "string" then return end
	local ok, can = pcall(UnitCanAttack, "player", unit)
	if not ok then return end
	if isSecret(can) then
		-- Hidden: only a boss frame is surely the enemy. A friend can cast
		-- the same spell (a shaman's Chain Lightning).
		if not unit:match("^boss%d$") then return end
	elseif not can then
		return
	end
	local guid = plain(castGUID)
	if type(guid) == "string" then
		if fight.seen[guid] then return end
		fight.seen[guid] = true
	end
	spellID = plain(spellID)
	local spellName
	if type(spellID) == "number" and C_Spell and C_Spell.GetSpellInfo then
		local okI, info = pcall(C_Spell.GetSpellInfo, spellID)
		spellName = okI and type(info) == "table" and low(plain(info.name)) or nil
	end
	if not spellName then
		local okN, name = pcall(UnitCastingInfo, unit)
		spellName = okN and low(plain(name)) or nil
	end
	if not spellID and not spellName then return end
	local now = GetTime()
	for _, c in ipairs(fight.boss.calls) do
		if castMatches(c, spellID, spellName) then
			-- One cast can fire for boss1, target and its nameplate.
			if fight.last[c] and now - fight.last[c] < 1.5 then return end
			-- The finish of a cast whose start was seen (its id hidden, so not matched).
			if instant and fight.started[c] and now - fight.started[c] < 10 then return end
			if not instant then fight.started[c] = now end
			-- Learn the timing: the first from the pull, then the gaps.
			if not fight.last[c] then
				learn(c, "first", now - fight.pull)
			else
				local gap = now - fight.last[c]
				local expect = everyOf(c)
				if not expect or gap < expect * 2.5 then learn(c, "every", gap) end
			end
			fight.last[c] = now
			local every = everyOf(c)
			if every then fight.next[c] = now + every else fight.next[c] = nil end
			if c.cast and forMe(c) and (not c.me or aimedAtMe(unit)) then
				local secs = (not instant) and castSeconds(unit) or nil
				announce(c, nil, math.max(2.5, math.min(secs or 3, 6)))
			end
			return
		end
	end
end

---------------------------------------------------------------------------
-- Debuffs on you, emotes
---------------------------------------------------------------------------
local function myDebuffs()
	local have = {}
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return have end
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HARMFUL")
		if not ok or isSecret(aura) or aura == nil then break end
		-- A hidden name can still come with its spell ID, or the other way round.
		local name = low(plain(aura.name))
		if name then have[name] = true end
		local id = plain(aura.spellId)
		if type(id) == "number" then have["#" .. id] = true end
	end
	return have
end

local function checkAuras()
	if not fight then return end
	local have
	for _, c in ipairs(fight.boss.calls) do
		if c.aura then
			have = have or myDebuffs()
			local now = have[c.aura:lower()] or (c.id and have["#" .. c.id]) or false
			if now and not fight.auras[c] and forMe(c) then announce(c, nil, 5) end
			fight.auras[c] = now
		end
	end
end

local function onEmote(text)
	text = low(plain(text))
	if not text then return end
	local boss = fight and fight.boss
	if not boss then return end
	for _, c in ipairs(boss.calls) do
		if c.emote and text:find(c.emote:lower(), 1, true) and forMe(c) then announce(c, nil, 5) end
	end
end

---------------------------------------------------------------------------
-- The game's own boss warnings and timeline
---------------------------------------------------------------------------
-- The newer game client has its own boss timers and warnings
-- (ENCOUNTER_TIMELINE_*, ENCOUNTER_WARNING), and Deadly Boss Mods on
-- retail now builds on them because the combat log is closed. Forever may not
-- have them, so they are only listened to if the game says the events exist.
-- Their names and text can be hidden: shown as they are, never compared.
-- The timeline only counts down for a boss we have no callouts for, so the
-- two never say the same thing twice.
local timeline = {} -- [eventID] = { at, name, paused }
local TL_LEAD = 4
local lastBlizz = 0

local function useTimeline()
	return not (fight and #fight.boss.calls > 0)
end

local function showRaw(text, r, g, b, secs, countTo, sound)
	local ends = countTo and (countTo + 1) or (GetTime() + secs)
	table.insert(showing, 1, { text = text, ends = ends, countTo = countTo, r = r, g = g, b = b, hidden = true })
	while #showing > LINES do table.remove(showing) end
	local now = GetTime()
	if sound and now - lastSound > 1 then
		lastSound = now
		pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
	end
	paintBanner()
end

local function onTimelineAdded(info, remaining)
	if type(info) ~= "table" or isSecret(info) then return end
	local id = plain(info.id)
	if id == nil then return end
	local secs = plain(remaining)
	if type(secs) ~= "number" then secs = plain(info.duration) end
	if type(secs) ~= "number" or secs <= 0 then return end
	local name = info.spellName
	if name == nil and C_Spell and C_Spell.GetSpellName and info.spellID ~= nil then
		local ok, n = pcall(C_Spell.GetSpellName, info.spellID)
		if ok then name = n end
	end
	if name == nil then return end
	-- Blizzard can send the same event again: the newest time wins.
	timeline[id] = { at = GetTime() + secs, name = name }
end

local function onTimelineState(id)
	id = plain(id)
	local t = id ~= nil and timeline[id]
	if not t or not (C_EncounterTimeline and C_EncounterTimeline.GetEventState) then return end
	local ok, state = pcall(C_EncounterTimeline.GetEventState, id)
	state = ok and plain(state) or nil
	-- 0 running, 1 paused, 2 finished, 3 cancelled
	if state == 2 or state == 3 then
		timeline[id] = nil
	elseif state == 1 then
		t.paused = true
	elseif state == 0 and t.paused then
		t.paused = nil
		local okR, left = pcall(C_EncounterTimeline.GetEventTimeRemaining, id)
		left = okR and plain(left) or nil
		if type(left) == "number" then t.at = GetTime() + left else timeline[id] = nil end
	end
end

local function timelineTick(now)
	for id, t in pairs(timeline) do
		if not t.paused then
			if now > t.at + 2 then
				timeline[id] = nil
			elseif not t.warned and now >= t.at - TL_LEAD and useTimeline() then
				t.warned = true
				if t.at - now > 0.5 then showRaw(t.name, 1, 0.82, 0.2, 0, t.at, true) end
			end
		end
	end
end

local function onBlizzWarning(info)
	if type(info) ~= "table" or isSecret(info) then return end
	local now = GetTime()
	-- Deadly Boss Mods throttles these too: the game can send one twice.
	if now - lastBlizz < 0.5 then return end
	-- One of our own callouts just showed: this is likely the same thing.
	if now - lastOurs < 2 then return end
	lastBlizz = now
	local text = info.text
	if text == nil then return end
	local ok, t = pcall(string.format, text, info.casterName or "", info.targetName or "")
	if ok and t ~= nil then text = t end
	local sev = plain(info.severity)
	local r, g, b = 1, 0.82, 0.2
	if sev == 2 then r, g, b = 1, 0.3, 0.25 elseif sev == 1 then r, g, b = 1, 0.55, 0.2 end
	local secs = plain(info.duration)
	if type(secs) ~= "number" or secs <= 0 or secs > 8 then secs = 4 end
	showRaw(text, r, g, b, secs, nil, sev ~= 0)
end

local function eventExists(e)
	if not (C_EventUtils and C_EventUtils.IsEventValid) then return false end
	local ok, valid = pcall(C_EventUtils.IsEventValid, e)
	return ok and valid == true
end

---------------------------------------------------------------------------
-- The clock: countdowns, health, and the banner
---------------------------------------------------------------------------
local tick = CreateFrame("Frame")
local acc, hpAcc = 0, 0
tick:SetScript("OnUpdate", function(_, dt)
	acc, hpAcc = acc + dt, hpAcc + dt
	if acc < 0.1 then return end
	acc = 0
	if #showing > 0 then paintBanner() end
	if not on() then return end
	local now = GetTime()
	if next(timeline) then timelineTick(now) end
	if not fight then return end
	for c, at in pairs(fight.next) do
		if now >= at - c.lead and fight.warned[c] ~= at then
			fight.warned[c] = at
			-- A callout with a cast says it again as the cast starts.
			if forMe(c) then announce(c, at) end
		end
		-- No cast seen: assume it happened, and count on to the next.
		if now > at + 3 then
			local every = everyOf(c)
			fight.next[c] = every and (at + every) or nil
		end
	end
	if hpAcc >= 0.25 then
		hpAcc = 0
		local unit
		for _, c in ipairs(fight.boss.calls) do
			if c.hp and not fight.hpDone[c] then
				unit = unit or bossUnit()
				local pct = unit and healthPct(unit)
				if pct and pct <= c.hp + 4 then
					fight.hpDone[c] = true
					if forMe(c) then
						local extra = pct > c.hp and (" (" .. math.floor(pct + 0.5) .. "%)") or ""
						announce(c, nil, 5, extra)
					end
				end
			end
		end
	end
end)


---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({
	"ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	"INSTANCE_ENCOUNTER_ENGAGE_UNIT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START",
	"UNIT_SPELLCAST_SUCCEEDED", "UNIT_AURA", "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_RAID_BOSS_EMOTE",
	"CHAT_MSG_MONSTER_YELL", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED",
}) do
	pcall(ev.RegisterEvent, ev, e)
end
local blizzEvents = {}
if C_EncounterTimeline then
	for _, e in ipairs({ "ENCOUNTER_TIMELINE_EVENT_ADDED", "ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", "ENCOUNTER_TIMELINE_EVENT_REMOVED" }) do
		blizzEvents[e] = true
	end
end
if C_EncounterWarnings then blizzEvents.ENCOUNTER_WARNING = true end
for e in pairs(blizzEvents) do
	if eventExists(e) then pcall(ev.RegisterEvent, ev, e) end
end

local combatAt, combatGen, scanning = 0, 0, false
local function scanForBoss(gen, tries)
	if gen ~= combatGen or fight or not InCombatLockdown() then scanning = false return end
	local boss = findBoss() or (bossFrameUp() and recentlySpotted())
	if boss then
		scanning = false
		startFight(boss, combatAt)
		return
	end
	if tries <= 0 then scanning = false return end
	C_Timer.After(1, function() scanForBoss(gen, tries - 1) end)
end

ev:SetScript("OnEvent", function(_, event, a, b, c)
	if not on() then
		if fight then stopFight() end
		return
	end
	if event == "ENCOUNTER_START" then
		local boss = bossFor(b) or byEncounter(a) or findBoss() or recentlySpotted()
		if boss then
			fight = nil
			startFight(boss, GetTime())
			if bossFor(b) or findBoss() == boss then rememberEncounter(a, boss) end
		end
	elseif event == "PLAYER_TARGET_CHANGED" then
		spot("target")
	elseif event == "UPDATE_MOUSEOVER_UNIT" then
		spot("mouseover")
	elseif event == "NAME_PLATE_UNIT_ADDED" then
		spot(plain(a) or "")
	elseif event == "ENCOUNTER_END" then
		stopFight()
		wipe(timeline)
	elseif event == "PLAYER_REGEN_DISABLED" then
		combatGen = combatGen + 1
		combatAt = GetTime()
		if not fight and not scanning then
			scanning = true
			scanForBoss(combatGen, 20)
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		combatGen = combatGen + 1
		local gen = combatGen
		C_Timer.After(3, function()
			if gen == combatGen and not InCombatLockdown() then stopFight() end
		end)
	elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
		if not fight then
			local boss = findBoss() or (bossFrameUp() and recentlySpotted())
			if boss then startFight(boss, InCombatLockdown() and combatAt or GetTime()) end
		end
	elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
		onCast(a, b, c, false)
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		onCast(a, b, c, true)
	elseif event == "UNIT_AURA" then
		if plain(a) == "player" then checkAuras() end
	elseif event == "ENCOUNTER_TIMELINE_EVENT_ADDED" then
		onTimelineAdded(a, b)
	elseif event == "ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED" then
		onTimelineState(a)
	elseif event == "ENCOUNTER_TIMELINE_EVENT_REMOVED" then
		local id = plain(a)
		if id ~= nil then timeline[id] = nil end
	elseif event == "ENCOUNTER_WARNING" then
		onBlizzWarning(a)
	else
		onEmote(a)
	end
end)

ns.OnFeatureChanged(function(key)
	if key == "bossAlerts" and not on() then
		stopFight()
		wipe(timeline)
		wipe(showing)
		paintBanner()
	end
end)

---------------------------------------------------------------------------
-- The list: /ra
---------------------------------------------------------------------------
local function clock(s)
	s = math.floor(s + 0.5)
	if s < 60 then return s .. "s" end
	return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

local function timingText(c)
	local bits = {}
	if c.cast then bits[#bits + 1] = "as the cast starts" end
	local f, e = firstOf(c), everyOf(c)
	local L = learned(c)
	if f or e then
		local t = {}
		if f then t[#t + 1] = "first at " .. clock(f) end
		if e then t[#t + 1] = (f and "then " or "") .. "every " .. clock(e) end
		local s = table.concat(t, ", ") .. " (" .. c.lead .. "s warning)"
		if c.about and not L then s = "about " .. s end
		bits[#bits + 1] = s
	end
	if c.hp then bits[#bits + 1] = "near " .. c.hp .. "% health" end
	if c.aura then bits[#bits + 1] = "when " .. c.aura .. " is on you" end
	if c.emote then bits[#bits + 1] = "on the boss's emote" end
	local text = table.concat(bits, "; ")
	if L then
		local n = math.max(L.firstN or 0, L.everyN or 0)
		text = text .. " - learned from your pulls (" .. n .. ")"
	end
	return text
end

local function hereName()
	local inside = plain(IsInInstance())
	if not inside then return nil end
	return low(plain(GetInstanceInfo()))
end

local win, picked
local leftRows, rightRows = {}, {}

local function font(fs, size, r, g, b)
	if not fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "") then fs:SetFontObject("GameFontHighlight") end
	if r then fs:SetTextColor(r, g, b) end
	return fs
end

local paintList

local function rightRow(i)
	local row = rightRows[i]
	if row then return row end
	row = CreateFrame("Button", nil, win.content)
	row:SetHeight(18)
	row.text = font(row:CreateFontString(nil, "OVERLAY"), 12)
	row.text:SetPoint("TOPLEFT", 4, -2)
	row.text:SetPoint("RIGHT", -4, 0)
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(true)
	row.hl = row:CreateTexture(nil, "HIGHLIGHT")
	row.hl:SetAllPoints()
	row.hl:SetColorTexture(1, 1, 1, 0.06)
	row:SetScript("OnClick", function(self)
		if self.call then announce(self.call, GetTime() + self.call.lead) end
	end)
	row:SetScript("OnEnter", function(self)
		if not self.call then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.call.spell or self.call.say, GOLD[1], GOLD[2], GOLD[3])
		if self.call.id then GameTooltip:AddLine("Spell " .. self.call.id, 0.7, 0.7, 0.7) end
		GameTooltip:AddLine("Click to see this callout.", 1, 1, 1)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	rightRows[i] = row
	return row
end

local function paintRight()
	local inst = picked
	local n, y = 0, 0
	local width = (win.scroll:GetWidth() or 0) - 8
	if width < 100 then width = 440 end
	win.content:SetWidth(width)
	local function put(text, call, size, r, g, b, gapAbove)
		n = n + 1
		local row = rightRow(n)
		row.call = call
		font(row.text, size, r, g, b)
		row.text:SetText(text)
		row.text:SetWidth(width - 8)
		local h = math.max(16, (row.text:GetStringHeight() or 14) + 4)
		y = y + (gapAbove or 0)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		row:SetWidth(width)
		row:SetHeight(h)
		row:EnableMouse(call ~= nil)
		row:Show()
		y = y + h
	end
	if not inst then
		put("Pick a raid or dungeon on the left.", nil, 13, 0.6, 0.6, 0.6)
	else
		local about = inst.size .. " players" .. (inst.levels and (", levels " .. inst.levels) or "") .. (inst.forever and ", new in Forever" or "")
		put(inst.name .. "  (" .. about .. ")", nil, 16, PURPLE[1], PURPLE[2], PURPLE[3])
		if inst.kind == "Classic raids" then
			put("Not open in Forever yet. Kept ready for when it is.", nil, 11, 1, 0.55, 0.4)
		elseif inst.forever then
			put("Spell IDs and some mechanics come from early third-party notes. Timings improve from your own pulls.", nil, 11, 0.55, 0.55, 0.55)
		end
		if inst.note then put(inst.note, nil, 11, 0.55, 0.55, 0.55) end
		if #inst.bosses == 0 then put("No bosses known yet.", nil, 12, 0.55, 0.55, 0.55, 6) end
		for _, boss in ipairs(inst.bosses) do
			put(boss.name, nil, 14, GOLD[1], GOLD[2], GOLD[3], 8)
			if boss.note then put("     " .. boss.note, nil, 11, 0.55, 0.55, 0.55) end
			if #boss.calls == 0 then
				put("     No callouts yet: its abilities are not known. /zyde bossprobe records them.", nil, 11, 0.55, 0.55, 0.55)
			end
			for _, c in ipairs(boss.calls) do
				local r, g, b = colorFor(c)
				local who = c.role and (" [" .. c.role .. "s]") or ""
				put(c.say .. "  |cffaaaaaa" .. (c.spell or "") .. who .. "|r", c, 13, r, g, b, 2)
				put("     " .. timingText(c), c, 11, 0.8, 0.8, 0.8)
				if c.note then put("     " .. c.note, c, 11, 0.55, 0.55, 0.55) end
			end
		end
	end
	for i = n + 1, #rightRows do rightRows[i]:Hide() end
	win.content:SetHeight(math.max(1, y))
end

local function leftRow(i)
	local row = leftRows[i]
	if row then return row end
	row = CreateFrame("Button", nil, win.left)
	row:SetHeight(20)
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row.text = font(row:CreateFontString(nil, "OVERLAY"), 12)
	row.text:SetPoint("LEFT", 8, 0)
	row.text:SetPoint("RIGHT", -4, 0)
	row.text:SetJustifyH("LEFT")
	row:SetScript("OnClick", function(self)
		if not self.inst then return end
		picked = self.inst
		paintList()
	end)
	leftRows[i] = row
	return row
end

paintList = function()
	local here = hereName()
	local n, y = 0, 0
	for _, kind in ipairs({ "Raids", "Dungeons", "Classic raids" }) do
		n = n + 1
		local head = leftRow(n)
		head.inst = nil
		head.bg:SetColorTexture(0, 0, 0, 0)
		font(head.text, 13, PURPLE[1], PURPLE[2], PURPLE[3])
		head.text:SetText(kind == "Classic raids" and "Classic raids |cff888888(not open yet)|r" or kind)
		head:ClearAllPoints()
		head:SetPoint("TOPLEFT", 0, -y)
		head:SetPoint("RIGHT")
		head:Show()
		y = y + 22
		for _, inst in ipairs(DATA) do
			if inst.kind == kind then
				n = n + 1
				local row = leftRow(n)
				row.inst = inst
				local isPicked = inst == picked
				row.bg:SetColorTexture(isPicked and 0.25 or 0.12, isPicked and 0.2 or 0.12, isPicked and 0.32 or 0.14, 1)
				local mark = (here and inst.name:lower() == here) and " |cff66ff66(here)|r" or ""
				font(row.text, 12, isPicked and 1 or 0.85, isPicked and 0.9 or 0.85, isPicked and 0.6 or 0.85)
				row.text:SetText(inst.name .. mark)
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", 0, -y)
				row:SetPoint("RIGHT")
				row:Show()
				y = y + 19
			end
		end
		y = y + 6
	end
	for i = n + 1, #leftRows do leftRows[i]:Hide() end
	win.status:SetText(on() and "Boss alerts are ON" or "Boss alerts are OFF (Groups in /zyde)")
	win.status:SetTextColor(on() and 0.4 or 1, on() and 1 or 0.45, on() and 0.5 or 0.4)
	paintRight()
end

local function buildWindow()
	if win then return win end
	win = CreateFrame("Frame", "ZydeForeverBossList", UIParent, "BackdropTemplate")
	win:SetSize(760, 620)
	win:SetPoint("CENTER")
	win:SetFrameStrata("DIALOG")
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	win:SetClampedToScreen(true)
	win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	win:SetBackdropColor(0.07, 0.07, 0.08, 0.97)
	win:SetBackdropBorderColor(PURPLE[1], PURPLE[2], PURPLE[3], 0.9)
	tinsert(UISpecialFrames, "ZydeForeverBossList")
	local title = font(win:CreateFontString(nil, "OVERLAY"), 16, PURPLE[1], PURPLE[2], PURPLE[3])
	title:SetPoint("TOPLEFT", 14, -12)
	title:SetText("Boss alerts")
	win.status = font(win:CreateFontString(nil, "OVERLAY"), 11)
	win.status:SetPoint("LEFT", title, "RIGHT", 12, 0)
	local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	win.left = CreateFrame("Frame", nil, win)
	win.left:SetPoint("TOPLEFT", 10, -40)
	win.left:SetPoint("BOTTOMLEFT", 10, 40)
	win.left:SetWidth(200)
	win.scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
	win.scroll:SetPoint("TOPLEFT", win.left, "TOPRIGHT", 12, 0)
	win.scroll:SetPoint("BOTTOMRIGHT", -30, 40)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.content:SetSize(480, 1)
	win.scroll:SetScrollChild(win.content)
	local hint = font(win:CreateFontString(nil, "OVERLAY"), 11, 0.55, 0.55, 0.55)
	hint:SetPoint("BOTTOMLEFT", 14, 14)
	hint:SetText("Click a callout to see it. Blue: tanks. Green: healers. Red: about you.")
	local move = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
	move:SetSize(130, 22)
	move:SetPoint("BOTTOMRIGHT", -12, 10)
	move:SetText("Move the alerts")
	move:SetScript("OnClick", function(self)
		local unlocked = not holder:IsMouseEnabled()
		holder:EnableMouse(unlocked)
		holder.edge:SetShown(unlocked)
		self:SetText(unlocked and "Done moving" or "Move the alerts")
		if unlocked then
			announce({ say = "DRAG ME", lead = 5 }, nil, 30)
		else
			wipe(showing)
			paintBanner()
		end
	end)
	win.move = move
	win:SetScript("OnHide", function()
		if holder:IsMouseEnabled() then
			holder:EnableMouse(false)
			holder.edge:Hide()
			move:SetText("Move the alerts")
			wipe(showing)
			paintBanner()
		end
	end)
	win:Hide()
	return win
end

local function toggleWindow()
	buildWindow()
	if win:IsShown() then win:Hide() return end
	-- Open on the instance you're in, else the last one picked.
	local here = hereName()
	if here then
		for _, inst in ipairs(DATA) do
			if inst.name:lower() == here then picked = inst end
		end
	end
	picked = picked or DATA[1]
	win:Show()
	win:Raise()
	paintList()
end

ns.BossAlerts = { Toggle = toggleWindow }

-- /ra is also the game's raid chat in some clients. When the game keeps it,
-- /raids still opens the list.
SLASH_ZYDEFOREVERRAIDS1 = "/ra"
SLASH_ZYDEFOREVERRAIDS2 = "/raids"
SlashCmdList.ZYDEFOREVERRAIDS = function() toggleWindow() end

-- For the tests.
ns.BossAlertsTest = {
	start = startFight, stop = stopFight, cast = onCast, showing = showing,
	fight = function() return fight end, byName = byName, timing = timingText, tick = tick,
}
