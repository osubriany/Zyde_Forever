-- Zyde_Forever: all your bags in one window, sorted into sections.
--   Opens instead of the game's bags (B, the bag buttons, vendors, mail...).
--   General: Perma (never delete), Quest, Junk, Keys, Other.
--   Gear: weapons, armor, bags, ammo. Consumables: food & drink, potions,
--   bandages, scrolls, other. Profession: trade goods by type, reagents, recipes.
--   Items are real bag slots: right-click uses or sells, and with mail or the
--   auction house open it attaches or lists the item. Drag moves, shift-click
--   links. While you drag an item, or the split-stack box is open, one empty
--   slot appears at the bottom left under a New Item header, so the drop or
--   the split has somewhere to land. The title counts free slots (reagent bag, quiver... apart, in gray).
--   Alt-click an item to put it in Perma (or take it out). Double-click a heading to fold it.
--   The title shows used/total (orange at 5 or fewer free, red and FULL when full).
--   Buttons: Restack (joins part stacks, and moves an item into the reagent
--   bag, quiver, or other special bag that takes it when that bag has room),
--   Sell junk (at a vendor; junk also sells by itself there, see
--   "Sell junk at vendors" in /zyde).
--   At a banker the bank gets the same sorted window. A right-click moves an
--   item from your bags into that bank, or from the bank back into your bags.
--   A row of bank bags lets you buy the next slot and swap bags.
--   Away from a banker, Bank (or /zyde bank) opens that window from the last
--   visit. You can look, not move things. Your bags stay open.
-- Off while Baganator is loaded.
--
-- The item buttons are the game's own bag slot buttons. Their bag is their
-- parent's ID, so each bag has a holder frame with that ID. The layout only
-- changes out of combat; in a fight the slots just repaint.

local ADDON, ns = ...

local function on() return ns.F("bagWindow") end
local function db() ZydeForeverDB = ZydeForeverDB or {} return ZydeForeverDB end

local S, GAP, COLS, PAD = 37, 4, 10, 10
local LABEL_H, HEAD_H, GROUP_GAP = 14, 22, 12
local INNER_W = COLS * (S + GAP) - GAP
local P = "|cff66ccffZyde_Forever|r: "

