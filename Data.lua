-- T05Calc - T0.5 (Dungeon Set 2) quest chain data
-- WoW Forever version (client 1.60.1, interface 16001), compatible with Classic Era.
-- Sources: Wowhead Forever, ConquestCapped, 1.12 database (classicdb), Warcraft Wiki.
-- English names are fallbacks: the game shows localized names once they are cached.

local ADDON, T05 = ...
T05 = T05 or {}
local D = {}
T05.Data = D

local G = 10000 -- 1 gold = 10000 copper

-- WoW Forever ("Camelot" project): Executor Asharell replaces the Duke of Cynders,
-- no more Twilight gear or Cenarion Circle, rewards chosen by specialization.
local function detectForever()
	if WOW_PROJECT_CAMELOT and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT then return true end
	local toc = GetBuildInfo and select(4, GetBuildInfo())
	return (type(toc) == "number" and toc >= 16000 and toc < 20000) and true or false
end
T05.isForever = detectForever()
D.isForever = T05.isForever
D.hasDuke = not D.isForever

D.classOrder = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
D.slotOrder  = { "WRIST", "WAIST", "HANDS", "FEET", "LEGS", "SHOULDER", "HEAD", "CHEST" }

D.slotNames = {
	WRIST = INVTYPE_WRIST or "Wrist",
	WAIST = INVTYPE_WAIST or "Waist",
	HANDS = INVTYPE_HAND or "Hands",
	FEET = INVTYPE_FEET or "Feet",
	LEGS = INVTYPE_LEGS or "Legs",
	SHOULDER = INVTYPE_SHOULDER or "Shoulder",
	HEAD = INVTYPE_HEAD or "Head",
	CHEST = INVTYPE_CHEST or "Chest",
}

