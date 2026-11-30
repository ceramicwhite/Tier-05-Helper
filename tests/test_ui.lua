local H = require("harness")
local Stub = require("ui_stub")
local Boot = require("boot_ui")
local test = H.test

-- The window, built by the real UIKit.lua and UI.lua inside the widget stub: only real widget methods exist there, so a mistyped call
-- fails here instead of in the game, and a layout resolver gives every widget a rectangle to check. UI.lua is never run by the real
-- game in these tests, so how it LOOKS is for scripts/preview.lua and for looking in the client; these check that it works and fits.

local G = 10000

local function ids(T05)
  local D = T05.Data
  return D.sets.DRUID.HEAD[1], D.sets.DRUID.CHEST[1], D
end

local function allAhPrices(T05, copper)
  local prices = {}
  for id, info in pairs(T05.Data.items) do
    if info.src == "ah" then prices[id] = copper end
  end
  return prices
end

-- A Druid with every AH item at one price, a Bind on Equip helm at 200g and a Bind on Pickup chest.
local function open(opts)
  opts = opts or {}
  local probe = Boot.boot({})
  local head, chest = ids(probe)
  local prices = allAhPrices(probe, 1000)
  prices[head] = 200 * G
  local o = { prices = prices, bind = { [head] = 2, [chest] = 1 } }
  for k, v in pairs(opts) do o[k] = v end
  local T05, env, leaks, chat = Boot.boot(o)
  T05.UI:Toggle()
  return T05, env, leaks, chat, head, chest
end

local function visibleText(env) return table.concat(Boot.texts(env), "\n") end

local function goTab(T05, key)
  T05.UI.tabButtons[key]:Click()
end

test("the addon loads in the TOC's order and writes no global of its own that it should not", function()
  local _, _, leaks = Boot.boot({})
  H.eq(table.concat(leaks, ", "), "", "globals the addon created by accident")
end)

test("the window opens on the overview and says what is left to pay", function()
  local T05, env = open()
  H.truthy(T05.UI.frame:IsShown(), "shown")
  local text = visibleText(env)
  H.truthy(text:find("Left to pay", 1, true), "the headline label")
  H.eq(T05.UI.title:GetText(), T05.Data.sets.DRUID.t05, "the title is the set")
  H.truthy(T05.UI.ov.heroValue:GetText():find("UI%-GoldIcon"), "the figure has a coin")
  H.truthy(Stub.visible(T05.UI.ov.root) and not Stub.visible(T05.UI.list), "the overview, not the list")
end)

test("every tab builds for every class and both factions", function()
  local T05, env = open()
  for _, class in ipairs(T05.Data.classOrder) do
    for _, faction in ipairs({ "A", "H" }) do
      T05.viewClass, T05.viewFaction = class, faction
      for _, key in ipairs({ "overview", "quests", "shopping" }) do
        env.T05CalcDB.tab = key
        T05.UI:Refresh()
        H.truthy(T05.UI.frame:IsShown(), class .. " " .. faction .. " " .. key)
      end
    end
  end
end)

test("a Bind on Equip T0 piece shows its price on the overview, and a Bind on Pickup piece says so", function()
  local T05, env, _, _, head, chest = open()
  local boeTile, bopTile
  for _, tile in ipairs(T05.UI.ov.tiles) do
    if tile.itemID == head then boeTile = tile end
    if tile.itemID == chest then bopTile = tile end
  end
  local boe = boeTile.price:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  H.truthy(boe:find("BoE", 1, true), "the BoE badge: " .. boe)
  H.truthy(boe:find("200g", 1, true), "its price: " .. boe)
  local bop = bopTile.price:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  H.truthy(bop:find("Bind on Pickup", 1, true), bop)
  H.falsy(bop:find("%dg"), "no price on a piece nobody can sell")
end)

