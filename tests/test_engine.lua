local H = require("harness")
local test = H.test

-- Core.lua is the engine: it reads Auctionator's prices and works out what the upgrade costs. These tests load the real Data.lua
-- and Core.lua the way the game does, with the few game functions the engine calls stubbed, and give it prices of their own.

local G = 10000 -- one gold, in copper

-- opts.prices: item id -> copper (the Auctionator stub); opts.ahtg: the AHTG_DB global of Auction House To Go; opts.faction: the
-- player's faction group; opts.bind: item id -> bind type (1 BoP, 2 BoE); opts.owned: item id -> count; opts.standing: reputation
-- reaction; opts.class: the player's class token; opts.done: set of quest ids turned in; opts.names: item id -> name, for items the game has loaded; opts.atr: collects what is sent to Auctionator's search and shopping lists; opts.ahOpen: the auction house is open; opts.log, opts.oldLog: the quest log (see below); opts.tomtom: a table that collects TomTom's /way commands; opts.chat: a table that collects chat lines; opts.tsm: item id -> copper from TradeSkillMaster; opts.classic: load as a Classic Era client, where the Duke of Cynders still exists, instead of WoW Forever.
local function load(opts)
  opts = opts or {}
  local env = setmetatable({
    CreateFrame = function() return setmetatable({}, { __index = function() return function() end end }) end,
    SlashCmdList = {},
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) if opts.chat then opts.chat[#opts.chat + 1] = msg end end },
    UnitClass = function() return opts.class or "DRUID", opts.class or "DRUID" end,
    C_QuestLog = {
      IsQuestFlaggedCompleted = function(id) return (opts.done or {})[id] and true or false end,
      -- opts.log: quest id -> "active" (in the log) or "ready" (in the log and finished)
      IsOnQuest = (opts.log and not opts.oldLog) and function(id) return opts.log[id] ~= nil end or nil,
      IsComplete = (opts.log and not opts.oldLog) and function(id) return opts.log[id] == "ready" end or nil,
    },
    -- the game's older quest log calls, for a client without the ones above (opts.oldLog)
    GetQuestLogIndexByID = opts.log and opts.oldLog and function(id) return opts.log[id] and id or 0 end or nil,
    GetQuestLogTitle = opts.log and opts.oldLog and function(index) return "title", 60, 0, false, false, opts.log[index] == "ready" and 1 or nil end or nil,
    UnitFactionGroup = function() return opts.faction or "Alliance" end,
    GetFactionInfoByID = function() return "Argent Dawn", nil, opts.standing or 6 end,
    GetItemCount = function(id) return (opts.owned or {})[id] or 0 end,
    GetBuildInfo = function() return opts.classic and "1.15.9" or "1.60.1", "0", "0", opts.classic and 11509 or 16001 end,
    -- name, link, quality, item level, min level, type, subtype, stack, equip slot, icon, sell price, class, subclass, bind type
    GetItemInfo = function(id)
      local bind = (opts.bind or {})[id]
      local name = (opts.names or {})[id]
      if bind == nil and name == nil then return nil end
      return name or ("Item " .. id), "|cff0070dd|Hitem:" .. id .. "|h[Item " .. id .. "]|h|r", 3, 60, 0, "Armor", "Cloth", 1, "", 134400, 0, 4, 1, bind
    end,
    time = function() return 1577836800 + 5010 * 86400 end, -- 2020-01-01 plus 5010 days: Auctionator's day 5010
    AHTG_DB = opts.ahtg,
    TSM_API = opts.tsm and { GetCustomPriceValue = function(source, key)
      if source == "dbminbuyout" then return opts.tsm[tonumber(key:match("^i:(%d+)$"))] end
    end } or nil,
  }, { __index = _G })
  if opts.prices or opts.atr then
    env.Auctionator = { API = { v1 = {
      GetAuctionPriceByItemID = function(_, id) return (opts.prices or {})[id] end,
      GetAuctionAgeByItemID = function() return 2 end,
    } } }
    if opts.atr then                          -- opts.atr: a table that collects what is sent to Auctionator's search and lists
      local atr = opts.atr
      atr.searches, atr.lists = {}, {}
      local v1 = env.Auctionator.API.v1
      v1.MultiSearchAdvanced = function(caller, terms)
        if atr.refuse then error("Auction house is not open") end
        atr.searches[#atr.searches + 1] = { caller = caller, terms = terms }
      end
      v1.ConvertToSearchString = function(_, term) return '"' .. term.searchString .. '";;' .. (term.quantity or 0) end
      v1.CreateShoppingList = function(caller, name, strings)
        if atr.refuse then error("a list could not be made") end
        atr.lists[#atr.lists + 1] = { caller = caller, name = name, strings = strings }
      end
    end
  end
  if opts.ahOpen then env.AuctionFrame = { IsShown = function() return true end } end
  if opts.tomtom then env.SlashCmdList.TOMTOM_WAY = function(msg) opts.tomtom[#opts.tomtom + 1] = msg end end
  if opts.tomtomZones then env.TomTom = { NameToMapId = opts.tomtomZones } end   -- TomTom's table of zone names and map ids
  local T05 = {}
  for _, rel in ipairs({ "Data.lua", "Core.lua" }) do
    assert(loadfile(H.addonDir .. "/" .. rel, "t", env))("T05Calc", T05)
  end
  return T05, env
end

-- Every item the AH sells in the chain, at one price.
local function allAtPrice(T05, copper)
  local prices = {}
  for id, info in pairs(T05.Data.items) do
    if info.src == "ah" then prices[id] = copper end
  end
  return prices
end

-- What the chain asks for, counted straight from the data (a second way to the same numbers, for the AH items only).
local function needFromData(T05, faction)
  local D, need = T05.Data, {}
  for _, stage in ipairs(D.stages) do
    for _, q in ipairs(stage.quests) do
      for _, it in ipairs(q.items or {}) do
        local id = (it[1] == "SAMPLE") and D.sample[faction] or it[1]
        local info = D.items[id]
        if info and info.src == "ah" then need[id] = (need[id] or 0) + it[2] end
      end
    end
  end
  return need
end

local SCRATCH = { useInv = false, useProgress = false, ahOnly = true }

test("the quests ask for 60g: 20g for An Earnest Proposition and 40g for The Ectoplasmic Distiller", function()
  local T05 = load()
  H.eq(T05:Compute("DRUID", "A", SCRATCH).questGold, 60 * G)
end)

test("the Hallowed Brazier is 120g at Honored with the Argent Dawn, and cheaper at Revered and Exalted", function()
  local honored = load({ standing = 6 }):BrazierPrice()
  H.eq(honored, 120 * G)
  H.truthy(load({ standing = 7 }):BrazierPrice() < honored, "Revered is cheaper")
  H.truthy(load({ standing = 8 }):BrazierPrice() < load({ standing = 7 }):BrazierPrice(), "Exalted is cheaper still")
end)

test("a vendor price is an estimate until the merchant's window has been opened, then it is the price read there", function()
  local T05, env = load()
  local brazier
  for id, info in pairs(T05.Data.items) do
    if info.src == "vendor" and info.price == "BRAZIER" then brazier = id end
  end
  H.truthy(brazier, "the Hallowed Brazier is a vendor item")
  local price, source = T05:UnitPrice(brazier)
  H.eq(price, 120 * G)
  H.eq(source, T05.VENDOR_ESTIMATED)
  env.T05CalcCharDB = { vendorPrices = { [brazier] = 110 * G }, bank = {} } -- what ScanMerchant saves
  price, source = T05:UnitPrice(brazier)
  H.eq(price, 110 * G)
  H.eq(source, T05.VENDOR_SCANNED)
end)

test("without Auctionator or TSM the AH items are unpriced and add nothing to the total", function()
  local T05 = load()
  local res = T05:Compute("DRUID", "A", SCRATCH)
  H.truthy(res.unpriced > 0, "the AH items are counted as unpriced")
  H.eq(res.ahBest, 0)
  H.eq(res.totalBest, res.questGold + res.vendorGold)
end)

test("each AH item adds its Auctionator price times the quantity the chain asks for", function()
  local T05 = load()
  local res = T05:Compute("DRUID", "A", SCRATCH)
  H.eq(res.ahBest, 0)
  T05 = load({ prices = allAtPrice(T05, 1000) })
  local need, expected = needFromData(T05, "A"), 0
  for _, n in pairs(need) do expected = expected + n * 1000 end
  H.truthy(expected > 0, "the chain asks for AH items")
  res = T05:Compute("DRUID", "A", SCRATCH)
  H.eq(res.ahBest, expected)
  H.eq(res.unpriced, 0)
  H.eq(res.totalBest, res.questGold + res.vendorGold + expected)
end)

test("the Horde and the Alliance ask for their own sample", function()
  local T05 = load()
  local D = T05.Data
  H.truthy(D.sample.A ~= D.sample.H, "two different samples")
  local function wants(faction, id)
    for _, e in ipairs(T05:Compute("DRUID", faction, SCRATCH).items) do
      if e.id == id then return true end
    end
    return false
  end
  H.truthy(wants("A", D.sample.A) and not wants("A", D.sample.H), "the Alliance's sample")
  H.truthy(wants("H", D.sample.H) and not wants("H", D.sample.A), "the Horde's sample")
end)

test("the cheaper of buying and crafting is counted, unless AH prices only is on", function()
  local base = load()
  local converter = 16006 -- Delicate Arcanite Converter: sold on the AH, or crafted from two reagents
  local recipe = base.Data.items[converter].craft
  H.truthy(recipe and #recipe == 2, "the converter has a recipe of two reagents")
  local prices = { [converter] = 500 * G }
  for _, r in ipairs(recipe) do prices[r[1]] = 10 * G end
  local T05 = load({ prices = prices })

  local crafted = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = false })
  local row
  for _, e in ipairs(crafted.items) do if e.id == converter then row = e end end
  H.truthy(row, "the converter is in the list")
  H.eq(row.unit, 500 * G)
  H.eq(row.craft, 20 * G)
  H.eq(row.best, 20 * G)
  H.eq(row.bestSrc, "craft")

  local bought = T05:Compute("DRUID", "A", SCRATCH)
  for _, e in ipairs(bought.items) do if e.id == converter then row = e end end
  H.eq(row.best, 500 * G)
  H.eq(row.bestSrc, "buy")
end)

test("what you already own is taken off the amount left to buy", function()
  local base = load()
  local prices = allAtPrice(base, 1000)
  local need = needFromData(base, "A")
  local id, qty
  for k, n in pairs(need) do
    if n >= 2 and (not id or k < id) then id, qty = k, n end
  end
  H.truthy(id, "an AH item the chain needs more than once")
  local full = load({ prices = prices }):Compute("DRUID", "A", SCRATCH)
  local owning = load({ prices = prices, owned = { [id] = qty } }):Compute("DRUID", "A", { useInv = true, useProgress = false, ahOnly = true })
  H.eq(owning.ahBest, full.ahBest - qty * 1000)
end)

test("Forever has no Duke of Cynders, and a Classic client still does", function()
  H.falsy(load().Data.hasDuke)
  H.truthy(load({ classic = true }).Data.hasDuke)
end)

---------------------------------------------------------------------------
-- Prices of gear (the Tier 0 pieces), and where else a price can come from
---------------------------------------------------------------------------
local function piece(T05, slot) return T05.Data.sets.DRUID[slot][1] end -- a Tier 0 piece of the Druid set

local function t0row(res, id)
  for _, p in ipairs(res.t0) do if p.t0 == id then return p end end
end

test("a Tier 0 piece is priced from Auctionator by its id, with the age of the scan", function()
  local head = piece(load(), "HEAD")
  local price, source, age = load({ prices = { [head] = 450 * G } }):AHPrice(head)
  H.eq(price, 450 * G)
  H.eq(source, "Auctionator")
  H.eq(age, 2)
end)

-- Auction House To Go's block, as the game would hold it: today is day 5000 in it, and day 5010 now
local function ahtgBlock(market, extra)
  local block = { export = { today = 5000, generatedAt = 1577836800 + 5000 * 86400, market = market } }
  for k, v in pairs(extra or {}) do block.export[k] = v end
  return block
end

test("Auction House To Go's saved prices are the second source, with their age", function()
  local head = piece(load(), "HEAD")
  local T05 = load({ ahtg = ahtgBlock({
    [tostring(head)] = "480000|4990,470000,500000,3;5000,480000,520000,",
    ["16006"] = "|4999,7000,9000,2",
  }) })
  local price, source, age = T05:AHPrice(head)
  H.eq(price, 480000)
  H.eq(source, "Auction House To Go")
  H.eq(age, 10, "the block was written on day 5000 and it is day 5010 now")
  price, source = T05:AHPrice(16006)
  H.eq(price, 7000, "no 'last' price: the newest day's low")
  H.eq(source, "Auction House To Go")
end)

test("a 'last' price of zero falls back to the newest day's low instead of hiding the item", function()
  local head = piece(load(), "HEAD")
  H.eq((load({ ahtg = ahtgBlock({ [tostring(head)] = "0|5000,700,900,1" }) }):AHPrice(head)), 700)
end)

test("Auctionator comes before Auction House To Go, and bad saved data is ignored", function()
  local head = piece(load(), "HEAD")
  local good = ahtgBlock({ [tostring(head)] = "480000|5000,470000,500000," })
  H.eq((load({ prices = { [head] = 100 * G }, ahtg = good }):AHPrice(head)), 100 * G)
  for _, junk in ipairs({ "text", { export = "text" }, { export = { market = "text" } },
      ahtgBlock({ [tostring(head)] = 42 }), ahtgBlock({ [tostring(head)] = "no pipe here" }), ahtgBlock({ ["x"] = "1|2,3,4" }) }) do
    H.eq(load({ ahtg = junk }):AHPrice(head), nil)
  end
end)

test("Auction House To Go's prices are used only when they are this faction's and this realm's", function()
  local head = piece(load(), "HEAD")
  local market = { [tostring(head)] = "480000|5000,470000,500000," }
  H.eq((load({ ahtg = ahtgBlock(market, { faction = "Alliance" }) }):AHPrice(head)), 480000)
  H.eq(load({ ahtg = ahtgBlock(market, { faction = "Horde" }) }):AHPrice(head), nil, "another faction's auction house")
  H.eq(load({ ahtg = ahtgBlock(market, { faction = "Horde" }), faction = "Horde" }):AHPrice(head), 480000)
  local T05, env = load({ ahtg = ahtgBlock(market, { realm = "PvP" }) })
  env.GetRealmName = function() return "PvE" end
  H.eq(T05:AHPrice(head), nil, "another realm's")
  env.GetRealmName = function() return "PvP" end
  H.eq((T05:AHPrice(head)), 480000)
end)

test("a Bind on Equip Tier 0 piece shows its AH price and is counted when T0 is bought on the AH", function()
  local base = load()
  local head, chest = piece(base, "HEAD"), piece(base, "CHEST")
  local T05 = load({ prices = { [head] = 200 * G, [chest] = 900 * G }, bind = { [head] = 2, [chest] = 1 } })
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = true })
  local h = t0row(res, head)
  H.truthy(h.boe, "BoE")
  H.eq(h.bind, "BoE")
  H.eq(h.price, 200 * G)
  H.eq(h.priceSrc, "Auctionator")
  H.eq(h.cost, 200 * G)
  H.eq(res.t0Gold, 200 * G)
  H.eq(res.totalBest, res.questGold + res.vendorGold + res.ahBest + 200 * G)
  H.eq(res.totalBuy, res.questGold + res.vendorGold + res.ahBuy + 200 * G)
end)