-- Pieces: [slot] = { T0 (Dungeon Set 1), T0.5 (Dungeon Set 2) }
-- quests[stage] = class quest that trades in the T0 pieces (A = Alliance, H = Horde)
D.sets = {
	WARRIOR = {
		t0 = "Battlegear of Valor", t05 = "Battlegear of Heroism",
		WRIST = { 16735, 21996 }, WAIST = { 16736, 21994 }, HANDS = { 16737, 21998 }, FEET = { 16734, 21995 },
		LEGS = { 16732, 22000 }, SHOULDER = { 16733, 22001 }, HEAD = { 16731, 21999 }, CHEST = { 16730, 21997 },
		quests = { { A = 8912, H = 8920 }, { A = 8937, H = 8944 }, { A = 8959, H = 9022 }, { A = 9006, H = 9013 } },
	},
	PALADIN = {
		t0 = "Lightforge Armor", t05 = "Soulforge Armor",
		WRIST = { 16722, 22088 }, WAIST = { 16723, 22086 }, HANDS = { 16724, 22090 }, FEET = { 16725, 22087 },
		LEGS = { 16728, 22092 }, SHOULDER = { 16729, 22093 }, HEAD = { 16727, 22091 }, CHEST = { 16726, 22089 },
		quests = { { A = 8908 }, { A = 8933 }, { A = 8954 }, { A = 9002 } },
	},
	HUNTER = {
		t0 = "Beaststalker Armor", t05 = "Beastmaster Armor",
		WRIST = { 16681, 22011 }, WAIST = { 16680, 22010 }, HANDS = { 16676, 22015 }, FEET = { 16675, 22061 },
		LEGS = { 16678, 22017 }, SHOULDER = { 16679, 22016 }, HEAD = { 16677, 22013 }, CHEST = { 16674, 22060 },
		quests = { { A = 8906, H = 8914 }, { A = 8931, H = 8938 }, { A = 8952, H = 9017 }, { A = 9000, H = 9008 } },
	},
	ROGUE = {
		t0 = "Shadowcraft Armor", t05 = "Darkmantle Armor",
		WRIST = { 16710, 22004 }, WAIST = { 16713, 22002 }, HANDS = { 16712, 22006 }, FEET = { 16711, 22003 },
		LEGS = { 16709, 22007 }, SHOULDER = { 16708, 22008 }, HEAD = { 16707, 22005 }, CHEST = { 16721, 22009 },
		quests = { { A = 8910, H = 8917 }, { A = 8935, H = 8941 }, { A = 8956, H = 9020 }, { A = 9004, H = 9010 } },
	},
	PRIEST = {
		t0 = "Vestments of the Devout", t05 = "Vestments of the Virtuous",
		WRIST = { 16697, 22079 }, WAIST = { 16696, 22078 }, HANDS = { 16692, 22081 }, FEET = { 16691, 22084 },
		LEGS = { 16694, 22085 }, SHOULDER = { 16695, 22082 }, HEAD = { 16693, 22080 }, CHEST = { 16690, 22083 },
		quests = { { A = 8909, H = 8916 }, { A = 8934, H = 8940 }, { A = 8955, H = 9019 }, { A = 9003, H = 9009 } },
	},
	SHAMAN = {
		t0 = "The Elements", t05 = "The Five Thunders",
		WRIST = { 16671, 22095 }, WAIST = { 16673, 22098 }, HANDS = { 16672, 22099 }, FEET = { 16670, 22096 },
		LEGS = { 16668, 22100 }, SHOULDER = { 16669, 22101 }, HEAD = { 16667, 22097 }, CHEST = { 16666, 22102 },
		quests = { { H = 8918 }, { H = 8942 }, { H = 8957 }, { H = 9011 } },
	},
	MAGE = {
		t0 = "Magister's Regalia", t05 = "Sorcerer's Regalia",
		WRIST = { 16683, 22063 }, WAIST = { 16685, 22062 }, HANDS = { 16684, 22066 }, FEET = { 16682, 22064 },
		LEGS = { 16687, 22067 }, SHOULDER = { 16689, 22068 }, HEAD = { 16686, 22065 }, CHEST = { 16688, 22069 },
		quests = { { A = 8907, H = 8915 }, { A = 8932, H = 8939 }, { A = 8953, H = 9018 }, { A = 9001, H = 9014 } },
	},
	WARLOCK = {
		t0 = "Dreadmist Raiment", t05 = "Deathmist Raiment",
		WRIST = { 16703, 22071 }, WAIST = { 16702, 22070 }, HANDS = { 16705, 22077 }, FEET = { 16704, 22076 },
		LEGS = { 16699, 22072 }, SHOULDER = { 16701, 22073 }, HEAD = { 16698, 22074 }, CHEST = { 16700, 22075 },
		quests = { { A = 8911, H = 8919 }, { A = 8936, H = 8943 }, { A = 8958, H = 9021 }, { A = 9005, H = 9012 } },
	},
	DRUID = {
		t0 = "Wildheart Raiment", t05 = "Feralheart Raiment",
		WRIST = { 16714, 22108 }, WAIST = { 16716, 22106 }, HANDS = { 16717, 22110 }, FEET = { 16715, 22107 },
		LEGS = { 16719, 22111 }, SHOULDER = { 16718, 22112 }, HEAD = { 16720, 22109 }, CHEST = { 16706, 22113 },
		quests = { { A = 8905, H = 8913 }, { A = 8926, H = 8927 }, { A = 8951, H = 9016 }, { A = 8999, H = 9007 } },
	},
}

