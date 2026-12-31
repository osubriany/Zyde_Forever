-- Alterac Valley repeatable turn-ins. Talking to the quest giver accepts the
-- quest, and turns it in when it is complete. After a turn-in the same quest
-- is offered again, so a full bag of scraps, supplies, crystals, blood,
-- medals, flesh, or hides goes in without clicking each one.
-- One-time Alterac Valley quests are left alone. Hold Shift while opening the
-- NPC to do that visit yourself.
-- The 5-at-a-time crystal and blood quests are taken before the 1-at-a-time ones.

local _, ns = ...

local function on() return ns.F and ns.F("avQuests") end
local function secret(v) return ns.isSecret and ns.isSecret(v) end

-- Repeatable resource quests only. The first id of a pair is the bulk turn-in.
local QUESTS = {
	[7223] = true, -- Armor Scraps
	[6781] = true, -- More Armor Scraps
	[7224] = true, -- Enemy Booty
	[6741] = true, -- More Booty!
	[5892] = true, -- Irondeep Supplies
	[5893] = true, -- Coldtooth Supplies
	[6982] = true, -- Coldtooth Supplies
	[6985] = true, -- Irondeep Supplies
	[7386] = true, -- Crystal Cluster
	[6881] = true, -- Ivus the Forest Lord
	[7385] = true, -- A Gallon of Blood
	[6801] = true, -- Lokholar the Ice Lord
	[6942] = true, -- Call of Air - Slidore's Fleet
	[6941] = true, -- Call of Air - Vipore's Fleet
	[6943] = true, -- Call of Air - Ichman's Fleet
	[6825] = true, -- Call of Air - Guse's Fleet
	[6826] = true, -- Call of Air - Jeztor's Fleet
	[6827] = true, -- Call of Air - Mulverick's Fleet
	[7001] = true, -- Empty Stables
	[7027] = true, -- Empty Stables
	[7002] = true, -- Ram Hide Harnesses
	[7026] = true, -- Ram Riding Harnesses
}

local TITLES = {
	["armor scraps"] = true,
	["more armor scraps"] = true,
	["enemy booty"] = true,
	["more booty!"] = true,
	["irondeep supplies"] = true,
	["coldtooth supplies"] = true,
	["crystal cluster"] = true,
	["ivus the forest lord"] = true,
	["a gallon of blood"] = true,
	["lokholar the ice lord"] = true,
	["call of air - slidore's fleet"] = true,
	["call of air - vipore's fleet"] = true,
	["call of air - ichman's fleet"] = true,
	["call of air - guse's fleet"] = true,
	["call of air - jeztor's fleet"] = true,
	["call of air - mulverick's fleet"] = true,
	["empty stables"] = true,
	["ram hide harnesses"] = true,
	["ram riding harnesses"] = true,
}

-- Prefer the 5-at-a-time lord turn-in when both are ready.
local BULK = { [7386] = true, [7385] = true }
local SINGLE = { [6881] = 7386, [6801] = 7385 }

local skipped = false

local function plain(v)
	if secret(v) then return nil end
	return v
end

local function titleKey(title)
	title = plain(title)
	if type(title) ~= "string" or title == "" then return nil end
	return title:lower()
end

local function wanted(id, title)
	id = plain(id)
	if type(id) == "number" and QUESTS[id] then return true, id end
	local key = titleKey(title)
	if key and TITLES[key] then return true, type(id) == "number" and id or nil end
	return false
end

local function shiftHeld()
	local down = IsShiftKeyDown and IsShiftKeyDown()
	if secret(down) then return false end
	return down and true or false
end

local function enabled()
	if not on() or skipped then return false end
	return true
end

local function questId()
	if not GetQuestID then return nil end
	local id = plain(GetQuestID())
	if type(id) == "number" and id > 0 then return id end
	return nil
end

local function currentWanted()
	local id = questId()
	local title = GetTitleText and GetTitleText()
	return wanted(id, title)
end

local function pickComplete(list)
	local bulk, single, other
	for _, q in ipairs(list) do
		if q.complete and q.wanted then
			if q.id and BULK[q.id] then bulk = bulk or q
			elseif q.id and SINGLE[q.id] then single = single or q
			else other = other or q end
		end
	end
	return bulk or other or single
end

local function pickAvailable(list)
	local bulk, single, other
	for _, q in ipairs(list) do
		if q.wanted and not q.complete then
			if q.id and BULK[q.id] then bulk = bulk or q
			elseif q.id and SINGLE[q.id] then single = single or q
			else other = other or q end
		end
	end
	-- Take the bulk lord quest first when both are offered.
	if bulk then return bulk end
	return other or single
end

