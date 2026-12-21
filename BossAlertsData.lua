-- Zyde_Forever: boss alert callouts, by raid and dungeon, then boss.
-- Written for Zyde Forever from public boss notes (foreverdb.net and
-- umbralmarket for the Forever instances, general knowledge for the classic
-- raids). Nothing here is copied from Deadly Boss Mods or BigWigs.
--
-- A call is one warning:
--   say    the words on screen. With a timer they read "SAY IN 5".
--   spell  the ability's name (also how a cast is matched). id: its spell ID
--          when known. Forever's new IDs come from third-party pages and are
--          not confirmed.
--   cast   true: warn the moment the boss starts it (the cast time is the warning).
--   first  seconds from the pull to the first one; every: seconds between.
--          Both are learned from your own pulls and replaced by those.
--   lead   seconds of warning before a timed one (default 5).
--   hp     warn as the boss nears this health percent (a phase).
--   aura   warn when this debuff lands on you.
--   emote  warn when a boss emote or yell contains this text.
--   me     only when it is aimed at you. role: "tank" or "healer" only.
--   about  the timing is a rough number until your own pulls refine it.
--   note   shown grey in the list.
-- A boss with no calls yet is listed so the window shows the whole
-- instance. /zyde bossprobe records what those bosses cast.
--
-- Which raids are open: Forever opened three on 9 Dec 2026, The Barrow Deeps,
-- Hyjal Summit and its own Onyxia's Lair. The other classic raids are only in
-- the game files so far, so they sit under "Classic raids" for when one opens.
local _, ns = ...