-- Your bags: the backpack, the four bags, Forever's reagent (profession) bag,
-- and the keyring. On this client the keyring is bag -1 (the old bank number).
-- The bank itself is the bags after yours, read while you're at a banker.
local LAST_BAG = NUM_BAG_SLOTS or 4
local REAGENT_BAG = (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or REAGENTBAG_CONTAINER or 5
local KEYRING = (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or KEYRING_CONTAINER
local BANK_NAMED = Enum and Enum.BagIndex and Enum.BagIndex.Bank
local BANK_MAIN
if type(BANK_NAMED) == "number" and BANK_NAMED ~= KEYRING then
	BANK_MAIN = BANK_NAMED
elseif type(BANK_CONTAINER) == "number" and BANK_CONTAINER ~= KEYRING then
	BANK_MAIN = BANK_CONTAINER
elseif KEYRING == nil then
	BANK_MAIN = -1
end
local toInv = (C_Container and C_Container.ContainerIDToInventoryID) or ContainerIDToInventoryID
local function invSlot(bag)
	if not toInv then return nil end
	local ok, slot = pcall(toInv, bag)
	return ok and type(slot) == "number" and slot or nil
end
local HAS_REAGENT = REAGENT_BAG > LAST_BAG and invSlot(REAGENT_BAG) ~= nil
local canEnterReagentBag
local function numSlots(bag)
	local n = ns.safe(C_Container.GetContainerNumSlots, bag)
	if ns.isSecret(n) or type(n) ~= "number" then return 0 end
	return n
end
local function keyringId()
	if type(KEYRING) == "number" then return KEYRING end
	-- A classic keyring, when the client still has one and didn't name it.
	if BANK_MAIN ~= -2 and numSlots(-2) > 0 then return -2 end
end
local function isKeyring(id) return type(id) == "number" and id == keyringId() end
local function isEquippedBag(id)
	return type(id) == "number" and ((id >= 0 and id <= LAST_BAG) or (HAS_REAGENT and id == REAGENT_BAG))
end
local function myBags()
	local list = {}
	for bag = 0, LAST_BAG do list[#list + 1] = bag end
	if HAS_REAGENT then list[#list + 1] = REAGENT_BAG end
	local key = keyringId()
	if key and not isEquippedBag(key) and key ~= REAGENT_BAG then list[#list + 1] = key end
	return list
end
-- The bags this window draws. Vendor advice scans 0..NUM_BAG_SLOTS only;
-- the reagent bag and the keyring sit outside that range.
function ns.PlayerBagIds()
	return myBags()
end
local function isMine(id) return isEquippedBag(id) or isKeyring(id) end
-- The bank, while you're at a banker: its main slots (when it has its own bag)
-- and its bags or tabs, which have the numbers after yours. The keyring is
-- never one of them. Only bags that currently have slots count.
local function bankBags()
	local list = {}
	local key = keyringId()
	if BANK_MAIN and BANK_MAIN ~= key and numSlots(BANK_MAIN) > 0 then list[#list + 1] = BANK_MAIN end
	for bag = LAST_BAG + 1, LAST_BAG + 14 do
		if bag ~= key and not (HAS_REAGENT and bag == REAGENT_BAG) and numSlots(bag) > 0 then
			list[#list + 1] = bag
		end
	end
	return list
end

---------------------------------------------------------------------------
-- Perma: things you never want to delete.
---------------------------------------------------------------------------
local DEFAULT_PERMA = {
	[6948] = true,  -- Hearthstone
	[9149] = true,  -- Philosopher's Stone
	[211527] = true, -- Cozy Sleeping Bag
	[2901] = true,  -- Mining Pick
	[7005] = true,  -- Skinning Knife
	[5956] = true,  -- Blacksmith Hammer
	[6256] = true,  -- Fishing Pole
	[6219] = true,  -- Arclight Spanner
	[4471] = true,  -- Flint and Tinder
	[5060] = true,  -- Thieves' Tools
	[6218] = true, [6339] = true, [11130] = true, [11145] = true, [16207] = true, -- Runed rods
}
local function permaDB() db().bagPerma = db().bagPerma or {} return db().bagPerma end
function ns.IsPerma(id)
	if not id then return false end
	local v = permaDB()[id]
	if v ~= nil then return v end
	return DEFAULT_PERMA[id] or false
end
local function togglePerma(id)
	permaDB()[id] = not ns.IsPerma(id)
end

-- Bag order marks. Alt+right-click cycles them. The border is the level the
-- player picked, not quality or gear score. Stored numbers stay put:
-- 1 was Keep (lowest), 2 was Useful, 3 was Important, 4 was the sell mark.
-- 5 is the new top. Alt+right-click follows the key at the top of the bag,
-- left to right, for the marks you pick: red, blue, yellow, low, orange,
-- white, lime, then sell. Set, Quest, and Start are automatic. They are not
-- in this cycle. Stored mark numbers 1-5 stay put; the three new colors are 6-8.
-- Bag order shows the whole window in that color order, then set, other,
-- quest, start, sell, keys, one empty slot with the free-slot count, and
-- reagents last. Empty reagent slots are one slot with that count.
-- A set item takes no color mark.
-- Teal is the old black sell border. Not as important stays its own purple.
local MARKS = {
	{ name = "Not as important", r = 0.64, g = 0.22, b = 0.95, cycle = 4, sort = 4 },
	{ name = "Kinda important", r = 1, g = 0.86, b = 0.08, cycle = 3, sort = 3 },
	{ name = "Important", r = 0.22, g = 0.45, b = 1, cycle = 2, sort = 2 },
	{ name = "Sell", r = 0.2, g = 0.9, b = 0.95, cycle = 8, sort = 8, sell = true },
	{ name = "Super important", r = 0.95, g = 0.08, b = 0.08, cycle = 1, sort = 1 },
	{ name = "Orange", r = 1, g = 0.5, b = 0.1, cycle = 5, sort = 5 },
	{ name = "White", r = 0.95, g = 0.95, b = 0.95, cycle = 6, sort = 6 },
	{ name = "Lime", r = 0.55, g = 1, b = 0.2, cycle = 7, sort = 7 },
}
local function markDB() db().bagMark = db().bagMark or {} return db().bagMark end
function ns.BagMark(id)
	if not id or ns.isSecret(id) then return nil end
	local n = markDB()[id]
	if type(n) ~= "number" or n < 1 or n > #MARKS then return nil end
	return n
end
local function cycleMark(id)
	local n = ns.BagMark(id)
	local cur = n and MARKS[n] and MARKS[n].cycle or 0
	local nxt, best
	for i, m in ipairs(MARKS) do
		if m.cycle > cur and (not best or m.cycle < best) then
			nxt, best = i, m.cycle
		end
	end
	markDB()[id] = nxt
end
local function markName(id)
	local n = ns.BagMark(id)
	return n and MARKS[n].name or "unmarked"
end
local function addMarkTip(id)
	GameTooltip:AddLine("Alt+right-click: " .. markName(id), 0.6, 0.8, 1)
	local n = ns.BagMark(id)
	local m = n and MARKS[n]
	if m and m.sell then
		GameTooltip:AddLine("Sold at vendors until you clear this mark.", 0.85, 0.85, 0.85, true)
	end
end
local function bagOrderOn() return ns.F and ns.F("bagOrder") end

-- One table: this file is already at Lua's 200-local limit.
local bagColor = {}
do
	bagColor.short = {
		["Super important"] = "Red",
		["Important"] = "Blue",
		["Kinda important"] = "Yellow",
		["Not as important"] = "Low",
		["Orange"] = "Orange",
		["White"] = "White",
		["Lime"] = "Lime",
	}

	-- Which bag-order section a slot belongs to. Empty slots are their own
	-- section, except keyring empties, which stay with Keys.
	function bagColor.soulbound(bag, slot, info)
		local bound = info and info.isBound
		if not ns.isSecret(bound) and bound ~= nil then return bound and true or false end
		if C_Item and C_Item.IsBound and ItemLocation and ItemLocation.CreateFromBagAndSlot then
			local ok, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
			if ok and loc then
				local ok2, v = pcall(C_Item.IsBound, loc)
				if ok2 and not ns.isSecret(v) then return v and true or false end
			end
		end
		return false
	end

	function bagColor.slotGroup(bag, slot, info)
		if isKeyring(bag) then return "Keys", 0.75, 0.75, 0.75 end
		local filled = info and not ns.isSecret(info) and info.itemID and not ns.isSecret(info.itemID)
		if not filled then
			-- Empty reagent-bag slots stay with the reagents.
			if HAS_REAGENT and bag == REAGENT_BAG then return "Reagents", 0.45, 0.78, 0.42 end
			return "Empty", 0.55, 0.55, 0.55
		end
		if ns.BagSlotInEquipSet and ns.BagSlotInEquipSet(bag, slot) then
			local group = ns.BagSlotEquipGroup and ns.BagSlotEquipGroup(bag, slot) or "Set"
			local r, g, b = 0.15, 0.9, 0.2
			if ns.EquipSetColor then r, g, b = ns.EquipSetColor(group) end
			return group, r, g, b
		end
		local mark = ns.BagMark(info.itemID)
		local def = mark and MARKS[mark]
		if def and def.sell then return "Sell", def.r, def.g, def.b end
		if def then return bagColor.short[def.name] or def.name, def.r, def.g, def.b end
		-- Reagents stay together until a color mark moves them.
		if (HAS_REAGENT and bag == REAGENT_BAG) or (bagColor.isReagent and bagColor.isReagent(info)) then
			return "Reagents", 0.45, 0.78, 0.42
		end
		local scrap = (ns.Scrap and ns.Scrap.Rank and ns.Scrap.Rank(bag, slot)) or (ns.IsMarkedJunk and ns.IsMarkedJunk(info.itemID))
		local quest = ns.BagQuestKind and ns.BagQuestKind(bag, slot)
		if scrap and quest ~= "have" and quest ~= "light" then
			local c = ns.BagQuestColors and ns.BagQuestColors.discard
			return "Sell", c and c[1] or 0.2, c and c[2] or 0.9, c and c[3] or 0.95
		end
		if quest == "have" then
			local c = ns.BagQuestColors and ns.BagQuestColors.have
			return "Quest", c and c[1] or 1, c and c[2] or 0.35, c and c[3] or 0.6
		end
		if quest == "light" then
			local c = ns.BagQuestColors and ns.BagQuestColors.light
			return "Start", c and c[1] or 0.84, c and c[2] or 0.74, c and c[3] or 1
		end
		if bagColor.soulbound(bag, slot, info) then return "Soulbound", 0.95, 0.82, 0.45 end
		return "Not soulbound", 0.85, 0.85, 0.85
	end

	function bagColor.sectionOrder()
		local ranks = {}
		for i = 1, #MARKS do
			if not MARKS[i].sell then ranks[#ranks + 1] = i end
		end
		table.sort(ranks, function(a, b) return MARKS[a].sort < MARKS[b].sort end)
		local order = {}
		for _, i in ipairs(ranks) do
			order[#order + 1] = bagColor.short[MARKS[i].name] or MARKS[i].name
		end
		local sets = ns.EquipSetSectionKeys and ns.EquipSetSectionKeys() or { "Set" }
		for _, key in ipairs(sets) do order[#order + 1] = key end
		order[#order + 1] = "Soulbound"
		order[#order + 1] = "Not soulbound"
		order[#order + 1] = "Quest"
		order[#order + 1] = "Start"
		order[#order + 1] = "Sell"
		order[#order + 1] = "Keys"
		order[#order + 1] = "Empty"
		order[#order + 1] = "Reagents"
		return order
	end

	function bagColor.sectionTint(name)
		for _, m in ipairs(MARKS) do
			if (bagColor.short[m.name] or m.name) == name then return m.r, m.g, m.b end
		end
		if name == "Set" or name == "Multiple Sets" or (type(name) == "string" and name:sub(1, 6) == "equip:") then
			if ns.EquipSetColor then return ns.EquipSetColor(name) end
			return 0.15, 0.9, 0.2
		end
		if name == "Quest" then
			local c = ns.BagQuestColors and ns.BagQuestColors.have
			return c and c[1] or 1, c and c[2] or 0.35, c and c[3] or 0.6
		end
		if name == "Start" then
			local c = ns.BagQuestColors and ns.BagQuestColors.light
			return c and c[1] or 0.84, c and c[2] or 0.74, c and c[3] or 1
		end
		if name == "Sell" then
			local c = ns.BagQuestColors and ns.BagQuestColors.discard
			return c and c[1] or 0.2, c and c[2] or 0.9, c and c[3] or 0.95
		end
		if name == "Soulbound" then return 0.95, 0.82, 0.45 end
		if name == "Not soulbound" then return 0.85, 0.85, 0.85 end
		if name == "Reagents" then return 0.45, 0.78, 0.42 end
		if name == "Keys" then return 0.75, 0.75, 0.75 end
		if name == "Empty" then return 0.55, 0.55, 0.55 end
		return 0.85, 0.85, 0.85
	end

	function bagColor.sectionLabel(name)
		if type(name) == "string" and name:sub(1, 6) == "equip:" then return name:sub(7) end
		return name
	end

	function bagColor.setTip(bag, slot)
		local key = ns.BagSlotEquipGroup and ns.BagSlotEquipGroup(bag, slot)
		local label = "Equipment set"
		if key == "Multiple Sets" then
			label = "Multiple Sets"
		elseif type(key) == "string" and key:sub(1, 6) == "equip:" then
			label = "Set: " .. key:sub(7)
		end
		local r, g, b = 0.15, 0.9, 0.2
		if ns.EquipSetColor then r, g, b = ns.EquipSetColor(key or "Set") end
		GameTooltip:AddLine(label .. ". The green border stays.", r, g, b)
	end

	function bagColor.slotKey(bag, slot) return bag .. ":" .. slot end

	function bagColor.altHeld()
		local down = IsAltKeyDown and IsAltKeyDown()
		if ns.isSecret(down) then return false end
		return down and true or false
	end

	function bagColor.innerForCols(cols)
		return cols * (S + GAP) - GAP
	end

	function bagColor.maxCols()
		local sw = UIParent:GetWidth()
		if ns.isSecret(sw) or type(sw) ~= "number" then sw = 1280 end
		local cols = math.floor((sw - PAD * 2 - 16 + GAP) / (S + GAP))
		if cols < COLS then cols = COLS end
		return cols
	end
end

-- Junk you marked yourself, any quality: sorted under Junk and sold at
-- vendors like grays. Marking something junk takes it out of Perma.
local function junkDB() db().bagJunk = db().bagJunk or {} return db().bagJunk end
function ns.IsMarkedJunk(id) return id ~= nil and junkDB()[id] == true end
local function setJunk(id, on)
	junkDB()[id] = on and true or nil
	if on and ns.IsPerma(id) then permaDB()[id] = false end
end
-- Not a new file-level local. The scrap popup lists these, and nothing else.
ns.SetMarkedJunk = setJunk
function ns.MarkedJunkIDs()
	local ids = {}
	for id, on in pairs(junkDB()) do
		if on == true and not ns.isSecret(id) then ids[#ids + 1] = id end
	end
	table.sort(ids)
	return ids
end

---------------------------------------------------------------------------
-- Which section and group an item goes in.
---------------------------------------------------------------------------
-- Upgrades comes first: gear that beats what you wear (the green arrow).
local SECTIONS = { "Upgrades", "Recent", "General", "Gear", "Consumables", "Profession" }
local ORDER = {
	Upgrades = { "Weapons", "Armor" },
	Recent = { "Recent" },
	General = { "Perma", "Quest", "Junk", "Keys", "Other" },
	Gear = { "Weapons", "Armor", "Bags", "Ammo" },
	Consumables = { "Food & drink", "Potions", "Bandages", "Scrolls", "Other" },
	Profession = {}, -- the game's trade goods types, then Reagents, Recipes
}

local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local getSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell

-- Crafting reagents, and anything the reagent bag will take. A color mark
-- still moves the item out of this section.
function bagColor.isReagent(info)
	local id = info and info.itemID
	if ns.isSecret(id) or type(id) ~= "number" then return false end
	local classID = select(6, ns.safe(getInstant, id))
	if classID == 5 then return true end
	return canEnterReagentBag and canEnterReagentBag(id) == true
end

local function nameOf(info)
	local link = info and info.hyperlink
	-- A secret link cannot be matched. Restack reads every slot's name, and
	-- that match used to stop the whole restack.
	if ns.isSecret(link) or type(link) ~= "string" then return "" end
	return link:match("%[(.-)%]") or ""
end

-- Bag order shows every empty bag slot as one tile, and every empty reagent
-- slot as one tile. The number on the tile is how many of those slots are free.
-- The tile is still a real empty slot, so a drop or a split has somewhere to land.
function bagColor.collapseEmpties(groups)
	local empty = groups.Empty
	if empty and empty.list then
		local kept, n = nil, 0
		for _, e in ipairs(empty.list) do
			if not e.filled then
				n = n + 1
				if not kept or (e.ordinary and not kept.ordinary) then kept = e end
			end
		end
		if kept then
			kept.emptyCount = n
			empty.list = { kept }
			empty.emptyCount = n
		else
			groups.Empty = nil
		end
	end
	local reagents = groups.Reagents
	if reagents and reagents.list then
		local filled, kept, n = {}, nil, 0
		for _, e in ipairs(reagents.list) do
			if e.filled then
				filled[#filled + 1] = e
			else
				n = n + 1
				if not kept then kept = e end
			end
		end
		if kept then
			kept.emptyCount = n
			kept.ordinary = false
			filled[#filled + 1] = kept
		end
		reagents.list = filled
		if #filled == 0 then groups.Reagents = nil end
	end
end

-- Filled slots A to Z. Empty slots stay after them, in bag order.
function bagColor.sortGroup(list)
	table.sort(list, function(a, b)
		if a.filled ~= b.filled then return a.filled end
		local an = a.filled and nameOf(a.info):lower() or ""
		local bn = b.filled and nameOf(b.info):lower() or ""
		if an ~= bn then return an < bn end
		local aid = a.filled and a.info.itemID or 0
		local bid = b.filled and b.info.itemID or 0
		if ns.isSecret(aid) then aid = 0 end
		if ns.isSecret(bid) then bid = 0 end
		if aid ~= bid then return aid < bid end
		if a.bag ~= b.bag then return a.bag < b.bag end
		return a.slot < b.slot
	end)
end

local function categorize(info)
	local id = info.itemID
	if ns.IsPerma(id) then return "General", "Perma" end
	if ns.IsMarkedJunk(id) then return "General", "Junk" end
	local _, _, subType, equipLoc, _, classID, subID = ns.safe(getInstant, id)
	if classID == 12 then return "General", "Quest" end
	local q = C_Container.GetContainerItemQuestInfo and ns.safe(C_Container.GetContainerItemQuestInfo, info.bag, info.slot)
	if type(q) == "table" and (q.isQuestItem or q.questID) then return "General", "Quest" end
	if info.quality == 0 then return "General", "Junk" end
	if classID == 13 then return "General", "Keys" end
	if classID == 2 then return "Gear", "Weapons" end
	if classID == 4 and equipLoc and equipLoc ~= "" then return "Gear", "Armor" end
	if classID == 1 or classID == 11 then return "Gear", "Bags" end
	if classID == 6 then return "Gear", "Ammo" end
	if classID == 0 then
		local spell = ns.safe(getSpell, id)
		local s = type(spell) == "string" and not ns.isSecret(spell) and spell:lower() or ""
		local sub = type(subType) == "string" and subType:lower() or ""
		local name = nameOf(info):lower()
		if s:find("food", 1, true) or s:find("drink", 1, true) or s:find("refresh", 1, true) or sub:find("food", 1, true) then
			return "Consumables", "Food & drink"
		end
		if subID == 1 or subID == 2 or subID == 3 or sub:find("potion", 1, true) or sub:find("elixir", 1, true) or sub:find("flask", 1, true) then
			return "Consumables", "Potions"
		end
		if subID == 7 or sub:find("bandage", 1, true) or name:find("bandage", 1, true) then return "Consumables", "Bandages" end
		if sub:find("scroll", 1, true) or name:find("^scroll of") then return "Consumables", "Scrolls" end
		return "Consumables", "Other"
	end
	if classID == 9 then return "Profession", "Recipes" end
	if classID == 5 then return "Profession", "Reagents" end
	if classID == 7 then
		local g = type(subType) == "string" and subType ~= "" and subType or "Trade goods"
		return "Profession", g
	end
	return "General", "Other"
end

-- The blue "new item" glow. The slot buttons never got told, so they showed
-- it after every reload. Here: nothing is new right after login or a reload
-- (see the login clear below); something you pick up later glows until you
-- hover it or close the bags, like the game's own bags.
local NEW_ATLAS = { [2] = "bags-glow-green", [3] = "bags-glow-blue", [4] = "bags-glow-purple", [5] = "bags-glow-orange" }
local function setNew(b, isNew, quality)
	if b.BattlepayItemTexture then b.BattlepayItemTexture:Hide() end
	local tex = b.NewItemTexture
	if tex then
		if isNew then
			pcall(tex.SetAtlas, tex, NEW_ATLAS[quality] or "bags-glow-white")
			tex:Show()
		else
			tex:Hide()
		end
	end
	for _, anim in ipairs({ b.flashAnim, b.newitemglowAnim }) do
		if anim then
			if isNew then
				if not anim:IsPlaying() then anim:Play() end
			elseif anim:IsPlaying() then
				anim:Stop()
			end
		end
	end
end

local function isNewItem(bag, slot)
	if not (C_NewItems and C_NewItems.IsNewItem) then return false end
	return ns.safe(C_NewItems.IsNewItem, bag, slot) == true
end

-- A yellow ! on an item that starts a quest you haven't taken yet: click it.
-- Our own texture, so the slot button's own quest marks stay out of the way.
local function setBang(b, show)
	local own = b.IconQuestTexture or _G[(b:GetName() or "") .. "IconQuestTexture"]
	if own then own:Hide() end
	if show and not b.bang then
		b.bang = b:CreateTexture(nil, "OVERLAY", nil, 6)
		b.bang:SetAllPoints()
		b.bang:SetTexture("Interface\\ContainerFrame\\UI-Icon-QuestBang")
	end
	if b.bang then b.bang:SetShown(show and true or false) end
end

-- Retail returns one table. This client also returns the three classic values
-- (isQuestItem, questID, isActive). ns.safe keeps every return.
local function questRecord(bag, slot)
	local fn = C_Container and C_Container.GetContainerItemQuestInfo
	if not fn then return nil end
	local a, b, c = ns.safe(fn, bag, slot)
	if type(a) == "table" then return a end
	if a == nil and b == nil then return nil end
	local id = b
	if type(id) ~= "number" then id = tonumber(id) end
	return { isQuestItem = a and true or false, questID = id, isActive = c and true or false }
end
local BEGINS_QUEST = ITEM_STARTS_QUEST or "This Item Begins a Quest"
local beginsCache = {}
local function textBeginsQuest(text)
	if type(text) ~= "string" or ns.isSecret(text) then return false end
	if text == BEGINS_QUEST then return true end
	return text:lower():find("begins a quest", 1, true) ~= nil
end
local function tooltipBeginsQuest(bag, slot, link)
	if type(link) ~= "string" or ns.isSecret(link) then return false end
	local cached = beginsCache[link]
	if cached ~= nil then return cached end
	local found = false
	local data = C_TooltipInfo and C_TooltipInfo.GetBagItem and ns.safe(C_TooltipInfo.GetBagItem, bag, slot)
	local lines = type(data) == "table" and data.lines
	if type(lines) == "table" then
		for _, line in ipairs(lines) do
			if textBeginsQuest(line.leftText) or textBeginsQuest(line.rightText) then
				found = true
				break
			end
		end
	end
	if not found then
		local tip = _G.ZydeForeverQuestScanTip
		if not tip then
			tip = CreateFrame("GameTooltip", "ZydeForeverQuestScanTip", nil, "GameTooltipTemplate")
			tip:SetOwner(UIParent, "ANCHOR_NONE")
		end
		tip:ClearLines()
		if pcall(tip.SetBagItem, tip, bag, slot) then
			for i = 1, tip:NumLines() or 0 do
				local fs = _G["ZydeForeverQuestScanTipTextLeft" .. i]
				if fs and textBeginsQuest(fs:GetText()) then
					found = true
					break
				end
			end
		end
	end
	beginsCache[link] = found
	return found
end
local function startsQuest(bag, slot)
	local q = questRecord(bag, slot)
	if type(q) == "table" then
		local id = q.questID
		if id and not ns.isSecret(id) and id ~= 0 and not q.isActive then
			-- Done already (some starters stay in your bags): no !.
			local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and ns.safe(C_QuestLog.IsQuestFlaggedCompleted, id)
			return done ~= true
		end
		if q.isActive then return false end
	end
	local info = C_Container.GetContainerItemInfo(bag, slot)
	local link = type(info) == "table" and info.hyperlink
	return tooltipBeginsQuest(bag, slot, link)
end

---------------------------------------------------------------------------
-- Small marks on an item: red tint (can't use it), green arrow (upgrade),
-- gold coin (junk that sells), BoE (could go on the auction house), a
-- red-orange-yellow outline and number (the scrap list's picks, bags full),
-- Open / Lock (a clam or a lockbox), and the required level on gear, in the
-- top right. What the tooltip says is read once per item in a slot and kept
-- until the bags, your level, skills or gear change.
---------------------------------------------------------------------------
local scanCache = {}
-- Item ids whose name was not loaded yet. The auction house fires this for
-- every listing it loads; only an id we asked about is allowed to re-sort.
local waitingIds = {}
local getInfoAny = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local LOCKED_TEXT = LOCKED or "Locked"
local STARTS_TEXT = ITEM_STARTS_QUEST or "This Item Begins a Quest"

local function scan(bag, slot, info)
	local key = bag .. ":" .. slot
	local c = scanCache[key]
	if c and c.link == info.hyperlink then return c end
	c = { link = info.hyperlink }
	local data = C_TooltipInfo and C_TooltipInfo.GetBagItem and ns.safe(C_TooltipInfo.GetBagItem, bag, slot)
	for _, line in ipairs(type(data) == "table" and data.lines or {}) do
		for _, side in ipairs({ { line.leftText, line.leftColor }, { line.rightText, line.rightColor } }) do
			local text, col = side[1], side[2]
			if type(text) == "string" and not ns.isSecret(text) then
				if text == LOCKED_TEXT then c.locked = true end
				if text == STARTS_TEXT then c.starts = true end
				if col and type(col.r) == "number" and not ns.isSecret(col.r)
					and col.r > 0.95 and col.g < 0.2 and col.b < 0.2 then
					c.red = true
				end
			end
		end
	end
	local name, _, _, _, reqLevel, _, _, _, equipLoc, _, sellPrice, classID, subclassID, bindType = ns.safe(getInfoAny, info.hyperlink or info.itemID)
	if type(name) ~= "string" or ns.isSecret(name) then
		-- Not loaded yet. Remember the id so the next info event can re-sort once.
		local id = info.itemID
		if not ns.isSecret(id) and type(id) == "number" then waitingIds[id] = true end
		return c
	end
	c.sells = not ns.isSecret(sellPrice) and type(sellPrice) == "number" and sellPrice > 0 and not info.hasNoValue
	local loc = (not ns.isSecret(equipLoc) and type(equipLoc) == "string") and equipLoc or ""
	c.boe = not ns.isSecret(bindType) and bindType == 2 and loc ~= "" -- still unbound: checked at paint
	-- Weapons and armor. A required level of 1 is every starter piece, so it stays off.
	local req = (not ns.isSecret(reqLevel) and type(reqLevel) == "number") and reqLevel or nil
	local cls = (not ns.isSecret(classID) and type(classID) == "number") and classID or nil
	if req and req > 1 and (cls == 2 or (cls == 4 and loc ~= "")) then c.req = req end
	-- Item level on the icon. Bag borders are the color mark, so the number
	-- carries the item's quality color.
	if cls == 2 or (cls == 4 and loc ~= "") then
		local getLevel = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
		local link = info.hyperlink
		if getLevel and type(link) == "string" and not ns.isSecret(link) then
			local lvl = ns.safe(getLevel, link)
			if not ns.isSecret(lvl) and type(lvl) == "number" and lvl > 1 then c.ilvl = lvl end
		end
		local q = info.quality
		if not ns.isSecret(q) and type(q) == "number" then c.quality = q end
	end
	if loc == "INVTYPE_BAG" and cls == 1 and not ns.isSecret(subclassID) and subclassID == 0 then
		c.bagSize = ns.CarriedBagSize(data)
	else
		c.upgrade = ns.BagItemUpgrade and ns.BagItemUpgrade(bag, slot, info.hyperlink) or nil
	end
	scanCache[key] = c
	return c
end

local function markFont(fs, size)
	if not fs:SetFont("Fonts\\ARIALN.TTF", size, "OUTLINE") then fs:SetFontObject("GameFontNormalSmall") end
end

local function marks(b)
	if b.zMarks then return b.zMarks end
	local m = {}
	m.arrow = b:CreateTexture(nil, "OVERLAY", nil, 5)
	m.arrow:SetSize(14, 14)
	m.arrow:SetPoint("TOPLEFT", 1, -1)
	m.arrow:SetTexture("Interface\\Buttons\\UI-MicroStream-Green")
	m.coin = b:CreateTexture(nil, "OVERLAY", nil, 5)
	m.coin:SetSize(12, 12)
	m.coin:SetPoint("TOPLEFT", 2, -2)
	m.coin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
	-- The vendor advice says "Auction it" (with AHledger): the auctioneer.
	m.ah = b:CreateTexture(nil, "OVERLAY", nil, 5)
	m.ah:SetSize(15, 15)
	m.ah:SetPoint("TOPLEFT", 1, -1)
	m.ah:SetTexture("Interface\\Minimap\\Tracking\\Auctioneer")
	m.boe = b:CreateFontString(nil, "OVERLAY")
	markFont(m.boe, 10)
	m.boe:SetPoint("BOTTOMLEFT", 2, 2)
	m.boe:SetText("BoE")
	m.boe:SetTextColor(0.4, 1, 0.5)
	m.tag = b:CreateFontString(nil, "OVERLAY")
	markFont(m.tag, 10)
	m.tag:SetPoint("TOPRIGHT", -1, -2)
	m.req = b:CreateFontString(nil, "OVERLAY")
	markFont(m.req, 10)
	m.req:SetPoint("TOPRIGHT", -1, -1)
	m.req:SetJustifyH("RIGHT")
	m.scrapNum = b:CreateFontString(nil, "OVERLAY")
	markFont(m.scrapNum, 14)
	m.scrapNum:SetPoint("TOPRIGHT", -2, -1)
	m.scrapEdges = ns.newEdges(b, "OVERLAY", 7)
	ns.placeEdges(m.scrapEdges, b, 0, 1)
	b.zMarks = m
	return m
end

local function iconOf(b)
	return b.icon or b.Icon or _G[(b:GetName() or "") .. "IconTexture"]
end

local function setMarks(b, info)
	local m = marks(b)
	local icon = iconOf(b)
	if not info then
		b.zydeScrapColor = nil
		for _, k in ipairs({ "arrow", "coin", "ah", "boe", "tag", "scrapNum", "req" }) do m[k]:Hide() end
		for _, t in ipairs(m.scrapEdges) do t:Hide() end
		if icon then icon:SetVertexColor(1, 1, 1) end
		return
	end
	local bag, slot = b:GetParent():GetID(), b:GetID()
	local c = scan(bag, slot, info)
	-- Red: something in the tooltip says you can't use it (level, class, skill, already known).
	if icon then
		if c.red and not c.locked then icon:SetVertexColor(1, 0.3, 0.3) else icon:SetVertexColor(1, 1, 1) end
	end
	local bagUpgrade = c.bagSize and bag >= 0 and bag <= LAST_BAG and ns.IsBagUpgrade(c.bagSize)
	m.arrow:SetShown(not c.red and (c.upgrade ~= nil or bagUpgrade == true))
	-- Top left, one of: upgrade arrow, auctioneer (sell it on the AH), coin
	-- (junk that sells, or the vendor advice says "Vendor it").
	local verdict = ns.Vendor and ns.Vendor.Verdict and ns.Vendor.Verdict(bag, slot)
	m.ah:SetShown(verdict == "auction" and not m.arrow:IsShown())
	m.coin:SetShown(((info.quality == 0 and c.sells) or verdict == "vendor") and not m.arrow:IsShown() and not m.ah:IsShown())
	m.boe:SetShown(c.boe and not info.isBound and true or false)
	-- The scrap list's 1-3 (any stack of a merged tile counts).
	local rank
	if ns.Scrap and ns.Scrap.Rank then
		for _, s in ipairs(b.slots or { { bag = bag, slot = slot } }) do
			local r = ns.Scrap.Rank(s.bag, s.slot)
			if r and (not rank or r < rank) then rank = r end
		end
	end
	local col = rank and ns.Scrap.COLORS and ns.Scrap.COLORS[rank]
	b.zydeScrapColor = col
	for _, t in ipairs(m.scrapEdges) do
		if col then t:SetColorTexture(col[1], col[2], col[3], 1) t:Show() else t:Hide() end
	end
	if col then
		m.scrapNum:SetText(rank)
		m.scrapNum:SetTextColor(col[1], col[2], col[3])
		m.scrapNum:Show()
		m.tag:Hide()
		m.req:Hide()
		return
	end
	m.scrapNum:Hide()
	-- A clam or bag of loot (right-click to open), or a lockbox still locked.
	if c.locked then
		m.tag:SetText("Lock")
		m.tag:SetTextColor(1, 0.6, 0.2)
		m.tag:Show()
	elseif info.hasLoot then
		m.tag:SetText("Open")
		m.tag:SetTextColor(0.4, 1, 0.4)
		m.tag:Show()
	else
		m.tag:Hide()
	end
	if c.ilvl and not m.tag:IsShown() then
		local mine = UnitLevel("player")
		local low = c.req and not ns.isSecret(mine) and type(mine) == "number" and mine < c.req
		m.req:SetText(c.ilvl)
		if low then
			m.req:SetTextColor(1, 0.25, 0.2)
		else
			local qc = ITEM_QUALITY_COLORS and c.quality and ITEM_QUALITY_COLORS[c.quality]
			if qc and type(qc.r) == "number" and not ns.isSecret(qc.r) then
				m.req:SetTextColor(qc.r, qc.g, qc.b)
			else
				m.req:SetTextColor(1, 1, 1)
			end
		end
		m.req:Show()
	else
		m.req:Hide()
	end
end

---------------------------------------------------------------------------
-- Stacks of the same item become one tile showing the total (14 stacks of
-- bullets: one tile of 2770). The tile is the smallest stack's slot, so
-- using or dragging it takes from the stack that's nearly gone first.
-- Things that don't stack (gear) stay one tile each.
---------------------------------------------------------------------------
local maxStack = (C_Item and C_Item.GetItemMaxStackSizeByID) or nil
local function stackSize(id)
	local n = maxStack and ns.safe(maxStack, id)
	if type(n) == "number" and not ns.isSecret(n) then return n end
end
local function stacks(info)
	local n = stackSize(info.itemID)
	if n then return n > 1 end
	return (info.stackCount or 1) > 1
end

-- Combined (the default) draws every stack of an item as one tile. Each slot
-- keeps that window's own slots, one tile each. Bags and the bank are
-- separate choices in /zyde, under One bag window.
local function separateSlots(which)
	local key = which == "bank" and "bankStacks" or "bagStacks"
	return ZydeForeverDB and ZydeForeverDB[key] == "slot"
end

-- How many slots Restack would free: for each item, the stacks it has now
-- minus the fewest it could fit in (two stacks of 12 linen: 1 slot).
-- tally: itemID -> { stacks, total, max }, filled by gather's single pass.
local function restackSavings(tally)
	local saved = 0
	for _, e in pairs(tally) do
		saved = saved + math.max(0, e.stacks - math.ceil(e.total / e.max))
	end
	return saved
end

local function merge(list, separate)
	if separate then
		for _, e in ipairs(list) do
			e.slots = { { bag = e.bag, slot = e.slot } }
			e.smallest = e.info and e.info.stackCount or 1
		end
		return list
	end
	local out, byID = {}, {}
	for _, e in ipairs(list) do
		local id = e.info and e.info.itemID
		local first = id and stacks(e.info) and byID[id]
		if first then
			first.slots[#first.slots + 1] = { bag = e.bag, slot = e.slot }
			local n = e.info.stackCount or 1
			if n < first.smallest then
				first.smallest, first.bag, first.slot, first.info = n, e.bag, e.slot, e.info
			end
		else
			e.slots = { { bag = e.bag, slot = e.slot } }
			e.smallest = e.info and e.info.stackCount or 1
			if id and stacks(e.info) then byID[id] = e end
			out[#out + 1] = e
		end
	end
	return out
end

-- One real empty slot, for a drop or a stack split. It is only shown while an
-- item is on the cursor, or the split-stack box is open. An ordinary bag comes
-- first (anything can go there). A reagent bag, quiver, or other special bag
-- is used only when those are full. The keyring is never it.
local function isOrdinaryBag(bag, fam)
	if isKeyring(bag) then return false end
	if bag == REAGENT_BAG and HAS_REAGENT then return false end
	return (tonumber(fam) or 0) == 0
end

local function emptyTexture(bag, ordinary)
	local tex = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
	if ordinary then return tex end
	-- Empty reagent slots were the reagent bag's own icon, a green sack
	-- (GetInventoryItemTexture on the bag). They use the normal empty slot.
	if HAS_REAGENT and bag == REAGENT_BAG then return tex end
	local inv = invSlot(bag)
	if inv then return GetInventoryItemTexture("player", inv) or tex end
	return tex
end

local function plainNum(v)
	if ns.isSecret(v) then return 0 end
	if v == nil then return 0 end
	return tonumber(v) or 0
end

-- A secret item id counts as taken, so the drop slot is never a slot we cannot read.
local function slotTaken(bag, slot)
	local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
	if not ok or ns.isSecret(info) then return true end
	if info == nil then return false end
	local id = info.itemID
	if ns.isSecret(id) then return true end
	return id ~= nil
end

local function firstEmpty(bags, ordinaryOnly)
	local held
	if GetCursorInfo then
		local ok, kind, id = pcall(GetCursorInfo)
		if ok and not ns.isSecret(kind) and kind == "item" and type(id) == "number" and not ns.isSecret(id) then held = id end
	end
	local pick
	for _, bag in ipairs(bags) do
		-- The spare drop slot is never a reagent slot unless the item on the
		-- cursor is one that bag accepts. Anything else errors on the drop.
		local reagentDrop = HAS_REAGENT and bag == REAGENT_BAG and canEnterReagentBag(held) ~= true
		if not isKeyring(bag) and not reagentDrop then
			local free, fam = C_Container.GetContainerNumFreeSlots(bag)
			free, fam = plainNum(free), plainNum(fam)
			local ordinary = isOrdinaryBag(bag, fam)
			if free > 0 and numSlots(bag) > 0 and (ordinary or not ordinaryOnly) then
				for slot = 1, numSlots(bag) do
					if not slotTaken(bag, slot) then
						pick = {
							empty = true, bag = bag, slot = slot, ordinary = ordinary,
							tex = emptyTexture(bag, ordinary),
						}
						break
					end
				end
				if pick then break end
			end
		end
	end
	if not pick then return nil end
	-- The number on the slot is how many free slots of this kind are left.
	local n = 0
	for _, bag in ipairs(bags) do
		if not isKeyring(bag) then
			local free, fam = C_Container.GetContainerNumFreeSlots(bag)
			free, fam = plainNum(free), plainNum(fam)
			if isOrdinaryBag(bag, fam) == pick.ordinary then n = n + free end
		end
	end
	pick.count = n
	return pick
end

-- Track item types so a combined stack stays together when more drops.
local recentUntil = {}

-- Every filled slot of these bags, sorted into section -> group -> list.
-- Also returns the free slots in ordinary bags, special-bag free counts, and
-- one real empty slot when any shown bag still has room.
local function gather(bags, which)
	local out = {}
	for _, sec in ipairs(SECTIONS) do out[sec] = {} end
	local function add(sec, group, entry)
		out[sec][group] = out[sec][group] or {}
		table.insert(out[sec][group], entry)
	end
	local tally = {}
	local now = which == "bags" and not bagOrderOn() and GetTime()
	for _, bag in ipairs(bags) do
		for slot = 1, numSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				info.bag, info.slot = bag, slot
				local sec, group = categorize(info)
				-- An upgrade you can wear now goes to the top. Same read as the
				-- green arrow, kept per item until your level, skills or gear change.
				if sec == "Gear" and (group == "Weapons" or group == "Armor") then
					local c = scan(bag, slot, info)
					if c.upgrade ~= nil and not c.red then sec = "Upgrades" end
				end
				-- Keep upgrades first, pinned items in place and the key toggle intact.
				local expiry = now and recentUntil[info.itemID]
				if expiry and expiry > now and sec ~= "Upgrades" and group ~= "Perma" and group ~= "Keys" then
					sec, group = "Recent", "Recent"
				end
				add(sec, group, { bag = bag, slot = slot, info = info, name = nameOf(info) })
				-- (for Restack's count, in the same pass)
				local max = stackSize(info.itemID)
				if max and max > 1 then
					local t = tally[info.itemID]
					if not t then t = { stacks = 0, total = 0, max = max } tally[info.itemID] = t end
					t.stacks = t.stacks + 1
					t.total = t.total + (info.stackCount or 1)
				end
			end
		end
	end
	-- Free slots: ordinary bags for the title, and the bags that only take one
	-- kind of thing (reagent bag, quiver, ammo pouch, soul bag) counted apart.
	local ordinaryFree, ordinarySlots, extra = 0, 0, {}
	for _, bag in ipairs(bags) do
		-- Empty key slots only hold keys. They are not free bag space.
		if not isKeyring(bag) then
			local free, fam = C_Container.GetContainerNumFreeSlots(bag)
			free, fam = plainNum(free), plainNum(fam)
			local kind
			if bag == REAGENT_BAG and HAS_REAGENT then kind = "reagent"
			elseif fam == 0 then kind = nil
			elseif bit and bit.band and bit.band(fam, 3) ~= 0 then kind = "ammo"
			elseif bit and bit.band and bit.band(fam, 4) ~= 0 then kind = "soul"
			else kind = "special" end
			if kind then
				if numSlots(bag) > 0 then extra[kind] = (extra[kind] or 0) + free end
			else
				ordinaryFree = ordinaryFree + free
				ordinarySlots = ordinarySlots + numSlots(bag)
			end
		end
	end
	-- Same items next to each other, best quality first.
	for section, groups in pairs(out) do
		for g, list in pairs(groups) do
			if g ~= "Empty" then
				table.sort(list, function(a, b)
					if section == "Recent" then
						local ta, tb = recentUntil[a.info.itemID], recentUntil[b.info.itemID]
						if ta ~= tb then return ta > tb end
					end
					local qa, qb = a.info.quality or 0, b.info.quality or 0
					if qa ~= qb then return qa > qb end
					if a.name ~= b.name then return a.name < b.name end
					if a.bag ~= b.bag then return a.bag < b.bag end
					return a.slot < b.slot
				end)
				groups[g] = merge(list, separateSlots(which))
			end
		end
	end
	-- Ordinary room first, so a split or a new item has a slot that can take it.
	-- If those bags are full, the first free special-bag slot still shows.
	local reserve = firstEmpty(bags, true) or firstEmpty(bags, false)
	return out, ordinaryFree, extra, reserve, ordinarySlots, restackSavings(tally)
end

local function groupOrder(sec, groups)
	local list, seen = {}, {}
	for _, g in ipairs(ORDER[sec]) do
		if groups[g] then list[#list + 1] = g seen[g] = true end
	end
	local rest = {}
	for g in pairs(groups) do
		if not seen[g] and g ~= "Reagents" and g ~= "Recipes" then rest[#rest + 1] = g end
	end
	table.sort(rest)
	for _, g in ipairs(rest) do list[#list + 1] = g end
	if sec == "Profession" then
		if groups.Reagents then list[#list + 1] = "Reagents" end
		if groups.Recipes then list[#list + 1] = "Recipes" end
	end
	return list
end

-- Free slots: white, orange at 5 or fewer, red when full.
local function freeColor(n)
	if n <= 0 then return 1, 0.25, 0.2 end
	if n <= 5 then return 1, 0.6, 0.15 end
	return 0.85, 0.85, 0.85
end

-- "48/60", or "60/60 FULL" when nothing is free. Older saves that never
-- recorded a size still say "12 free" or "full".
local function usageLabel(free, slots)
	free = type(free) == "number" and free or 0
	slots = type(slots) == "number" and slots or 0
	if slots > 0 then
		local used = math.max(0, slots - free)
		if used >= slots then return used .. "/" .. slots .. " FULL" end
		return used .. "/" .. slots
	end
	if free <= 0 then return "full" end
	return free .. " free"
end

---------------------------------------------------------------------------
-- A window of sorted bags. Two of them: your bags, and the bank.
---------------------------------------------------------------------------
local View = {}
View.__index = View
local views = {}

local function collapsed() db().bagCollapsed = db().bagCollapsed or {} return db().bagCollapsed end

-- A heading used to fold on any mouse-up still over it. The bar is as wide as
-- the window, so a short click, a drag that ends there, or the wheel did it.
-- Now it takes a second click, and the pointer has to stay put.
local armFold -- (in a block: the file is at Lua's 200-local limit)
do
local FOLD_MOVE = 6  -- pixels. Old limit: none (0), any release folded.
local FOLD_GAP = 0.4 -- seconds between the two clicks.

local function cursorPos()
	local x, y = GetCursorPosition()
	if ns.isSecret(x) or ns.isSecret(y) or type(x) ~= "number" or type(y) ~= "number" then return nil end
	return x, y
end

function armFold(btn)
	btn:RegisterForClicks("LeftButtonUp")
	btn:SetScript("OnMouseDown", function(self, mouse)
		if mouse ~= "LeftButton" then return end
		self.foldX, self.foldY = cursorPos()
	end)
	btn:SetScript("OnMouseWheel", function() end)
	btn:SetScript("OnClick", function(self, mouse)
		if mouse ~= "LeftButton" then return end
		local x, y = cursorPos()
		if x and self.foldX then
			local scale = self:GetEffectiveScale()
			if ns.isSecret(scale) or type(scale) ~= "number" or scale <= 0 then scale = 1 end
			local dx, dy = (x - self.foldX) / scale, (y - self.foldY) / scale
			if dx * dx + dy * dy > FOLD_MOVE * FOLD_MOVE then
				self.foldAt = nil
				return
			end
		end
		local now = GetTime()
		if ns.isSecret(now) or type(now) ~= "number" then return end
		if not self.foldAt or now - self.foldAt > FOLD_GAP then
			self.foldAt = now
			return
		end
		self.foldAt = nil
		if self.fold then self.fold(self) end
	end)
end
end

function View:Holder(bag)
	if self.holders[bag] then return self.holders[bag] end
	local h = CreateFrame("Frame", nil, self.win)
	h:SetID(bag)
	h:SetAllPoints()
	h:SetFrameLevel((self.win:GetFrameLevel() or 1) + 2)
	self.holders[bag] = h
	return h
end

local buttonCount = 0
-- Secure /use buttons live on this layer, not on the bag window. A secure
-- child of the bag window protects that window, and the addon can no longer
-- show it. Alt-click and bank/mail/auction covers live here too. Mouse stays
-- off on the layer itself; only the slot-sized buttons take clicks.
local layer
local function useLayer()
	if layer then return layer end
	layer = CreateFrame("Frame", "ZydeForeverBagUseLayer", UIParent, "SecureHandlerStateTemplate")
	layer:SetAllPoints()
	-- The bag window is HIGH and toplevel, so its item buttons sit above anything
	-- else in HIGH. This layer has to be DIALOG or the use buttons are clamped
	-- under those slots and a right-click never reaches them.
	layer:SetFrameStrata("DIALOG")
	layer:EnableMouse(false)
	if layer.SetMouseClickEnabled then layer:SetMouseClickEnabled(false) end
	if layer.SetMouseMotionEnabled then layer:SetMouseMotionEnabled(false) end
	-- A [combat] hide driver used to hide the use buttons for the whole fight.
	-- Do not put that driver back. While the bags stay open, the buttons stay
	-- on their slots.
	if UnregisterStateDriver then UnregisterStateDriver(layer, "visibility") end
	-- The /use buttons sit on this frame, not on the bag window, so the
	-- window stays unprotected and can still be shown in a fight. This frame
	-- stays on the full-screen use layer. Parenting it to the 1x1 open button
	-- puts the use buttons off their slots. It has its own secure handler so
	-- it can show itself during a fight. It must not be a child of the bag window.
	local bags = CreateFrame("Frame", "ZydeForeverBagUseHost", layer, "SecureHandlerBaseTemplate")
	bags:SetAllPoints(UIParent)
	bags:SetFrameStrata("DIALOG")
	bags:EnableMouse(false)
	if bags.SetMouseClickEnabled then bags:SetMouseClickEnabled(false) end
	if bags.SetMouseMotionEnabled then bags:SetMouseMotionEnabled(false) end
	bags:Hide()
	layer.bags = bags
	return layer
end

-- The auction house is open. A right-click should fill the sale form, the same
-- as a right-click in the game's own bags.
local function frameShown(f)
	if not f then return false end
	-- IsShown is only this frame's own flag. A child such as the compose page
	-- stays "shown" after its window closes. IsVisible is the window on screen.
	local probe = f.IsVisible or f.IsShown
	if type(probe) ~= "function" then return false end
	local shown = probe(f)
	if ns.isSecret(shown) or not shown then return false end
	return true
end
local function auctionHouseOpen()
	return frameShown(AuctionHouseFrame) or frameShown(AuctionFrame)
end
-- The vendor window. IsShown can stay true after it closes, the same way the
-- compose page does, so this uses the on-screen check.
local function merchantOpen()
	return frameShown(MerchantFrame)
end
-- The compose tab, and only while the mailbox window is actually open.
-- Otherwise a right-click tries to attach the item and the game says a
-- soulbound item cannot be mailed.
local function sendMailOpen()
	local compose = frameShown(SendMailFrame) or frameShown(MailFrame and MailFrame.SendMailFrame)
	if not MailFrame then return compose end
	return frameShown(MailFrame) and compose
end
-- The mailbox itself, inbox or compose. The compose tab still has its own
-- check, because only that tab attaches an item.
local function mailOpen()
	return frameShown(MailFrame)
end
-- The player trade window. Same bag-sort hold as the bank and the auction house.
local function tradeOpen()
	return frameShown(TradeFrame)
end
-- Filled in once the cursor helper exists. A right-click with the compose
-- window open attaches the item. Returns true when that click is handled.
local transferAtBank, attachToMail
-- (the bank is open. Up here: the slot's own right-click calls it, and further
-- down it was a nil global there - every such click was a Lua error)
local function bankVisit()
	local f = _G.BankFrame
	if not f or not f.IsShown then return false end
	local shown = f:IsShown()
	if ns.isSecret(shown) or not shown then return false end
	return true
end
-- A window where the bags must not re-sort by themselves: the item under the
-- mouse would change just before a click.
local function bagsHeld()
	return bankVisit() or auctionHouseOpen() or tradeOpen() or mailOpen()
end

local function postToAuction(b)
	local ah = AuctionHouseFrame
	if b.empty or not ah or not ah.SetPostItem or not frameShown(ah) then return false end
	local bag = b.bagID
	if type(bag) ~= "number" and b.GetParent then
		local parent = b:GetParent()
		bag = parent and parent.GetID and parent:GetID()
	end
	local slot = b.GetID and b:GetID()
	if ns.isSecret(bag) or ns.isSecret(slot) or type(bag) ~= "number" or type(slot) ~= "number" then return false end
	if not ItemLocation or not ItemLocation.CreateFromBagAndSlot then return false end
	local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
	if not loc then return false end
	local listing = ah.IsListingAuctions and ah:IsListingAuctions()
	if ns.isSecret(listing) then listing = false end
	local valid = false
	if loc.IsValid and loc:IsValid() and C_AuctionHouse and C_AuctionHouse.IsSellItemValid then
		local ok, v = pcall(C_AuctionHouse.IsSellItemValid, loc, false)
		valid = ok and v and not ns.isSecret(v) and true or false
	end
	-- On the sell tab, post even when the item cannot be listed, so the
	-- auction house can say why. On any other tab, only a sellable item.
	if not listing and not valid then return true end
	ah:SetPostItem(loc)
	return true
end

function View:Button(i)
	if self.pool[i] then return self.pool[i] end
	buttonCount = buttonCount + 1
	local name = "ZydeForeverBagItem" .. buttonCount
	local parent = self:Holder(self.bags()[1] or 0)
	local ok, b = pcall(CreateFrame, "ItemButton", name, parent, "ContainerFrameItemButtonTemplate")
	if not ok or not b then b = CreateFrame("Button", name, parent, "ContainerFrameItemButtonTemplate") end
	b:SetSize(S, S)
	b.cd = b.Cooldown or _G[name .. "Cooldown"]
	b.countText = b.Count or _G[name .. "Count"]
	-- Do not hook OnClick, and do not wrap ContainerFrameItemButton_OnClick.
	-- Either one taints the click, and the game then blocks UseContainerItem.
	-- Alt-click Perma is a cover that only shows while Alt is held, so the
	-- item button's own click is the one that uses, picks up, and drops.
	b.zydeBag = true
	-- Perma sits above the secure right-click button. That button is DIALOG, so a
	-- cover on the slot itself never sees the click.
	local alt = CreateFrame("Button", nil, useLayer())
	alt:SetSize(S, S)
	alt:SetFrameStrata("DIALOG")
	alt:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	alt:Hide()
	alt:SetScript("OnClick", function(_, mouse)
		if b.empty then return end
		local parent = b:GetParent()
		if not parent or not parent.GetID then return end
		local info = C_Container.GetContainerItemInfo(parent:GetID(), b:GetID())
		if ns.isSecret(info) or not info or ns.isSecret(info.itemID) or not info.itemID then return end
		-- Bag order: Alt+right-click sets the importance border. It does not
		-- put the item in Perma. Alt+left-click still does.
		if mouse == "RightButton" and bagOrderOn() then
			-- A set item stays green. Alt+right-click does not give it a color.
			if not (ns.BagSlotInEquipSet and ns.BagSlotInEquipSet(parent:GetID(), b:GetID())) then
				cycleMark(info.itemID)
			end
		else togglePerma(info.itemID) end
		-- Bag order groups by color. While Alt is held, only the border changes.
		-- The item moves to the new section when Alt is released.
		for _, v in pairs(views) do
			v.dirty = true
			if v.win:IsShown() then
				if bagOrderOn() and mouse == "RightButton" and bagColor.altHeld() then
					v:Repaint()
					if not v.colorReleaseWait then
						v.colorReleaseWait = true
						local view = v
						local function waitRelease()
							if bagColor.altHeld() then
								C_Timer.After(0.05, waitRelease)
								return
							end
							view.colorReleaseWait = nil
							view.colorHold = nil
							view.dirty = true
							if view.win:IsShown() and not InCombatLockdown() then view:Layout() end
						end
						C_Timer.After(0.05, waitRelease)
					end
				elseif InCombatLockdown() then
					v:Repaint()
				else
					v:Layout()
				end
			end
		end
	end)
	alt:SetScript("OnEnter", function()
		local parent = b:GetParent()
		GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
		if parent and parent.GetID and GameTooltip.SetBagItem then
			GameTooltip:SetBagItem(parent:GetID(), b:GetID())
		end
		if bagOrderOn() then
			local parentId = parent and parent.GetID and parent:GetID()
			local info = parentId and C_Container.GetContainerItemInfo(parentId, b:GetID())
			local id = info and info.itemID
			if ns.BagSlotInEquipSet and ns.BagSlotInEquipSet(parentId, b:GetID()) then
				bagColor.setTip(parentId, b:GetID())
			else
				addMarkTip(id)
			end
			GameTooltip:AddLine("Alt+left-click: " .. (b.perma and "take out of Perma" or "keep in Perma"), 0.6, 0.8, 1)
		else
			GameTooltip:AddLine("Alt-click: " .. (b.perma and "take out of Perma" or "keep in Perma"), 0.6, 0.8, 1)
		end
		GameTooltip:Show()
	end)
	alt:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b.alt = alt
	-- Above the slot while the bank, mailbox, or auction house is open. A right
	-- click then moves, attaches, or lists the item. Left clicks pass through
	-- so the item can still be dragged.
	local move = CreateFrame("Button", nil, useLayer())
	move:SetSize(S, S)
	move:SetFrameStrata("DIALOG")
	move:RegisterForClicks("RightButtonUp")
	if move.SetPassThroughButtons then move:SetPassThroughButtons("LeftButton", "MiddleButton") end
	if move.SetMouseMotionEnabled then move:SetMouseMotionEnabled(false) end
	move:SetScript("OnClick", function()
		if transferAtBank(b) then return end
		if auctionHouseOpen() then postToAuction(b) return end
		attachToMail(b)
	end)
	move:Hide()
	b.move = move
	-- Right-click use cannot run from this addon button: the game blocks it as
	-- tainted. A secure button sits on the slot and uses the item itself.
	-- Left clicks pass through to this button, which still picks up and drops.
	-- Parent is the use layer, not the bag window. A secure child of the bag
	-- window protects that window, and then the addon cannot show it.
	local useParent = useLayer()
	if self.stackKey == "bags" and useParent.bags then useParent = useParent.bags end
	local use = CreateFrame("Button", nil, useParent, "SecureActionButtonTemplate, SecureHandlerBaseTemplate")
	b.keepUse = self.stackKey == "bags"
	use:Hide()
	use:SetSize(S, S)
	-- The bag window is HIGH and toplevel, and its item buttons sit above that.
	-- A HIGH button under them never sees the click. DIALOG is above the window.
	use:SetFrameStrata("DIALOG")
	use:SetFrameLevel(100)
	use:RegisterForClicks("RightButtonDown", "RightButtonUp")
	use:EnableMouse(true)
	if use.SetMouseClickEnabled then use:SetMouseClickEnabled(true) end
	-- Keep the mouse. With motion off, a right-click while swimming goes to the
	-- camera instead of this button, and the potion is never used.
	if use.SetMouseMotionEnabled then use:SetMouseMotionEnabled(true) end
	if use.SetPropagateMouseClicks then use:SetPropagateMouseClicks(false) end
	if use.SetPropagateMouseMotion then use:SetPropagateMouseMotion(false) end
	if use.SetPassThroughButtons then use:SetPassThroughButtons("LeftButton", "MiddleButton") end
	use:SetScript("OnEnter", function(self)
		local owner = self.owner
		if self.entering then return end
		self.entering = true
		-- The slot never sees the mouse while this button covers it. Forward
		-- enter so its highlight still shows, then keep this tooltip.
		if owner then
			if owner.LockHighlight then owner:LockHighlight() end
			local enter = owner.GetScript and owner:GetScript("OnEnter")
			if enter then pcall(enter, owner) end
		end
		self.entering = nil
		if not owner or owner.empty then return end
		local parent = owner:GetParent()
		local bag = owner.bagID
		if type(bag) ~= "number" and parent and parent.GetID then bag = parent:GetID() end
		local slot = owner:GetID()
		if type(bag) ~= "number" or type(slot) ~= "number" then return end
		GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
		if GameTooltip.SetBagItem then GameTooltip:SetBagItem(bag, slot) end
		if bagOrderOn() then
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if ns.BagSlotInEquipSet and ns.BagSlotInEquipSet(bag, slot) then
				bagColor.setTip(bag, slot)
			else
				addMarkTip(info and info.itemID)
			end
		end
		GameTooltip:AddLine("Alt-click: " .. (owner.perma and "take out of Perma" or "keep in Perma"), 0.6, 0.8, 1)
		local info = C_Container.GetContainerItemInfo(bag, slot)
		if info and ns.IsMarkedJunk(info.itemID) then
			GameTooltip:AddLine("Marked as junk: sold at vendors. Drag it onto the junk bar at the top right, next to the color key, to unmark it.", 1, 0.55, 0.3, true)
		else
			GameTooltip:AddLine("Drag it onto the junk bar at the top right, next to the color key, to sell it at vendors.", 0.6, 0.6, 0.6, true)
		end
		GameTooltip:Show()
	end)
	use:SetScript("OnLeave", function(self)
		local owner = self.owner
		if owner and not self.entering then
			self.entering = true
			local leave = owner.GetScript and owner:GetScript("OnLeave")
			if leave then pcall(leave, owner) end
			if owner.UnlockHighlight then owner:UnlockHighlight() end
			self.entering = nil
		end
		GameTooltip:Hide()
	end)
	use:Hide()
	-- One right-click, on the release, when this button hands the click to the game's bag slot.
	-- That slot sells at a vendor, and for a bandage it lets you pick who to use it on.
	SecureHandlerWrapScript(use, "PreClick", use, [[
		if not self:GetAttribute("forward") then return end
		if down then
			self:SetAttribute("type2", nil)
			self:SetAttribute("*type2", nil)
		else
			self:SetAttribute("type2", "click")
			self:SetAttribute("*type2", "click")
		end
	]])
	use.owner = b
	b.use = use
	-- The template's right-click calls UseContainerItem. From an addon button
	-- that call is blocked in combat ("only available to the Blizzard UI").
	-- Swallow it. The secure button above runs /use instead, which is allowed.
	-- Leave the template click in place. Wrapping it taints the pickup, and
	-- this client then blocks moving a bag item while you are in combat.
	b.origClick = b:GetScript("OnClick")
	b:RegisterForClicks("LeftButtonUp")
	-- Farm tracker. While the pick list is open this cover takes the left
	-- click, so the slot's own click stays untainted for a normal move.
	local farm = CreateFrame("Button", nil, useLayer())
	farm:SetSize(S, S)
	farm:SetFrameStrata("DIALOG")
	farm:RegisterForClicks("LeftButtonUp")
	farm:Hide()
	farm:SetScript("OnClick", function()
		local ctrl = IsControlKeyDown()
		if ns.isSecret(ctrl) then ctrl = false end
		if ctrl then
			if b.origClick then b.origClick(b, "LeftButton") end
			return
		end
		if ns.FarmWatchClick then ns.FarmWatchClick(b) end
	end)
	b.farm = farm
	b:HookScript("OnEnter", function(btn)
		if btn.empty then
			GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
			local n = tonumber(btn.emptyCount) or 0
			if n > 0 then
				GameTooltip:AddLine(n == 1 and "Empty slot" or (n .. " empty slots"))
				GameTooltip:AddLine("Drop an item here, or split a stack into it.", 1, 1, 1, true)
				if not btn.emptyOrdinary then
					GameTooltip:AddLine("Only what this bag holds can go here.", 0.8, 0.8, 0.8, true)
				end
			elseif btn.realSlot then
				GameTooltip:AddLine("Empty slot")
				GameTooltip:AddLine("Drop an item here.", 1, 1, 1, true)
			else
				GameTooltip:AddLine("Empty slot")
				GameTooltip:AddLine("Drop an item here, or split a stack into it.", 1, 1, 1, true)
			end
			GameTooltip:Show()
			return
		end
		if GameTooltip:IsOwned(btn) then
			if bagOrderOn() then
				local parent = btn:GetParent()
				local bag = parent and parent.GetID and parent:GetID()
				local info = bag and C_Container.GetContainerItemInfo(bag, btn:GetID())
				if ns.BagSlotInEquipSet and ns.BagSlotInEquipSet(bag, btn:GetID()) then
					bagColor.setTip(bag, btn:GetID())
				else
					addMarkTip(info and info.itemID)
				end
			end
			GameTooltip:AddLine("Alt-click: " .. (btn.perma and "take out of Perma" or "keep in Perma"), 0.6, 0.8, 1)
			local info = C_Container.GetContainerItemInfo(btn:GetParent():GetID(), btn:GetID())
			if info and ns.IsMarkedJunk(info.itemID) then
				GameTooltip:AddLine("Marked as junk: sold at vendors. Drag it onto the junk bar at the top right, next to the color key, to unmark it.", 1, 0.55, 0.3, true)
			else
				GameTooltip:AddLine("Drag it onto the junk bar at the top right, next to the color key, to sell it at vendors.", 0.6, 0.6, 0.6, true)
			end
			GameTooltip:Show()
		end
	end)
	self.pool[i] = b
	return b
end

-- The cover sits on a slot only while Alt is held, and never while a cursor
-- item is waiting to drop. The slot's own click is left alone.
local function cursorHolding()
	if CursorHasItem then
		local ok, has = pcall(CursorHasItem)
		-- A secret answer cannot be tested. Right after a pickup this client
		-- returns one, and treating that as an empty cursor made Restack
		-- decide the item never moved.
		if ok and ns.isSecret(has) then return true end
		if ok and has then return true end
	end
	-- CursorHasItem can lag or come back secret right after a pickup. The
	-- cursor kind is the fallback so Restack does not treat a held item as empty.
	if GetCursorInfo then
		local ok, kind = pcall(GetCursorInfo)
		if ok and ns.isSecret(kind) then return true end
		if ok and kind then return true end
	end
	return false
end

-- An empty attachment slot, or nil when this client has no such slot.
local function emptyMailSlot()
	local maxN = (type(ATTACHMENTS_MAX_SEND) == "number" and ATTACHMENTS_MAX_SEND) or 12
	if not GetSendMailItem then return 1 end
	for i = 1, maxN do
		local ok, name = pcall(GetSendMailItem, i)
		if not ok then return i == 1 and 1 or nil end
		if ns.isSecret(name) then name = "taken" end
		if type(name) ~= "string" or name == "" then return i end
	end
end
local function clickMailSlot(index)
	if ClickSendMailItemButton and pcall(ClickSendMailItemButton, index) and not cursorHolding() then return true end
	local named = _G["SendMailAttachment" .. (index or 1)]
	if named and named.Click and pcall(named.Click, named, "LeftButton") and not cursorHolding() then return true end
	local root = SendMailFrame
	local box = root and (root.SendMailAttachments or root.Attachments)
	if box and box.GetChildren then
		for _, child in ipairs({ box:GetChildren() }) do
			if child.Click and child.GetID and child:GetID() == index then
				if pcall(child.Click, child, "LeftButton") and not cursorHolding() then return true end
			end
		end
	end
end

-- The secure use button would use or equip this. Pick it up and drop it on
-- the compose window instead, which is what a bag right-click does there.
function attachToMail(b)
	if not sendMailOpen() then return false end
	if b.empty or cursorHolding() then return true end
	local bag = b.bagID
	if type(bag) ~= "number" and b.GetParent and b:GetParent() and b:GetParent().GetID then
		bag = b:GetParent():GetID()
	end
	local slot = b.GetID and b:GetID()
	if ns.isSecret(bag) or ns.isSecret(slot) or type(bag) ~= "number" or type(slot) ~= "number" then return true end
	C_Container.PickupContainerItem(bag, slot)
	if not cursorHolding() then
		print(P .. "that item didn't attach")
		return true
	end
	clickMailSlot(emptyMailSlot())
	if cursorHolding() and ClickSendMailItemButton then pcall(ClickSendMailItemButton) end
	if cursorHolding() then
		C_Container.PickupContainerItem(bag, slot)
		print(P .. "the mail can't take that")
	end
	return true
end
-- The drop slot is for putting something down: a dragged item, or a stack
-- you are in the middle of splitting (the split box is open, cursor still empty).
local function wantDropSlot()
	if cursorHolding() then return true end
	return StackSplitFrame and StackSplitFrame.IsShown and StackSplitFrame:IsShown() and true or false
end
local function refreshAltCovers()
	-- placeUse positions these. Releasing Alt hides them at once.
	local altDown = IsAltKeyDown()
	if ns.isSecret(altDown) then altDown = false end
	if altDown and not cursorHolding() then return end
	for _, v in pairs(views) do
		for _, b in ipairs(v.pool) do
			if b.alt then b.alt:Hide() end
		end
	end
end
local altWatch = CreateFrame("Frame")
altWatch:RegisterEvent("MODIFIER_STATE_CHANGED")
altWatch:SetScript("OnEvent", function(_, _, key)
	if key ~= "LALT" and key ~= "RALT" then return end
	refreshAltCovers()
	if not bagOrderOn() then return end
	if bagColor.altHeld() then
		for _, v in pairs(views) do
			if v.colorSlots then
				local hold = {}
				for slot, name in pairs(v.colorSlots) do hold[slot] = name end
				v.colorHold = hold
			end
		end
		return
	end
	if bagColor.altHeld() then return end
	for _, v in pairs(views) do
		v.colorHold = nil
		if v.win and v.win:IsShown() then
			v.dirty = true
			if not InCombatLockdown() then v:Layout() end
		end
	end
end)

-- The game's own bag button for this slot. A secure click on it is a normal
-- right-click: sell at a vendor, use a potion, or pick someone for a bandage.
-- At a banker that same click moves the item, because the button passes the
-- open bank. Named slots only exist for the old bag frames.
-- A bandage in this slot? (Consumable, subclass 7, or "Bandage" in its name.)
local function isBandageSlot(bag, slot)
	local info = C_Container and C_Container.GetContainerItemInfo and ns.safe(C_Container.GetContainerItemInfo, bag, slot)
	local id = type(info) == "table" and info.itemID
	if ns.isSecret(id) or type(id) ~= "number" then return false end
	local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if getInstant then
		local _, _, _, _, _, classID, subID = ns.safe(getInstant, id)
		if not ns.isSecret(classID) and not ns.isSecret(subID) and classID == 0 and subID == 7 then return true end
	end
	local link = info.hyperlink
	if type(link) == "string" and not ns.isSecret(link) and link:lower():find("bandage", 1, true) then return true end
	return false
end

-- At a banker, a right-click moves the item. The game's own slot button does
-- that (into the bank from your bags, out of the bank from a bank slot). Our
-- use button would use or equip it instead.
local function isBankBag(bag)
	if type(bag) ~= "number" then return false end
	if BANK_MAIN and bag == BANK_MAIN then return true end
	local last = NUM_BAG_SLOTS or 4
	if bag > last and not (HAS_REAGENT and bag == REAGENT_BAG) then return true end
	return false
end
local moveStale = true
local function markMoveStale() moveStale = true end
local function plainID(v)
	if v == nil or ns.isSecret(v) then return nil end
	if type(v) == "number" then return v end
	return tonumber(v)
end
local function isFrame(v)
	return type(v) == "userdata" or type(v) == "table"
end
local function buttonBagSlot(btn)
	if not isFrame(btn) or not btn.Click then return end
	-- Combined-bag buttons keep the bag on an attribute. GetBagID() falls
	-- back to the parent frame, which is the same for every slot. Buttons
	-- are userdata, so a pool loop cannot treat them as tables.
	local bag = plainID(btn.bagID)
	if bag == nil and btn.GetAttribute then bag = plainID(btn:GetAttribute("bagid")) end
	if bag == nil and btn.GetBankTabID then
		local ok, id = pcall(btn.GetBankTabID, btn)
		if ok then bag = plainID(id) end
	end
	if bag == nil and btn.GetBagID then
		local ok, id = pcall(btn.GetBagID, btn)
		if ok then bag = plainID(id) end
	end
	local slot
	if btn.GetContainerSlotID then
		local ok, id = pcall(btn.GetContainerSlotID, btn)
		if ok then slot = plainID(id) end
	end
	if slot == nil and btn.GetID then slot = plainID(btn:GetID()) end
	-- Bag 0 is the backpack. Only a missing id is rejected.
	if bag == nil or slot == nil then return end
	return bag, slot
end
local moveButton -- (in a block: the file is near Lua's 200-local limit)
do
local moveBySlot = {}
local function keepMoveButton(btn)
	local bag, slot = buttonBagSlot(btn)
	if bag == nil then return end
	moveBySlot[bag] = moveBySlot[bag] or {}
	moveBySlot[bag][slot] = btn
end
local function eachPooled(iter, state, index)
	if type(iter) ~= "function" then return end
	for a, b in iter, state, index do
		if isFrame(b) then keepMoveButton(b)
		elseif isFrame(a) then keepMoveButton(a) end
	end
end
local function scanMoveFrame(frame)
	if not frame then return end
	if frame.Items then
		for _, btn in ipairs(frame.Items) do keepMoveButton(btn) end
	end
	if frame.itemButtonPool and frame.itemButtonPool.EnumerateActive then
		local ok, iter, state, index = pcall(frame.itemButtonPool.EnumerateActive, frame.itemButtonPool)
		if ok then eachPooled(iter, state, index) end
	end
	if frame.EnumerateValidItems then
		local ok, iter, state, index = pcall(frame.EnumerateValidItems, frame)
		if ok then eachPooled(iter, state, index) end
	end
	if frame.GetChildren then
		for _, child in ipairs({ frame:GetChildren() }) do
			if child.GetObjectType and child:GetObjectType() == "Button" and (child.GetBankTabID or child.GetContainerSlotID or plainID(child.bagID) ~= nil or (child.GetAttribute and plainID(child:GetAttribute("bagid")) ~= nil)) then
				keepMoveButton(child)
			end
		end
	end
end
local function rebuildMoveButtons()
	wipe(moveBySlot)
	pcall(scanMoveFrame, ContainerFrameCombinedBags)
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		pcall(scanMoveFrame, _G["ContainerFrame" .. i])
	end
	pcall(scanMoveFrame, BankFrame and BankFrame.BankPanel)
	pcall(scanMoveFrame, _G.BankPanel)
	moveStale = false
end
function moveButton(bag, slot)
	if moveStale then rebuildMoveButtons() end
	local row = moveBySlot[bag]
	local btn = row and row[slot]
	if btn then return btn end
	if ContainerFrameUtil_GetItemButtonAndContainer then
		local ok, found = pcall(ContainerFrameUtil_GetItemButtonAndContainer, bag, slot)
		if ok and isFrame(found) and found.Click then return found end
	end
end
end

local function muteMouse(f)
	if not f then return end
	if f.EnableMouse then f:EnableMouse(false) end
	if f.SetMouseClickEnabled then f:SetMouseClickEnabled(false) end
	if f.SetMouseMotionEnabled then f:SetMouseMotionEnabled(false) end
end
local function muteTree(f, depth)
	-- The purchase button opens the confirm that calls PurchaseBankTab.
	-- Muting it, or opening that confirm from here, makes the game block the buy.
	if f then
		local panel = _G.BankFrame and _G.BankFrame.BankPanel
		-- PurchaseTab is the button that opens CONFIRM_BUY_BANK_TAB. Muting it
		-- taints that confirm, and PurchaseBankTab is then blocked.
		local purchase = (panel and (panel.PurchaseTab or panel.PurchaseButton)) or _G.BankFramePurchaseButton
		if purchase and f == purchase then return end
	end
	muteMouse(f)
	if not f or not f.GetChildren or (depth or 0) > 6 then return end
	for _, child in ipairs({ f:GetChildren() }) do muteTree(child, (depth or 0) + 1) end
end

-- Keep each secure use-button over its slot. It stays on the use layer, not
-- on the bag window, so the window itself does not become protected.
local function placeUse(b, active)
	local use = b.use
	if not use or InCombatLockdown() then return end
	-- Bags are not rebuilt while the bank is open. A slot can hold an item
	-- again while this button still says empty, and the move cover stays hidden.
	local liveBag = b.bagID
	if type(liveBag) ~= "number" and b:GetParent() and b:GetParent().GetID then liveBag = b:GetParent():GetID() end
	local liveSlot = b:GetID()
	if not ns.isSecret(liveBag) and not ns.isSecret(liveSlot) and type(liveBag) == "number" and type(liveSlot) == "number" then
		local ok, info = pcall(C_Container.GetContainerItemInfo, liveBag, liveSlot)
		if ok and not (info and ns.isSecret(info)) then
			local id = type(info) == "table" and info.itemID
			if id and not ns.isSecret(id) then b.empty = false
			elseif not cursorHolding() then b.empty = true end
		end
	end
	local bagsWin = _G.ZydeForeverBags
	local bagsClosed = b.keepUse and bagsWin and not bagsWin:IsShown()
	if not active or b.empty or not b:IsShown() or not b:IsVisible() or cursorHolding() then
		-- Bags closed: leave the /use button shown on a slot that is still in
		-- the layout. The host frame hides it. A secure open shows that host
		-- during a fight. Show() on the button itself cannot run then.
		if not (bagsClosed and not b.empty and not cursorHolding() and b:IsShown()) then
			use:Hide()
		end
		if b.alt then b.alt:Hide() end
		if b.farm then b.farm:Hide() end
		if b.move then b.move:Hide() end
		return
	end
	local left, top = b:GetLeft(), b:GetTop()
	if ns.isSecret(left) or ns.isSecret(top) or type(left) ~= "number" or type(top) ~= "number" then return end
	-- GetLeft is in this slot's scale. The use layer is on UIParent, which can
	-- differ, and then the click sits off the icon.
	local scale, parentScale = b:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(scale) ~= "number" or type(parentScale) ~= "number" or parentScale <= 0 or ns.isSecret(scale) then
		scale, parentScale = 1, 1
	end
	left, top = left * scale / parentScale, top * scale / parentScale
	-- Screen position on the use layer. The button is not a child of the bag
	-- window: that protected the window, and the bags would not open.
	if use.lx ~= left or use.ly ~= top then
		use.lx, use.ly = left, top
		use:ClearAllPoints()
		use:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	end
	if use.SetMouseMotionEnabled then use:SetMouseMotionEnabled(true) end
	if use:IsShown() and use:IsMouseOver() and not b:IsMouseOver() then
		use:Hide()
		use.lx = nil
		if not use.toldOff then
			use.toldOff = true
			local link = C_Container.GetContainerItemLink(b.bagID or 0, b:GetID())
			print("|cff33ff99Zyde|r: a bag click button sat off its slot (" .. tostring(type(link) == "string" and not ns.isSecret(link) and link or "?")
				.. ") and was moved back. Please tell the author.")
		end
		return
	end
	local bag = b.bagID
	if type(bag) ~= "number" and b:GetParent() and b:GetParent().GetID then bag = b:GetParent():GetID() end
	local slot = b:GetID()
	if ns.isSecret(bag) or ns.isSecret(slot) or type(bag) ~= "number" or type(slot) ~= "number" then return end
	-- Alt-click (either mouse button) marks Perma. It has to sit above this
	-- right-click button, or the right-click eats it.
	local alt = b.alt
	local altDown = IsAltKeyDown()
	if ns.isSecret(altDown) then altDown = false end
	if alt then
		if altDown and not cursorHolding() and not b.empty then
			alt:ClearAllPoints()
			alt:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
			alt:SetFrameLevel((use:GetFrameLevel() or 1) + 10)
			alt:Show()
		elseif alt:IsShown() then
			alt:Hide()
		end
	end
	local farm = b.farm
	if farm then
		local picking = ns.FarmListOpen and ns.FarmListOpen()
		if picking and not cursorHolding() and not b.empty then
			farm:ClearAllPoints()
			farm:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
			farm:SetFrameLevel(520)
			farm:Show()
		elseif farm:IsShown() then
			farm:Hide()
		end
	end
	-- Bank, mailbox, and auction house each take the right-click themselves.
	-- The secure button would use or equip the item instead.
	local aimingNow = SpellCanTargetItem and SpellCanTargetItem()
	local move = b.move
	local atVendor = merchantOpen()
	local handToUs = bankVisit() or auctionHouseOpen() or sendMailOpen()
	if not atVendor and handToUs and not aimingNow then
		use.itemKey = nil
		use:Hide()
		if move then
			move:ClearAllPoints()
			move:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
			move:SetFrameLevel(500)
			move:Show()
		end
		if alt and alt:IsShown() then alt:SetFrameLevel(510) end
		return
	end
	if move and move:IsShown() then move:Hide() end
	-- Right-click uses the slot itself through this secure button (food, drink, scrolls,
	-- potions; at a vendor that sells it). Only a bandage goes through the game's own slot
	-- button, so you can pick who it heals - and only when that button is on screen and is
	-- this very slot. (Every right-click went to the game's button before, found as
	-- ContainerFrame<bag+1>Item<slot>: those frames aren't tied to bags that way, and with
	-- this window they're never opened, so the click landed on a hidden, stale button and
	-- nothing was used.)
	local game
	if not atVendor and isBandageSlot(bag, slot) then
		local g = moveButton(bag, slot)
		if g and g.IsVisible and g:IsVisible() then
			local gb, gs = buttonBagSlot(g)
			if gb == bag and gs == slot then game = g end
		end
	end
	-- Quest items and quest starters use this same /use bag slot. That is
	-- UseContainerItem, the call the game's own bags make, so a starter such
	-- as Pendant of Myzrael opens its quest. Handing those clicks to the
	-- game's hidden bag buttons did nothing.
	local where = bag .. " " .. slot
	-- /use only reads a bag and slot when both are plain digits. The keyring
	-- is bag -1, so /use -1 3 never found the item. Name the item instead.
	if bag < 0 then
		local info = ns.safe(C_Container.GetContainerItemInfo, bag, slot)
		local id = type(info) == "table" and info.itemID
		if not ns.isSecret(id) and type(id) == "number" then where = "item:" .. id end
	end
	local key = where .. (game and " game" or (atVendor and " vendor" or " item"))
	if use.itemKey ~= key then
		use.itemKey = key
		use:SetAttribute("type", nil)
		use:SetAttribute("*type", nil)
		use:SetAttribute("item", nil)
		use:SetAttribute("*item", nil)
		use:SetAttribute("item2", nil)
		use:SetAttribute("*item2", nil)
		use:SetAttribute("item1", nil)
		use:SetAttribute("*item1", nil)
		use:SetAttribute("spell2", nil)
		use:SetAttribute("*spell2", nil)
		use:SetAttribute("clickbutton2", nil)
		use:SetAttribute("*clickbutton2", nil)
		use:SetAttribute("macrotext2", nil)
		use:SetAttribute("*macrotext2", nil)
		-- Left click while a spell wants an item (Feed Pet, a stone, a poison).
		use:SetAttribute("item1", where)
		use:SetAttribute("*item1", where)
		if game then
			-- The game's own slot. At the auction house it lists, and a bandage
			-- lets you pick a person.
			use:SetAttribute("forward", true)
			use:SetAttribute("type2", "click")
			use:SetAttribute("*type2", "click")
			use:SetAttribute("clickbutton2", game)
			use:SetAttribute("*clickbutton2", game)
		elseif atVendor then
			use:SetAttribute("forward", nil)
			use:SetAttribute("type2", "macro")
			use:SetAttribute("*type2", "macro")
			use:SetAttribute("macrotext2", "/use " .. where)
			use:SetAttribute("*macrotext2", "/use " .. where)
		else
			-- /use, not the "item" action. That action calls UseContainerItem,
			-- which this client blocks in combat. A secure macro is allowed.
			-- A bare "type" would also fire if a left click landed here.
			use:SetAttribute("forward", nil)
			use:SetAttribute("type2", "macro")
			use:SetAttribute("*type2", "macro")
			use:SetAttribute("macrotext2", "/use " .. where)
			use:SetAttribute("*macrotext2", "/use " .. where)
		end
	end
	-- A spell waiting for an item (Feed Pet, a sharpening stone, a poison, Disenchant): the
	-- left-click on the item has to be the secure button's too. Through the slot's own click
	-- it's addon code, and the game forbids it ("was blocked calling UseContainerItem()").
	local aiming = SpellCanTargetItem and SpellCanTargetItem() and true or false
	local mode = (aiming and "aim:" or "norm:") .. where
	if use.clickMode ~= mode then
		use.clickMode = mode
		use:SetAttribute("macrotext1", nil)
		use:SetAttribute("*macrotext1", nil)
		use:SetAttribute("clickbutton1", nil)
		use:SetAttribute("*clickbutton1", nil)
		use:SetAttribute("spell1", nil)
		use:SetAttribute("*spell1", nil)
		if aiming then
			use:SetAttribute("type1", "item")
			use:SetAttribute("*type1", "item")
			use:RegisterForClicks("LeftButtonDown", "LeftButtonUp", "RightButtonDown", "RightButtonUp")
			if use.SetPassThroughButtons then use:SetPassThroughButtons("MiddleButton") end
		else
			use:SetAttribute("type1", nil)
			use:SetAttribute("*type1", nil)
			use:RegisterForClicks("RightButtonDown", "RightButtonUp")
			if use.SetPassThroughButtons then use:SetPassThroughButtons("LeftButton", "MiddleButton") end
		end
	end
	-- A bag goes in a bag slot through UseContainerItem. /use with a bag and
	-- slot calls that. /equip and the item action call EquipItemByName, which
	-- tries to wear the bag as gear. The game's own bag buttons sit in frames
	-- this window parents to a hidden frame, so a secure click on one of those
	-- buttons does nothing. /use does not need that button, including for a
	-- bag sitting in the reagent bag. This addon's secure buttons act on the
	-- press while ActionButtonUseKeyDown is on, so the button has to hear
	-- RightButtonDown. RightButtonUp alone never runs the macro, and the slot
	-- swallows that press, so a health pot never runs. The release does not
	-- run the macro a second time. Pots stay on /use, and a vendor still sells.
	if not game and not atVendor and not aiming then
		local macro = "/use " .. where
		if use:GetAttribute("type2") ~= "macro" or use:GetAttribute("macrotext2") ~= macro then
			use:SetAttribute("forward", nil)
			use:SetAttribute("type", nil)
			use:SetAttribute("*type", nil)
			use:SetAttribute("type2", "macro")
			use:SetAttribute("*type2", "macro")
			use:SetAttribute("spell2", nil)
			use:SetAttribute("*spell2", nil)
			use:SetAttribute("clickbutton2", nil)
			use:SetAttribute("*clickbutton2", nil)
			use:SetAttribute("item2", nil)
			use:SetAttribute("*item2", nil)
			use:SetAttribute("macrotext2", macro)
			use:SetAttribute("*macrotext2", macro)
		end
		-- Always put Down back. A bag slot used to register RightButtonUp only,
		-- and a pooled button can keep that after the item in the slot changes.
		use.potClicks = true
		use:RegisterForClicks("RightButtonDown", "RightButtonUp")
		if use.SetPassThroughButtons then use:SetPassThroughButtons("LeftButton", "MiddleButton") end
	else
		use.potClicks = nil
		-- Vendor sell and bandage also act on the press. Leave
		-- aiming alone: that mode already registered left and right, down and up.
		if not aiming then
			use:RegisterForClicks("RightButtonDown", "RightButtonUp")
			if use.SetPassThroughButtons then use:SetPassThroughButtons("LeftButton", "MiddleButton") end
		end
	end
	-- Above the slot's quest, set, and auction paint. Those frames are on the
	-- slot. This button is DIALOG, and it has to be the frame that gets the click.
	use:SetFrameStrata("DIALOG")
	if use:GetFrameLevel() ~= 400 then use:SetFrameLevel(400) end
	if use.SetMouseMotionEnabled then use:SetMouseMotionEnabled(true) end
	use:Show()
end
local function refreshUses()
	if InCombatLockdown() then return end
	local host = useLayer()
	local bagHost = host.bags
	local bagsOpen, anyOpen = false, false
	for _, v in pairs(views) do
		if v.win and v.win:IsShown() then
			anyOpen = true
			if v.stackKey == "bags" then bagsOpen = true end
		end
	end
	-- The bag host, not each button. Hidden while the bags are closed so the
	-- buttons are off the screen, and still shown so a fight can reveal them.
	if bagHost then
		if bagsOpen then
			if not bagHost:IsShown() then bagHost:Show() end
		elseif bagHost:IsShown() then
			bagHost:Hide()
		end
	end
	if not anyOpen then
		for _, v in pairs(views) do
			for _, b in ipairs(v.pool) do
				if b.move and b.move:IsShown() then b.move:Hide() end
				if b.alt and b.alt:IsShown() then b.alt:Hide() end
				if b.farm and b.farm:IsShown() then b.farm:Hide() end
				if b.use and b.use:IsShown() and not b.keepUse then b.use:Hide() end
			end
		end
		if ns.PlaceBankBuy then ns.PlaceBankBuy() end
		return
	end
	local bankWin = _G.ZydeForeverBank
	if bankWin and bankWin:IsShown() and _G.BankFrame then
		if ns.ParkGameBank then ns.ParkGameBank(true) end
	end
	if ns.PlaceBankBuy then ns.PlaceBankBuy() end
	for _, v in pairs(views) do
		local n = v.used or 0
		local shown = v.win and v.win:IsShown()
		for i, b in ipairs(v.pool) do
			placeUse(b, shown and i <= n)
		end
	end
end
ns.BagUsesRefresh = refreshUses
altWatch:SetScript("OnUpdate", function()
	refreshUses()
	-- The split box can open without the cursor changing. Show the drop slot then too.
	local split = StackSplitFrame and StackSplitFrame:IsShown() and true or false
	if split ~= altWatch.splitOpen then
		altWatch.splitOpen = split
		for _, v in pairs(views) do
			if v.SyncDropSlot then v:SyncDropSlot() end
		end
	end
end)

function View:Label(i)
	if self.labels[i] then return self.labels[i] end
	local t = self.win.content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	t:SetJustifyH("LEFT")
	t:SetWordWrap(false)
	t:SetTextColor(0.85, 0.85, 0.85)
	self.labels[i] = t
	return t
end

function View:Head(i)
	if self.heads[i] then return self.heads[i] end
	local h = CreateFrame("Button", nil, self.win.content)
	h:SetSize(INNER_W, HEAD_H - 4)
	h.icon = h:CreateTexture(nil, "ARTWORK")
	h.icon:SetSize(14, 14)
	h.icon:SetPoint("LEFT", 0, 0)
	h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	h.text:SetPoint("LEFT", h.icon, "RIGHT", 4, 0)
	h.line = h:CreateTexture(nil, "ARTWORK")
	h.line:SetColorTexture(1, 0.82, 0, 0.25)
	h.line:SetHeight(1)
	h.line:SetPoint("LEFT", h.text, "RIGHT", 8, 0)
	h.line:SetPoint("RIGHT")
	local view = self
	h.fold = function(btn)
		if InCombatLockdown() then return end
		collapsed()[btn.section] = not collapsed()[btn.section] or nil
		for _, v in pairs(views) do v.dirty = true end
		view:Layout()
		if ns.RefreshBankMemory then ns.RefreshBankMemory() end
	end
	armFold(h)
	self.heads[i] = h
	return h
end

local function paintImportance(b, itemID)
	local bag, slot = b.bagID, b.GetID and b:GetID()
	if type(bag) ~= "number" and b.GetParent and b:GetParent() and b:GetParent().GetID then
		bag = b:GetParent():GetID()
	end
	local inSet = ns.BagSlotInEquipSet and ns.BagSlotInEquipSet(bag, slot)
	if not inSet and type(b.slots) == "table" and ns.BagSlotInEquipSet then
		for _, s in ipairs(b.slots) do
			if s and ns.BagSlotInEquipSet(s.bag, s.slot) then inSet = true break end
		end
	end
	if inSet then
		b.zydeImpColor = nil
		if b.impEdge then for _, t in ipairs(b.impEdge) do t:Hide() end end
		return
	end
	local n = bagOrderOn() and ns.BagMark(itemID)
	local m = n and MARKS[n]
	if not m then
		b.zydeImpColor = nil
		if b.impEdge then for _, t in ipairs(b.impEdge) do t:Hide() end end
		return
	end
	b.zydeImpColor = m
	if not b.impEdge then
		b.impEdge = ns.newEdges(b, "OVERLAY", 6)
		ns.placeEdges(b.impEdge, b, 0, 2)
	end
	for _, t in ipairs(b.impEdge) do
		t:SetColorTexture(m.r, m.g, m.b, 1)
		t:Show()
	end
end

local function bagCaption(bag)
	if bag == 0 then return "Backpack" end
	if isKeyring(bag) then return "Keys" end
	if HAS_REAGENT and bag == REAGENT_BAG then return "Reagent" end
	if BANK_MAIN and bag == BANK_MAIN then return "Bank" end
	local inv = invSlot(bag)
	local name = inv and GetInventoryItemName and GetInventoryItemName("player", inv)
	if type(name) == "string" and not ns.isSecret(name) and name ~= "" then return name end
	if isBankBag(bag) then return "Bank bag" end
	return "Bag " .. tostring(bag)
end

-- "12/16": filled slots over how many the bag holds. An empty slot is unused.
local function slotCountText(bag)
	local n = numSlots(bag)
	if n <= 0 then return nil end
	local free = plainNum(C_Container.GetContainerNumFreeSlots(bag))
	return math.max(0, n - free) .. "/" .. n
end
local function bagCountLabel(bag)
	local fill = slotCountText(bag)
	if not fill then return bagCaption(bag) end
	return bagCaption(bag) .. "  " .. fill
end

function View:Paint(b)
	local parent = b:GetParent()
	local bag = parent and parent.GetID and parent:GetID()
	local slot = b:GetID()
	-- Bag 0 is the backpack. A truthiness check would skip it.
	local info
	if type(bag) == "number" and type(slot) == "number" then
		info = C_Container.GetContainerItemInfo(bag, slot)
	end
	-- A drag clears the icon, and the button can still be marked empty from
	-- the last layout. Read the slot itself so a drop shows what landed.
	if info and ns.isSecret(info) then return end
	local hasItem = info and info.itemID and not ns.isSecret(info.itemID)
	-- Same stale flag as the move cover. The icon already follows the slot.
	if hasItem then b.empty = false
	elseif not cursorHolding() then b.empty = true end
	if not hasItem then
		setNew(b, false)
		setBang(b, false)
		setMarks(b, nil)
		local tex = b.emptyTex
		if b.realSlot and not tex and type(bag) == "number" then
			local _, fam = C_Container.GetContainerNumFreeSlots(bag)
			tex = emptyTexture(bag, isOrdinaryBag(bag, plainNum(fam)))
		end
		SetItemButtonTexture(b, (b.empty or b.realSlot) and tex or nil)
		SetItemButtonCount(b, b.empty and b.emptyCount or 0)
		SetItemButtonDesaturated(b, false)
		if SetItemButtonQuality then pcall(SetItemButtonQuality, b, nil) end
		if b.cd then b.cd:Hide() end
		paintImportance(b, nil)
		if ns.MarkBagEquipSet then ns.MarkBagEquipSet(b) end
		if ns.MarkBagQuest then ns.MarkBagQuest(b) end
		if ns.MarkBagAuctionDash then ns.MarkBagAuctionDash(b) end
		if b.countText then
			local n = tonumber(b.emptyCount) or 0
			if n > 0 and b.emptyOrdinary then b.countText:SetTextColor(freeColor(n))
			else b.countText:SetTextColor(1, 1, 1) end
		end
		b:SetAlpha(1)
		return
	end
	if b.countText then b.countText:SetTextColor(1, 1, 1) end
	SetItemButtonTexture(b, info.iconFileID)
	-- A merged tile counts every stack of the item, read fresh (stacks change in a fight too).
	local total = info.stackCount
	if ns.isSecret(total) or type(total) ~= "number" then total = 1 end
	if b.slots and #b.slots > 1 then
		total = 0
		for _, s in ipairs(b.slots) do
			local other = C_Container.GetContainerItemInfo(s.bag, s.slot)
			local n = other and other.stackCount
			if other and other.itemID == info.itemID and not ns.isSecret(other.itemID) then
				if ns.isSecret(n) or type(n) ~= "number" then n = 1 end
				total = total + n
			end
		end
	end
	SetItemButtonCount(b, total)
	local locked = info.isLocked
	if ns.isSecret(locked) then locked = false end
	SetItemButtonDesaturated(b, locked and true or false)
	if SetItemButtonQuality then pcall(SetItemButtonQuality, b, info.quality, info.hyperlink) end
	setNew(b, isNewItem(bag, slot), info.quality)
	setBang(b, startsQuest(bag, slot))
	setMarks(b, info)
	if b.cd and C_Container.GetContainerItemCooldown then
		local start, dur, enable = C_Container.GetContainerItemCooldown(bag, slot)
		if CooldownFrame_Set then pcall(CooldownFrame_Set, b.cd, start, dur, enable) end
	end
	local text = self.win.search and self.win.search:GetText() or ""
	local lit = text == "" or nameOf(info):lower():find(text:lower(), 1, true) ~= nil
	-- Hovering a bag in the bag row lights up only what's in that bag.
	if self.hoverBag then
		local inBag = false
		for _, s in ipairs(b.slots or { { bag = bag } }) do
			if s.bag == self.hoverBag then inBag = true break end
		end
		if not inBag then lit = false end
	end
	b:SetAlpha(lit and 1 or 0.25)
	paintImportance(b, info.itemID)
	if ns.MarkBagEquipSet then ns.MarkBagEquipSet(b, bag, slot) end
	if ns.MarkBagQuest then ns.MarkBagQuest(b, bag, slot) end
	if ns.MarkBagAuctionDash then ns.MarkBagAuctionDash(b, bag, slot) end
end

local restacking = false
function View:Repaint()
	-- Restack moves one item at a time. Painting every slot between those
	-- moves is what made bag-order Restack crawl. The finish path paints once.
	if restacking then return end
	for i = 1, self.used do self:Paint(self.pool[i]) end
end

-- Use the same capacity and warning colors for bags, the bank and its last visit.
local function storageTitle(name, free, slots, extra, tabNote)
	free = type(free) == "number" and free or 0
	slots = type(slots) == "number" and slots or 0
	local usage = usageLabel(free, slots)
	local count
	if slots > 0 and free > 0 then
		local color = free <= 5 and "ff9926" or "65e6ad"
		count = " |cffd9d9d9" .. usage .. "|r  |cff" .. color .. free .. " free|r"
	else
		local r, g, bl = freeColor(free)
		count = string.format("  |cff%02x%02x%02x%s|r", r * 255, g * 255, bl * 255, usage)
	end
	local more = {}
	for _, kind in ipairs({ "reagent", "ammo", "soul", "special" }) do
		local n = extra and extra[kind]
		if type(n) == "number" and n > 0 then more[#more + 1] = n .. " " .. kind end
	end
	if type(tabNote) == "string" and tabNote ~= "" then more[#more + 1] = tabNote end
	local tail = #more > 0 and ("  |cff888888· " .. table.concat(more, " · ") .. "|r") or ""
	return name .. count .. tail
end

function View:SetTitle()
	self.win.title:SetText(storageTitle(self.titleText, self.free, self.slots, self.extraFree, self.tabNote))
end

function View:ContentTop()
	local row = 0
	if self.bagRowShown and self.bagRowShown() then row = (self.bagRowHeight or S) + 8 end
	return 34 + (self.headerExtra or 0) + row
end

local specialMoves
function bagColor.setInner(view, inner)
	view.innerW = inner
	view.win:SetWidth(inner + PAD * 2)
	view.win.content:SetWidth(inner)
	if view.win.bagRow then view.win.bagRow:SetWidth(inner) end
	if view.win.title then
		view.win.title:SetWidth(math.max(80, inner - 105 - 6 - 24 - 40 - 26))
	end
	if view.win.Flow then view.win.Flow() end
end

-- Place color sections left to right, wrapping when the row is full.
-- apply false only measures the height.
function bagColor.placeSections(view, groups, inner, apply)
	local colsMax = math.max(1, math.floor((inner + GAP) / (S + GAP)))
	local used, headUsed, y = 0, 0, 0
	local x, rowH = 0, 0
	local slots = apply and {} or nil
	local content = view.win.content
	for _, name in ipairs(bagColor.sectionOrder()) do
		local group = groups[name]
		if group and #group.list > 0 then
			local folded = collapsed()["bag:" .. name]
			local cols = math.min(#group.list, colsMax)
			local label = bagColor.sectionLabel(name)
			local blockW = math.max(cols * (S + GAP) - GAP, 18 + #label * 7)
			if blockW > inner then blockW = inner end
			if x > 0 and x + blockW > inner then
				y = y + rowH + 8
				x, rowH = 0, 0
			end
			local blockH = HEAD_H
			if not folded then
				blockH = blockH + math.ceil(#group.list / cols) * (S + GAP) - GAP
			end
			if apply then
				headUsed = headUsed + 1
				local h = view:Head(headUsed)
				h.section = "bag:" .. name
				h:SetWidth(blockW)
				local r, g, b = bagColor.sectionTint(name)
				local shown = (name == "Empty" and group.emptyCount) or #group.list
				h.text:SetText(label .. (folded and ("  |cff888888(" .. shown .. ")|r") or ""))
				h.text:SetTextColor(r, g, b)
				h.icon:SetTexture(folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
				h:ClearAllPoints()
				h:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
				h:Show()
				if not folded then
					for i, e in ipairs(group.list) do
						used = used + 1
						local btn = view:Button(used)
						btn:SetParent(view:Holder(e.bag))
						btn:SetFrameLevel((view.win:GetFrameLevel() or 1) + 4)
						btn:SetID(e.slot)
						btn.bagID = e.bag
						btn.realSlot = true
						btn.empty = not e.filled
						if e.filled then
							btn.emptyTex, btn.emptyCount, btn.emptyOrdinary = nil, nil, nil
							btn.slots = { { bag = e.bag, slot = e.slot } }
							btn.perma = ns.IsPerma(e.info.itemID)
						else
							btn.emptyTex, btn.emptyCount, btn.emptyOrdinary = e.tex, e.emptyCount or 0, e.ordinary
							btn.slots = nil
							btn.perma = false
						end
						local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
						btn:ClearAllPoints()
						btn:SetPoint("TOPLEFT", content, "TOPLEFT", x + col * (S + GAP), -(y + HEAD_H + row * (S + GAP)))
						btn:Show()
						view:Paint(btn)
						slots[bagColor.slotKey(e.bag, e.slot)] = name
					end
				else
					for _, e in ipairs(group.list) do
						slots[bagColor.slotKey(e.bag, e.slot)] = name
					end
				end
			end
			rowH = math.max(rowH, blockH)
			x = x + blockW + GROUP_GAP
		end
	end
	if rowH > 0 then y = y + rowH end
	return y, used, headUsed, slots
end

function View:Layout()
	if InCombatLockdown() then self.dirty = true return end
	self.dirty = false
	local data, free, extra, reserve, slots, saved = gather(self.bags(), self.stackKey)
	if self.omitKeys and self.omitKeys() and data.General then data.General.Keys = nil end
	self.free, self.extraFree, self.slots = free, extra, slots
	self:SetTitle()
	-- "Restack +3": slots a click would free, from joining stacks and from
	-- moving an item into the special bag that takes it.
	local rb = self.win.restackBtn
	if rb then
		local n = (saved or 0) + specialMoves(self.bags())
		local ordering = bagOrderOn() and (self.stackKey == "bags" or self.stackKey == "bank")
		-- Sorted view: hide it when a click would free no slots.
		-- Bag order groups the window by color on its own, so Restack stays
		-- for joining stacks.
		if n > 0 then rb:SetText("Restack +" .. n) rb:Show()
		elseif ordering then rb:SetText("Restack") rb:Show()
		else rb:Hide() end
		self.win.Flow()
	end
	local used, labelUsed, headUsed = 0, 0, 0
	local y = 0
	local content = self.win.content
	-- Bag order: the whole window is grouped by color. A mark moves the item
	-- into that section when Alt is released. Empty bag slots collapse to one
	-- tile with the free count, and empty reagent slots do the same in Reagents.
	-- Sections sit side by side, and the window widens if the stack would be
	-- taller than the screen.
	local plain = bagOrderOn() and (self.stackKey == "bags" or self.stackKey == "bank")
	if plain then
		local groups = {}
		local hold = bagColor.altHeld() and self.colorHold or nil
		for _, bag in ipairs(self.bags()) do
			local n = numSlots(bag)
			if n > 0 then
				local _, fam = C_Container.GetContainerNumFreeSlots(bag)
				local ordinary = isOrdinaryBag(bag, tonumber(fam) or 0)
				local tex = emptyTexture(bag, ordinary)
				for slot = 1, n do
					local info = C_Container.GetContainerItemInfo(bag, slot)
					local name = bagColor.slotGroup(bag, slot, info)
					if hold then
						local kept = hold[bagColor.slotKey(bag, slot)]
						if kept then name = kept end
					end
					local group = groups[name]
					if not group then
						group = { name = name, list = {} }
						groups[name] = group
					end
					local filled = info and not ns.isSecret(info) and info.itemID and not ns.isSecret(info.itemID)
					group.list[#group.list + 1] = {
						bag = bag, slot = slot, info = info, filled = filled,
						tex = tex, ordinary = ordinary,
					}
				end
			end
		end
		for _, group in pairs(groups) do bagColor.sortGroup(group.list) end
		bagColor.collapseEmpties(groups)
		local sh = UIParent:GetHeight()
		if ns.isSecret(sh) or type(sh) ~= "number" then sh = 768 end
		local chrome = self:ContentTop() + 2 + (self.win.foot or 34) + PAD
		local maxH = math.max(120, sh - chrome - 16)
		local cols = COLS
		local maxCols = bagColor.maxCols()
		local inner = bagColor.innerForCols(cols)
		local height = bagColor.placeSections(self, groups, inner, false)
		while height > maxH and cols < maxCols do
			cols = cols + 1
			inner = bagColor.innerForCols(cols)
			height = bagColor.placeSections(self, groups, inner, false)
		end
		bagColor.setInner(self, inner)
		local slots
		y, used, headUsed, slots = bagColor.placeSections(self, groups, inner, true)
		self.colorSlots = slots
	else
		bagColor.setInner(self, INNER_W)
		self.colorSlots = nil
		self.colorHold = nil
	-- Categorized bags have no per-bag heading. A short line still names the
	-- backpack and each equipped bag, with used/capacity beside it.
	if self.stackKey == "bags" then
		local x, placed = 0, false
		for _, bag in ipairs(self.bags()) do
			if numSlots(bag) > 0 and not isKeyring(bag) and (bag == 0 or isEquippedBag(bag)) then
				labelUsed = labelUsed + 1
				local l = self:Label(labelUsed)
				l:SetText(bagCountLabel(bag))
				local w = math.max(40, math.ceil(l:GetStringWidth() or 0) + 14)
				if x > 0 and x + w > INNER_W then
					x = 0
					y = y + LABEL_H
				end
				l:ClearAllPoints()
				l:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
				l:SetWidth(math.min(w, INNER_W))
				l:Show()
				x = x + w
				placed = true
			end
		end
		if placed then y = y + LABEL_H + 6 end
	end
	for _, sec in ipairs(SECTIONS) do
		local groups = data[sec]
		local order = groupOrder(sec, groups)
		if #order > 0 then
			headUsed = headUsed + 1
			local h = self:Head(headUsed)
			h:SetWidth(INNER_W)
			h.section = sec
			local folded = collapsed()[sec]
			local n = 0
			for _, g in ipairs(order) do n = n + #groups[g] end
			h.text:SetText(sec .. (folded and ("  |cff888888(" .. n .. ")|r") or ""))
			h.text:SetTextColor(1, 0.82, 0)
			h.icon:SetTexture(folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
			h:Show()
			y = y + HEAD_H
			if not folded then
				local x, rowH = 0, 0
				for _, g in ipairs(order) do
					local list = groups[g]
					local cols = math.min(#list, COLS)
					local w = cols * (S + GAP) - GAP
					if x > 0 and x + w > INNER_W then
						x = 0
						y = y + rowH + 6
						rowH = 0
					end
					local labelH = sec == "Recent" and 0 or LABEL_H
					if labelH > 0 then
						labelUsed = labelUsed + 1
						local l = self:Label(labelUsed)
						l:ClearAllPoints()
						l:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
						l:SetWidth(math.max(w, S))
						l:SetText(g)
						l:Show()
					end
					for i, e in ipairs(list) do
						used = used + 1
						local b = self:Button(used)
						b:SetParent(self:Holder(e.bag))
						-- (a moved button keeps its old level: put it back above the window,
						-- or it draws under the window's background, faded and unclickable)
						b:SetFrameLevel((self.win:GetFrameLevel() or 1) + 4)
						b:SetID(e.slot)
						b.bagID = e.bag
						b.empty = e.empty
						b.emptyTex, b.emptyCount, b.emptyOrdinary = e.tex, e.count, e.ordinary
						b.slots = e.slots
						b.perma = not e.empty and ns.IsPerma(e.info and e.info.itemID)
						b.realSlot = false
						local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
						b:ClearAllPoints()
						b:SetPoint("TOPLEFT", content, "TOPLEFT", x + col * (S + GAP), -(y + labelH + row * (S + GAP)))
						b:Show()
						self:Paint(b)
					end
					local rows = math.ceil(#list / cols)
					rowH = math.max(rowH, labelH + rows * (S + GAP) - GAP)
					x = x + w + GROUP_GAP
				end
				y = y + rowH + 10
			end
		end
	end
	end
	-- Bottom left, only while dragging or splitting: a New Item header and one
	-- real free slot. Bag order already shows one empty tile with the free
	-- count, so it has no pinned drop slot. Kept in the pool either way so a
	-- fight can show it without laying the window out again.
	self.baseY = y
	self.reserve = plain and nil or reserve
	if reserve and not plain then
		local h = self:DropHead()
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
		used = used + 1
		local b = self:Button(used)
		b:SetParent(self:Holder(reserve.bag))
		b:SetFrameLevel((self.win:GetFrameLevel() or 1) + 4)
		b:SetID(reserve.slot)
		b.bagID = reserve.bag
		b.empty = true
		b.emptyTex, b.emptyCount, b.emptyOrdinary = reserve.tex, reserve.count, reserve.ordinary
		b.slots = nil
		b.perma = false
		b.realSlot = false
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(y + HEAD_H))
		self:Paint(b)
		self.dropButton = b
		local show = wantDropSlot()
		h:SetShown(show)
		b:SetShown(show)
		if show then y = y + HEAD_H + S end
	else
		if self.dropHead then self.dropHead:Hide() end
		self.dropButton = nil
	end
	self.used = used
	self.holdSig = self:ItemSig()
	for i = used + 1, #self.pool do self.pool[i]:Hide() end
	for i = labelUsed + 1, #self.labels do self.labels[i]:Hide() end
	for i = headUsed + 1, #self.heads do self.heads[i]:Hide() end
	content:SetHeight(math.max(10, y))
	self.win:SetHeight(y + self:ContentTop() + 2 + (self.win.foot or 34) + PAD)
	refreshAltCovers()
	refreshUses()
end

-- "New Item" is not a folding section. It only labels the drop slot.
function View:DropHead()
	if self.dropHead then return self.dropHead end
	local h = CreateFrame("Frame", nil, self.win.content)
	h:SetSize(INNER_W, HEAD_H - 4)
	h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	h.text:SetPoint("LEFT", 0, 0)
	h.text:SetText("New Item")
	h.line = h:CreateTexture(nil, "ARTWORK")
	h.line:SetColorTexture(1, 0.82, 0, 0.25)
	h.line:SetHeight(1)
	h.line:SetPoint("LEFT", h.text, "RIGHT", 8, 0)
	h.line:SetPoint("RIGHT")
	h:Hide()
	self.dropHead = h
	return h
end

-- Show or hide the drop row without sorting again. Safe in a fight: the row
-- was already built, and this frame is not protected.
function View:SyncDropSlot()
	if not self.win or not self.win:IsShown() then return end
	if not self.dropButton or not self.reserve then return end
	local show = wantDropSlot()
	if self.dropHead:IsShown() == show and self.dropButton:IsShown() == show then return end
	self.dropHead:SetShown(show)
	self.dropButton:SetShown(show)
	local y = self.baseY or 0
	if show then y = y + HEAD_H + S end
	self.win.content:SetHeight(math.max(10, y))
	self.win:SetHeight(y + self:ContentTop() + 2 + (self.win.foot or 34) + PAD)
	if not InCombatLockdown() then refreshUses() end
end

-- Which items sit in which slots. Used while the bank is open so a real
-- move lays the bags out again, and a bag event that changed nothing does not.
function View:ItemSig()
	local parts = {}
	local bags = self.bags and self.bags()
	if type(bags) ~= "table" then return "" end
	for _, bag in ipairs(bags) do
		for slot = 1, numSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and not ns.isSecret(info) then
				local id = info.itemID
				if id and not ns.isSecret(id) then
					local n = info.stackCount
					if ns.isSecret(n) or type(n) ~= "number" then n = 1 end
					parts[#parts + 1] = bag .. ":" .. slot .. "=" .. id .. "x" .. n
				end
			end
		end
	end
	return table.concat(parts, ";")
end

-- Bags changed: lay out again soon (or repaint only, in a fight).
function View:Changed()
	self.dirty = true
	if not self.win:IsShown() then return end
	if restacking then return end
	if InCombatLockdown() then self:Repaint() return end
	if self.pending then return end
	self.pending = true
	-- (a short wait gathers a burst of bag, quest and item-info events into one re-sort)
	C_Timer.After(0.2, function()
		self.pending = false
		if restacking then return end
		if self.win:IsShown() and self.dirty and not InCombatLockdown() then self:Layout() end
	end)
end

function View:PlaceContent()
	self.win.content:ClearAllPoints()
	self.win.content:SetPoint("TOPLEFT", PAD, -self:ContentTop())
	if self.win.bagRow then self.win.bagRow:SetShown(self.bagRowShown and self.bagRowShown() or false) end
end

function View:SavePos()
	local r, b = self.win:GetRight(), self.win:GetBottom()
	if ns.isSecret(r) or ns.isSecret(b) or type(r) ~= "number" or type(b) ~= "number" then return end
	db()[self.posKey] = { x = r, y = b }
end

function View:Place()
	local w = self.win
	w:ClearAllPoints()
	local p = db()[self.posKey]
	if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then
		local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
		local off = type(sw) == "number" and type(sh) == "number" and (p.x < 60 or p.y < 40 or p.x > sw + 20 or p.y > sh + 20)
		if not off then
			w:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", p.x, p.y)
			return
		end
	end
	-- Not bag order, and there is no bank-docking checkbox. Until a drag
	-- saves bankPos, the bank sits left of the bags, tops aligned, 8px away.
	if self.posKey == "bankPos" then
		local bags = _G.ZydeForeverBags
		if bags and bags.view and bags.GetNumPoints and bags:GetNumPoints() == 0 then
			bags.view:Place()
		end
		if bags and bags.GetNumPoints and bags:GetNumPoints() > 0 then
			w:SetPoint("TOPRIGHT", bags, "TOPLEFT", -8, 0)
			return
		end
	end
	w:SetPoint(unpack(self.defaultPoint))
end

-- Your gold, for the bottom-right corner: 14g 71s 18c with the coin icons.
local function coin(n, icon) return n .. "|TInterface\\MoneyFrame\\" .. icon .. ":12:12:2:0|t" end
local function moneyText(c)
	c = c or ns.safe(GetMoney)
	if ns.isSecret(c) or type(c) ~= "number" then return "" end
	local g, sv, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = coin(g, "UI-GoldIcon") end
	if g > 0 or sv > 0 then parts[#parts + 1] = coin(sv, "UI-SilverIcon") end
	parts[#parts + 1] = coin(cp, "UI-CopperIcon")
	return table.concat(parts, "  ")
end

local function smallButton(parent, text, w, tipTitle, tipText)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w, 20)
	b:SetText(text)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(tipTitle)
		GameTooltip:AddLine(tipText, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function newView(o)
	local v = setmetatable(o, View)
	v.holders, v.pool, v.heads, v.labels = {}, {}, {}, {}
	v.used, v.dirty = 0, true
	local win = CreateFrame("Frame", o.frameName, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	v.win = win
	win:SetWidth(INNER_W + PAD * 2)
	win:SetHeight(200)
	-- Above the reminder icons (which sit in HIGH), so a reminder by your
	-- character never draws on top of your bags.
	win:SetFrameStrata("HIGH")
	win:SetFrameLevel(60)
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:EnableMouse(true)
	win:SetMovable(true)
	win:RegisterForDrag("LeftButton")
	-- The window stays put in a fight. The use buttons over the slots are
	-- locked then, and moving the window would leave those clicks behind.
	win:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
	win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() v:SavePos() end)
	win:HookScript("OnHide", function()
		if v.stackKey ~= "bags" or InCombatLockdown() then return end
		local host = useLayer()
		-- A blocked hide here used to abort Escape's close, and the other
		-- windows stayed open. The host is protected, so a refused hide
		-- must not escape this script. In a fight the secure hide wrap
		-- takes the host down, because this script cannot.
		if host.bags and host.bags:IsShown() then pcall(host.bags.Hide, host.bags) end
	end)
	if win.SetBackdrop then
		win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		win:SetBackdropColor(0.06, 0.06, 0.07, 0.95)
		win:SetBackdropBorderColor(0, 0, 0, 1)
	end
	tinsert(UISpecialFrames, o.frameName)
	win:Hide()

	win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	win.title:SetPoint("TOPLEFT", PAD, -9)
	-- Fenced to the space left of the bag-row button and the search box: a
	-- longer line ("30 free · 12 reagent") cuts off there instead of running under them.
	win.title:SetWidth(INNER_W - 140 - 6 - 24 - 40)
	win.title:SetJustifyH("LEFT")
	win.title:SetWordWrap(false)
	win.close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	win.close:SetPoint("TOPRIGHT", 2, 2)
	win.close:SetScript("OnClick", function() win:Hide() end)

	local ok, search = pcall(CreateFrame, "EditBox", nil, win, "SearchBoxTemplate")
	if not ok or not search then search = CreateFrame("EditBox", nil, win, "InputBoxTemplate") end
	search:SetSize(140, 20)
	search:SetAutoFocus(false)
	search:SetPoint("RIGHT", win.close, "LEFT", -6, 0)
	search:HookScript("OnTextChanged", function() v:Repaint() end)
	search:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	win.search = search

	win.content = CreateFrame("Frame", nil, win)
	win.content:SetWidth(INNER_W)
	win.content:SetHeight(10)

	win.money = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	win.money:SetPoint("BOTTOMRIGHT", -PAD, 12)
	-- Two rows when more than one button is showing. The lower row stops
	-- before the gold, so the coins stay in the bottom-right corner.
	win.buttons = {}
	win.foot = 34
	function win.Flow()
		local shown = {}
		for _, b in ipairs(win.buttons) do
			if b:IsShown() then shown[#shown + 1] = b end
		end
		local n = #shown
		local gap, rowH = 4, 24
		local goldW = win.money:GetStringWidth() or 0
		if ns.isSecret(goldW) or type(goldW) ~= "number" or goldW < 70 then goldW = 120 end
		local right = PAD + INNER_W
		local lowRight = right - goldW - 8
		local rows = (n > 1) and 2 or 1
		local split = (rows == 2) and math.ceil(n / 2) or n
		local function place(i0, i1, y, maxX)
			local x = PAD
			for i = i0, i1 do
				local b = shown[i]
				b:ClearAllPoints()
				b:SetPoint("BOTTOMLEFT", math.min(x, math.max(PAD, maxX - (b:GetWidth() or 0))), y)
				x = x + (b:GetWidth() or 0) + gap
			end
		end
		if rows == 2 then
			place(1, split, 8 + rowH, right)
			if split < n then place(split + 1, n, 8, lowRight) end
		elseif n == 1 then
			place(1, 1, 8, lowRight)
		end
		win.foot = (rows == 2) and 56 or 34
	end
	function win.AddButton(text, w, tipTitle, tipText, onClick)
		local b = smallButton(win, text, w, tipTitle, tipText)
		b:SetScript("OnClick", onClick)
		win.buttons[#win.buttons + 1] = b
		win.Flow()
		return b
	end
	win.view = v
	views[#views + 1] = v
	return v
end

---------------------------------------------------------------------------
-- Restack. Joins part stacks (two stacks of 12 linen become one of 24), and
-- moves an item into the special bag that accepts it when that bag has a
-- free slot: a reagent in the backpack, with room in the reagent bag.
-- One move at a time, out of combat.
---------------------------------------------------------------------------
local function itemFamily(itemID)
	if ns.isSecret(itemID) or type(itemID) ~= "number" then return nil end
	local fam
	if C_Item and C_Item.GetItemFamily then fam = ns.safe(C_Item.GetItemFamily, itemID)
	elseif GetItemFamily then fam = ns.safe(GetItemFamily, itemID) end
	if ns.isSecret(fam) or type(fam) ~= "number" then return nil end
	return fam
end

local function fitsSpecial(itemFam, bagFam)
	if not itemFam or itemFam == 0 or not bagFam or bagFam == 0 then return false end
	if not bit or not bit.band then return false end
	return bit.band(itemFam, bagFam) ~= 0
end

-- The reagent bag takes an item the game has marked as a crafting reagent,
-- and only when that item also matches the bag's own family (an herb bag in
-- that slot still refuses cloth). Class 5 is wider than that mark, and item
-- family alone is wider still. Either one was enough for the bag to refuse
-- the move. nil means the item is not loaded yet, so a sort must not try it.
local function markedReagent(id)
	if not id or ns.isSecret(id) or type(id) ~= "number" then return false end
	if C_Item and C_Item.IsItemCraftingReagent then
		local ok, v = pcall(C_Item.IsItemCraftingReagent, id)
		if ok and v and not ns.isSecret(v) then return true end
	end
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not get then return nil end
	local ok, name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, reagent = pcall(get, id)
	if not ok then return nil end
	if name == nil or ns.isSecret(name) then
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
		return nil
	end
	if ns.isSecret(reagent) then return nil end
	return reagent and true or false
end

function canEnterReagentBag(id)
	local marked = markedReagent(id)
	if marked == nil then return nil end
	if not marked or not HAS_REAGENT then return false end
	local _, bagFam = C_Container.GetContainerNumFreeSlots(REAGENT_BAG)
	bagFam = plainNum(bagFam)
	if bagFam == 0 then return true end
	return fitsSpecial(itemFamily(id), bagFam)
end

local function bagFamilies(bags)
	local fam = {}
	for _, bag in ipairs(bags) do
		local _, f = C_Container.GetContainerNumFreeSlots(bag)
		if ns.isSecret(f) or type(f) ~= "number" then f = 0 end
		fam[bag] = f
	end
	return fam
end

local function freeSlot(bag)
	for slot = 1, numSlots(bag) do
		if not slotTaken(bag, slot) then return slot end
	end
end

-- The bank window is ours, so a right-click cannot ask the game's bag slot to
-- move the item. Pick it up and put it down on the other side, the same move
-- Restack uses. One stack per click: the slot this tile actually is.
function transferAtBank(b)
	if not bankVisit() then return false end
	if MerchantFrame and MerchantFrame:IsShown() then return false end
	if auctionHouseOpen() then return false end
	if cursorHolding() then return true end
	local bag = b.bagID
	if type(bag) ~= "number" and b.GetParent and b:GetParent() and b:GetParent().GetID then
		bag = b:GetParent():GetID()
	end
	local slot = b.GetID and b:GetID()
	if ns.isSecret(bag) or ns.isSecret(slot) or type(bag) ~= "number" or type(slot) ~= "number" then return true end
	local info = C_Container.GetContainerItemInfo(bag, slot)
	if ns.isSecret(info) or type(info) ~= "table" or ns.isSecret(info.itemID) or type(info.itemID) ~= "number" then return true end
	if not ns.isSecret(info.isLocked) and info.isLocked then return true end
	local intoBank = not isBankBag(bag)
	local dests = intoBank and bankBags() or myBags()
	local id = info.itemID
	local count = info.stackCount
	if ns.isSecret(count) or type(count) ~= "number" then count = 1 end
	local max = stackSize(id) or count
	local destBag, destSlot
	if max > count then
		for _, dst in ipairs(dests) do
			if not isKeyring(dst) then
				for s = 1, numSlots(dst) do
					local other = C_Container.GetContainerItemInfo(dst, s)
					local oid = type(other) == "table" and other.itemID
					local locked = false
					if type(other) == "table" and not ns.isSecret(other.isLocked) and other.isLocked then locked = true end
					if not ns.isSecret(oid) and oid == id and not locked then
						local n = other.stackCount
						if ns.isSecret(n) or type(n) ~= "number" then n = 1 end
						if n < max then
							destBag, destSlot = dst, s
							break
						end
					end
				end
			end
			if destBag then break end
		end
	end
	if not destBag then
		local kind = itemFamily(id)
		local best = 0
		for _, dst in ipairs(dests) do
			if not isKeyring(dst) then
				local _, fam = C_Container.GetContainerNumFreeSlots(dst)
				fam = plainNum(fam)
				local rank = 0
				if not (HAS_REAGENT and dst == REAGENT_BAG and canEnterReagentBag(id) ~= true) then
					rank = (fam == 0 and 1) or (fitsSpecial(kind, fam) and 2) or 0
				end
				if rank > best then
					local s = freeSlot(dst)
					if s then destBag, destSlot, best = dst, s, rank end
				end
			end
		end
	end
	if not destBag then
		print(P .. (intoBank and "the bank is full" or "your bags are full"))
		return true
	end
	C_Container.PickupContainerItem(bag, slot)
	if not cursorHolding() then
		print(P .. "that item didn't move")
		return true
	end
	C_Container.PickupContainerItem(destBag, destSlot)
	if cursorHolding() then
		C_Container.PickupContainerItem(bag, slot)
		print(P .. "that item can't go there")
	end
	return true
end

-- How many items would move into a special bag that has room for them.
function specialMoves(bags)
	local fam = bagFamilies(bags)
	local room = {}
	for _, bag in ipairs(bags) do
		if not isKeyring(bag) and fam[bag] ~= 0 then
			local free = plainNum(C_Container.GetContainerNumFreeSlots(bag))
			if free > 0 then room[bag] = free end
		end
	end
	if not next(room) then return 0 end
	local n = 0
	for _, bag in ipairs(bags) do
		if not isKeyring(bag) then
			for slot = 1, numSlots(bag) do
				local info = C_Container.GetContainerItemInfo(bag, slot)
				local id = info and info.itemID
				if id and not ns.isSecret(id) and not fitsSpecial(itemFamily(id), fam[bag]) then
					local kind = itemFamily(id)
					for dst, left in pairs(room) do
						local reagentOk = not (HAS_REAGENT and dst == REAGENT_BAG) or canEnterReagentBag(id) == true
						if left > 0 and reagentOk and fitsSpecial(kind, fam[dst]) then
							room[dst] = left - 1
							n = n + 1
							break
						end
					end
				end
			end
		end
	end
	return n
end

-- Bag order used to pack slots by color. The window now groups by color on
-- its own, so Restack no longer rearranges those slots. This planner stays
-- for a bank or bag pack if that path is turned back on.
-- A set item is never given a color category. Only an item the reagent bag will accept goes
-- there, and only while it has room. Everything else packs from the backpack
-- forward, so empty slots are the last slots and a later bag can be empty.
local function orderMove(bags, refused)
	refused = refused or {}
	local fam = bagFamilies(bags)
	local reagentBag
	if HAS_REAGENT and numSlots(REAGENT_BAG) > 0 then reagentBag = REAGENT_BAG end
	local function readItem(bag, slot)
		local info = C_Container.GetContainerItemInfo(bag, slot)
		if not info or ns.isSecret(info) then return nil end
		local id = info.itemID
		-- isSecret first: a secret item id cannot be tested with `not`.
		if ns.isSecret(id) or id == nil then return nil end
		local n = info.stackCount
		if ns.isSecret(n) or type(n) ~= "number" then n = 1 end
		if not ns.isSecret(info.isLocked) and info.isLocked then return "locked" end
		info.bag, info.slot = bag, slot
		local q = info.quality
		return {
			bag = bag, slot = slot, id = info.itemID, n = n, info = info,
			name = nameOf(info),
			q = (not ns.isSecret(q) and type(q) == "number") and q or 0,
		}
	end
	local function sig(id, n) return id .. ":" .. n end
	local normal, reagentSlots, items = {}, {}, {}
	local cur, at = {}, {}
	local function key(bag, slot) return bag .. ":" .. slot end
	for _, bag in ipairs(bags) do
		if not isKeyring(bag) then
			local isReagent = reagentBag and bag == reagentBag
			if isReagent or (fam[bag] or 0) == 0 then
				local slots = isReagent and reagentSlots or normal
				for slot = 1, numSlots(bag) do
					slots[#slots + 1] = { bag = bag, slot = slot }
					local it = readItem(bag, slot)
					if it == "locked" then return "locked" end
					local s = it and sig(it.id, it.n) or false
					cur[key(bag, slot)] = s
					if s then
						at[s] = at[s] or {}
						at[s][#at[s] + 1] = { bag = bag, slot = slot }
					end
					if it then items[#items + 1] = it end
				end
			end
		end
	end
	-- mark false is every item. A number is that color mark. "set" is a green
	-- equipment-set item, which is never a color. "have" and "light" are the
	-- quest borders. "discard" is the teal sell mark or the scrap list. nil
	-- is unmarked, which keeps the old category order. Color order is each
	-- mark's sort field, skipping teal: red, blue, yellow, purple, then
	-- green, then categories, then pink, light purple, teal last.
	local function questKind(it)
		if not ns.BagQuestKind then return nil end
		return ns.BagQuestKind(it.bag, it.slot)
	end
	-- One pass per item. The old path asked the set, quest, mark, and scrap
	-- checks again for every tier, and bag-order Restack has about ten tiers.
	local function classify(it)
		if it.tierReady then return end
		it.tierReady = true
		it.setItem = ns.BagSlotInEquipSet and ns.BagSlotInEquipSet(it.bag, it.slot) and true or false
		it.mark = ns.BagMark(it.id)
		local def = it.mark and MARKS[it.mark]
		it.color = def and not def.sell and true or false
		it.sell = def and def.sell and true or false
		it.scrap = ((ns.Scrap and ns.Scrap.Rank and ns.Scrap.Rank(it.bag, it.slot)) or (ns.IsMarkedJunk and ns.IsMarkedJunk(it.id))) and true or false
		it.quest = questKind(it)
		if it.color or it.sell then it.quest = nil end
	end
	local function inTier(it, mark)
		if mark == false then return true end
		classify(it)
		if mark == "set" then return it.setItem end
		if it.setItem then return false end
		if mark == "have" then return it.quest == "have" end
		if mark == "light" then return it.quest == "light" end
		if mark == "discard" then
			return it.sell or (it.scrap and not it.color and it.quest ~= "have" and it.quest ~= "light")
		end
		if mark == nil then return it.mark == nil and not it.scrap and it.quest ~= "have" and it.quest ~= "light" end
		if it.sell then return false end
		return it.mark == mark
	end
	local function byName(a, b)
		if a.q ~= b.q then return a.q > b.q end
		if a.name ~= b.name then return a.name < b.name end
		if a.id ~= b.id then return a.id < b.id end
		return a.n > b.n
	end
	local function appendTier(ordered, mark)
		if mark == "set" or mark == "discard" or mark == "have" or mark == "light" then
			local list = {}
			for _, it in ipairs(items) do
				if inTier(it, mark) then list[#list + 1] = it end
			end
			table.sort(list, byName)
			for _, it in ipairs(list) do ordered[#ordered + 1] = it end
			return
		end
		local groups = {}
		for _, sec in ipairs(SECTIONS) do groups[sec] = {} end
		local any = false
		for _, it in ipairs(items) do
			if inTier(it, mark) then
				any = true
				local sec, group = it.sec, it.group
				if not sec then
					sec, group = categorize(it.info)
					if sec == "Gear" and (group == "Weapons" or group == "Armor") then
						local c = scan(it.bag, it.slot, it.info)
						if c and c.upgrade ~= nil and not c.red then sec = "Upgrades" end
					end
					it.sec, it.group = sec, group
				end
				groups[sec][group] = groups[sec][group] or {}
				table.insert(groups[sec][group], it)
			end
		end
		if not any then return end
		for _, sec in ipairs(SECTIONS) do
			for _, list in pairs(groups[sec]) do
				table.sort(list, byName)
			end
			for _, g in ipairs(groupOrder(sec, groups[sec])) do
				for _, it in ipairs(groups[sec][g]) do ordered[#ordered + 1] = it end
			end
		end
	end
	local ordered = {}
	if not bagOrderOn() then
		appendTier(ordered, false)
	end
	-- Bag order groups by color and leaves each group in the order it already
	-- has. The category sort below is only for the other bag view.
	if bagOrderOn() then
		local function groupOf(it)
			classify(it)
			if it.setItem then return "set" end
			if it.sell or (it.scrap and not it.color and it.quest ~= "have" and it.quest ~= "light") then return "discard" end
			if it.color then return "c" .. it.mark end
			if it.quest == "have" then return "have" end
			if it.quest == "light" then return "light" end
			return "plain"
		end
		local ranks = {}
		for i = 1, #MARKS do
			if not MARKS[i].sell then ranks[#ranks + 1] = i end
		end
		table.sort(ranks, function(a, b) return MARKS[a].sort < MARKS[b].sort end)
		local groupList = {}
		for _, mark in ipairs(ranks) do groupList[#groupList + 1] = "c" .. mark end
		groupList[#groupList + 1] = "set"
		groupList[#groupList + 1] = "plain"
		groupList[#groupList + 1] = "have"
		groupList[#groupList + 1] = "light"
		groupList[#groupList + 1] = "discard"
		local byKey = {}
		for _, it in ipairs(items) do byKey[key(it.bag, it.slot)] = it end
		local stay, pull, room = {}, {}, 0
		for _, slot in ipairs(reagentSlots) do
			local it = byKey[key(slot.bag, slot.slot)]
			if it and canEnterReagentBag(it.id) == true and not refused[it.id] then
				stay[key(slot.bag, slot.slot)] = true
			else
				room = room + 1
			end
		end
		for _, slot in ipairs(normal) do
			local it = byKey[key(slot.bag, slot.slot)]
			if room > 0 and it and canEnterReagentBag(it.id) == true and not refused[it.id] then
				pull[key(slot.bag, slot.slot)] = true
				room = room - 1
			end
		end
		local counts = {}
		local function countItem(it, fromReagent)
			if not it then return end
			if not fromReagent and pull[key(it.bag, it.slot)] then return end
			if fromReagent and stay[key(it.bag, it.slot)] then return end
			local g = groupOf(it)
			counts[g] = (counts[g] or 0) + 1
		end
		for _, slot in ipairs(normal) do countItem(byKey[key(slot.bag, slot.slot)], false) end
		for _, slot in ipairs(reagentSlots) do countItem(byKey[key(slot.bag, slot.slot)], true) end
		local target, current = {}, {}
		local need = 0
		for _, slot in ipairs(normal) do
			if pull[key(slot.bag, slot.slot)] then need = need + 1 end
		end
		for _, slot in ipairs(reagentSlots) do
			local k = key(slot.bag, slot.slot)
			if stay[k] then
				target[k] = "reagent"
			elseif need > 0 then
				target[k] = "reagent"
				need = need - 1
			else
				target[k] = "empty"
			end
			local it = byKey[k]
			if stay[k] then current[k] = "reagent"
			elseif not it then current[k] = "empty"
			else current[k] = "bad" end
		end
		local atSlot = 1
		for _, g in ipairs(groupList) do
			for _ = 1, counts[g] or 0 do
				local slot = normal[atSlot]
				if slot then target[key(slot.bag, slot.slot)] = g end
				atSlot = atSlot + 1
			end
		end
		while atSlot <= #normal do
			local slot = normal[atSlot]
			target[key(slot.bag, slot.slot)] = "empty"
			atSlot = atSlot + 1
		end
		for _, slot in ipairs(normal) do
			local k = key(slot.bag, slot.slot)
			local it = byKey[k]
			if not it then current[k] = "empty"
			elseif pull[k] then current[k] = "reagent"
			else current[k] = groupOf(it) end
		end
		local slots = {}
		for _, slot in ipairs(reagentSlots) do slots[#slots + 1] = slot end
		for _, slot in ipairs(normal) do slots[#slots + 1] = slot end
		local moves = {}
		local guard = 0
		while guard < 400 do
			guard = guard + 1
			local picked
			for _, slot in ipairs(slots) do
				local k = key(slot.bag, slot.slot)
				if current[k] ~= target[k] then
					local wanted = target[k]
					for _, other in ipairs(slots) do
						local ok = key(other.bag, other.slot)
						if ok ~= k and current[ok] == wanted and current[ok] ~= target[ok] then
							picked = { slot.bag, slot.slot, other.bag, other.slot }
							break
						end
					end
				end
				if picked then break end
			end
			if not picked then break end
			local ak, bk = key(picked[1], picked[2]), key(picked[3], picked[4])
			moves[#moves + 1] = { picked[1], picked[2], picked[3], picked[4], cur[ak], cur[bk] }
			cur[ak], cur[bk] = cur[bk], cur[ak]
			current[ak], current[bk] = current[bk], current[ak]
		end
		return moves
	end
	local reagentItems, normalItems, room = {}, {}, #reagentSlots
	for _, it in ipairs(ordered) do
		if room > 0 and canEnterReagentBag(it.id) == true and not refused[it.id] then
			room = room - 1
			reagentItems[#reagentItems + 1] = it
		else
			normalItems[#normalItems + 1] = it
		end
	end
	local dests = {}
	local function add(slots, list)
		for i, slot in ipairs(slots) do
			local it = list[i]
			dests[#dests + 1] = { bag = slot.bag, slot = slot.slot, sig = it and sig(it.id, it.n) or false }
		end
	end
	add(reagentSlots, reagentItems)
	add(normal, normalItems)
	-- Plan every swap from this one reading. The client still moves one
	-- item at a time, because a slot stays locked until that move finishes.
	local function nextSwap(satisfied)
		for _, d in ipairs(dests) do
			local k = key(d.bag, d.slot)
			if not satisfied[k] then
				if not d.sig then
					local here = cur[k]
					if here then
						for _, other in ipairs(dests) do
							local ok = key(other.bag, other.slot)
							if other.sig == here and not satisfied[ok] then
								return { d.bag, d.slot, other.bag, other.slot }
							end
						end
					end
				else
					local list = at[d.sig]
					if list then
						for _, src in ipairs(list) do
							local sk = key(src.bag, src.slot)
							if sk ~= k and not satisfied[sk] then
								return { src.bag, src.slot, d.bag, d.slot }
							end
						end
					end
				end
			end
		end
	end
	local function markSatisfied()
		local satisfied = {}
		for _, d in ipairs(dests) do
			local k = key(d.bag, d.slot)
			if cur[k] == d.sig then satisfied[k] = true end
		end
		return satisfied
	end
	local function forget(sig, bag, slot)
		if not sig then return end
		local list = at[sig]
		if not list then return end
		for i = #list, 1, -1 do
			if list[i].bag == bag and list[i].slot == slot then table.remove(list, i) end
		end
	end
	local function remember(sig, bag, slot)
		if not sig then return end
		at[sig] = at[sig] or {}
		at[sig][#at[sig] + 1] = { bag = bag, slot = slot }
	end
	local moves = {}
	local guard = 0
	while guard < 400 do
		guard = guard + 1
		local satisfied = markSatisfied()
		local m = nextSwap(satisfied)
		if not m then break end
		local ak, bk = key(m[1], m[2]), key(m[3], m[4])
		local sa, sb = cur[ak], cur[bk]
		moves[#moves + 1] = { m[1], m[2], m[3], m[4], sa, sb }
		forget(sa, m[1], m[2])
		forget(sb, m[3], m[4])
		cur[ak], cur[bk] = sb, sa
		remember(sb, m[1], m[2])
		remember(sa, m[3], m[4])
	end
	return moves
end

local function restack(bags)
	if restacking then print(P .. "restack is already running") return end
	if GetCursorInfo then
		local ok, kind = pcall(GetCursorInfo)
		-- A secret cursor kind cannot be tested. Treat it as holding.
		if not ok or ns.isSecret(kind) or kind then
			print(P .. "put down what's on the cursor first")
			return
		end
	end
	local bankRestack = false
	for _, bag in ipairs(bags) do
		if isBankBag(bag) then bankRestack = true break end
	end
	-- Moving bag items while the bank, auction house, trade, or mail is open
	-- fights those windows. The bank's own Restack still runs at the banker.
	if not bankRestack and bagsHeld() then
		print(P .. "can't restack while the bank, auction house, trade, or mail is open")
		return
	end
	if bankRestack and (auctionHouseOpen() or tradeOpen() or mailOpen()) then
		print(P .. "can't restack while the auction house, trade, or mail is open")
		return
	end
	restacking = true
	local moves, tries, lastKey = 0, 0, nil
	local refused = {}
	local plan, planAt = nil, 1
	local settleWaits, pickupFails = 0, 0
	local function bagsLocked()
		for _, bag in ipairs(bags) do
			if not isKeyring(bag) then
				for slot = 1, numSlots(bag) do
					local info = C_Container.GetContainerItemInfo(bag, slot)
					if info and not ns.isSecret(info.isLocked) and info.isLocked then return true end
				end
			end
		end
		return false
	end
	local lockWaits = 0
	local function finish(msg)
		-- Layout reads the bags. Painting while the last swap is still locked
		-- shows the old slots, and nothing asks again after they unlock.
		if bagsLocked() and lockWaits < 40 then
			lockWaits = lockWaits + 1
			C_Timer.After(0.05, function() finish(msg) end)
			return
		end
		restacking = false
		for _, v in pairs(views) do
			v.dirty = true
			if v.win and v.win:IsShown() then
				-- The use buttons cannot move or change slots during a fight.
				-- Repaint shows the packed slots now. The sections regroup
				-- when the fight ends.
				local ok, err = pcall(function()
					if InCombatLockdown() then v:Repaint() else v:Layout() end
				end)
				if not ok then print(P .. tostring(err)) end
			end
		end
		if cursorHolding() then print(P .. "put down what's on the cursor") end
		print(P .. msg)
	end
	local step
	local function stepBody()
		if cursorHolding() then
			tries = tries + 1
			if tries > 400 then finish("restack stopped (took too long)") return end
			C_Timer.After(0.05, step)
			return
		end
		if not bankRestack and bagsHeld() then finish("restack stopped") return end
		if bankRestack and (auctionHouseOpen() or tradeOpen() or mailOpen()) then finish("restack stopped") return end
		local fam = bagFamilies(bags)
		-- Bag order groups the window by color without moving slots. Restack
		-- only joins stacks and fills special bags. With bag order off, the
		-- bank still packs on Restack the way it did before.
		local packing = false
		if not bagOrderOn() then
			for _, bag in ipairs(bags) do
				if isBankBag(bag) then packing = true break end
			end
		end
		local function rank(bag, kind, id)
			-- A part stack the reagent bag will not take must not join into it.
			if HAS_REAGENT and bag == REAGENT_BAG and canEnterReagentBag(id) ~= true then return 0 end
			if fitsSpecial(kind, fam[bag]) then return 2 end
			if (fam[bag] or 0) == 0 then return 1 end
			return 0
		end
		local function slotSig(bag, slot)
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if not info or ns.isSecret(info) then return false end
			local id = info.itemID
			if ns.isSecret(id) or id == nil then return false end
			if not ns.isSecret(info.isLocked) and info.isLocked then return "locked" end
			local n = info.stackCount
			if ns.isSecret(n) or type(n) ~= "number" then n = 1 end
			return id .. ":" .. n
		end
		local function retryMove()
			pickupFails = pickupFails + 1
			if pickupFails > 12 then finish("restack stopped (that item can't move)") return end
			if plan then
				planAt = planAt - 1
				lastKey = nil
			end
			C_Timer.After(0.05, step)
		end
		local function move(srcBag, srcSlot, dstBag, dstSlot)
			local beforeA, beforeB = slotSig(srcBag, srcSlot), slotSig(dstBag, dstSlot)
			ClearCursor()
			C_Container.PickupContainerItem(srcBag, srcSlot)
			-- CursorHasItem can lag right after a pickup. Checking once and
			-- calling that a refusal is why Restack stopped without moving.
			local function afterPickup(left)
				if not cursorHolding() then
					if left > 0 then
						C_Timer.After(0.05, function() afterPickup(left - 1) end)
						return
					end
					retryMove()
					return
				end
				pickupFails = 0
				C_Container.PickupContainerItem(dstBag, dstSlot)
				-- Swapping two filled slots leaves the other item on the cursor.
				-- That item has to go into the source slot. ClearCursor puts both
				-- items back, which is why Restack counted moves and the bags stayed.
				local function placeHeld(left)
					if cursorHolding() then
						C_Container.PickupContainerItem(srcBag, srcSlot)
					end
					if cursorHolding() and left > 0 then
						C_Timer.After(0.05, function() placeHeld(left - 1) end)
						return
					end
					if cursorHolding() then
						finish("restack stopped (that item can't move)")
						return
					end
					-- The slots still show the old items for a moment after the
					-- drop. Reading them immediately looked like the swap failed.
					local function settle(waitLeft)
						local a, b = slotSig(srcBag, srcSlot), slotSig(dstBag, dstSlot)
						local locked = a == "locked" or b == "locked"
						local unchanged = a == beforeA and b == beforeB
						-- Two slots that already hold the same item and count
						-- still look unchanged after a real swap.
						if beforeA == beforeB then unchanged = false end
						if (locked or unchanged) and waitLeft > 0 then
							C_Timer.After(0.05, function() settle(waitLeft - 1) end)
							return
						end
						if unchanged then
							retryMove()
							return
						end
						moves = moves + 1
						C_Timer.After(0.05, step)
					end
					settle(16)
				end
				C_Timer.After(0.05, function() placeHeld(8) end)
			end
			afterPickup(8)
		end
		local byID, locked = {}, false
		for _, bag in ipairs(bags) do
			if not isKeyring(bag) then
				for slot = 1, numSlots(bag) do
					local info = C_Container.GetContainerItemInfo(bag, slot)
					local id = info and info.itemID
					if info and not ns.isSecret(info) and not ns.isSecret(id) and id then
						if not ns.isSecret(info.isLocked) and info.isLocked then locked = true end
						local max = stackSize(id)
						local n = info.stackCount
						if ns.isSecret(n) or type(n) ~= "number" then n = 1 end
						if max and max > 1 and n < max then
							byID[id] = byID[id] or {}
							table.insert(byID[id], { bag = bag, slot = slot, n = n })
						end
					end
				end
			end
		end
		-- The last move is still settling: wait for it. Lock waits do not
		-- count toward the move cap.
		if locked then
			settleWaits = settleWaits + 1
			if settleWaits > 40 then finish("restack stopped (bags stayed locked)") return end
			C_Timer.After(0.05, step)
			return
		end
		settleWaits = 0
		tries = tries + 1
		if tries > 400 then finish("restack stopped (took too long)") return end
		for id, list in pairs(byID) do
			if #list > 1 then
				local kind = itemFamily(id) or 0
				-- The stack already in the reagent bag (or quiver) stays put.
				-- The part stack in the normal bag is the one that moves.
				table.sort(list, function(a, b)
					local ra, rb = rank(a.bag, kind, id), rank(b.bag, kind, id)
					if ra ~= rb then return ra > rb end
					return a.n > b.n
				end)
				local dst, src = list[1], list[#list]
				move(src.bag, src.slot, dst.bag, dst.slot)
				return
			end
		end
		local pack = packing
		if pack then
			if not plan then
				plan = orderMove(bags, refused)
				planAt = 1
				if plan == "locked" then
					plan = nil
					settleWaits = settleWaits + 1
					if settleWaits > 40 then finish("restack stopped (bags stayed locked)") return end
					C_Timer.After(0.05, step)
					return
				end
			end
			local m = plan and plan[planAt]
			if m then
				local sa, sb = slotSig(m[1], m[2]), slotSig(m[3], m[4])
				if sa == "locked" or sb == "locked" then
					settleWaits = settleWaits + 1
					if settleWaits > 40 then finish("restack stopped (bags stayed locked)") return end
					C_Timer.After(0.05, step)
					return
				end
				-- The bags no longer match the plan. Read them again and plan once more.
				if sa ~= m[5] or sb ~= m[6] then
					plan = nil
					C_Timer.After(0, step)
					return
				end
				local k = m[1] .. ":" .. m[2] .. ">" .. m[3] .. ":" .. m[4]
				if k == lastKey then
					-- The reagent bag refused it. Leave that item out and keep packing.
					if HAS_REAGENT and (m[1] == REAGENT_BAG or m[3] == REAGENT_BAG) then
						local info = C_Container.GetContainerItemInfo(m[1], m[2])
						local id = info and info.itemID
						if ns.isSecret(id) or id == nil then
							info = C_Container.GetContainerItemInfo(m[3], m[4])
							id = info and info.itemID
						end
						if id and not ns.isSecret(id) then refused[id] = true end
						lastKey = nil
						plan = nil
						C_Timer.After(0.05, step)
						return
					end
					finish("restack stopped (that item can't move)")
					return
				end
				lastKey = k
				planAt = planAt + 1
				move(m[1], m[2], m[3], m[4])
				return
			end
		else
		for _, bag in ipairs(bags) do
			if not isKeyring(bag) then
				for slot = 1, numSlots(bag) do
					local info = C_Container.GetContainerItemInfo(bag, slot)
					local id = info and info.itemID
					if info and not ns.isSecret(info) and not ns.isSecret(id) and id and (ns.isSecret(info.isLocked) or not info.isLocked) then
						local kind = itemFamily(id)
						if kind and kind ~= 0 and not fitsSpecial(kind, fam[bag]) then
							for _, dst in ipairs(bags) do
								local reagentOk = not (HAS_REAGENT and dst == REAGENT_BAG) or canEnterReagentBag(id) == true
								if not isKeyring(dst) and reagentOk and fitsSpecial(kind, fam[dst]) then
									local open = freeSlot(dst)
									if open then move(bag, slot, dst, open) return end
								end
							end
						end
					end
				end
			end
		end
		end
		finish(moves > 0 and ("restacked (" .. moves .. " moves)") or "nothing to restack")
	end
	step = function()
		local ok, err = pcall(stepBody)
		if not ok then
			restacking = false
			print(P .. "restack stopped")
			if err then print(P .. tostring(err)) end
			for _, v in pairs(views) do
				v.dirty = true
				if v.win and v.win:IsShown() then
					pcall(function()
						if InCombatLockdown() then v:Repaint() else v:Layout() end
					end)
				end
			end
		end
	end
	step()
end

---------------------------------------------------------------------------
-- Sell junk: grey items that sell, never Perma. By itself when a vendor
-- opens (feature "sellJunk"), or with the Sell junk button. A teal bag-order
-- mark sells on its own the next time a vendor opens, feature or not.
---------------------------------------------------------------------------
local selling = false
local function sellJunk(quiet, grays)
	if grays == nil then grays = true end
	if selling or InCombatLockdown() or not (MerchantFrame and MerchantFrame:IsShown()) then return end
	local queue = {}
	for _, bag in ipairs(myBags()) do
		for slot = 1, numSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local id = info and info.itemID
			local mark = id and ns.BagMark(id)
			local sellMark = mark and MARKS[mark] and MARKS[mark].sell
			if sellMark and ns.BagSlotInEquipSet and ns.BagSlotInEquipSet(bag, slot) then sellMark = false end
			local junk = false
			if grays and id then
				local q = info.quality
				if not ns.isSecret(q) and q == 0 then junk = true
				elseif ns.IsMarkedJunk(id) then junk = true end
			end
			if id and (sellMark or junk) and not info.hasNoValue and not info.isLocked and not ns.IsPerma(id) then
				local price = select(11, ns.safe(getInfoAny, info.hyperlink or id))
				if type(price) == "number" and not ns.isSecret(price) and price > 0 then
					queue[#queue + 1] = { bag = bag, slot = slot, id = id, mark = sellMark and true or false, value = price * (info.stackCount or 1) }
				end
			end
		end
	end
	if #queue == 0 then
		if not quiet then print(P .. "no junk to sell") end
		return
	end
	selling = true
	local i, sold, total, soldMark = 0, 0, 0, false
	local function step()
		i = i + 1
		local q = queue[i]
		if not q or not (MerchantFrame and MerchantFrame:IsShown()) or InCombatLockdown() then
			selling = false
			if sold > 0 then
				local word = soldMark and (sold == 1 and "item" or "items") or "junk"
				print(P .. ("sold %d %s for %s"):format(sold, word, moneyText(total)))
			end
			return
		end
		local info = C_Container.GetContainerItemInfo(q.bag, q.slot)
		if info and info.itemID == q.id and not info.isLocked then
			C_Container.UseContainerItem(q.bag, q.slot)
			sold, total = sold + 1, total + q.value
			if q.mark then soldMark = true end
		end
		C_Timer.After(0.15, step)
	end
	step()
end

---------------------------------------------------------------------------
-- Your bags
---------------------------------------------------------------------------
local bagsView, bankView

-- One timer for the next expiry, even during a burst of loot. Changed()
-- coalesces layout work and defers protected button moves during combat.
do
	local lifetime, scheduled = 5 * 60, false
	-- At a vendor, the bank, the auction house, the mailbox or in a trade the
	-- items stay put. The bags sort once when that window closes.
	local function resort()
		if bagsHeld() or merchantOpen() then bagsView.dirty = true else bagsView:Changed() end
	end
	local function expire()
		local now, nextExpiry = GetTime(), nil
		for id, expiry in pairs(recentUntil) do
			if expiry <= now then
				recentUntil[id] = nil
			elseif not nextExpiry or expiry < nextExpiry then
				nextExpiry = expiry
			end
		end
		scheduled = nextExpiry ~= nil
		if nextExpiry then C_Timer.After(nextExpiry - now, expire) end
		if bagsView and not bagOrderOn() then resort() end
	end

	function ns.RecentLoot(link)
		if not bagsView or not on() or bagOrderOn() then return end
		local id = tonumber(link:match("|Hitem:(%d+)"))
		if not id then return end
		recentUntil[id] = GetTime() + lifetime
		if not scheduled then
			scheduled = true
			C_Timer.After(lifetime, expire)
		end
		resort()
	end
end
local paintBankButton

local function bagRowShown() return db().bagSlotsShown and true or false end
-- Keys start visible. The key button by the search box hides the keyring
-- and any other keys in this window.
local function keysShown()
	local v = db().bagKeysShown
	if v == nil then return true end
	return v and true or false
end
local function shownBags()
	if keysShown() then return myBags() end
	local list = {}
	for _, bag in ipairs(myBags()) do
		if not isKeyring(bag) then list[#list + 1] = bag end
	end
	return list
end

-- Shift-click a bag in the row to leave its slots out of the window.
-- Click it again to put them back. The bag icon stays so it can be clicked.
local function bagContentsHidden(bag)
	local t = db().bagContentsHidden
	return type(t) == "table" and t[tostring(bag)] == true
end
local function toggleBagContents(bag)
	local t = db().bagContentsHidden or {}
	db().bagContentsHidden = t
	local key = tostring(bag)
	t[key] = not t[key] or nil
end
local function withoutHidden(list)
	local t = db().bagContentsHidden
	if type(t) ~= "table" then return list end
	local out, hidden = {}, false
	for _, bag in ipairs(list) do
		if t[tostring(bag)] then hidden = true else out[#out + 1] = bag end
	end
	return hidden and out or list
end
local syncBankRow

local EMPTY_BAG_TEX = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
local function paintBagSlots()
	local win = bagsView and bagsView.win
	if not (win and win.bagSlots) then return end
	for _, b in ipairs(win.bagSlots) do
		local inv = invSlot(b.bag)
		local tex = inv and GetInventoryItemTexture("player", inv)
		b.icon:SetTexture(tex or EMPTY_BAG_TEX)
		local n = numSlots(b.bag)
		b.count:SetText(n > 0 and n or "")
		local hidden = bagContentsHidden(b.bag)
		if b.icon.SetDesaturated then b.icon:SetDesaturated(hidden) end
		b.icon:SetAlpha(hidden and 0.35 or 1)
	end
end

-- The bag row: your bags, to swap one for a bigger one. Click or drag a bag
-- to pick it up (it has to be empty), drop a bag on a slot to put it on.
local function bagSlot(v, bag, x)
	local b = CreateFrame("Button", nil, v.win.bagRow)
	b:SetSize(S, S)
	b:SetPoint("LEFT", x, 0)
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")
	b.bag = bag
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetPoint("TOPLEFT", -1, 1)
	b.bg:SetPoint("BOTTOMRIGHT", 1, -1)
	b.bg:SetColorTexture(0, 0, 0, 1)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.15)
	local function put(self)
		local slot = invSlot(self.bag)
		if InCombatLockdown() or not slot then return end
		if CursorHasItem() then
			-- Dropping a non-reagent on the reagent bag is the error. Leave it
			-- on the cursor instead of asking the bag to take it.
			-- PutItemInBag on this inventory slot equips a bag. A reagent bag
			-- is a bag, not a crafting reagent, so the reagent-only check
			-- must not refuse the bag itself. Items going inside stay refused.
			if HAS_REAGENT and self.bag == REAGENT_BAG and GetCursorInfo then
				local ok, kind, id = pcall(GetCursorInfo)
				if ok and not ns.isSecret(kind) and kind == "item" and type(id) == "number" and not ns.isSecret(id) and canEnterReagentBag(id) == false then
					local bagItem = false
					if getInstant then
						local _, _, _, equipLoc, _, classID = ns.safe(getInstant, id)
						if not ns.isSecret(classID) and not ns.isSecret(equipLoc) then
							bagItem = classID == 1 or classID == 11 or equipLoc == "INVTYPE_BAG"
						end
					end
					if not bagItem then return end
				end
			end
			PutItemInBag(slot)
		else
			PickupBagFromSlot(slot)
		end
	end
	b:SetScript("OnClick", function(self, button)
		if button == "LeftButton" and IsShiftKeyDown() and not cursorHolding() then
			toggleBagContents(self.bag)
			v.dirty = true
			if not InCombatLockdown() then v:Layout() end
			if v.stackKey == "bank" then syncBankRow() else paintBagSlots() end
			return
		end
		put(self)
	end)
	b:SetScript("OnReceiveDrag", put)
	b:SetScript("OnDragStart", function(self)
		local slot = invSlot(self.bag)
		if not InCombatLockdown() and slot then PickupBagFromSlot(slot) end
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		if type(self.tabName) == "string" and self.tabName ~= "" then
			GameTooltip:AddLine(self.tabName)
		else
			local slot = invSlot(self.bag)
			if not (slot and GameTooltip:SetInventoryItem("player", slot)) then
				GameTooltip:AddLine("Empty bag slot")
			end
			GameTooltip:AddLine("Drop a bag here to put it on. Click or drag to take it off (it must be empty).", 0.6, 0.8, 1, true)
		end
		GameTooltip:AddLine(bagContentsHidden(self.bag) and "Shift-click to show this bag." or "Shift-click to hide this bag.", 0.6, 0.8, 1)
		local n = numSlots(self.bag)
		if n > 0 then
			local free = plainNum(C_Container.GetContainerNumFreeSlots(self.bag))
			local used = math.max(0, n - free)
			GameTooltip:AddLine(used .. "/" .. n .. (used >= n and " FULL" or ""))
		end
		GameTooltip:Show()
		v.hoverBag = self.bag
		v:Repaint()
	end)
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
		v.hoverBag = nil
		v:Repaint()
	end)
	return b
end

local closeBlizzard -- forward

local function buildBags()
	local v = newView({
		frameName = "ZydeForeverBags", bags = function() return withoutHidden(shownBags()) end, posKey = "bagPos", stackKey = "bags",
		titleText = "Bags",
		defaultPoint = { "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110 },
		bagRowShown = bagRowShown,
		omitKeys = function() return not keysShown() end,
	})
	local win = v.win
	win.bagRow = CreateFrame("Frame", nil, win)
	win.bagRow:SetPoint("TOPLEFT", PAD, -66)
	win.bagRow:SetSize(INNER_W, S)
	v.headerExtra = 32
	local legend = CreateFrame("Frame", nil, win)
	legend:EnableMouse(false)
	legend:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -30)
	local chips = {}
	local ranks = {}
	for i = 1, #MARKS do
		if not MARKS[i].sell then ranks[#ranks + 1] = i end
	end
	table.sort(ranks, function(a, b) return MARKS[a].sort < MARKS[b].sort end)
	for _, i in ipairs(ranks) do
		local m = MARKS[i]
		chips[#chips + 1] = { { m.r, m.g, m.b }, bagColor.short[m.name] or m.name }
	end
	chips[#chips + 1] = { { 0.15, 0.9, 0.2 }, "Set" }
	chips[#chips + 1] = { { 0.95, 0.82, 0.45 }, "Soulbound" }
	chips[#chips + 1] = { { 0.85, 0.85, 0.85 }, "Not soulbound" }
	chips[#chips + 1] = { (ns.BagQuestColors and ns.BagQuestColors.have) or { 1, 0.35, 0.6 }, "Quest" }
	chips[#chips + 1] = { (ns.BagQuestColors and ns.BagQuestColors.light) or { 0.84, 0.74, 1 }, "Start" }
	chips[#chips + 1] = { (ns.BagQuestColors and ns.BagQuestColors.discard) or { 0.2, 0.9, 0.95 }, "Sell" }
	chips[#chips + 1] = { { 0.45, 0.78, 0.42 }, "Reagents" }
	local x, rowY = 0, 0
	for _, chip in ipairs(chips) do
		local w = 16 + #chip[2] * 7
		if x > 0 and x + w > INNER_W then
			x = 0
			rowY = rowY - 14
		end
		local sq = legend:CreateTexture(nil, "OVERLAY")
		sq:SetSize(8, 8)
		sq:SetPoint("LEFT", legend, "LEFT", x, rowY)
		sq:SetColorTexture(chip[1][1], chip[1][2], chip[1][3], 1)
		local label = legend:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("LEFT", sq, "RIGHT", 2, 0)
		label:SetText(chip[2])
		label:SetTextColor(0.92, 0.92, 0.92)
		x = x + w
	end
	legend:SetSize(INNER_W, 12 - rowY)
	win.bagSlots = {}
	for bag = 1, LAST_BAG do
		local button = bagSlot(v, bag, (bag - 1) * (S + GAP))
		win.bagSlots[bag] = button
		ns.AttachBagWarnings(button, bag)
	end
	-- The reagent bag, a little apart from the others.
	if HAS_REAGENT then win.bagSlots[#win.bagSlots + 1] = bagSlot(v, REAGENT_BAG, LAST_BAG * (S + GAP) + 10) end
	local toggle = CreateFrame("Button", nil, win)
	toggle:SetSize(22, 22)
	toggle:SetPoint("RIGHT", win.search, "LEFT", -10, 0)
	toggle:SetNormalTexture("Interface\\Buttons\\Button-Backpack-Up")
	toggle:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	toggle:SetScript("OnClick", function()
		if InCombatLockdown() then return end
		db().bagSlotsShown = not bagRowShown()
		v.hoverBag = nil -- (hiding the row under the mouse skipped its OnLeave)
		v:PlaceContent()
		v:Layout()
	end)
	toggle:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(bagRowShown() and "Hide your bags" or "Show your bags")
		GameTooltip:AddLine("A row of your bags (and your reagent bag), to swap one for a bigger one.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- Allow the usage, free count and reagent space to fit before the keys button.
	win.search:SetWidth(105)
	win.title:SetWidth(INNER_W - 105 - 6 - 24 - 40 - 26)
	local keysBtn = CreateFrame("Button", nil, win)
	keysBtn:SetSize(22, 22)
	keysBtn:SetPoint("RIGHT", toggle, "LEFT", -2, 0)
	local keyIcon = keysBtn:CreateTexture(nil, "ARTWORK")
	keyIcon:SetAllPoints()
	keyIcon:SetTexture("Interface\\Icons\\INV_Misc_Key_03")
	keyIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	keysBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	local function paintKeys()
		local on = keysShown()
		if keyIcon.SetDesaturated then keyIcon:SetDesaturated(not on) end
		keyIcon:SetAlpha(on and 1 or 0.4)
	end
	keysBtn:SetScript("OnClick", function()
		if InCombatLockdown() then return end
		db().bagKeysShown = not keysShown()
		paintKeys()
		v.dirty = true
		v:Layout()
	end)
	keysBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(keysShown() and "Hide keys" or "Show keys")
		GameTooltip:AddLine("Takes keys out of this window.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	keysBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	paintKeys()
	v:PlaceContent()
	paintBagSlots()

	win.restackBtn = win.AddButton("Restack", 80, "Restack",
		"Joins part stacks of the same item, and moves an item into the bag that holds it (your reagent bag, a quiver, a soul bag) when that bag has a free slot. The number is how many slots that frees. In bag order the window is already grouped by color, and this button still joins stacks.",
		function() restack(shownBags()) end)
	win.sellJunk = win.AddButton("Sell junk", 70, "Sell your junk",
		"Sells every gray item, everything you marked as junk, and anything with a teal bag-order mark, that's worth something (never Perma). Only at a vendor.",
		function() sellJunk(false) end)

	-- Junk bar: while you hold an item from your bags, a drop target shows
	-- in the top right corner, next to the color key. It stays in the header
	-- so it does not cover bag items. Drop the item on it to mark it as junk
	-- (sorted under Junk and sold at vendors like grays); drop an item already
	-- marked to unmark it. The item goes back to its slot either way.
	local junkBar = CreateFrame("Button", nil, win)
	junkBar:SetSize(36, 20)
	junkBar:SetPoint("TOPRIGHT", win, "TOPRIGHT", -8, -28)
	junkBar:SetFrameLevel((win:GetFrameLevel() or 1) + 40)
	junkBar:RegisterForClicks("LeftButtonUp")
	junkBar:Hide()
	legend:ClearAllPoints()
	legend:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -30)
	junkBar.bg = junkBar:CreateTexture(nil, "BACKGROUND")
	junkBar.bg:SetAllPoints()
	junkBar.edges = ns.newEdges(junkBar, "BORDER", 1)
	ns.placeEdges(junkBar.edges, junkBar, 0, 1)
	junkBar.icon = junkBar:CreateTexture(nil, "ARTWORK")
	junkBar.icon:SetSize(16, 16)
	junkBar.icon:SetPoint("CENTER")
	junkBar.icon:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
	junkBar.text = junkBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	junkBar.text:Hide()
	local function heldItem()
		local kind, id, link = GetCursorInfo()
		if kind == "item" and type(id) == "number" and not ns.isSecret(id) then return id, link end
	end
	local function paintJunkBar(hover)
		local id = heldItem()
		local marked = id and ns.IsMarkedJunk(id)
		local r, g, b = 0.9, 0.35, 0.2
		if marked then r, g, b = 0.35, 0.85, 0.45 end
		junkBar.bg:SetColorTexture(r * 0.25, g * 0.25, b * 0.25, hover and 0.97 or 0.9)
		for _, t in ipairs(junkBar.edges) do t:SetColorTexture(r, g, b, hover and 1 or 0.7) end
		junkBar.text:SetText(marked and "Drop here: no longer junk" or "Drop here: mark as junk (sold at vendors)")
		junkBar.text:SetTextColor(r + 0.1, g + 0.1, b + 0.1)
		if junkBar:IsMouseOver() then
			GameTooltip:SetOwner(junkBar, "ANCHOR_BOTTOM")
			GameTooltip:AddLine(marked and "Drop here: no longer junk" or "Drop here: mark as junk (sold at vendors)")
			GameTooltip:Show()
		end
	end
	local function dropped()
		local id, link = heldItem()
		if not id then return end
		local mark = not ns.IsMarkedJunk(id)
		setJunk(id, mark)
		ClearCursor() -- (the item goes back to its slot)
		print(P .. (type(link) == "string" and link or "item") .. (mark and " is marked as junk: it sells at vendors"
			or " is no longer junk"))
		junkBar:Hide()
		for _, vw in pairs(views) do vw.dirty = true end
		if not InCombatLockdown() then v:Layout() else v:Repaint() end
		if ns.RefreshScrapPopup then ns.RefreshScrapPopup() end
	end
	junkBar:SetScript("OnReceiveDrag", dropped)
	junkBar:SetScript("OnClick", dropped)
	junkBar:SetScript("OnEnter", function() paintJunkBar(true) end)
	junkBar:SetScript("OnLeave", function()
		paintJunkBar(false)
		GameTooltip:Hide()
	end)
	function win.UpdateJunkBar()
		if win:IsShown() and heldItem() then
			paintJunkBar(junkBar:IsMouseOver())
			junkBar:Show()
		else
			junkBar:Hide()
		end
	end
	win.sellJunk:Hide()
	win.bankBtn = win.AddButton("Bank", 110, "Your bank",
		"Opens the bank from the last time you visited a banker. Your bags stay open. At a banker this opens the real bank. The label is how full the bank is.",
		function() ns.OpenBankWindow() end)

	-- Scrap list popup. Locals stay inside this function: BagWindow.lua is
	-- already at the file-level local limit.
	local pop = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	pop:SetSize(300, 340)
	pop:SetFrameStrata("HIGH")
	pop:SetFrameLevel((win:GetFrameLevel() or 1) + 20)
	pop:SetClampedToScreen(true)
	pop:EnableMouse(true)
	pop:SetToplevel(true)
	if pop.SetBackdrop then
		pop:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		pop:SetBackdropColor(0.06, 0.06, 0.07, 0.97)
		pop:SetBackdropBorderColor(0, 0, 0, 1)
	end
	pop:Hide()
	pop.title = pop:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	pop.title:SetPoint("TOPLEFT", 12, -10)
	pop.title:SetText("Scrap list")
	pop.note = pop:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	pop.note:SetPoint("TOPLEFT", pop.title, "BOTTOMLEFT", 0, -2)
	pop.note:SetPoint("RIGHT", -28, 0)
	pop.note:SetJustifyH("LEFT")
	pop.note:SetWordWrap(false)
	pop.close = CreateFrame("Button", nil, pop, "UIPanelCloseButton")
	pop.close:SetPoint("TOPRIGHT", 2, 2)
	pop.close:SetScript("OnClick", function() pop:Hide() end)
	local scroll = CreateFrame("ScrollFrame", nil, pop, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -42)
	scroll:SetPoint("BOTTOMRIGHT", -28, 10)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(250, 10)
	scroll:SetScrollChild(child)
	local rows = {}
	local function scrapRow(i)
		local r = rows[i]
		if r then return r end
		r = CreateFrame("Button", nil, child)
		r:SetSize(250, 24)
		r:SetPoint("TOPLEFT", 0, -(i - 1) * 24)
		r:RegisterForClicks("LeftButtonUp")
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(18, 18)
		r.icon:SetPoint("LEFT", 2, 0)
		r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
		r.name:SetPoint("RIGHT", -2, 0)
		r.name:SetJustifyH("LEFT")
		r.name:SetWordWrap(false)
		r.hl = r:CreateTexture(nil, "HIGHLIGHT")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(1, 1, 1, 0.08)
		r:SetScript("OnClick", function(self)
			if self.itemID and ns.Scrap and ns.Scrap.Drop then ns.Scrap.Drop(self.itemID) end
		end)
		r:SetScript("OnEnter", function(self)
			if not self.link and not self.itemID then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if self.link then GameTooltip:SetHyperlink(self.link)
			elseif self.itemID then GameTooltip:SetHyperlink("item:" .. self.itemID) end
			GameTooltip:AddLine("Click to take this off the scrap list.", 0.7, 0.7, 0.7, true)
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		rows[i] = r
		return r
	end
	local function fillScrap()
		local list = (ns.Scrap and ns.Scrap.Items and ns.Scrap.Items()) or {}
		local n = 0
		for _, e in ipairs(list) do
			if type(e) == "table" and e.itemID and not (ns.isSecret and ns.isSecret(e.itemID)) then
				n = n + 1
				local r = scrapRow(n)
				r.itemID, r.link = e.itemID, e.link
				r.icon:SetTexture(e.icon or 134400)
				local count = (type(e.count) == "number" and e.count > 0) and (" x" .. e.count) or ""
				r.name:SetText((type(e.link) == "string" and e.link or "item") .. count)
				r:Show()
			end
		end
		for i = n + 1, #rows do rows[i]:Hide() end
		child:SetHeight(math.max(10, n * 24))
		if n == 0 then
			pop.note:SetText("Nothing on the scrap list.")
		else
			pop.note:SetText(n .. (n == 1 and " item" or " items") .. " you added. Click one to take it off.")
		end
		if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
	end
	function ns.ScrapPopupShown() return pop:IsShown() end
	function ns.RefreshScrapPopup()
		if pop:IsShown() then fillScrap() end
	end
	win.scrapBtn = win.AddButton("Scrap", 64, "Scrap list",
		"Items you put on the scrap list. Drop an item on the bar at the top of your bags to add it. Click one here to take it off. Items are not added just because a vendor would buy them.",
		function()
			if pop:IsShown() then pop:Hide() return end
			pop:ClearAllPoints()
			pop:SetPoint("TOPLEFT", win, "TOPRIGHT", 8, 0)
			if scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
			fillScrap()
			pop:Show()
		end)

	win:SetScript("OnShow", function()
		v.hoverBag = nil
		v:Place()
		paintKeys()
		paintBagSlots()
		if paintBankButton then paintBankButton() end
		win.money:SetText(moneyText())
		win.sellJunk:SetShown(MerchantFrame and MerchantFrame:IsShown() or false)
		win.Flow()
		if v.dirty and not InCombatLockdown() then v:Layout() else v:Repaint() end
	end)
	win:SetScript("OnHide", function()
		pop:Hide()
		-- (ns.ArmBagUses opens and closes the window unseen: nothing was looked at)
		if win.arming then return end
		-- The bag key hides the item buttons in a fight. Escape and the close button
		-- can't, and the game skips a secure wrap on this window then. Left alone, a
		-- right-click where a slot was (turning the camera) uses that item. So the
		-- window comes back, and closes when the fight ends.
		if InCombatLockdown() then
			C_Timer.After(0, function()
				local host = useLayer().bags
				if not InCombatLockdown() or win:IsShown() or not (host and host:IsShown()) then return end
				win:Show()
				if not v.afterFight then
					v.afterFight = CreateFrame("Frame")
					v.afterFight:SetScript("OnEvent", function(f)
						f:UnregisterEvent("PLAYER_REGEN_ENABLED")
						win:Hide()
					end)
				end
				v.afterFight:RegisterEvent("PLAYER_REGEN_ENABLED")
				if not ns.bagOpenTold then
					ns.bagOpenTold = true
					print(P .. "the bags close when the fight ends. The bag key closes them right away")
				end
			end)
		end
		-- Closing the bags means you've seen what's new, as in the game's own bags.
		if C_NewItems and C_NewItems.ClearAll then pcall(C_NewItems.ClearAll) end
		closeBlizzard()
	end)
	return v
end

-- The scrap list and the vendor advice call this when their picks change.
function ns.BagWindowRepaint()
	for _, v in pairs(views) do if v.win:IsShown() then v:Repaint() end end
end

-- The Stacks option changed. Lay the open windows out again so each slot
-- shows, or the stacks fold back into one tile.
function ns.BagWindowRestack()
	for _, v in pairs(views) do
		v.dirty = true
		if v.win and v.win:IsShown() and not InCombatLockdown() then v:Layout() end
	end
end

---------------------------------------------------------------------------
-- The bank: the same window, while you're at a banker. The game's bank window
-- is shrunk out of the way (closing it would end the visit). The bag row on
-- this window is your bank bags or tabs, and the button that buys the next one.
---------------------------------------------------------------------------
local gameBankShown = false
local bankOpening = false
local bankBagsShown
local function bankFrame() return _G.BankFrame end

-- The button that opens the buy confirm. On this client that is
-- BankPanel.PurchaseButton (BankFramePurchaseButton). Its click shows
-- CONFIRM_BUY_BANK_TAB, and Yes calls C_Bank.PurchaseBankTab. Addon code
-- cannot call PurchaseBankTab itself. PurchaseTab is only the tab selector;
-- clicking that shows nothing on screen.
local function isClickButton(f)
	if not f or not f.Click or not f.GetObjectType then return false end
	local kind = f:GetObjectType()
	return kind == "Button" or kind == "CheckButton"
end
local function purchaseButton()
	local panel = BankFrame and BankFrame.BankPanel
	local prompt = panel and panel.PurchasePrompt
	local prompted = prompt and prompt.TabCostFrame and prompt.TabCostFrame.PurchaseButton
	if isClickButton(prompted) then return prompted end
	if prompt and isClickButton(prompt.PurchaseButton) then return prompt.PurchaseButton end
	local live = panel and panel.PurchaseButton
	if isClickButton(live) then return live end
	local classic = _G.BankFramePurchaseButton
	if isClickButton(classic) then return classic end
end

-- The purchase button ignores a click while this frame is faded. It has to
-- stay shown, at alpha 1, off the screen. Fading it is what made the + show
-- a price and then do nothing.
function ns.ParkGameBank(park)
	local f = bankFrame()
	if not f or InCombatLockdown() then return end
	f:SetScale(1)
	if not park then
		f:SetAlpha(1)
		-- Home anchors stay off the bank frame. A field written on BankFrame
		-- taints that panel, and Escape then cannot close windows.
		if ns.zydeBankHome then
			f:ClearAllPoints()
			f:SetPoint(unpack(ns.zydeBankHome))
		end
		if f.EnableMouse then f:EnableMouse(true) end
		if f.SetMouseClickEnabled then f:SetMouseClickEnabled(true) end
		if f.SetMouseMotionEnabled then f:SetMouseMotionEnabled(true) end
		if ns.HideStrayBankFrames then ns.HideStrayBankFrames(false) end
		return
	end
	if f.SetClampedToScreen then f:SetClampedToScreen(false) end
	f:SetAlpha(1)
	local left = f:GetLeft()
	if not ns.zydeBankHome and f.GetNumPoints and f:GetNumPoints() > 0 then
		local p, rel, rp, x, y = f:GetPoint(1)
		if type(p) == "string" and type(x) == "number" and type(y) == "number" then
			ns.zydeBankHome = { p, rel or UIParent, rp or p, x, y }
		end
	end
	local sw = UIParent:GetWidth()
	if type(sw) ~= "number" then sw = 2000 end
	-- Already parked to the right of the screen. Moving it again every frame
	-- fights the click that buys the slot.
	if type(left) ~= "number" or (left > -200 and left < sw + 200) then
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", 4000, 4000)
	end
	muteTree(f, 0)
	if ns.HideStrayBankFrames then ns.HideStrayBankFrames(true) end
end

local function tuckGameBank(tuck)
	ns.ParkGameBank(tuck)
end

local function activeBankType()
	if BankFrame and BankFrame.GetActiveBankType then
		local t = BankFrame:GetActiveBankType()
		if not ns.isSecret(t) and type(t) == "number" then return t end
	end
	if Enum and Enum.BankType and type(Enum.BankType.Character) == "number" then return Enum.BankType.Character end
end

-- Purchased bank bags or tabs, in the game's own order. The buy button is the
-- next one. A modern bank has tabs (C_Bank). An older one has bag slots.
-- Any bag that currently holds slots is included too, so a tab still shows
-- when the tab list itself comes back empty.
local function plainBagID(id)
	if id == nil or ns.isSecret(id) then return nil end
	if type(id) == "number" then return id end
	return tonumber(id)
end
local function addBankBag(list, seen, bag, icon, name)
	bag = plainBagID(bag)
	if not bag or seen[bag] or isKeyring(bag) or isEquippedBag(bag) then return end
	seen[bag] = true
	if ns.isSecret(icon) or (type(icon) ~= "string" and type(icon) ~= "number") then icon = nil end
	if ns.isSecret(name) or type(name) ~= "string" or name == "" then name = nil end
	list[#list + 1] = { bag = bag, icon = icon, name = name }
end
local function pullBankTabs(list, seen, data)
	if ns.isSecret(data) or type(data) ~= "table" then return end
	for _, tab in ipairs(data) do
		if type(tab) == "table" then
			addBankBag(list, seen, tab.ID or tab.id, tab.icon, tab.name)
		end
	end
end
local function bankBagContainers()
	local list, seen = {}, {}
	local panel = BankFrame and BankFrame.BankPanel
	if panel then pcall(pullBankTabs, list, seen, panel.purchasedBankTabData) end
	if C_Bank and C_Bank.FetchPurchasedBankTabData then
		local bankType = activeBankType()
		if bankType ~= nil then
			local ok, data = pcall(C_Bank.FetchPurchasedBankTabData, bankType)
			if ok then pullBankTabs(list, seen, data) end
		end
	end
	for _, bag in ipairs(bankBags()) do addBankBag(list, seen, bag) end
	if #list > 0 then return list end
	local maxn = NUM_BANKBAGSLOTS or 7
	if type(maxn) ~= "number" or maxn < 1 then maxn = 7 end
	local function bagForButton(btn, i)
		if btn and btn.GetBagID then
			local ok, id = pcall(btn.GetBagID, btn)
			if ok and type(id) == "number" and not ns.isSecret(id) then return id end
		end
		if BankButtonIDToInvSlotID then
			local ok, inv = pcall(BankButtonIDToInvSlotID, (btn and btn.GetID and btn:GetID()) or i, true)
			if ok and type(inv) == "number" and not ns.isSecret(inv) then
				local key = keyringId()
				for bag = -4, LAST_BAG + 28 do
					if bag ~= key and bag ~= BANK_MAIN and not (HAS_REAGENT and bag == REAGENT_BAG) and invSlot(bag) == inv then
						return bag
					end
				end
			end
		end
	end
	for i = 1, maxn do
		local btn = _G["BankFrameBag" .. i] or _G["BankSlotsFrameBag" .. i]
		if btn and btn:IsShown() then
			local bag = bagForButton(btn, i)
			if bag then list[#list + 1] = bag end
		end
	end
	if #list > 0 then return list end
	local purchased = 0
	if GetNumBankSlots then
		local n = GetNumBankSlots()
		if not ns.isSecret(n) then purchased = tonumber(n) or 0 end
	end
	if purchased <= 0 then return list end
	local startAt = LAST_BAG + 1
	if HAS_REAGENT and REAGENT_BAG >= startAt then startAt = REAGENT_BAG + 1 end
	local key = keyringId()
	for bag = startAt, startAt + maxn - 1 do
		if #list >= purchased then break end
		if bag ~= key and not (HAS_REAGENT and bag == REAGENT_BAG) and invSlot(bag) then
			list[#list + 1] = bag
		end
	end
	local plain = {}
	for _, bag in ipairs(list) do addBankBag(plain, {}, bag) end
	return plain
end

local function nextBankTab()
	if not (C_Bank and C_Bank.FetchNextPurchasableBankTabData) then return nil end
	local bankType = activeBankType()
	if bankType == nil then return nil end
	local ok, tab = pcall(C_Bank.FetchNextPurchasableBankTabData, bankType)
	if ok and not ns.isSecret(tab) and type(tab) == "table" then return tab end
end

local function bankSlotCost()
	local tab = nextBankTab()
	local cost = tab and tab.tabCost
	if not ns.isSecret(cost) and type(cost) == "number" and cost > 0 then return cost end
	if not GetBankSlotCost then return nil end
	local slotCost = GetBankSlotCost()
	if ns.isSecret(slotCost) or type(slotCost) ~= "number" or slotCost <= 0 then return nil end
	return slotCost
end

-- Classic bag slots still left to buy. A tab API that says "no" must not hide
-- this: that path is a bank tab, and this button buys a bag slot.
local function classicSlotRoom()
	local maxn = NUM_BANKBAGSLOTS or 7
	if type(maxn) ~= "number" or maxn < 1 then maxn = 7 end
	if not GetNumBankSlots then return nil end
	local n = GetNumBankSlots()
	if ns.isSecret(n) then return nil end
	return (tonumber(n) or 0) < maxn
end

local function canBuyBankSlot()
	-- Unknown (a secret count, or no count yet) still shows the +. Hiding it
	-- there left no way to buy the slot.
	local room = classicSlotRoom()
	if room ~= false then return true end
	if C_Bank and C_Bank.HasMaxBankTabs then
		local bankType = activeBankType()
		if bankType ~= nil then
			local ok, full = pcall(C_Bank.HasMaxBankTabs, bankType)
			if ok and not ns.isSecret(full) and full then return false end
		end
	end
	if C_Bank and C_Bank.CanPurchaseBankTab then
		local bankType = activeBankType()
		if bankType ~= nil then
			local ok, can = pcall(C_Bank.CanPurchaseBankTab, bankType)
			if ok and not ns.isSecret(can) and can then return true end
		end
	end
	local purchase = purchaseButton()
	if purchase and purchase.IsShown and purchase:IsShown() then return true end
	if classicSlotRoom() == false then return false end
	return bankSlotCost() ~= nil
end

-- The + sits on the game's purchase button's click. Opening the confirm, or
-- calling PurchaseSlot, from this addon taints it, and PurchaseBankTab is
-- then blocked. This only moves our click onto the game's button.
function ns.PlaceBankBuy()
	local function placeOver(cover, target)
		if not cover or not target then return false end
		local left, top = target:GetLeft(), target:GetTop()
		if type(left) ~= "number" or type(top) ~= "number" or ns.isSecret(left) or ns.isSecret(top) then return false end
		local scale, parentScale = target:GetEffectiveScale(), UIParent:GetEffectiveScale()
		if type(scale) ~= "number" or type(parentScale) ~= "number" or parentScale <= 0 or ns.isSecret(scale) then return false end
		local w, h = target:GetWidth(), target:GetHeight()
		if type(w) ~= "number" or type(h) ~= "number" or ns.isSecret(w) or ns.isSecret(h) or w <= 0 or h <= 0 then
			w, h = S, S
		end
		cover:ClearAllPoints()
		cover:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * scale / parentScale, top * scale / parentScale)
		cover:SetSize(w, h)
		return true
	end
	local win = _G.ZydeForeverBank
	local buy = win and win.buySlot
	local secure = win and win.buySecure
	local guard = win and win.buyGuard
	if InCombatLockdown() then return end
	local purchase = purchaseButton()
	if guard then
		local cover = win and win:IsShown() and purchase and purchase.IsShown and purchase:IsShown()
		if cover and not ns.isSecret(cover) and placeOver(guard, purchase) then guard:Show() else guard:Hide() end
	end
	if not buy or not secure then return end
	if not (win:IsShown() and buy:IsShown() and purchase) then
		secure:Hide()
		return
	end
	-- The game button opens CONFIRM_BUY_BANK_TAB. It is often hidden, and a
	-- click on a hidden button does nothing. PurchaseBankTab itself is blocked
	-- from addon code. Show that button, then click it, from the secure handler
	-- so the confirm stays the game's.
	if buy.zydeDirectBuy then
		secure:Hide()
		return
	end
	local bankType = activeBankType()
	if bankType ~= nil and secure:GetAttribute("banktype") ~= bankType then
		secure:SetAttribute("banktype", bankType)
	end
	-- A secure snippet cannot call Click(). Show the game button first, then
	-- let this button's click action press it once it is visible.
	pcall(function() secure:SetFrameRef("buy", purchase) end)
	if SecureHandlerWrapScript and not secure.zydeBuyWrap then
		local ok = pcall(SecureHandlerWrapScript, secure, "OnClick", secure, [[
local b = self:GetFrameRef("buy")
if not b then return end
local t = self:GetAttribute("banktype")
if t ~= nil then b:SetAttribute("overrideBankType", t) end
local f = b
for i = 1, 8 do
 if not f then break end
 if not f:IsShown() then f:Show() end
 f = f:GetParent()
end
b:Enable()
]])
		if ok then secure.zydeBuyWrap = true end
	end
	if secure:GetAttribute("clickbutton1") ~= purchase then
		secure:SetAttribute("type", "click")
		secure:SetAttribute("type1", "click")
		secure:SetAttribute("*type1", "click")
		secure:SetAttribute("macrotext", nil)
		secure:SetAttribute("macrotext1", nil)
		secure:SetAttribute("*macrotext1", nil)
		secure:SetAttribute("clickbutton", purchase)
		secure:SetAttribute("clickbutton1", purchase)
		secure:SetAttribute("*clickbutton1", purchase)
	end
	if placeOver(secure, buy) then secure:Show() else secure:Hide() end
end

-- The bag item sitting in a bank slot. A tab's own icon is often just the
-- question mark, which is not the bag.
local function plainTex(tex)
	if tex == nil or ns.isSecret(tex) or tex == "" or tex == 0 then return nil end
	if tex == QUESTION_MARK_ICON or tex == 134400 then return nil end
	if type(tex) == "string" and tex:find("QuestionMark") then return nil end
	if type(tex) ~= "string" and type(tex) ~= "number" then return nil end
	return tex
end
local function textureFromInv(slot)
	if not slot or ns.isSecret(slot) or type(slot) ~= "number" then return nil end
	if GetInventoryItemTexture then
		local tex = plainTex(GetInventoryItemTexture("player", slot))
		if tex then return tex end
	end
	if GetInventoryItemID then
		local id = GetInventoryItemID("player", slot)
		if not ns.isSecret(id) and type(id) == "number" and id > 0 then
			local icon
			if C_Item and C_Item.GetItemIconByID then icon = C_Item.GetItemIconByID(id)
			elseif GetItemIcon then icon = GetItemIcon(id) end
			return plainTex(icon)
		end
	end
end
local function bankBagTexture(bag, index)
	local tex = textureFromInv(invSlot(bag))
	if tex then return tex end
	if index and BankButtonIDToInvSlotID then
		local ok, slot = pcall(BankButtonIDToInvSlotID, index, true)
		if ok then
			tex = textureFromInv(slot)
			if tex then return tex end
		end
	end
	if index then
		local btn = _G["BankFrameBag" .. index] or _G["BankSlotsFrameBag" .. index]
		local icon = btn and (btn.icon or btn.Icon)
		if not icon and btn and btn.GetName then icon = _G[btn:GetName() .. "Icon"] end
		if icon and icon.GetTexture then
			tex = plainTex(icon:GetTexture())
			if tex then return tex end
		end
	end
end

function syncBankRow()
	local CHIP_W, CHIP_TEXT = S + 10, 26
	if not bankView or not bankView.win.bagRow then return end
	local win = bankView.win
	local ids = bankBagContainers()
	win.bagRow:SetFrameLevel((win:GetFrameLevel() or 1) + 30)
	local h = S + CHIP_TEXT
	for i, entry in ipairs(ids) do
		local bag = type(entry) == "table" and entry.bag or entry
		local b = win.bagSlots[i]
		if not b then
			b = bagSlot(bankView, bag, 0)
			win.bagSlots[i] = b
		end
		b.bag = bag
		b.tabName = type(entry) == "table" and entry.name or nil
		b:SetSize(CHIP_W, h)
		b.icon:ClearAllPoints()
		b.icon:SetPoint("TOP", 0, 0)
		b.icon:SetSize(S, S)
		if b.bg then
			b.bg:ClearAllPoints()
			b.bg:SetPoint("TOPLEFT", b.icon, "TOPLEFT", -1, 1)
			b.bg:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 1, -1)
		end
		b.count:ClearAllPoints()
		b.count:SetPoint("TOP", b.icon, "BOTTOM", 0, -1)
		b.count:SetPoint("LEFT", 0, 0)
		b.count:SetPoint("RIGHT", 0, 0)
		b.count:SetFontObject("GameFontHighlightSmall")
		b.count:SetJustifyH("CENTER")
		b.count:SetJustifyV("TOP")
		b.count:SetWordWrap(true)
		if b.nameText then b.nameText:Hide() end
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", (i - 1) * (CHIP_W + GAP), 0)
		local icon = type(entry) == "table" and entry.icon
		b.icon:SetTexture(bankBagTexture(bag, i) or plainTex(icon) or EMPTY_BAG_TEX)
		local hidden = bagContentsHidden(bag)
		if b.icon.SetDesaturated then b.icon:SetDesaturated(hidden) end
		b.icon:SetAlpha(hidden and 0.35 or 1)
		local n = numSlots(bag)
		if n > 0 then
			local free = plainNum(C_Container.GetContainerNumFreeSlots(bag))
			local used = math.max(0, n - free)
			b.count:SetText(used >= n and (used .. "/" .. n .. "\nFULL") or (used .. "/" .. n))
			if used >= n then b.count:SetTextColor(1, 0.25, 0.2) else b.count:SetTextColor(1, 1, 1) end
		else
			b.count:SetText("")
		end
		b:Show()
	end
	for i = #ids + 1, #win.bagSlots do win.bagSlots[i]:Hide() end
	local buy = win.buySlot
	if buy then
		if canBuyBankSlot() then
			local cost = bankSlotCost()
			local tab = nextBankTab()
			local afford = tab and not ns.isSecret(tab.canAfford) and tab.canAfford
			if afford == nil then
				local money = GetMoney()
				afford = cost and not ns.isSecret(money) and type(money) == "number" and money >= cost
			end
			buy:SetSize(S, S)
			if buy.icon then buy.icon:Hide() end
			if buy.plus then
				buy.plus:Show()
				buy.plus:SetTextColor(afford and 1 or 0.45, afford and 0.82 or 0.45, afford and 0 or 0.45)
			end
			if buy.label then buy.label:Hide() end
			if buy.costText then buy.costText:Hide() end
			buy.cost = cost
			buy.modern = tab and true or false
			if buy.zydeDirectBuy and not InCombatLockdown() then
				local bankType = activeBankType()
				if bankType ~= nil then buy:SetAttribute("overrideBankType", bankType) end
			end
			-- The next chip on this row, lined up with the bag icons. The
			-- title-bar spot sat apart from the bar.
			local inset = (CHIP_W - S) / 2
			local x = (bankBagsShown() and (#ids * (CHIP_W + GAP)) or 0) + inset
			if bankBagsShown() then
				buy:SetParent(win.bagRow)
				buy:SetFrameLevel((win.bagRow:GetFrameLevel() or 1) + 5)
				buy:ClearAllPoints()
				buy:SetPoint("TOPLEFT", x, 0)
			else
				-- No bag row: the spot it would use is where the items start, so
				-- the + goes in the title bar, left of the bag toggle.
				buy:SetParent(win)
				buy:SetFrameLevel((win:GetFrameLevel() or 1) + 40)
				buy:SetSize(22, 22)
				buy:ClearAllPoints()
				if win.bagToggle then
					buy:SetPoint("RIGHT", win.bagToggle, "LEFT", -6, 0)
				else
					buy:SetPoint("TOPLEFT", PAD + x, -32)
				end
			end
			buy:Show()
		else
			buy:Hide()
		end
	end
	local grew = bankView.bagRowHeight ~= h
	bankView.bagRowHeight = h
	win.bagRow:SetHeight(h)
	bankView.tabNote = #ids == 1 and "1 tab" or (#ids .. " tabs")
	if win:IsShown() then bankView:SetTitle() end
	bankView:PlaceContent()
	if grew and win:IsShown() and not InCombatLockdown() and not bankView.layingRow then
		bankView.layingRow = true
		bankView:Layout()
		bankView.layingRow = false
	end
end

-- Same default as the bag row on your bags: hidden until the button is on.
-- Hidden extra bank bags leave the window. The main bank stays.
function bankBagsShown() return db().bankSlotsShown and true or false end
local function shownBankBags()
	local list = bankBags()
	if bankBagsShown() then return list end
	local out = {}
	for _, bag in ipairs(list) do
		if BANK_MAIN and bag == BANK_MAIN then out[#out + 1] = bag end
	end
	if #out == 0 then return list end
	return out
end

local function buildBank()
	local v = newView({
		frameName = "ZydeForeverBank", bags = function() return withoutHidden(shownBankBags()) end, posKey = "bankPos", stackKey = "bank",
		titleText = "Bank",
		defaultPoint = { "TOPLEFT", UIParent, "TOPLEFT", 20, -110 },
		bagRowShown = bankBagsShown,
	})
	local win = v.win
	win.bagRow = CreateFrame("Frame", nil, win)
	win.bagRow:SetPoint("TOPLEFT", PAD, -32)
	win.bagRow:SetSize(INNER_W, S)
	win.bagSlots = {}
	-- Blizzard's purchase button. A hardware click on it opens CONFIRM_BUY_BANK_TAB.
	-- Calling PurchaseBankTab from this addon is blocked.
	local madeBuy, buyBtn = pcall(CreateFrame, "Button", nil, win.bagRow, "BankPanelPurchaseButtonScriptTemplate")
	if not madeBuy or not buyBtn then
		buyBtn = CreateFrame("Button", nil, win.bagRow)
	else
		buyBtn.zydeDirectBuy = true
	end
	win.buySlot = buyBtn
	win.buySlot:SetSize(S, S)
	-- Used only when the purchase template is missing. A secure button over the
	-- + clicks the game's purchase button. It is not a child of this window: a
	-- secure child would protect the window.
	local made, secureBtn = pcall(CreateFrame, "Button", "ZydeForeverBankBuy", UIParent, "SecureActionButtonTemplate,SecureHandlerBaseTemplate")
	if not made or not secureBtn then
		secureBtn = _G.ZydeForeverBankBuy or CreateFrame("Button", "ZydeForeverBankBuy", UIParent, "SecureActionButtonTemplate")
	end
	win.buySecure = secureBtn
	win.buySecure:SetSize(S, S)
	win.buySecure:SetFrameStrata("TOOLTIP")
	win.buySecure:SetFrameLevel(100)
	win.buySecure:RegisterForClicks("LeftButtonUp")
	win.buySecure:EnableMouse(true)
	if win.buySecure.SetMouseClickEnabled then win.buySecure:SetMouseClickEnabled(true) end
	if win.buySecure.SetMouseMotionEnabled then win.buySecure:SetMouseMotionEnabled(true) end
	if win.buySecure.SetPropagateMouseClicks then win.buySecure:SetPropagateMouseClicks(false) end
	local buyHlSecure = win.buySecure:CreateTexture(nil, "HIGHLIGHT")
	buyHlSecure:SetAllPoints()
	buyHlSecure:SetColorTexture(1, 1, 1, 0.15)
	win.buySecure:SetScript("OnEnter", function()
		local self = win.buySlot
		GameTooltip:SetOwner(win.buySecure, "ANCHOR_BOTTOM")
		GameTooltip:AddLine(self.modern and "Buy a bank tab" or "Buy a bank bag slot")
		if self.cost then
			GameTooltip:AddLine("Costs " .. moneyText(self.cost), 1, 1, 1)
		end
		if not self.modern then
			GameTooltip:AddLine("The new slot starts empty. Drop a bag on it.", 0.6, 0.8, 1, true)
		end
		GameTooltip:Show()
	end)
	win.buySecure:SetScript("OnLeave", function() GameTooltip:Hide() end)
	win.buySecure:Hide()
	-- The game's purchase button stays mouse-on (muting it taints the buy).
	-- This cover sits on that invisible button so it does not take stray clicks.
	win.buyGuard = CreateFrame("Frame", nil, UIParent)
	-- Above the faded game bank, under this window, so it cannot eat the +.
	win.buyGuard:SetFrameStrata("HIGH")
	win.buyGuard:SetFrameLevel(10)
	win.buyGuard:EnableMouse(true)
	if win.buyGuard.SetToplevel then win.buyGuard:SetToplevel(true) end
	win.buyGuard:Hide()
	win.buySlot.bg = win.buySlot:CreateTexture(nil, "BACKGROUND")
	win.buySlot.bg:SetPoint("TOPLEFT", -1, 1)
	win.buySlot.bg:SetPoint("BOTTOMRIGHT", 1, -1)
	win.buySlot.bg:SetColorTexture(0, 0, 0, 1)
	win.buySlot.icon = win.buySlot:CreateTexture(nil, "ARTWORK")
	win.buySlot.icon:SetAllPoints()
	win.buySlot.icon:SetTexture(EMPTY_BAG_TEX)
	win.buySlot.plus = win.buySlot:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	win.buySlot.plus:SetPoint("CENTER", 0, 0)
	win.buySlot.plus:SetText("+")
	local buyHl = win.buySlot:CreateTexture(nil, "HIGHLIGHT")
	buyHl:SetAllPoints()
	buyHl:SetColorTexture(1, 1, 1, 0.15)
	win.buySlot:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine(self.modern and "Buy a bank tab" or "Buy a bank bag slot")
		if self.cost then
			GameTooltip:AddLine("Costs " .. moneyText(self.cost), 1, 1, 1)
		end
		if not self.modern then
			GameTooltip:AddLine("The new slot starts empty. Drop a bag on it.", 0.6, 0.8, 1, true)
		end
		GameTooltip:Show()
	end)
	win.buySlot:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- The purchase template takes the click itself. Otherwise the secure button
	-- over this one does, and this one must not keep the mouse.
	if not win.buySlot.zydeDirectBuy then
		win.buySlot:EnableMouse(false)
		if win.buySlot.SetMouseClickEnabled then win.buySlot:SetMouseClickEnabled(false) end
	else
		win.buySlot:EnableMouse(true)
		if win.buySlot.SetMouseClickEnabled then win.buySlot:SetMouseClickEnabled(true) end
		win.buySlot:RegisterForClicks("LeftButtonUp")
	end
	win.buySlot:Hide()
	v:PlaceContent()
	local toggle = CreateFrame("Button", nil, win)
	toggle:SetSize(22, 22)
	toggle:SetPoint("RIGHT", win.search, "LEFT", -10, 0)
	toggle:SetNormalTexture(EMPTY_BAG_TEX)
	toggle:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	toggle:SetScript("OnClick", function()
		if InCombatLockdown() then return end
		db().bankSlotsShown = not bankBagsShown()
		v:PlaceContent()
		v.dirty = true
		v:Layout()
	end)
	toggle:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(bankBagsShown() and "Hide bank bags" or "Show bank bags")
		GameTooltip:AddLine("The extra bank bags. The main bank stays. Hidden bags leave this window.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
	win.bagToggle = toggle
	-- Room for the bag toggle and the + beside it.
	win.search:SetWidth(105)
	win.title:SetWidth(INNER_W - 105 - 6 - 24 - 40 - 28)
	win.restackBtn = win.AddButton("Restack", 80, "Restack",
		"Joins part stacks, then packs the bank and its bags into the same category order as the sorted bags. A reagent bag only takes crafting reagents. Empty slots end up last. The number is how many slots joining stacks would free.",
		function() restack(bankBags()) end)
	win:SetScript("OnShow", function()
		v:Place()
		pcall(syncBankRow)
		if v.dirty and not InCombatLockdown() then v:Layout() else v:Repaint() end
	end)
	-- Closing this window ends the bank visit, like closing the game's.
	-- A hide during the open itself does not: something was closing this
	-- window as the banker opened, and that also closed the visit.
	win:SetScript("OnHide", function()
		if not InCombatLockdown() then
			if win.buySecure then win.buySecure:Hide() end
			if win.buyGuard then win.buyGuard:Hide() end
		end
		if bankOpening then return end
		-- CloseBankFrame hides a UI panel. Doing that inside Escape's own
		-- close taints the panel manager, and the other windows stay open.
		if not gameBankShown and CloseBankFrame then
			C_Timer.After(0, function()
				local live = bankFrame()
				if gameBankShown or (bankView and bankView.win:IsShown()) then return end
				if live and live:IsShown() then pcall(CloseBankFrame) end
			end)
		end
	end)
	return v
end

---------------------------------------------------------------------------
-- Follow the game's bags: they still open and close as always, but inside a
-- hidden frame. Your bags window shows while any of them is open.
---------------------------------------------------------------------------
local hidden = CreateFrame("Frame")
hidden:Hide()

local function blizzFrames()
	local list = {}
	if ContainerFrameCombinedBags then list[#list + 1] = ContainerFrameCombinedBags end
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f then list[#list + 1] = f end
	end
	return list
end

-- Bag windows the game opens for the bank itself. They are not this window's
-- items, and they are not children of BankFrame, so fading that frame leaves
-- them on screen.
function ns.HideStrayBankFrames(hide)
	local function fade(f)
		if not f then return end
		if hide then
			if f.SetAlpha then f:SetAlpha(0) end
			muteMouse(f)
		elseif f.SetAlpha then
			f:SetAlpha(1)
		end
	end
	-- The combined bag window is where this client draws the bank tabs.
	-- It is not a child of BankFrame, so fading BankFrame left it up.
	fade(ContainerFrameCombinedBags)
	local n = NUM_CONTAINER_FRAMES or 13
	if type(n) ~= "number" or n < 13 then n = 13 end
	for i = 1, n do
		local f = _G["ContainerFrame" .. i]
		if f then fade(f) end
	end
	local bank = _G.BankFrame
	local panel = bank and bank.BankPanel
	if hide and panel and panel.itemButtonPool and panel.itemButtonPool.EnumerateActive then
		for item in panel.itemButtonPool:EnumerateActive() do
			if item and item.SetAlpha then item:SetAlpha(0) end
		end
	end
end

local function blizzOpen()
	for _, f in ipairs(blizzFrames()) do
		local id = f.GetID and f:GetID()
		-- Only the backpack and bags. The keyring rides along in this window,
		-- and the bank's own bags keep their windows.
		if f:IsShown() and (f == ContainerFrameCombinedBags or isEquippedBag(id)) then return true end
	end
	return false
end

local syncing = false
local function sync()
	if not bagsView or syncing then return end
	local win = bagsView.win
	if blizzOpen() then
		syncing = true
		if not win:IsShown() then win:Show() end
		syncing = false
	elseif win:IsShown() then
		-- CloseAllBags runs inside Escape, before the other windows close.
		-- Hiding this window from that hook runs OnHide there, and Escape
		-- then stops before the panels close. Hide on the next frame instead.
		C_Timer.After(0, function()
			if not bagsView or syncing then return end
			if not blizzOpen() and bagsView.win:IsShown() then
				syncing = true
				bagsView.win:Hide()
				syncing = false
			end
		end)
	end
end

function closeBlizzard()
	if syncing then return end
	syncing = true
	-- CloseAllBags and CloseBag from this addon taint the bag close. Escape
	-- calls CloseAllBags itself, and a tainted bag close stops the windows
	-- after it from closing. Hide the frames this window replaced instead.
	local bank = bankFrame()
	local bankUp = bank and bank:IsShown()
	for _, f in ipairs(blizzFrames()) do
		if f:IsShown() then
			local id = f.GetID and f:GetID()
			-- The combined window is the bank's tabs while the banker is open.
			if f == ContainerFrameCombinedBags and bankUp then
				-- leave the bank tabs
			elseif f == ContainerFrameCombinedBags or isMine(id) then
				pcall(f.Hide, f)
			end
		end
	end
	syncing = false
end

---------------------------------------------------------------------------
-- The bank from your last visit. The game only sends bank slots while you
-- are at a banker, so this window remembers them. You can look, link, and
-- mark Perma. Moving items waits until you are at a banker.
---------------------------------------------------------------------------
local memoryWin, layoutMemory

local function charKey()
	local name = UnitName("player")
	if ns.isSecret(name) or type(name) ~= "string" or name == "" then return nil end
	return name
end

local function savedBank()
	local key = charKey()
	local all = key and db().bankSeen
	if type(all) ~= "table" then return nil end
	local row = all[key]
	return type(row) == "table" and row or nil
end

local function rememberBank(force)
	local f = bankFrame()
	if not force and not (f and f:IsShown()) then return end
	local bags = bankBags()
	if #bags == 0 then return end
	local key = charKey()
	if not key then return end
	local data, free, extra, _, slots = gather(bags, "bank")
	local items = {}
	for _, sec in ipairs(SECTIONS) do
		for group, list in pairs(data[sec] or {}) do
			for _, e in ipairs(list) do
				local info = e.info
				local id = info and info.itemID
				if id and not ns.isSecret(id) and type(id) == "number" then
					local n = 0
					if e.slots and #e.slots > 1 then
						for _, s in ipairs(e.slots) do
							local other = C_Container.GetContainerItemInfo(s.bag, s.slot)
							if other and not ns.isSecret(other.itemID) and other.itemID == id then
								local sc = other.stackCount
								n = n + ((not ns.isSecret(sc) and type(sc) == "number") and sc or 1)
							end
						end
					end
					if n == 0 then
						local sc = info.stackCount
						n = (not ns.isSecret(sc) and type(sc) == "number") and sc or 1
					end
					local link, icon, name, q = info.hyperlink, info.iconFileID, e.name, info.quality
					if ns.isSecret(link) or type(link) ~= "string" then link = nil end
					if ns.isSecret(icon) then icon = nil end
					if ns.isSecret(name) or type(name) ~= "string" then name = "" end
					if ns.isSecret(q) or type(q) ~= "number" then q = 1 end
					items[#items + 1] = {
						id = id, n = n, q = q, icon = icon, link = link, name = name,
						sec = sec, group = group,
						quest = (sec == "General" and group == "Quest") or nil,
					}
				end
			end
		end
	end
	-- An empty read while the old one had items is the bank closing under
	-- us (slots still counted, items already gone), not an empty bank.
	local old = savedBank()
	if #items == 0 and old and type(old.items) == "table" and #old.items > 0 then return end
	local savedExtra = {}
	for k, v in pairs(extra or {}) do
		if type(k) == "string" and type(v) == "number" and v > 0 then savedExtra[k] = v end
	end
	db().bankSeen = db().bankSeen or {}
	db().bankSeen[key] = { free = free or 0, slots = slots or 0, extra = savedExtra, items = items, at = time() }
	if ns.RefreshBankMemory then ns.RefreshBankMemory() end
	if paintBankButton then paintBankButton() end
	if bankView and bankView.win:IsShown() then syncBankRow() end
	if ns.RefreshInfoBar then ns.RefreshInfoBar() end
end

-- Used slots and size of the bank. Live while the bank is open, otherwise the last visit.
function ns.BankUsage()
	local f = bankFrame()
	if f and f:IsShown() then
		-- (only the slot counts: gather() would sort and check every item, and this runs for
		-- the Bank button, the info bar and the bank row on every bag change)
		local free, slots = 0, 0
		for _, bag in ipairs(bankBags()) do
			local fr, fam = C_Container.GetContainerNumFreeSlots(bag)
			fr, fam = plainNum(fr), plainNum(fam)
			if isOrdinaryBag(bag, fam) then
				free = free + fr
				slots = slots + numSlots(bag)
			end
		end
		if slots > 0 then return math.max(0, slots - free), slots end
	end
	local saved = savedBank()
	if saved and type(saved.slots) == "number" and saved.slots > 0 then
		local freeN = type(saved.free) == "number" and saved.free or 0
		return math.max(0, saved.slots - freeN), saved.slots
	end
end

paintBankButton = function()
	local btn = bagsView and bagsView.win and bagsView.win.bankBtn
	if not btn then return end
	local used, slots = ns.BankUsage()
	local text = "Bank"
	if used and slots and slots > 0 then
		text = "Bank " .. usageLabel(slots - used, slots)
	end
	btn:SetText(text)
	local fs = btn.GetFontString and btn:GetFontString()
	local w = fs and fs.GetStringWidth and fs:GetStringWidth() or (#text * 6)
	if ns.isSecret(w) or type(w) ~= "number" then w = #text * 6 end
	btn:SetWidth(math.max(56, w + 24))
	if bagsView.win.Flow then bagsView.win.Flow() end
end

local function buildMemory()
	local win = CreateFrame("Frame", "ZydeForeverBankMemory", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	memoryWin = win
	win:SetWidth(INNER_W + PAD * 2)
	win:SetHeight(160)
	-- Above the reminder icons (which sit in HIGH), so a reminder by your
	-- character never draws on top of your bags.
	win:SetFrameStrata("HIGH")
	win:SetFrameLevel(60)
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:EnableMouse(true)
	win:SetMovable(true)
	win:RegisterForDrag("LeftButton")
	if win.SetBackdrop then
		win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		win:SetBackdropColor(0.06, 0.06, 0.07, 0.95)
		win:SetBackdropBorderColor(0, 0, 0, 1)
	end
	tinsert(UISpecialFrames, "ZydeForeverBankMemory")
	win:Hide()

	local function savePos()
		local r, btm = win:GetRight(), win:GetBottom()
		if ns.isSecret(r) or ns.isSecret(btm) or type(r) ~= "number" or type(btm) ~= "number" then return end
		db().bankMemoryPos = { x = r, y = btm }
	end
	local function place()
		win:ClearAllPoints()
		local p = db().bankMemoryPos
		if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" then
			win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", p.x, p.y)
		else
			local bags = _G.ZydeForeverBags
			if bags and bags.view and bags.GetNumPoints and bags:GetNumPoints() == 0 then
				bags.view:Place()
			end
			if bags and bags.GetNumPoints and bags:GetNumPoints() > 0 then
				win:SetPoint("TOPRIGHT", bags, "TOPLEFT", -8, 0)
			else
				win:SetPoint("CENTER", -220, 40)
			end
		end
	end
	win:SetScript("OnDragStart", function(self) self:StartMoving() end)
	win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() savePos() end)

	win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	win.title:SetPoint("TOPLEFT", PAD, -9)
	win.title:SetWidth(INNER_W - 140 - 40)
	win.title:SetJustifyH("LEFT")
	win.title:SetWordWrap(false)
	win.title:SetText("Bank")
	win.close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	win.close:SetPoint("TOPRIGHT", 2, 2)
	win.close:SetScript("OnClick", function() win:Hide() end)

	local ok, search = pcall(CreateFrame, "EditBox", nil, win, "SearchBoxTemplate")
	if not ok or not search then search = CreateFrame("EditBox", nil, win, "InputBoxTemplate") end
	search:SetSize(140, 20)
	search:SetAutoFocus(false)
	search:SetPoint("RIGHT", win.close, "LEFT", -6, 0)
	search:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	win.search = search

	win.content = CreateFrame("Frame", nil, win)
	win.content:SetPoint("TOPLEFT", PAD, -34)
	win.content:SetWidth(INNER_W)
	win.content:SetHeight(10)
	local note = win.content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	note:SetPoint("TOPLEFT", 0, -8)
	note:SetWidth(INNER_W)
	note:SetJustifyH("LEFT")
	note:SetText("Visit a banker once. This window keeps what was there.")
	note:Hide()

	local pool, heads, labels = {}, {}, {}
	local function button(i)
		local b = pool[i]
		if b then return b end
		b = CreateFrame("Button", nil, win.content, BackdropTemplateMixin and "BackdropTemplate" or nil)
		b:SetSize(S, S)
		if b.SetBackdrop then
			b:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
		end
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetPoint("TOPLEFT", 1, -1)
		b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
		b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		b.count:SetPoint("BOTTOMRIGHT", -2, 2)
		b.req = b:CreateFontString(nil, "OVERLAY")
		markFont(b.req, 10)
		b.req:SetPoint("TOPRIGHT", -1, -1)
		b.req:SetJustifyH("RIGHT")
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnClick", function(self, mouse)
			if IsModifiedClick("CHATLINK") and self.link then
				if ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) end
				return
			end
			if mouse == "LeftButton" and IsAltKeyDown() and self.itemID then
				togglePerma(self.itemID)
				layoutMemory()
				if bagsView and bagsView.win:IsShown() and not InCombatLockdown() then
					bagsView.dirty = true
					bagsView:Layout()
				end
			end
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			local link = self.link or (self.itemID and ("item:" .. self.itemID))
			if link then GameTooltip:SetHyperlink(link) end
			GameTooltip:AddLine("From your last bank visit. You can look, not move it.", 0.6, 0.8, 1, true)
			GameTooltip:AddLine("Alt-click: " .. (ns.IsPerma(self.itemID) and "take out of Perma" or "keep in Perma"), 0.6, 0.8, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		pool[i] = b
		return b
	end
	local function head(i)
		local h = heads[i]
		if h then return h end
		h = CreateFrame("Button", nil, win.content)
		h:SetSize(INNER_W, HEAD_H - 4)
		h.icon = h:CreateTexture(nil, "ARTWORK")
		h.icon:SetSize(14, 14)
		h.icon:SetPoint("LEFT", 0, 0)
		h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		h.text:SetPoint("LEFT", h.icon, "RIGHT", 4, 0)
		h.line = h:CreateTexture(nil, "ARTWORK")
		h.line:SetColorTexture(1, 0.82, 0, 0.25)
		h.line:SetHeight(1)
		h.line:SetPoint("LEFT", h.text, "RIGHT", 8, 0)
		h.line:SetPoint("RIGHT")
		h.fold = function(btn)
			collapsed()[btn.section] = not collapsed()[btn.section] or nil
			layoutMemory()
			if InCombatLockdown() then
				for _, v in pairs(views) do v.dirty = true end
				return
			end
			for _, v in pairs(views) do
				v.dirty = true
				if v.win:IsShown() then v:Layout() end
			end
		end
		armFold(h)
		heads[i] = h
		return h
	end
	local function label(i)
		local t = labels[i]
		if t then return t end
		t = win.content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		t:SetJustifyH("LEFT")
		t:SetWordWrap(false)
		t:SetTextColor(0.85, 0.85, 0.85)
		labels[i] = t
		return t
	end

	local function paintItem(b, it)
		b.itemID, b.link = it.id, it.link
		local icon = it.icon
		if not icon and GetItemIcon then
			icon = ns.safe(GetItemIcon, it.id)
			if ns.isSecret(icon) then icon = nil end
		end
		b.icon:SetTexture(icon)
		if it.n > 1 then b.count:SetText(it.n) b.count:Show() else b.count:Hide() end
		local qr, qg, qb = 0.4, 0.4, 0.4
		local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.q]
		if c and type(c.r) == "number" and not ns.isSecret(c.r) then qr, qg, qb = c.r, c.g, c.b end
		if b.SetBackdropBorderColor then b:SetBackdropBorderColor(qr, qg, qb, 1) end
		b.req:Hide()
		local name, _, _, _, req, _, _, _, equip, _, _, classID = ns.safe(getInfoAny, it.link or it.id)
		if type(name) == "string" and not ns.isSecret(name) and it.name == "" then it.name = name end
		req = (not ns.isSecret(req) and type(req) == "number") and req or nil
		equip = (not ns.isSecret(equip) and type(equip) == "string") and equip or ""
		classID = (not ns.isSecret(classID) and type(classID) == "number") and classID or nil
		if classID == 2 or (classID == 4 and equip ~= "") then
			local getLevel = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
			local lvl = getLevel and ns.safe(getLevel, it.link or it.id)
			if not ns.isSecret(lvl) and type(lvl) == "number" and lvl > 1 then
				local mine = UnitLevel("player")
				local low = req and req > 1 and not ns.isSecret(mine) and type(mine) == "number" and mine < req
				b.req:SetText(lvl)
				if low then
					b.req:SetTextColor(1, 0.25, 0.2)
				else
					b.req:SetTextColor(qr, qg, qb)
				end
				b.req:Show()
			end
		end
		local text = (search:GetText() or ""):lower()
		local show = text == "" or (it.name or ""):lower():find(text, 1, true) ~= nil
		b:SetAlpha(show and 1 or 0.25)
	end

	local lastVisit = win.content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	lastVisit:SetPoint("TOPLEFT", 0, 0)
	local laying = false
	layoutMemory = function()
		if laying or not win:IsShown() then return end
		laying = true
		local saved = savedBank()
		win.title:SetText(saved and storageTitle("Bank", saved.free, saved.slots, saved.extra) or "Bank")
		local dated = saved and type(saved.at) == "number"
		lastVisit:SetShown(dated == true)
		if dated then lastVisit:SetText("Last visit  " .. date("%m/%d %I:%M%p", saved.at)) end
		for _, h in ipairs(heads) do h:Hide() end
		for _, t in ipairs(labels) do t:Hide() end
		for _, b in ipairs(pool) do b:Hide() end
		if not saved then
			note:Show()
			win.content:SetHeight(36)
			win:SetHeight(34 + 36 + PAD)
			laying = false
			return
		end
		note:Hide()
		local data = {}
		for _, sec in ipairs(SECTIONS) do data[sec] = {} end
		for _, it in ipairs(saved.items or {}) do
			local info = { itemID = it.id, hyperlink = it.link, quality = it.q }
			local okCat, sec, group = pcall(categorize, info)
			if not okCat or type(sec) ~= "string" or not data[sec] then sec, group = it.sec, it.group end
			if it.quest and not ns.IsPerma(it.id) and group ~= "Quest" then sec, group = "General", "Quest" end
			if type(sec) ~= "string" or not data[sec] then sec, group = "General", "Other" end
			group = group or "Other"
			data[sec][group] = data[sec][group] or {}
			table.insert(data[sec][group], it)
		end
		for _, groups in pairs(data) do
			for _, list in pairs(groups) do
				table.sort(list, function(a, b)
					if a.q ~= b.q then return a.q > b.q end
					return (a.name or "") < (b.name or "")
				end)
			end
		end
		local used, labelUsed, headUsed, y = 0, 0, 0, dated and LABEL_H + 4 or 0
		local content = win.content
		for _, sec in ipairs(SECTIONS) do
			local groups = data[sec]
			local order = groupOrder(sec, groups)
			if #order > 0 then
				headUsed = headUsed + 1
				local h = head(headUsed)
				h.section = sec
				local folded = collapsed()[sec]
				local n = 0
				for _, gname in ipairs(order) do n = n + #groups[gname] end
				h.text:SetText(sec .. (folded and ("  |cff888888(" .. n .. ")|r") or ""))
				h.icon:SetTexture(folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
				h:ClearAllPoints()
				h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
				h:Show()
				y = y + HEAD_H
				if not folded then
					local x, rowH = 0, 0
					for _, gname in ipairs(order) do
						local list = groups[gname]
						local cols = math.min(#list, COLS)
						local w = cols * (S + GAP) - GAP
						if x > 0 and x + w > INNER_W then
							x = 0
							y = y + rowH + 6
							rowH = 0
						end
						labelUsed = labelUsed + 1
						local l = label(labelUsed)
						l:ClearAllPoints()
						l:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
						l:SetWidth(math.max(w, S))
						l:SetText(gname)
						l:Show()
						for i, it in ipairs(list) do
							used = used + 1
							local b = button(used)
							local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
							b:ClearAllPoints()
							b:SetPoint("TOPLEFT", content, "TOPLEFT", x + col * (S + GAP), -(y + LABEL_H + row * (S + GAP)))
							paintItem(b, it)
							b:Show()
						end
						local rows = math.ceil(#list / cols)
						rowH = math.max(rowH, LABEL_H + rows * (S + GAP) - GAP)
						x = x + w + GROUP_GAP
					end
					y = y + rowH + 10
				end
			end
		end
		content:SetHeight(math.max(10, y))
		win:SetHeight(y + 34 + PAD + 8)
		laying = false
	end

	search:HookScript("OnTextChanged", function() layoutMemory() end)
	win:SetScript("OnShow", function()
		place()
		layoutMemory()
	end)
end

function ns.RefreshBankMemory()
	if layoutMemory then layoutMemory() end
end

function ns.ArmBagUses()
	if InCombatLockdown() or not bagsView then return end
	local w = bagsView.win
	if w:IsShown() or w.arming then return end
	w.arming = true
	w:SetAlpha(0)
	w:Show()
	refreshUses()
	w:Hide()
	w:SetAlpha(1)
	w.arming = false
end

function ns.BindBagKeys()
	if InCombatLockdown() or not bagsView then return end
	local host = useLayer()
	local bagHost = host.bags
	if not bagHost then return end
	local opener = _G.ZydeForeverBagOpen
	if not opener then
		opener = CreateFrame("Button", "ZydeForeverBagOpen", UIParent, "SecureActionButtonTemplate, SecureHandlerClickTemplate")
		opener:SetSize(1, 1)
		opener:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
		opener:SetFrameStrata("DIALOG")
		opener:SetFrameLevel(1)
		opener:EnableMouse(false)
		if opener.SetMouseClickEnabled then opener:SetMouseClickEnabled(false) end
		if opener.SetMouseMotionEnabled then opener:SetMouseMotionEnabled(false) end
		opener:RegisterForClicks("AnyUp")
		-- PostClick runs after the secure snippet, in normal addon code.
		-- The bag window is toggled here. A timer started from the secure
		-- snippet's attribute change never raised the window, and the bag key
		-- is overridden, so nothing else opens it.
		opener:HookScript("PostClick", function(self)
			if self.zydeToggle then self.zydeToggle() end
		end)
	end
	opener.zydeToggle = function()
		local w = bagsView and bagsView.win
		if not w or w.arming then return end
		local now = GetTime()
		if w.bagClickAt == now then return end
		w.bagClickAt = now
		if w:IsShown() then w:Hide() else w:Show() end
	end
	-- Keep the host on the full-screen use layer. The open button is 1x1, and
	-- a use button parented under that lands off its slot. The host shows
	-- itself, so it does not have to be a child of the open button. It is
	-- not a child of the bag window.
	if bagHost:GetParent() ~= host then bagHost:SetParent(host) end
	bagHost:ClearAllPoints()
	bagHost:SetAllPoints(host)
	bagHost:SetFrameStrata("DIALOG")
	bagHost:EnableMouse(false)
	if bagHost.SetMouseClickEnabled then bagHost:SetMouseClickEnabled(false) end
	if bagHost.SetMouseMotionEnabled then bagHost:SetMouseMotionEnabled(false) end
	if not bagsView.win:IsShown() and bagHost:IsShown() then bagHost:Hide() end
	-- A parent change can leave the old anchor in place while the cached
	-- slot position still matches, and the button is not moved back.
	for _, b in ipairs(bagsView.pool) do
		if b.use then b.use.lx, b.use.ly = nil, nil end
	end
	if not opener:IsShown() then opener:Show() end
	opener:EnableMouse(false)
	-- Escape hides the bag window in a fight. Addon code cannot hide the
	-- protected use host then, so a secure wrap does it. The same wrap shows
	-- the host again when the bags open during a fight.
	if not bagsView.win.zydeUseWrap and SecureHandlerWrapScript then
		local header = _G.ZydeForeverBagUseWrap
		if not header then
			header = CreateFrame("Frame", "ZydeForeverBagUseWrap", UIParent, "SecureHandlerBaseTemplate")
		end
		header:SetFrameRef("host", bagHost)
		local hideOk = pcall(SecureHandlerWrapScript, bagsView.win, "OnHide", header, [[
			local host = owner:GetFrameRef("host")
			if host then host:Hide() end
		]])
		local showOk = pcall(SecureHandlerWrapScript, bagsView.win, "OnShow", header, [[
			local host = owner:GetFrameRef("host")
			if host then host:Show() end
		]])
		if hideOk and showOk then bagsView.win.zydeUseWrap = true end
	end
	-- The host shows and hides itself. The open click only asks it to, so a
	-- failed host Show cannot abort the click before PostClick opens the bags.
	bagHost:SetAttribute("_onattributechanged", [[
		if name ~= "zydehost" then return end
		if value == 1 then self:Show() else self:Hide() end
	]])
	-- Do not Show or Hide the bag window in this snippet. That re-enters through
	-- OnShow until the client aborts the click. PostClick toggles the window
	-- after this snippet returns.
	opener:SetAttribute("_onclick", [[
		local bags = self:GetFrameRef("bags")
		local uses = self:GetFrameRef("uses")
		if not uses then return end
		if bags and bags:IsShown() then
			uses:SetAttribute("zydehost", 0)
		else
			uses:SetAttribute("zydehost", 1)
		end
	]])
	opener:SetFrameRef("bags", bagsView.win)
	opener:SetFrameRef("uses", bagHost)
	if ClearOverrideBindings then ClearOverrideBindings(opener) end
	if GetBindingKey and SetOverrideBindingClick then
		for _, cmd in ipairs({ "OPENALLBAGS", "TOGGLEBACKPACK", "TOGGLEBAG1", "TOGGLEBAG2", "TOGGLEBAG3", "TOGGLEBAG4" }) do
			local a, b = GetBindingKey(cmd)
			if a then SetOverrideBindingClick(opener, false, a, "ZydeForeverBagOpen") end
			if b then SetOverrideBindingClick(opener, false, b, "ZydeForeverBagOpen") end
		end
	end
	local function wrap(btn)
		-- Flags stay off the bag buttons. A field written on those secure
		-- buttons taints their click, and the bag open that follows taints
		-- Escape's close.
		ns.bagOpenWrapped = ns.bagOpenWrapped or {}
		if not btn or ns.bagOpenWrapped[btn] or not SecureHandlerWrapScript then return end
		local ok = pcall(SecureHandlerWrapScript, btn, "OnClick", opener, [[
			local bags = owner:GetFrameRef("bags")
			local uses = owner:GetFrameRef("uses")
			if uses then
				if bags and bags:IsShown() then
					uses:SetAttribute("zydehost", 0)
				else
					uses:SetAttribute("zydehost", 1)
				end
			end
			return true
		]])
		if ok then
			ns.bagOpenWrapped[btn] = true
			btn:HookScript("PostClick", function()
				if opener.zydeToggle then opener.zydeToggle() end
			end)
		end
	end
	wrap(MainMenuBarBackpackButton)
	wrap(KeyRingButton)
	wrap(CharacterReagentBag0Slot)
	for i = 0, 3 do wrap(_G["CharacterBag" .. i .. "Slot"]) end
end

local installed = false
local function install()
	if installed or not on() or InCombatLockdown() then return end
	installed = true
	bagsView = buildBags()
	bankView = buildBank()
	buildMemory()
	-- The same frames also show bank bags: each time one opens, it goes in the
	-- hidden frame for your own bags and back on screen for a bank bag.
	for _, f in ipairs(blizzFrames()) do
		if f == ContainerFrameCombinedBags then
			f:SetParent(hidden)
		else
			local function place(self)
				local id = self:GetID()
				local want = isMine(id) and hidden or UIParent
				if self:GetParent() ~= want then self:SetParent(want) end
			end
			place(f)
			hooksecurefunc(f, "Show", function(self)
				place(self)
				-- The keyring button opens your bags. A bank visit can also
				-- show that frame; the bags stay as they were.
				if syncing or not isKeyring(self:GetID()) then return end
				local bank = bankFrame()
				if bank and bank:IsShown() then return end
				if bagsView and not bagsView.win:IsShown() then bagsView.win:Show() end
			end)
			hooksecurefunc(f, "SetID", place)
		end
	end
	for _, fn in ipairs({ "OpenAllBags", "CloseAllBags", "ToggleAllBags", "OpenBackpack", "CloseBackpack",
		"ToggleBackpack", "ToggleBag", "OpenBag", "CloseBag" }) do
		if type(_G[fn]) == "function" then hooksecurefunc(fn, sync) end
	end
	bagsView:Layout()
	ns.BindBagKeys()
	ns.ArmBagUses()
	if BankFrame then
		BankFrame:HookScript("OnUpdate", function()
			local win = _G.ZydeForeverBank
			if win and win:IsShown() and ns.ParkGameBank then ns.ParkGameBank(true) end
		end)
		if UpdateUIPanelPositions then
			hooksecurefunc("UpdateUIPanelPositions", function()
				local win = _G.ZydeForeverBank
				if not (win and win:IsShown() and ns.ParkGameBank) then return end
				-- Parking moves BankFrame. Doing that inside the panel update
				-- taints the close that Escape is still finishing.
				C_Timer.After(0, function()
					local w = _G.ZydeForeverBank
					if w and w:IsShown() and ns.ParkGameBank then ns.ParkGameBank(true) end
				end)
			end)
		end
		BankFrame:HookScript("OnShow", function()
			if not bankView or InCombatLockdown() then return end
			if bankView.win:IsShown() then return end
			gameBankShown = false
			bankOpening = true
			tuckGameBank(true)
			bankView.dirty = true
			bankView.win:Show()
			C_Timer.After(0.2, function()
				bankOpening = false
				if bankView and bankFrame() and bankFrame():IsShown() and not InCombatLockdown() then
					bankView.win:Show()
					syncBankRow()
				end
			end)
		end)
	end
end

function ns.OpenBankWindow()
	if not on() then
		print(P .. "turn on One bag window in /zyde")
		return
	end
	if not bankView then
		if InCombatLockdown() then
			print(P .. "open your bags once out of combat first")
			return
		end
		install()
	end
	if not bankView then return end
	local live = bankFrame()
	if live and live:IsShown() then
		gameBankShown = false
		tuckGameBank(true)
		bankView.dirty = true
		bankView.win:Show()
		if not InCombatLockdown() then bankView:Layout() else bankView:Repaint() end
		return
	end
	if not memoryWin then return end
	memoryWin:SetShown(not memoryWin:IsShown())
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED",
	"BAG_UPDATE_COOLDOWN", "PLAYER_REGEN_ENABLED", "PLAYER_MONEY", "GET_ITEM_INFO_RECEIVED", "QUEST_LOG_UPDATE",
	"BAG_CONTAINER_UPDATE", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
	"LEARNED_SPELL_IN_TAB", "NEW_RECIPE_LEARNED", "MERCHANT_SHOW", "MERCHANT_CLOSED",
	"BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED", "BANK_TABS_CHANGED", "PLAYER_MONEY", "CURSOR_CHANGED",
	"AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
	"MAIL_SHOW", "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED", "UPDATE_BINDINGS" }) do
	pcall(ev.RegisterEvent, ev, e)
end
-- For a few seconds after login or a reload the game can flag everything you
-- carry as new. Nothing is new then: clear it while the bags fill in.
local loginQuietUntil = 0
local cursorWasItem = false
local function clearNew() if C_NewItems and C_NewItems.ClearAll then pcall(C_NewItems.ClearAll) end end

local function allChanged()
	if bankView and bankView.win:IsShown() then syncBankRow() end
	if paintBankButton then paintBankButton() end
	-- Opening the bank, the auction house, the trade window, or the mailbox,
	-- and every bag event while any of them stays open, was re-sorting the
	-- bags too. That rebuild flashes the bag window. The bank still sorts.
	-- The bags sort once when the last of those windows closes.
	local holdBags = bagsHeld()
	for _, v in pairs(views) do
		if holdBags and v == bagsView then
			-- Leave the sections alone when nothing moved. A bag-to-bank
			-- round trip does move something, and the old buttons still say
			-- empty, so the next deposit never starts.
			v.dirty = true
			v:Repaint()
			if v:ItemSig() ~= v.holdSig then v:Changed() end
		else
			v:Changed()
		end
	end
	if bagsView and not bagsView.win:IsShown() and not InCombatLockdown() and ns.ArmBagUses then
		local w = bagsView.win
		if not w.armQueued then
			w.armQueued = true
			C_Timer.After(0.2, function()
				w.armQueued = nil
				if ns.ArmBagUses then ns.ArmBagUses() end
			end)
		end
	end
end

-- The bags were left unsorted while one of those windows was open. Sort once
-- when the last of them closes. A window that is still open keeps the hold.
local function releaseBags()
	if not bagsView then return end
	if bagsHeld() then return end
	bagsView:Changed()
end

ev:SetScript("OnEvent", function(_, event, isLogin, isReload)
	if event == "PLAYER_ENTERING_WORLD" then
		if isLogin or isReload then
			loginQuietUntil = GetTime() + 5
			clearNew()
		end
		return
	end
	if event == "BAG_UPDATE_DELAYED" and GetTime() < loginQuietUntil then clearNew() end
	-- Picking an item up (or putting it down) shows or hides the Junk bar.
	-- The bag update for a move inside your own bags often arrives while the
	-- item is still on the cursor, so that layout paints the slot empty and
	-- nothing asks again after the drop. When the cursor lets the item go,
	-- read the bags once more.
	if event == "CURSOR_CHANGED" then
		local holding = cursorHolding()
		local dropped = cursorWasItem and not holding
		cursorWasItem = holding
		if bagsView and bagsView.win.UpdateJunkBar then bagsView.win.UpdateJunkBar() end
		for _, v in pairs(views) do
			if v.SyncDropSlot then v:SyncDropSlot() end
		end
		if dropped and not restacking then
			allChanged()
			if bagsView and bagsView.win:IsShown() and not InCombatLockdown() then
				-- pending means a full sort was queued. Do it now so the
				-- slots are not left blank. While the bank, auction house,
				-- trade window, or mailbox holds that sort, just redraw the
				-- slots in place.
				if bagsView.pending then bagsView:Layout() else bagsView:Repaint() end
			end
		end
		return
	end
	-- Junk sells by itself at a vendor, bag window or not.
	if event == "MERCHANT_SHOW" then
		C_Timer.After(0.3, function() sellJunk(true, ns.F("sellJunk") and true or false) end)
		if bagsView then bagsView.win.sellJunk:Show() bagsView.win.Flow() end
		return
	end
	if event == "MERCHANT_CLOSED" then
		if bagsView then
			bagsView.win.sellJunk:Hide()
			bagsView.win.Flow()
			-- (Recent ran out while you were selling: sort now)
			if bagsView.dirty then releaseBags() end
		end
		return
	end
	if event == "PLAYER_LOGIN" then install() return end
	if not bagsView then
		if event == "PLAYER_REGEN_ENABLED" then install() end
		return
	end
	if event == "UPDATE_BINDINGS" or event == "PLAYER_REGEN_ENABLED" then
		if ns.BindBagKeys then ns.BindBagKeys() end
		if event == "PLAYER_REGEN_ENABLED" and ns.ArmBagUses then ns.ArmBagUses() end
	end
	if event == "BAG_UPDATE" or event == "BAG_UPDATE_DELAYED" or event == "BANKFRAME_OPENED" or event == "BANKFRAME_CLOSED" then
		markMoveStale()
	end
	if event == "BANK_TABS_CHANGED" or event == "PLAYER_MONEY" or event == "PLAYERBANKSLOTS_CHANGED" or event == "PLAYERBANKBAGSLOTS_CHANGED" then
		syncBankRow()
	end
	if event == "BANKFRAME_OPENED" then
		gameBankShown = false
		bankOpening = true
		tuckGameBank(true)
		bankView.dirty = true
		bankView.win:Show()
		syncBankRow()
		C_Timer.After(0.2, function()
			bankOpening = false
			if not bankView or InCombatLockdown() then return end
			local live = bankFrame()
			if not (live and live:IsShown()) then return end
			tuckGameBank(true)
			markMoveStale()
			rememberBank()
			bankView.win:Show()
			syncBankRow()
		end)
		return
	end
	if event == "BANKFRAME_CLOSED" then
		-- (no snapshot here: by now the items can already be gone, which
		-- saved an empty bank over the real one)
		gameBankShown = true -- (so hiding ours doesn't close the bank again)
		bankView.win:Hide()
		tuckGameBank(false)
		-- The bag window was left alone during the visit. Sort it once now,
		-- unless the auction house, trade, or mailbox is still open.
		releaseBags()
		return
	end
	if event == "AUCTION_HOUSE_CLOSED" or event == "MAIL_CLOSED" or event == "TRADE_CLOSED" then
		-- Left alone while that window was open. Sort once now, unless the
		-- bank or another of those windows is still open.
		releaseBags()
		return
	end
	if event == "PLAYER_LEVEL_UP" or event == "SKILL_LINES_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED"
		or event == "LEARNED_SPELL_IN_TAB" or event == "NEW_RECIPE_LEARNED" then
		-- What you can use, and what's an upgrade, may have changed: read the tooltips again.
		wipe(scanCache)
		wipe(beginsCache)
		-- (a full sort, not just a repaint: the Upgrades section may change)
		allChanged()
		return
	end
	if event == "GET_ITEM_INFO_RECEIVED" then
		local itemID, success = isLogin, isReload
		if ns.isSecret(itemID) or not waitingIds[itemID] then return end
		waitingIds[itemID] = nil
		if success == false then return end
		allChanged()
		return
	end
	if event == "PLAYER_MONEY" then
		bagsView.win.money:SetText(moneyText())
		if bankView and bankView.win:IsShown() then syncBankRow() end
		return
	end
	if event == "BAG_CONTAINER_UPDATE" or event == "BAG_UPDATE" or event == "BAG_UPDATE_DELAYED" then paintBagSlots() end
	if event == "ITEM_LOCK_CHANGED" or event == "BAG_UPDATE_COOLDOWN" then
		ns.BagWindowRepaint()
		return
	end
	if bankFrame() and bankFrame():IsShown() then rememberBank() end
	allChanged()
end)

if ns.OnFeatureChanged then
	ns.OnFeatureChanged(function(key)
		if key == "bagWarnings" or key == "gear" then
			ns.BagWindowRepaint()
			return
		end
		if key ~= "bagOrder" then return end
		for _, v in ipairs({ bagsView, bankView }) do
			if v then
				v.dirty = true
				if v.win:IsShown() and not InCombatLockdown() then v:Layout()
				elseif v.win:IsShown() then v:Repaint() end
			end
		end
	end)
end