test("a Bind on Pickup piece is never priced, even if the database holds a price for it", function()
  local base = load()
  local chest = piece(base, "CHEST")
  local T05 = load({ prices = { [chest] = 900 * G }, bind = { [chest] = 1 } })
  local c = t0row(T05:Compute("DRUID", "A", { useInv = false, useProgress = false, buyT0 = true }), chest)
  H.eq(c.bind, "BoP")
  H.falsy(c.boe, "not Bind on Equip")
  H.falsy(c.price, "no price on a piece nobody can sell")
  H.falsy(c.cost)
end)

test("a piece whose bind type the game has not told us yet is not called Bind on Equip, and is priced if it is listed", function()
  local head = piece(load(), "HEAD")
  local T05 = load({ prices = { [head] = 200 * G } })       -- no bind info at all: the item is not cached
  local h = t0row(T05:Compute("DRUID", "A", { useInv = false, useProgress = false, buyT0 = true }), head)
  H.falsy(h.bind)
  H.falsy(h.boe)
  H.eq(h.price, 200 * G)
end)

test("T0 pieces left out of the total when buying them on the AH is off, but their prices are still shown", function()
  local base = load()
  local head = piece(base, "HEAD")
  local T05 = load({ prices = { [head] = 200 * G }, bind = { [head] = 2 } })
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = false })
  H.eq(res.t0Gold, 0)
  H.eq(t0row(res, head).price, 200 * G)
  H.falsy(t0row(res, head).cost)
  H.eq(res.totalBest, res.questGold + res.vendorGold + res.ahBest)
