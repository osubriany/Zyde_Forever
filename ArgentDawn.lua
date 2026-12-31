-- Argent Dawn trinket. Off until Argent Dawn trinket is ticked.
-- Targeting or mousing over an undead of level 50 or higher (a skull counts,
-- and a dungeon mob whose level or creature type the client hides counts too)
-- puts an Argent Dawn trinket into trinket slot 2. Seal of the Dawn and
-- Rune of the Dawn come before the Argent Dawn Commission, and a Commission
-- already in slot 2 is swapped out for one of them. Scourgestones do not
-- drop unless a trinket is already on, so the stones themselves are not the
-- signal. Slot 1 is left alone unless the better trinket is sitting there.
-- If slot 2 is full, that item is replaced and only that slot is remembered.
-- Equipping is never called in combat. While mount speed gear owns the
-- trinket slots, this waits and equips after you dismount. Turning the
-- option off puts the remembered item back.

local _, ns = ...

local DAWN_SLOT = 14
local COMMISSION = 12846
-- The upgraded trinkets. Either one beats the Commission.
local UPGRADED = { [13209] = true, [19812] = true } -- Seal of the Dawn, Rune of the Dawn

local pending = false
local wantRestore = false
local foughtUndead = false
local kick

local function on()
	return ns.F and ns.F("argentDawn") and true or false
end

local function combat()
	return InCombatLockdown and InCombatLockdown()
end

local function cursorFull()
	return CursorHasItem and CursorHasItem() and true or false
end

local function mountOwns()
	return ns.MountGearOwnsTrinkets and ns.MountGearOwnsTrinkets() and true or false
end

local function charKey()
	local name = UnitName("player")
	local realm = GetRealmName and GetRealmName()
	if ns.isSecret(name) or type(name) ~= "string" or name == "" then return nil end
	if ns.isSecret(realm) or type(realm) ~= "string" then realm = "" end
	return name .. "-" .. realm
end

local function saved()
	local key = charKey()
	if not key or type(ZydeForeverDB) ~= "table" then return nil end
	local all = ZydeForeverDB.argentDawn
	local t = type(all) == "table" and all[key] or nil
	if type(t) ~= "table" then return nil end
	return t
end

local function remember(slot, prev, dawnSig)
	local key = charKey()
	if not key or saved() then return end
	ZydeForeverDB = ZydeForeverDB or {}
	ZydeForeverDB.argentDawn = ZydeForeverDB.argentDawn or {}
	ZydeForeverDB.argentDawn[key] = {
		slot = tostring(slot),
		prev = type(prev) == "string" and prev or "",
		dawn = dawnSig or "",
	}
end

local function forget()
	local key = charKey()
	if not key or type(ZydeForeverDB) ~= "table" then return end
	local all = ZydeForeverDB.argentDawn
	if type(all) == "table" then all[key] = nil end
end

local function holding()
	local t = saved()
	return t ~= nil and t.slot ~= nil
end

-- nil: hidden. "" : empty.
local function wornLink(slot)
	local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
	if ns.isSecret(link) then return nil end
	if type(link) ~= "string" then return "" end
	return link
end

local function wornID(slot)
	if not GetInventoryItemID then return nil end
	local id = GetInventoryItemID("player", slot)
	if ns.isSecret(id) or type(id) ~= "number" then return nil end
	return id
end

local function sig(link)
	if type(link) ~= "string" or link == "" then return "" end
	local id, ench = link:match("item:(%d+):(%d*)")
	if not id then
		id = link:match("item:(%d+)")
		if not id then return link end
		ench = "0"
	end
	if ench == nil or ench == "" then ench = "0" end
	return id .. ":" .. ench
end

local function itemID(link)
	if type(link) ~= "string" then return nil end
	return tonumber(link:match("item:(%d+)"))
end

local function itemName(link, id)
	if type(link) == "string" then
		local name = link:match("%[(.-)%]")
		if type(name) == "string" and name ~= "" then return name end
	end
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if getInfo and id then
		local name = ns.safe(getInfo, id)
		if not ns.isSecret(name) and type(name) == "string" and name ~= "" then return name end
	end
end

