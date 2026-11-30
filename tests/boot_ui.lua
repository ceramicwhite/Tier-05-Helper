-- Boots the real addon, in the TOC's order, inside the widget stub, and runs the game's own start-up events, so the UI tests
-- exercise what the player gets. The game is faked just enough: a player, a few items, Auctionator's prices.
local H = require("harness")
local Stub = require("ui_stub")

local M = {}

M.CLASS_COLORS = {
  WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, PALADIN = { r = 0.96, g = 0.55, b = 0.73 }, HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
  ROGUE = { r = 1, g = 0.96, b = 0.41 }, PRIEST = { r = 1, g = 1, b = 1 }, SHAMAN = { r = 0, g = 0.44, b = 0.87 },
  MAGE = { r = 0.25, g = 0.78, b = 0.92 }, WARLOCK = { r = 0.53, g = 0.53, b = 0.93 }, DRUID = { r = 1, g = 0.49, b = 0.04 },
}

-- The globals the addon is allowed to create. Anything else it writes is a typo that would leak into the game's namespace.
M.ALLOWED = { T05CalcMinimapButton = true, T05CalcDB = true, T05CalcCharDB = true, T05Calc_OnAddonCompartmentClick = true, SLASH_T05CALC1 = true, SLASH_T05CALC2 = true,
  T05FontBody = true, T05FontSmall = true, T05FontSection = true, T05FontTitle = true, T05FontHero = true, T05FontNum = true,
  T05FontNumBig = true, T05CalcFrame = true }

