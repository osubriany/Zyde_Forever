-- Message window, in the shape of an old instant messenger.
-- People you have whispered on the left, that conversation on the right.
-- Each line is stamped with the time. History is kept. Delete removes a
-- chat. A star keeps that person at the top of the list. Clear all removes
-- every whisper that is not starred.
-- /zyde im opens it. /zyde im Name starts a chat with that person.
-- A whisper is kept and marked. The window stays closed until you open it
-- (/zyde im, or the Open messages key under Zyde Forever).
-- Tabs: whispers, party, guild, officer, words.

local _, ns = ...

local isSecret = ns.isSecret
local function plain(v) if isSecret(v) then return nil end return v end

local function on() return ns.F and ns.F("im") end

local MAX_LINES = 400
local HISTORY = 20
local LEFT_W, ROW_H = 168, 22
local FONT = "Fonts\\ARIALN.TTF"
local selected
local mode = "whisper"
local followBottom = true
local win
local paint, applyLayout, pullGuildHistory
local CHANNELS = {
	party = { label = "Party", chat = "PARTY" },
	guild = { label = "Guild", chat = "GUILD" },
	officer = { label = "Officer", chat = "OFFICER" },
}

-- Same greens and the party purple as the chat window. Whisper there is
-- pink; this window uses blue. Officer is the lighter of the two greens.
local COLOR = {
	whisper = { 0.45, 0.72, 1 },
	party = { 0.67, 0.67, 1 },
	guild = { 0.25, 1, 0.25 },
	officer = { 0.65, 1, 0.70 },
	words = { 1, 0.84, 0.35 },
}

local function chatColor(id)
	local c = COLOR[id]
	if id == "party" or id == "guild" then
		local info = ChatTypeInfo and ChatTypeInfo[CHANNELS[id].chat]
		if info and type(info.r) == "number" and not isSecret(info.r) then
			return info.r, info.g, info.b
		end
	end
	if not c then return 0.9, 0.9, 0.9 end
	return c[1], c[2], c[3]
end

-- Officer chat is a guild permission. The tab stays hidden without it.
local function officerAllowed()
	if IsInGuild then
		local ok, inGuild = pcall(IsInGuild)
		if ok and not inGuild then return false end
	end
	local function callFlag(fn)
		if type(fn) ~= "function" then return end
		local ok, v = pcall(fn)
		if not ok then return end
		return v and true or false
	end
	if callFlag(IsGuildLeader) then return true end
	if GetGuildInfo then
		local ok, _, _, rankIndex = pcall(GetGuildInfo, "player")
		if ok and rankIndex == 0 and not isSecret(rankIndex) then return true end
	end
	local view = callFlag(C_GuildInfo and C_GuildInfo.CanViewOfficerNote)
	if view == nil then view = callFlag(CanViewOfficerNote) end
	if view ~= nil then return view end
	local editNote = callFlag(C_GuildInfo and C_GuildInfo.CanEditOfficerNote)
	if editNote == nil then editNote = callFlag(CanEditOfficerNote) end
	if editNote ~= nil then return editNote end
	return false
end

local function font(fs, size)
	if not fs:SetFont(FONT, size, "OUTLINE") then fs:SetFontObject("GameFontHighlightSmall") end
	return fs
end

local function store()
	ZydeForeverDB = ZydeForeverDB or {}
	local im = ZydeForeverDB.im
	if type(im) ~= "table" then im = {} ZydeForeverDB.im = im end
	if type(im.chats) ~= "table" then im.chats = {} end
	if type(im.channels) ~= "table" then im.channels = {} end
	return im
end

local function channelFor(id)
	local channels = store().channels
	local chat = channels[id]
	if type(chat) ~= "table" then
		chat = { lines = {} }
		channels[id] = chat
	end
	if type(chat.lines) ~= "table" then chat.lines = {} end
	return chat
end

local function shortName(name)
	name = plain(name)
	if type(name) ~= "string" then return "" end
	if Ambiguate then
		local s = plain(Ambiguate(name, "short"))
		if type(s) == "string" and s ~= "" then return s end
	end
	return name:match("^([^-]+)") or name
end

local function stamp(t)
	if type(t) ~= "number" then return "" end
	if date("%Y-%m-%d", t) == date("%Y-%m-%d") then return date("%H:%M", t) end
	return date("%m/%d %H:%M", t)
end

-- The chat record for this person, created on first whisper either way.
local function chatFor(full, display)
	local raw = plain(full)
	if type(raw) ~= "string" or raw == "" then return end
	local key = raw:lower()
	local short = (raw:match("^([^-]+)") or raw):lower()
	local chats = store().chats
	-- /zyde im Name starts a chat before the realm is known. The first
	-- whisper that carries Name-Realm takes that chat over.
	if key ~= short and type(chats[short]) == "table" and type(chats[key]) ~= "table" then
		local oldFull = plain(chats[short].full) or ""
		if not oldFull:find("-", 1, true) then
			chats[key] = chats[short]
			chats[short] = nil
			if selected == short then selected = key end
		end
	end
	local chat = chats[key]
	if type(chat) ~= "table" then
		chat = { lines = {} }
		chats[key] = chat
	end
	if type(chat.lines) ~= "table" then chat.lines = {} end
	chat.full = plain(full) or chat.full or display
	local shown = plain(display) or shortName(full)
	if type(shown) == "string" and shown ~= "" then chat.name = shown end
	if type(chat.name) ~= "string" or chat.name == "" then chat.name = shortName(chat.full or key) end
	return key, chat
end

