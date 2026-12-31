-- Mount speed gear. Off until Mount speed gear is ticked under Favorite mounts.
-- Mounting out of combat puts speed items on from your bags. Only the slots
-- that change are remembered, and those go back on dismount, including a slot
-- that was empty. Carrot on a Stick always goes in trinket slot 2. Mounting
-- or dismounting in a fight waits until the fight ends. Equipping is never
-- called while you are in combat. Turning the option off while mounted puts
-- the saved gear back.

local _, ns = ...

local LOC_SLOTS = {
	INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
	INVTYPE_BODY = { 4 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
	INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
	INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
	INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
}

-- Carrot on a Stick. The tooltip read was missing it, so the slot is known here.
local KNOWN_ITEM = { [11122] = { pct = 3, loc = "INVTYPE_TRINKET" } }
-- Classic enchant ids. Mithril Spurs, and Enchant Gloves - Riding Skill.
local KNOWN_ENCHANT = { [464] = 4, [930] = 2, [931] = 2 }

local speedCache = {}
local tip
local settled = false
local wasMounted = false
local busy, again = false, false
local kick
local tried = {}
local confirms = {}

local function combat()
	return InCombatLockdown and InCombatLockdown()
end

local function cursorFull()
	return CursorHasItem and CursorHasItem() and true or false
end

local function charKey()
	local name = UnitName("player")
	local realm = GetRealmName and GetRealmName()
	if ns.isSecret(name) or type(name) ~= "string" or name == "" then return nil end
	if ns.isSecret(realm) or type(realm) ~= "string" then realm = "" end
	return name .. "-" .. realm
end

local function record()
	local key = charKey()
	if not key then return nil end
	ZydeForeverDB = ZydeForeverDB or {}
	ZydeForeverDB.mountGear = ZydeForeverDB.mountGear or {}
	local t = ZydeForeverDB.mountGear[key]
	if type(t) ~= "table" then
		t = {}
		ZydeForeverDB.mountGear[key] = t
	end
	if type(t.slots) ~= "table" then t.slots = {} end
	return t
end

local function slotsOf()
	local t = record()
	return t and t.slots or nil
end

local function holding()
	local slots = slotsOf()
	return slots ~= nil and next(slots) ~= nil
end

local function remember(slot, prev)
	local slots = slotsOf()
	if not slots or slot == nil then return end
	local key = tostring(slot)
	if slots[key] ~= nil then return end
	slots[key] = type(prev) == "string" and prev or ""
end

local function forget(slot)
	local slots = slotsOf()
	if slots then slots[tostring(slot)] = nil end
end

local function gearOn()
	return ns.F and ns.F("mountGear") and ns.F("mounts") and true or false
end

local function mounted()
	if UnitOnTaxi and UnitOnTaxi("player") then return false end
	local on = IsMounted and IsMounted()
	if ns.isSecret(on) then return false end
	return on and true or false
end

-- nil: the link is hidden. "" : the slot is empty.
local function wornLink(slot)
	local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
	if ns.isSecret(link) then return nil end
	if type(link) ~= "string" then return "" end
	return link
end

local function sig(link)
	if type(link) ~= "string" or link == "" then return "" end
	local id, ench = link:match("item:(%d+):(%d*)")
	if not id then return link end
	if ench == nil or ench == "" then ench = "0" end
	return id .. ":" .. ench
end

local function itemIDs(link)
	if type(link) ~= "string" then return nil, 0 end
	local itemID, enchantID = link:match("item:(%d+):(%d*)")
	return tonumber(itemID), tonumber(enchantID) or 0
end

-- "Increases mount speed by 3%." Mithril Spurs and Riding Skill are the
-- enchant names when the effect line is not written out. "Requires Riding"
-- is a requirement, not a bonus.
local function lineSpeed(text)
	if type(text) ~= "string" then return nil end
	local l = text:lower()
	if l:find("requires", 1, true) then return nil end
	if l:find("mount", 1, true) and l:find("speed", 1, true) then
		return tonumber(l:match("(%d+)")) or 1
	end
	if l:find("mithril spur", 1, true) then return 4 end
	if l:find("riding skill", 1, true) then return 2 end
	return nil
end

local function plainLines(link, bag, slot)
	local lines, sawSecret = {}, false
	local function take(text)
		if ns.isSecret(text) then sawSecret = true return end
		if type(text) == "string" and text ~= "" then lines[#lines + 1] = text end
	end
	local data
	if bag and slot and C_TooltipInfo and C_TooltipInfo.GetBagItem then
		data = ns.safe(C_TooltipInfo.GetBagItem, bag, slot)
	elseif slot and not bag and C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
		data = ns.safe(C_TooltipInfo.GetInventoryItem, "player", slot)
	end
	if (type(data) ~= "table" or type(data.lines) ~= "table") and C_TooltipInfo and C_TooltipInfo.GetHyperlink and type(link) == "string" then
		data = ns.safe(C_TooltipInfo.GetHyperlink, link)
	end
	if type(data) == "table" and type(data.lines) == "table" then
		for _, line in ipairs(data.lines) do
			if line.leftText == nil and line.args and TooltipUtil and TooltipUtil.SurfaceArgs then
				pcall(TooltipUtil.SurfaceArgs, line)
			end
			take(line.leftText)
			take(line.rightText)
		end
	end
	if #lines == 0 and type(link) == "string" then
		if not tip then
			tip = CreateFrame("GameTooltip", "ZydeMountGearTip", nil, "GameTooltipTemplate")
			tip:SetOwner(UIParent, "ANCHOR_NONE")
			tip:SetAlpha(0)
		end
		tip:ClearLines()
		if pcall(tip.SetHyperlink, tip, link) then
			local n = tip:NumLines()
			if type(n) == "number" then
				for i = 1, n do
					local left = _G["ZydeMountGearTipTextLeft" .. i]
					if left then take(left:GetText()) end
					local right = _G["ZydeMountGearTipTextRight" .. i]
					if right then take(right:GetText()) end
				end
			end
		end
		tip:Hide()
	end
	return lines, sawSecret
end

-- nil: not loaded yet. false: no mount speed. number: the bonus.
local function speedOf(link, itemID, bag, slot)
	local cached = speedCache[link]
	if cached ~= nil then return cached end
	local _, enchantID = itemIDs(link)
	local known = itemID and KNOWN_ITEM[itemID]
	local best = known and known.pct or nil
	local fromEnchant = KNOWN_ENCHANT[enchantID]
	if fromEnchant and (not best or fromEnchant > best) then best = fromEnchant end
	local lines, sawSecret = plainLines(link, bag, slot)
	local saw = false
	for _, text in ipairs(lines) do
		saw = true
		local n = lineSpeed(text)
		if n and (not best or n > best) then best = n end
	end
	if not best and not saw then
		if itemID and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
		return nil
	end
	if not best and sawSecret then return nil end
	speedCache[link] = best or false
	return speedCache[link]
end

local function equipLoc(itemID, link)
	local known = itemID and KNOWN_ITEM[itemID]
	if known then return known.loc end
	local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if instant and itemID then
		local _, _, _, loc = ns.safe(instant, itemID)
		if not ns.isSecret(loc) and type(loc) == "string" and loc ~= "" then return loc end
	end
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if getInfo then
		local loc = select(9, ns.safe(getInfo, link or itemID))
		if not ns.isSecret(loc) and type(loc) == "string" and loc ~= "" then return loc end
	end
	return nil
end

local function bagInvId(bag)
	if C_Container and C_Container.ContainerIDToInventoryID then
		return C_Container.ContainerIDToInventoryID(bag)
	end
	if ContainerIDToInventoryID then return ContainerIDToInventoryID(bag) end
end

-- Pickup and EquipCursorItem choose the slot, so an empty trinket can win.
-- EquipItemByName is the fallback. Neither is called in combat.
local function equipBagItem(bag, bslot, invSlot)
	if combat() or cursorFull() then return false end
	if not (bag and bslot and C_Container and C_Container.PickupContainerItem and EquipCursorItem) then
		return false
	end
	if not pcall(C_Container.PickupContainerItem, bag, bslot) then return false end
	if not cursorFull() then return false end
	if combat() then ClearCursor() return false end
	pcall(EquipCursorItem, invSlot)
	if cursorFull() then ClearCursor() return false end
	return true
end

local function equipNamed(link, invSlot)
	if combat() or type(link) ~= "string" or link == "" then return false end
	local itemID, enchantID = itemIDs(link)
	local name = link:match("%[(.-)%]")
	local function attempt(fn, arg)
		if combat() or type(fn) ~= "function" or arg == nil then return false end
		pcall(fn, arg, invSlot)
		local now = wornLink(invSlot)
		return now ~= nil and sig(now) == sig(link)
	end
	-- A bare item id would equip a copy without Mithril Spurs or Riding Skill.
	local byId = enchantID == 0 and itemID or nil
	if attempt(C_Item and C_Item.EquipItemByName, link) then return true end
	if name and attempt(C_Item and C_Item.EquipItemByName, name) then return true end
	if attempt(EquipItemByName, link) then return true end
	if name and attempt(EquipItemByName, name) then return true end
	if byId and attempt(C_Item and C_Item.EquipItemByName, byId) then return true end
	if byId and attempt(EquipItemByName, byId) then return true end
	local now = wornLink(invSlot)
	return now ~= nil and sig(now) == sig(link)
end

local function findInBags(link)
	local want = sig(link)
	if want == "" or not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then
		return nil
	end
	local last = NUM_BAG_SLOTS or 4
	for bag = 0, last do
		local n = ns.safe(C_Container.GetContainerNumSlots, bag)
		if not ns.isSecret(n) and type(n) == "number" then
			for bslot = 1, n do
				local info = ns.safe(C_Container.GetContainerItemInfo, bag, bslot)
				if type(info) == "table" and not ns.isSecret(info) and not info.isLocked then
					local itemLink = info.hyperlink
					if ns.isSecret(itemLink) then itemLink = nil end
					if type(itemLink) ~= "string" or itemLink == "" then
						local id = info.itemID
						if not ns.isSecret(id) and type(id) == "number" then itemLink = "item:" .. id end
					end
					if sig(itemLink) == want then return bag, bslot end
				end
			end
		end
	end
end

local function unequip(invSlot)
	if combat() or cursorFull() then return false end
	local have = wornLink(invSlot)
	if have == nil then return false end
	if have == "" then return true end
	if not PickupInventoryItem then return false end
	if not pcall(PickupInventoryItem, invSlot) then return false end
	if not cursorFull() then return wornLink(invSlot) == "" end
	if combat() then ClearCursor() return false end
	if PutItemInBackpack then pcall(PutItemInBackpack) end
	if cursorFull() and PutItemInBag then
		for bag = 1, (NUM_BAG_SLOTS or 4) do
			if not cursorFull() or combat() then break end
			local inv = bagInvId(bag)
			if inv then pcall(PutItemInBag, inv) end
		end
	end
	if cursorFull() then
		if not combat() and EquipCursorItem then pcall(EquipCursorItem, invSlot) end
		if cursorFull() then ClearCursor() end
		return false
	end
	return wornLink(invSlot) == ""
end

-- Any slot whose item changed is the one we put back later, even when the
-- piece that landed is not the one we asked for.
local function checkConfirm(token)
	if token.done then return end
	for slot, prev in pairs(token.before) do
		local now = wornLink(slot)
		if now ~= nil and sig(now) ~= sig(prev) then
			remember(slot, prev)
			token.done = true
		end
	end
end

local function arm(group, wantSig)
	local before = {}
	for _, slot in ipairs(group) do
		local have = wornLink(slot)
		if have ~= nil then before[slot] = have end
	end
	local token = { before = before, want = wantSig }
	confirms[#confirms + 1] = token
	checkConfirm(token)
	C_Timer.After(0.5, function()
		checkConfirm(token)
		token.done = true
		kick()
	end)
end

local function confirmsOpen()
	for _, token in ipairs(confirms) do
		if not token.done then return true end
	end
	return false
end

local function flushConfirms()
	for _, token in ipairs(confirms) do checkConfirm(token) end
	wipe(confirms)
end

-- Best speed item for each slot. Empty slots are filled before a worn piece
-- is replaced. Carrot on a Stick is the exception: it always uses trinket slot 2.
local function changes()
	local groups, loading = {}, false
	local function add(link, itemID, bag, bslot, wornSlot)
		local loc = equipLoc(itemID, link)
		local group = loc and LOC_SLOTS[loc]
		if not group then return end
		local pct = speedOf(link, itemID, bag, wornSlot or bslot)
		if pct == nil then loading = true return end
		if not pct then return end
		local key = table.concat(group, ",")
		local g = groups[key]
		if not g then
			g = { slots = group, items = {} }
			groups[key] = g
		end
		local id = sig(link)
		local prev = g.items[id]
		if prev then
			if wornSlot and not prev.wornSlot then
				prev.link, prev.wornSlot, prev.bag, prev.bslot = link, wornSlot, nil, nil
			end
			if pct > prev.pct then prev.pct = pct end
			return
		end
		g.items[id] = { link = link, pct = pct, bag = bag, bslot = bslot, wornSlot = wornSlot }
	end

	for slot = 1, 19 do
		local link = wornLink(slot)
		if type(link) == "string" and link ~= "" then add(link, itemIDs(link), nil, nil, slot) end
	end
	if C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo then
		local last = NUM_BAG_SLOTS or 4
		for bag = 0, last do
			local n = ns.safe(C_Container.GetContainerNumSlots, bag)
			if not ns.isSecret(n) and type(n) == "number" then
				for bslot = 1, n do
					local info = ns.safe(C_Container.GetContainerItemInfo, bag, bslot)
					if type(info) == "table" and not ns.isSecret(info) and not info.isLocked then
						local itemID, link = info.itemID, info.hyperlink
						if ns.isSecret(itemID) then itemID = nil end
						if ns.isSecret(link) then link = nil end
						if type(itemID) ~= "number" and type(link) == "string" then
							itemID = tonumber(link:match("item:(%d+)"))
						end
						if type(link) ~= "string" or link == "" then
							if type(itemID) == "number" then link = "item:" .. itemID end
						end
						if type(link) == "string" and link ~= "" then add(link, itemID, bag, bslot, nil) end
					end
				end
			end
		end
	end

	local out = {}
	for _, g in pairs(groups) do
		local items = {}
		for _, item in pairs(g.items) do items[#items + 1] = item end
		table.sort(items, function(a, b)
			if a.pct ~= b.pct then return a.pct > b.pct end
			if a.wornSlot and not b.wornSlot then return true end
			if b.wornSlot and not a.wornSlot then return false end
			return sig(a.link) < sig(b.link)
		end)
		local top, usedSlot, usedItem, result = {}, {}, {}, {}
		for i = 1, math.min(#items, #g.slots) do top[#top + 1] = items[i] end
		if g.slots[1] == 13 and g.slots[2] == 14 then
			for _, item in ipairs(top) do
				if itemIDs(item.link) == 11122 then
					result[14] = item
					usedSlot[14] = true
					usedItem[item] = true
					break
				end
			end
		end
		for _, item in ipairs(top) do
			if item.wornSlot then
				for _, slot in ipairs(g.slots) do
					if slot == item.wornSlot and not usedSlot[slot] then
						result[slot] = item
						usedSlot[slot] = true
						usedItem[item] = true
						break
					end
				end
			end
		end
		local empty, full = {}, {}
		for _, slot in ipairs(g.slots) do
			if not usedSlot[slot] then
				local have = wornLink(slot)
				if have == "" then empty[#empty + 1] = slot
				elseif type(have) == "string" then full[#full + 1] = slot end
			end
		end
		for _, item in ipairs(top) do
			if not usedItem[item] then
				local slot = table.remove(empty, 1) or table.remove(full, 1)
				if not slot then break end
				result[slot] = item
			end
		end
		for slot, item in pairs(result) do
			local have = wornLink(slot)
			if type(have) == "string" and sig(have) ~= sig(item.link) then
				out[#out + 1] = { slot = slot, item = item, group = g.slots }
			end
		end
	end
	table.sort(out, function(a, b) return a.slot < b.slot end)
	return out, loading
end

-- The game can drop a trinket into the empty slot instead of the one asked
-- for. Carrot on a Stick is then swapped into trinket slot 2.
local function moveCarrotToSlot2()
	local slot2 = wornLink(14)
	if type(slot2) == "string" and itemIDs(slot2) == 11122 then return true end
	local slot1 = wornLink(13)
	if type(slot1) ~= "string" or itemIDs(slot1) ~= 11122 then return false end
	if combat() or cursorFull() or not PickupInventoryItem then return false end
	if not pcall(PickupInventoryItem, 13) or not cursorFull() then return false end
	if combat() then ClearCursor() return false end
	pcall(PickupInventoryItem, 14)
	if cursorFull() then pcall(PickupInventoryItem, 13) end
	if cursorFull() then ClearCursor() return false end
	local now = wornLink(14)
	return type(now) == "string" and itemIDs(now) == 11122
end

local function equipChange(change)
	local item, slot = change.item, change.slot
	local key = tostring(slot) .. ":" .. sig(item.link)
	if tried[key] or combat() or cursorFull() or wornLink(slot) == nil then return end
	local saved = slotsOf()
	if saved and saved[tostring(slot)] ~= nil then return end
	local placed = false
	if item.bag then placed = equipBagItem(item.bag, item.bslot, slot) end
	if not placed and not combat() then placed = equipNamed(item.link, slot) end
	if combat() then return end
	if slot == 14 and itemIDs(item.link) == 11122 then moveCarrotToSlot2() end
	tried[key] = true
	arm(change.group, sig(item.link))
end

local function restore()
	flushConfirms()
	local saved = slotsOf()
	if not saved then return end
	local list = {}
	for key, prev in pairs(saved) do
		local slot = tonumber(key)
		if slot then list[#list + 1] = { slot = slot, prev = prev } end
	end
	table.sort(list, function(a, b)
		local ae, be = a.prev == "", b.prev == ""
		if ae ~= be then return not ae end
		return a.slot < b.slot
	end)
	for _, row in ipairs(list) do
		if combat() or cursorFull() then return end
		local slot, prev = row.slot, row.prev
		local now = wornLink(slot)
		if now ~= nil then
			local done = false
			if type(prev) ~= "string" or prev == "" then
				done = unequip(slot)
			elseif sig(now) == sig(prev) then
				done = true
			else
				local bag, bslot = findInBags(prev)
				if bag then done = equipBagItem(bag, bslot, slot) end
				if not done and not combat() then done = equipNamed(prev, slot) end
				done = done and sig(wornLink(slot)) == sig(prev)
			end
			if done then forget(slot) end
		end
	end
end

local function apply()
	if not charKey() or cursorFull() then return end
	if gearOn() and mounted() then
		if settled then return end
		local list, loading = changes()
		for _, change in ipairs(list) do
			if combat() then return end
			equipChange(change)
		end
		if not loading and not confirmsOpen() then settled = true end
		return
	end
	if holding() or confirmsOpen() then restore() end
	settled = false
end

function kick()
	local on = mounted()
	if on and not wasMounted then
		settled = false
		wipe(tried)
	end
	wasMounted = on
	if busy then again = true return end
	if combat() then return end
	busy = true
	apply()
	busy = false
	if again then
		again = false
		kick()
	end
end

local ev = CreateFrame("Frame")
for _, event in ipairs({
	"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
	"PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED",
}) do
	pcall(ev.RegisterEvent, ev, event)
end
pcall(ev.RegisterEvent, ev, "PLAYER_MOUNT_DISPLAY_CHANGED")
pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player")
ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_EQUIPMENT_CHANGED" then
		for _, token in ipairs(confirms) do checkConfirm(token) end
	end
	-- Auras fire all the time while riding. Only a mount edge, a swap still
	-- settling, or gear waiting to be put back needs a pass.
	if event == "UNIT_AURA" or event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
		local on = mounted()
		local edge = on ~= wasMounted
		local putBack = not (gearOn() and on) and (holding() or confirmsOpen())
		if not edge and not putBack and not confirmsOpen() then return end
	end
	kick()
end)

ns.OnFeatureChanged(function(key)
	if key ~= "mountGear" and key ~= "mounts" then return end
	if gearOn() then
		settled = false
		wipe(tried)
	end
	kick()
end)

-- True while mount speed gear owns the trinket slots: you are mounted with
-- that option on, or a trinket it swapped is not put back yet. Argent Dawn
-- waits and equips after the dismount restore. This does not change a swap.
function ns.MountGearOwnsTrinkets()
	if gearOn() and mounted() then return true end
	local slots = slotsOf()
	if not slots then return false end
	return slots["13"] ~= nil or slots["14"] ~= nil
end