local function gossipList()
	local out = {}
	local G = C_GossipInfo
	if not G then return out end
	for _, q in ipairs(ns.safe and ns.safe(G.GetActiveQuests) or {}) do
		local ok, id = wanted(q.questID, q.title)
		out[#out + 1] = { id = plain(q.questID), title = q.title, complete = plain(q.isComplete) and true or false, wanted = ok, active = true }
	end
	for _, q in ipairs(ns.safe and ns.safe(G.GetAvailableQuests) or {}) do
		local ok = wanted(q.questID, q.title)
		out[#out + 1] = { id = plain(q.questID), title = q.title, complete = false, wanted = ok, active = false }
	end
	return out
end

local function greetingList()
	local out = {}
	local nActive = plain(GetNumActiveQuests and GetNumActiveQuests()) or 0
	for i = 1, nActive do
		local title, isComplete = GetActiveTitle(i)
		local id = GetActiveQuestID and GetActiveQuestID(i)
		local ok = wanted(id, title)
		out[#out + 1] = { index = i, id = plain(id), title = title, complete = plain(isComplete) and true or false, wanted = ok, active = true }
	end
	local nAvail = plain(GetNumAvailableQuests and GetNumAvailableQuests()) or 0
	for i = 1, nAvail do
		local title = GetAvailableTitle and GetAvailableTitle(i)
		local id = GetAvailableQuestInfo and select(5, GetAvailableQuestInfo(i))
		local ok = wanted(id, title)
		out[#out + 1] = { index = i, id = plain(id), title = title, complete = false, wanted = ok, active = false }
	end
	return out
end

local function onGossip()
	skipped = shiftHeld()
	if not enabled() or not C_GossipInfo then return end
	local list = gossipList()
	local turn = pickComplete(list)
	if turn and type(turn.id) == "number" and C_GossipInfo.SelectActiveQuest then
		C_GossipInfo.SelectActiveQuest(turn.id)
		return
	end
	local pick = pickAvailable(list)
	if pick and type(pick.id) == "number" and C_GossipInfo.SelectAvailableQuest then
		C_GossipInfo.SelectAvailableQuest(pick.id)
	end
end

local function onGreeting()
	skipped = shiftHeld()
	if not enabled() then return end
	local list = greetingList()
	local turn = pickComplete(list)
	if turn and turn.index and SelectActiveQuest then
		SelectActiveQuest(turn.index)
		return
	end
	local pick = pickAvailable(list)
	if pick and pick.index and SelectAvailableQuest then
		SelectAvailableQuest(pick.index)
	end
end

local function onDetail()
	if not enabled() or not currentWanted() then return end
	if QuestGetAutoAccept and QuestGetAutoAccept() then
		if AcknowledgeAutoAcceptQuest then AcknowledgeAutoAcceptQuest() end
	elseif AcceptQuest then
		AcceptQuest()
	end
end

local function onProgress()
	if not enabled() or not currentWanted() then return end
	local ready = IsQuestCompletable and IsQuestCompletable()
	if secret(ready) or not ready then return end
	if CompleteQuest then CompleteQuest() end
end

local function rewardsReady()
	for i = 1, (GetNumQuestChoices() or 0) do
		if not GetQuestItemInfo("choice", i) then return false end
	end
	for i = 1, (GetNumQuestRewards and GetNumQuestRewards() or 0) do
		if not GetQuestItemInfo("reward", i) then return false end
	end
	return true
end

local function onComplete(tries)
	tries = tonumber(tries) or 0
	if not enabled() or not currentWanted() then return end
	local id = questId()
	if tries < 1 or not rewardsReady() then
		if tries < 8 and C_Timer and C_Timer.After then
			C_Timer.After(0.25, function()
				if QuestFrame and QuestFrame:IsShown() and questId() == id then
					onComplete(tries + 1)
				end
			end)
		end
		return
	end
	local choices = plain(GetNumQuestChoices and GetNumQuestChoices()) or 0
	if choices > 1 then return end
	if GetQuestReward then GetQuestReward(1) end
end

local function dialogClosed()
	skipped = false
end

local ev = CreateFrame("Frame")
for _, e in ipairs({
	"GOSSIP_SHOW", "GOSSIP_CLOSED", "QUEST_GREETING", "QUEST_DETAIL",
	"QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED",
}) do
	pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
	if event == "GOSSIP_SHOW" then onGossip()
	elseif event == "QUEST_GREETING" then onGreeting()
	elseif event == "QUEST_DETAIL" then onDetail()
	elseif event == "QUEST_PROGRESS" then onProgress()
	elseif event == "QUEST_COMPLETE" then onComplete(0)
	elseif event == "GOSSIP_CLOSED" then dialogClosed()
	elseif event == "QUEST_FINISHED" and not (GossipFrame and GossipFrame:IsShown()) then dialogClosed()
	end
end)
