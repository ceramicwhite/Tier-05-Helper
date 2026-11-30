-- Draws the addon's window as HTML, from the widget stub's own layout, so it can be looked at without the game:
--   lua scripts/preview.lua [out dir]   (default: dist/preview)
-- writes <out dir>/<scene>-<tab>.html for four scenes (mid, late, classic, none: see scenarios()) and each of the three tabs, and
-- mid-quests-full.html, mid-shopping-full.html (the same lists, in a window tall enough to show every row).
-- Open them in a browser, or screenshot them: Chrome --headless --screenshot=out.png --window-size=860,740 file.html
-- This is a picture of the layout: fonts and icons are stand-ins, so colors, spacing, alignment and clipping are what it shows.
local here = (arg[0]:match("^(.*)/[^/]*$")) or "."
package.path = here .. "/../tests/?.lua;" .. package.path
local Stub = require("ui_stub")
local Boot = require("boot_ui")

local outDir = arg[1] or (here .. "/../dist/preview")   -- dist/ is git-ignored, and not part of any zip
os.execute('mkdir -p "' .. outDir .. '"')

local floor = math.floor

---------------------------------------------------------------------------
-- Believable scenes
--   mid:  a Druid on the Alliance, stage 1 turned in, prices all over the place
--   late: a Horde Mage with three stages turned in and most of the rest in the bags
--   classic: the Druid again, on Classic Era with the Duke option on (four switches in the footer)
--   none: a Warrior being planned by a Druid, with no price source at all
---------------------------------------------------------------------------
local function common()
  local D = Boot.boot({}).Data
  local names, prices, bind = {}, {}, {}
  local WORD = { WRIST = "Bracers", WAIST = "Belt", HANDS = "Gloves", FEET = "Boots", LEGS = "Leggings", SHOULDER = "Mantle",
    HEAD = "Helm", CHEST = "Chestpiece" }
  for _, set in pairs(D.sets) do
    local t0, t05 = set.t0:match("^(%S+)"), set.t05:match("^(%S+)")
    for _, slot in ipairs(D.slotOrder) do
      names[set[slot][1]] = t0 .. " " .. WORD[slot]
      names[set[slot][2]] = t05 .. " " .. WORD[slot]
    end
  end
  for id, info in pairs(D.items) do
    names[id] = info.n
    if info.src == "ah" then prices[id] = 10000 * (6 + (id * 37) % 85) end
    for _, r in ipairs(info.craft or {}) do prices[r[1]] = prices[r[1]] or 10000 * (2 + (r[1] * 13) % 20) end
  end
  prices[16006] = 140 * 10000 -- the converter: crafting wins
  return D, names, prices, bind
end

local function flagQuests(D, class, faction, stages, done)
  local T05 = Boot.boot({})
  for s = 1, stages do
    for _, q in ipairs(D.stages[s].quests) do
      for _, id in ipairs(T05:QuestIDs(q, s, class, faction)) do done[id] = true end
    end
  end
end

local function scenarios()
  local D, names, prices, bind = common()
  local out = {}

  -- mid
  do
    local p, b, owned, done = {}, {}, {}, {}
    for k, v in pairs(prices) do p[k] = v end
    local d = D.sets.DRUID
    for slot, g in pairs({ WRIST = 85, WAIST = 120, SHOULDER = 260, LEGS = 190, HEAD = 410 }) do p[d[slot][1]] = g * 10000; b[d[slot][1]] = 2 end
    b[d.CHEST[1]] = 1
    b[d.FEET[1]] = 2
    owned[d.HANDS[1]] = 1
    owned[21928] = 9
    flagQuests(D, "DRUID", "A", 1, done)
    -- A Supernatural Device is in the log, The Ectoplasmic Distiller is finished and waiting to be handed in
    out.mid = { class = "DRUID", faction = "Alliance", names = names, prices = p, bind = b, owned = owned, done = done, age = 1,
      log = { [8922] = "active", [8921] = "ready" }, tomtom = {}, atr = {}, ahOpen = true }
  end

  -- late
  do
    local p, b, owned, done = {}, {}, {}, {}
    for k, v in pairs(prices) do p[k] = v end
    local m = D.sets.MAGE
    for _, slot in ipairs(D.slotOrder) do b[m[slot][1]] = 2 end
    p[m.HEAD[1]] = 520 * 10000
    p[m.CHEST[1]] = 340 * 10000
    owned[m.HEAD[1]] = 1
    for id, info in pairs(D.items) do if info.src ~= "vendor" then owned[id] = 3 end end
    owned[22094] = 9
    flagQuests(D, "MAGE", "H", 3, done)
    out.late = { class = "MAGE", faction = "Horde", names = names, prices = p, bind = b, owned = owned, done = done, age = 6 }
  end

  -- classic: the same Druid on Classic Era, with the Duke option on: four switches in the footer and the Cenarion Circle line
  out.classic = {}
  for k, v in pairs(out.mid) do out.classic[k] = v end
  out.classic.forever = false
  out.classic.saved = { useInv = true, duke = true, ahOnly = false, tab = "overview" }

  -- none
  out.none = { class = "DRUID", faction = "Alliance", names = names, prices = {}, noAuctionator = true,
    view = { class = "WARRIOR", faction = "H" } }
  return out
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local CLASSES = { "WARRIOR", "MAGE", "ROGUE", "DRUID", "HUNTER", "SHAMAN", "PRIEST", "WARLOCK", "PALADIN" }
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }

