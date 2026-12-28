-- Zyde_Forever: warlock care, the warlock's side of hunter ammo and pet care.
--   Soul shards (option soulShards)
--     * How many you carry, as an extra line in the XP readout (yellow below warning, red at 0).
--     * A reminder away from town and an alert when leaving a resting area low.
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
	if n == 0 then r, g, b = 1, 0.25, 0.2 elseif n < W.GetWarn() then r, g, b = 1, 0.82, 0 end
	return "Shards " .. n, r, g, b
end

-- Share the group check between the reminder and the XP tooltip.
local checked, recipient, expires, suggestion = -10
-- Prefer an assigned healer first, then a Priest when roles are tied or unknown.
local rezPriority = { PRIEST = 2, PALADIN = 1, SHAMAN = 1 }
function W.SoulstoneStatus()
	local now = GetTime()
	if now - checked < 2 then return recipient, expires, suggestion end
	checked, recipient, expires, suggestion = now, nil, nil, nil
	local raid = IsInRaid and IsInRaid()
	local best = 0
	for i = raid and 1 or 0, raid and 40 or 4 do
		local unit = i == 0 and "player" or (raid and "raid" or "party") .. i
		if plain(UnitExists(unit)) then
			local name = plain(safe(UnitName, unit))
			local aura = plain(safe(C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName, unit, "Soulstone Resurrection", "HELPFUL"))
			if aura then
				recipient, expires, suggestion = name or "Group member", plain(aura.expirationTime), nil
				break
			end
			if name and ns.F("stoneGuide") and plain(safe(UnitIsConnected, unit))
				and plain(safe(UnitIsDeadOrGhost, unit)) == false then
				local _, class = safe(UnitClass, unit)
				local priority = rezPriority[plain(class)]
				if priority then
					local score = priority + (plain(safe(UnitGroupRolesAssigned, unit)) == "HEALER" and 2 or 0)
					if score > best then best, suggestion = score, name end
				end
			end
		end
	end
	return recipient, expires, suggestion
end

function W.GetGoal() return db().shardGoal or 3 end
function W.SetGoal(n)
	db().shardGoal = n
	if ns.UpdateXP then ns.UpdateXP() end
end

function W.Tooltip(tt)
	tt:AddLine("Soul Shards", 0.78, 0.6, 1)
	tt:AddDoubleLine("In your bags", W.Shards(), 1, 1, 1, 1, 1, 1)
	local family = plain(safe((C_Item and C_Item.GetItemFamily) or GetItemFamily, SOUL_SHARD))
	if family and family ~= 0 and C_Container then
		local free, capacity = 0, 0
		for bag = 1, NUM_BAG_SLOTS or 4 do
			local open, kind = safe(C_Container.GetContainerNumFreeSlots, bag)
			if plain(kind) == family and plain(open) then
				free = free + open
				capacity = capacity + (plain(safe(C_Container.GetContainerNumSlots, bag)) or 0)
			end
		end
		if capacity > 0 then tt:AddDoubleLine("Soul bag slots", ("%d/%d used"):format(capacity - free, capacity)) end
	end
	local extra = W.Shards() - W.GetGoal()
	tt:AddDoubleLine("Shard goal", W.GetGoal() .. (extra > 0 and (" (%d extra)"):format(extra) or ""))
	local function row(label, has)
		tt:AddDoubleLine(label, has and "yes" or "none", 1, 1, 1, has and 0.4 or 1, has and 1 or 0.4, 0.4)
	end
	if ns.knownRank(CREATE_HEALTHSTONE) then row("Healthstone", healthstone()) end
	if W.knowsSoulstone and W.knowsSoulstone() then
		row("Soulstone", bagItem("soulstone"))
		if ns.F("stoneGuide") and IsInGroup() then
			local who, expiry, pick = W.SoulstoneStatus()
			if who then
				local left = expiry and expiry - GetTime()
				tt:AddDoubleLine("Soulstone on", who .. (left and left > 0 and (" (%dm)"):format(math.ceil(left / 60)) or ""))
			elseif pick then tt:AddDoubleLine("Suggested target", pick) end
		end
	end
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
		print(P .. ("low shard warning below %d. Use /zyde shardwarn <number> to change it (0 turns it off)")
			:format(W.GetWarn()))
		return
	end
	db().shardWarn = n
	readoutSoon()
	if quiet then return end
	print(P .. (n > 0 and ("will warn below %d Soul Shards outside resting areas"):format(n) or "low shard warning off (empty reminder remains)"))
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
-- Demon training
---------------------------------------------------------------------------
-- A demon's spellbook is only available while it's summoned. Remember the
-- highest observed rank per character. Never infer a rank from a missing book.
local schools = {
	Imp = { "Firebolt", "Blood Pact", "Fire Shield", "Phase Shift" },
	Voidwalker = { "Torment", "Sacrifice", "Consume Shadows", "Suffering" },
	Succubus = { "Lash of Pain", "Soothing Kiss", "Seduction", "Lesser Invisibility" },
	Felhunter = { "Devour Magic", "Tainted Blood", "Spell Lock", "Paranoia" },
}
local familyFor = {}
for family, names in pairs(schools) do
	for _, name in ipairs(names) do familyFor[name] = family end
