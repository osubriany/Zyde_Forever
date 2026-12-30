-- A green border on a bag slot whose item is in an equipment set.
-- Each named set uses its own shade of green.
-- Always on: there is no option to hide it. The set's bag locations come
-- from C_EquipmentSet.GetItemLocations when that exists, otherwise
-- GetEquipmentSetLocations. A bag slot the container API names as a set
-- item is marked too, so a copy sitting in bags is marked, not only the
-- one you are wearing. When the slot also has a Keep, Useful, Important,
-- or scrap border, this green border is the one that shows.
-- Bag order groups these slots by the set's name. A slot saved in more
-- than one set goes in Multiple Sets. A set item whose name the game
-- does not give stays in Set.

local _, ns = ...

local map = {}
local setOrder = {}
local apiName = "none"
local SLOT_MASK = 255
local BAG_MASK = 65280
local BAG_SHIFT = ITEM_INVENTORY_BAG_BIT_OFFSET or 8
local FLAG_BAGS = ITEM_INVENTORY_LOCATION_BAGS or 0x400000
local FLAG_VOID = ITEM_INVENTORY_LOCATION_VOIDSTORAGE or 0x800000

local function band(a, b)
	if bit and bit.band then return bit.band(a, b) end
	if bit32 and bit32.band then return bit32.band(a, b) end
	local result, place = 0, 1
	while a > 0 and b > 0 do
		if a % 2 == 1 and b % 2 == 1 then result = result + place end
		a = math.floor(a / 2)
		b = math.floor(b / 2)
		place = place * 2
	end
	return result
end

local function rshift(a, n)
	if bit and bit.rshift then return bit.rshift(a, n) end
	if bit32 and bit32.rshift then return bit32.rshift(a, n) end
	return math.floor(a / (2 ^ n))
end

local function remember(bag, slot, setName, setKey)
	if ns.isSecret(bag) or ns.isSecret(slot) then return end
	if type(bag) ~= "number" or type(slot) ~= "number" then return end
	local key = bag .. ":" .. slot
	local entry = map[key]
	if not entry then
		entry = {}
		map[key] = entry
	end
	local name = (not ns.isSecret(setName) and type(setName) == "string" and setName ~= "") and setName or ""
	local id = name ~= "" and ("n:" .. name) or ("i:" .. tostring(setKey or ""))
	entry[id] = name
end