local function equipLoc(id, link)
	local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if instant and id then
		local _, _, _, loc = ns.safe(instant, id)
		if not ns.isSecret(loc) and type(loc) == "string" and loc ~= "" then return loc end
	end
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if getInfo then
		local loc = select(9, ns.safe(getInfo, link or id))
		if not ns.isSecret(loc) and type(loc) == "string" and loc ~= "" then return loc end
	end
end

-- Rank of an Argent Dawn trinket: 2 for the Seal or the Rune, 1 for the
-- Commission or any other one, nil when the item is not one.
local function dawnRank(id, link)
	if UPGRADED[id] then return 2 end
	if id == COMMISSION then return 1 end
	local name = itemName(link, id)
	if type(name) ~= "string" then return nil end
	local lower = name:lower()
	if lower == "seal of the dawn" or lower == "rune of the dawn" then return 2 end
	if lower == "argent dawn commission" then return 1 end
	if lower:find("argent dawn", 1, true) and equipLoc(id, link) == "INVTYPE_TRINKET" then
		return 1
	end
	return nil
end

-- Nil when slot 2 cannot be read. That is not an empty slot, and a swap
-- then could replace a Seal the addon simply failed to see.
local function wornRank()
	local id = wornID(DAWN_SLOT)
	local link = wornLink(DAWN_SLOT)
	if id then return dawnRank(id, type(link) == "string" and link or nil) or 0 end
	if link == nil then return nil end
	if link == "" then return 0 end
	return dawnRank(itemID(link), link) or 0
end

local function plain(v)
	if ns.isSecret(v) then return nil end
	return v
end

-- Creature type id 6 is Undead. The name is the fallback when the id is hidden.
local function creatureKind(unit)
	if not UnitCreatureType then return nil end
	local ok, name, id = pcall(UnitCreatureType, unit)
	if not ok then return nil end
	name, id = plain(name), plain(id)
	if type(id) == "number" and id > 0 then
		if id == 6 then return "undead" end
		return "other"
	end
	if type(name) == "string" and name ~= "" then
		if name:lower() == "undead" then return "undead" end
		return "other"
	end
	return nil
end

-- The unit tooltip still names the type on some clients after UnitCreatureType
-- has gone secret. A secret line is skipped.
local function tooltipKind(unit)
	if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return nil end
	local data = ns.safe(C_TooltipInfo.GetUnit, unit)
	if ns.isSecret(data) or type(data) ~= "table" then return nil end
	local lines = data.lines
	if ns.isSecret(lines) or type(lines) ~= "table" then return nil end
	local unitType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.UnitType
	for i = 1, #lines do
		local line = lines[i]
		if type(line) == "table" and not ns.isSecret(line) then
			local text = plain(line.leftText)
			local kind = plain(line.type)
			if type(text) == "string" and text ~= "" then
				local low = text:lower()
				if unitType and kind == unitType then
					if low == "undead" then return "undead" end
					return "other"
				end
				if low == "undead" then return "undead" end
			end
		end
	end
	return nil
end

local function inDungeon()
	if not IsInInstance then return false end
	local inside, kind = IsInInstance()
	if ns.isSecret(inside) or ns.isSecret(kind) then return false end
	return inside and (kind == "party" or kind == "raid") and true or false
end

-- A skull is level -1. That still counts: those undead are past 50.
-- A dungeon can hide the level and the creature type. A known level under
-- 50 still fails. When the type cannot be read, a hostile dungeon mob counts.
local function qualifying(unit)
	if type(unit) ~= "string" or not UnitExists then return false end
	local exists = UnitExists(unit)
	if ns.isSecret(exists) or not exists then return false end
	if UnitIsPlayer then
		local isPlayer = UnitIsPlayer(unit)
		if ns.isSecret(isPlayer) or isPlayer then return false end
	end
	local level = UnitLevel and plain(UnitLevel(unit))
	if type(level) == "number" and level > 0 and level < 50 then return false end
	local kind = creatureKind(unit) or tooltipKind(unit)
	if kind == "undead" then return true end
	if kind == "other" then return false end
	if not inDungeon() then return false end
	if UnitCanAttack then
		local hostile = plain(UnitCanAttack("player", unit))
		if hostile ~= true then return false end
	end
	return true
end

