-- Minimal test harness: no frameworks. Plain `lua tests/run.lua`.
local H = { passes = 0, failures = {} }

local here = (debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")) or "."
H.root = here .. "/.."
H.addonDir = H.root -- the addon is the repository's root: the TOC and the Lua files sit beside README.md

local function deepEq(a, b, seen)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  seen = seen or {}
  if seen[a] == b then return true end
  seen[a] = b
  for k, v in pairs(a) do
    if not deepEq(v, b[k], seen) then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

local function show(v)
  if type(v) ~= "table" then return tostring(v) end
  local out = {}
  for k, x in pairs(v) do out[#out + 1] = tostring(k) .. "=" .. show(x) end
  table.sort(out)
  return "{" .. table.concat(out, ",") .. "}"
end

function H.eq(actual, expected, msg)
  if not deepEq(actual, expected) then
    error((msg or "values differ") .. ": expected " .. show(expected) .. ", got " .. show(actual), 2)
  end
end

function H.truthy(v, msg)
  if not v then error((msg or "expected truthy") .. ", got " .. tostring(v), 2) end
end

function H.falsy(v, msg)
  if v then error((msg or "expected falsy") .. ", got " .. show(v), 2) end
end

function H.test(name, fn)
  local ok, err = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback("", 2) end)
  if ok then
    H.passes = H.passes + 1
  else
    H.failures[#H.failures + 1] = { name = name, err = err }
  end
end

function H.readAll(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local data = f:read("a")
  f:close()
  return data
end

-- The TOC: its "## Key: value" lines as a table, and the files it loads, in order (WoW-style backslashes turned into slashes).
function H.toc()
  local text = H.readAll(H.addonDir .. "/T05Calc.toc")
  if not text then error("T05Calc.toc is not in the repository's root", 2) end
  local fields, files = {}, {}
  for line in (text:gsub("\r", "") .. "\n"):gmatch("([^\n]*)\n") do
    local key, value = line:match("^##%s*([^:]+):%s*(.-)%s*$")
    if key then
      fields[key] = value
    elseif line:match("%S") and not line:match("^#") then
      files[#files + 1] = (line:gsub("\\", "/"):match("^%s*(.-)%s*$"))
    end
  end
  return fields, files
end

return H