function M.timer()
  local T = { queue = {} }
  T.After = function(sec, fn) T.queue[#T.queue + 1] = fn end
  T.NewTicker = function() return { Cancel = function() end } end
  function T.flush() while #T.queue > 0 do table.remove(T.queue, 1)() end end
  return T
end

-- opts: class ("DRUID"), faction ("Alliance"), prices (item id -> copper), bind (item id -> 1 BoP / 2 BoE), owned (id -> count),
-- done (set of quest ids flagged as turned in), forever (default true), saved (T05CalcDB to start from), noAuctionator, ahtg,
-- tsm (id -> copper), uncached (the game has not loaded any item yet), standing (reputation reaction), log (quest id -> "active"/"ready"),
-- atr (collects what is sent to Auctionator's search and lists), ahOpen (the auction house is open),
-- tomtom (a table that collects the /way lines TomTom is handed), libs (library name -> library, for LibStub)
function M.boot(opts)
  opts = opts or {}
  local class = opts.class or "DRUID"
  local env = Stub.new()
  local chat = {}
  env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) chat[#chat + 1] = msg end }
  env.SlashCmdList = {}
  env.C_Timer = M.timer()
  env.RAID_CLASS_COLORS = M.CLASS_COLORS
  -- the class icon sheet is 4 by 4: each class has its own square, so a picture of the window can tell them apart
  env.CLASS_ICON_TCOORDS = {}
  for i, token in ipairs({ "WARRIOR", "MAGE", "ROGUE", "DRUID", "HUNTER", "SHAMAN", "PRIEST", "WARLOCK", "PALADIN" }) do
    local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    env.CLASS_ICON_TCOORDS[token] = { col * 0.25, (col + 1) * 0.25, row * 0.25, (row + 1) * 0.25 }
  end
  env.ITEM_QUALITY_COLORS = {}
  env.UnitClass = function() return class, class end
  env.UnitFactionGroup = function() return opts.faction or "Alliance" end
  env.GetFactionInfoByID = function(id) return id == 609 and "Cenarion Circle" or "Argent Dawn", nil, opts.standing or 6 end
  env._G = env                          -- as in the game, the addon's _G is the table its globals live in
  env.GetBuildInfo = function() return "1.60.1", "0", "0", opts.forever == false and 11509 or 16001 end
  env.GetItemCount = function(id) return (opts.owned or {})[id] or 0 end
  env.GetItemIcon = function(id) return 130000 + id end
  env.IsEquippedItem = function() return false end
  env.FACTION_STANDING_LABEL4, env.FACTION_STANDING_LABEL5, env.FACTION_STANDING_LABEL6 = "Neutral", "Friendly", "Honored"
  if opts.tsm then
    env.TSM_API = { GetCustomPriceValue = function(source, key)
      if source == "dbminbuyout" then return opts.tsm[tonumber(key:match("^i:(%d+)$"))] end
    end }
  end
  env.GetItemInfo = function(id)
    if opts.uncached then return nil end    -- the client has not loaded the item yet: it tells us nothing
    local quality = (opts.quality or {})[id] or 3
    local bind = (opts.bind or {})[id]
    local name = (opts.names or {})[id] or ("Item " .. id)
    return name, "|cff0070dd|Hitem:" .. id .. "|h[" .. name .. "]|h|r", quality, 60, 0, "Armor", "Cloth", 1, "", 130000 + id, 0, 4, 1, bind or 0
  end
  env.C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return (opts.done or {})[id] and true or false end,
    -- opts.log: quest id -> "active" (in the log) or "ready" (in the log and finished)
    IsOnQuest = opts.log and function(id) return opts.log[id] ~= nil end or nil,
    IsComplete = opts.log and function(id) return opts.log[id] == "ready" end or nil,
  }
  if opts.tomtom then env.SlashCmdList.TOMTOM_WAY = function(msg) opts.tomtom[#opts.tomtom + 1] = msg end end   -- a table that collects /way lines
  env.GetCoinTextureString = function(c) return c .. "c" end
  if not opts.noAuctionator then
    env.Auctionator = { API = { v1 = {
      GetAuctionPriceByItemID = function(_, id) return (opts.prices or {})[id] end,
      GetAuctionAgeByItemID = function() return opts.age or 1 end,
      RegisterForDBUpdate = function() end,
    } } }
    if opts.atr then                         -- opts.atr: collects what is sent to Auctionator's search and shopping lists
      local atr, v1 = opts.atr, env.Auctionator.API.v1
      atr.searches, atr.lists = {}, {}
      v1.MultiSearchAdvanced = function(caller, terms) atr.searches[#atr.searches + 1] = { caller = caller, terms = terms } end
      v1.ConvertToSearchString = function(_, term) return '"' .. term.searchString .. '";;' .. (term.quantity or 0) end
      v1.CreateShoppingList = function(caller, name, strings) atr.lists[#atr.lists + 1] = { caller = caller, name = name, strings = strings } end
    end
  end
  if opts.ahOpen then env.AuctionFrame = { IsShown = function() return true end } end
  env.AHTG_DB = opts.ahtg
  env.time = function() return 1577836800 + 5010 * 86400 end
  -- opts.libs: library name -> the library, for LibStub (LibDataBroker-1.1, LibDBIcon-1.0)
  if opts.libs then env.LibStub = function(name) return opts.libs[name] end end
  for k, v in pairs(opts.env or {}) do env[k] = v end
  setmetatable(env, { __index = _G, __newindex = rawset })

  local known = {}
  for k in pairs(env) do known[k] = true end
  local T05 = {}
  local _, files = H.toc()
  for _, rel in ipairs(files) do
    local chunk = assert(loadfile(H.addonDir .. "/" .. rel, "t", env))
    chunk("T05Calc", T05)
  end
  env.__known = known
  local leaks = M.leaks(env)

  -- the game's own start-up
  if opts.saved then env.T05CalcDB = opts.saved end
  Stub.fire(T05.eventFrame, "OnEvent", "ADDON_LOADED", "T05Calc")
  Stub.fire(T05.eventFrame, "OnEvent", "PLAYER_LOGIN")
  return T05, env, leaks, chat
end

-- The globals the addon has created that it is not allowed to, as of now (call it after the window has been built and used)
function M.leaks(env)
  local out = {}
  for k in pairs(env) do
    if type(k) == "string" and k:sub(1, 2) ~= "__" and not env.__known[k] and not M.ALLOWED[k] then out[#out + 1] = k end
  end
  table.sort(out)
  return out
end

-- The strings a frame shows, visible ones only, in a table: text -> count. For asserting on what the player reads.
function M.texts(env, root)
  local out = {}
  for _, o in ipairs(env.__all) do
    if o.__kind == "FontString" and o.__text ~= "" and Stub.visible(o) then
      local plain = o.__text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T[^|]*|t", "")
      out[#out + 1] = plain
    end
  end
  return out
end

function M.has(env, needle)
  for _, t in ipairs(M.texts(env)) do
    if t:find(needle, 1, true) then return true end
  end
  return false
end

return M