local function eachBag(fn)
	if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then return end
	local last = NUM_BAG_SLOTS or 4
	for bag = 0, last do
		local n = ns.safe(C_Container.GetContainerNumSlots, bag)
		if not ns.isSecret(n) and type(n) == "number" then
			for bslot = 1, n do
				local info = ns.safe(C_Container.GetContainerItemInfo, bag, bslot)
				if type(info) == "table" and not ns.isSecret(info) and not info.isLocked then
					local id, link = info.itemID, info.hyperlink
					if ns.isSecret(id) then id = nil end
					if ns.isSecret(link) then link = nil end
					if type(id) ~= "number" and type(link) == "string" then
						id = tonumber(link:match("item:(%d+)"))
					end
					if (type(link) ~= "string" or link == "") and type(id) == "number" then
						link = "item:" .. id
					end
					if type(id) == "number" and type(link) == "string" then
						local count = info.stackCount
						if ns.isSecret(count) or type(count) ~= "number" or count < 1 then count = 1 end
						fn(bag, bslot, id, link, count)
					end
				end
			end
		end
	end
end

-- The best trinket to put in slot 2: the highest rank in the bags, or the
-- one in slot 1 when that beats every bag. Nil when nothing beats slot 2.
local function findDawn()
	local best
	eachBag(function(bag, bslot, id, link)
		local rank = dawnRank(id, link)
		if rank and (not best or rank > best.rank) then
			best = { bag = bag, bslot = bslot, id = id, link = link, rank = rank }
		end
	end)
	local other = wornLink(13)
	if type(other) == "string" and other ~= "" then
		local rank = dawnRank(itemID(other), other)
		if rank and (not best or rank > best.rank) then
			best = { link = other, rank = rank, fromOther = true }
		end
	end
	local worn = wornRank()
	if worn == nil then return nil end
	if best and best.rank > worn then return best end
	return nil
end

local function undeadNear()
	return qualifying("target") or qualifying("mouseover")
end

local function seeMonster()
	if not on() then return end
	-- A Commission in slot 2 still leaves work to do while a Seal or Rune waits.
	-- An unreadable slot is left alone, so a Seal already on is not swapped away.
	local rank = wornRank()
	if rank == nil then return end
	if rank >= 2 then
		pending = false
		return
	end
	if undeadNear() then
		pending = true
		if combat() then foughtUndead = true end
	elseif not combat() then
		-- The sighting only lasts while that undead is still your target or
		-- under the mouse. A fight keeps it until the fight ends.
		if not foughtUndead then pending = false end
	end
end

-- Always trinket slot 2. A hidden slot is skipped, not emptied.
local function chooseSlot()
	local have = wornLink(DAWN_SLOT)
	if have == nil then
		local id = wornID(DAWN_SLOT)
		if not id then return nil end
		have = "item:" .. id
	end
	return DAWN_SLOT, false, have
end

local function bagInvId(bag)
	if C_Container and C_Container.ContainerIDToInventoryID then
		return C_Container.ContainerIDToInventoryID(bag)
	end
	if ContainerIDToInventoryID then return ContainerIDToInventoryID(bag) end
end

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
	local id = itemID(link)
	local name = itemName(link, id)
	local function attempt(fn, arg)
		if combat() or type(fn) ~= "function" or arg == nil then return false end
		pcall(fn, arg, invSlot)
		local now = wornLink(invSlot)
		return now ~= nil and sig(now) == sig(link)
	end
	if attempt(C_Item and C_Item.EquipItemByName, link) then return true end
	if name and attempt(C_Item and C_Item.EquipItemByName, name) then return true end
	if attempt(EquipItemByName, link) then return true end
	if name and attempt(EquipItemByName, name) then return true end
	if id and attempt(C_Item and C_Item.EquipItemByName, id) then return true end
	if id and attempt(EquipItemByName, id) then return true end
	local now = wornLink(invSlot)
	return now ~= nil and sig(now) == sig(link)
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

-- The first swap remembers what slot 2 held. A later swap to a better
-- trinket keeps that memory and only updates which trinket is ours.
local function noteChange(slot, prev, dawnSig)
	local want = type(dawnSig) == "string" and tonumber(dawnSig:match("^(%d+)"))
	local nowID = wornID(slot)
	local now = wornLink(slot)
	local matched = (nowID and want and nowID == want)
		or (type(now) == "string" and sig(now) == dawnSig and sig(now) ~= sig(prev))
	if not matched then return false end
	local t = saved()
	if t then t.dawn = dawnSig else remember(slot, prev, dawnSig) end
	return true
