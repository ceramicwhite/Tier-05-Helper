local H = require("harness")
local test = H.test

-- Core.lua is the engine: it reads Auctionator's prices and works out what the upgrade costs. These tests load the real Data.lua
-- and Core.lua the way the game does, with the few game functions the engine calls stubbed, and give it prices of their own.

local G = 10000 -- one gold, in copper

-- opts.prices: item id -> copper (the Auctionator stub); opts.owned: item id -> count; opts.standing: reputation reaction;
-- opts.classic: load as a Classic Era client, where the Duke of Cynders still exists, instead of WoW Forever.
local function load(opts)
  opts = opts or {}
  local env = setmetatable({
    CreateFrame = function() return setmetatable({}, { __index = function() return function() end end }) end,
    SlashCmdList = {},
    DEFAULT_CHAT_FRAME = { AddMessage = function() end },
    UnitClass = function() return "Druid", "DRUID" end,
    UnitFactionGroup = function() return "Alliance" end,
    GetFactionInfoByID = function() return "Argent Dawn", nil, opts.standing or 6 end,
    GetItemCount = function(id) return (opts.owned or {})[id] or 0 end,
    GetBuildInfo = function() return opts.classic and "1.15.9" or "1.60.1", "0", "0", opts.classic and 11509 or 16001 end,
  }, { __index = _G })
  if opts.prices then
    env.Auctionator = { API = { v1 = {
      GetAuctionPriceByItemID = function(_, id) return opts.prices[id] end,
      GetAuctionAgeByItemID = function() return 2 end,
    } } }
  end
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
