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