ns.BossAlertData = {
	---------------------------------------------------------------------------
	-- Forever raids
	---------------------------------------------------------------------------
	{ kind = "Raids", name = "The Barrow Deeps", size = 10, forever = true, bosses = {
		{ name = "Chillhowl", calls = {
			{ spell = "Stalagmite Upheaval", id = 1302987, say = "SPREAD 5 YARDS", cast = true, note = "Which spell asks for the spread is not confirmed" },
			{ spell = "Furious Smash", id = 1304936, say = "GET OUT 20 YARDS", cast = true },
			{ spell = "Rime Slam", id = 1302623, say = "TANK SWAP AT ~10 STACKS", cast = true, role = "tank" },
		} },
		{ name = "Elder Tangleclaw", calls = {
			{ spell = "Chain Lightning", id = 1302131, say = "SPREAD - CHAIN LIGHTNING", cast = true },
			{ spell = "Totemic Resurgence", id = 1302496, say = "ALL TOTEMS BACK", cast = true },
		} },
		{ name = "Khalith the Dreadspinner", alias = { "Broodweaver Arrax" }, calls = {
			{ spell = "Paralyzing Venom", id = 1308190, say = "PARALYZE - DISPEL", cast = true, role = "healer" },
			{ spell = "Binding Webs", id = 1310530, say = "WEBS - FREE THEM", cast = true },
			{ spell = "Ruinous Blight", id = 1292328, say = "RAID DAMAGE", cast = true, note = "One health pool: finish both spiders together" },
		} },
		{ name = "Well of Sorrow", calls = {
			{ spell = "Summon Corrupted Tear", id = 1293401, say = "KILL THE TEAR", every = 35, about = true, note = "Every 30-40s. Its pool clears Power Overwhelming stacks" },
			{ spell = "Power Overwhelming", id = 1293537, say = "POWER OVERWHELMING - 3 MARKED", cast = true, note = "3 second cast on 3 random players" },
			{ spell = "Merciless Flood", id = 1293569, say = "FLOOD - MOVE", cast = true },
		} },
		{ name = "Amethrax", calls = {
			{ spell = "Geode Pulse", id = 1305867, say = "RAID PULSE", cast = true },
			{ spell = "Crystal Breaker", id = 1322304, say = "TANK FRONTAL + KNOCKBACK", cast = true },
			{ spell = "Unstable Amethyst", id = 1306262, say = "CRYSTAL INCOMING", every = 60, about = true, note = "A one-minute cycle" },
		} },
		{ name = "Del'lynar Songwood", calls = {
			{ spell = "Arcane Orb", id = 1295764, say = "SOAK ORB - 3 OR 4", cast = true },
			{ spell = "Runic Tempest", id = 1295651, say = "LEAVE THE CIRCLES", cast = true },
			{ spell = "Open Portal", id = 1297971, say = "STAY 8 YARDS FROM IMAGES", cast = true },
		} },
		{ name = "Ravus", alias = { "Darlissa", "Ravus and Darlissa" }, calls = {
			{ spell = "Love Crazed", id = 1292383, say = "STOP THE CHARMED PLAYER", cast = true },
			{ spell = "Out With a Bang", say = "OUT WITH A BANG", cast = true, note = "One health pool. A tank on each" },
		} },
		{ name = "Sonya Darkhallow", calls = {
			{ spell = "Shadow Wave", id = 1293251, say = "DODGE THE WAVE", cast = true },
			{ spell = "Trap of Night", id = 1305350, say = "WATCH YOUR FEET", cast = true },
			{ spell = "Fan of Knives", id = 1292396, say = "RAID DAMAGE", cast = true },
		} },
		{ name = "Umbrinoth", calls = {
			{ spell = "Rain of Chaos", id = 1295719, say = "SPREAD - RAIN OF CHAOS", cast = true },
			{ spell = "Mark of Doom", id = 1295704, say = "MARK OF DOOM - RUN OUT", aura = "Mark of Doom" },
			{ spell = "Hellfire", id = 1295874, say = "RAID DAMAGE", cast = true },
		} },
	} },
	{ kind = "Raids", name = "Hyjal Summit", size = 20, forever = true, bosses = {
		{ name = "Bandalar", calls = {
			{ spell = "Wild Slash", id = 1250494, say = "TANK: FACE AWAY", cast = true, role = "tank" },
			{ spell = "Tranquility", id = 1250468, say = "TRANQUILITY - STOP IT", cast = true },
			{ spell = "Thorns Aura", id = 1250462, say = "THORNS - HEAL MELEE", aura = "Thorns", role = "healer" },
		} },
		{ name = "Ancient of Decay", calls = {
			{ spell = "Marked for Detonation", id = 1258041, say = "YOU WILL EXPLODE - RUN OUT", aura = "Marked for Detonation" },
			{ spell = "Rotting Breath", id = 1258572, say = "BREATH - FRONTAL", cast = true },
		} },
		{ name = "Time-Lost Battalion", calls = {
			{ spell = "Summon Troops", id = 1291629, say = "ADDS", cast = true },
		} },
		{ name = "Sylvestris Dusksong", alias = { "Stormwraith" }, calls = {
			{ spell = "Stormcharged", id = 1299303, say = "STORMCHARGED", cast = true, note = "Shares health with Stormwraith" },
		} },
		{ name = "Old Gloomlurker", calls = {
			{ spell = "Renewing Fog", id = 1289927, say = "FOG - IT HEALS", cast = true, note = "What it does is not confirmed" },
		} },
		{ name = "Gharalis the Abyssal", calls = {
			{ spell = "Rotting Spit", id = 1263733, say = "ACID POOL - MOVE", cast = true },
			{ spell = "Unstable Possession", id = 1287664, say = "POSSESSION", cast = true },
		} },
		{ name = "Kathris the Haunted", calls = {
			{ spell = "Soul Tether", id = 1270498, say = "KILL THE SOULS", cast = true, note = "Each soul that reaches her hurts the raid" },
			{ spell = "Aura of Fear", id = 1294620, say = "FEAR", cast = true },
		} },
		{ name = "Anara Chillwind", calls = {
			{ spell = "Starfall", id = 1286114, say = "LEAVE THE STARS", cast = true },
			{ spell = "Singularity", id = 1293989, say = "GRAVITY WELL - GET AWAY", cast = true },
			{ spell = "Lunar Mark", id = 1271351, say = "LUNAR MARK", aura = "Lunar Mark" },
		} },
		{ name = "Elder Minderel", calls = {
			{ spell = "Crystallize", id = 1293889, say = "FROZEN - USE FIRE", cast = true },
		} },
		{ name = "Tracker Stillwind", calls = {
			{ spell = "Serrated Barb", say = "HEAL THE BARB", aura = "Serrated Barb", role = "healer", note = "He swaps between a bow and blades" },
		} },
		{ name = "Council of Thorns", alias = { "Elder Sendariel" }, calls = {} , note = "Four druids in one fight. No abilities known yet" },
		{ name = "Nythus the Dreambound", calls = {
			{ spell = "Unstable Dream", id = 1270810, say = "UNSTABLE DREAM", aura = "Unstable Dream" },
			{ spell = "Emerald Stasis", id = 1319611, say = "STASIS", cast = true, note = "Awake, he takes double damage" },
		} },
		{ name = "The Wild King", alias = { "Valdrus Blackthorne" }, calls = {
			{ spell = "Wild Spirits", say = "WILD SPIRITS AT 60%", hp = 60 },
			{ spell = "Wild Form", id = 1269150, say = "WILD FORM AT 45%", hp = 45 },
			{ spell = "Dreadful Screech", id = 1269585, say = "RAID DAMAGE", cast = true },
			{ spell = "Crushing Embrace", say = "BREAK THE BRAMBLES", cast = true, note = "20 second cast that kills its target. Boss not confirmed" },
		} },
	} },
	---------------------------------------------------------------------------
	-- Forever dungeons
	---------------------------------------------------------------------------
	{ kind = "Dungeons", name = "The Hall of Thanes", size = 5, forever = true, levels = "13-20", bosses = {
		{ name = "Faldrim Anvilmar", calls = {
			{ spell = "Anvilmar's Curse", say = "DECURSE", aura = "Anvilmar's Curse", note = "Stone skin: -20% attack and cast speed" },
		} },
		{ name = "Infurnus", calls = {} },
		{ name = "Plunder", calls = {} },
		{ name = "Durgen Dirgehammer", calls = {} },
	} },
	{ kind = "Dungeons", name = "Ruins of Lordaeron", size = 5, forever = true, levels = "15-22", bosses = {
		{ name = "Witherfang", calls = {
			{ spell = "Leech Poison", id = 3358, say = "DISPEL POISON", first = 12, every = 38, role = "healer" },
		} },
		{ name = "The Abandoned", calls = {
			{ spell = "Life Drain", id = 1266011, say = "INTERRUPT DRAIN", first = 7, every = 13, lead = 3 },
			{ spell = "Frost Nova", id = 14907, say = "FROST NOVA - STEP OUT", first = 15, lead = 3 },
		} },
		{ name = "The Butcher", calls = {
			{ spell = "Mind Blast", id = 1326990, say = "INTERRUPT MIND BLAST", first = 5, every = 29, lead = 3 },
			{ spell = "Knockout", id = 17307, say = "KNOCKOUT", first = 15, every = 16, lead = 3, role = "tank" },
			{ spell = "Trample", id = 5568, say = "TRAMPLE - BACK OFF", first = 16, every = 13, lead = 3 },
		} },
		{ name = "Lordaeron Captain", calls = {} },
		{ name = "Viktor the Vile", calls = {
			{ spell = "Leech Poison", id = 3358, say = "DISPEL POISON", first = 13, role = "healer" },
		} },
		{ name = "Bjork", calls = {
			{ spell = "Mighty Blow", id = 14099, say = "KNOCKBACK", first = 9, every = 8, lead = 3, role = "tank" },
			{ spell = "Anti-Magic Shield", id = 1301635, say = "SHIELD - STOP CASTING", first = 14, lead = 3 },
		} },
		{ name = "Rath'mael", calls = {
			{ spell = "Flamestrike", id = 18399, say = "FLAMESTRIKE - MOVE", first = 15, every = 14, lead = 3 },
		} },
	} },
	{ kind = "Dungeons", name = "Excavation Site: Wetlands", size = 5, forever = true, levels = "26-33", bosses = {
		{ name = "Saltspine", calls = {} }, { name = "Shadetooth", calls = {} },
		{ name = "Highland Horror", calls = {} }, { name = "Relic Guardian", calls = {} },
	} },
	{ kind = "Dungeons", name = "City of Dalaran", size = 5, forever = true, levels = "28-35", bosses = {
		{ name = "Arcane Anomaly", calls = {} }, { name = "Fel Ancient", calls = {} }, { name = "Mana Devourer", calls = {} },
		{ name = "Mana Elemental", calls = {} }, { name = "Unstable Sentinel", calls = {} }, { name = "Lyn the Ignored", calls = {} },
		{ name = "Atrexis the Grave Knight", calls = {} }, { name = "Mana Wraith", calls = {} }, { name = "Shade of the Archmage", calls = {} },
	} },
	{ kind = "Dungeons", name = "The Drowned City", size = 5, forever = true, levels = "35-40", bosses = {
		{ name = "Zul'Alai", calls = {} }, { name = "Var'Taka", calls = {} }, { name = "Captain Dreadrise", calls = {} },
		{ name = "Deathless Guardians", calls = {} }, { name = "Primeval Elemental", calls = {} }, { name = "Min'loth the Serpent", calls = {} },
	} },
	{ kind = "Dungeons", name = "Krol'dok Stronghold", size = 5, forever = true, levels = "40-45", bosses = {
		{ name = "Slavecrusher Grox", calls = {} }, { name = "Twilight Commander Zarmok", calls = {} }, { name = "Handler Ashka", calls = {} },
		{ name = "Nar'gurk", calls = {} }, { name = "Overseer Mugg", calls = {} },
	} },
	{ kind = "Dungeons", name = "Alcaz Prison", size = 5, forever = true, levels = "48-53", bosses = {
		{ name = "Overseer Wrex", calls = {} }, { name = "Tidemistress Ca'zass", calls = {} }, { name = "Katerina the Cleaner", calls = {} },
		{ name = "The Questioner", calls = {} }, { name = "Blazeroar", calls = {} },
	} },
	{ kind = "Dungeons", name = "Karazhan Crypts", size = 5, forever = true, bosses = {
		{ name = "Harbinger of Sin", calls = {} }, { name = "Creeping Malison", calls = {} }, { name = "Three Little Wolves", calls = {} },
		{ name = "Dark Rider", calls = {} }, { name = "Kharon", calls = {} }, { name = "Unk'omon", calls = {} },
		{ name = "Hans and Greta", calls = {} }, { name = "The Ugly Goblin", calls = {} },
		{ name = "Kaigy Maryla", alias = { "Sairuh Maryla", "Barian Maryla" }, calls = {} },
	} },
	{ kind = "Dungeons", name = "Blackmaw Hold", size = 5, forever = true, levels = "55-60", bosses = {
		{ name = "Withermaw", calls = {} }, { name = "Impaan the Imprisoner", calls = {} }, { name = "Elder Shaman Bloodmane", calls = {} },
		{ name = "Bonesnout the Unbroken", calls = {} }, { name = "Varrox Bleakhoof", calls = {} }, { name = "Blackmaw Behemoth", calls = {} },
		{ name = "Unbound Spirit", calls = {} },
	} },
	{ kind = "Dungeons", name = "The Shaper's Terrace", size = 5, forever = true, levels = "58-60", bosses = {
		{ name = "Titanosaur", calls = {} }, { name = "Ravasaur Hunters", calls = {} }, { name = "Thunderhoof", calls = {} },
		{ name = "Venomridge", calls = {} }, { name = "Direhorn Matriarch", calls = {} }, { name = "Cinder", calls = {} },
		{ name = "King Op", calls = {} }, { name = "Snowtalon", calls = {} }, { name = "Bolt", calls = {} },
		{ name = "Vitrix", calls = {} }, { name = "Izha'Rel and Tor'Rel", calls = {} }, { name = "Nanaya", calls = {} },
	} },
	{ kind = "Dungeons", name = "Manor Mistmantle", size = 5, forever = true, note = "Its bosses are not known yet", bosses = {} },
	{ kind = "Raids", name = "Onyxia's Lair", size = 40, note = "Forever's own version, with new loot. The callouts are classic Onyxia's until a pull shows what changed", bosses = {
		{ name = "Onyxia", calls = {
			{ spell = "Flame Breath", id = 18435, say = "FRONTAL BREATH", cast = true, role = "tank" },
			{ spell = "Phase 2", say = "AIR PHASE AT 65%", hp = 65 },
			{ spell = "Deep Breath", say = "DEEP BREATH - GET OUT OF THE LINE", emote = "deep breath" },
			{ spell = "Phase 3", say = "LANDING AT 40% - FEAR SOON", hp = 40 },
			{ spell = "Bellowing Roar", id = 18431, say = "FEAR", cast = true },
		} },
	} },
	---------------------------------------------------------------------------
	-- Classic raids: in the game files, not open in Forever yet
	---------------------------------------------------------------------------
	{ kind = "Classic raids", name = "Molten Core", size = 40, bosses = {
		{ name = "Lucifron", calls = {
			{ spell = "Impending Doom", id = 19702, say = "DISPEL DOOM", every = 20, about = true, role = "healer" },
			{ spell = "Lucifron's Curse", id = 19703, say = "DECURSE", every = 20, about = true },
		} },
		{ name = "Magmadar", calls = {
			{ spell = "Panic", id = 19408, say = "FEAR", every = 30, about = true },
			{ spell = "Frenzy", id = 19451, say = "TRANQ SHOT", cast = true },
		} },
		{ name = "Gehennas", calls = {
			{ spell = "Rain of Fire", id = 19717, say = "OUT OF THE FIRE", cast = true },
		} },
		{ name = "Baron Geddon", calls = {
			{ spell = "Living Bomb", id = 20475, say = "YOU ARE THE BOMB - RUN OUT", aura = "Living Bomb" },
			{ spell = "Inferno", id = 19695, say = "INFERNO - MELEE OUT", every = 45, about = true },
			{ spell = "Ignite Mana", id = 19659, say = "DISPEL IGNITE MANA", every = 30, about = true, role = "healer" },
		} },
		{ name = "Shazzrah", calls = {
			{ spell = "Blink", id = 23138, say = "BLINK - ARCANE EXPLOSION", every = 45, about = true },
			{ spell = "Shazzrah's Curse", id = 19713, say = "DECURSE", cast = true },
		} },
		{ name = "Majordomo Executus", calls = {
			{ spell = "Magic Reflection", id = 20619, say = "STOP CASTING - REFLECT", every = 30, about = true },
			{ spell = "Damage Shield", id = 21075, say = "STOP MELEE - DAMAGE SHIELD", every = 30, about = true },
		} },
		{ name = "Ragnaros", calls = {
			{ spell = "Wrath of Ragnaros", id = 20566, say = "KNOCKBACK - MELEE", first = 30, every = 25, about = true },
			{ spell = "Submerge", say = "SONS OF FLAME", first = 180, lead = 10, about = true },
		} },
	} },
	{ kind = "Classic raids", name = "Blackwing Lair", size = 40, bosses = {
		{ name = "Vaelastrasz the Corrupt", calls = {
			{ spell = "Burning Adrenaline", id = 18173, say = "BURNING ADRENALINE - RUN OUT", aura = "Burning Adrenaline" },
		} },
		{ name = "Firemaw", calls = {
			{ spell = "Wing Buffet", id = 23339, say = "WING BUFFET", every = 30, about = true },
			{ spell = "Shadow Flame", id = 22539, say = "SHADOW FLAME - FRONTAL", cast = true },
		} },
		{ name = "Ebonroc", calls = {
			{ spell = "Wing Buffet", id = 23339, say = "WING BUFFET", every = 30, about = true },
			{ spell = "Shadow Flame", id = 22539, say = "SHADOW FLAME - FRONTAL", cast = true },
		} },
		{ name = "Flamegor", calls = {
			{ spell = "Wing Buffet", id = 23339, say = "WING BUFFET", every = 30, about = true },
			{ spell = "Frenzy", id = 23342, say = "TRANQ SHOT", cast = true },
		} },
		{ name = "Chromaggus", calls = {
			{ spell = "Breath", say = "BREATH - HIDE", first = 30, every = 30, about = true, note = "Two random breaths, taking turns" },
			{ spell = "Frenzy", id = 23128, say = "TRANQ SHOT", cast = true },
		} },
		{ name = "Nefarian", calls = {
			{ spell = "Bellowing Roar", id = 22686, say = "FEAR", every = 30, about = true },
			{ spell = "Shadow Flame", id = 22539, say = "SHADOW FLAME - FRONTAL", cast = true },
			{ spell = "Phase 3", say = "SKELETONS AT 20%", hp = 20 },
		} },
	} },
	{ kind = "Classic raids", name = "Zul'Gurub", size = 20, bosses = {
		{ name = "High Priestess Jeklik", calls = {
			{ spell = "Screech", say = "SCREECH - SILENCE", cast = true },
		} },
		{ name = "High Priest Venoxis", calls = {
			{ spell = "Poison Cloud", say = "OUT OF THE POISON", cast = true },
		} },
		{ name = "High Priest Thekal", calls = {
			{ spell = "Phase 2", say = "KILL THE ADDS TOGETHER", hp = 1, note = "All three must die within seconds" },
		} },
		{ name = "Jin'do the Hexxer", calls = {
			{ spell = "Hex", say = "DISPEL HEX", cast = true, role = "healer" },
			{ spell = "Brain Wash Totem", say = "KILL THE TOTEM", cast = true },
		} },
		{ name = "Hakkar", calls = {
			{ spell = "Blood Siphon", id = 24324, say = "GET POISONED - SIPHON", first = 90, every = 90, lead = 10, about = true },
		} },
	} },
	{ kind = "Classic raids", name = "Ruins of Ahn'Qiraj", size = 20, bosses = {
		{ name = "Kurinnaxx", calls = {
			{ spell = "Sand Trap", say = "SAND TRAP - MOVE", cast = true },
		} },
		{ name = "Moam", calls = {
			{ spell = "Energize", say = "STONE PHASE - KILL MANA FIENDS", cast = true },
			{ spell = "Arcane Eruption", say = "ARCANE ERUPTION - RAID DAMAGE", cast = true },
		} },
		{ name = "Buru the Gorger", calls = {
			{ spell = "Dismember", say = "HE IS ON YOU - KITE TO AN EGG", aura = "Dismember" },
		} },
		{ name = "Ossirian the Unscarred", calls = {
			{ spell = "Strength of Ossirian", say = "PULL HIM TO A CRYSTAL", cast = true },
			{ spell = "War Stomp", say = "WAR STOMP", cast = true },
		} },
	} },
	{ kind = "Classic raids", name = "Ahn'Qiraj Temple", size = 40, bosses = {
		{ name = "The Prophet Skeram", calls = {
			{ spell = "Arcane Explosion", id = 26192, say = "INTERRUPT EXPLOSION", cast = true },
		} },
		{ name = "Battleguard Sartura", calls = {
			{ spell = "Whirlwind", id = 26083, say = "WHIRLWIND - MOVE", cast = true },
		} },
		{ name = "Princess Huhuran", calls = {
			{ spell = "Frenzy", id = 26051, say = "TRANQ SHOT", cast = true },
			{ spell = "Berserk", say = "BERSERK AT 30%", hp = 30 },
		} },
		{ name = "Emperor Vek'lor", alias = { "Emperor Vek'nilash", "The Twin Emperors" }, calls = {
			{ spell = "Twin Teleport", id = 800, say = "TELEPORT - TANKS SWAP", first = 30, every = 30, about = true },
		} },
		{ name = "Ouro", calls = {
			{ spell = "Sand Blast", id = 26102, say = "SAND BLAST - FRONTAL", cast = true },
			{ spell = "Sweep", id = 26103, say = "SWEEP - KNOCKBACK", cast = true },
		} },
		{ name = "C'Thun", alias = { "Eye of C'Thun" }, calls = {
			{ spell = "Dark Glare", id = 26029, say = "DARK GLARE - MOVE", first = 48, every = 86, about = true },
		} },
	} },
	{ kind = "Classic raids", name = "Naxxramas", size = 40, bosses = {
		{ name = "Anub'Rekhan", calls = {
			{ spell = "Locust Swarm", id = 28785, say = "LOCUST SWARM - KITE", first = 90, every = 90, about = true },
		} },
		{ name = "Grand Widow Faerlina", calls = {
			{ spell = "Enrage", id = 28798, say = "ENRAGE - SACRIFICE A WORSHIPPER", cast = true },
		} },
		{ name = "Maexxna", calls = {
			{ spell = "Web Spray", id = 29484, say = "WEB SPRAY", first = 40, every = 40, about = true },
		} },
		{ name = "Grobbulus", calls = {
			{ spell = "Mutating Injection", id = 28169, say = "INJECTED - RUN TO THE EDGE", aura = "Mutating Injection" },
		} },
		{ name = "Gluth", calls = {
			{ spell = "Decimate", id = 28374, say = "DECIMATE - KITE ZOMBIES", first = 105, every = 105, about = true },
		} },
		{ name = "Thaddius", calls = {
			{ spell = "Polarity Shift", id = 28089, say = "POLARITY SHIFT - CHECK CHARGE", cast = true },
		} },
		{ name = "Sapphiron", calls = {
			{ spell = "Frost Breath", id = 28524, say = "HIDE BEHIND ICE", cast = true },
		} },
		{ name = "Kel'Thuzad", calls = {
			{ spell = "Shadow Fissure", id = 27810, say = "FISSURE - MOVE", cast = true },
			{ spell = "Frost Blast", id = 27808, say = "FROST BLAST - HEAL", cast = true, role = "healer" },
		} },
	} },
}