end)

test("an owned T0 piece costs nothing, and pieces nobody lists are counted as unpriced", function()
  local base = load()
  local head, chest = piece(base, "HEAD"), piece(base, "CHEST")
  local T05 = load({ prices = { [head] = 200 * G }, bind = { [head] = 2, [chest] = 1 }, owned = { [head] = 1 } })
  local res = T05:Compute("DRUID", "A", { useInv = true, useProgress = false, ahOnly = true, buyT0 = true })
  H.truthy(t0row(res, head).have)
  H.eq(res.t0Gold, 0, "already owned")
  -- eight pieces: one owned, one Bind on Pickup, and six that nobody lists and whose bind type the game has not told us: Wowhead's guide
  -- says three of those (boots, legs, shoulders) are Bind on Pickup, which nobody sells, so only the other three (bracers, belt, gloves) are unpriced
  H.eq(res.t0Unpriced, 3)
  H.eq(t0row(res, piece(base, "FEET")).bind, "BoP", "boots: the guide's word, since the game has not said")
  H.eq(t0row(res, piece(base, "WRIST")).bind, "BoE")
  H.truthy(t0row(res, piece(base, "WRIST")).boe)
end)

test("what the game says a piece binds as wins over the guide, and a listing shows a piece is not Bind on Pickup", function()
  local base = load()
  local feet, wrist = piece(base, "FEET"), piece(base, "WRIST")
  local T05 = load({ bind = { [feet] = 2, [wrist] = 1 }, prices = { [feet] = 50 * G } })
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, buyT0 = true })
  H.eq(t0row(res, feet).bind, "BoE", "the game says Bind on Equip for the boots, whatever the guide says")
  H.eq(t0row(res, feet).price, 50 * G)
  H.eq(t0row(res, wrist).bind, "BoP", "and Bind on Pickup for the bracers")
  local listed = load({ prices = { [feet] = 50 * G } })          -- the game has not loaded the boots, but the AH lists them
  local row = t0row(listed:Compute("DRUID", "A", { useInv = false, useProgress = false, buyT0 = true }), feet)
  H.eq(row.price, 50 * G)
  H.falsy(row.bind, "a listing is not the guide's word: it shows they can be bought")