local function addLine(full, text, outgoing)
	if not on() then return end
	if isSecret(text) or type(text) ~= "string" then return end
	local key, chat = chatFor(full)
	if not chat then return end
	-- A send from this window is written down immediately. The server echo
	-- of that same line just confirms it, so it is not added again.
	if outgoing then
		local now = time()
		for i = #chat.lines, 1, -1 do
			local line = chat.lines[i]
			if type(line) ~= "table" or type(line.t) ~= "number" or now - line.t > 8 then break end
			if line.echo and type(line.text) == "string" and line.text == text then
				line.echo = nil
				return key, chat
			end
		end
	end
	chat.lines[#chat.lines + 1] = { t = time(), out = outgoing and true or false, text = text }
	while #chat.lines > MAX_LINES do table.remove(chat.lines, 1) end
	chat.last = time()
	return key, chat
end

local function isMe(name)
	name = plain(name)
	local me = plain(UnitName("player"))
	if type(name) ~= "string" or type(me) ~= "string" then return false end
	if name == me or name:match("^([^-]+)") == me then return true end
	if Ambiguate then
		local s = plain(Ambiguate(name, "short"))
		if s == me then return true end
	end
	return false
end

-- Sounds are off until Message sounds is ticked. heard is this login only:
-- the first whisper from someone is the louder chime. Later whispers are a
-- short click. Party, guild, and officer do not chime. A special word plays
-- a ping in a whisper or in those channels.
local heard = {}
local function wordList()
	local im = store()
	if type(im.words) ~= "table" then im.words = {} end
	return im.words
end
local function ping(kind, text, key)
	if not (ns.F and ns.F("imSound")) or not PlaySound then return end
	local function tone(which)
		local kit
		if which == "new" then kit = (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081
		elseif which == "whisper" then kit = (SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) or 856
		else kit = (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175
		end
		pcall(PlaySound, kit, "Master")
	end
	if type(text) == "string" then
		local low = text:lower()
		for _, w in ipairs(wordList()) do
			if type(w) == "string" and w ~= "" and low:find(w:lower(), 1, true) then
				tone("word")
				break
			end
		end
	end
	if kind ~= "whisper" then return end
	local fresh = key and not heard[key]
	if key then heard[key] = true end
	tone(fresh and "new" or "whisper")
end

local function takeEcho(chat, who, text)
	local now = time()
	for i = #chat.lines, 1, -1 do
		local line = chat.lines[i]
		if type(line) ~= "table" or type(line.t) ~= "number" or now - line.t > 8 then break end
		if line.echo and type(line.who) == "string" and type(line.text) == "string" and line.who == who and line.text == text then
			line.echo = nil
			line.live = true
			return true
		end
	end
end

local function addChannel(id, author, text)
	if not on() or not CHANNELS[id] then return end
	if isSecret(text) or type(text) ~= "string" or text == "" then return end
	author = plain(author)
	if type(author) ~= "string" or author == "" then return end
	local chat = channelFor(id)
	local mine = isMe(author)
	local who = mine and "You" or shortName(author)
	if takeEcho(chat, who, text) then
		if win:IsShown() and mode == id and paint then
			followBottom = true
			paint()
		end
		return
	end
	chat.lines[#chat.lines + 1] = { t = time(), live = true, out = mine, who = who, text = text }
	while #chat.lines > MAX_LINES do table.remove(chat.lines, 1) end
	chat.last = time()
	if win:IsShown() and mode == id then
		chat.unread = nil
		followBottom = true
	else chat.unread = true end
	if not mine then ping("channel", text) end
	if win:IsShown() and paint then paint() end
end

-- Guild and officer lines already sitting in the game's chat windows.
-- Index 1 is the oldest line. The saved text is plain, so a link cannot
-- draw over the tabs.
local function plainText(s)
	if type(s) ~= "string" or isSecret(s) then return "" end
	for _ = 1, 4 do
		local nextText = s:gsub("|c%x%x%x%x%x%x%x%x", "")
		nextText = nextText:gsub("|r", "")
		nextText = nextText:gsub("|H.-|h(.-)|h", "%1")
		nextText = nextText:gsub("|T.-|t", "")
		nextText = nextText:gsub("|A.-|a", "")
		nextText = nextText:gsub("|n", " ")
		if nextText == s then break end
		s = nextText
	end
	s = s:gsub("||", "|")
	return (s:match("^%s*(.-)%s*$")) or ""
end

-- The yellow recent-ally mark sits on the chat line, just before the words.
local function peelMark(text)
	if type(text) ~= "string" or isSecret(text) then return nil, text end
	local mark, rest = text:match("^%s*(|A:[^|]+|a)%s*(.*)$")
	if not mark then return nil, text end
	rest = (rest or ""):gsub("^:%s*", "")
	return mark, rest
end

local splitShown

local function sameId(a, b)
	if a == nil or b == nil or isSecret(a) or isSecret(b) then return false end
	local ok, eq = pcall(function() return a == b end)
	return ok and eq or false
end

local function kindFromEvent(v)
	v = plain(v)
	if v == "CHAT_MSG_OFFICER" then return "officer" end
	if v == "CHAT_MSG_GUILD" then return "guild" end
end

-- The first extra on a stored chat line is the channel id. Later numbers are
-- line ids, and those matched guild by accident (a yell, a channel notice).
local function kindFromTypeId(v)
	v = plain(v)
	if type(v) ~= "number" or not ChatTypeInfo then return end
	local officerId = ChatTypeInfo.OFFICER and ChatTypeInfo.OFFICER.id
	local guildId = ChatTypeInfo.GUILD and ChatTypeInfo.GUILD.id
	if sameId(v, officerId) then return "officer" end
	if sameId(v, guildId) then return "guild" end
end

local function kindFromColor(r, g, b)
	if isSecret(r) or isSecret(g) or isSecret(b) then return end
	if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return end
	if r > 1 or g > 1 or b > 1 then r, g, b = r / 255, g / 255, b / 255 end
	local function match(info)
		if not info or isSecret(info.r) or type(info.r) ~= "number" then return false end
		return math.abs(r - info.r) < 0.03 and math.abs(g - info.g) < 0.03 and math.abs(b - info.b) < 0.03
	end
	if not ChatTypeInfo then return end
	if match(ChatTypeInfo.OFFICER) then return "officer" end
	if match(ChatTypeInfo.GUILD) then return "guild" end
end

-- "Changed Channel", "Message of the Day", and "Stormwind Crier yells" are not
-- people. A displayed name can be two words ("Rhyliana Nitesa").
local NOT_A_NAME = {
	changed = true, channel = true, message = true, day = true, the = true, ["of"] = true,
	yells = true, yell = true, says = true, said = true, whispers = true, whisper = true,
	system = true, notice = true, motd = true, online = true, offline = true,
	joined = true, left = true, crier = true,
}

local function playerName(s)
	if type(s) ~= "string" or isSecret(s) then return false end
	if s:find("|", 1, true) or s:find(":", 1, true) or s:find("%d") then return false end
	if s:find("^%[") then return false end
	local words = 0
	for word in s:gmatch("%S+") do
		words = words + 1
		if words > 3 or #word < 2 or #word > 18 then return false end
		if NOT_A_NAME[word:lower()] then return false end
		if word:find("[%[%]%(%)%!%?%,%.]") then return false end
	end
	return words >= 1 and #s <= 40
end

local function kindFromText(text)
	if type(text) ~= "string" or isSecret(text) then return end
	local low = text:lower()
	local player = low:match("|hplayer:([^|]+)")
	local linkedName, linkKind
	if player then
		local first = true
		for part in player:gmatch("[^:]+") do
			if first then
				linkedName = part
				first = false
			elseif part == "officer" or part == "guild" then
				linkKind = part
				break
			elseif part ~= "" and not part:match("^%d+$") then
				break
			end
		end
	end
	local shown = plainText(text)
	local name = select(1, splitShown(shown))
	if not playerName(name) and not playerName(linkedName) then return end
	if linkKind == "officer" then return "officer" end
	if linkKind == "guild" then return "guild" end
	-- Classic guild lines are "|Hchannel:GUILD|h[Guild]|h |Hplayer:Name|h[Name]|h: hello".
	-- The player link does not say guild. A channel notice has the channel link
	-- and no player name, so it still fails the name check above.
	local channel = low:match("|hchannel:([^|]+)")
	local head = channel and channel:match("^([^:]+)")
	if head == "officer" then return "officer" end
	if head == "guild" then return "guild" end
	shown = shown:lower()
	shown = shown:gsub("^%d%d:%d%d:%d%d%s*", ""):gsub("^%d%d:%d%d%s*", "")
	shown = shown:gsub("^%[[%d:]+%]%s*", "")
	local tag = shown:match("^%[([^%]]+)%]")
	if tag == "o" or tag == "officer" then return "officer" end
	if tag == "g" or tag == "guild" then return "guild" end
end

local function speakerOf(text)
	if type(text) ~= "string" then return end
	local name = select(1, splitShown(plainText(text)))
	if playerName(name) then return name end
	local linked = text:match("|Hplayer:([^:|]+)")
	if playerName(linked) then return linked end
end

local function isNoticeText(text)
	if type(text) ~= "string" or isSecret(text) then return false end
	-- A channel tag with no speech: "[LD]", "[Gen]".
	if text:match("^%s*%[[^%]]+%]%s*$") then return true end
	local low = text:lower()
	if low:find("changed channel", 1, true) then return true end
	if low:find("message of the day", 1, true) then return true end
	if low:find("you have joined", 1, true) or low:find("you have left", 1, true) then return true end
	if low:find("has come online", 1, true) or low:find("has gone offline", 1, true) then return true end
	if low:find("has joined the guild", 1, true) or low:find("has left the guild", 1, true) then return true end
	if low:find("has been promoted", 1, true) or low:find("has been demoted", 1, true) then return true end
	if low:find("has been removed", 1, true) or low:find("kicked out of the guild", 1, true) then return true end
	if low:find(" yells:", 1, true) or low:find(" says:", 1, true) then return true end
	return false
end

local function kindFromExtras(extras)
	if type(extras) ~= "table" then return end
	for i = 1, #extras do
		local v = extras[i]
		local kind = kindFromEvent(v)
		if kind then return kind end
		if type(v) == "table" then
			local n = v.n or #v
			if type(n) ~= "number" then n = 0 end
			for j = 1, n do
				kind = kindFromEvent(v[j])
				if kind then return kind end
			end
			kind = kindFromTypeId(v[1])
			if kind then return kind end
		end
	end
	return kindFromTypeId(extras[1])
end

local function kindOf(text, extras, r, g, b)
	if isNoticeText(text) then return end
	local kind = kindFromExtras(extras) or kindFromText(text)
	if kind then return kind end
	-- No tag and no channel id: a guild line is still the guild color, and it
	-- still has a player name. A city yell does not.
	if not speakerOf(text) then return end
	return kindFromColor(r, g, b)
end

local function peelTime(text)
	local hh, mm, rest = text:match("^|c%x+%[(%d+):(%d+)[^%]]*%]|r%s*(.*)")
	if not hh then hh, mm, rest = text:match("^%[(%d+):(%d+)[^%]]*%]%s*(.*)") end
	if not hh then hh, mm, rest = text:match("^(%d%d):(%d%d):?%d?%d?%s+(.*)") end
	if not hh then return nil, nil, text end
	return tonumber(hh), tonumber(mm), rest
end

local function clockTime(h, m)
	if not h or not m then return nil end
	local d = date("*t")
	d.hour, d.min, d.sec = h, m, 0
	local t = time(d)
	if t > time() + 120 then t = t - 86400 end
	return t
end

local function looksLikeName(s)
	return playerName(s)
end

-- "Rhyliana Nitesa" is a name. "yep" is a message.
local function capitalizedName(s)
	if type(s) ~= "string" or not playerName(s) then return false end
	for word in s:gmatch("%S+") do
		if not word:match("^%u") then return false end
	end
	return true
end

local function unflip(line)
	if type(line) ~= "table" then return end
	if capitalizedName(line.text) and not capitalizedName(line.who) then
		line.who, line.text = line.text, line.who
	end
end

-- "[G] [Name]: hello" or "[Name]: hello" once the links are gone.
splitShown = function(shown)
	local s = shown or ""
	s = s:gsub("^%d%d:%d%d:%d%d%s*", ""):gsub("^%d%d:%d%d%s*", "")
	s = s:gsub("^%[[%d:]+%]%s*", "")
	s = s:gsub("^[Oo]fficer%s+", ""):gsub("^[Gg]uild%s+", "")
	local tag = s:match("^%[([^%]]+)%]")
	local tagKind
	if tag then
		local low = tag:lower()
		if low == "o" or low == "officer" then tagKind = "officer"
		elseif low == "g" or low == "guild" then tagKind = "guild" end
	end
	if tagKind then s = s:gsub("^%[[^%]]+%]%s*", "") end
	local name = s:match("^%[([^%]]+)%]")
	local rest
	if name then
		rest = s:match("^%[[^%]]+%]%s*:%s*(.*)$") or s:match("^%[[^%]]+%]%s*(.*)$")
	else
		name, rest = s:match("^([^:%[%]]+)%s*:%s*(.*)$")
	end
	if type(name) == "string" then name = name:match("^%s*(.-)%s*$") end
	if type(rest) == "string" then rest = rest:match("^%s*(.-)%s*$") end
	if not name or name == "" or not rest or rest == "" then return end
	return name, rest
end

local function namesFromExtras(extras)
	if type(extras) ~= "table" then return end
	for i = 1, #extras do
		local v = extras[i]
		if type(v) == "table" then
			local ok, a, b = pcall(function() return v[1], v[2] end)
			if ok and type(a) == "string" and type(b) == "string" and not isSecret(a) and not isSecret(b) then
				-- A one-word message such as "yep" also looks like a name. Only
				-- trust the side that is a name when the other side is not.
				local aName, bName = looksLikeName(a), looksLikeName(b)
				if aName and not bName then return a, b end
				if bName and not aName then return b, a end
			end
		end
	end
end

local function lineFrom(text, extras)
	local h, m, body = peelTime(text)
	body = body or text
	-- The chat line is "[G] [Name]: message". Trust that over the extra fields,
	-- which put a short message in the name slot.
	local shown = plainText(body)
	local name, rest = splitShown(shown)
	local author, msg
	if type(name) == "string" and name ~= "" and type(rest) == "string" and rest ~= "" then
		author, msg = name, rest
	else
		author, msg = namesFromExtras(extras)
		if author and type(msg) == "string" and (msg:find("|Hplayer:", 1, true) or msg:find("|Hchannel:", 1, true)) then
			msg = nil
		end
		author = author or name
		msg = (type(rest) == "string" and rest ~= "" and rest) or msg
	end
	if type(author) ~= "string" or author == "" then
		author = text:match("|Hplayer:([^:|]+)")
	end
	if type(msg) ~= "string" or msg == "" then
		msg = text:match("|h:%s*(.*)$")
	end
	local mark
	if type(msg) == "string" then
		local found, rest = peelMark(msg)
		mark = found
		msg = plainText(rest)
	end
	if type(author) ~= "string" or author == "" or type(msg) ~= "string" or msg == "" then return end
	local mine = isMe(author)
	-- A line with no clock of its own is stamped when we first see it.
	return { t = clockTime(h, m) or time(), out = mine, mark = mark, who = mine and "You" or shortName(author), text = msg }
end

local function mergeHistory(id, hist)
	if #hist == 0 then return end
	local have = channelFor(id).lines
	local n, m = #have, #hist
	local function same(a, b)
		return a and b and a.text == b.text and a.who == b.who
	end
	local k = 0
	for len = 1, math.min(n, m) do
		local ok = true
		for i = 1, len do
			if not same(have[n - len + i], hist[m - len + i]) then ok = false break end
		end
		if ok then k = len end
	end
	if k == 0 then
		for i = 1, m do have[#have + 1] = hist[i] end
	else
		local at = n - k + 1
		for i = m - k, 1, -1 do table.insert(have, at, hist[i]) end
	end
	while #have > MAX_LINES do table.remove(have, 1) end
end

local function bareLine(text)
	local h, m, body = peelTime(text)
	local shown = plainText(body or text)
	if shown == "" then return end
	local name, rest = splitShown(shown)
	if name and rest then
		local mine = isMe(name)
		return { t = clockTime(h, m), out = mine, who = mine and "You" or shortName(name), text = rest }
	end
	return { t = clockTime(h, m), bare = true, text = shown }
end

local function notice(who, text)
	return isNoticeText(who) or isNoticeText(text) or isNoticeText((who or "") .. " " .. (text or ""))
end

local function extrasPlayer(extras)
	if type(extras) ~= "table" then return false end
	local function one(v)
		if type(v) ~= "string" or isSecret(v) then return false end
		return playerName(v) or playerName(shortName(v))
	end
	for i = 1, #extras do
		local v = extras[i]
		if one(v) then return true end
		if type(v) == "table" then
			local n = v.n or #v
			if type(n) ~= "number" then n = 0 end
			for j = 1, n do
				if one(v[j]) then return true end
			end
		end
	end
	return false
end

local function takeLine(text, extras, seen, fresh, grouped, r, g, b)
	if isSecret(text) then
		-- A hidden line is only kept when the entry names a player. Color alone
		-- pulled in channel notices and city yells.
		if not extrasPlayer(extras) then return end
		local kind = kindFromExtras(extras) or kindFromColor(r, g, b)
		if kind ~= "guild" and kind ~= "officer" then return end
		if kind == "officer" and not officerAllowed() then return end
		grouped[kind][#grouped[kind] + 1] = { secret = true, text = text }
		return
	end
	if type(text) ~= "string" or text == "" or seen[text] then return end
	local okKind, kind = pcall(kindOf, text, extras, r, g, b)
	if not okKind or (kind ~= "guild" and kind ~= "officer") then return end
	if kind == "officer" and not officerAllowed() then return end
	local okLine, line = pcall(lineFrom, text, extras)
	if not okLine or type(line) ~= "table" or line.bare then return end
	if line.who ~= "You" and not playerName(line.who) then return end
	if notice(line.who, line.text) then return end
	fresh[text] = true
	grouped[kind][#grouped[kind] + 1] = line
end

local function finishFrame(seen, fresh)
	for text in pairs(fresh) do seen[text] = true end
end

local function readMessages(frame, seen, grouped)
	if not frame.GetNumMessages or not frame.GetMessageInfo then return false end
	local okN, n = pcall(frame.GetNumMessages, frame)
	if not okN or type(n) ~= "number" or n < 1 then return false end
	local fresh = {}
	local function one(i)
		local ok, text, r, g, b, e1, e2, e3, e4, e5, e6, e7 = pcall(frame.GetMessageInfo, frame, i)
		if ok then takeLine(text, { e1, e2, e3, e4, e5, e6, e7 }, seen, fresh, grouped, r, g, b) end
	end
	for i = 1, n do one(i) end
	if not next(fresh) then
		for i = 0, n - 1 do one(i) end
	end
	finishFrame(seen, fresh)
	return true
end

local function entryPayload(frame, entry)
	if type(entry) ~= "table" then return end
	local function unpackWith(obj)
		if not obj or not obj.UnpackageEntry then return end
		local ok, text, r, g, b, e1, e2, e3, e4, e5, e6, e7 = pcall(obj.UnpackageEntry, obj, entry)
		if ok and type(text) == "string" then
			return text, { e1, e2, e3, e4, e5, e6, e7 }, r, g, b
		end
	end
	local text, extras, r, g, b = unpackWith(frame)
	if text then return text, extras, r, g, b end
	text, extras, r, g, b = unpackWith(frame.historyBuffer)
	if text then return text, extras, r, g, b end
	text = entry.message or entry.text or entry.msg
	r, g, b = entry.r, entry.g, entry.b
	if type(text) ~= "string" and type(entry[1]) == "string" then
		text = entry[1]
		r, g, b = r or entry[2], g or entry[3], b or entry[4]
	end
	extras = {}
	if type(entry.extraData) == "table" then
		for i = 1, 12 do
			if entry.extraData[i] ~= nil then extras[#extras + 1] = entry.extraData[i] end
		end
	elseif type(entry[5]) == "number" or type(entry[5]) == "string" then
		extras[1] = entry[5]
	end
	return text, extras, r, g, b
end

local function readBuffer(frame, seen, grouped)
	local buf = frame.historyBuffer
	if type(buf) ~= "table" then return false end
	local n
	if type(buf.GetNumElements) == "function" then
		local ok, count = pcall(buf.GetNumElements, buf)
		if ok and type(count) == "number" then n = count end
	end
	local fresh = {}
	local sawText = false
	local function keep(entry)
		if type(entry) == "string" then
			sawText = true
			takeLine(entry, nil, seen, fresh, grouped)
			return
		end
		local text, extras, r, g, b = entryPayload(frame, entry)
		if type(text) ~= "string" or text == "" then return end
		sawText = true
		takeLine(text, extras, seen, fresh, grouped, r, g, b)
	end
	if n and n > 0 and type(buf.GetEntryAtIndex) == "function" then
		for i = 1, n do
			local ok, entry = pcall(buf.GetEntryAtIndex, buf, i)
			if ok then keep(entry) end
		end
		if not sawText then
			for i = 0, n - 1 do
				local ok, entry = pcall(buf.GetEntryAtIndex, buf, i)
				if ok then keep(entry) end
			end
		end
	elseif type(buf.elements) == "table" then
		for i = 1, #buf.elements do keep(buf.elements[i]) end
	end
	finishFrame(seen, fresh)
	return sawText
end

local function collectLines(frame, rows, depth)
	if not frame or depth > 5 then return end
	if frame.GetRegions then
		local ok, regions = pcall(function() return { frame:GetRegions() } end)
		if ok and type(regions) == "table" then
			for _, region in ipairs(regions) do
				if region and region.GetText and region.IsShown and region:IsShown() then
					local okText, text = pcall(region.GetText, region)
					if okText and isSecret(text) then
						rows[#rows + 1] = { text = text, r = r, g = g, b = b, y = y }
					elseif okText and type(text) == "string" and text ~= "" then
						local r, g, b
						if region.GetTextColor then r, g, b = region:GetTextColor() end
						local y = 0
						if region.GetBottom then
							local okY, bottom = pcall(region.GetBottom, region)
							if okY and type(bottom) == "number" then y = bottom end
						end
						rows[#rows + 1] = { text = text, r = r, g = g, b = b, y = y }
					end
				end
			end
		end
	end
	if not frame.GetChildren then return end
	local okKids, kids = pcall(function() return { frame:GetChildren() } end)
	if not okKids or type(kids) ~= "table" then return end
	for _, kid in ipairs(kids) do collectLines(kid, rows, depth + 1) end
end

local function readVisible(frame, seen, grouped)
	local rows = {}
	collectLines(frame, rows, 0)
	table.sort(rows, function(a, b) return a.y > b.y end)
	local fresh = {}
	for _, row in ipairs(rows) do
		takeLine(row.text, nil, seen, fresh, grouped, row.r, row.g, row.b)
	end
	finishFrame(seen, fresh)
end

local function readFrame(frame, seen, grouped)
	if not frame then return end
	local before = #grouped.guild + #grouped.officer
	-- The buffer and GetMessageInfo can carry different copies of a line.
	pcall(readBuffer, frame, seen, grouped)
	if #grouped.guild + #grouped.officer == before then
		pcall(readMessages, frame, seen, grouped)
	end
	if #grouped.guild + #grouped.officer == before then
		pcall(readVisible, frame, seen, grouped)
	end
end

local shownHistory = { guild = {}, officer = {} }

local function junkLine(line)
	if type(line) ~= "table" then return true end
	if line.secret or isSecret(line.text) then return false end
	if line.bare then return true end
	if line.who ~= "You" and not playerName(line.who) then return true end
	if notice(line.who, line.text) then return true end
	return false
end

local function scrubChannel(id)
	local chat = channelFor(id)
	local keep = {}
	for _, line in ipairs(chat.lines) do
		if not junkLine(line) then keep[#keep + 1] = line end
	end
	chat.lines = keep
end

local function dropCoded(id)
	local chat = channelFor(id)
	local keep = {}
	for _, line in ipairs(chat.lines) do
		local text = line and line.text
		-- A previous import stored the raw chat line, links and all.
		if type(text) == "string" and not text:find("|Hplayer:", 1, true) and not text:find("|Hchannel:", 1, true) then
			keep[#keep + 1] = line
		end
	end
	chat.lines = keep
end

local captured = { guild = {}, officer = {} }

local function captureFormatted(text, r, g, b)
	if isSecret(text) or type(text) ~= "string" or text == "" then return end
	local okKind, kind = pcall(kindOf, text, nil, r, g, b)
	if not okKind or (kind ~= "guild" and kind ~= "officer") then return end
	if kind == "officer" and not officerAllowed() then return end
	local okLine, line = pcall(lineFrom, text, nil)
	if not okLine or type(line) ~= "table" or line.bare then return end
	if line.who ~= "You" and not playerName(line.who) then return end
	if notice(line.who, line.text) then return end
	local list = captured[kind]
	list[#list + 1] = line
	while #list > HISTORY do table.remove(list, 1) end
	if type(line.mark) ~= "string" or line.mark == "" then return end
	local chat = channelFor(kind)
	for i = #chat.lines, 1, -1 do
		local have = chat.lines[i]
		if have and have.who == line.who and have.text == line.text then
			if not have.mark then
				have.mark = line.mark
				if win:IsShown() and mode == kind and paint then paint() end
			end
			break
		end
	end
end

-- Hook flags stay here. Writing a field onto the chat frame taints it, and a
-- tainted chat click cannot open a profession link.
local chatHooked = {}

local function hookChatFrames()
	local windows = NUM_CHAT_WINDOWS or 10
	for i = 1, windows do
		local frame = _G["ChatFrame" .. i]
		if frame and not chatHooked[frame] and frame.AddMessage and hooksecurefunc then
			chatHooked[frame] = true
			-- Watch the line after the game has drawn it. Replacing AddMessage
			-- and calling the original from here dropped secret echoes, so a
			-- send could leave and never show in the chat window.
			-- Read-only. This does not remove or replace the line. Skip the read
			-- when the line is hidden from addons, or while the player is in
			-- a dungeon, a fight, or dead: those are the times a bad read of
			-- the line used to sit on the same call that draws it.
			hooksecurefunc(frame, "AddMessage", function(self, text, r, g, b)
				if not on() then return end
				if isSecret(text) or isSecret(r) or isSecret(g) or isSecret(b) then return end
				local ok, hidden = pcall(function()
					if InCombatLockdown and InCombatLockdown() then return true end
					if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return true end
					if IsInInstance and IsInInstance() then return true end
					return false
				end)
				if not ok or hidden then return end
				pcall(captureFormatted, text, r, g, b)
			end)
		end
	end
end

local function lastHistory(list)
	if #list <= HISTORY then return list end
	local out = {}
	for i = #list - HISTORY + 1, #list do out[#out + 1] = list[i] end
	return out
end

pullGuildHistory = function()
	if not on() then return end
	hookChatFrames()
	dropCoded("guild")
	dropCoded("officer")
	scrubChannel("guild")
	scrubChannel("officer")
	local seen, grouped = {}, { guild = {}, officer = {} }
	local windows = NUM_CHAT_WINDOWS or 10
	for i = 1, windows do readFrame(_G["ChatFrame" .. i], seen, grouped) end
	if #grouped.guild == 0 then grouped.guild = captured.guild end
	if officerAllowed() then
		if #grouped.officer == 0 then grouped.officer = captured.officer end
	else
		grouped.officer = {}
	end
	-- Hidden lines stay on screen only. They cannot be written into the saved chat.
	local function peelSecrets(id, list)
		local plain, hidden = {}, {}
		for i = 1, #list do
			local line = list[i]
			if type(line) == "table" and (line.secret or isSecret(line.text)) then
				hidden[#hidden + 1] = line
			elseif type(line) == "table" then
				plain[#plain + 1] = line
			end
		end
		if #hidden > HISTORY then
			local cut = {}
			for i = #hidden - HISTORY + 1, #hidden do cut[#cut + 1] = hidden[i] end
			hidden = cut
		end
		shownHistory[id] = (#plain == 0) and hidden or {}
		return plain
	end
	-- The chat window is only a backfill for lines this log does not have yet.
	-- Reading it again used to restamp those lines with "now" and sort the
	-- whole log, so the same guild chat played a second time and out of order.
	local function bodyOf(text)
		if type(text) ~= "string" then return "" end
		local found, speech = peelMark(text)
		return plainText(speech), found
	end
	local function lineKey(who, text)
		if type(who) == "string" and who:find("|", 1, true) then who = plainText(who) end
		return (who or "") .. "\0" .. (bodyOf(text))
	end
	local function freshLine(line)
		if type(line) ~= "table" or line.secret or isSecret(line.text) then return end
		local copy = {
			t = line.t, out = line.out, who = line.who, text = line.text,
			mark = line.mark, live = line.live,
		}
		local body, found = bodyOf(copy.text)
		if found and not copy.mark then copy.mark = found end
		copy.text = body
		if type(copy.who) == "string" and copy.who:find("|", 1, true) then
			copy.who = plainText(copy.who)
		end
		unflip(copy)
		if junkLine(copy) then return end
		return copy
	end
	local function place(id, imported)
		local chat = channelFor(id)
		local fresh, need = {}, {}
		for _, line in ipairs(imported) do
			local copy = freshLine(line)
			if copy then
				fresh[#fresh + 1] = copy
				local key = lineKey(copy.who, copy.text)
				need[key] = (need[key] or 0) + 1
			end
		end
		-- Drop saved copies of those same lines, starting at the newest.
		-- The chat window still has them in the order they were said.
		local kept = {}
		for i = #chat.lines, 1, -1 do
			local line = chat.lines[i]
			local key = type(line) == "table" and lineKey(line.who, line.text)
			if key and (need[key] or 0) > 0 then
				need[key] = need[key] - 1
			else
				table.insert(kept, 1, line)
			end
		end
		for _, copy in ipairs(fresh) do kept[#kept + 1] = copy end
		while #kept > MAX_LINES do table.remove(kept, 1) end
		chat.lines = kept
	end
	place("guild", lastHistory(peelSecrets("guild", grouped.guild)))
	place("officer", lastHistory(peelSecrets("officer", grouped.officer)))
	if win:IsShown() and (mode == "guild" or mode == "officer") and paint then paint() end
end

hookChatFrames()

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
win = CreateFrame("Frame", "ZydeForeverIM", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
win:SetSize(540, 380)
win:SetFrameStrata("MEDIUM")
win:SetClampedToScreen(true)
win:EnableMouse(true)
win:SetMovable(true)
win:SetPoint("CENTER", UIParent, "CENTER", 80, 40)
win:Hide()
if win.SetBackdrop then
	win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	win:SetBackdropColor(0.06, 0.06, 0.07, 0.96)
	win:SetBackdropBorderColor(0, 0, 0, 1)
end

local title = CreateFrame("Frame", nil, win)
title:SetPoint("TOPLEFT", 1, -1)
title:SetPoint("TOPRIGHT", -1, -1)
title:SetHeight(22)
title:EnableMouse(true)
title:RegisterForDrag("LeftButton")
title.bg = title:CreateTexture(nil, "BACKGROUND")
title.bg:SetAllPoints()
title.bg:SetColorTexture(0.14, 0.14, 0.16, 1)
title.text = font(title:CreateFontString(nil, "OVERLAY"), 13)
title.text:SetPoint("LEFT", 8, 0)
title.text:SetText("Messages")
title.text:SetTextColor(1, 0.84, 0.35)
title:SetScript("OnDragStart", function() win:StartMoving() end)
title:SetScript("OnDragStop", function()
	win:StopMovingOrSizing()
	local point, _, rel, x, y = win:GetPoint()
	if type(point) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then return end
	store().pos = { point = point, rel = rel, x = x, y = y }
end)

local close = CreateFrame("Button", nil, title)
close:SetSize(18, 18)
close:SetPoint("RIGHT", -4, 0)
close.label = font(close:CreateFontString(nil, "OVERLAY"), 13)
close.label:SetPoint("CENTER", 0, 0)
close.label:SetText("x")
close.label:SetTextColor(0.85, 0.75, 0.55)
close:SetScript("OnClick", function() win:Hide() end)

local tabRow = CreateFrame("Frame", nil, win)
tabRow:SetPoint("TOPLEFT", 1, -23)
tabRow:SetPoint("TOPRIGHT", -1, -23)
tabRow:SetHeight(22)
tabRow:SetFrameLevel(win:GetFrameLevel() + 30)
tabRow.bg = tabRow:CreateTexture(nil, "BACKGROUND")
tabRow.bg:SetAllPoints()
tabRow.bg:SetColorTexture(0.1, 0.1, 0.12, 1)

local tabButtons = {}
local function setMode(id)
	followBottom = true
	if id == "officer" and not officerAllowed() then id = "guild" end
	if id ~= "whisper" and id ~= "words" and not CHANNELS[id] then id = "whisper" end
	mode = id
	store().mode = id
	if CHANNELS[id] then channelFor(id).unread = nil end
	for _, btn in ipairs(tabButtons) do
		local onTab = btn.id == mode
		local unread = CHANNELS[btn.id] and channelFor(btn.id).unread
		local cr, cg, cb = chatColor(btn.id)
		if not onTab and not unread then cr, cg, cb = cr * 0.6, cg * 0.6, cb * 0.6 end
		btn.bg:SetColorTexture(onTab and 0.2 or 0.13, onTab and 0.2 or 0.13, onTab and 0.2 or 0.15, 1)
		btn.label:SetTextColor(cr, cg, cb)
		if btn.id == "officer" then btn:SetShown(officerAllowed()) end
	end
	if applyLayout then applyLayout() end
	if paint then paint() end
end

local tabSpecs = {
	{ id = "whisper", label = "Whispers" },
	{ id = "party", label = "Party" },
	{ id = "guild", label = "Guild" },
	{ id = "officer", label = "Officer" },
	{ id = "words", label = "Words" },
}
for i, spec in ipairs(tabSpecs) do
	local b = CreateFrame("Button", nil, tabRow)
	b:SetSize(78, 18)
	b:SetPoint("LEFT", 6 + (i - 1) * 82, 0)
	b.id = spec.id
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.label = font(b:CreateFontString(nil, "OVERLAY"), 11)
	b.label:SetPoint("CENTER")
	b.label:SetText(spec.label)
	b:SetScript("OnClick", function(self) setMode(self.id) end)
	tabButtons[i] = b
end

local listBg = win:CreateTexture(nil, "BACKGROUND")
listBg:SetPoint("TOPLEFT", 1, -45)
listBg:SetPoint("BOTTOMLEFT", 1, 1)
listBg:SetWidth(LEFT_W)
listBg:SetColorTexture(0.09, 0.09, 0.1, 1)

local listScroll = CreateFrame("ScrollFrame", nil, win)
if listScroll.SetClipsChildren then listScroll:SetClipsChildren(true) end
listScroll:SetPoint("TOPLEFT", 4, -48)
listScroll:SetPoint("BOTTOMLEFT", 4, 28)
listScroll:SetWidth(LEFT_W - 8)
local listContent = CreateFrame("Frame", nil, listScroll)
listContent:SetSize(LEFT_W - 8, 1)
listScroll:SetScrollChild(listContent)
listScroll:EnableMouseWheel(true)
listScroll:SetScript("OnMouseWheel", function(self, delta)
	local h = listContent:GetHeight() - self:GetHeight()
	if h < 0 then h = 0 end
	self:SetVerticalScroll(math.max(0, math.min(h, self:GetVerticalScroll() - delta * ROW_H)))
end)

-- Whispers only. Starred chats stay. Party, guild, and officer are not DMs.
local clearBtn = CreateFrame("Button", nil, win)
clearBtn:SetHeight(18)
clearBtn:SetPoint("BOTTOMLEFT", 4, 6)
clearBtn:SetWidth(LEFT_W - 8)
clearBtn.bg = clearBtn:CreateTexture(nil, "BACKGROUND")
clearBtn.bg:SetAllPoints()
clearBtn.bg:SetColorTexture(0.16, 0.16, 0.18, 1)
clearBtn.label = font(clearBtn:CreateFontString(nil, "OVERLAY"), 11)
clearBtn.label:SetPoint("CENTER")
clearBtn.label:SetText("Clear all")
clearBtn.label:SetTextColor(1, 0.84, 0.55)
clearBtn:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine("Clear all", 1, 0.84, 0.35)
	GameTooltip:AddLine("Deletes every whisper that is not starred.", 0.9, 0.9, 0.9, true)
	GameTooltip:Show()
end)
clearBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local right = CreateFrame("Frame", nil, win)
if right.SetClipsChildren then right:SetClipsChildren(true) end
right:SetPoint("TOPLEFT", LEFT_W + 4, -48)
right:SetPoint("BOTTOMRIGHT", -6, 6)

local head = font(right:CreateFontString(nil, "OVERLAY"), 14)
head:SetPoint("TOPLEFT", 4, -2)
head:SetPoint("RIGHT", right, "RIGHT", -118, 0)
head:SetJustifyH("LEFT")
head:SetWordWrap(false)
head:SetTextColor(1, 0.92, 0.75)
head:SetText("No chat open")

local function smallButton(parent, label, x)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(52, 18)
	b:SetPoint("TOPRIGHT", x, 0)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bg:SetColorTexture(0.16, 0.16, 0.18, 1)
	b.label = font(b:CreateFontString(nil, "OVERLAY"), 11)
	b.label:SetPoint("CENTER")
	b.label:SetText(label)
	b.label:SetTextColor(1, 0.84, 0.55)
	return b
end

local favBtn = smallButton(right, "Star", -56)
local delBtn = smallButton(right, "Delete", 0)

local msgScroll = CreateFrame("ScrollFrame", nil, right)
if msgScroll.SetClipsChildren then msgScroll:SetClipsChildren(true) end
msgScroll:SetPoint("TOPLEFT", 0, -24)
msgScroll:SetPoint("BOTTOMRIGHT", 0, 28)
local msgContent = CreateFrame("Frame", nil, msgScroll)
msgContent:SetSize(300, 1)
msgScroll:SetScrollChild(msgContent)
msgScroll:EnableMouseWheel(true)
local scrollLeft = 0
local function scrollRange()
	local contentH, viewH = msgContent:GetHeight(), msgScroll:GetHeight()
	if type(contentH) ~= "number" or type(viewH) ~= "number" then return 0 end
	local range = contentH - viewH
	if range < 0 then range = 0 end
	return range
end
local function scrollToBottom()
	if msgScroll.UpdateScrollChildRect then pcall(msgScroll.UpdateScrollChildRect, msgScroll) end
	msgScroll:SetVerticalScroll(scrollRange())
end
msgScroll:SetScript("OnMouseWheel", function(self, delta)
	local range = scrollRange()
	local pos = self:GetVerticalScroll()
	if type(pos) ~= "number" then pos = 0 end
	pos = math.max(0, math.min(range, pos - delta * 24))
	self:SetVerticalScroll(pos)
	followBottom = pos >= range - 8
	scrollLeft = 0
end)
msgScroll:SetScript("OnUpdate", function()
	if scrollLeft <= 0 then return end
	scrollLeft = scrollLeft - 1
	if followBottom then scrollToBottom() end
end)

local empty = font(right:CreateFontString(nil, "OVERLAY"), 12)
empty:SetPoint("TOPLEFT", msgScroll, "TOPLEFT", 6, -8)
empty:SetPoint("RIGHT", msgScroll, "RIGHT", -6, 0)
empty:SetJustifyH("LEFT")
empty:SetText("Whispers show up here. /zyde im Name starts one.")
empty:SetTextColor(0.55, 0.52, 0.45)

local editBg = right:CreateTexture(nil, "BACKGROUND")
editBg:SetPoint("BOTTOMLEFT", 0, 0)
editBg:SetPoint("BOTTOMRIGHT", -46, 0)
editBg:SetHeight(22)
editBg:SetColorTexture(0.12, 0.12, 0.14, 1)

local edit = CreateFrame("EditBox", nil, right)
edit:SetPoint("BOTTOMLEFT", 6, 0)
edit:SetPoint("BOTTOMRIGHT", -52, 0)
edit:SetHeight(22)
edit:SetFontObject("GameFontHighlight")
edit:SetAutoFocus(false)
edit:SetMaxLetters(255)
edit:SetTextInsets(2, 2, 0, 0)

local send = smallButton(right, "Send", 0)
send:ClearAllPoints()
send:SetPoint("BOTTOMRIGHT", 0, 2)
send:SetSize(44, 18)

local rows, lines, wordRows = {}, {}, {}

local function selectedChat()
	if not selected then return end
	return store().chats[selected]
end

local function paintWords()
	favBtn:Hide()
	delBtn:Hide()
	send.label:SetText("Add")
	local cr, cg, cb = chatColor("words")
	head:SetText("Special words")
	head:SetTextColor(cr, cg, cb)
	for _, fs in ipairs(lines) do fs:Hide() end
	local words = wordList()
	local width = msgScroll:GetWidth() - 10
	if width < 40 then width = 40 end
	if #words == 0 then
		empty:SetText("Add a word below. When it shows up in a whisper, party, guild, or officer line, a sound plays. Click a word to remove it. Message sounds under Chat in /zyde turns the sounds on.")
		empty:Show()
		for _, row in ipairs(wordRows) do row:Hide() end
		msgContent:SetHeight(1)
		return
	end
	empty:Hide()
	for i, word in ipairs(words) do
		local row = wordRows[i]
		if not row then
			row = CreateFrame("Button", nil, msgContent)
			row:SetHeight(ROW_H)
			row.label = font(row:CreateFontString(nil, "OVERLAY"), 13)
			row.label:SetPoint("LEFT", 4, 0)
			row.label:SetPoint("RIGHT", -4, 0)
			row.label:SetJustifyH("LEFT")
			row.label:SetWordWrap(false)
			row:SetScript("OnClick", function(self)
				if type(self.index) ~= "number" then return end
				table.remove(wordList(), self.index)
				if paint then paint() end
			end)
			row:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine("Click to remove", 1, 0.84, 0.35)
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", function() GameTooltip:Hide() end)
			wordRows[i] = row
		end
		row.index = i
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -((i - 1) * ROW_H))
		row:SetPoint("RIGHT")
		row.label:SetText(word)
		row.label:SetTextColor(cr, cg, cb)
		row:Show()
	end
	for i = #words + 1, #wordRows do wordRows[i]:Hide() end
	msgContent:SetHeight(math.max(1, #words * ROW_H))
end

local function paintMessages()
	if mode == "words" then paintWords() return end
	send.label:SetText("Send")
	for _, row in ipairs(wordRows) do row:Hide() end
	local channel = mode ~= "whisper"
	local chat = channel and channelFor(mode) or selectedChat()
	local width = msgScroll:GetWidth() - 10
	if width < 40 then width = 40 end
	msgContent:SetWidth(width + 8)
	favBtn:SetShown(not channel)
	delBtn:SetShown(not channel)
	local view = chat and chat.lines or {}
	if channel and #view == 0 and shownHistory[mode] and #shownHistory[mode] > 0 then
		view = shownHistory[mode]
	end
	if not chat or #view == 0 then
		local hr, hg, hb = chatColor(mode)
		head:SetTextColor(hr, hg, hb)
		if channel then
			head:SetText(CHANNELS[mode].label)
			empty:SetText(CHANNELS[mode].label .. " chat shows up here.")
		else
			head:SetText("No chat open")
			favBtn.label:SetText("Star")
			empty:SetText("Whispers show up here. /zyde im Name starts one.")
		end
		empty:Show()
		for _, fs in ipairs(lines) do fs:Hide() end
		msgContent:SetHeight(1)
		return
	end
	empty:Hide()
	local cr, cg, cb = chatColor(mode)
	head:SetTextColor(cr, cg, cb)
	if channel then head:SetText(CHANNELS[mode].label)
	else
		head:SetText(chat.name or "")
		favBtn.label:SetText(chat.fav and "Unstar" or "Star")
	end
	local measured = {}
	for i, line in ipairs(view) do
		local fs = lines[i]
		if not fs then
			fs = font(msgContent:CreateFontString(nil, "OVERLAY"), 12)
			fs:SetJustifyH("LEFT")
			fs:SetWordWrap(true)
			lines[i] = fs
		end
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", 4, 0)
		fs:SetWidth(width)
		fs:SetTextColor(cr, cg, cb)
		if isSecret(line.text) then
			fs:SetText(line.text)
		elseif channel then
			-- [G] [Name]<ally mark>: message, the same shape as the chat window.
			unflip(line)
			local speaker = line.who or ""
			if line.out then
				local me = plain(UnitName("player"))
				if type(me) == "string" and me ~= "" then speaker = me end
			end
			if type(speaker) == "string" and speaker:find("|", 1, true) then speaker = plainText(speaker) end
			local body = line.text or ""
			local mark = line.mark
			if type(body) == "string" then
				local found, rest = peelMark(body)
				if found then
					mark = mark or found
					body = plainText(rest)
				elseif body:find("|", 1, true) then
					body = plainText(body)
				end
			end
			local tag = (mode == "officer" and "O") or (mode == "party" and "P") or "G"
			if type(line.t) ~= "number" or isSecret(line.t) then line.t = time() end
			local when = stamp(line.t)
			local already = type(body) == "string" and (body:match("^%[%d+:%d+") or body:match("^%d%d:%d%d"))
			local lead = (when ~= "" and not already) and ("|cff8d8d8d[" .. when .. "]|r ") or ""
			fs:SetText(lead .. "[" .. tag .. "] [" .. speaker .. "]" .. (mark or "") .. ": " .. (body or ""))
		else
			local speaker = chat.name or ""
			if speaker:find("|", 1, true) then speaker = plainText(speaker) end
			local body = line.text or ""
			if type(body) == "string" and body:find("|", 1, true) then body = plainText(body) end
			local who = line.out and "You" or speaker
			local when = stamp(line.t)
			local lead = when ~= "" and ("|cff8d8d8d" .. when .. "|r  ") or ""
			if line.bare then fs:SetText(lead .. body)
			else fs:SetText(lead .. who .. ": " .. body) end
		end
		fs:Show()
		local height = fs:GetStringHeight()
		if isSecret(height) or type(height) ~= "number" or height < 1 then height = 14 end
		measured[#measured + 1] = { fs = fs, h = math.ceil(height) + 4 }
	end
	for i = #view + 1, #lines do lines[i]:Hide() end
	local block = 0
	for _, row in ipairs(measured) do block = block + row.h end
	local viewH = msgScroll:GetHeight()
	if type(viewH) ~= "number" or viewH < 1 then viewH = block end
	-- Few lines sit on the bottom of the pane, just above the box you type in.
	local y = -2
	if viewH > block + 2 then y = -(viewH - block) end
	for _, row in ipairs(measured) do
		row.fs:ClearAllPoints()
		row.fs:SetPoint("TOPLEFT", 4, y)
		y = y - row.h
	end
	msgContent:SetHeight(math.max(viewH, block + 2, 1))
	if followBottom then
		scrollToBottom()
		scrollLeft = 3
	end
end

msgScroll:SetScript("OnSizeChanged", function()
	if win:IsShown() then paintMessages() end
end)

local function sortedKeys()
	local chats = store().chats
	local keys = {}
	for k, chat in pairs(chats) do
		if type(chat) == "table" then keys[#keys + 1] = k end
	end
	table.sort(keys, function(a, b)
		local A, B = chats[a], chats[b]
		local af, bf = A.fav and true or false, B.fav and true or false
		if af ~= bf then return af end
		local al, bl = A.last or 0, B.last or 0
		if al ~= bl then return al > bl end
		return a < b
	end)
	return keys, chats
end

local function paintList()
	local keys, chats = sortedKeys()
	for i, key in ipairs(keys) do
		local row = rows[i]
		if not row then
			row = CreateFrame("Button", nil, listContent)
			row:SetHeight(ROW_H)
			row:SetPoint("TOPLEFT", 0, -((i - 1) * ROW_H))
			row:SetPoint("RIGHT")
			row.bg = row:CreateTexture(nil, "BACKGROUND")
			row.bg:SetAllPoints()
			row.star = CreateFrame("Button", nil, row)
			row.star:SetSize(16, ROW_H)
			row.star:SetPoint("LEFT", 0, 0)
			row.star.label = font(row.star:CreateFontString(nil, "OVERLAY"), 13)
			row.star.label:SetPoint("CENTER")
			row.name = font(row:CreateFontString(nil, "OVERLAY"), 12)
			row.name:SetPoint("LEFT", 16, 0)
			row.name:SetPoint("RIGHT", -4, 0)
			row.name:SetJustifyH("LEFT")
			row.name:SetWordWrap(false)
			row.star:SetScript("OnClick", function(self)
				local chat = store().chats[self:GetParent().key]
				if not chat then return end
				chat.fav = not chat.fav and true or nil
				paintList()
				paintMessages()
			end)
			row:SetScript("OnClick", function(self)
				selected = self.key
				local chat = store().chats[selected]
				if chat then chat.unread = nil end
				paintList()
				paintMessages()
			end)
			rows[i] = row
		end
		local chat = chats[key]
		row.key = key
		row.star.label:SetText("*")
		if chat.fav then row.star.label:SetTextColor(1, 0.82, 0.25)
		else row.star.label:SetTextColor(0.4, 0.38, 0.32) end
		row.name:SetText(chat.name or key)
		local wr, wg, wb = chatColor("whisper")
		if key == selected then
			row.bg:SetColorTexture(0.12, 0.16, 0.26, 1)
			row.name:SetTextColor(wr, wg, wb)
		elseif chat.unread then
			row.bg:SetColorTexture(0.08, 0.1, 0.16, 1)
			row.name:SetTextColor(wr, wg, wb)
		else
			row.bg:SetColorTexture(0, 0, 0, 0)
			row.name:SetTextColor(wr * 0.72, wg * 0.72, wb * 0.72)
		end
		row:Show()
	end
	for i = #keys + 1, #rows do rows[i]:Hide() end
	listContent:SetHeight(math.max(1, #keys * ROW_H))
end

paint = function()
	if mode == "officer" and not officerAllowed() then
		mode = "guild"
		store().mode = mode
		if applyLayout then applyLayout() end
	end
	paintList()
	paintMessages()
	for _, btn in ipairs(tabButtons) do
		local onTab = btn.id == mode
		local unread = CHANNELS[btn.id] and channelFor(btn.id).unread
		if btn.id == "whisper" then
			for _, chat in pairs(store().chats) do
				if type(chat) == "table" and chat.unread then unread = true break end
			end
		end
		local cr, cg, cb = chatColor(btn.id)
		if not onTab and not unread then cr, cg, cb = cr * 0.6, cg * 0.6, cb * 0.6 end
		btn.bg:SetColorTexture(onTab and 0.2 or 0.13, onTab and 0.2 or 0.13, onTab and 0.2 or 0.15, 1)
		btn.label:SetTextColor(cr, cg, cb)
		if btn.id == "officer" then btn:SetShown(officerAllowed()) end
	end
end

applyLayout = function()
	right:ClearAllPoints()
	head:ClearAllPoints()
	head:SetPoint("TOPLEFT", 4, -2)
	if mode == "whisper" then
		listBg:Show()
		listScroll:Show()
		clearBtn:Show()
		right:SetPoint("TOPLEFT", LEFT_W + 4, -48)
		head:SetPoint("RIGHT", right, "RIGHT", -118, 0)
	else
		listBg:Hide()
		listScroll:Hide()
		clearBtn:Hide()
		right:SetPoint("TOPLEFT", 6, -48)
		head:SetPoint("RIGHT", right, "RIGHT", -8, 0)
	end
	right:SetPoint("BOTTOMRIGHT", -6, 6)
end

local function show()
	local pos = store().pos
	if type(pos) == "table" and type(pos.point) == "string" and type(pos.x) == "number" and type(pos.y) == "number" then
		win:ClearAllPoints()
		win:SetPoint(pos.point, UIParent, pos.rel or pos.point, pos.x, pos.y)
	end
	applyLayout()
	followBottom = true
	win:Show()
end

local function sendChat(text, kind, target)
	local sent
	if C_ChatInfo and C_ChatInfo.SendChatMessage then
		sent = pcall(C_ChatInfo.SendChatMessage, text, kind, nil, target)
	end
	if not sent and SendChatMessage then
		sent = pcall(SendChatMessage, text, kind, nil, target)
	end
	return sent
end

local function rememberMine(id, text)
	if not on() or not CHANNELS[id] then return end
	if isSecret(text) or type(text) ~= "string" or text == "" then return end
	local chat = channelFor(id)
	chat.lines[#chat.lines + 1] = { t = time(), live = true, out = true, echo = true, who = "You", text = text }
	while #chat.lines > MAX_LINES do table.remove(chat.lines, 1) end
	chat.last = time()
	if win:IsShown() and mode == id then
		chat.unread = nil
		followBottom = true
		if paint then paint() end
	end
end

local function addWord()
	local text = edit:GetText() or ""
	text = text:match("^%s*(.-)%s*$") or ""
	if text == "" or isSecret(text) then return end
	local words = wordList()
	local low = text:lower()
	for _, w in ipairs(words) do
		if type(w) == "string" and w:lower() == low then
			edit:SetText("")
			return
		end
	end
	words[#words + 1] = text
	edit:SetText("")
	if mode == "words" and paint then paint() end
end

local function sendCurrent()
	if mode == "words" then addWord() return end
	local text = edit:GetText() or ""
	text = text:match("^%s*(.-)%s*$") or ""
	if text == "" then return end
	-- This click is addon code. The client blocks that send during a fight,
	-- and the call does not always report the failure, so the box used to
	-- clear with nothing showing in chat. Keep the line until combat ends.
	if InCombatLockdown and InCombatLockdown() then
		print("|cff66ccffZyde_Forever|r: that waits until the fight ends. The line is still in the box.")
		return
	end
	if mode ~= "whisper" then
		if not sendChat(text, CHANNELS[mode].chat) then
			print("|cff66ccffZyde_Forever|r: that did not send.")
			return
		end
		rememberMine(mode, text)
		edit:SetText("")
		return
	end
	local chat = selectedChat()
	if not chat then return end
	local who = chat.full or chat.name
	if type(who) ~= "string" or who == "" then return end
	if not sendChat(text, "WHISPER", who) then
		print("|cff66ccffZyde_Forever|r: that whisper did not send.")
		return
	end
	local key, saved = addLine(who, text, true)
	if saved then
		local last = saved.lines[#saved.lines]
		if last and last.text == text then last.echo = true end
		if win:IsShown() and mode == "whisper" and selected == key then
			followBottom = true
			paint()
		end
	end
	edit:SetText("")
end

edit:SetScript("OnEnterPressed", sendCurrent)
send:SetScript("OnClick", sendCurrent)
edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

favBtn:SetScript("OnClick", function()
	local chat = selectedChat()
	if not chat then return end
	chat.fav = not chat.fav and true or nil
	paint()
end)
delBtn:SetScript("OnClick", function()
	if not selected then return end
	store().chats[selected] = nil
	selected = nil
	paint()
end)

local function unstarredWhispers()
	local n = 0
	for _, chat in pairs(store().chats) do
		if type(chat) == "table" and not chat.fav then n = n + 1 end
	end
	return n
end

local function clearUnstarredWhispers()
	local chats = store().chats
	local drop = {}
	for key, chat in pairs(chats) do
		if type(chat) ~= "table" or not chat.fav then drop[#drop + 1] = key end
	end
	for _, key in ipairs(drop) do
		chats[key] = nil
		if selected == key then selected = nil end
	end
	if paint then paint() end
end

StaticPopupDialogs["ZYDEFOREVER_IM_CLEAR"] = {
	text = "Delete every whisper that is not starred?",
	button1 = YES or "Yes",
	button2 = NO or "No",
	OnAccept = function() clearUnstarredWhispers() end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

clearBtn:SetScript("OnClick", function()
	if unstarredWhispers() == 0 then return end
	StaticPopup_Show("ZYDEFOREVER_IM_CLEAR")
end)

local function note(full, text, outgoing)
	local key, chat = addLine(full, text, outgoing)
	if not key then return end
	if outgoing then
		if win:IsShown() and mode == "whisper" and selected == key then
			followBottom = true
			paint()
		end
		return
	end
	-- Kept and marked. The window stays closed until you open it.
	ping("whisper", text, key)
	if win:IsShown() and mode == "whisper" and selected == key then
		chat.unread = nil
		followBottom = true
	else chat.unread = true end
	if win:IsShown() then paint() end
end

local ev = CreateFrame("Frame")
local CHANNEL_EVENT = {
	CHAT_MSG_PARTY = "party", CHAT_MSG_PARTY_LEADER = "party",
	CHAT_MSG_GUILD = "guild", CHAT_MSG_OFFICER = "officer",
}
for _, e in ipairs({
	"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE",
	"CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
	"CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
}) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, text, author)
	if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
		hookChatFrames()
		-- Login and /reload only. A later read of the chat window played the
		-- same guild lines again.
		if event == "PLAYER_LOGIN" then pullGuildHistory() end
		return
	end
	if event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE" then
		if win:IsShown() and paint then paint() end
		return
	end
	if not on() then return end
	author = plain(author)
	if type(author) ~= "string" or author == "" then return end
	if isSecret(text) or type(text) ~= "string" or text == "" then return end
	local channel = CHANNEL_EVENT[event]
	if channel then
		-- Channel notices and city yells are not people talking in guild.
		if not notice(author, text) and (isMe(author) or playerName(shortName(author))) then
			addChannel(channel, author, text)
			local chat = channelFor(channel)
			local last = chat.lines[#chat.lines]
			local list = captured[channel]
			if last and list and not last.mark then
				for i = #list, 1, -1 do
					local old = list[i]
					if old and old.mark and old.text == last.text then
						last.mark = old.mark
						if win:IsShown() and mode == channel and paint then paint() end
						break
					end
				end
			end
		end
		return
	end
	note(author, text, event == "CHAT_MSG_WHISPER_INFORM")
end)

-- Keybindings > Zyde Forever > Open messages.
local keyButton = CreateFrame("Button", "ZydeForeverIMKey", UIParent)
keyButton:SetSize(1, 1)
keyButton:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
keyButton:SetAlpha(0)
keyButton:RegisterForClicks("AnyUp")
keyButton:SetScript("OnClick", function()
	if ns.IM then ns.IM.Command("") end
end)
_G["BINDING_NAME_CLICK ZydeForeverIMKey:LeftButton"] = "Open messages"

ns.OnFeatureChanged(function(key)
	if key == "im" and not on() then win:Hide() end
end)

ns.IM = {
	Command = function(who)
		if not on() then
			print("|cff66ccffZyde_Forever|r: the message window is off. Turn on Messages under Chat in /zyde.")
			return
		end
		who = (who or ""):match("^%s*(.-)%s*$") or ""
		if who ~= "" then
			mode = "whisper"
			local key = chatFor(who, shortName(who))
			if key then
				selected = key
				local chat = store().chats[key]
				if chat then chat.unread = nil end
			end
			show()
			paint()
			edit:SetFocus()
			return
		end
		if win:IsShown() then win:Hide() return end
		local saved = store().mode
		if saved == "officer" and not officerAllowed() then saved = "guild" end
		if saved == "whisper" or saved == "words" or CHANNELS[saved] then mode = saved end
		show()
		paint()
	end,
}