end

local function equipDawn()
	if combat() or cursorFull() or mountOwns() then return false end
	local rank = wornRank()
	if rank == nil then return false end
	if rank >= 2 then return true end
	local item = findDawn()
	if not item then
		-- Nothing better to put on. With no trinket at all, keep waiting in
		-- case one turns up in the bags.
		if wornRank() > 0 then pending = false end
		return wornRank() > 0
	end
	local slot, _, prev = chooseSlot()
	if not slot then return false end
	local before = wornLink(slot)
	if before == nil then return false end
	prev = before
	local placed
	if not item.fromOther then
		placed = equipBagItem(item.bag, item.bslot, slot)
		if not placed and not combat() then placed = equipNamed(item.link, slot) end
	elseif not combat() and not cursorFull() and PickupInventoryItem then
		-- Swapping the two trinket slots puts slot 2's item into slot 1.
		placed = pcall(PickupInventoryItem, 13) and cursorFull()
		if placed and combat() then ClearCursor() placed = false end
		if placed then
			pcall(EquipCursorItem, slot)
			if cursorFull() then ClearCursor() placed = false end
		end
	end
	if combat() then return false end
	local dawnSig = sig(item.link)
	if noteChange(slot, prev, dawnSig) then
		pending = false
		return true
	end
	local tokenSlot, tokenPrev, tokenSig = slot, prev, dawnSig
	if C_Timer and C_Timer.After then
		C_Timer.After(0.5, function()
			if noteChange(tokenSlot, tokenPrev, tokenSig) then pending = false end
			kick()
		end)
	end
	return false
end

local function restore()
	if combat() or cursorFull() or mountOwns() then return false end
	local t = saved()
	if not t or t.slot == nil then
		wantRestore = false
		return true
	end
	local slot = tonumber(t.slot)
	local now = wornLink(slot)
	if now == nil then return false end
	local prev = type(t.prev) == "string" and t.prev or ""
	local dawn = type(t.dawn) == "string" and t.dawn or ""
	local stillOurs = dawn ~= "" and sig(now) == dawn
	local done = false
	if not stillOurs then
		done = true
	elseif prev == "" then
		done = unequip(slot)
	elseif sig(now) == sig(prev) then
		done = true
	else
		local bag, bslot
		eachBag(function(b, s, _, link)
			if not bag and sig(link) == sig(prev) then bag, bslot = b, s end
		end)
		if bag then done = equipBagItem(bag, bslot, slot) end
		if not done and not combat() then done = equipNamed(prev, slot) end
		local after = wornLink(slot)
		done = done and after ~= nil and (sig(after) == sig(prev) or (prev == "" and after == ""))
	end
	if done then
		forget()
		wantRestore = false
	end
	return done
end

function kick()
	if not charKey() or cursorFull() then return end
	if combat() then return end
	if not on() then
		pending = false
		if wantRestore or holding() then restore() end
		return
	end
	if mountOwns() then return end
	if wantRestore then
		restore()
		return
	end
	if not pending then return end
	-- Checked again here: bag and equipment events call this without looking
	-- for an undead, and a leftover sighting must not put the trinket back on.
	-- A fight that started on an undead still equips when the fight ends,
	-- even if that mob is already dead.
	if not undeadNear() and not foughtUndead then
		pending = false
		return
	end
	if equipDawn() then foughtUndead = false end
end

local ev = CreateFrame("Frame")
for _, event in ipairs({
	"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
	"PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
	"BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED",
	"PLAYER_MOUNT_DISPLAY_CHANGED",
}) do
	pcall(ev.RegisterEvent, ev, event)
end
pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player")
ev:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_TARGET_CHANGED" or event == "UPDATE_MOUSEOVER_UNIT"
		or event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED"
		or event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
		seeMonster()
	elseif event == "UNIT_AURA" or event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
		-- Auras fire constantly. Only a queued swap or a put-back needs a pass.
		if not pending and not wantRestore and not holding() then return end
	end
	kick()
end)

ns.OnFeatureChanged(function(key)
	if key ~= "argentDawn" then return end
	if on() then
		seeMonster()
		kick()
		return
	end
	pending = false
	if holding() then wantRestore = true end
	kick()
end)
