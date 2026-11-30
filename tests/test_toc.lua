local H = require("harness")
local test = H.test

-- The game loads exactly what the TOC lists, from a folder named like the TOC. These tests keep the TOC, the files beside it and
-- the version the addon shows in step, so a release is never a zip the game would half load.

test("the TOC names the addon, its version, its game versions and its license", function()
  local f = H.toc()
  H.truthy(f.Title and f.Title:find("Calc", 1, true), "a title")
  H.truthy(f.Version and f.Version:match("^%d+%.%d+%.%d+$"), "a version like 0.0.1, got " .. tostring(f.Version))
  H.eq(f["X-License"], "MIT")
  local versions = 0
  for v in (f.Interface or ""):gmatch("%d+") do versions = versions + 1 end
  H.truthy(versions >= 1, "an Interface line")
  H.truthy((f.Interface or ""):find("16001", 1, true), "WoW Forever's interface, 16001")
end)

test("every file the TOC loads exists, and every Lua file in the root is loaded", function()
  local _, files = H.toc()
  H.truthy(#files >= 3, "the TOC lists the Lua files")
  local listed = {}
  for _, rel in ipairs(files) do
    listed[rel] = true
    H.truthy(H.readAll(H.addonDir .. "/" .. rel), "the TOC lists " .. rel .. ", which is not there")
  end
  local p = io.popen('cd "' .. H.addonDir .. '" && ls *.lua')
  local orphans = {}
  for name in p:lines() do
    if not listed[name] then orphans[#orphans + 1] = name end
  end
  p:close()
  H.eq(table.concat(orphans, ", "), "", "Lua files the game would never load")
end)

test("every Lua file compiles", function()
  local _, files = H.toc()
  for _, rel in ipairs(files) do
    local chunk, err = loadfile(H.addonDir .. "/" .. rel)
    H.truthy(chunk, tostring(err))
  end
end)

test("the version the window shows is the TOC's version", function()
  local f = H.toc()
  local core = H.readAll(H.addonDir .. "/Core.lua")
  H.eq(core:match('T05%.version%s*=%s*"([^"]+)"'), f.Version)
end)

test("the slash commands the README names are registered", function()
  local core = H.readAll(H.addonDir .. "/Core.lua")
  H.truthy(core:find('SLASH_T05CALC1 = "/t05"', 1, true), "/t05")
  H.truthy(core:find('SLASH_T05CALC2 = "/t05calc"', 1, true), "/t05calc")
end)

test("the files use only what the game's Lua (5.1) can read: no goto, no labels", function()
  local _, files = H.toc()
  local bad = {}
  for _, rel in ipairs(files) do
    local n = 0
    for line in (H.readAll(H.addonDir .. "/" .. rel) .. "\n"):gmatch("([^\n]*)\n") do
      n = n + 1
      local code = line:gsub("%-%-.*$", "")               -- comments may say anything
      if code:find("%f[%w_]goto%f[^%w_]") or code:find("::[%a_][%w_]*::") then bad[#bad + 1] = rel .. ":" .. n .. ": " .. line end
    end
  end
  H.eq(table.concat(bad, "\n"), "", "syntax the game cannot read")
end)