end

local function recordedBooks()
	local books = db().demonRanks
	return books and books[me()]
end

local checklist = {}
local function refreshChecklist()
	local books = recordedBooks()
	for family, label in pairs(checklist) do
		if books and books[family] then
			label:SetText("|cff66ff88Scanned|r")
		elseif ns.F("grimoires") then
			label:SetText("|cffffcc33Summon|r")
		else
			label:SetText("|cffaaaaaaTracking off|r")
		end
	end
end

function W.AddDemonChecklist(host, x, y, width)
	for i = #DEMONS, 1, -1 do
		local family = DEMONS[i][2]
		local name = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		name:SetPoint("TOPLEFT", x, y - 4)
		name:SetText(family)
		local status = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		status:SetPoint("TOPRIGHT", host, "TOPLEFT", x + width, y - 4)
		checklist[family] = status
		y = y - 17
	end
	refreshChecklist()
	return y
end

local function scanDemon()
	if not ns.F("grimoires") or not demonOut() then return end
	local family = plain(safe(UnitCreatureFamily, "pet"))
	if not schools[family] then return end
	local api = C_SpellBook
	local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
	local modern = bank and api and api.HasPetSpells and api.GetSpellBookItemName
	local count = plain(safe(modern and api.HasPetSpells or HasPetSpells))
	if type(count) ~= "number" or count < 1 then return end
	local ranks, matched = {}, false
	for i = 1, count do
		local name, sub = safe(modern or GetSpellBookItemName, i, modern and bank or (BOOKTYPE_PET or "pet"))
		name, sub = plain(name), plain(sub)
		if not name or name == "" then return end -- incomplete spellbook
		if familyFor[name] == family then
			matched = true
			if modern and (not sub or sub == "") then
				local info = plain(safe(api.GetSpellBookItemInfo, i, bank))
				if info then sub = plain(safe(C_Spell and C_Spell.GetSpellSubtext, info.spellID)) end
			end
			local rank = tonumber(type(sub) == "string" and sub:match("Rank%s+(%d+)") or "")
			ranks[name] = math.max(ranks[name] or 0, rank or 0)
		end
	end
	if not matched then return end
	local d, key = db(), me()
	d.demonRanks = d.demonRanks or {}
	d.demonRanks[key] = d.demonRanks[key] or {}
	local known = d.demonRanks[key][family] or {}
	for name, rank in pairs(ranks) do known[name] = math.max(known[name] or 0, rank) end
	d.demonRanks[key][family] = known
	refreshChecklist()
end

-- A higher book in the bags covers lower ranks even before the demon learns it.
local function carriedRanks()
	local ranks = {}
	for _, info in ipairs(ns.Bags.items()) do
		local link = plain(info.hyperlink)
		if type(link) == "string" then
			local name, rank = link:match("%[Grimoire of (.-) %(Rank (%d+)%)%]")
			if name then ranks[name] = math.max(ranks[name] or 0, tonumber(rank)) end
		end
	end
	return ranks
end

local function offerInfo(index)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local info = C_MerchantFrame.GetItemInfo(index)
		if info then return info.price, info.numAvailable, info.isUsable, info.hasExtendedCost end
	elseif GetMerchantItemInfo then
		local _, _, price, _, stock, _, usable, extended = GetMerchantItemInfo(index)
		return price, stock, usable, extended
	end
end

-- Compare the whole trainer list, even when the next rank is on another page.
-- Don't recommend a lower rank while higher books are still loading.
local waitingForBooks = false
local function bestOffers(count)
	local best, pending, missingLink = {}, {}, false
	local level, money = UnitLevel("player"), GetMoney()
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	waitingForBooks = false
	for i = 1, count do
		local link = plain(safe(GetMerchantItemLink, i))
		if not link then
			missingLink, waitingForBooks = true, true
		else
			local spell = link:match("%[Grimoire of (.-)%]")
			if spell then
				local name, rank = spell:match("^(.-) %(Rank (%d+)%)$")
				name, rank = name or spell, tonumber(rank) or 1
				local price, stock, usable, extended = offerInfo(i)
				local _, _, _, _, required = safe(getInfo, link)
				if not price or not required then
					pending[name] = math.max(pending[name] or 0, rank)
					waitingForBooks = true
				elseif required <= level and price <= money and stock ~= 0 and usable ~= false and not extended
					and (not best[name] or rank > best[name].rank) then
					best[name] = { rank = rank, index = i }
				end
			end
		end
	end
	if missingLink then return {} end
	for name, rank in pairs(pending) do
		if best[name] and rank > best[name].rank then best[name] = nil end
	end
	return best
end