test("hovering a T0 tile shows the item and what is known about its price", function()
  local T05, env, _, _, head = open()
  for _, tile in ipairs(T05.UI.ov.tiles) do
    if tile.itemID == head then Stub.fire(tile, "OnEnter") end
  end
  H.eq(env.GameTooltip.__itemID, head)
  local text = Stub.tooltipText(env.GameTooltip)
  H.truthy(text:find("Bind on Equip", 1, true), text)
  H.truthy(text:find("Auctionator: 200g", 1, true), text)
  H.truthy(text:find("Counted in the total", 1, true), text)
end)

test("the tabs switch, and the shopping list prices the T0 pieces", function()
  local T05, env, _, _, head = open()
  goTab(T05, "quests")
  H.eq(env.T05CalcDB.tab, "quests")
  H.truthy(visibleText(env):find("Stage 1", 1, true), "the quests tab lists the stages")
  goTab(T05, "shopping")
  H.eq(env.T05CalcDB.tab, "shopping")
  local text = visibleText(env)
  H.truthy(text:find("Buy at the auction house", 1, true), "the AH group")
  H.truthy(text:find("T0 pieces to turn in", 1, true), "the T0 group")
  H.truthy(text:find("Still to pay", 1, true), "the total")
  H.truthy(text:find("200g", 1, true), "the helm's price is in the list")
  H.truthy(text:find("Bind on Pickup", 1, true), "and the BoP chest is marked")
  local helm
  for _, row in ipairs(T05.UI.rows) do if row:IsShown() and row.itemID == head then helm = row end end
  H.truthy(helm.c[2]:GetText():find("BoE", 1, true), "the helm is marked Bind on Equip: " .. helm.c[2]:GetText())
  local total
  for _, row in ipairs(T05.UI.rows) do if row:IsShown() and row.name:GetText() == "Still to pay" then total = row end end
  H.truthy(table.concat(total.tip, "\n"):find("T0 pieces on the AH", 1, true), "the total says what the T0 pieces add")
  goTab(T05, "overview")
  H.truthy(Stub.visible(T05.UI.ov.root), "back on the overview")
end)

test("the switches change what is counted and refresh the window", function()
  local T05, env = open()
  local before = T05.UI.ov.heroValue:GetText()
  local buy = T05.UI.toggles[2]
  buy:Click()
  H.eq(env.T05CalcDB.buyT0, false)
  H.truthy(T05.UI.ov.heroValue:GetText() ~= before, "200g less once the T0 pieces are left out")
  buy:Click()
  H.eq(env.T05CalcDB.buyT0, true)
  H.eq(T05.UI.ov.heroValue:GetText(), before)
end)

test("choosing another class plans for it, and 'my character' comes back", function()
  local T05, env = open()
  T05.UI.classButtons.MAGE:Click()
  H.eq(T05.viewClass, "MAGE")
  local text = visibleText(env)
  H.truthy(text:find("Total cost", 1, true) and text:find("Planning mode", 1, true), "planning mode says so")
  T05.UI.factionButtons.H:Click()
  H.eq(T05.viewFaction, "H")
  T05.UI.meButton:Click()
  H.eq(T05.viewClass, "DRUID")
  H.eq(T05.viewFaction, "A")
  H.truthy(visibleText(env):find("Left to pay", 1, true))
end)

test("turned-in quests move the route on, and the next step is the next quest", function()
  local probe = Boot.boot({})
  local first = probe.Data.sets.DRUID.quests[1]
  local T05, env = open({ done = { [first.A] = true, [first.H] = true } })
  local chip1, chip2 = T05.UI.ov.chips[1], T05.UI.ov.chips[2]
  H.truthy(chip1.state:GetText():find("done", 1, true), chip1.state:GetText())
  H.truthy(chip2.state:GetText():find("you are here", 1, true), chip2.state:GetText())
  H.truthy(T05.UI.ov.next.kicker:GetText():find("stage 2", 1, true), T05.UI.ov.next.kicker:GetText())
end)