end)

test("the stages' prices add up to the total, and each stage counts its quests", function()
  local base = load()
  local head = piece(base, "HEAD")
  local prices = allAtPrice(base, 1000)
  prices[head] = 200 * G
  local T05 = load({ prices = prices, bind = { [head] = 2 } })
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = true })
  local sum, quests = 0, 0
  for s, st in ipairs(res.stages) do sum = sum + st.cost; quests = quests + st.quests; H.eq(st.done, 0, "stage " .. s) end
  H.eq(#res.stages, 4)
  H.eq(quests, 29)
  H.eq(sum, res.totalBest)
  H.truthy(res.stages[4].cost > res.stages[1].cost, "the last stage costs the most, with the helm and chest")
end)

test("the report counts T0 pieces on the AH unless the option is turned off", function()
  local base = load()
  local head = piece(base, "HEAD")
  local T05, env = load({ prices = { [head] = 200 * G }, bind = { [head] = 2 } })
  env.T05CalcDB = { useInv = false, ahOnly = true }                      -- buyT0 never set: on
  H.eq(select(2, T05:Report("DRUID", "A")).t0Gold, 200 * G)
  env.T05CalcDB = { useInv = false, ahOnly = true, buyT0 = false }
  H.eq(select(2, T05:Report("DRUID", "A")).t0Gold, 0)
end)

test("a stage with an item nobody has priced says so: its cost is a floor, not the cost", function()
  local T05 = load({ prices = {} })                       -- Auctionator is there, and has no prices at all
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = false })
  H.eq(res.stages[1].unpriced, 0, "stage 1 asks only for loot")
  H.truthy(res.stages[2].unpriced > 0 and res.stages[3].unpriced > 0, "stages 2 and 3 ask for AH items")
  local priced = load({ prices = allAtPrice(T05, 1000) })
  res = priced:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = false })
  for s, st in ipairs(res.stages) do H.eq(st.unpriced, 0, "stage " .. s .. " once everything has a price") end
end)

test("T0 pieces nobody lists count against a stage only when they are being bought", function()
  local T05 = load({ prices = allAtPrice(load(), 1000) })
  local on = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = true })
  local off = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = false })
  H.eq(on.stages[1].unpriced, 1, "the bracers, with no bind type and no price")
  H.eq(off.stages[1].unpriced, 0)
end)

test("TradeSkillMaster prices what nothing else does, and comes after Auction House To Go", function()
  local head = piece(load(), "HEAD")
  local tsm = { [head] = 333 * G }
  local price, source = load({ tsm = tsm }):AHPrice(head)
  H.eq(price, 333 * G)
  H.eq(source, "TSM")
  local block = ahtgBlock({ [tostring(head)] = "480000|5000,470000,500000," })
  price, source = load({ tsm = tsm, ahtg = block }):AHPrice(head)
  H.eq(price, 480000, "Auction House To Go before TradeSkillMaster")
  H.eq(source, "Auction House To Go")
  price, source = load({ tsm = tsm, ahtg = block, prices = { [head] = 100 * G } }):AHPrice(head)
  H.eq(price, 100 * G, "Auctionator before both")
  H.eq(source, "Auctionator")
end)

test("the oldest scan counts the T0 pieces' prices too", function()
  local head = piece(load(), "HEAD")
  local T05 = load({ ahtg = ahtgBlock({ [tostring(head)] = "480000|4990,470000,500000," }), bind = { [head] = 2 } })
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, buyT0 = true })
  H.eq(t0row(res, head).age, 20, "last seen on day 4990, and it is day 5010")
  H.eq(res.oldestAge, 20)
end)

-- the quest of a stage that a class turns in with its own set (the others are the same for everyone)
local function classQuestIndex(D, stage)
  for qi, q in ipairs(D.stages[stage].quests) do
    if q.ids == "CLASS" then return qi end
  end
end