-- Items. src: "ah" = buyable on the AH, "vendor" = fixed-price NPC, "farm" = quest item / loot you collect
-- craft = recipe { {itemID, quantity}, ... } for 1 item (buy vs. craft comparison)
D.items = {
	-- Samples (stage 1): depends on faction
	[21928] = { n = "Winterspring Blood Sample", src = "farm", where = "Bears and frostsabers in Winterspring" },
	[22381] = { n = "Silithus Venom Sample", src = "farm", where = "Spiders and scorpids in Silithus" },

	-- Stage 2
	[16006] = { n = "Delicate Arcanite Converter", src = "ah", where = "Engineering (285)", craft = { { 12360, 1 }, { 14227, 1 } } },
	[16203] = { n = "Greater Eternal Essence", src = "ah", craft = { { 16202, 3 } } },
	-- yield = items produced per craft (2 in Forever according to Wowhead)
	[13423] = { n = "Stonescale Oil", src = "ah", craft = { { 13422, 1 }, { 3372, 1 } }, yield = D.isForever and 2 or 1 },
	[22338] = { n = "Volcanic Ash", src = "farm", where = "Lava pools in Burning Steppes (quest active)" },
	[21937] = { n = "Scorched Ectoplasm", src = "farm", where = "Southwind ghosts, Silithus (distiller placed)" },
	[21936] = { n = "Frozen Ectoplasm", src = "farm", where = "Lakeside Highborne, Winterspring (distiller placed)" },
	[21935] = { n = "Stable Ectoplasm", src = "farm", where = "Banshees/ghosts, Eastern Plaguelands (distiller placed)" },
	[9061]  = { n = "Goblin Rocket Fuel", src = "ah", where = "Distiller fuel (Mux gives you 8)" },
	[21938] = { n = "Magma Core", src = "farm", where = "Magma Lord Bokk, Burning Steppes" },
	[21939] = { n = "Fel Elemental Rod", src = "vendor", price = 40 * G, where = "Vi'el, southern Winterspring (40g)" },

	-- Stage 3
	[11371] = { n = "Dark Iron Bar", src = "ah", craft = { { 11370, 8 } } },
	[12810] = { n = "Enchanted Leather", src = "ah", craft = { { 8170, 1 }, { 16202, 1 } } },
	[14342] = { n = "Mooncloth", src = "ah", craft = { { 14256, 2 } } },
	[15407] = { n = "Cured Rugged Hide", src = "ah", craft = { { 8171, 1 }, { 15409, 1 } }, yield = D.isForever and 2 or 1 },
	[21982] = { n = "Ogre Warbeads", src = "farm", where = "Ogres in Dire Maul / Blackrock Mountain (quest active)" },
	[22224] = { n = "Jeering Spectre's Essence", src = "farm", where = "Dire Maul West" },
	[20520] = { n = "Dark Rune", src = "ah" },
	[14344] = { n = "Large Brilliant Shard", src = "ah" },

	-- Stage 4
	[21987] = { n = "Incendicite of Incendius", src = "farm", where = "Lord Incendius, Blackrock Depths" },
	[21988] = { n = "Ember of Emberseer", src = "farm", where = "Pyroguard Emberseer, Upper Blackrock Spire" },
	[21989] = { n = "Cinder of Cynders", src = "farm", where = "Duke of Cynders, Silithus wind stone" },
	[279415] = { n = "Ash of Asharell", src = "farm",
		where = "Executor Asharell (level 62 elite), cave in southern Burning Steppes - loot for the whole group" },
	[22014] = { n = "Hallowed Brazier", src = "vendor", price = "BRAZIER", where = "Argent Dawn Quartermaster (Honored required)" },
	[22226] = { n = "Druidical Remains", src = "farm", where = "Hive'Regal, Silithus" },
	[22227] = { n = "Starbreeze Village Relic", src = "farm", where = "Frostmaul Giants, southern Winterspring" },
	[22228] = { n = "Brilliant Sword of Zealotry", src = "farm", where = "Tyr's Hand, Eastern Plaguelands" },
	[22229] = { n = "Soul Ashes of the Banished", src = "farm", where = "Isle of Purgation, Hillsbrad Foothills" },
	[22094] = { n = "Bloodkelp", src = "farm", where = "Naga on Alcaz Island, Dustwallow Marsh" },
	[22138] = { n = "Blackrock Bracer", src = "farm", where = "Orcs in Blackrock Spire (lower/upper)" },
	[13512] = { n = "Flask of Supreme Power", src = "ah", craft = { { 13463, 30 }, { 13465, 10 }, { 13468, 1 }, { 8925, 1 } } },

	-- Option: summon the Duke of Cynders yourself
	[20407] = { n = "Twilight Cultist Robe", src = "ah", where = "Twilight Cultists, Silithus" },
	[20406] = { n = "Twilight Cultist Mantle", src = "ah", where = "Twilight Cultists, Silithus" },
	[20408] = { n = "Twilight Cultist Cowl", src = "ah", where = "Twilight Cultists, Silithus" },
	[20513] = { n = "Abyssal Crest", src = "ah", where = "Templars (Lesser Wind Stone)" },
	[20432] = { n = "Signet of Beckoning: Fire", src = "ah", where = "Scroll + 1 Dark Rune + 5 Firebloom" },

	-- Crafting reagents
	[12360] = { n = "Arcanite Bar", src = "ah", craft = { { 12359, 1 }, { 12363, 1 } } },
	[12359] = { n = "Thorium Bar", src = "ah" },
	[12363] = { n = "Arcane Crystal", src = "ah" },
	[14227] = { n = "Ironweb Spider Silk", src = "ah" },
	[16202] = { n = "Lesser Eternal Essence", src = "ah" },
	[13422] = { n = "Stonescale Eel", src = "ah" },
	[3372]  = { n = "Leaded Vial", src = "npc" },
	[11370] = { n = "Dark Iron Ore", src = "ah" },
	[8170]  = { n = "Rugged Leather", src = "ah" },
	[14256] = { n = "Felcloth", src = "ah" },
	[8171]  = { n = "Rugged Hide", src = "ah" },
	[15409] = { n = "Refined Deeprock Salt", src = "ah" },
	[13463] = { n = "Dreamfoil", src = "ah" },
	[13465] = { n = "Mountain Silversage", src = "ah" },
	[13468] = { n = "Black Lotus", src = "ah" },
	[8925]  = { n = "Crystal Vial", src = "npc" },
	[4625]  = { n = "Firebloom", src = "ah" },
}

