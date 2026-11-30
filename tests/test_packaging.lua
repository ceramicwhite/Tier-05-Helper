local H = require("harness")
local test = H.test

-- CurseForge's packager builds the zip from the repository at each tag, following .pkgmeta. The addon is the repository's root, so
-- .pkgmeta names the zip's folder (T05Calc, the TOC's name: the game wants the folder and the TOC to match) and leaves out what a
-- player does not need. scripts/package.sh builds the zip for GitHub the same way, and the release workflow checks what is in it.

-- The little part of YAML .pkgmeta uses here: "key: value", "key:" then "  - item", "key:" then "  sub: value".
local function parsePkgmeta(text)
  local out = { ignore = {}, changelog = {} }
  local section
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    if not line:match("^%s*#") and line:match("%S") then
      local key, value = line:match("^(%S[^:]*):%s*(.-)%s*$")
      if key then
        section = key
        if value ~= "" then out[key] = value end
      elseif section == "ignore" then
        local item = line:match("^%s+%-%s+(.-)%s*$")
        if item then out.ignore[#out.ignore + 1] = item end
      elseif section == "manual-changelog" then
        local k, v = line:match("^%s+([^:]+):%s*(.-)%s*$")
        if k then out.changelog[k] = v end
      end
    end
  end
  return out
end

local function pkgmeta()
  local text = H.readAll(H.root .. "/.pkgmeta")
  H.truthy(text, ".pkgmeta in the repository's root")
  return parsePkgmeta(text)
end

test(".pkgmeta names the zip's folder after the TOC", function()
  H.eq(pkgmeta()["package-as"], "T05Calc")
  H.truthy(H.readAll(H.addonDir .. "/T05Calc.toc"), "T05Calc.toc, so the folder and the TOC match")
end)

test(".pkgmeta leaves out the development files, and keeps everything a player needs", function()
  local meta = pkgmeta()
  local ignored = {}
  for _, item in ipairs(meta.ignore) do ignored[item] = true end

  local _, files = H.toc()
  local shipped = { ["T05Calc.toc"] = true, ["LICENSE"] = true, ["README.md"] = true, ["CHANGELOG.md"] = true, ["Media"] = true }
  for _, rel in ipairs(files) do shipped[rel:match("^[^/]+")] = true end
  for name in pairs(shipped) do H.falsy(ignored[name], name .. " ships, so .pkgmeta must not ignore it") end

  -- tracked files, and new ones not yet added, but not what .gitignore keeps out (dist/ and so on)
  local p = io.popen('cd "' .. H.root .. '" && git ls-files --cached --others --exclude-standard | cut -d/ -f1 | sort -u')
  local missing, seen = {}, 0
  for entry in p:lines() do
    seen = seen + 1
    if entry:sub(1, 1) ~= "." and not shipped[entry] and not ignored[entry] then missing[#missing + 1] = entry end
  end
  p:close()
  H.truthy(seen > 5, "listed the repository's files")
  H.eq(table.concat(missing, ", "), "", "root entries that would end up in the CurseForge zip")
end)

test("the changelog CurseForge shows is written by hand, and covers this version", function()
  local meta = pkgmeta()
  H.eq(meta.changelog.filename, "CHANGELOG.md")
  H.eq(meta.changelog["markup-type"], "markdown")
  local log = H.readAll(H.root .. "/" .. meta.changelog.filename)
  H.truthy(log, "the changelog file")
  local version = H.toc().Version
  H.truthy(log:find("\n## " .. version:gsub("%p", "%%%0") .. "\n"), "a '## " .. version .. "' entry in the changelog")
end)

test("the pictures the README and the CurseForge description point to are in the repository", function()
  local function exists(path)
    local f = io.open(H.root .. "/" .. path, "rb")
    if f then f:close() end
    return f ~= nil
  end
  local readme = H.readAll(H.root .. "/README.md")
  local count = 0
  for path in readme:gmatch("%]%((docs/screenshots/[^%)]+)%)") do
    count = count + 1
    H.truthy(exists(path), "README.md shows " .. path)
  end
  H.truthy(count >= 4, "the README shows the four tabs (" .. count .. ")")
  local page = H.readAll(H.root .. "/descriptions.md")
  H.truthy(page, "descriptions.md, the CurseForge page")
  count = 0
  for path in page:gmatch("%]%(https://raw%.githubusercontent%.com/[^/]+/Tier%-05%-Helper/main/(docs/screenshots/[^%)]+)%)") do
    count = count + 1
    H.truthy(exists(path), "descriptions.md shows " .. path)
  end
  H.truthy(count >= 4, "the CurseForge page shows the four tabs (" .. count .. ")")
  H.falsy(page:find("](docs/", 1, true), "its pictures are absolute links, because CurseForge cannot read the repository's files")
end)
