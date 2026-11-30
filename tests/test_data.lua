local H = require("harness")
local test = H.test

-- Data.lua is the quest chain and the item list, all typed in by hand. A slip (a piece twice, a quest id missing, an item the chain
-- needs but the list does not know) is a wrong price in the game, so these check the data against itself and against the README.

local function loadData()
  local T05 = {}
  assert(loadfile(H.addonDir .. "/Data.lua"))("T05Calc", T05)
  return T05.Data
end

test("all nine classes have a full set: eight pieces at both tiers, and a quest for each stage", function()
  local D = loadData()
  H.eq(#D.classOrder, 9)
  H.eq(#D.slotOrder, 8)
  for _, class in ipairs(D.classOrder) do
    local set = D.sets[class]
    H.truthy(set, class .. " has a set")
    H.truthy(set.t0 and set.t05, class .. " names both tiers")
    for _, slot in ipairs(D.slotOrder) do
      local piece = set[slot]
      H.truthy(type(piece) == "table" and type(piece[1]) == "number" and type(piece[2]) == "number", class .. " " .. slot)
    end
    H.eq(#set.quests, #D.stages, class .. " has a class quest for each stage")
  end
end)

test("no piece id is used twice", function()
  local D = loadData()
  local seen, dup = {}, {}
  for _, class in ipairs(D.classOrder) do
    for _, slot in ipairs(D.slotOrder) do
      for _, id in ipairs(D.sets[class][slot]) do
        if seen[id] then dup[#dup + 1] = id .. " (" .. class .. " " .. slot .. " and " .. seen[id] .. ")" end
        seen[id] = class .. " " .. slot
      end
    end
  end
  H.eq(table.concat(dup, ", "), "", "ids that name two pieces")
end)

test("the chain is the four stages and 29 quests the README describes", function()
  local D = loadData()
  H.eq(#D.stages, 4)
  local quests = 0
  for _, stage in ipairs(D.stages) do quests = quests + #stage.quests end
  H.eq(quests, 29)
  local readme = H.readAll(H.root .. "/README.md")
  H.truthy(readme:find("the 4 stages and their 29 quests", 1, true), "the README says the same")
end)

test("every item the chain asks for is in the item list, with a source", function()
  local D = loadData()
  local missing = {}
  local function check(id, where)
    if type(id) == "number" and not D.items[id] then missing[#missing + 1] = id .. " (" .. where .. ")" end
  end
  for _, stage in ipairs(D.stages) do
    for _, q in ipairs(stage.quests) do
      for _, it in ipairs(q.items or {}) do check(it[1], q.name) end
      for _, option in ipairs(q.choice or {}) do check(option.item, q.name) end
    end
  end
  for class, pair in pairs(D.classComponents) do
    for _, id in ipairs(pair) do check(id, "components of " .. class) end
  end
  for _, id in pairs(D.sample) do check(id, "the sample") end
  H.eq(table.concat(missing, ", "), "", "items missing from D.items")
  for id, info in pairs(D.items) do
    H.truthy(info.src == "ah" or info.src == "vendor" or info.src == "farm" or info.src == "npc", id .. " has a known source")
  end
end)

test("every craft recipe is made of item ids and quantities", function()
  local D = loadData()
  for id, info in pairs(D.items) do
    for _, r in ipairs(info.craft or {}) do
      H.truthy(type(r[1]) == "number" and type(r[2]) == "number" and r[2] > 0, id .. " has a reagent line of id and quantity")
    end
  end
end)

test("Forever's own class quests: four families of 18 ids, none shared with each other or with the original ones", function()
  local D = loadData()
  H.eq(#D.foreverClassQuests, 4, "one family for each stage")
  local seen = {}
  for _, class in ipairs(D.classOrder) do
    for _, quest in ipairs(D.sets[class].quests) do for _, id in pairs(quest) do seen[id] = "original" end end
  end
  for s, family in ipairs(D.foreverClassQuests) do
    H.eq(#family, 18, "stage " .. s .. ": the 16 Forever copies, and the Horde Paladin's and Alliance Shaman's")
    for _, id in ipairs(family) do
      H.falsy(seen[id], "quest id " .. id .. " is used twice (" .. tostring(seen[id]) .. ")")
      seen[id] = "stage " .. s
    end
  end
end)

test("every NPC a quest names has a place on the map, or says why not", function()
  local D = loadData()
  local function check(way, label)
    H.truthy(type(way.zone) == "string" and #way.zone > 0, label .. " names a zone")
    H.truthy(type(way.x) == "number" and way.x > 0 and way.x <= 100, label .. " has an x in percent")
    H.truthy(type(way.y) == "number" and way.y > 0 and way.y <= 100, label .. " has a y in percent")
  end
  local seen = {}
  for _, stage in ipairs(D.stages) do
    for _, q in ipairs(stage.quests) do
      local key = q.npc
      if not seen[key] then
        seen[key] = true
        H.truthy(D.npc[key], key .. " has a name")
        local way, inside = D.npcWay[key], D.npcInside[key]
        H.truthy(way or inside, key .. " has a point or a reason")
        if way and way.zone then
          check(way, key)
        elseif way then
          check(way.A, key .. " (Alliance)")
          check(way.H, key .. " (Horde)")
        else
          H.truthy(type(inside) == "string" and #inside > 0, key .. " says where he is")
        end
      end
    end
  end
end)

test("every item that says where to go names a place on the map", function()
  local D = loadData()
  local n = 0
  for id, info in pairs(D.items) do
    if info.way then
      n = n + 1
      local w = D.npcWay[info.way]
      H.truthy(D.npc[info.way], id .. ": " .. info.way .. " has a name")
      H.truthy(w and type(w.zone) == "string" and #w.zone > 0, id .. ": " .. info.way .. " names a zone")
      H.truthy(w.x > 0 and w.x <= 100 and w.y > 0 and w.y <= 100, id .. ": the point is a percent of the map")
    end
  end
  H.eq(n, 8, "the farm items and the vendor that have a place")
end)

-- WoW Forever's own Tier 0.5 pieces: a version of each piece per specialization, each with its own item. (Data.lua tells a Forever client
-- from the build number the game reports, so the tests load it as one.)
local function loadForeverData()
  local old = _G.GetBuildInfo
  _G.GetBuildInfo = function() return "1.60.1", "0", "0", 16001 end
  local D = loadData()
  _G.GetBuildInfo = old
  return D
end

local VERSION_COUNT = { DRUID = 4, PALADIN = 3, PRIEST = 2, SHAMAN = 3, WARRIOR = 2, HUNTER = 1, ROGUE = 1, MAGE = 1, WARLOCK = 1 }

test("every class has the versions the game offers, each with 8 pieces that no other version shares", function()
  local D = loadForeverData()
  local seen = {}
  for class, count in pairs(VERSION_COUNT) do
    local versions = D.versions[class]
    H.eq(#versions, count, class .. " versions")
    local specs = {}
    for n, v in ipairs(versions) do
      H.eq(#v, 8, class .. " version " .. n .. " has a piece for every slot")
      if count > 1 then
        H.truthy(v.spec and v.role, class .. " version " .. n .. " says who it is for")
        H.falsy(specs[v.spec], class .. " names every version differently")
        specs[v.spec] = true
      end
      for i, piece in ipairs(v) do
        local id, name = piece[1], piece[2]
        H.truthy(id >= 226772 and id <= 227040, name .. " is one of Forever's version items")
        H.falsy(seen[id], name .. " (" .. id .. ") belongs to one version only")
        seen[id] = true
        H.truthy(type(name) == "string" and #name > 0 and not name:find("%%"), "a full name for " .. id)
        H.eq(D.versionNames[id], name)
      end
    end
  end
end)

-- what each slot's pieces are called: a version whose pieces are in the wrong order would put a belt where the helm goes
local SLOT_WORDS = {
  { "Bands", "Wraps", "Wristguards", "Bindings", "Bracers" },
  { "Girdle", "Sash", "Waistguard", "Cord", "Belt" },
  { "Fists", "Hands", "Grips", "Gauntlets", "Handguards", "Mitts", "Grasp", "Wraps" },
  { "Walkers", "Galoshes", "Treads", "Sandals", "Sabatons", "Warboots", "Battleboots", "Slippers", "Greaves", "Footpads" },
  { "Trousers", "Kilt", "Legguards", "Pants", "Leggings", "Legplates", "Skirt" },
  { "Epaulets", "Spaulders", "Pauldrons", "Mantle" },
  { "Cap", "Cowl", "Faceguard", "Headdress", "Crown", "Greathelm", "Coif", "Face", "Mask" },
  { "Tunic", "Vest", "Armor", "Embrace", "Breastplate", "Chestguards", "Robe", "Robes", "Gown", "Chain", "Chestguard" },
}

test("the pieces of a version are in the order of the slots", function()
  local D = loadForeverData()
  for class, versions in pairs(D.versions) do
    for n, v in ipairs(versions) do
      for i, piece in ipairs(v) do
        local ok = false
        for _, word in ipairs(SLOT_WORDS[i]) do
          if piece[2]:find(word, 1, true) then ok = true end
        end
        H.truthy(ok, class .. " version " .. n .. ": '" .. piece[2] .. "' is not a " .. D.slotOrder[i] .. " piece")
      end
    end
  end
end)

test("the classes that have to choose name their versions, in the order the game's guides give them", function()
  local D = loadForeverData()
  local function names(class)
    local out = {}
    for i, v in ipairs(D.versions[class]) do out[i] = v.spec end
    return table.concat(out, ", ")
  end
  H.eq(names("DRUID"), "Feline, Astral, Guardian, Mender")
  H.eq(names("PALADIN"), "Merciful, Radiant, Divine Will")
  H.eq(names("PRIEST"), "Dawn, Twilight")
  H.eq(names("SHAMAN"), "Relief's, Eruption's, Impact's")
  H.eq(names("WARRIOR"), "Immoveable, Unstoppable")
  H.eq(#D.versions.MAGE, 1, "no choice to make")
end)

-- Forever has a second block of eight pieces per class, named "Wrists" ... "Chest", that the quests do not give (see Data.lua)
local GENERIC = { { 226815, 226822 }, { 226845, 226852 }, { 226873, 226880 }, { 226897, 226904 }, { 226921, 226928 },
  { 226937, 226944 }, { 226961, 226968 }, { 226993, 227000 }, { 227033, 227040 } }

test("none of the untouched Season of Discovery pieces is one of the versions", function()
  local D = loadForeverData()
  for class, versions in pairs(D.versions) do
    for _, v in ipairs(versions) do
      for _, piece in ipairs(v) do
        for _, range in ipairs(GENERIC) do
          H.falsy(piece[1] >= range[1] and piece[1] <= range[2], class .. ": " .. piece[2] .. " (" .. piece[1] .. ") is in the generic block")
        end
      end
    end
  end
end)

test("on Classic Era there are no versions: the Tier 0.5 pieces are the Classic items", function()
  local D = loadData()
  H.eq(next(D.versions), nil)
end)