test("a class quest counts as turned in under Forever's own quest ids, in every stage", function()
  local D = load().Data
  for s = 1, 4 do
    local qi = classQuestIndex(D, s)
    H.truthy(qi, "stage " .. s .. " has a class quest")
    local id = D.foreverClassQuests[s][1]
    local res = load({ done = { [id] = true } }):Compute("DRUID", "A", { useInv = false, useProgress = true, buyT0 = false })
    H.truthy(res.prog.done[s][qi], "stage " .. s .. ": quest " .. id .. " turned in")
    H.eq(res.prog.stageDone[s], qi == #D.stages[s].quests, "a stage is done when its last quest is")
  end
end)

test("a Horde Paladin's and an Alliance Shaman's class quests exist only on Forever, and count too", function()
  local D = load().Data
  local paladin = load({ class = "PALADIN", faction = "Horde", done = { [97411] = true } })
  H.truthy(paladin:Compute("PALADIN", "H", { useInv = false, useProgress = true }).prog.done[1][classQuestIndex(D, 1)])
  local shaman = load({ class = "SHAMAN", faction = "Alliance", done = { [97450] = true } })
  local res = shaman:Compute("SHAMAN", "A", { useInv = false, useProgress = true })
  H.truthy(res.prog.done[4][classQuestIndex(D, 4)], "stage 4's Forever quest for an Alliance Shaman")
  H.truthy(res.prog.stageDone[4])
end)

test("another class's quest id does not turn a quest in for this one unless the game flagged it", function()
  local res = load({ done = {} }):Compute("DRUID", "A", { useInv = false, useProgress = true })
  for s = 1, 4 do
    for qi in ipairs(res.prog.done[s]) do H.falsy(res.prog.done[s][qi], "nothing is done: " .. s .. "/" .. qi) end
  end
end)

---------------------------------------------------------------------------
-- The quest log: available, in the log, ready to turn in
---------------------------------------------------------------------------
test("a quest is in your log, or ready to turn in, as the game says", function()
  local T05 = load({ log = { [8922] = "active", [8921] = "ready" } })
  local D = T05.Data
  local supernatural, distiller, hunting = D.stages[2].quests[1], D.stages[2].quests[2], D.stages[2].quests[3]
  H.eq(T05:QuestState(supernatural, 2, "DRUID", "A"), "active")
  H.eq(T05:QuestState(distiller, 2, "DRUID", "A"), "ready")
  H.eq(T05:QuestState(hunting, 2, "DRUID", "A"), nil, "a quest you have not taken")
end)

test("the quest log is read through the game's older calls too", function()
  local T05 = load({ log = { [8922] = "active", [8921] = "ready" }, oldLog = true })
  local D = T05.Data
  H.eq(T05:QuestState(D.stages[2].quests[1], 2, "DRUID", "A"), "active")
  H.eq(T05:QuestState(D.stages[2].quests[2], 2, "DRUID", "A"), "ready")
  H.eq(T05:QuestState(D.stages[2].quests[3], 2, "DRUID", "A"), nil)
end)

test("without any quest log calls a quest is simply not in the log", function()
  local T05 = load({})
  H.eq(T05:QuestState(T05.Data.stages[2].quests[1], 2, "DRUID", "A"), nil)
end)

test("a class quest is in the log under Forever's own id too", function()
  local T05 = load({ log = { [84150] = "ready" } })
  local D = T05.Data
  H.eq(T05:QuestState(D.stages[1].quests[1], 1, "DRUID", "A"), "ready")
end)

---------------------------------------------------------------------------
-- Waypoints
---------------------------------------------------------------------------
test("each NPC's /way line is the one Wowhead gives, with the NPC's name", function()
  local T05 = load()
  H.eq(T05:WaypointCommand("FACTION", "A"), "Ironforge 44, 51 Deliana")
  H.eq(T05:WaypointCommand("FACTION", "H"), "Orgrimmar 38, 36 Mokvar")
  H.eq(T05:WaypointCommand("MUX", "A"), "Tanaris 50, 27 Mux Manascrambler")
  H.eq(T05:WaypointCommand("ANTHION", "H"), "Eastern Plaguelands 31, 12.8 Anthion Harmon")
end)

test("an NPC inside a dungeon has no point to give, and the click says where he is", function()
  local chat = {}
  local T05 = load({ chat = chat, tomtom = {} })
  H.eq(T05:WaypointCommand("FALRIN", "A"), nil)
  H.eq(T05:WaypointCommand("BODLEY", "A"), nil)
  H.falsy(T05:SetWaypoint("FALRIN", "A"))
  H.truthy(table.concat(chat, "\n"):find("Falrin Treeshaper", 1, true), table.concat(chat, "\n"))
  H.truthy(table.concat(chat, "\n"):find("Dire Maul", 1, true))
end)

test("TomTom is handed the /way line, and without TomTom the line is shown to type", function()
  local sent = {}
  local T05 = load({ tomtom = sent })
  H.truthy(T05:SetWaypoint("FACTION", "A"))
  H.eq(sent, { "Ironforge 44, 51 Deliana" })
  local chat = {}
  local plain = load({ chat = chat })
  H.falsy(plain:SetWaypoint("MUX", "A"))
  local out = table.concat(chat, "\n")
  H.truthy(out:find("TomTom", 1, true), out)
  H.truthy(out:find("/way Tanaris 50, 27 Mux Manascrambler", 1, true), out)
end)

test("a TomTom that errors does not take the addon down with it", function()
  local chat = {}
  local T05, env = load({ chat = chat })
  env.SlashCmdList.TOMTOM_WAY = function() error("boom") end
  H.falsy(T05:SetWaypoint("FACTION", "A"))
  H.truthy(table.concat(chat, "\n"):find("/way Ironforge 44, 51 Deliana", 1, true))
end)

test("when TomTom knows the zone's map id, that is what it is handed, so no name can be ambiguous", function()
  local sent = {}
  local T05 = load({ tomtom = sent, tomtomZones = { Ironforge = 1455, Tanaris = 1446, ["Eastern Plaguelands"] = { 1, 2 } } })
  H.truthy(T05:SetWaypoint("FACTION", "A"))
  H.truthy(T05:SetWaypoint("MUX", "A"))
  H.truthy(T05:SetWaypoint("ANTHION", "A"))      -- two maps of that name: the name is left for TomTom to sort out
  H.eq(sent, { "#1455 44, 51 Deliana", "#1446 50, 27 Mux Manascrambler", "Eastern Plaguelands 31, 12.8 Anthion Harmon" })
  H.eq(T05:WaypointCommand("FACTION", "A"), "Ironforge 44, 51 Deliana", "what is shown to a person stays the name")
end)

---------------------------------------------------------------------------
-- A shopping list for Auctionator: everything still to buy, searched all at once
---------------------------------------------------------------------------
local SCRATCH_BUY = { useInv = false, useProgress = false, ahOnly = false, buyT0 = true }

local function termsByName(terms)
  local out = {}
  for _, t in ipairs(terms) do out[t.searchString] = t end
  return out
end

test("the shopping list is every AH item still to buy, by exact name and how many", function()
  local base = load()
  local T05 = load({ prices = allAtPrice(base, 1000) })           -- every AH item at one price: nothing is cheaper to craft... see below
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = false })
  local terms, skipped = T05:ShoppingTerms(res)
  local by = termsByName(terms)
  H.truthy(by["Greater Eternal Essence"], "a list item by its name")
  H.eq(by["Greater Eternal Essence"].quantity, 4)
  H.eq(by["Greater Eternal Essence"].isExact, true)
  H.eq(skipped, 0)
  for _, t in ipairs(terms) do H.truthy(t.quantity >= 1, t.searchString) end
  H.falsy(by["Fel Elemental Rod"], "a vendor item is not on the AH")
  H.falsy(by["Volcanic Ash"], "loot is not on the AH")