local function noteSet(name)
	if ns.isSecret(name) or type(name) ~= "string" or name == "" then return nil end
	setOrder[#setOrder + 1] = name
	return name
end

local function nameForSetID(setID)
	if not (C_EquipmentSet and C_EquipmentSet.GetEquipmentSetInfo) then return nil end
	local name = ns.safe(C_EquipmentSet.GetEquipmentSetInfo, setID)
	if ns.isSecret(name) or type(name) ~= "string" or name == "" then return nil end
	return name
end

local function addPacked(location, via, setName, setKey)
	if ns.isSecret(location) or type(location) ~= "number" or location <= 0 then return end
	if EquipmentManager_UnpackLocation then
		local player, _, bags, voidStorage, slot, bag = ns.safe(EquipmentManager_UnpackLocation, location)
		if player ~= nil or bags ~= nil then
			if bags and not voidStorage then
				remember(bag, slot, setName, setKey)
				if apiName == "none" then apiName = via end
			end
			return
		end
	end
	if band(location, FLAG_VOID) ~= 0 then return end
	if band(location, FLAG_BAGS) == 0 then return end
	local slot = band(location, SLOT_MASK)
	local bag = rshift(band(location, BAG_MASK), BAG_SHIFT)
	remember(bag, slot, setName, setKey)
	if apiName == "none" then apiName = via end
end

local function addAny(location, via, setName, setKey)
	if ns.isSecret(location) then return end
	if type(location) == "number" then
		addPacked(location, via, setName, setKey)
		return
	end
	if type(location) ~= "table" then return end
	local ok, isBag = pcall(function()
		return location.IsBagAndSlot and location:IsBagAndSlot()
	end)
	if not ok or not isBag or not location.GetBagAndSlot then return end
	local bag, slot = ns.safe(location.GetBagAndSlot, location)
	remember(bag, slot, setName, setKey)
end

local function readLocations(locs, via, setName, setKey)
	if ns.isSecret(locs) or type(locs) ~= "table" then return end
	if apiName == "none" then apiName = via end
	for _, location in pairs(locs) do
		addAny(location, via, setName, setKey)
	end
end

local function rebuild()
	wipe(map)
	wipe(setOrder)
	local saw = false
	-- Set IDs are what this client already answers. Names come from the set id.
	if C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs and C_EquipmentSet.GetItemLocations then
		local ids = ns.safe(C_EquipmentSet.GetEquipmentSetIDs)
		if type(ids) == "table" then
			saw = true
			local list = {}
			for _, setID in pairs(ids) do
				if not ns.isSecret(setID) then list[#list + 1] = setID end
			end
			table.sort(list, function(a, b)
				if type(a) == "number" and type(b) == "number" then return a < b end
				return tostring(a) < tostring(b)
			end)
			for _, setID in ipairs(list) do
				local setName = noteSet(nameForSetID(setID))
				readLocations(ns.safe(C_EquipmentSet.GetItemLocations, setID), "C_EquipmentSet.GetItemLocations", setName, setID)
			end
		end
	end
	if not saw and C_EquipmentSet and C_EquipmentSet.GetNumEquipmentSets and C_EquipmentSet.GetEquipmentSetInfo and C_EquipmentSet.GetItemLocations then
		local n = ns.safe(C_EquipmentSet.GetNumEquipmentSets)
		if type(n) == "number" then
			for i = 1, n do
				local name, _, setID = ns.safe(C_EquipmentSet.GetEquipmentSetInfo, i)
				local id = (not ns.isSecret(setID) and type(setID) == "number") and setID or nil
				if not id and C_EquipmentSet.GetEquipmentSetID and not ns.isSecret(name) and type(name) == "string" then
					id = ns.safe(C_EquipmentSet.GetEquipmentSetID, name)
				end
				local setName = noteSet(name) or (id and noteSet(nameForSetID(id)))
				if not ns.isSecret(id) and type(id) == "number" then
					readLocations(ns.safe(C_EquipmentSet.GetItemLocations, id), "C_EquipmentSet.GetItemLocations", setName, id)
				end
			end
		end
	end
	if GetNumEquipmentSets and GetEquipmentSetInfo and GetEquipmentSetLocations then
		local n = ns.safe(GetNumEquipmentSets)
		if type(n) == "number" then
			for i = 1, n do
				local name = ns.safe(GetEquipmentSetInfo, i)
				if not ns.isSecret(name) and type(name) == "string" and name ~= "" then
					local known = false
					for _, existing in ipairs(setOrder) do
						if existing == name then known = true break end
					end
					if not known then noteSet(name) end
					readLocations(ns.safe(GetEquipmentSetLocations, name), "GetEquipmentSetLocations", name, name)
				end
			end
		end
	end
	ns.EquipSetMarkApi = apiName
end

local function slotInSet(bag, slot)
	if type(bag) ~= "number" or type(slot) ~= "number" then return false end
	if map[bag .. ":" .. slot] then return true end
	local fn = C_Container and C_Container.GetContainerItemEquipmentSetInfo
	if not fn then return false end
	local info = ns.safe(fn, bag, slot)
	if ns.isSecret(info) or info == nil or info == false then return false end
	if apiName == "none" then apiName = "C_Container.GetContainerItemEquipmentSetInfo" end
	ns.EquipSetMarkApi = apiName
	return true
end

-- Same thickness as the bag color borders.
local SET_THICK = 2
local SET_R, SET_G, SET_B = 0.15, 0.9, 0.2
-- Nearby greens, still distinct from the lime color mark and the reagent section.
local SET_SHADES = {
	{ 0.15, 0.90, 0.20 },
	{ 0.08, 0.70, 0.36 },
	{ 0.32, 0.95, 0.48 },
	{ 0.05, 0.55, 0.28 },
	{ 0.22, 0.82, 0.55 },
	{ 0.28, 0.78, 0.18 },
	{ 0.10, 0.62, 0.48 },
	{ 0.40, 0.88, 0.34 },
}
local MULTI_R, MULTI_G, MULTI_B = 0.12, 0.58, 0.42

local function uniqueSetIndex(name)
	local n, seen = 0, {}
	for _, existing in ipairs(setOrder) do
		if not seen[existing] then
			seen[existing] = true
			n = n + 1
			if existing == name then return n end
		end
	end
	return 1
end

-- group is equip:<name>, Multiple Sets, or Set.
function ns.EquipSetColor(group)
	if group == "Multiple Sets" then return MULTI_R, MULTI_G, MULTI_B end
	if type(group) == "string" and group:sub(1, 6) == "equip:" then
		local shade = SET_SHADES[((uniqueSetIndex(group:sub(7)) - 1) % #SET_SHADES) + 1]
		return shade[1], shade[2], shade[3]
	end
	return SET_R, SET_G, SET_B
end

local function hideEdges(list)
	if not list then return end
	for _, t in ipairs(list) do t:Hide() end
end

local function ensureMark(b)
	if b.zydeSetMark then return b.zydeSetMark end
	local mark = CreateFrame("Frame", nil, b)
	mark:SetAllPoints(b)
	mark:EnableMouse(false)
	if mark.SetMouseClickEnabled then mark:SetMouseClickEnabled(false) end
	if mark.SetMouseMotionEnabled then mark:SetMouseMotionEnabled(false) end
	if b.GetFrameLevel then mark:SetFrameLevel((b:GetFrameLevel() or 0) + 5) end
	if ns.newEdges and ns.placeEdges then
		mark.edges = ns.newEdges(mark, "OVERLAY", 7)
		ns.placeEdges(mark.edges, mark, 0, SET_THICK)
	end
	b.zydeSetMark = mark
	return mark
end

function ns.BagSlotInEquipSet(bag, slot)
	return slotInSet(bag, slot)
end

-- Bag-order section for a set slot: equip:<name>, Multiple Sets, or Set.
function ns.BagSlotEquipGroup(bag, slot)
	if not slotInSet(bag, slot) then return nil end
	local entry = type(bag) == "number" and type(slot) == "number" and map[bag .. ":" .. slot]
	if not entry then return "Set" end
	local count, only = 0, nil
	for _, name in pairs(entry) do
		count = count + 1
		only = name
	end
	if count > 1 then return "Multiple Sets" end
	if count == 1 and type(only) == "string" and only ~= "" then return "equip:" .. only end
	return "Set"
end

function ns.EquipSetSectionKeys()
	local keys, seen = {}, {}
	for _, name in ipairs(setOrder) do
		if not seen[name] then
			seen[name] = true
			keys[#keys + 1] = "equip:" .. name
		end
	end
	keys[#keys + 1] = "Multiple Sets"
	keys[#keys + 1] = "Set"
	return keys
end

local function buttonSetGroup(b, bag, slot)
	if type(bag) == "number" and type(slot) == "number" and slotInSet(bag, slot) then
		return ns.BagSlotEquipGroup(bag, slot)
	end
	local group
	if type(b.slots) == "table" then
		for _, s in ipairs(b.slots) do
			if s and slotInSet(s.bag, s.slot) then
				local g = ns.BagSlotEquipGroup(s.bag, s.slot)
				if group and group ~= g then return "Multiple Sets" end
				group = g
			end
		end
	end
	return group
end

function ns.MarkBagEquipSet(b, bag, slot)
	if not b then return end
	local group = buttonSetGroup(b, bag, slot)
	if not group then
		if b.zydeSetMark then b.zydeSetMark:Hide() end
		return
	end
	-- The set border is the one that shows. Keep, Useful, Important, and the
	-- scrap rank border stay underneath and are hidden for this paint.
	hideEdges(b.impEdge)
	if b.zMarks then hideEdges(b.zMarks.scrapEdges) end
	local mark = ensureMark(b)
	local r, g, bl = ns.EquipSetColor(group)
	if mark.edges then
		for _, t in ipairs(mark.edges) do t:SetColorTexture(r, g, bl, 1) end
	end
	mark:Show()
end

local ev = CreateFrame("Frame")
for _, event in ipairs({
	"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "EQUIPMENT_SETS_CHANGED",
	"EQUIPMENT_SWAP_FINISHED", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED",
}) do
	pcall(ev.RegisterEvent, ev, event)
end
ev:SetScript("OnEvent", function()
	rebuild()
	if ns.BagWindowRepaint then ns.BagWindowRepaint() end
end)
rebuild()