-- Hallowed Brazier price: 133g 33s 33c base, 120g at Honored (reputation discount)
D.BRAZIER_BASE = 1333333
D.repDiscount = { [6] = 0.10, [7] = 0.15, [8] = 0.20 } -- Honored, Revered, Exalted

D.factions = {
	ARGENT_DAWN = 529,     -- Argent Dawn: Honored required for the Hallowed Brazier
	CENARION_CIRCLE = 609, -- Cenarion Circle: Friendly for the medallion (Duke option)
}

D.npc = {
	FACTION = { A = "Deliana (Ironforge)", H = "Mokvar (Orgrimmar)" },
	MUX = "Mux Manascrambler (Gadgetzan, Tanaris)",
	ANTHION = "Anthion Harmon (Stratholme entrance, ghost)",
	FALRIN = "Falrin Treeshaper (library, Dire Maul West)",
	BODLEY = "Bodley (Blackrock Mountain, ghost)",
}

-- Where each NPC stands: the /way lines in Wowhead Forever's guide to this chain ("How to Acquire Tier 0.5 Dungeon Sets in Forever"). A zone,
-- and x and y in percent, as TomTom's /way takes them. Falrin and Bodley stand inside dungeons, where the map has no point to give (Wowhead
-- gives none either), so they say where they are instead.
D.npcWay = {
	FACTION = {
		A = { zone = "Ironforge", x = 44, y = 51, note = "in the throne room" },
		H = { zone = "Orgrimmar", x = 38, y = 36, note = "in Thrall's room" },
	},
	MUX = { zone = "Tanaris", x = 50, y = 27 },
	ANTHION = { zone = "Eastern Plaguelands", x = 31, y = 12.8 },
}
D.npcInside = {
	FALRIN = "inside Dire Maul, in the library",
	BODLEY = "inside Blackrock Mountain, outside the Blackrock Spire entrance",
}

-- Bodley's random pick (only one of the 4 versions is offered)
local componentOptions = {
	{ item = 22226, where = "Hive'Regal (Silithus)", boss = "Mor Grayhoof - Lower Blackrock Spire" },
	{ item = 22227, where = "Frostmaul Giants (southern Winterspring)", boss = "Isalien - Dire Maul East" },
	{ item = 22228, where = "Tyr's Hand (Eastern Plaguelands)", boss = "Jarien & Sothos - Stratholme" },
	{ item = 22229, where = "Isle of Purgation (Hillsbrad)", boss = "Kormok - Scholomance" },
}

