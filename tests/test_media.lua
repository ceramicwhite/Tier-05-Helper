local H = require("harness")
local test = H.test

-- The game cannot load SVG, and loads PNG unreliably: the textures it draws are TGAs, uncompressed 32-bit, with a power-of-two size.
-- scripts/build-media.sh makes them from the SVGs in branding/. These tests keep the textures the code names, and the files in Media/,
-- the same set, and in a form the game reads.

local function readBytes(path, n)
  local f = io.open(path, "rb")
  if not f then return nil end
  local data = f:read(n or "a")
  f:close()
  return data
end

local function isPowerOfTwo(n) return n >= 1 and n & (n - 1) == 0 end

-- every Media name the TOC and the Lua files mention, as written there: Interface\AddOns\T05Calc\Media\<name>
local function namedTextures()
  local names = {}
  local _, files = H.toc()
  local sources = { "T05Calc.toc" }
  for _, rel in ipairs(files) do sources[#sources + 1] = rel end
  for _, rel in ipairs(sources) do
    for name in (H.readAll(H.root .. "/" .. rel) or ""):gmatch("T05Calc\\+Media\\+([%w_%-]+)") do names[name] = rel end
  end
  return names
end

test("every texture the addon names is in Media/, as a TGA the game can read", function()
  local names = namedTextures()
  local count = 0
  for name, where in pairs(names) do
    count = count + 1
    local path = H.root .. "/Media/" .. name .. ".tga"
    local head = readBytes(path, 18)
    H.truthy(head and #head == 18, where .. " names Media\\" .. name .. ", which is not in Media/")
    local imageType, w, h, bpp = head:byte(3), head:byte(13) + head:byte(14) * 256, head:byte(15) + head:byte(16) * 256, head:byte(17)
    H.truthy(imageType == 2 or imageType == 10, name .. ": true-colour, " .. imageType)
    H.eq(imageType, 2, name .. " is not compressed")
    H.truthy(bpp == 32 or bpp == 24, name .. ": 24 or 32 bits, " .. bpp)
    H.truthy(isPowerOfTwo(w) and isPowerOfTwo(h) and w <= 512 and h <= 512, name .. ": a power-of-two size up to 512, " .. w .. "x" .. h)
    local size = #readBytes(path)
    H.eq(size, 18 + w * h * bpp // 8, name .. ": the file is the header and exactly the pixels")
  end
  H.truthy(count >= 2, "the TOC's icon and the minimap button's")
end)

test("every file in Media/ is used by something", function()
  local names = namedTextures()
  local p = io.popen('cd "' .. H.root .. '" && ls Media 2>/dev/null')
  local unused = {}
  for file in p:lines() do
    local name = file:match("^(.*)%.tga$")
    if not (name and names[name]) then unused[#unused + 1] = file end
  end
  p:close()
  H.eq(table.concat(unused, ", "), "", "files in Media/ that no code names")
end)

test("the TOC's icon is the addon's logo", function()
  local f = H.toc()
  H.eq(f.IconTexture, "Interface\\AddOns\\T05Calc\\Media\\logo")
end)

test("the logo's source and the CurseForge pictures are there, and the CurseForge logo is a square of at least 400 pixels", function()
  for _, rel in ipairs({ "branding/t05calc-logo.svg", "branding/minimap-icon.svg" }) do
    H.truthy(readBytes(H.root .. "/" .. rel, 5) == "<svg ", rel)
  end
  for _, rel in ipairs({ "branding/t05calc-logo.png", "branding/t05calc-logo-1024.png" }) do
    local head = readBytes(H.root .. "/" .. rel, 24)
    H.truthy(head and head:sub(2, 4) == "PNG", rel .. " is a PNG")
    local w = head:byte(17) * 16777216 + head:byte(18) * 65536 + head:byte(19) * 256 + head:byte(20)
    local h = head:byte(21) * 16777216 + head:byte(22) * 65536 + head:byte(23) * 256 + head:byte(24)
    H.eq(w, h, rel .. " is square")
    H.truthy(w >= 400, rel .. " is at least 400 pixels, " .. w)
  end
end)

test("the release zip carries the textures, and none of the sources they are made from", function()
  local p = io.popen('cd "' .. H.root .. '" && scripts/package.sh 2>&1 | tail -1 >/dev/null; ls dist/T05Calc-*.zip | tail -1')
  local zip = p:read("l")
  p:close()
  H.truthy(zip, "a zip was built")
  local q = io.popen('cd "' .. H.root .. '" && unzip -Z1 "' .. zip .. '"')
  local listing = {}
  for line in q:lines() do listing[line] = true end
  q:close()
  H.truthy(listing["T05Calc/Media/logo.tga"], "the logo")
  H.truthy(listing["T05Calc/Media/minimap.tga"], "the minimap icon")
  for entry in pairs(listing) do
    H.falsy(entry:find("^T05Calc/branding") or entry:find("%.svg$") or entry:find("%.png$"), "development art in the zip: " .. entry)
  end
end)