end)

test("what you already own is not on the list", function()
  local base = load()
  local T05 = load({ prices = allAtPrice(base, 1000), owned = { [16203] = 4 } })
  local res = T05:Compute("DRUID", "A", { useInv = true, useProgress = false, ahOnly = true, buyT0 = false })
  H.falsy(termsByName((T05:ShoppingTerms(res)))["Greater Eternal Essence"], "all four are in the bags")
end)

test("an item that is cheaper to craft is searched for as its reagents, in the amounts the crafts need", function()
  local names = { [12360] = "Arcanite Bar", [14227] = "Ironweb Spider Silk" }
  local prices = { [16006] = 500 * G, [12360] = 10 * G, [14227] = 10 * G }     -- the converter, and its two reagents
  local T05 = load({ prices = prices, names = names })
  local res = T05:Compute("DRUID", "A", SCRATCH_BUY)
  local by = termsByName((T05:ShoppingTerms(res)))
  H.falsy(by["Delicate Arcanite Converter"], "crafting it is cheaper, so the finished item is not searched for")
  H.eq(by["Arcanite Bar"].quantity, 1)
  H.eq(by["Ironweb Spider Silk"].quantity, 1)
  -- with AH prices only, the finished item is what is wanted
  local only = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = false })
  local by2 = termsByName((T05:ShoppingTerms(only)))
  H.truthy(by2["Delicate Arcanite Converter"], "AH prices only: the finished item")
  H.falsy(by2["Arcanite Bar"])
end)

test("a craft that makes two at a time is rounded up: ten oils are five crafts", function()
  local names = { [13422] = "Stonescale Eel", [3372] = "Leaded Vial" }
  local prices = { [13423] = 90 * G, [13422] = 1 * G, [3372] = 1 * G }
  local T05 = load({ prices = prices, names = names })
  local res = T05:Compute("DRUID", "A", SCRATCH_BUY)
  local by = termsByName((T05:ShoppingTerms(res)))
  H.eq(by["Stonescale Eel"].quantity, 5, "ten Stonescale Oil at two a craft")
  H.falsy(by["Stonescale Oil"])
end)

test("an item whose name the game has not loaded yet is left out, and counted", function()
  local T05 = load({ prices = { [16006] = 500 * G, [12360] = 10 * G, [14227] = 10 * G } })   -- the reagents' names are not known
  local res = T05:Compute("DRUID", "A", SCRATCH_BUY)
  local terms, skipped = T05:ShoppingTerms(res)
  H.truthy(skipped >= 2, "the two reagents with no name: " .. skipped)
  for _, t in ipairs(terms) do H.falsy(t.searchString:find("^Item %d+$"), "a made-up name") end
end)

test("the Bind on Equip T0 pieces you do not have are on the list, when buying them on the AH is on", function()
  local base = load()
  local head, chest = base.Data.sets.DRUID.HEAD[1], base.Data.sets.DRUID.CHEST[1]
  local T05 = load({ names = { [head] = "Wildheart Cowl", [chest] = "Wildheart Vest" }, bind = { [head] = 2, [chest] = 1 } })
  local res = T05:Compute("DRUID", "A", SCRATCH_BUY)
  local by = termsByName((T05:ShoppingTerms(res)))
  H.eq(by["Wildheart Cowl"].quantity, 1)
  H.falsy(by["Wildheart Vest"], "a Bind on Pickup piece cannot be bought")
  local off = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, buyT0 = false })
  H.falsy(termsByName((T05:ShoppingTerms(off)))["Wildheart Cowl"], "turned off: the pieces are left to loot")
end)

test("searching the auction house sends Auctionator the whole list in one go", function()
  local atr = {}
  local chat = {}
  local T05 = load({ prices = { [16203] = 12 * G }, atr = atr, ahOpen = true, chat = chat })
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = false })
  H.truthy(T05:SearchAH(res))
  H.eq(#atr.searches, 1, "one search, for everything")
  H.eq(atr.searches[1].caller, "T05Calc")
  H.truthy(termsByName(atr.searches[1].terms)["Greater Eternal Essence"])
  H.truthy(table.concat(chat, "\n"):find("Searching the auction house", 1, true))
end)