local function grimoireStatus(spell, id, carried, best, index)
	local name, rank = spell:match("^(.-) %(Rank (%d+)%)$")
	local family = familyFor[name or spell]
	if not family then return end
	local character = recordedBooks()
	local known = character and character[family]
	local learned = known and known[name or spell]
	if learned and (not rank or rank == "1" or learned >= tonumber(rank)) then
		return "|cffbbbbbbKnown|r", family .. " already knows this ability or a higher rank."
	end
	if id and itemCount(id) > 0 then return "|cff66ccffBag|r", "Already in your bags for your " .. family .. "." end
	if rank and carried[name] and carried[name] > tonumber(rank) then
		return "|cffbbbbbbSkip|r", ("You already carry %s (Rank %d)."):format(name, carried[name])
	end
	if not known then return "|cffffcc33?|r", "Summon your " .. family .. " to check this book." end
	if learned == 0 then return "|cffffcc33?|r", family .. " knows this ability, but the rank is unavailable." end
	local pick = best[name or spell]
	if pick and pick.index == index then
		return "|cff66ff88Buy|r", "Highest unlearned rank you can use and afford for your " .. family .. "."
	end
	if pick and rank and pick.rank > tonumber(rank) then
		local page = math.ceil(pick.index / (MERCHANT_ITEMS_PER_PAGE or 10))
		return "|cffbbbbbbSkip|r", ("Buy %s (Rank %d) on page %d instead."):format(name, pick.rank, page)
	end
	return "|cffbbbbbbNew|r", family .. " has not learned this rank. Check the level requirement and price."
end

-- Merchant buttons are reused for every page and for buyback.
local badges = {}
local function updateBooks(buyback)
	local show = not buyback and MerchantFrame and MerchantFrame:IsShown() and MerchantFrame.selectedTab ~= 2 and ns.F("grimoires")
	if not show and not next(badges) then return end
	local perPage = MERCHANT_ITEMS_PER_PAGE or 10
	local count = show and GetMerchantNumItems() or 0
	local carried, best
	for i = 1, perPage do
		local button = _G["MerchantItem" .. i .. "ItemButton"]
		local badge = badges[i]
		if badge then badge:Hide() badge.note = nil end
		if show and button then
			local index = ((MerchantFrame.page or 1) - 1) * perPage + i
			local link = index <= count and plain(safe(GetMerchantItemLink, index))
			if index <= count and not link then waitingForBooks = true end
			local title = link and link:match("%[(.-)%]")
			local spell = title and title:match("^Grimoire of (.+)")
			local label, note
			if spell then
				carried = carried or carriedRanks()
				best = best or bestOffers(count)
				label, note = grimoireStatus(spell, tonumber(link:match("item:(%d+)")), carried, best, index)
			end
			if label then
				if not badge then
					badge = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
					badge:SetPoint("BOTTOM", button, "BOTTOM", 0, 2)
					badges[i] = badge
					button:HookScript("OnEnter", function(self)
						if badge.note and GameTooltip:IsOwned(self) then
							GameTooltip:AddLine(badge.note, 1, 0.82, 0, true)
							GameTooltip:Show()
						end
					end)
				end
				badge.note = note
				badge:SetText(label)
				badge:Show()
			end
		end
	end
end

local hooked, pendingBooks
local function bookEvent(_, event)
	if event == "GET_ITEM_INFO_RECEIVED" and not waitingForBooks then return end
	if not ns.F("grimoires") then
		if not event then updateBooks() end
		return
	end
	if (event == "MERCHANT_SHOW" or not event) and not hooked and MerchantFrame_UpdateMerchantInfo then
		hooksecurefunc("MerchantFrame_UpdateMerchantInfo", function() updateBooks() end)
		if MerchantFrame_UpdateBuybackInfo then hooksecurefunc("MerchantFrame_UpdateBuybackInfo", function() updateBooks(true) end) end
		hooked = true
	end
	if event == "GET_ITEM_INFO_RECEIVED" then
		waitingForBooks = false
		if not MerchantFrame or not MerchantFrame:IsShown() then return end
		C_Timer.After(0, function() updateBooks() end)
		return
	end
	if event == "MERCHANT_UPDATE" or event == "BAG_UPDATE_DELAYED" or event == "PLAYER_MONEY" then
		if MerchantFrame and MerchantFrame:IsShown() then updateBooks() end
		return
	end
	if pendingBooks then return end
	pendingBooks = true
	C_Timer.After(0.25, function()
		pendingBooks = false
		scanDemon()
		updateBooks()
	end)
end
local trainer = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "PET_SPELLS_CHANGED", "MERCHANT_SHOW", "MERCHANT_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "GET_ITEM_INFO_RECEIVED" }) do
	pcall(trainer.RegisterEvent, trainer, event)
end
trainer:RegisterUnitEvent("UNIT_PET", "player")
trainer:SetScript("OnEvent", bookEvent)
ns.OnFeatureChanged(function(key)
	if key == "grimoires" then
		refreshChecklist()
		bookEvent()
	end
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
			"PLAYER_UPDATE_RESTING", "GROUP_ROSTER_UPDATE" }) do
			pcall(ev.RegisterEvent, ev, e)
		end
		pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")
		pcall(ev.RegisterUnitEvent, ev, "UNIT_PET", "player")
		wasResting = plain(IsResting()) and true or false
	elseif event == "GROUP_ROSTER_UPDATE" then
		checked = -10
		return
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
	if key == "stoneGuide" then checked = -10 end
	if key == "soulShards" or key == "demonCare" then refreshSoon() end
end)
