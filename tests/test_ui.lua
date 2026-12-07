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

-- whether a widget is part of the window (the minimap button, for one, is not: it lives on the minimap)
local function inWindow(win, o)
  while o do
    if o == win then return true end
    o = o.__parent
  end
  return false
end

local function goTab(T05, key)
  T05.UI.tabButtons[key]:Click()
end

local function plainText(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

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
  local figure = T05.UI.ov.heroValue:GetText()
  H.truthy(figure:find("g", 1, true), "the figure is in gold")
  H.falsy(figure:find("|T", 1, true), "no coin picture: it is a small texture, and blown up to this size it blurs and outgrows the digits")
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
  H.eq(bop, "Drakkisath · UBRS", "a piece nobody sells says where it drops")
  H.falsy(bop:find("%dg"), "no price on a piece nobody can sell")
  Stub.fire(bopTile, "OnEnter")
  local text = Stub.tooltipText(env.GameTooltip)
  H.truthy(text:find("Bind on Pickup", 1, true), text)
  H.truthy(text:find("Drops from General Drakkisath in Upper Blackrock Spire", 1, true), text)
end)

test("every Bind on Pickup piece's card names its dungeon and fits on the card, and a piece you own does not", function()
  local probe = Boot.boot({})
  local D = probe.Data
  local binds = {}
  for _, slot in ipairs(D.slotOrder) do binds[D.sets.DRUID[slot][1]] = 1 end
  local T05, env = open({ bind = binds })
  local shown = {}
  for _, tile in ipairs(T05.UI.ov.tiles) do
    local src = D.t0Source[tile.slotKey]
    local text = plainText(tile.price:GetText())
    H.eq(text, src.short, tile.slotKey .. " says where it drops")
    H.truthy(tile.price:GetStringWidth() <= tile.price:GetWidth() + 0.5, "'" .. text .. "' fits the card")
    shown[#shown + 1] = text
  end
  H.eq(#shown, 8)
  -- the Bracers are in the bag: nothing to look for
  local T052 = open({ bind = binds, owned = { [D.sets.DRUID.WRIST[1]] = 1 } })
  for _, tile in ipairs(T052.UI.ov.tiles) do
    if tile.slotKey == "WRIST" then H.truthy(plainText(tile.price:GetText()):find("You have it", 1, true), tile.price:GetText()) end
  end
end)

test("a Bind on Equip piece nobody listed shows its dungeon in the tooltip, and a piece the game has not described yet follows the guide", function()
  local probe = Boot.boot({})
  local D = probe.Data
  local belt = D.sets.DRUID.WAIST[1]
  local T05, env = open({ prices = {}, bind = { [belt] = 2 } })
  for _, tile in ipairs(T05.UI.ov.tiles) do
    if tile.itemID == belt then
      Stub.fire(tile, "OnEnter")
      H.truthy(Stub.tooltipText(env.GameTooltip):find("Drops from trash mobs in Lower Blackrock Spire and Stratholme", 1, true), Stub.tooltipText(env.GameTooltip))
    end
  end
  -- no bind information at all: the helm is a Bind on Pickup piece according to the guide, so the card says where it drops
  local T052 = open({ prices = {}, bind = {} })
  for _, tile in ipairs(T052.UI.ov.tiles) do
    if tile.slotKey == "HEAD" then H.eq(plainText(tile.price:GetText()), "Gandling · Scholo") end
  end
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
      if (o.__kind == "FontString" or o.__kind == "Texture") and Stub.visible(o) and inWindow(win, o) then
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
  -- the stage you are on starts just under the column headings, not behind them
  local _, hy, _, hh = Stub.rect(T05.UI.head)
  local stage3
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() and plainText(row.name:GetText()):find("Stage 3", 1, true) == 1 then stage3 = row end
  end
  local _, top = Stub.rect(stage3)
  H.truthy(top >= hy + hh - 0.5, "the stage's header is below the headings (" .. top .. " vs " .. hy + hh .. ")")
  H.truthy(top < hy + hh + 40, "and close under them, not scrolled further than it needs")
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
        local c, ink = row.name.__textColor, T05.Kit.C
        H.truthy(c and (c[1] == ink.text[1] or c[1] == ink.muted[1]), "a name is the text color, not whatever the font object had")
        H.eq(row.npc.__justifyH, "LEFT", "the given-by column is left-aligned")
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
    if (o.__kind == "FontString" or o.__kind == "Texture") and Stub.visible(o) and inWindow(T05.UI.frame, o) then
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

---------------------------------------------------------------------------
-- Quest markers, as the game draws them: ! to pick up, ? to hand in
---------------------------------------------------------------------------
local function color(fs) return fs.__textColor end
local function isGold(c) return c and c[1] > 0.9 and c[2] > 0.7 and c[3] < 0.5 end
local function isGrey(c) return c and math.abs(c[1] - c[3]) < 0.2 and c[1] < 0.75 end

test("the first quest you can take shows a gold !, and a gold ? once it is ready to hand in", function()
  local T05, env = open()
  questsTab(T05, env)
  local row = shownRow(T05, named("An Earnest Proposition"))
  H.truthy(row.glyph:IsShown(), "a marker")
  H.eq(row.glyph:GetText(), "!")
  H.truthy(isGold(color(row.glyph)), "gold")
  local second = shownRow(T05, named("A Supernatural Device"))
  H.falsy(second.glyph:IsShown(), "only the first gets the !")
  H.truthy(second.dot:IsShown(), "the others stay a dot")

  local first = T05.Data.sets.DRUID.quests[1]
  T05, env = open({ log = { [first.A] = "ready" } })
  questsTab(T05, env)
  row = shownRow(T05, named("An Earnest Proposition"))
  H.eq(row.glyph:GetText(), "?")
  H.truthy(isGold(color(row.glyph)), "ready to hand in: gold")
end)

test("a quest you have taken but not finished shows a grey ?, and takes the ! away from the next", function()
  local first = Boot.boot({}).Data.sets.DRUID.quests[1]
  local T05, env = open({ log = { [first.A] = "active" } })
  questsTab(T05, env)
  local row = shownRow(T05, named("An Earnest Proposition"))
  H.eq(row.glyph:GetText(), "?")
  H.truthy(isGrey(color(row.glyph)), "in progress: grey")
  H.falsy(shownRow(T05, named("A Supernatural Device")).glyph:IsShown(), "nothing else is offered yet")
end)

test("a quest further on that you have already taken shows its own marker", function()
  local T05, env = open({ log = { [8921] = "ready" } })      -- The Ectoplasmic Distiller, while stage 1 is not done
  questsTab(T05, env)
  H.eq(shownRow(T05, named("An Earnest Proposition")).glyph:GetText(), "!", "the first quest is still offered")
  local distiller = shownRow(T05, named("The Ectoplasmic Distiller"))
  H.eq(distiller.glyph:GetText(), "?")
  H.truthy(isGold(color(distiller.glyph)))
end)

test("a turned-in quest is checked off, with no ! or ?", function()
  local first = Boot.boot({}).Data.sets.DRUID.quests[1]
  local T05, env = open({ done = { [first.A] = true, [first.H] = true } })
  questsTab(T05, env)
  shownRow(T05, named("Stage 1")):Click()
  local row = shownRow(T05, named("An Earnest Proposition"))
  H.truthy(row.state:IsShown(), "the check mark")
  H.falsy(row.glyph:IsShown(), "no marker")
end)

test("the next step on the Overview wears the same marker", function()
  local T05 = open()
  H.truthy(T05.UI.ov.next.title:GetText():find("^|c%x%x%x%x%x%x%x%x! "), T05.UI.ov.next.title:GetText())
  local first = T05.Data.sets.DRUID.quests[1]
  T05 = open({ log = { [first.A] = "ready" } })
  H.truthy(T05.UI.ov.next.title:GetText():find("^|c%x%x%x%x%x%x%x%x%? "), T05.UI.ov.next.title:GetText())
  H.truthy(T05.UI.ov.next.kicker:GetText():find("ready to turn in", 1, true), T05.UI.ov.next.kicker:GetText())
end)

---------------------------------------------------------------------------
-- The way button
---------------------------------------------------------------------------
test("a quest row has a way button that points TomTom at the quest's NPC", function()
  local sent = {}
  local T05, env = open({ tomtom = sent })
  questsTab(T05, env)
  local row = shownRow(T05, named("An Earnest Proposition"))
  H.truthy(row.way:IsShown(), "the button")
  row.way:Click()
  H.eq(sent, { "Ironforge 44, 51 Deliana" })
  local mux = shownRow(T05, named("A Supernatural Device"))
  mux.way:Click()
  H.eq(sent[2], "Tanaris 50, 27 Mux Manascrambler")
  T05.viewFaction = "H"
  questsTab(T05, env)
  shownRow(T05, named("An Earnest Proposition")).way:Click()
  H.eq(sent[3], "Orgrimmar 38, 36 Mokvar", "the Horde's NPC when the Horde is on show")
end)

test("hovering the way button says where it points", function()
  local T05, env = open({ tomtom = {} })
  questsTab(T05, env)
  local row = shownRow(T05, named("An Earnest Proposition"))
  Stub.fire(row.way, "OnEnter")
  local text = Stub.tooltipText(env.GameTooltip)
  H.truthy(text:find("Deliana", 1, true) and text:find("Ironforge 44, 51", 1, true), text)
end)

test("an NPC inside a dungeon gets a button too, that says where he is instead of pointing", function()
  local sent, chat = {}, nil
  local T05, env, _, c = open({ tomtom = sent })
  questsTab(T05, env)
  local row = shownRow(T05, named("Anthion's Old Friend"))      -- Falrin Treeshaper's quest
  H.truthy(row.way:IsShown())
  Stub.fire(row.way, "OnEnter")
  H.truthy(Stub.tooltipText(env.GameTooltip):find("inside Dire Maul", 1, true), Stub.tooltipText(env.GameTooltip))
  row.way:Click()
  H.eq(#sent, 0, "TomTom was not asked for a point that does not exist")
  H.truthy(table.concat(c, "\n"):find("Falrin Treeshaper", 1, true), "the chat says where he is")
end)

test("a turned-in quest has no way button, but one you are planning does", function()
  local first = Boot.boot({}).Data.sets.DRUID.quests[1]
  local T05, env = open({ done = { [first.A] = true, [first.H] = true } })
  questsTab(T05, env)
  shownRow(T05, named("Stage 1")):Click()
  H.falsy(shownRow(T05, named("An Earnest Proposition")).way:IsShown(), "it is done: nobody needs to go there")
  T05.viewClass = "MAGE"
  questsTab(T05, env)
  H.truthy(shownRow(T05, named("An Earnest Proposition")).way:IsShown(), "planning shows every quest's NPC")
end)

test("the Overview's next step has the same button", function()
  local sent = {}
  local T05 = open({ tomtom = sent })
  local way = T05.UI.ov.next.way
  H.truthy(way:IsShown())
  way:Click()
  H.eq(sent, { "Ironforge 44, 51 Deliana" })
end)

test("the way button never runs into a row's figures", function()
  local T05, env = open({ tomtom = {} })
  for _, key in ipairs({ "quests" }) do
    env.T05CalcDB.tab = key
    T05.UI:Refresh()
    local bad = {}
    for _, row in ipairs(T05.UI.rows) do
      if row:IsShown() and row.way:IsShown() then
        local wl, _, ww = Stub.rect(row.way)
        for k = 1, 4 do
          local c = row.c[k]
          if c:GetText() ~= "" then
            local cl, _, cw = Stub.rect(c)
            if wl + ww > cl + cw - c:GetStringWidth() + 0.5 then bad[#bad + 1] = row.name:GetText():sub(1, 40) end
          end
        end
        local rl, _, rw = Stub.rect(row)
        if wl < rl or wl + ww > rl + rw then bad[#bad + 1] = "outside its row: " .. row.name:GetText():sub(1, 40) end
      end
    end
    H.eq(table.concat(bad, "\n"), "", "buttons that collide")
  end
end)

---------------------------------------------------------------------------
-- Shopping list: search the auction house for all of it, or save it as an Auctionator list
---------------------------------------------------------------------------
local function shoppingTab(T05, env)
  env.T05CalcDB.tab = "shopping"
  T05.UI:Refresh()
end

local function plain(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

test("the Shopping list tab has a search button and a save button, and the other tabs do not", function()
  local atr = {}
  local T05, env = open({ atr = atr, ahOpen = true })
  H.falsy(Stub.visible(T05.UI.shopButtons.search), "not on the overview")
  shoppingTab(T05, env)
  local terms = T05:ShoppingTerms(T05.UI.report)
  H.truthy(#terms > 5, "there is a list to search for")
  H.truthy(Stub.visible(T05.UI.shopButtons.search) and Stub.visible(T05.UI.shopButtons.save))
  H.truthy(plain(T05.UI.shopButtons.search.label:GetText()):find("(" .. #terms .. ")", 1, true), T05.UI.shopButtons.search.label:GetText())
  questsTab(T05, env)
  H.falsy(Stub.visible(T05.UI.shopButtons.search), "not on the quests tab")
  H.falsy(Stub.visible(T05.UI.shopButtons.save), "and no save button either")
  goTab(T05, "sets")
  H.falsy(Stub.visible(T05.UI.shopButtons.search) or Stub.visible(T05.UI.shopButtons.save), "nor on the sets tab")
end)

test("with the auction house open, one click searches for all of it at once", function()
  local atr = {}
  local T05, env = open({ atr = atr, ahOpen = true })
  shoppingTab(T05, env)
  T05.UI.shopButtons.search:Click()
  H.eq(#atr.searches, 1, "a single search")
  H.eq(atr.searches[1].caller, "T05Calc")
  H.eq(#atr.searches[1].terms, #T05:ShoppingTerms(T05.UI.report), "everything on the list")
  H.truthy(atr.searches[1].terms[1].isExact and atr.searches[1].terms[1].quantity >= 1)
end)

test("with the auction house closed the search button says so, and sends nothing", function()
  local atr = {}
  local T05, env, _, chat = open({ atr = atr })
  shoppingTab(T05, env)
  T05.UI.shopButtons.search:Click()
  H.eq(#atr.searches, 0)
  H.truthy(table.concat(chat, "\n"):find("Open the auction house", 1, true), table.concat(chat, "\n"))
  Stub.fire(T05.UI.shopButtons.search, "OnEnter")
  H.truthy(Stub.tooltipText(env.GameTooltip):find("Open the auction house", 1, true), Stub.tooltipText(env.GameTooltip))
end)

test("the search button looks ready only when it can work", function()
  local function gold(b) local c = b.label.__textColor return c[1] > 0.9 and c[2] > 0.7 and c[3] < 0.5 end
  local T05, env = open({ atr = {}, ahOpen = true })
  shoppingTab(T05, env)
  H.truthy(gold(T05.UI.shopButtons.search), "ready: gold")
  H.truthy(gold(T05.UI.shopButtons.save))
  T05, env = open({ atr = {} })
  shoppingTab(T05, env)
  H.falsy(gold(T05.UI.shopButtons.search), "the auction house is shut: dim")
  H.truthy(gold(T05.UI.shopButtons.save), "saving needs no auction house")
  T05, env = open({ noAuctionator = true, prices = {} })
  shoppingTab(T05, env)
  H.falsy(gold(T05.UI.shopButtons.search), "no Auctionator: dim")
  H.falsy(gold(T05.UI.shopButtons.save))
end)

test("the save button makes an Auctionator list for each stage, wherever you are", function()
  local atr = {}
  local T05, env = open({ atr = atr })
  shoppingTab(T05, env)
  T05.UI.shopButtons.save:Click()
  H.eq(#atr.lists, #T05.Data.stages)
  local items = 0
  for _, l in ipairs(atr.lists) do
    H.truthy(l.name:find("^T0%.5 Calc %- Stage %d"), l.name)
    items = items + #l.strings
  end
  H.truthy(items >= #T05:ShoppingTerms(T05.UI.report), "everything on the list is on one of them")
  Stub.fire(T05.UI.shopButtons.save, "OnEnter")
  H.truthy(Stub.tooltipText(env.GameTooltip):find("each stage", 1, true), Stub.tooltipText(env.GameTooltip))
end)

test("without Auctionator the buttons explain what they need instead of failing", function()
  local T05, env, _, chat = open({ noAuctionator = true, prices = {} })
  shoppingTab(T05, env)
  T05.UI.shopButtons.search:Click()
  T05.UI.shopButtons.save:Click()
  H.truthy(table.concat(chat, "\n"):find("Auctionator", 1, true), table.concat(chat, "\n"))
end)

test("the two buttons sit inside the window, above the first row, and do not touch each other", function()
  local T05, env = open({ atr = {}, ahOpen = true })
  shoppingTab(T05, env)
  local a, b = T05.UI.shopButtons.search, T05.UI.shopButtons.save
  H.truthy(inWindow(T05.UI.frame, a) and Stub.within(a, T05.UI.frame), "the search button is in the window")
  H.truthy(Stub.within(b, T05.UI.frame), "the save button is in the window")
  H.falsy(Stub.overlaps(a, b), "not on top of each other")
  local ab = select(2, Stub.rect(a)) + select(4, Stub.rect(a))
  local firstRowTop
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() and row.name:GetText() ~= "" then firstRowTop = select(2, Stub.rect(row)); break end
  end
  H.truthy(ab <= firstRowTop + 0.5, "the buttons end before the list's first line")
  local _, hy, _, hh = Stub.rect(T05.UI.head)
  H.truthy(select(2, Stub.rect(a)) >= hy + hh - 0.5, "the buttons start under the column headings, not behind them")
end)

---------------------------------------------------------------------------
-- Columns that line up, headings that stay, and a total at the foot of each section
---------------------------------------------------------------------------
test("on the Quests tab the given-by column and the way buttons start at the same place on every quest row", function()
  local T05, env = open({ tomtom = {} })
  questsTab(T05, env)
  local npcLeft, wayLeft, quests = {}, {}, 0
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() and row.npc:GetText() ~= "" then
      quests = quests + 1
      npcLeft[#npcLeft + 1] = Stub.rect(row.npc)
      if row.way:IsShown() then wayLeft[#wayLeft + 1] = Stub.rect(row.way) end
      local nl, _, nw = Stub.rect(row.name)
      H.truthy(nl + math.min(row.name:GetStringWidth(), nw) <= Stub.rect(row.npc) + 0.5, "the title ends before the NPC: " .. row.name:GetText())
      local _, _, cw = Stub.rect(row.npc)
      H.truthy(row.npc:GetStringWidth() <= cw + 0.5, "the NPC fits its column: " .. row.npc:GetText())
    end
  end
  H.truthy(quests >= 20, "the quests have a given-by column (" .. quests .. ")")
  for _, x in ipairs(npcLeft) do H.eq(x, npcLeft[1], "every NPC starts at the same x") end
  H.truthy(#wayLeft >= 20, "most quests have a way button")
  for _, x in ipairs(wayLeft) do H.eq(x, wayLeft[1], "every way button starts at the same x") end
  H.truthy(wayLeft[1] < npcLeft[1], "the buttons come before the NPCs, as the headings do")
end)

test("the given-by column never runs into the figures, and the button never into the NPC", function()
  local T05, env = open({ tomtom = {} })
  for _, faction in ipairs({ "A", "H" }) do
    T05.viewFaction = faction
    questsTab(T05, env)
    for _, row in ipairs(T05.UI.rows) do
      if row:IsShown() and row.npc:GetText() ~= "" then
        local nl, _, nw = Stub.rect(row.npc)
        local right = nl + math.min(row.npc:GetStringWidth(), nw)
        if row.way:IsShown() then
          local wl, _, ww = Stub.rect(row.way)
          H.truthy(wl + ww <= nl + 0.5, "the button ends before the NPC: " .. row.npc:GetText())
        end
        for k = 1, 4 do
          local c = row.c[k]
          if c:GetText() ~= "" then
            local cl, _, cw = Stub.rect(c)
            H.truthy(right <= cl + cw - c:GetStringWidth() + 0.5, "NPC before column " .. k .. ": " .. row.npc:GetText())
          end
        end
      end
    end
  end
end)

test("the column headings are on the list tabs only, and say what each column is", function()
  local T05, env = open()
  H.falsy(T05.UI.head:IsShown(), "not on the overview")
  for _, key in ipairs({ "quests", "shopping" }) do
    env.T05CalcDB.tab = key
    T05.UI:Refresh()
    local head = T05.UI.head
    H.truthy(head:IsShown(), key .. " has headings")
    local labels = {}
    for k = 1, 4 do labels[k] = head.c[k]:GetText() end
    H.eq(labels, { "Have", "AH price", "Craft", "Cost" })
    H.eq(head.way:GetText(), "Way")
    H.eq(head.npc:GetText(), key == "quests" and "Given by" or "")
    H.truthy(Stub.within(head, T05.UI.frame), "inside the window")
  end
  goTab(T05, "overview")
  H.falsy(T05.UI.head:IsShown(), "gone again on the overview")
end)

test("the headings cover the top of the scrolled area, stay put while the rows scroll, and no row starts under them", function()
  local T05, env = open()
  for _, key in ipairs({ "quests", "shopping" }) do
    env.T05CalcDB.tab = key
    T05.UI:Refresh()
    T05.UI.scroll:ScrollTo(0)
    local _, hy, _, hh = Stub.rect(T05.UI.head)
    local _, sy = Stub.rect(T05.UI.scroll)
    H.eq(hy, sy, "the headings start at the top of the scrolled area")
    for _, row in ipairs(T05.UI.rows) do
      if row:IsShown() then
        local _, ry = Stub.rect(row)
        H.truthy(ry >= hy + hh - 0.5, "at the top, no row is under the headings: " .. plainText(row.name:GetText()))
      end
    end
    T05.UI.scroll:ScrollTo(120)
    local _, hy2 = Stub.rect(T05.UI.head)
    H.eq(hy2, hy, "the headings do not scroll away")
  end
end)

test("a priced section of the shopping list ends in a Total bar, and its header carries no figure", function()
  local T05, env = open()
  shoppingTab(T05, env)
  local rows, i = {}, 0
  for _, row in ipairs(T05.UI.rows) do if row:IsShown() then rows[#rows + 1] = row end end
  local report = T05.UI.report
  local want = { ["Buy at the auction house"] = 0, ["T0 pieces to turn in"] = 0 }
  for _, e in ipairs(report.items) do if e.src == "ah" then want["Buy at the auction house"] = want["Buy at the auction house"] + (e.total or 0) end end
  for _, p in ipairs(report.t0) do want["T0 pieces to turn in"] = want["T0 pieces to turn in"] + (p.cost or 0) end
  local seen = {}
  for n, row in ipairs(rows) do
    local name = plainText(row.name:GetText())
    for title, sum in pairs(want) do
      if name:find(title, 1, true) == 1 then
        seen[title] = true
        H.eq(row.c[4]:GetText(), "", "the header of '" .. title .. "' has no total on it")
        local j = n + 1                       -- the bar closes the section: the next row that is not an item, piece or gap
        while rows[j] and rows[j].name:GetText() ~= "Total" and not plainText(rows[j].name:GetText()):find("^Buy ") and rows[j].itemID do j = j + 1 end
        H.eq(rows[j] and rows[j].name:GetText(), "Total", "a Total bar ends '" .. title .. "'")
        H.eq(plainText(rows[j].c[4]:GetText()), plainText(T05.Kit.money(sum)), "its total")
      end
    end
  end
  H.truthy(seen["Buy at the auction house"] and seen["T0 pieces to turn in"], "both sections are there")
end)

test("what you farm gets no Total bar, because it has no price", function()
  local T05, env = open()
  shoppingTab(T05, env)
  local inFarm, totals = false, 0
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() then
      local name = plainText(row.name:GetText())
      if name:find("Quest items and loot", 1, true) == 1 then inFarm = true end
      if inFarm and name == "Total" then totals = totals + 1 end
    end
  end
  H.eq(totals, 0)
end)

---------------------------------------------------------------------------
-- Farm items: buy/farm when the auction house lists them, and a way button for where to go
---------------------------------------------------------------------------
local CORE, ASH, ROD = 21938, 22338, 21939      -- Magma Core (a farm item with a place), Volcanic Ash (one without), Fel Elemental Rod (a vendor's)

local function farmOpen(extra, bind)
  local probe = Boot.boot({})
  local prices = allAhPrices(probe, 1000)
  for id, copper in pairs(extra or {}) do prices[id] = copper end
  local sent = {}
  local T05, env = open({ prices = prices, bind = bind or {}, tomtom = sent })
  return T05, env, sent
end

test("loot the auction house lists says buy/farm, with the AH's price; loot nobody lists says farm", function()
  local T05, env = farmOpen({ [CORE] = 5 * G }, { [CORE] = 2 })
  shoppingTab(T05, env)
  local core, ash = shownRow(T05, forItem(CORE)), shownRow(T05, forItem(ASH))
  H.eq(plainText(core.c[4]:GetText()), "buy/farm")
  H.eq(plainText(core.c[2]:GetText()), "5g", "what the AH asks")
  H.eq(plainText(ash.c[4]:GetText()), "farm")
  H.eq(ash.c[2]:GetText(), "")
  questsTab(T05, env)
  H.eq(plainText(shownRow(T05, forItem(CORE)).c[4]:GetText()), "buy/farm", "the Quests tab says the same")
  H.eq(plainText(shownRow(T05, forItem(ASH)).c[4]:GetText()), "farm")
end)

test("loot that binds when picked up is never called buy/farm, even if a price lingers in the database", function()
  local T05, env = farmOpen({ [CORE] = 5 * G }, { [CORE] = 1 })
  shoppingTab(T05, env)
  H.eq(plainText(shownRow(T05, forItem(CORE)).c[4]:GetText()), "farm")
end)

test("the farm row's tooltip says it can be bought, and that the price is not in the total", function()
  local T05, env = farmOpen({ [CORE] = 5 * G }, { [CORE] = 2 })
  shoppingTab(T05, env)
  local tip = table.concat(shownRow(T05, forItem(CORE)).tip, "\n")
  H.truthy(tip:find("buy it, or farm it", 1, true), tip)
  H.truthy(tip:find("Not counted", 1, true), tip)
end)

test("a farm item with a known place has a way button, that points TomTom there", function()
  local T05, env, sent = farmOpen()
  shoppingTab(T05, env)
  local core = shownRow(T05, forItem(CORE))
  H.truthy(core.way:IsShown(), "the button")
  core.way:Click()
  H.eq(sent[1], "Burning Steppes 35.7, 56.2 Magma Lord Bokk")
  H.falsy(shownRow(T05, forItem(ASH)).way:IsShown(), "no point to give for lava pools, so no button")
  local rod = shownRow(T05, forItem(ROD))
  H.truthy(rod.way:IsShown(), "a vendor's goods too")
  rod.way:Click()
  H.eq(sent[2], "Winterspring 58, 78 Vi'el")
  questsTab(T05, env)
  H.truthy(shownRow(T05, forItem(CORE)).way:IsShown(), "on the Quests tab as well")
end)

test("the way buttons of items sit in the same column as the quests'", function()
  local T05, env = farmOpen()
  questsTab(T05, env)
  local xs = {}
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() and row.way:IsShown() then xs[#xs + 1] = Stub.rect(row.way) end
  end
  H.truthy(#xs > 25, "quests and items have buttons (" .. #xs .. ")")
  for _, x in ipairs(xs) do H.eq(x, xs[1]) end
end)

test("an item you already have enough of has no way button, and the tooltip says where the spot comes from", function()
  local T05, env = farmOpen()
  T05.UI.frame:Hide()
  local T05b, envb = open({ owned = { [CORE] = 1 }, tomtom = {} })
  shoppingTab(T05b, envb)
  local row = shownRow(T05b, forItem(CORE))
  H.truthy(row, "the row is still there")
  H.falsy(row.way:IsShown(), "enough in the bags: nothing to go for")
  shoppingTab(T05, env)
  local tip = table.concat(shownRow(T05, forItem(CORE)).way.tip, "\n")
  H.truthy(tip:find("Magma Lord Bokk", 1, true), tip)
  local sentinel = shownRow(T05, forItem(21937))
  H.truthy(table.concat(sentinel.way.tip, "\n"):find("Wowhead", 1, true), "a spot among spawns says it comes from Wowhead's map")
end)

---------------------------------------------------------------------------
-- The Sets tab, and the specialization names that lead to it
---------------------------------------------------------------------------
local VERSIONS_OF = { DRUID = 4, PALADIN = 3, PRIEST = 2, SHAMAN = 3, WARRIOR = 2, HUNTER = 1, ROGUE = 1, MAGE = 1, WARLOCK = 1 }

local function setsTab(T05, env)
  env.T05CalcDB.tab = "sets"
  T05.UI:Refresh()
end

-- the shown rows that open a version: a bar on the left, and no item
local function sectionRows(T05)
  local out = {}
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() and row.bar:IsShown() and not row.itemID then out[#out + 1] = row end
  end
  return out
end

-- the item rows that follow a row, up to the next section
local function piecesAfter(T05, section)
  local out, on = {}, false
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() then
      if row == section then on = true
      elseif on and row.bar:IsShown() then break
      elseif on and row.itemID then out[#out + 1] = row end
    end
  end
  return out
end

test("there is a Sets tab", function()
  local T05 = open()
  H.truthy(T05.UI.tabButtons.sets, "a button")
  H.eq(T05.UI.tabButtons.sets.label:GetText(), "Sets")
  H.truthy(Stub.within(T05.UI.tabButtons.sets, T05.UI.frame), "inside the window")
  local badge = T05.UI.badge
  H.falsy(Stub.overlaps(T05.UI.tabButtons.sets, badge), "and clear of the price badge")
end)

test("the Sets tab has a section for every version of the class, each with its 8 pieces in order", function()
  local T05, env = open()
  local D = T05.Data
  for class, count in pairs(VERSIONS_OF) do
    T05.viewClass = class
    setsTab(T05, env)
    local sections = sectionRows(T05)
    H.eq(#sections, count, class .. " sections")
    for n, section in ipairs(sections) do
      local pieces = piecesAfter(T05, section)
      H.eq(#pieces, 8, class .. " version " .. n .. " pieces")
      for i, row in ipairs(pieces) do
        H.eq(row.itemID, D.versions[class][n][i][1], class .. " version " .. n .. ", slot " .. D.slotOrder[i])
      end
      local spec = D.versions[class][n].spec
      if spec then H.truthy(plainText(section.name:GetText()):find(spec, 1, true), "the section is named " .. spec) end
    end
  end
end)

test("the Sets tab says which pieces you have, and opens at the version you have most of", function()
  local probe = Boot.boot({})
  local D = probe.Data
  local mender = D.versions.DRUID[4]
  local T05, env = open({ owned = { [mender[1][1]] = 1, [mender[5][1]] = 1 } })
  goTab(T05, "sets")
  local sections = sectionRows(T05)
  local menderSection = sections[4]
  H.eq(plainText(menderSection.c[4]:GetText()), "2 of 8")
  H.eq(plainText(sections[1].c[4]:GetText()), "0 of 8")
  local have = 0
  for _, row in ipairs(piecesAfter(T05, menderSection)) do
    if plainText(row.c[1]:GetText()):find("have", 1, true) then have = have + 1 end
  end
  H.eq(have, 2, "two ticks")
  H.truthy(T05.UI.scroll:GetVerticalScroll() > 0, "scrolled down to the fourth version")
end)

test("another class's Sets show the pieces with no ticks, since none of it is yours", function()
  local T05, env = open()
  T05.viewClass = "MAGE"
  setsTab(T05, env)
  local sections = sectionRows(T05)
  H.eq(#sections, 1)
  H.eq(sections[1].c[4]:GetText(), "")
  for _, row in ipairs(piecesAfter(T05, sections[1])) do H.eq(row.c[1]:GetText(), "") end
end)

test("hovering a piece on the Sets tab shows the item itself, and what it replaces", function()
  local T05, env = open()
  setsTab(T05, env)
  local row = piecesAfter(T05, sectionRows(T05)[1])[1]
  Stub.fire(row, "OnEnter")
  H.eq(env.GameTooltip.__itemID, row.itemID)
  local text = Stub.tooltipText(env.GameTooltip)
  H.truthy(text:find("Replaces", 1, true) and text:find("stage 1", 1, true), text)
end)

test("the Sets columns are headed, and nothing on the tab runs into its figures", function()
  local T05, env = open()
  setsTab(T05, env)
  local labels = {}
  for k = 1, 4 do labels[k] = T05.UI.head.c[k]:GetText() end
  H.eq(labels, { "Have", "Slot", "Stage", "" })
  H.eq(T05.UI.head.name:GetText(), "Piece")
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() then
      local nl, _, nw = Stub.rect(row.name)
      for k = 1, 4 do
        local c = row.c[k]
        if c:GetText() ~= "" then
          local cl, _, cw = Stub.rect(c)
          H.truthy(nl + math.min(row.name:GetStringWidth(), nw) <= cl + cw - c:GetStringWidth() + 0.5, row.name:GetText())
        end
      end
    end
  end
end)

test("on Classic Era the Sets tab shows the Classic pieces as the one set there is", function()
  local T05, env = open({ forever = false })
  local D = T05.Data
  setsTab(T05, env)
  local sections = sectionRows(T05)
  H.eq(#sections, 1)
  local pieces = piecesAfter(T05, sections[1])
  H.eq(#pieces, 8)
  for i, row in ipairs(pieces) do H.eq(row.itemID, D.sets.DRUID[D.slotOrder[i]][2]) end
end)

test("the Quests tab shows each specialization as a button, in the order the game lists them", function()
  local T05, env = open()
  questsTab(T05, env)
  local note = shownRow(T05, named("Reward by specialization"))
  local labels = {}
  for _, chip in ipairs(note.chips) do if chip:IsShown() then labels[#labels + 1] = chip.label:GetText() end end
  H.eq(labels, { "Feline", "Astral", "Guardian", "Mender" })
  local previous
  for _, chip in ipairs(note.chips) do
    if chip:IsShown() then
      local l, _, w = Stub.rect(chip)
      if previous then H.truthy(l >= previous + 1, "the buttons do not overlap") end
      previous = l + w
      H.truthy(Stub.within(chip, note), "and stay on their row")
    end
  end
end)

test("hovering a specialization shows that version's pieces, with a tick on the ones you have", function()
  local probe = Boot.boot({})
  local mender = probe.Data.versions.DRUID[4]
  local T05, env = open({ owned = { [mender[1][1]] = 1 } })
  questsTab(T05, env)
  local note = shownRow(T05, named("Reward by specialization"))
  Stub.fire(note.chips[4], "OnEnter")
  local text = Stub.tooltipText(env.GameTooltip)
  H.truthy(text:find("Mender", 1, true) and text:find("Restoration", 1, true), text)
  for _, piece in ipairs(mender) do H.truthy(text:find(T05:ItemName(piece[1]), 1, true), "lists " .. piece[2]) end
  H.falsy(text:find(T05:ItemName(probe.Data.versions.DRUID[1][1][1]), 1, true), "and none of another version's")
  H.truthy(text:find("Sets tab", 1, true), "and says where to see more")
  local _, ticks = text:gsub("ReadyCheck%-Ready", "")
  H.eq(ticks, 1, "one tick: the one piece you have")
  local T05b, envb = open()
  questsTab(T05b, envb)
  Stub.fire(shownRow(T05b, named("Reward by specialization")).chips[4], "OnEnter")
  H.falsy(Stub.tooltipText(envb.GameTooltip):find("ReadyCheck%-Ready"), "no ticks when you have none of it")
end)

test("clicking a specialization opens the Sets tab at that version", function()
  local T05, env = open()
  questsTab(T05, env)
  local note = shownRow(T05, named("Reward by specialization"))
  note.chips[3]:Click()
  H.eq(env.T05CalcDB.tab, "sets")
  local sections = sectionRows(T05)
  H.truthy(plainText(sections[3].name:GetText()):find("Guardian", 1, true))
  H.truthy(T05.UI.scroll:GetVerticalScroll() > 0, "scrolled to it")
  -- it opened at the third version: the first one is above, out of sight
  local _, hy, _, hh = Stub.rect(T05.UI.head)
  local _, third = Stub.rect(sections[3])
  H.truthy(third >= hy + hh - 0.5 and third < hy + hh + 40, "the Guardian version starts right under the headings (" .. third .. " vs " .. hy + hh .. ")")
end)

test("a class with one version has no specialization buttons, and a class that chooses has them in every stage", function()
  local T05, env = open()
  T05.viewClass = "HUNTER"
  questsTab(T05, env)
  H.falsy(shownRow(T05, named("Reward by specialization")), "Hunter has nothing to choose")
  T05.viewClass = "PALADIN"
  questsTab(T05, env)
  local n = 0
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() and row.name:GetText():find("Reward by specialization", 1, true) then
      n = n + 1
      local labels = {}
      for _, chip in ipairs(row.chips) do if chip:IsShown() then labels[#labels + 1] = chip.label:GetText() end end
      H.eq(labels, { "Merciful", "Radiant", "Divine Will" })
    end
  end
  H.truthy(n >= 1, "the note is shown (" .. n .. ")")
end)

test("the specialization buttons go when a row is reused for something else", function()
  local T05, env = open()
  questsTab(T05, env)
  local note = shownRow(T05, named("Reward by specialization"))
  H.truthy(note.chips[1]:IsShown())
  goTab(T05, "shopping")
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() then
      for _, chip in ipairs(row.chips) do H.falsy(chip:IsShown(), "a leftover button on '" .. row.name:GetText() .. "'") end
    end
  end
end)

test("the Overview counts Forever's pieces as the pieces you have", function()
  local probe = Boot.boot({})
  local D = probe.Data
  local T05 = open({ owned = { [D.versions.DRUID[1][1][1]] = 1, [D.versions.DRUID[3][2][1]] = 1 } })
  H.truthy(T05.UI.ov.progress:GetText():find("2 of 8 T0.5 pieces", 1, true), T05.UI.ov.progress:GetText())
end)

---------------------------------------------------------------------------
-- What a reused row must not keep from the tab before, and the headings' wheel
---------------------------------------------------------------------------
test("a row reused on another tab keeps no way button, NPC or specialization button from the one before", function()
  local T05, env = open({ tomtom = {} })
  questsTab(T05, env)
  local sawWay, sawNpc, sawChip = false, false, false
  for _, row in ipairs(T05.UI.rows) do
    if row:IsShown() then
      sawWay = sawWay or row.way:IsShown()
      sawNpc = sawNpc or row.npc:GetText() ~= ""
      for _, chip in ipairs(row.chips) do sawChip = sawChip or chip:IsShown() end
    end
  end
  H.truthy(sawWay and sawNpc and sawChip, "the Quests tab has all three")
  for _, key in ipairs({ "sets", "shopping" }) do
    goTab(T05, key)
    for _, row in ipairs(T05.UI.rows) do
      if row:IsShown() then
        local isItem = row.itemID and plainText(row.name:GetText())
        H.eq(row.npc:GetText(), "", key .. ": no NPC left on '" .. plainText(row.name:GetText()) .. "'")
        for _, chip in ipairs(row.chips) do H.falsy(chip:IsShown(), key .. ": a specialization button left behind") end
        if key == "sets" then H.falsy(row.way:IsShown(), "sets: a way button left behind on '" .. plainText(row.name:GetText()) .. "'") end
      end
    end
  end
end)

test("the mouse wheel over the column headings scrolls the rows, as over the rows", function()
  local T05, env = open()
  goTab(T05, "quests")
  T05.UI.scroll:ScrollTo(0)
  Stub.fire(T05.UI.head, "OnMouseWheel", -1)
  H.truthy(T05.UI.scroll:GetVerticalScroll() > 0, "scrolled down")
  local down = T05.UI.scroll:GetVerticalScroll()
  Stub.fire(T05.UI.head, "OnMouseWheel", 1)
  H.truthy(T05.UI.scroll:GetVerticalScroll() < down, "and back up")
end)

test("a tooltip left open by a button that has gone with its rows is closed when the window refreshes", function()
  local T05, env = open({ tomtom = {} })
  questsTab(T05, env)
  local note = shownRow(T05, named("Reward by specialization"))
  Stub.fire(note.chips[1], "OnEnter")
  H.truthy(env.GameTooltip:IsShown(), "the specialization's tooltip is open")
  goTab(T05, "shopping")                    -- the button is not on this tab any more
  H.falsy(env.GameTooltip:IsShown(), "so its tooltip goes too")
end)

test("a version's piece shows the T0.5 mark on the Quests tab, and another class's Sets show no ticks even for what you own", function()
  local probe = Boot.boot({})
  local D = probe.Data
  local belt = D.versions.DRUID[1][2][1]                 -- Feline's belt: stage 2 is the belt and the gloves, so it is not done yet
  local T05, env = open({ owned = { [belt] = 1 } })
  questsTab(T05, env)
  local row = shownRow(T05, forItem(D.sets.DRUID.WAIST[1]))
  H.truthy(row, "the Tier 0 belt is listed under its quest")
  H.truthy(plainText(row.c[1]:GetText()):find("T0.5", 1, true), "it is already upgraded: " .. row.c[1]:GetText())
  -- planning a Mage while holding Mage pieces on a Druid: they are not the Mage's progress
  local mage = D.versions.MAGE[1][1][1]
  local T052, env2 = open({ owned = { [mage] = 1 } })
  T052.viewClass = "MAGE"
  env2.T05CalcDB.tab = "sets"
  T052.UI:Refresh()
  for _, row in ipairs(T052.UI.rows) do
    if row:IsShown() and row.itemID then H.eq(row.c[1]:GetText(), "", "no tick on a class you are only planning") end
  end
end)

---------------------------------------------------------------------------
-- The window's place and size: dragged partly off the screen, resized by its bottom right corner
---------------------------------------------------------------------------
local function near(a, b, what) H.truthy(math.abs(a - b) < 0.01, (what or "") .. " " .. a .. " is not " .. b) end

-- Drag the grip so the window's bottom right corner would be w wide and h tall on screen.
local function dragGrip(T05, env, w, h)
  local f, grip = T05.UI.frame, T05.UI.grip
  local s = f:GetScale()
  local left, top, right, bottom = f:GetLeft() * s, f:GetTop() * s, f:GetRight() * s, f:GetBottom() * s
  env.IsMouseButtonDown = function() return true end
  env.GetCursorPosition = function() return right, bottom end
  Stub.fire(grip, "OnMouseDown", "LeftButton")
  env.GetCursorPosition = function() return left + w, top - h end
  Stub.fire(grip, "OnUpdate", 0.016)
  return left, top
end

test("the window may be dragged partly off the screen", function()
  local T05 = open()
  H.falsy(T05.UI.frame:IsClampedToScreen())
end)

test("the resize grip sits in the window's bottom right corner", function()
  local T05 = open()
  local f, grip = T05.UI.frame, T05.UI.grip
  H.truthy(Stub.visible(grip) and Stub.within(grip, f))
  H.truthy(f:GetRight() - grip:GetRight() < 4 and grip:GetBottom() - f:GetBottom() < 4)
  H.falsy(Stub.overlaps(grip, T05.UI.stamp), "clear of the time stamp")
end)

test("dragging the corner resizes the window: the width scales it, the height shows more, the top left stays put", function()
  local T05, env = open()
  local f = T05.UI.frame
  local left, top = dragGrip(T05, env, 960, 960)          -- 800 wide at 1.2, and 800 tall inside
  near(f:GetScale(), 1.2, "scale")
  near(f:GetHeight(), 800, "height")
  local point, _, rel, x, y = f:GetPoint()
  H.eq(point, "TOPLEFT"); H.eq(rel, "BOTTOMLEFT")
  near(x * 1.2, left, "left"); near(y * 1.2, top, "top")
  Stub.fire(T05.UI.grip, "OnMouseUp", "LeftButton")
  H.falsy(T05.UI.grip:GetScript("OnUpdate"), "let go")
  near(env.T05CalcDB.scale, 1.2); near(env.T05CalcDB.height, 800)
  H.eq(env.T05CalcDB.pos[1], "TOPLEFT")
end)

test("the corner stops at the smallest and largest sizes, and a lost release still ends the drag", function()
  local T05, env = open()
  local f = T05.UI.frame
  dragGrip(T05, env, 5000, 5000)
  near(f:GetScale(), 1.5); near(f:GetHeight(), 1200)
  Stub.fire(T05.UI.grip, "OnMouseUp", "LeftButton")
  dragGrip(T05, env, 10, 10)
  near(f:GetScale(), 0.5); near(f:GetHeight(), 360)
  env.IsMouseButtonDown = function() return false end
  Stub.fire(T05.UI.grip, "OnUpdate", 0.016)
  H.falsy(T05.UI.grip:GetScript("OnUpdate"))
  near(env.T05CalcDB.height, 360)
  Stub.fire(T05.UI.grip, "OnMouseDown", "RightButton")
  H.falsy(T05.UI.grip:GetScript("OnUpdate"), "only the left button resizes")
end)

test("the size is remembered, and a bad saved height is ignored", function()
  local T05 = open({ saved = { scale = 0.8, height = 500 } })
  near(T05.UI.frame:GetScale(), 0.8); near(T05.UI.frame:GetHeight(), 500)
  near(open({ saved = { height = "tall" } }).UI.frame:GetHeight(), 700)
  near(open({ saved = { height = 5 } }).UI.frame:GetHeight(), 360)
end)

test("a short window keeps its header and footer, and making it taller never leaves the list scrolled past its end", function()
  local T05, env = open()
  goTab(T05, "shopping")
  local f, sf = T05.UI.frame, T05.UI.scroll
  Stub.resize(env, f, f:GetWidth(), 360)
  for _, t in ipairs(T05.UI.toggles) do H.truthy(Stub.within(t, f), "the switches stay in the window") end
  sf:ScrollTo(1e6)
  local before = sf:GetVerticalScroll()
  H.truthy(before > 0, "the list scrolls")
  Stub.resize(env, f, f:GetWidth(), 1000)
  H.truthy(sf:GetVerticalScroll() < before)
  H.truthy(sf:GetVerticalScroll() <= math.max(0, sf.contentHeight - sf:GetHeight()) + 0.01)
end)

test("/t05 reset puts the window back: middle of the screen, full size", function()
  local T05, env = open({ saved = { scale = 0.6, height = 400, pos = { "TOPLEFT", "BOTTOMLEFT", -600, 100 } } })
  env.SlashCmdList.T05CALC("reset")
  near(T05.UI.frame:GetScale(), 1); near(T05.UI.frame:GetHeight(), 700)
  H.eq(T05.UI.frame:GetPoint(), "CENTER")
  H.falsy(env.T05CalcDB.pos or env.T05CalcDB.height or env.T05CalcDB.scale)
end)

test("/t05 scale keeps the window where it is on the screen, rather than moving it by the new scale", function()
  local T05, env = open({ saved = { pos = { "TOPLEFT", "BOTTOMLEFT", 200, 750 } } })
  env.SlashCmdList.T05CALC("scale 1.5")
  local _, _, _, x, y = T05.UI.frame:GetPoint()
  near(x * 1.5, 200, "left"); near(y * 1.5, 750, "top")
  near(env.T05CalcDB.pos[3] * 1.5, 200, "and saved that way")
end)

test("/t05 scale before the window was ever opened keeps its saved place too", function()
  local T05, env = Boot.boot({ saved = { pos = { "TOPLEFT", "BOTTOMLEFT", 200, 750 } } })
  env.SlashCmdList.T05CALC("scale 1.5")
  local _, _, _, x, y = T05.UI.frame:GetPoint()
  near(x * 1.5, 200, "left"); near(y * 1.5, 750, "top")
  H.falsy(T05.UI.frame:IsShown(), "and does not open it")
end)

test("a window left wholly off the screen is brought back until a strip of it shows", function()
  for _, case in ipairs({ { -5000, 600 }, { 5000, 600 }, { 100, -5000 }, { 100, 5000 } }) do
    local T05, env = open({ saved = { pos = { "TOPLEFT", "BOTTOMLEFT", case[1], case[2] } } })
    local f, sw, sh = T05.UI.frame, env.UIParent:GetWidth(), env.UIParent:GetHeight()
    local across = math.min(f:GetRight(), sw) - math.max(f:GetLeft(), 0)
    local down = math.min(f:GetTop(), sh) - math.max(f:GetBottom(), 0)
    H.truthy(across >= 40 and down >= 40, case[1] .. "," .. case[2] .. " shows " .. across .. " by " .. down)
  end
end)

test("a window partly off the screen stays where it was put", function()
  local T05 = open({ saved = { pos = { "TOPLEFT", "BOTTOMLEFT", -600, 500 } } })
  near(T05.UI.frame:GetLeft(), -600); near(T05.UI.frame:GetTop(), 500)
end)

test("shrinking a window that is mostly off the left edge does not lose it", function()
  local T05, env = open({ saved = { pos = { "TOPLEFT", "BOTTOMLEFT", -600, 600 } } })
  env.SlashCmdList.T05CALC("scale 0.7")
  H.truthy(T05.UI.frame:GetRight() * 0.7 >= 39.99, "right edge at " .. T05.UI.frame:GetRight() * 0.7)
end)

test("the saved size is a round number, though the client hands the scale back with float noise", function()
  local T05, env = open()
  dragGrip(T05, env, 640, 500)
  T05.UI.frame.GetScale = function() return 0.80000001192093 end
  Stub.fire(T05.UI.grip, "OnMouseUp", "LeftButton")
  H.eq(env.T05CalcDB.scale, 0.8)
end)