test("with the auction house closed, or no Auctionator, the search says what is missing and asks for nothing", function()
  local atr, chat = {}, {}
  local T05 = load({ prices = {}, atr = atr, chat = chat })                      -- Auctionator, but the auction house is shut
  local res = T05:Compute("DRUID", "A", SCRATCH_BUY)
  H.falsy(T05:SearchAH(res))
  H.eq(#atr.searches, 0)
  H.truthy(table.concat(chat, "\n"):find("Open the auction house", 1, true), table.concat(chat, "\n"))
  local chat2 = {}
  local bare = load({ chat = chat2 })
  H.falsy(bare:SearchAH(bare:Compute("DRUID", "A", SCRATCH_BUY)))
  H.truthy(table.concat(chat2, "\n"):find("Auctionator", 1, true))
end)

test("Auctionator refusing the search is reported, not raised", function()
  local atr, chat = { refuse = true }, {}
  local T05 = load({ prices = { [16203] = 12 * G }, atr = atr, ahOpen = true, chat = chat })
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = false })
  H.falsy(T05:SearchAH(res))
  H.truthy(table.concat(chat, "\n"):find("refused", 1, true), table.concat(chat, "\n"))
end)

local STAGE_LISTS = { "T0.5 Calc - Stage 1 - Bracers", "T0.5 Calc - Stage 2 - Belt and Gloves",
  "T0.5 Calc - Stage 3 - Legs, Shoulders, Boots", "T0.5 Calc - Stage 4 - Helm and Chest" }

-- what was saved, by stage: item name -> amount (the stub's search string is "name";;amount)
local function savedByStage(atr)
  local lists, out = {}, {}
  for _, l in ipairs(atr.lists) do lists[l.name] = l.strings end
  for s, name in ipairs(STAGE_LISTS) do
    H.truthy(lists[name], "a list called " .. name)
    out[s] = {}
    for _, str in ipairs(lists[name]) do
      local item, qty = str:match('^"(.-)";;(%d+)$')
      out[s][item] = tonumber(qty)
    end
  end
  return out
end

test("saving makes one Auctionator shopping list for each stage, with what that stage asks for", function()
  local atr, chat = {}, {}
  local T05 = load({ prices = { [16203] = 12 * G }, atr = atr, chat = chat })       -- the auction house is shut
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false, ahOnly = true, buyT0 = false })
  H.truthy(T05:SaveShoppingList(res))
  H.eq(#atr.lists, 4)
  for _, l in ipairs(atr.lists) do H.eq(l.caller, "T05Calc") end
  local by = savedByStage(atr)
  H.falsy(next(by[1]), "stage 1 asks for nothing the auction house sells: its list is emptied, not left stale")
  H.eq(by[2]["Greater Eternal Essence"], 4)
  H.eq(by[3]["Mooncloth"], 3)
  H.eq(by[4]["Flask of Supreme Power"], 1)
  H.falsy(by[3]["Greater Eternal Essence"], "only in the stage that asks for it")
  H.truthy(table.concat(chat, "\n"):find("each stage", 1, true), table.concat(chat, "\n"))
end)

test("what you own goes to the earliest stage that asks for it", function()
  -- Large Brilliant Shard: eight in stage 3, and one in stage 4 when you summon the Duke (Classic only)
  local opts = { useInv = true, useProgress = false, ahOnly = true, buyT0 = false, duke = true }
  local function shards(owned)
    local atr = {}
    local T05 = load({ classic = true, atr = atr, owned = { [14344] = owned } })
    H.truthy(T05:SaveShoppingList(T05:Compute("DRUID", "A", opts)))
    local by = savedByStage(atr)
    return by[3]["Large Brilliant Shard"], by[4]["Large Brilliant Shard"]
  end
  local three, four = shards(3)
  H.eq(three, 5); H.eq(four, 1)
  three, four = shards(8)
  H.eq(three, nil); H.eq(four, 1)
end)

test("the stage lists add up to the whole list, crafted reagents included", function()
  local base = load()
  local prices = allAtPrice(base, 1 * G)
  for id, info in pairs(base.Data.items) do if info.craft then prices[id] = 5000 * G end end   -- crafting is cheaper for all
  local atr = {}
  local T05 = load({ prices = prices, atr = atr })
  local res = T05:Compute("DRUID", "A", SCRATCH_BUY)
  H.truthy(T05:SaveShoppingList(res))
  local by, sum = savedByStage(atr), {}
  for s = 1, 4 do for item, qty in pairs(by[s]) do sum[item] = (sum[item] or 0) + qty end end
  local whole = termsByName((T05:ShoppingTerms(res)))
  for item, t in pairs(whole) do H.eq(sum[item], t.quantity, item) end
  for item in pairs(sum) do H.truthy(whole[item], item) end
  H.eq(by[2]["Lesser Eternal Essence"], 12, "four Greater Eternal Essences at three each")
  H.eq(by[3]["Lesser Eternal Essence"], 20, "twenty Enchanted Leathers at one each")
end)

test("saving with nothing left to buy empties the stage lists, so what you bought is not bought again", function()
  local base = load()
  local owned = {}
  for id in pairs(base.Data.items) do owned[id] = 100 end
  local atr, chat = {}, {}
  local T05 = load({ atr = atr, chat = chat, owned = owned })
  H.truthy(T05:SaveShoppingList(T05:Compute("DRUID", "A", { useInv = true, useProgress = false, buyT0 = false })))
  local by = savedByStage(atr)
  for s = 1, 4 do H.falsy(next(by[s]), "stage " .. s) end
end)

