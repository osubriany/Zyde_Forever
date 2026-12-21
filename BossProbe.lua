-- Zyde_Forever: boss probe. A recorder for building boss alerts.
-- /zyde bossprobe turns it on or off. /zyde bossprobe report opens what it
-- saw, ready to copy. /zyde bossprobe clear forgets it all.
--
-- For each fight it writes down when each enemy cast started (counted from
-- the pull), who cast it, the spell, how long the cast was, who it was aimed
-- at, and the caster's health. Boss pulls (ENCOUNTER_START), boss yells and
-- emotes are written down too. Anything the game hides from addons is
-- written as "?" and counted, which is the other half of the point: it shows
-- which of these the alerts can use on this client.
--
-- Only enemy NPCs are recorded. It reads the normal cast events, never the
-- combat log, which is reserved for the game's own UI here.

local _, ns = ...
local isSecret = ns.isSecret
local P = "|cff66ccffZyde_Forever|r: "
local HIDDEN = "?"
local KEEP_INSTANCE, KEEP_WORLD = 40, 10 -- fights kept
local MAX_ENTRIES = 600                  -- per fight

local function plain(v) if isSecret(v) then return nil end return v end
local function shown(v)
	if isSecret(v) then return HIDDEN end
	if v == nil then return nil end
	return v
end

local function db()
	ZydeForeverDB = ZydeForeverDB or {}
	local d = ZydeForeverDB
	if type(d.bossProbe) ~= "table" then d.bossProbe = {} end
	local p = d.bossProbe
	if type(p.fights) ~= "table" then p.fights = {} end
	return p
end
local function on() return db().on and true or false end