test("nothing sticks out of the window sideways, on any tab", function()
  local T05, env = open()
  local win = T05.UI.frame
  local wl, _, ww = Stub.rect(win)
  for _, key in ipairs({ "overview", "quests", "shopping" }) do
    env.T05CalcDB.tab = key
    T05.UI:Refresh()
    local out = {}
    for _, o in ipairs(env.__all) do
      if (o.__kind == "FontString" or o.__kind == "Texture") and Stub.visible(o) then
        local l, _, w = Stub.rect(o)
        if l < wl - 0.5 or l + w > wl + ww + 0.5 then
          out[#out + 1] = key .. ": " .. (o.__text or o.__texture or "texture") .. " " .. l .. "+" .. w
        end
      end
    end
    H.eq(table.concat(out, "\n"), "", "things outside the window")
  end
end)

test("on the list tabs, a row's text never runs into its figures, whatever kind of row it is", function()
  local T05, env = open()
  for _, key in ipairs({ "quests", "shopping" }) do
    env.T05CalcDB.tab = key
    T05.UI:Refresh()
    local bad = {}
    for _, row in ipairs(T05.UI.rows) do
      if row:IsShown() then
        local nl, _, nw = Stub.rect(row.name)
        local nameRight = nl + math.min(row.name:GetStringWidth(), nw)
        for k = 1, 4 do
          local c = row.c[k]
          if c:GetText() ~= "" then
            local cl, _, cw = Stub.rect(c)
            local figureLeft = cl + cw - c:GetStringWidth()       -- the figures are right-aligned in their boxes
            if nameRight > figureLeft + 0.5 then
              bad[#bad + 1] = key .. ": '" .. row.name:GetText():sub(1, 40) .. "' reaches column " .. k
            end
            if c:GetStringWidth() > cw + 0.5 then
              bad[#bad + 1] = key .. ": column " .. k .. " is too narrow for '" .. c:GetText() .. "'"
            end
          end
        end
      end
    end
    H.eq(table.concat(bad, "\n"), "", "rows that collide")
  end
end)

test("the list scrolls with the wheel, and the bar follows", function()
  local T05, env = open()
  env.T05CalcDB.tab = "shopping"
  T05.UI:Refresh()
  local sf = T05.UI.scroll
  H.truthy(sf.contentHeight > sf:GetHeight(), "the shopping list is longer than the window")
  H.truthy(Stub.visible(sf.bar), "the bar shows when there is more to see")
  H.eq(sf:GetVerticalScroll(), 0)
  Stub.fire(sf, "OnMouseWheel", -1)
  H.truthy(sf:GetVerticalScroll() > 0, "the wheel scrolled")
  local top = select(2, Stub.rect(sf.thumb))
  H.truthy(top > select(2, Stub.rect(sf.bar)) + 0.5, "the thumb moved down")
  for _ = 1, 200 do Stub.fire(sf, "OnMouseWheel", -1) end
  H.truthy(sf:GetVerticalScroll() <= sf.contentHeight - sf:GetHeight() + 0.5, "it stops at the end")
  goTab(T05, "overview")
  H.eq(sf:GetVerticalScroll(), 0, "a tab starts at the top")
end)

test("the window closes with its button and with Escape", function()
  local T05, env = open()
  local special = false
  for _, name in ipairs(env.UISpecialFrames) do if name == "T05CalcFrame" then special = true end end
  H.truthy(special, "Escape is wired")
  T05.UI:Toggle()
  H.falsy(T05.UI.frame:IsShown())
  T05.UI:Toggle()
  H.truthy(T05.UI.frame:IsShown())
end)

test("the chat commands work, and mention the T0 pieces", function()
  local T05, env, _, chat = open()
  local slash = env.SlashCmdList.T05CALC
  slash("total")
  local out = table.concat(chat, "\n")
  H.truthy(out:find("Total cost from scratch", 1, true), out)
  H.truthy(out:find("T0 pieces", 1, true), "T0 pieces are in the figures")
  for i = #chat, 1, -1 do chat[i] = nil end
  slash("list")
  H.truthy(table.concat(chat, "\n"):find("T0 pieces to turn in", 1, true), "the list names them")
  for i = #chat, 1, -1 do chat[i] = nil end
  slash("price")
  H.truthy(table.concat(chat, "\n"):find("of the T0 pieces for", 1, true), "the price check covers them")
  slash("scale 0.8")
  H.eq(env.T05CalcDB.scale, 0.8)
  slash("scale 9")
  H.eq(env.T05CalcDB.scale, 0.8, "out of range is refused")
  slash("class mage")
  H.eq(T05.viewClass, "MAGE")
end)

test("a settings table from before this version still opens: the old tab names are understood", function()
  local T05, env = open({ saved = { useInv = true, duke = false, ahOnly = false, tab = "items" } })
  H.truthy(env.T05CalcDB.buyT0, "the new switch starts on")
  H.truthy(visibleText(env):find("Buy at the auction house", 1, true), "'items' became the shopping list")
  env.T05CalcDB.tab = "summary"
  T05.UI:Refresh()
  H.truthy(Stub.visible(T05.UI.ov.root), "'summary' became the overview")
end)

test("with no price source at all, the window says so instead of showing zeros quietly", function()
  local T05, env = open({ noAuctionator = true, prices = {} })
  local text = visibleText(env)
  H.truthy(text:find("No price source found", 1, true), "the overview warns")
  H.truthy(text:find("No prices", 1, true), "and so does the badge")
end)

test("Auction House To Go's saved prices fill the gaps, and the badge says so", function()
  local probe = Boot.boot({})
  local head = probe.Data.sets.DRUID.HEAD[1]
  local ahtg = { export = { today = 5000, generatedAt = 1577836800 + 5000 * 86400,
    market = { [tostring(head)] = "300000|5000,290000,310000,2" } } }
  local T05, env = open({ ahtg = ahtg, prices = {}, bind = { [head] = 2 } })
  local boe
  for _, tile in ipairs(T05.UI.ov.tiles) do if tile.itemID == head then boe = tile end end
  H.truthy(boe.price:GetText():find("30", 1, true), "the helm is priced from the saved block: " .. boe.price:GetText())
  H.truthy(T05.UI.badge.text:GetText():find("Auction House To Go", 1, true), T05.UI.badge.text:GetText())
end)

test("a stage that costs at least this much says so, and the badge counts only what is still to buy", function()
  local T05, env = open({ prices = {} })
  local plain = function(fs) return (fs:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
  H.truthy(plain(T05.UI.ov.chips[1].cost):find("+", 1, true), "stage 1's bracers have no price: " .. plain(T05.UI.ov.chips[1].cost))
  env.T05CalcDB.buyT0 = false                              -- leave the T0 pieces out: stage 1 asks only for loot
  T05.UI:Refresh()
  H.falsy(plain(T05.UI.ov.chips[1].cost):find("+", 1, true), "stage 1 asks only for loot: " .. plain(T05.UI.ov.chips[1].cost))
  H.truthy(plain(T05.UI.ov.chips[2].cost):find("+", 1, true), "stage 2 has items nobody priced: " .. plain(T05.UI.ov.chips[2].cost))
  H.truthy(T05.UI.badge.text:GetText():find("  ·  0 of ", 1, true), T05.UI.badge.text:GetText())
end)

test("with everything already in the bags there is nothing left to price, and the badge says that", function()
  local probe = Boot.boot({})
  local owned = {}
  for id in pairs(probe.Data.items) do owned[id] = 100 end
  for _, slot in ipairs(probe.Data.slotOrder) do owned[probe.Data.sets.DRUID[slot][1]] = 1 end
  local T05, env = open({ owned = owned, prices = {} })
  H.truthy(T05.UI.badge.text:GetText():find("nothing left to price", 1, true), T05.UI.badge.text:GetText())
  H.truthy(visibleText(env):find("Prices are up to date", 1, true), "and so does the overview")
end)

test("vendor items show the vendor's price as the vendor's, not the AH's", function()
  local T05, env = open()
  env.T05CalcDB.tab = "shopping"
  T05.UI:Refresh()
  local found
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() and row.itemID == 21939 then found = row end -- the Fel Elemental Rod
  end
  H.truthy(found, "the rod is in the list")
  H.truthy(found.c[2]:GetText():find("vendor", 1, true), found.c[2]:GetText())
end)

test("the quests of a turned-in stage show no prices, and a farm item says farm once", function()
  local probe = Boot.boot({})
  local first = probe.Data.sets.DRUID.quests[1]
  local T05, env = open({ done = { [first.A] = true, [first.H] = true } })
  env.T05CalcDB.tab = "quests"
  T05.UI:Refresh()
  for _, row in ipairs(T05.UI.rows) do                -- stage 1 is minimized: open it, and its quest
    if row:IsShown() and row.name:GetText():find("Stage 1", 1, true) then row:Click(); break end
  end
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() and row.name:GetText():find("An Earnest Proposition", 1, true) then row:Click(); break end
  end
  local sample, farms
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() and row.itemID == 21928 then sample = row end -- the Winterspring Blood Sample
    if row:IsShown() and row.itemID == 21937 then farms = row end  -- Scorched Ectoplasm
  end
  H.truthy(sample.c[1]:GetText():find("turned in", 1, true))
  H.eq(sample.c[2]:GetText() .. sample.c[3]:GetText() .. sample.c[4]:GetText(), "", "no prices for what is done")
  H.eq(farms.c[2]:GetText(), "", "a farm item has no AH price to show")
  H.truthy(farms.c[4]:GetText():find("farm", 1, true))
end)

test("the Quests tab opens at the stage you are on, and a refresh while you read does not move it", function()
  local probe = Boot.boot({})
  local done = {}
  for s = 1, 2 do
    for _, q in ipairs(probe.Data.stages[s].quests) do
      for _, id in ipairs(probe:QuestIDs(q, s, "DRUID", "A")) do done[id] = true end
    end
  end
  local T05, env = open({ done = done })
  H.eq(T05.UI.scroll:GetVerticalScroll(), 0, "the overview starts at the top")
  goTab(T05, "quests")
  local at = T05.UI.scroll:GetVerticalScroll()
  H.truthy(at > 0, "stages 1 and 2 are done, so it scrolled past them")
  H.truthy(Stub.rect(T05.UI.rows[1]) and true, "rows exist")
  Stub.fire(T05.UI.scroll, "OnMouseWheel", -1)
  local moved = T05.UI.scroll:GetVerticalScroll()
  T05.UI:Refresh()
  H.eq(T05.UI.scroll:GetVerticalScroll(), moved, "a refresh leaves where you are reading alone")
  goTab(T05, "shopping")
  H.eq(T05.UI.scroll:GetVerticalScroll(), 0, "other tabs start at the top")
end)

test("the pooled rows keep their alignment and colors after the font is set on them again", function()
  local T05, env = open()
  for _, key in ipairs({ "quests", "shopping", "quests" }) do   -- twice, so rows are reused
    env.T05CalcDB.tab = key
    T05.UI:Refresh()
    for _, row in ipairs(T05.UI.rows) do
      if row:IsShown() then
        H.eq(row.name.__justifyH, "LEFT", "a name is left-aligned")
        for k = 1, 4 do H.eq(row.c[k].__justifyH, "RIGHT", "figures are right-aligned (column " .. k .. ")") end
        H.truthy(row.name.__textColor and row.name.__textColor[1] > 0.8, "a name is the text color, not whatever the font object had")
      end
    end
  end
end)

test("no global is created by building and using every part of the window", function()
  local T05, env = open()
  for _, class in ipairs(T05.Data.classOrder) do
    T05.viewClass = class
    for _, key in ipairs({ "overview", "quests", "shopping" }) do
      env.T05CalcDB.tab = key
      T05.UI:Refresh()
    end
  end
  for _, toggle in ipairs(T05.UI.toggles) do toggle:Click() end
  env.SlashCmdList.T05CALC("total"); env.SlashCmdList.T05CALC("list"); env.SlashCmdList.T05CALC("price")
  env.SlashCmdList.T05CALC("scale 0.9"); env.SlashCmdList.T05CALC("faction horde")
  H.eq(table.concat(Boot.leaks(env), ", "), "", "globals made by accident")
end)

test("Argent Dawn is shown, because it decides what the Hallowed Brazier costs", function()
  local T05, env = open({ standing = 6 })
  local text = visibleText(env)
  H.truthy(text:find("Argent Dawn  ·  Honored", 1, true), text)
  H.truthy(text:find("The Hallowed Brazier costs", 1, true))
  T05, env = open({ standing = 4 })
  text = visibleText(env)
  H.truthy(text:find("Argent Dawn  ·  Neutral", 1, true), text)
  H.truthy(text:find("Honored is needed to buy the Hallowed Brazier", 1, true))
end)

test("TradeSkillMaster alone is a price source, and the badge names it", function()
  local probe = Boot.boot({})
  local head = probe.Data.sets.DRUID.HEAD[1]
  local T05, env = open({ noAuctionator = true, prices = {}, tsm = { [head] = 250 * G }, bind = { [head] = 2 } })
  H.truthy(T05.UI.badge.text:GetText():find("TradeSkillMaster", 1, true), T05.UI.badge.text:GetText())
  local boe
  for _, tile in ipairs(T05.UI.ov.tiles) do if tile.itemID == head then boe = tile end end
  H.truthy(boe.price:GetText():find("250", 1, true), boe.price:GetText())
end)

test("the first time the window opens, before the game has loaded any item, every tab still builds", function()
  local T05, env = open({ uncached = true })
  for _, class in ipairs(T05.Data.classOrder) do
    T05.viewClass = class
    for _, key in ipairs({ "overview", "quests", "shopping" }) do
      env.T05CalcDB.tab = key
      T05.UI:Refresh()
    end
  end
  env.T05CalcDB.tab = "overview"
  T05.viewClass = "DRUID"
  T05.UI:Refresh()
  H.truthy(visibleText(env):find("Item %d+"), "names fall back to the item's number until the game has them")
  local tile = T05.UI.ov.tiles[7]
  H.falsy(tile.price:GetText():find("BoE", 1, true), "no bind type is known, so nothing is called Bind on Equip")
end)

test("on Classic the fourth switch fits, and nothing sticks out of the window", function()
  local T05, env = open({ forever = false })
  H.eq(#T05.UI.toggles, 4, "the Duke switch is there")
  for _, t in ipairs(T05.UI.toggles) do
    H.falsy(Stub.overlaps(t, T05.UI.stamp), "a switch runs into the version")
  end
  local wl, _, ww = Stub.rect(T05.UI.frame)
  for _, o in ipairs(env.__all) do
    if (o.__kind == "FontString" or o.__kind == "Texture") and Stub.visible(o) then
      local l, _, w = Stub.rect(o)
      H.truthy(l >= wl - 0.5 and l + w <= wl + ww + 0.5, "outside the window: " .. tostring(o.__text or o.__texture))
    end
  end
  env.T05CalcDB.duke = true
  T05.UI:Refresh()
  H.truthy(visibleText(env):find("Cenarion Circle", 1, true), "the Duke option shows the reputation it needs")
end)

local function near(c, want) return math.abs(c[1] - want[1]) < 0.01 and math.abs(c[2] - want[2]) < 0.01 and math.abs(c[3] - want[3]) < 0.01 end

test("the badge says how old the scan is, and is amber while something still has no price", function()
  local T05 = open({ age = 2 })                    -- most T0 pieces are unpriced here
  H.truthy(T05.UI.badge.text:GetText():find("scan 2 days old", 1, true), T05.UI.badge.text:GetText())
  H.truthy(near(T05.UI.badge.dot.__color, T05.Kit.C.amber), "amber")
end)

test("the badge is green when everything still needed has a price and the scan is fresh", function()
  local probe = Boot.boot({})
  local prices, bind = allAhPrices(probe, 1000), {}
  for _, slot in ipairs(probe.Data.slotOrder) do
    local id = probe.Data.sets.DRUID[slot][1]
    prices[id], bind[id] = 100 * G, 2
  end
  local T05 = open({ age = 0, prices = prices, bind = bind })
  H.truthy(T05.UI.badge.text:GetText():find("%d+ of %d+ priced"), T05.UI.badge.text:GetText())
  H.truthy(near(T05.UI.badge.dot.__color, T05.Kit.C.green), "green: " .. T05.UI.badge.text:GetText())
  T05 = open({ age = 9, prices = prices, bind = bind })
  H.truthy(near(T05.UI.badge.dot.__color, T05.Kit.C.amber), "amber again once the scan is old")
end)

test("/t05 scale changes the window's scale", function()
  local T05, env = open()
  env.SlashCmdList.T05CALC("scale 0.8")
  H.eq(T05.UI.frame:GetScale(), 0.8)
  env.SlashCmdList.T05CALC("scale 3")
  H.eq(T05.UI.frame:GetScale(), 0.8, "out of range is refused")
end)

test("an open tooltip is redone when the window refreshes, with the new numbers", function()
  local T05, env, _, _, head = open()
  local tile
  for _, t in ipairs(T05.UI.ov.tiles) do if t.itemID == head then tile = t end end
  Stub.fire(tile, "OnEnter")
  H.truthy(Stub.tooltipText(env.GameTooltip):find("Counted in the total", 1, true))
  env.T05CalcDB.buyT0 = false
  T05.UI:Refresh()
  H.truthy(env.GameTooltip:IsShown(), "still showing")
  H.truthy(Stub.tooltipText(env.GameTooltip):find("Not counted in the total", 1, true), Stub.tooltipText(env.GameTooltip))
end)

test("a scrollbar drag ends when the mouse button is up, even if the release was never seen", function()
  local T05, env = open()
  env.T05CalcDB.tab = "shopping"
  T05.UI:Refresh()
  local thumb = T05.UI.scroll.thumb
  Stub.fire(thumb, "OnMouseDown", "LeftButton")
  H.truthy(thumb:GetScript("OnUpdate"), "dragging")
  env.IsMouseButtonDown = function() return false end
  Stub.fire(thumb, "OnUpdate", 0.016)
  H.falsy(thumb:GetScript("OnUpdate"), "the button is up: the drag is over")
end)

test("the notes under the T0 pieces make the overview as tall as they need", function()
  local T05, env = open({ noAuctionator = true, prices = {} })   -- the longest notices: no source, and T0 pieces unpriced
  local notes = T05.UI.ov.notes
  H.truthy(notes:GetStringHeight() > 0)
  local _, top = Stub.rect(notes)
  local _, ctop = Stub.rect(T05.UI.scroll.content)
  H.truthy(T05.UI.scroll.contentHeight >= (top - ctop) + notes:GetStringHeight(), "the content reaches the end of the notes")
end)

test("/t05 price also reports the T0 pieces for a player with only Auction House To Go's prices", function()
  local probe = Boot.boot({})
  local head = probe.Data.sets.DRUID.HEAD[1]
  local ahtg = { export = { today = 5000, generatedAt = 1577836800 + 5000 * 86400, market = { [tostring(head)] = "300000|5000,290000,310000,2" } } }
  local T05, env, _, chat = open({ noAuctionator = true, prices = {}, ahtg = ahtg, bind = { [head] = 2 } })
  env.SlashCmdList.T05CALC("price")
  local out = table.concat(chat, "\n")
  H.truthy(out:find("of the T0 pieces for", 1, true), out)
  H.truthy(out:find("1/", 1, true), "the helm is priced: " .. out)
end)

---------------------------------------------------------------------------
-- Turned-in quests are checked off and minimized
---------------------------------------------------------------------------
local function shownRow(T05, match)
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() and match(row) then return row end
  end
end

local function named(text) return function(row) return row.name:GetText():find(text, 1, true) end end
local function forItem(id) return function(row) return row.itemID == id end end

local function questsTab(T05, env)
  env.T05CalcDB.tab = "quests"
  T05.UI:Refresh()
end

test("a turned-in quest is checked off and minimized: what it asked for is hidden until you open it", function()
  local T05, env = open({ done = { [8921] = true } })   -- The Ectoplasmic Distiller, and so the quest before it
  questsTab(T05, env)
  local row = shownRow(T05, named("The Ectoplasmic Distiller"))
  H.truthy(row, "the quest is still listed")
  H.truthy(row.c[4]:GetText():find("show", 1, true), "and says it can be opened: " .. row.c[4]:GetText())
  H.falsy(nil ~= shownRow(T05, forItem(16006)), "the converter it asked for is hidden")
  H.truthy(shownRow(T05, forItem(21937)), "while the next quest, not turned in, shows what it asks for")
  row:Click()
  H.truthy(shownRow(T05, forItem(16006)), "opened by a click")
  H.truthy(shownRow(T05, named("The Ectoplasmic Distiller")).c[4]:GetText():find("hide", 1, true))
  shownRow(T05, named("The Ectoplasmic Distiller")):Click()
  H.falsy(nil ~= shownRow(T05, forItem(16006)), "closed by another")
end)

test("a stage that is all turned in is minimized to its header, and opens on a click", function()
  local probe = Boot.boot({})
  local first = probe.Data.sets.DRUID.quests[1]
  local T05, env = open({ done = { [first.A] = true, [first.H] = true } })
  questsTab(T05, env)
  H.falsy(nil ~= shownRow(T05, named("An Earnest Proposition")), "stage 1's quest is out of the list")
  local header = shownRow(T05, named("Stage 1"))
  H.truthy(header.c[3]:GetText():find("show", 1, true), header.c[3]:GetText())
  H.truthy(shownRow(T05, named("Stage 2")), "the next stage is there")
  header:Click()
  local quest = shownRow(T05, named("An Earnest Proposition"))
  H.truthy(quest, "opened by a click on the stage")
  H.falsy(nil ~= shownRow(T05, forItem(21928)), "the quest itself is still minimized")
  quest:Click()
  H.truthy(shownRow(T05, forItem(21928)), "and opens on its own click")
  shownRow(T05, named("Stage 1")):Click()
  H.falsy(nil ~= shownRow(T05, named("An Earnest Proposition")), "the stage closes again")
end)

test("what you opened stays open when the window refreshes", function()
  local T05, env = open({ done = { [8921] = true } })
  questsTab(T05, env)
  shownRow(T05, named("The Ectoplasmic Distiller")):Click()
  T05.UI:Refresh()
  T05.UI:Refresh()
  H.truthy(shownRow(T05, forItem(16006)), "still open")
end)

test("when planning another class nothing is minimized, because none of it is yours", function()
  local T05, env = open({ done = { [8921] = true } })
  T05.viewClass = "MAGE"
  questsTab(T05, env)
  H.truthy(shownRow(T05, forItem(16006)), "the Distiller's items are all there")
  H.truthy(shownRow(T05, named("An Earnest Proposition")), "and so is stage 1")
end)

test("/t05 quests lists every quest with what the game says, and flags the ones only the chain implies", function()
  local probe = Boot.boot({})
  local first = probe.Data.sets.DRUID.quests[1]
  local T05, env, _, chat = open({ done = { [first.A] = true, [8921] = true } })
  env.SlashCmdList.T05CALC("quests")
  local out = table.concat(chat, "\n")
  H.truthy(out:find("[x] An Earnest Proposition", 1, true), out)
  H.truthy(out:find("[x] The Ectoplasmic Distiller", 1, true))
  H.truthy(out:find("[x] A Supernatural Device", 1, true), "implied by the quest after it")
  H.truthy(out:find("the chain says so", 1, true), "and said to be implied")
  H.truthy(out:find("[ ] Hunting for Ectoplasm", 1, true), "a quest not done")
  T05.viewClass = "MAGE"
  for i = #chat, 1, -1 do chat[i] = nil end
  env.SlashCmdList.T05CALC("quests")
  H.truthy(table.concat(chat, "\n"):find("your own class", 1, true), "it only reads your own character")
end)