test("with nothing to list only because the game has not loaded the names, the old lists are left alone", function()
  local atr = {}
  local base = load()
  local wrist = base.Data.sets.DRUID.WRIST[1]
  local owned = {}
  for id in pairs(base.Data.items) do owned[id] = 100 end
  local T05 = load({ atr = atr, owned = owned, bind = {} })
  local res = T05:Compute("DRUID", "A", { useInv = true, useProgress = false, buyT0 = true })   -- the T0 pieces have no name yet
  local _, skipped = T05:ShoppingTerms(res)
  H.truthy(skipped > 0 and wrist, "there are pieces with no name: " .. skipped)
  H.falsy(T05:SaveShoppingList(res))
  H.eq(#atr.lists, 0)
end)

test("each T0 piece is on its own stage's list", function()
  local base = load()
  local wrist, head = base.Data.sets.DRUID.WRIST[1], base.Data.sets.DRUID.HEAD[1]
  local atr = {}
  local T05 = load({ atr = atr, names = { [wrist] = "Wildheart Bracers", [head] = "Wildheart Cowl" }, bind = { [wrist] = 2, [head] = 2 } })
  H.truthy(T05:SaveShoppingList(T05:Compute("DRUID", "A", SCRATCH_BUY)))
  local by = savedByStage(atr)
  H.eq(by[1]["Wildheart Bracers"], 1)
  H.eq(by[4]["Wildheart Cowl"], 1)
  H.falsy(by[1]["Wildheart Cowl"])
end)

test("a list Auctionator cannot make is reported, not raised", function()
  local atr, chat = { refuse = true }, {}
  local T05 = load({ prices = {}, atr = atr, chat = chat })
  H.falsy(T05:SaveShoppingList(T05:Compute("DRUID", "A", SCRATCH_BUY)))
  H.truthy(#chat > 0)
end)

test("loot the auction house lists can be bought instead of farmed, unless it binds when picked up", function()
  local core, relic = 21938, 22338     -- Magma Core (priced below), Volcanic Ash (no listing)
  local T05 = load({ prices = { [core] = 5 * G }, bind = { [core] = 2 } })
  local res = T05:Compute("DRUID", "A", { useInv = false, useProgress = false })
  local function item(id) for _, e in ipairs(res.items) do if e.id == id then return e end end end
  H.eq(item(core).src, "farm", "still something you collect")
  H.truthy(item(core).buyable, "but it has an AH price")
  H.falsy(item(relic).buyable, "nothing listed, nothing to buy")
  H.eq(item(core).total, nil, "and the price is not counted: you can farm it")

  local bop = load({ prices = { [core] = 5 * G }, bind = { [core] = 1 } })
  for _, e in ipairs(bop:Compute("DRUID", "A", { useInv = false, useProgress = false }).items) do
    if e.id == core then H.falsy(e.buyable, "a Bind on Pickup item is never sold") end
  end
  local quest = load({ prices = { [core] = 5 * G }, bind = { [core] = 4 } })
  for _, e in ipairs(quest:Compute("DRUID", "A", { useInv = false, useProgress = false }).items) do
    if e.id == core then H.falsy(e.buyable, "nor is a quest item") end
  end
  local unknown = load({ prices = { [core] = 5 * G } })
  for _, e in ipairs(unknown:Compute("DRUID", "A", { useInv = false, useProgress = false }).items) do
    if e.id == core then H.truthy(e.buyable, "the game has not loaded the item, but the AH does list it") end
  end
end)

-- WoW Forever gives its own version of each Tier 0.5 piece (see D.versions); a player who owns one of those has the piece.
test("a Tier 0.5 piece is owned in any version the game gives, and as the Classic item", function()
  local D = load().Data
  local felineWrist = D.versions.DRUID[1][1][1]
  local mender = D.versions.DRUID[4]
  local T05 = load({ owned = { [felineWrist] = 1, [mender[2][1]] = 1 } })
  H.truthy(T05:Has05("DRUID", "WRIST"), "the Feline bracers")
  H.truthy(T05:Has05("DRUID", "WAIST"), "the Mender belt")
  H.falsy(T05:Has05("DRUID", "HEAD"))
  H.eq(#T05:Pieces05("DRUID", "WRIST"), 5, "the Classic item and four versions")
  local classic = load({ owned = { [D.sets.DRUID.HEAD[2]] = 1 } })
  H.truthy(classic:Has05("DRUID", "HEAD"), "the Classic item still counts")
  H.falsy(classic:Has05("DRUID", "CHEST"))
  H.eq(T05:ComputeProgress("DRUID", "A", true).owned, 2, "the pieces counted on the overview")
end)

test("owning the version of a stage's pieces marks that stage's class quest done", function()
  local D = load().Data
  local T05 = load({ owned = { [D.versions.DRUID[2][1][1]] = 1 } })     -- the Astral bracers: stage 1 is only the bracers
  local prog = T05:ComputeProgress("DRUID", "A", true)
  H.truthy(prog.done[1][1], "stage 1's quest")
  H.falsy(prog.done[2][1], "stage 2 has not begun")
end)

test("the pieces of every version are tracked, so a bank visit remembers them", function()
  local T05 = load()
  local tracked = {}
  for _, id in ipairs(T05:TrackedItems()) do tracked[id] = true end
  for class, versions in pairs(T05.Data.versions) do
    for _, v in ipairs(versions) do
      for _, piece in ipairs(v) do H.truthy(tracked[piece[1]], class .. ": " .. piece[2]) end
    end
  end
end)

test("on Classic Era the Tier 0.5 piece is the Classic item only", function()
  local T05 = load({ classic = true })
  H.eq(#T05:Pieces05("DRUID", "WRIST"), 1)
  H.eq(T05:ItemName(226788), "Item 226788", "a Forever item means nothing on Classic")
end)

test("a version's piece has its name before the game has told us, and the game's own name after", function()
  local T05 = load()
  H.eq(T05:ItemName(226788), "Feralheart Bands")
  local named = load({ names = { [226788] = "Feralheart Bänder" } })
  H.eq(named:ItemName(226788), "Feralheart Bänder")
end)