-- Chain stages. gold = gold required by the quest (copper).
-- ids: list of IDs, { A = , H = } for faction versions, or "CLASS" (the stage's class quest).
D.stages = {
	{
		title = "Stage 1 - Bracers",
		slots = { "WRIST" },
		quests = {
			{ name = "An Earnest Proposition", ids = "CLASS", npc = "FACTION", gold = 20 * G,
			  items = { { "SAMPLE", 15 } }, t0 = { "WRIST" },
			  note = "Bring 15 samples, the T0 bracers and 20g." },
		},
	},
	{
		title = "Stage 2 - Belt and Gloves",
		slots = { "WAIST", "HANDS" },
		quests = {
			{ name = "A Supernatural Device", ids = { A = 8922, H = 8923 }, npc = "MUX",
			  note = "Bring the Sealed Blood/Venom Container to Mux." },
			{ name = "The Ectoplasmic Distiller", ids = { 8921 }, npc = "MUX", gold = 40 * G,
			  items = { { 16006, 1 }, { 16203, 4 }, { 13423, 10 }, { 22338, 25 } },
			  note = "Reward: Mux's Quality Goods (distiller + 8 Goblin Rocket Fuel)." },
			{ name = "Hunting for Ectoplasm", ids = { 8924 }, npc = "MUX",
			  items = { { 21937, 12 }, { 21936, 12 }, { 21935, 12 } },
			  note = "The distiller burns Goblin Rocket Fuel: bring a few extra." },
			{ name = "A Portable Power Source", ids = { 8925 }, npc = "MUX",
			  items = { { 21938, 1 } }, note = "Kill Magma Lord Bokk (Burning Steppes)." },
			{ name = "A Shifty Merchant", ids = { 8928 }, npc = "MUX",
			  items = { { 21939, 1 } }, note = "Buy the Fel Elemental Rod from Vi'el (40g)." },
			{ name = "Return to Deliana / Return to Mokvar", ids = { A = 8977, H = 8978 }, npc = "MUX",
			  note = "Mux hands you the Extra-Dimensional Ghost Revealer." },
			{ name = "Just Compensation", ids = "CLASS", npc = "FACTION", t0 = { "WAIST", "HANDS" },
			  note = "Trade in T0 belt + gloves." },
		},
	},
	{
		title = "Stage 3 - Legs, Shoulders, Boots",
		slots = { "LEGS", "SHOULDER", "FEET" },
		quests = {
			{ name = "In Search of Anthion", ids = { A = 8929, H = 8930 }, npc = "FACTION",
			  note = "Use the ghost revealer at the Stratholme entrance." },
			{ name = "Dead Man's Plea", ids = { 8945 }, npc = "ANTHION",
			  note = "Save Ysida: kill Baron Rivendare in under 45 min." },
			{ name = "Proof of Life", ids = { 8946 }, npc = "ANTHION",
			  note = "Bring Ysida's locket back to Anthion." },
			{ name = "Anthion's Strange Request", ids = { 8947 }, npc = "ANTHION",
			  items = { { 11371, 3 }, { 12810, 20 }, { 14342, 3 }, { 15407, 4 } } },
			{ name = "Anthion's Old Friend", ids = { 8948 }, npc = "FALRIN",
			  note = "The Crescent Key (Dire Maul East) makes access easier." },
			{ name = "Falrin's Vendetta", ids = { 8949 }, npc = "FALRIN",
			  items = { { 21982, 25 } } },
			{ name = "The Instigator's Enchantment", ids = { 8950 }, npc = "FALRIN",
			  items = { { 22224, 1 }, { 20520, 4 }, { 14344, 8 } } },
			{ name = "The Challenge", ids = { 9015 }, npc = "FALRIN",
			  note = "Plant the banner in the Ring of Law (Blackrock Depths), defeat Theldren." },
			{ name = "Anthion's Parting Words", ids = "CLASS", npc = "ANTHION", t0 = { "LEGS", "SHOULDER", "FEET" },
			  note = "Turn in to Deliana / Mokvar with the T0 legs, shoulders and boots." },
		},
	},
	{
		title = "Stage 4 - Helm and Chest",
		slots = { "HEAD", "CHEST" },
		quests = {
			{ name = "Bodley's Unfortunate Fate", ids = { A = 8960, H = 9032 }, npc = "FACTION",
			  note = "Bodley is visible with the ghost revealer, inside Blackrock Mountain." },
			{ name = "Three Kings of Flame", ids = { 8961 }, npc = "BODLEY",
			  items = { { 21987, 1 }, { 21988, 1 }, { D.isForever and 279415 or 21989, 1 }, { 22014, 1 } },
			  note = D.isForever
				and "Forever: the 3rd king is Executor Asharell (level 62 elite, Forgotten Brazier, southern Burning Steppes). Hallowed Brazier: Honored with the Argent Dawn."
				or "Hallowed Brazier: 120g at Honored with the Argent Dawn." },
			{ name = "Components of Importance", ids = { 8962, 8963, 8964, 8965 }, npc = "BODLEY",
			  choice = componentOptions, component = 1, note = "The version depends on your class." },
			{ name = "The Left Piece of Lord Valthalak's Amulet", ids = { 8966, 8967, 8968, 8969 }, npc = "BODLEY",
			  note = "Summon the boss tied to the component with the Brazier of Beckoning (group, not raid)." },
			{ name = "I See Alcaz Island In Your Future...", ids = { 8970 }, npc = "BODLEY",
			  items = { { 22094, 20 } } },
			{ name = "More Components of Importance", ids = { 8985, 8986, 8987, 8988 }, npc = "BODLEY",
			  choice = componentOptions, component = 2, note = "The version depends on your class." },
			{ name = "The Right Piece of Lord Valthalak's Amulet", ids = { 8989, 8990, 8991, 8992 }, npc = "BODLEY",
			  note = "Same as the left piece." },
			{ name = "Final Preparations", ids = { 8994 }, npc = "BODLEY",
			  items = { { 22138, 40 }, { 13512, 1 } } },
			{ name = "Mea Culpa, Lord Valthalak", ids = { 8995 }, npc = "BODLEY",
			  note = "Summon and kill Lord Valthalak in Upper Blackrock Spire." },
			{ name = "Return to Bodley", ids = { 8996 }, npc = "BODLEY" },
			{ name = "Back to the Beginning", ids = { A = 8997, H = 8998 }, npc = "BODLEY" },
			{ name = "Saving the Best for Last", ids = "CLASS", npc = "FACTION", t0 = { "HEAD", "CHEST" },
			  note = D.isForever and "Trade in T0 helm + chest: set complete! Completes the Legacy challenge \"Lord Valthalak Laid to Rest\" (1 point)."
				or "Trade in T0 helm + chest: set complete!" },
		},
	},
}

-- Forever has its own copy of every class quest: 16 ids a stage, one for each class and faction that had one, and a Horde Paladin's and
-- an Alliance Shaman's, which only Forever has. (Listed in each quest's series on Wowhead Forever.) A character can only ever turn in
-- its own class's, so any of these flagged means the stage's class quest is done, whichever class and faction it is.
local function ids(first, last, ...)
	local t = { ... }
	for id = first, last do t[#t + 1] = id end
	return t
end
D.foreverClassQuests = {
	ids(84147, 84162, 97411, 97447), -- An Earnest Proposition
	ids(84163, 84178, 97412, 97448), -- Just Compensation
	ids(84179, 84194, 97413, 97449), -- Anthion's Parting Words
	ids(84195, 84210, 97414, 97450), -- Saving the Best for Last
}

-- Bodley's components by class (Forever guides): { 1st component, 2nd component }
D.classComponents = {
	DRUID = { 22227, 22226 }, HUNTER = { 22228, 22229 }, MAGE = { 22226, 22228 },
	PALADIN = { 22229, 22226 }, PRIEST = { 22229, 22228 }, ROGUE = { 22228, 22227 },
	SHAMAN = { 22229, 22226 }, WARLOCK = { 22227, 22229 }, WARRIOR = { 22226, 22227 },
}

-- Forever: set versions offered at each turn-in (chosen by specialization)
D.specVersions = {
	DRUID = "Feline, Astral, Guardian, Mender",
	PALADIN = "Merciful, Radiant, Divine Will",
	PRIEST = "Dawn, Twilight",
	SHAMAN = "Relief's, Eruption's, Impact's",
	WARRIOR = "Immoveable, Unstoppable",
}

-- Classic only: optional materials to summon the Duke of Cynders yourself (stage 4)
D.dukeExtras = {
	{ 20407, 1 }, { 20406, 1 }, { 20408, 1 }, -- Twilight Trappings
	{ 20513, 3 }, { 14344, 1 },               -- Medallion of Station (3 Abyssal Crest + 1 Large Brilliant Shard)
	{ 20432, 1 },                             -- Signet of Beckoning: Fire (otherwise ~1 in 4 chance of the right Duke)
}
D.dukeStage = 4

-- Sample items by faction
D.sample = { A = 21928, H = 22381 }
