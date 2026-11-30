local H = require("harness")
local Stub = require("ui_stub")
local Boot = require("boot_ui")
local test = H.test

-- The minimap button: the coin on the edge of the minimap. A click opens the window, a drag moves it round the minimap, and
-- /t05 minimap hides it. It is made from the game's own ring textures and needs no library; if a library for minimap buttons is
-- already there, the button is registered with it instead of being made twice.

local function distance(a, b)
  local ax, ay = a:GetCenter()
  local bx, by = b:GetCenter()
  return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2), ax - bx, ay - by
end

local function degrees(a, b)
  local _, dx, dy = distance(a, b)
  return (math.deg(math.atan(dy, dx))) % 360
end

test("after login the minimap button is there, on the minimap, wearing the addon's coin", function()
  local T05, env = Boot.boot({})
  local b = T05.minimapButton
  H.truthy(b, "a button")
  H.truthy(b:GetParent() == env.Minimap, "it lives on the minimap")
  H.truthy(b:IsShown())
  H.eq(b.icon.__texture, "Interface\\AddOns\\T05Calc\\Media\\minimap")
  H.truthy(b.border.__texture:find("MiniMap%-TrackingBorder"), "the game's own ring")
end)

test("it sits on the edge of the minimap at its angle, and the default is not on top of the minimap's own buttons", function()
  local T05, env = Boot.boot({})
  local b = T05.minimapButton
  local d = distance(b, env.Minimap)
  H.truthy(math.abs(d - (env.Minimap:GetWidth() / 2 + 5)) < 1, "the minimap's radius and a little: " .. d)
  H.truthy(math.abs(degrees(b, env.Minimap) - 215) < 1, "the default angle")
  T05, env = Boot.boot({ saved = { minimap = { angle = 90 } } })
  H.truthy(math.abs(degrees(T05.minimapButton, env.Minimap) - 90) < 1, "a saved angle: straight above")
end)

test("a click opens the window, and another closes it", function()
  local T05 = Boot.boot({})
  H.falsy(T05.UI.frame and T05.UI.frame:IsShown())
  T05.minimapButton:Click()
  H.truthy(T05.UI.frame:IsShown())
  T05.minimapButton:Click()
  H.falsy(T05.UI.frame:IsShown())
end)

test("dragging moves it round the minimap, and the angle is remembered", function()
  local T05, env = Boot.boot({})
  local b = T05.minimapButton
  local mx, my = env.Minimap:GetCenter()
  Stub.fire(b, "OnDragStart")
  H.truthy(b:GetScript("OnUpdate"), "following the mouse")
  for _, case in ipairs({ { 100, 0, 0 }, { 0, 100, 90 }, { -100, 0, 180 }, { 0, -100, 270 } }) do
    env.GetCursorPosition = function() return mx + case[1], my + case[2] end
    Stub.fire(b, "OnUpdate", 0.016)
    H.truthy(math.abs(degrees(b, env.Minimap) - case[3]) < 1, "mouse at " .. case[3] .. " degrees")
    H.truthy(math.abs(env.T05CalcDB.minimap.angle - case[3]) < 1, "remembered")
  end
  Stub.fire(b, "OnDragStop")
  H.falsy(b:GetScript("OnUpdate"), "let go")
end)

test("a drag ends when the mouse button is up, even if the release was never seen", function()
  local T05, env = Boot.boot({})
  Stub.fire(T05.minimapButton, "OnDragStart")
  env.IsMouseButtonDown = function() return false end
  Stub.fire(T05.minimapButton, "OnUpdate", 0.016)
  H.falsy(T05.minimapButton:GetScript("OnUpdate"))
end)

test("/t05 minimap hides the button and shows it again, and a hidden button stays hidden at the next login", function()
  local T05, env = Boot.boot({})
  local slash = env.SlashCmdList.T05CALC
  slash("minimap")
  H.falsy(T05.minimapButton:IsShown(), "hidden")
  H.eq(env.T05CalcDB.minimap.hide, true)
  slash("minimap")
  H.truthy(T05.minimapButton:IsShown(), "shown again")
  H.falsy(env.T05CalcDB.minimap.hide)
  local T05b = Boot.boot({ saved = { minimap = { hide = true } } })
  H.falsy(T05b.minimapButton and T05b.minimapButton:IsShown(), "hidden from the start")
  local T05c, envc = Boot.boot({ saved = { minimap = { hide = true } } })
  envc.SlashCmdList.T05CALC("minimap")
  H.truthy(T05c.minimapButton and T05c.minimapButton:IsShown(), "and /t05 minimap brings it back")
end)

test("hovering it says what the addon is and what is left to pay", function()
  local T05, env = Boot.boot({})
  Stub.fire(T05.minimapButton, "OnEnter")
  local text = Stub.tooltipText(env.GameTooltip)
  H.truthy(text:find("T0.5 Calc", 1, true), text)
  H.truthy(text:find("Left to pay", 1, true), text)
  H.truthy(text:find("open", 1, true), "what a click does")
  Stub.fire(T05.minimapButton, "OnLeave")
  H.falsy(env.GameTooltip:IsShown())
end)

test("with a minimap button library loaded the button is registered there, and not made a second time", function()
  local registered, objects = {}, {}
  local libs = {
    ["LibDataBroker-1.1"] = { NewDataObject = function(_, name, data) objects[name] = data; return data end },
    ["LibDBIcon-1.0"] = { Register = function(_, name, obj, db) registered[#registered + 1] = { name = name, obj = obj, db = db } end },
  }
  local T05, env = Boot.boot({ libs = libs })
  H.falsy(T05.minimapButton, "no button of its own")
  H.eq(#registered, 1)
  H.eq(registered[1].name, "T05Calc")
  H.eq(objects.T05Calc.icon, "Interface\\AddOns\\T05Calc\\Media\\minimap", "the same coin")
  objects.T05Calc.OnClick()
  H.truthy(T05.UI.frame:IsShown(), "its click opens the window")
  H.truthy(registered[1].db == env.T05CalcDB.minimap, "its settings are the addon's own")
end)

test("a data object without the icon library is still offered to the displays that want one", function()
  local objects = {}
  local libs = { ["LibDataBroker-1.1"] = { NewDataObject = function(_, name, data) objects[name] = data; return data end } }
  local T05 = Boot.boot({ libs = libs })
  H.truthy(objects.T05Calc, "a launcher for Titan Panel, ChocolateBar and the like")
  H.truthy(T05.minimapButton, "and the button of its own, since no library draws one")
end)