local function esc(s) return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function rgba(c, a) return string.format("rgba(%d,%d,%d,%.3f)", floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5), (c[4] or 1) * (a or 1)) end

local function iconHtml(path, w, h)
  local box = string.format("display:inline-block;width:%dpx;height:%dpx;vertical-align:middle;", w, h)
  if path:find("GoldIcon") then return '<i style="' .. box .. 'border-radius:50%;background:radial-gradient(circle at 35% 30%,#fff3b0,#e0a800 60%,#8a6400);transform:scale(.62)"></i>' end
  if path:find("SilverIcon") then return '<i style="' .. box .. 'border-radius:50%;background:radial-gradient(circle at 35% 30%,#fff,#b8bcc6 60%,#6c717d);transform:scale(.62)"></i>' end
  if path:find("ReadyCheck%-Ready") then return '<i style="' .. box .. 'border-radius:50%;background:#2fbf5b;color:#fff;font:bold ' .. (h - 4) .. 'px/' .. h .. 'px sans-serif;text-align:center">&#10003;</i>' end
  return '<i style="' .. box .. 'background:#999"></i>'
end

local function markup(text)
  local out, open, i = {}, 0, 1
  while i <= #text do
    local c2 = text:sub(i, i + 1)
    if c2 == "|c" and text:match("^|c%x%x%x%x%x%x%x%x", i) then
      out[#out + 1] = '<span style="color:#' .. text:sub(i + 4, i + 9) .. '">'
      open, i = open + 1, i + 10
    elseif c2 == "|r" then
      if open > 0 then out[#out + 1] = "</span>"; open = open - 1 end
      i = i + 2
    elseif c2 == "|T" and text:find("|t", i, true) then
      local j = text:find("|t", i, true)
      local path, a, b = text:sub(i + 2, j - 1):match("^([^:]*):?(%d*):?(%d*)")
      local h, w = tonumber(a) or 14, tonumber(b) or tonumber(a) or 14
      out[#out + 1] = iconHtml(path, w, h)
      i = j + 2
    elseif text:sub(i, i) == "\n" then out[#out + 1] = "<br>"; i = i + 1
    else out[#out + 1] = esc(text:sub(i, i)); i = i + 1 end
  end
  out[#out + 1] = string.rep("</span>", open)
  return table.concat(out)
end

local function hue(id) return (id * 47) % 360 end

local function draw(env, T05, title, file)
  local win = T05.UI.frame
  local wl, wt, ww, wh = Stub.rect(win)
  local pad = 24
  local html = {}
  local function emit(s) html[#html + 1] = s end

  local function place(o, clip, extra)
    local l, t, w, h = Stub.rect(o)
    l, t = l - wl + pad, t - wt + pad
    local style = string.format("left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;", l, t, w, h)
    if clip then
      local cl, ct = clip[1] - wl + pad, clip[2] - wt + pad
      local cr, cb = cl + clip[3], ct + clip[4]
      local il, it, ir, ib = math.max(l, cl), math.max(t, ct), math.min(l + w, cr), math.min(t + h, cb)
      if ir <= il or ib <= it then return nil end
      style = style .. string.format("clip-path:inset(%.1fpx %.1fpx %.1fpx %.1fpx);", it - t, (l + w) - ir, (t + h) - ib, il - l)
    end
    return style .. (extra or "")
  end

  local function texture(o, clip)
    if o.__color then
      local style = place(o, clip, "background:" .. rgba(o.__color, o.__alpha) .. ";")
      if style then emit('<div class="b" style="' .. style .. '"></div>') end
    elseif o.__texture then
      local tex = tostring(o.__texture)
      local style, inner
      if type(o.__texture) == "number" then
        local hh = hue(o.__texture)
        style = place(o, clip, string.format("background:linear-gradient(135deg,hsl(%d,45%%,42%%),hsl(%d,40%%,22%%));", hh, (hh + 30) % 360))
        local v = o.__vertex and o.__vertex[1] or 1
        if style and v < 1 then style = style .. "filter:brightness(" .. v .. ");" end
        if style then emit('<div class="b" style="' .. style .. '"></div>') end
      elseif tex:find("CHARACTERCREATE%-CLASSES") then
        local tc = o.__texcoord or { 0, 0.25, 0, 0.25 }
        local idx = floor(tc[3] / 0.25 + 0.01) * 4 + floor(tc[1] / 0.25 + 0.01) + 1
        local token = CLASSES[idx] or "?"
        local c = T05.Kit.classColor(token)
        local v = o.__vertex and o.__vertex[1] or 1
        style = place(o, clip, string.format("background:%s;filter:brightness(%.2f);border-radius:50%%;color:#000;font:bold 10px/1 sans-serif;display:flex;align-items:center;justify-content:center;", rgba(c, 0.85), v))
        if style then emit('<div class="b" style="' .. style .. '">' .. token:sub(1, 2) .. "</div>") end
      else
        style = place(o, clip, "")
        if style then emit('<div class="b" style="' .. style .. 'display:flex;align-items:center;justify-content:center;">' .. iconHtml(tex, 14, 14) .. "</div>") end
      end
    end
  end

  local function text(o, clip)
    if o.__text == "" then return end
    local font = Stub.fontOf(o)
    local size = font[2] or 12
    local num = tostring(font[1]):find("ARIALN") ~= nil
    local color = o.__textColor or { 1, 1, 1, 1 }
    local jh = (o.__justifyH or "LEFT"):lower()
    local wrap = (o.__wrap ~= false) and not (o.__maxLines == 1)
    local jv = o.__justifyV or "MIDDLE"
    local style = place(o, clip, string.format(
      "font:%s%dpx/1.2 %s;color:%s;text-align:%s;display:flex;align-items:%s;justify-content:%s;%s",
      (font[3] or ""):find("OUTLINE") and "bold " or "", size,
      num and "'Arial Narrow','Avenir Next Condensed','Helvetica Neue',Arial,sans-serif" or "'Optima','Palatino',serif",
      rgba(color), jh, jv == "TOP" and "flex-start" or "center", jh == "right" and "flex-end" or (jh == "center" and "center" or "flex-start"),
      "text-shadow:1px 1px 0 rgba(0,0,0,.65);"))
    if not style then return end
    local inner = wrap and "white-space:normal;" or "white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:100%;"
    emit('<div class="t" style="' .. style .. '"><span style="' .. inner .. 'display:block;text-align:' .. jh .. '">' .. markup(o.__text) .. "</span></div>")
  end

  local function walk(frame, clip)
    if not frame.__shown then return end
    if frame.__kind == "ScrollFrame" then
      local l, t, w, h = Stub.rect(frame)
      clip = { l, t, w, h }
    end
    local regions = {}
    for i, r in ipairs(frame.__regions) do regions[#regions + 1] = { r = r, layer = LAYER[r.__layer] or 3, i = i } end
    table.sort(regions, function(a, b) if a.layer ~= b.layer then return a.layer < b.layer end return a.i < b.i end)
    for _, x in ipairs(regions) do
      if x.r.__shown then
        if x.r.__kind == "Texture" then texture(x.r, clip) elseif x.r.__kind == "FontString" then text(x.r, clip) end
      end
    end
    for _, child in ipairs(frame.__children) do walk(child, clip) end
  end

  emit(string.format('<div class="win" style="left:%dpx;top:%dpx;width:%dpx;height:%dpx"></div>', pad, pad, ww, wh))
  walk(win, nil)

  local page = table.concat({
    "<!doctype html><meta charset=utf-8><title>", esc(title), "</title><style>",
    "html,body{margin:0;background:#1b1f1c}",
    "#s{position:relative;width:", tostring(ww + 2 * pad), "px;height:", tostring(wh + 2 * pad), "px;",
    "background:radial-gradient(ellipse at 30% 20%,#2c3a2e,#161a17 70%)}",
    ".win{position:absolute;box-shadow:0 18px 50px rgba(0,0,0,.6)}",
    ".b,.t{position:absolute;box-sizing:border-box}",
    "</style><div id=s>", table.concat(html), "</div>",
  })
  local f = assert(io.open(outDir .. "/" .. file, "w"))
  f:write(page)
  f:close()
  print("wrote " .. outDir .. "/" .. file .. string.format("  (%dx%d)", ww + 2 * pad, wh + 2 * pad))
end

---------------------------------------------------------------------------
-- Run it
---------------------------------------------------------------------------
for _, tag in ipairs({ "mid", "late", "classic", "none" }) do
  local opts = scenarios()[tag]
  local T05, env = Boot.boot(opts)
  if opts.view then T05.viewClass, T05.viewFaction = opts.view.class, opts.view.faction end
  T05.UI:Toggle()
  local normalHeight = T05.UI.frame:GetHeight()
  for _, tab in ipairs({ "overview", "quests", "shopping", "sets" }) do
    env.T05CalcDB.tab = tab
    T05.UI.frame:SetHeight(normalHeight)
    T05.UI:Refresh()
    draw(env, T05, tag .. " " .. tab, tag .. "-" .. tab .. ".html")
    if tab ~= "overview" and tag == "mid" then
      -- tall enough for every row
      T05.UI.frame:SetHeight(T05.UI.scroll.contentHeight + 152 + 50)
      T05.UI:Refresh()
      draw(env, T05, tag .. " " .. tab .. " (all rows)", tag .. "-" .. tab .. "-full.html")
    end
  end
end
