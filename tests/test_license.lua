local H = require("harness")
local test = H.test

-- The addon is MIT licensed. The one condition of that license is that the notice goes with every copy. The addon is the repository's
-- root, so the zip a player unzips carries LICENSE as it stands (see test_packaging.lua), and this checks that it is the real text.

test("the repository has the MIT license, with a copyright line and the grant", function()
  local text = H.readAll(H.root .. "/LICENSE")
  H.truthy(text, "LICENSE in the repository's root")
  H.truthy(text:find("^MIT License\n\nCopyright %(c%) %d%d%d%d %S"), "the title, then a copyright line with a year and a holder")
  H.truthy(text:find("Permission is hereby granted, free of charge", 1, true), "the grant")
  H.truthy(text:find("The above copyright notice and this permission notice shall be included in all", 1, true), "the condition")
  H.truthy(text:find('THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND', 1, true), "the disclaimer")
end)

test("the README names the license", function()
  local readme = H.readAll(H.root .. "/README.md")
  H.truthy(readme:find("MIT license", 1, true), "the README names the license")
end)