-- What this client offers for boss timers, by function name only. Nothing
-- here is called: an unknown restricted call could raise the login dialog.
local function apiReport()
	local out = {}
	for _, name in ipairs({ "C_EncounterTimeline", "C_EncounterWarnings", "C_EncounterJournal" }) do
		local t = _G[name]
		if type(t) == "table" then
			local fns = {}
			for k, v in pairs(t) do
				if type(k) == "string" and type(v) == "function" then fns[#fns + 1] = k end
			end
			table.sort(fns)
			out[#out + 1] = name .. ": " .. (#fns > 0 and table.concat(fns, ", ") or "(no functions)")
		else
			out[#out + 1] = name .. ": missing"
		end
	end
	local evs = {}
	for _, e in ipairs({ "ENCOUNTER_TIMELINE_EVENT_ADDED", "ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", "ENCOUNTER_WARNING" }) do
		local okV, valid = false, nil
		if C_EventUtils and C_EventUtils.IsEventValid then okV, valid = pcall(C_EventUtils.IsEventValid, e) end
		evs[#evs + 1] = e .. (okV and valid == true and " yes" or " no")
	end
	out[#out + 1] = "events: " .. table.concat(evs, ", ")
	return out
end

---------------------------------------------------------------------------
-- The fight being recorded
---------------------------------------------------------------------------
local fight      -- the open fight
local started    -- GetTime() at its start
local seen = {}  -- casts already written (the same cast fires for boss1, target and its plate)
local lastStart = {} -- caster|spell -> GetTime() of its last cast start

local function where()
	local inside, kind = IsInInstance()
	inside, kind = plain(inside), plain(kind)
	local name, _, diff, diffName, size, _, _, id = GetInstanceInfo()
	return {
		inside = inside and true or false,
		kind = kind,
		inst = plain(name),
		diff = plain(diffName) or plain(diff),
		size = plain(size),
		map = plain(id),
	}
end

local function keep(f)
	local list = db().fights
	list[#list + 1] = f
	-- The newest of each kind stay. Questing fights must not push dungeon ones out.
	local inside, world = 0, 0
	for i = #list, 1, -1 do
		local x = list[i]
		if type(x) ~= "table" then
			table.remove(list, i)
		elseif x.inside then
			inside = inside + 1
			if inside > KEEP_INSTANCE then table.remove(list, i) end
		else
			world = world + 1
			if world > KEEP_WORLD then table.remove(list, i) end
		end
	end
end

local function openFight()
	if fight then return fight end
	local w = where()
	fight = {
		when = time(), inside = w.inside, kind = w.kind, inst = w.inst, diff = w.diff, size = w.size, map = w.map,
		entries = {}, hidden = {}, counts = {},
	}
	started = GetTime()
	wipe(seen)
	wipe(lastStart)
	keep(fight)
	return fight
end

local function closeFight()
	if not fight then return end
	fight.secs = math.floor((GetTime() - started) * 10 + 0.5) / 10
	fight = nil
end

local function now()
	if not fight then return 0 end
	return math.floor((GetTime() - started) * 10 + 0.5) / 10
end

-- Counts how often each field came back hidden, out of how many reads.
local function tally(field, value)
	if not fight then return end
	fight.counts[field] = (fight.counts[field] or 0) + 1
	if value == HIDDEN then fight.hidden[field] = (fight.hidden[field] or 0) + 1 end
end

local function add(e)
	if not fight then return end
	if #fight.entries >= MAX_ENTRIES then
		fight.dropped = (fight.dropped or 0) + 1
		return
	end
	e.t = now()
	fight.entries[#fight.entries + 1] = e
end

---------------------------------------------------------------------------
-- Casts
---------------------------------------------------------------------------
local function unitLabel(unit)
	if type(unit) ~= "string" then return nil end
	if unit:match("^boss%d$") then return "boss" end
	if unit:match("^nameplate%d+$") then return "plate" end
	if unit == "target" or unit == "focus" or unit == "mouseover" then return unit end
	return nil -- party targets and the like: the same cast shows on a better unit
end

local function isEnemyNpc(unit)
	local ok, can = pcall(UnitCanAttack, "player", unit)
	if not ok then return false end
	if isSecret(can) then return true end -- can't tell: write it down
	if not can then return false end
	local okP, isPlayer = pcall(UnitIsPlayer, unit)
	if okP and not isSecret(isPlayer) and isPlayer then return false end
	return true
end

local function bossToken(unit)
	for i = 1, 5 do
		local ok, same = pcall(UnitIsUnit, unit, "boss" .. i)
		if ok and not isSecret(same) and same then return true end
	end
	return false
end

local function healthPct(unit)
	local ok, hp, maxHp = pcall(function() return UnitHealth(unit), UnitHealthMax(unit) end)
	if not ok then return nil end
	if isSecret(hp) or isSecret(maxHp) then return HIDDEN end
	if type(hp) ~= "number" or type(maxHp) ~= "number" or maxHp <= 0 then return nil end
	return math.floor(hp / maxHp * 100 + 0.5)
end

local function castTarget(unit)
	local t = unit .. "target"
	local ok, exists = pcall(UnitExists, t)
	if not ok then return nil end
	if isSecret(exists) then return HIDDEN end
	if not exists then return nil end
	local okMe, me = pcall(UnitIsUnit, t, "player")
	if okMe and not isSecret(me) and me then return "me" end
	local okName, name = pcall(UnitName, t)
	if not okName then return nil end
	return shown(name)
end

local function castInfo(unit, channel)
	local fn = channel and UnitChannelInfo or UnitCastingInfo
	if not fn then return end
	local ok, name, _, _, startMS, endMS, _, a7, a8, a9 = pcall(fn, unit)
	if not ok then return end
	-- Cast:    name, text, texture, startMS, endMS, isTradeSkill, castID, notInterruptible, spellID
	-- Channel: name, text, texture, startMS, endMS, isTradeSkill, notInterruptible, spellID
	local locked, spell
	if channel then locked, spell = a7, a8 else locked, spell = a8, a9 end
	local secs
	if isSecret(startMS) or isSecret(endMS) then secs = HIDDEN
	elseif type(startMS) == "number" and type(endMS) == "number" then
		secs = math.floor((endMS - startMS) / 100 + 0.5) / 10
	end
	return shown(name), secs, shown(locked), shown(spell)
end

local function recordCast(kind, unit, castGUID, spellID)
	if not on() then return end
	unit = plain(unit)
	local label = unitLabel(unit)
	if not label or not isEnemyNpc(unit) then return end
	-- One line per cast, whichever of its units fired first.
	local key = plain(castGUID)
	local id = shown(spellID)
	if type(key) ~= "string" or key == "" then key = nil end
	local okN, whoKey = pcall(UnitName, unit)
	whoKey = tostring(okN and plain(whoKey) or "?") .. "|" .. tostring(id)
	if not key then key = whoKey .. "|" .. math.floor(GetTime() * 4) end
	if seen[key] then return end
	-- A cast's finish, when its id is hidden, can't be matched to its start.
	-- The same caster and spell having started lately is that cast.
	if kind == "done" and lastStart[whoKey] and GetTime() - lastStart[whoKey] < 10 then return end
	seen[key] = true
	if kind ~= "done" then lastStart[whoKey] = GetTime() end
	openFight()
	local name, secs, locked, infoSpell
	if kind == "start" then name, secs, locked, infoSpell = castInfo(unit, false)
	elseif kind == "channel" then name, secs, locked, infoSpell = castInfo(unit, true) end
	if id == nil then id = infoSpell end
	if name == nil and type(id) == "number" then
		local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
		name = info and shown(info.name)
	end
	local okW, who = pcall(UnitName, unit)
	who = okW and shown(who) or nil
	local e = {
		ev = kind, u = bossToken(unit) and "boss" or label,
		who = who, sp = id, sn = name, ct = secs, ni = locked,
		tg = castTarget(unit), hp = healthPct(unit),
	}
	tally("spell id", e.sp or HIDDEN)
	tally("spell name", e.sn or HIDDEN)
	tally("caster name", e.who or HIDDEN)
	if kind ~= "done" then tally("cast time", e.ct or HIDDEN) end
	if e.hp ~= nil then tally("health", e.hp) end
	add(e)
end

---------------------------------------------------------------------------
-- Boss pulls, yells and emotes
---------------------------------------------------------------------------
local function recordText(kind, text, sender)
	if not on() or not fight then return end
	local t = shown(text)
	if type(t) == "string" and #t > 140 then t = t:sub(1, 140) .. "..." end
	local who = shown(sender)
	tally("yell text", t or HIDDEN)
	add({ ev = kind, who = who, sn = t })
end

local ev = CreateFrame("Frame")
for _, e in ipairs({
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED",
	"ENCOUNTER_START", "ENCOUNTER_END", "INSTANCE_ENCOUNTER_ENGAGE_UNIT",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
	"CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_RAID_BOSS_EMOTE",
}) do
	pcall(ev.RegisterEvent, ev, e)
end
-- The game's own boss timers and warnings, if this client has them. Only
-- registered when the game says the event exists.
local function eventExists(e)
	if not (C_EventUtils and C_EventUtils.IsEventValid) then return false end
	local ok, valid = pcall(C_EventUtils.IsEventValid, e)
	return ok and valid == true
end
for _, e in ipairs({ "ENCOUNTER_TIMELINE_EVENT_ADDED", "ENCOUNTER_WARNING" }) do
	if eventExists(e) then pcall(ev.RegisterEvent, ev, e) end
end

local endTimer = 0
ev:SetScript("OnEvent", function(_, event, a, b, c, d, e)
	if event == "PLAYER_ENTERING_WORLD" then
		if on() then
			local w = where()
			if w.inside then print(P .. "boss probe is recording here (" .. tostring(w.inst or "this instance") .. "). /zyde bossprobe report shows it.") end
		end
		return
	end
	if not on() then return end
	if event == "ENCOUNTER_TIMELINE_EVENT_ADDED" then
		if not fight or type(a) ~= "table" or isSecret(a) then return end
		local name, secs = shown(a.spellName), shown(b) or shown(a.duration)
		tally("game timer name", name or HIDDEN)
		add({ ev = "game timer", who = type(secs) == "number" and (math.floor(secs * 10 + 0.5) / 10 .. "s") or secs, sn = name, sp = shown(a.spellID) })
		return
	elseif event == "ENCOUNTER_WARNING" then
		if not fight or type(a) ~= "table" or isSecret(a) then return end
		local text = shown(a.text)
		tally("game warning text", text or HIDDEN)
		add({ ev = "game warning", who = shown(a.casterName), sn = text, sp = shown(a.tooltipSpellID) })
		return
	end
	if event == "UNIT_SPELLCAST_START" then recordCast("start", a, b, c)
	elseif event == "UNIT_SPELLCAST_CHANNEL_START" then recordCast("channel", a, b, c)
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		-- Only casts with no start: instant spells. A finished cast was written when it began.
		local key = plain(b)
		if type(key) == "string" and seen[key] then return end
		recordCast("done", a, b, c)
	elseif event == "PLAYER_REGEN_DISABLED" then
		endTimer = endTimer + 1
		openFight()
	elseif event == "PLAYER_REGEN_ENABLED" then
		endTimer = endTimer + 1
		local mine = endTimer
		-- A short drop out of combat (a vanish, a boss jumping away) is the same
		-- fight. A boss whose end hasn't been seen gets longer.
		local waitFor = (fight and fight.encounter and not fight.result) and 15 or 3
		C_Timer.After(waitFor, function()
			if mine ~= endTimer or InCombatLockdown() then return end
			closeFight()
		end)
	elseif event == "ENCOUNTER_START" then
		local f = openFight()
		local id, name, diff, size = shown(a), shown(b), shown(c), shown(d)
		tally("encounter id", id or HIDDEN)
		f.encounter = { id = id, name = name, diff = diff, size = size, at = now() }
		f.result = nil
		add({ ev = "pull", who = name, sp = id })
	elseif event == "ENCOUNTER_END" then
		if not fight then return end
		local ok = shown(e)
		fight.result = (ok == HIDDEN and HIDDEN) or ((ok == 1 or ok == true) and "kill") or "wipe"
		add({ ev = "end", who = shown(b), sn = fight.result })
		if not InCombatLockdown() then closeFight() end
	elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
		if not fight then return end
		for i = 1, 5 do
			local unit = "boss" .. i
			local okE, exists = pcall(UnitExists, unit)
			if okE and not isSecret(exists) and exists then
				local okN, name = pcall(UnitName, unit)
				name = okN and shown(name) or nil
				fight.bosses = fight.bosses or {}
				local k = tostring(name)
				if not fight.bosses[k] then
					fight.bosses[k] = true
					add({ ev = "boss", u = unit, who = name, hp = healthPct(unit) })
				end
			end
		end
	elseif event == "CHAT_MSG_MONSTER_YELL" then recordText("yell", a, b)
	elseif event == "CHAT_MSG_MONSTER_EMOTE" or event == "CHAT_MSG_RAID_BOSS_EMOTE" then recordText("emote", a, b)
	end
end)

---------------------------------------------------------------------------
-- The report
---------------------------------------------------------------------------
local function clock(s)
	if type(s) ~= "number" then return "?" end
	return ("%d:%02d"):format(math.floor(s / 60), math.floor(s % 60))
end

local function fightTitle(f)
	local enc = f.encounter
	local name = enc and (enc.name ~= HIDDEN and enc.name) or nil
	if not name and f.bosses then
		for k in pairs(f.bosses) do if k ~= "nil" and k ~= HIDDEN then name = k break end end
	end
	return name
end

local function isBossFight(f) return f.encounter ~= nil or f.bosses ~= nil end

-- Casts grouped by caster and spell: first time, then the gaps between them.
local function summary(f, from)
	local groups, order = {}, {}
	for _, e in ipairs(f.entries) do
		if e.ev == "start" or e.ev == "channel" or e.ev == "done" then
			local k = tostring(e.who) .. "|" .. tostring(e.sn) .. "|" .. tostring(e.sp)
			local g = groups[k]
			if not g then
				g = { who = e.who, sn = e.sn, sp = e.sp, ct = e.ct, ni = e.ni, times = {} }
				groups[k] = g
				order[#order + 1] = g
			end
			g.times[#g.times + 1] = e.t - from
		end
	end
	local out = {}
	for _, g in ipairs(order) do
		local line = ("  %s: %s (%s) x%d, first at %ss"):format(tostring(g.who or "?"), tostring(g.sn or "?"),
			tostring(g.sp or "?"), #g.times, tostring(g.times[1]))
		if #g.times > 1 then
			local lo, hi, sum = math.huge, 0, 0
			for i = 2, #g.times do
				local gap = g.times[i] - g.times[i - 1]
				lo, hi, sum = math.min(lo, gap), math.max(hi, gap), sum + gap
			end
			line = line .. (", then every %.1fs (%.1f-%.1f)"):format(sum / (#g.times - 1), lo, hi)
		end
		if g.ct and g.ct ~= HIDDEN then line = line .. (", cast %ss"):format(tostring(g.ct)) end
		if g.ni == false then line = line .. ", interruptible" end
		out[#out + 1] = line
	end
	return out
end

local function entryLine(e, from)
	local bits = { ("%7.1f"):format((e.t or 0) - from), e.ev:upper() }
	if e.u then bits[#bits + 1] = "[" .. e.u .. "]" end
	bits[#bits + 1] = tostring(e.who or "?")
	if e.sn ~= nil then bits[#bits + 1] = '"' .. tostring(e.sn) .. '"' end
	if e.sp ~= nil then bits[#bits + 1] = tostring(e.sp) end
	if e.ct ~= nil then bits[#bits + 1] = tostring(e.ct) .. "s" end
	if e.tg ~= nil then bits[#bits + 1] = "-> " .. tostring(e.tg) end
	if e.hp ~= nil then bits[#bits + 1] = "hp " .. tostring(e.hp) .. "%" end
	return table.concat(bits, " ")
end

local function buildReport(all)
	local p = db()
	local lines = { "Zyde boss probe, " .. date("%Y-%m-%d %H:%M"), "" }
	for _, l in ipairs(apiReport()) do lines[#lines + 1] = l end
	lines[#lines + 1] = ""
	local bossFights, otherFights = 0, 0
	for _, f in ipairs(p.fights) do
		if type(f) == "table" and type(f.entries) == "table" then
			local boss = isBossFight(f)
			if boss then bossFights = bossFights + 1 else otherFights = otherFights + 1 end
			local from = f.encounter and type(f.encounter.at) == "number" and f.encounter.at or 0
			local title = fightTitle(f) or (boss and "Boss (name hidden)" or "Trash / open world")
			local head = ("== %s - %s%s, %s, %s"):format(title, tostring(f.inst or "?"),
				f.diff and (" (" .. tostring(f.diff) .. ")") or "", date("%m/%d %H:%M", f.when or 0),
				f.secs and clock(f.secs) or "still going")
			if f.encounter then
				head = head .. (", encounter %s, %s"):format(tostring(f.encounter.id), tostring(f.result or "no end seen"))
			end
			lines[#lines + 1] = head
			local hid = {}
			for field, n in pairs(f.counts or {}) do
				hid[#hid + 1] = ("%s %d/%d"):format(field, (f.hidden and f.hidden[field]) or 0, n)
			end
			table.sort(hid)
			if #hid > 0 then lines[#lines + 1] = "  hidden: " .. table.concat(hid, ", ") end
			if f.dropped then lines[#lines + 1] = ("  (%d more casts not kept)"):format(f.dropped) end
			for _, l in ipairs(summary(f, from)) do lines[#lines + 1] = l end
			if boss or all then
				lines[#lines + 1] = "  timeline:"
				for _, e in ipairs(f.entries) do lines[#lines + 1] = "  " .. entryLine(e, from) end
			end
			lines[#lines + 1] = ""
		end
	end
	if bossFights + otherFights == 0 then
		lines[#lines + 1] = "Nothing recorded yet. Turn it on with /zyde bossprobe, then fight something."
	end
	return table.concat(lines, "\n"), bossFights, otherFights
end

local win
local function ensureWindow()
	if win then return win end
	local PURPLE = { 0.69, 0.35, 1 }
	win = CreateFrame("Frame", "ZydeForeverBossProbe", UIParent, "BackdropTemplate")
	win:SetSize(700, 500)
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
	tinsert(UISpecialFrames, "ZydeForeverBossProbe")
	local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 14, -12)
	title:SetText("Boss probe")
	title:SetTextColor(PURPLE[1], PURPLE[2], PURPLE[3])
	win.note = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	win.note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
	win.note:SetPoint("RIGHT", win, "RIGHT", -28, 0)
	win.note:SetJustifyH("LEFT")
	local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	local scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 12, -48)
	scroll:SetPoint("BOTTOMRIGHT", -30, 44)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject(GameFontHighlightSmall)
	edit:SetWidth(640)
	edit:SetTextInsets(6, 6, 4, 4)
	pcall(edit.SetMaxLetters, edit, 0)
	if edit.SetMaxBytes then pcall(edit.SetMaxBytes, edit, 0) end
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	edit:SetScript("OnKeyDown", function(self, key)
		if key == "A" and IsControlKeyDown() and not IsAltKeyDown() then
			self:HighlightText()
			if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
		elseif self.SetPropagateKeyboardInput then
			self:SetPropagateKeyboardInput(true)
		end
	end)
	scroll:SetScrollChild(edit)
	win.edit = edit
	local selectAll = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
	selectAll:SetSize(110, 22)
	selectAll:SetPoint("BOTTOMLEFT", 12, 12)
	selectAll:SetText("Select all")
	selectAll:SetScript("OnClick", function()
		edit:SetFocus()
		edit:HighlightText()
	end)
	local allBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
	allBtn:SetSize(150, 22)
	allBtn:SetPoint("LEFT", selectAll, "RIGHT", 8, 0)
	allBtn:SetText("Show trash timelines")
	allBtn:SetScript("OnClick", function(self)
		win.all = not win.all
		self:SetText(win.all and "Hide trash timelines" or "Show trash timelines")
		ns.BossProbe("report", true)
	end)
	win:Hide()
	return win
end

local function showReport()
	ensureWindow()
	local text, bossFights, otherFights = buildReport(win.all)
	win.edit:SetText(text)
	local n = 1
	for _ in text:gmatch("\n") do n = n + 1 end
	win.edit:SetHeight(math.max(300, n * 14 + 12))
	win.edit:SetCursorPosition(0)
	win.note:SetText(("%d boss fights, %d other fights. Recording is %s. Ctrl+A, then Ctrl+C to copy."):format(
		bossFights, otherFights, on() and "ON" or "off"))
	win:Show()
	win:Raise()
end

function ns.BossProbe(arg, keepOpen)
	arg = (arg or ""):lower():match("^%s*(.-)%s*$") or ""
	if arg == "report" or arg == "show" then
		if keepOpen and not (win and win:IsShown()) then return end
		showReport()
		return
	end
	if arg == "clear" then
		db().fights = {}
		fight = nil
		print(P .. "boss probe: everything it recorded is cleared.")
		if win and win:IsShown() then showReport() end
		return
	end
	local p = db()
	if arg == "on" then p.on = true elseif arg == "off" then p.on = false else p.on = not p.on end
	if p.on then
		print(P .. "boss probe ON. Fights are recorded (dungeons and raids most of all). /zyde bossprobe report shows them, /zyde bossprobe again turns it off.")
		if InCombatLockdown() then openFight() end
	else
		closeFight()
		print(P .. "boss probe off. What it recorded is kept: /zyde bossprobe report.")
	end
end

-- For the tests: the report text without a window.
ns.BossProbeReportText = buildReport
