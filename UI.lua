-- T05Calc - Interface: the window. A header (the set, and the class and faction being planned), four tabs, and a footer of switches.
--   Overview       the number that matters, where the gold goes, the route through the four stages, the next step, the T0 pieces
--   Quests         every quest of the chain with what it asks for
--   Shopping list  everything still to buy, grouped by where you buy it
--   Sets           the Tier 0.5 pieces of the class, one section for each version the game offers (by specialization)

local ADDON, T05 = ...
local D, API, Kit = T05.Data, T05.API, T05.Kit
local C, F = Kit.C, Kit.fonts
local paint, money = Kit.paint, Kit.money

local UI = {}
T05.UI = UI

local floor, max, min = math.floor, math.max, math.min
local function clamp(v, lo, hi) return max(lo, min(hi, v)) end

local W, H = 800, 700                        -- the layout's width, and the height it opens at
local MIN_H, MAX_H = 360, 1200               -- how short and tall the corner grip can make it
local MIN_SCALE, MAX_SCALE = 0.5, 1.5        -- the same limits as /t05 scale
local KEEP = 40                              -- how much of the window stays on the screen, at least
local function savedScale() return clamp(tonumber(T05CalcDB.scale) or 1, MIN_SCALE, MAX_SCALE) end
local PAD = 16
local CW = W - PAD - 26                      -- width of what scrolls
local SCROLL_TOP, SCROLL_BOTTOM = 152, 50    -- where the scrolled area starts, and the space under it
local OVERVIEW_H = 490                   -- at least this tall; taller when the notes under the T0 pieces run to several lines
local NOTES_Y = 458

local ICON_OK, ICON_WAIT = "Interface\\RaidFrame\\ReadyCheck-Ready", "Interface\\RaidFrame\\ReadyCheck-Waiting"
local TICK = "|T" .. ICON_OK .. ":14:14|t"

local TABS = {
	{ key = "overview", label = "Overview" },
	{ key = "quests", label = "Quests" },
	{ key = "shopping", label = "Shopping list" },
	{ key = "sets", label = "Sets" },
}
local LEGACY_TAB = { summary = "overview", items = "shopping" } -- names used before 0.1.0

local function currentTab()
	local tab = LEGACY_TAB[T05CalcDB.tab] or T05CalcDB.tab
	for _, t in ipairs(TABS) do
		if t.key == tab then return tab end
	end
	return "overview"
end

local function stageName(title) return (title:gsub("^Stage %d+ %- ", "")) end

-- A stage's price tag: with "+" when something in it has no price yet (so it is at least that), "?" when nothing has
local function stageCost(st)
	if st.unpriced and st.unpriced > 0 then
		return st.cost > 0 and (money(st.cost) .. paint("+", C.amber)) or paint("?", C.amber)
	end
	return money(st.cost)
end

local function haveText(have, need)
	return paint(have .. "/" .. need, have >= need and C.green or C.amber)
end

---------------------------------------------------------------------------
-- Tooltips for rows
---------------------------------------------------------------------------
local function rowEnter(self)
	if not (self.itemID or self.tip) then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if self.itemID then
		if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) else GameTooltip:SetHyperlink("item:" .. self.itemID) end
		if self.tip then
			GameTooltip:AddLine(" ")
			for _, l in ipairs(self.tip) do GameTooltip:AddLine(l, 1, 1, 1, true) end
		end
	else
		GameTooltip:SetText(self.tip[1], 1, 0.82, 0, 1, true)
		for i = 2, #self.tip do GameTooltip:AddLine(self.tip[i], 1, 1, 1, true) end
	end
	GameTooltip:Show()
	if self.hl then self.hl:SetColorTexture(1, 1, 1, 0.06) end
end

local function rowLeave(self)
	GameTooltip:Hide()
	if self.hl then self.hl:SetColorTexture(1, 1, 1, 0) end
end

local function rowClick(self)
	if self.toggle then
		self.toggle()
		UI:Refresh()
		return
	end
	if self.itemID and IsShiftKeyDown() then
		local _, link = API.GetItemInfo(self.itemID)
		local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
		if link and insert then insert(link) end
	end
end

local function ageText(age)
	if not age then return "" end
	if age == 0 then return " (today)" end
	return string.format(" (%d day%s old)", age, age == 1 and "" or "s")
end

-- What an item row's tooltip says under the item itself
local function priceTip(e)
	local tip = {}
	if e.where then tip[#tip + 1] = paint("Where: ", C.gold) .. e.where end
	tip[#tip + 1] = string.format("Required %d  ·  owned %d  ·  missing %d", e.need, e.have, e.missing)
	if e.src == "ah" then
		if e.unit then
			tip[#tip + 1] = (e.unitSrc or "AH") .. ": " .. T05.PlainMoney(e.unit) .. ageText(e.age)
		else
			tip[#tip + 1] = paint("No AH price. Run an Auctionator scan.", C.amber)
		end
		if e.craft then
			tip[#tip + 1] = "Crafting: " .. T05.PlainMoney(e.craft) .. " each" .. (e.craftNpc and " + a vendor vial" or "")
				.. ((e.craftYield or 1) > 1 and string.format(" (%d per craft)", e.craftYield) or "")
			for _, p in ipairs(e.craftParts) do
				local name = T05:ItemName(p.id)
				tip[#tip + 1] = p.npc and string.format("   %dx %s (vendor)", p.qty, name)
					or string.format("   %dx %s at %s%s", p.qty, name, T05.PlainMoney(p.unit), p.crafted and " (crafted)" or "")
			end
		elseif D.items[e.id] and D.items[e.id].craft then
			tip[#tip + 1] = paint("Crafting: a reagent has no price.", C.faint)
		end
		if e.bestSrc == "craft" then tip[#tip + 1] = paint("Cheaper to craft.", C.green) end
	elseif e.src == "vendor" then
		tip[#tip + 1] = (e.unitSrc or "Vendor") .. ": " .. T05.PlainMoney(e.unit or 0)
		if e.unitSrc ~= T05.VENDOR_SCANNED then
			tip[#tip + 1] = paint("Open the merchant window once to read the exact price.", C.faint)
		end
	elseif e.buyable then
		tip[#tip + 1] = paint("Loot or a quest item that is also on the auction house: buy it, or farm it.", C.faint)
		tip[#tip + 1] = (e.listSrc or "AH") .. ": " .. T05.PlainMoney(e.listPrice) .. " each" .. ageText(e.listAge)
		tip[#tip + 1] = paint("Not counted in the total, since you can farm it.", C.faint)
	else
		tip[#tip + 1] = paint("A quest item or loot: collect it yourself.", C.faint)
	end
	tip[#tip + 1] = paint("Shift-click: link it in chat", C.faint)
	return tip
end

-- What the way button's tooltip says: where it points, or where the NPC is when the map has no point for him
local function wayTip(npc, faction)
	local name = T05:NPCName(npc, faction)
	if not T05:WaypointCommand(npc, faction) then
		return { name, name .. " is " .. (D.npcInside[npc] or "where the map cannot point") .. ".",
			paint("The map has no point to give for him, so there is no waypoint.", C.faint) }
	end
	local w = D.npcWay[npc]
	if not w.zone then w = w[faction] end
	return { "Point the way to " .. name,
		string.format("%s %g, %g", w.zone, w.x, w.y) .. (w.note and ("  (" .. w.note .. ")") or ""),
		(SlashCmdList and SlashCmdList["TOMTOM_WAY"]) and paint("Sets a TomTom waypoint.", C.green)
			or paint("TomTom is not installed: the click shows the /way line in chat.", C.amber) }
end

-- A small "way" button that sets a waypoint (and says what it points at when hovered)
local function wayButton(parent)
	local b = Kit.Button(parent, 34, 16, "way", F.small, function(self) T05:SetWaypoint(self.npc, self.faction) end)
	b.edge = Kit.Border(b, C.gold, 0.6)
	b:Hide()
	return b
end

local function pointWayButton(b, npc, faction)
	local usable = T05:WaypointCommand(npc, faction) ~= nil
	local c = usable and C.gold or C.faint
	b.npc, b.faction, b.tip = npc, faction, wayTip(npc, faction)
	b.label:SetTextColor(c[1], c[2], c[3], 1)
	b.edge:SetColor(c, usable and 0.7 or 0.5)
end

-- What a T0 piece's tooltip says under the item itself
local function pieceTip(p)
	local tip = {}
	local src = D.t0Source[p.slot]
	local drop = src and not p.have and paint(string.format("Drops from %s in %s.", src.boss, src.where), C.text) or nil
	if p.bind == "BoP" then
		tip[#tip + 1] = paint("Bind on Pickup: it cannot be bought.", C.faint)
		tip[#tip + 1] = drop
	elseif p.price then
		tip[#tip + 1] = (p.boe and paint("Bind on Equip. ", C.blue) or "") .. (p.priceSrc or "AH") .. ": "
			.. T05.PlainMoney(p.price) .. ageText(p.age)
		tip[#tip + 1] = p.cost and "Counted in the total." or "Not counted in the total (see the switch at the bottom)."
		tip[#tip + 1] = drop and paint("Or farm it: " .. src.boss .. ", " .. src.where .. ".", C.muted) or nil
	else
		tip[#tip + 1] = paint("No price: nobody listed it at the last scan, or this price source has not seen it.", C.amber)
		tip[#tip + 1] = drop
	end
	local versions = D.versions[T05.viewClass]
	tip[#tip + 1] = paint("Turned in at stage " .. p.stage .. ((versions and #versions > 1) and " for the version of its piece you pick (see the Sets tab)"
		or (" for " .. T05:ItemName(p.t05))), C.muted)
	return tip
end

---------------------------------------------------------------------------
-- List rows (Quests and Shopping list), reused from tab to tab
---------------------------------------------------------------------------
local ROW_H = { section = 36, quest = 30, item = 30, note = 26, gap = 10, subtotal = 32, total = 46, actions = 42 }
local HEAD_H = 24                          -- the column headings above the rows, which stay put while the rows scroll
local WAY_X = 320                         -- the "way" buttons all sit in one column, right of the quest or item name
local NPC_X, NPC_W = WAY_X + 42, 262       -- the quest rows' "given by" column: where it starts, and how wide it is
local COLS = { { w = 70, x = 308 }, { w = 92, x = 210 }, { w = 92, x = 112 }, { w = 96, x = 10 } } -- width, and offset from the right edge
local NAME_RIGHT_ITEM = CW - 386
local NAME_RIGHT_WIDE = CW - 128

local function chipButton(parent)
	local b = Kit.Button(parent, 60, 18, "", F.small, function(self) if self.pick then self.pick() end end)
	b.edge = Kit.Border(b, C.gold, 0.5)
	b.label:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
	return b
end

function UI:GetRow(i)
	local row = self.rows[i]
	if row then return row end
	row = CreateFrame("Button", nil, self.list)
	row:RegisterForClicks("LeftButtonUp")
	row.bg = Kit.Fill(row, { 1, 1, 1 }, 0)
	row.bg:SetAllPoints()
	row.hl = Kit.Fill(row, { 1, 1, 1 }, 0, "BORDER")
	row.hl:SetAllPoints()
	row.bar = Kit.Fill(row, C.gold, 1, "ARTWORK")
	row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
	row.bar:SetWidth(3)
	row.state = row:CreateTexture(nil, "ARTWORK")
	row.state:SetSize(14, 14)
	row.glyph = Kit.Text(row, F.section, C.gold, "CENTER")      -- the game's ! (to pick up) and ? (to hand in)
	row.glyph:SetSize(16, 18)
	row.way = wayButton(row)
	row.dot = Kit.Fill(row, C.faint, 1, "ARTWORK")
	row.dot:SetSize(5, 5)
	row.icon = Kit.ItemIcon(row, 22)
	row.name = Kit.Line(row, F.body, C.text, "LEFT")
	row.npc = Kit.Line(row, F.body, C.muted, "LEFT", NPC_W)
	row.chips = {}                          -- small buttons after a note's text (the specializations): made when a row needs them
	row.c = {}
	for k, col in ipairs(COLS) do
		row.c[k] = Kit.Line(row, F.num, C.text, "RIGHT", col.w)
		row.c[k]:SetPoint("RIGHT", row, "RIGHT", -col.x, 0)
	end
	row:SetScript("OnEnter", rowEnter)
	row:SetScript("OnLeave", rowLeave)
	row:SetScript("OnClick", rowClick)
	row.hoverable = true
	self.rows[i] = row
	return row
end

-- spec: { kind, text, npc, way, indent, state, icon = item id, quality, zebra, c1..c4, itemID, tip }
function UI:SetRow(i, y, s)
	local row = self:GetRow(i)
	local kind, h = s.kind, ROW_H[s.kind]
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", self.list, "TOPLEFT", 0, -y)
	row:SetPoint("TOPRIGHT", self.list, "TOPRIGHT", 0, -y)
	row:SetHeight(h)
	row.bg:SetColorTexture(1, 1, 1, s.zebra and 0.03 or 0)
	row.bar:Hide(); row.state:Hide(); row.dot:Hide(); row.icon:Hide(); row.glyph:Hide(); row.way:Hide()
	for _, chip in ipairs(row.chips) do chip:Hide() end

	local x = 12 + (s.indent or 0) * 20
	if kind == "section" or kind == "total" or kind == "subtotal" then
		local bg = (kind == "total") and C.raised or C.card
		row.bg:SetColorTexture(bg[1], bg[2], bg[3], 1)
		row.bar:SetColorTexture(self.accent[1], self.accent[2], self.accent[3], 1)
		row.bar:Show()
		x = 16
	elseif s.state == "done" then
		row.state:SetTexture(ICON_OK)
		row.state:ClearAllPoints()
		row.state:SetPoint("LEFT", row, "LEFT", x, 0)
		row.state:Show()
		x = x + 22
	elseif s.state == "available" or s.state == "ready" or s.state == "active" then
		-- as the game shows a quest: a gold ! to pick up, a gold ? to hand in, a grey ? while it is in your log
		local c = (s.state == "active") and C.muted or C.gold
		row.glyph:SetFontObject(F.section)
		row.glyph:SetJustifyH("CENTER")
		row.glyph:SetTextColor(c[1], c[2], c[3], 1)
		row.glyph:SetText(s.state == "available" and "!" or "?")
		row.glyph:ClearAllPoints()
		row.glyph:SetPoint("LEFT", row, "LEFT", x - 1, 0)
		row.glyph:Show()
		x = x + 22
	elseif s.state == "todo" then
		row.dot:ClearAllPoints()
		row.dot:SetPoint("LEFT", row, "LEFT", x + 4, 0)
		row.dot:Show()
		x = x + 22
	end
	if s.icon then
		row.icon:ClearAllPoints()
		row.icon:SetPoint("LEFT", row, "LEFT", x, 0)
		row.icon:SetItem(s.icon, s.quality, s.dim)
		row.icon:Show()
		x = x + 30
	end

	local font = (kind == "section" or kind == "total") and F.section or ((kind == "note") and F.small or F.body)
	local ink = (kind == "subtotal") and C.muted or C.text
	row.name:SetFontObject(font)        -- a font object brings its own alignment and color: set ours again after it
	row.name:SetJustifyH("LEFT")
	row.name:SetJustifyV("MIDDLE")
	row.name:SetTextColor(ink[1], ink[2], ink[3], 1)
	row.name:ClearAllPoints()
	row.name:SetPoint("LEFT", row, "LEFT", x, 0)
	-- a name stops where the way column starts, so the columns after it line up from row to row
	local nameRight = (s.npc or s.way) and (WAY_X - 8) or ((s.wide or kind ~= "item") and NAME_RIGHT_WIDE or NAME_RIGHT_ITEM)
	row.name:SetWidth(max(40, nameRight - x))
	row.name:SetText(s.text or "")
	if s.chips then
		local cx = x + min(row.name:GetStringWidth(), row.name:GetWidth()) + 10
		for n, chip in ipairs(s.chips) do
			local b = row.chips[n]
			if not b then b = chipButton(row); row.chips[n] = b end
			b.label:SetText(chip.label)
			b:SetWidth(floor(b.label:GetStringWidth()) + 22)
			b.tip, b.pick = chip.tip, chip.pick
			b:ClearAllPoints()
			b:SetPoint("LEFT", row, "LEFT", cx, 0)
			b:Show()
			cx = cx + b:GetWidth() + 6
		end
	end
	row.npc:SetFontObject(F.body)
	row.npc:SetJustifyH("LEFT")
	row.npc:SetJustifyV("MIDDLE")
	row.npc:SetTextColor(C.muted[1], C.muted[2], C.muted[3], 1)
	row.npc:ClearAllPoints()
	row.npc:SetPoint("LEFT", row, "LEFT", NPC_X, 0)
	row.npc:SetText(s.npc or "")
	if s.way then
		pointWayButton(row.way, s.way.npc, s.way.faction)
		row.way:ClearAllPoints()
		row.way:SetPoint("LEFT", row, "LEFT", WAY_X, 0)
		row.way:Show()
	end

	local numFont = (kind == "total" or kind == "subtotal") and F.numBig or F.num
	for k = 1, 4 do
		row.c[k]:SetFontObject(numFont)
		row.c[k]:SetJustifyH("RIGHT")
		row.c[k]:SetJustifyV("MIDDLE")
		row.c[k]:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
		row.c[k]:SetText(s["c" .. k] or "")
	end

	row.itemID, row.tip, row.toggle = s.itemID, s.tip, s.toggle
	row:EnableMouse((s.itemID or s.tip or s.toggle) and true or false)
	row:Show()
	return h
end

function UI:SetRows(specs)
	local y = HEAD_H + 4                    -- the column headings cover the top of the scrolled area
	self.anchorY = nil
	for i, s in ipairs(specs) do
		if s.anchor then self.anchorY = y end
		y = y + self:SetRow(i, y, s)
	end
	for i = #specs + 1, #self.rows do self.rows[i]:Hide() end
	self.list:SetHeight(y + 8)
	self.scroll:SetContentHeight(y + 8)
end

---------------------------------------------------------------------------
-- Building the window
---------------------------------------------------------------------------
local function classIconTexture(tex, token)
	local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[token]
	if coords then
		tex:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
		tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
	else
		tex:SetColorTexture(0.2, 0.2, 0.25, 1)
	end
end

function UI:Create()
	if self.frame then return end
	local db = T05CalcDB
	self.rows, self.accent = {}, C.gold
	self.open = { stage = {}, quest = {} }   -- turned-in stages and quests the player has opened; minimized otherwise

	local f = CreateFrame("Frame", "T05CalcFrame", UIParent)
	self.frame = f
	f:SetSize(W, clamp(tonumber(db.height) or H, MIN_H, MAX_H))
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetMovable(true)                      -- not clamped: part of it may be dragged off the screen
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetUserPlaced(false)           -- we save the place and size ourselves, not the game's layout cache
		UI:SavePosition()
	end)
	f:SetScale(savedScale())                -- not ApplyScale: the saved offsets are already in this scale's units
	f:ClearAllPoints()                      -- a second anchor, from the game's layout cache, would stretch the window
	if db.pos then f:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4]) else f:SetPoint("CENTER") end
	f:Hide()
	f:SetScript("OnShow", function() UI.jump = true; UI:KeepReachable(); UI:Refresh() end)
	tinsert(UISpecialFrames, "T05CalcFrame")

	f.bg = Kit.Fill(f, C.bg, 0.98)
	f.bg:SetAllPoints()
	f.edge = Kit.Border(f, C.line, 1)
	f.top = Kit.Fill(f, C.gold, 1, "ARTWORK")
	f.top:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.top:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.top:SetHeight(3)

	self:CreateHeader(f)
	self:CreateTabs(f)
	self:CreateFooter(f)

	-- scrolled area: the overview or the rows live in its content frame
	local sf = Kit.Scroll(f, CW)
	sf:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -SCROLL_TOP)
	sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -26, SCROLL_BOTTOM)
	self.scroll = sf
	self.list = CreateFrame("Frame", nil, sf.content)
	self.list:SetPoint("TOPLEFT", sf.content, "TOPLEFT", 0, 0)
	self.list:SetPoint("TOPRIGHT", sf.content, "TOPRIGHT", 0, 0)
	self.list:SetHeight(1)
	self:CreateHead(f)
	self:CreateShopButtons()
	self:CreateOverview(sf.content)
	self:CreateGrip(f)
end

function UI:SavePosition()
	local point, _, rel, x, y = self.frame:GetPoint()
	T05CalcDB.pos = { point, rel, x, y }
end

-- The bottom right corner resizes the window. The layout is a fixed width, so dragging sideways scales all of it, and dragging up or
-- down changes how much of the list shows. The top left corner stays put, so the corner follows the mouse.
function UI:CreateGrip(f)
	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(14, 14)
	grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	local function cursor()
		local x, y = GetCursorPosition()
		local s = UIParent:GetEffectiveScale()
		return x / s, y / s
	end
	local function stop(self)
		if not self:GetScript("OnUpdate") then return end
		self:SetScript("OnUpdate", nil)
		-- rounded: the client keeps the scale in single precision (0.8 comes back as 0.80000001...)
		T05CalcDB.scale, T05CalcDB.height = floor(f:GetScale() * 100 + 0.5) / 100, floor(f:GetHeight() + 0.5)
		UI:SavePosition()
	end
	grip:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" then return end
		local s = f:GetScale()
		local left, top = f:GetLeft() * s, f:GetTop() * s                  -- in UIParent's units
		local x, y = cursor()
		local dx, dy = left + W * s - x, y - (top - f:GetHeight() * s)     -- where on the corner it was taken hold of
		self:SetScript("OnUpdate", function()
			-- the button can be let go while the window is hidden, and then no OnMouseUp comes
			if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return stop(self) end
			local cx, cy = cursor()
			local scale = clamp(floor((cx + dx - left) / W * 100 + 0.5) / 100, MIN_SCALE, MAX_SCALE)
			f:SetScale(scale)
			f:SetHeight(clamp(floor((top - (cy - dy)) / scale + 0.5), MIN_H, MAX_H))
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / scale, top / scale)
		end)
	end)
	grip:SetScript("OnMouseUp", stop)
	self.grip = grip
end

-- The column headings of the Quests and Shopping list tabs. They are drawn over the top of the scrolled area, so they stay in
-- view while the rows pass under them (the rows start below them: see SetRows).
function UI:CreateHead(f)
	local h = CreateFrame("Frame", nil, f)
	h:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -SCROLL_TOP)
	h:SetSize(CW, HEAD_H)
	h:SetFrameLevel((self.scroll:GetFrameLevel() or 1) + 8)
	h:EnableMouse(true)                     -- a row that has scrolled under the headings cannot be hovered through them
	h:EnableMouseWheel(true)                -- and the wheel over them still scrolls the rows
	h:SetScript("OnMouseWheel", function(_, delta)
		local sf = UI.scroll
		sf:ScrollTo(sf:GetVerticalScroll() - delta * 54)
	end)
	h.bg = Kit.Fill(h, C.bg, 1)
	h.bg:SetAllPoints()
	h.line = Kit.Fill(h, C.line, 1, "ARTWORK")
	h.line:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
	h.line:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 0)
	h.line:SetHeight(1)
	local function label(justify, width)
		local t = Kit.Line(h, F.small, C.faint, justify, width)
		return t
	end
	h.name = label("LEFT", 200)
	h.way = label("LEFT", 40)
	h.way:SetPoint("LEFT", h, "LEFT", WAY_X, 0)
	h.npc = label("LEFT", NPC_W)
	h.npc:SetPoint("LEFT", h, "LEFT", NPC_X, 0)
	h.c = {}
	for k, col in ipairs(COLS) do
		h.c[k] = label("RIGHT", col.w)
		h.c[k]:SetPoint("RIGHT", h, "RIGHT", -col.x, 0)
	end
	h:Hide()
	self.head = h
end

-- What each column holds depends on the tab
local HEADINGS = {
	quests = { name = "Quest or item", npc = "Given by", way = "Way", "Have", "AH price", "Craft", "Cost", nameX = 34 },
	shopping = { name = "Item", way = "Way", "Have", "AH price", "Craft", "Cost", nameX = 42 },
	sets = { name = "Piece", "Have", "Slot", "Stage", "", nameX = 42 },
}

function UI:UpdateHead(tab)
	local spec, h = HEADINGS[tab], self.head
	if not spec then h:Hide(); return end
	h.name:ClearAllPoints()
	h.name:SetPoint("LEFT", h, "LEFT", spec.nameX, 0)
	h.name:SetText(spec.name)
	h.npc:SetText(spec.npc or "")
	h.way:SetText(spec.way or "")
	for k = 1, 4 do h.c[k]:SetText(spec[k]) end
	h:Show()
end

-- The Shopping list tab's two buttons: search the auction house for all of it, and save it as an Auctionator list
function UI:CreateShopButtons()
	local function actionButton(x, onClick)
		local b = Kit.Button(self.list, 238, 26, "", F.small, onClick)
		b.edge = Kit.Border(b, C.gold, 0.7)
		b:SetPoint("TOPLEFT", self.list, "TOPLEFT", x, -(HEAD_H + 8))     -- under the column headings
		b:Hide()
		return b
	end
	self.shopButtons = {
		search = actionButton(0, function() T05:SearchAH(UI.report) end),
		save = actionButton(248, function() T05:SaveShoppingList(UI.report) end),
	}
end

local function readiness(b, ready)
	local c = ready and C.gold or C.faint
	b.label:SetTextColor(c[1], c[2], c[3], 1)
	b.edge:SetColor(c, ready and 0.7 or 0.5)
end

function UI:UpdateShopButtons(r)
	local terms = T05:ShoppingTerms(r)
	local n = #terms
	local search, save = self.shopButtons.search, self.shopButtons.save
	local searchReady = T05:CanSearchAH() and T05:AuctionHouseOpen() and n > 0
	local saveReady = T05:CanSaveList() and n > 0

	search.label:SetText(string.format("Search the AH for all of it  (%d)", n))
	search.tip = { "Search the auction house for all of it",
		string.format("Searches the %d things you still have to buy, all at once, in Auctionator's Shopping tab. Items that are cheaper to craft are searched for as their reagents.", n),
		(not T05:CanSearchAH() and paint("Needs Auctionator (a version with its search API).", C.amber))
			or (not T05:AuctionHouseOpen() and paint("Open the auction house first.", C.amber))
			or (n == 0 and paint("There is nothing left to buy.", C.muted))
			or paint("Ready.", C.green) }
	readiness(search, searchReady)

	save.label:SetText("Save as Auctionator lists")
	save.tip = { "Save it as Auctionator shopping lists",
		"Makes a list in Auctionator for each stage of the chain (\"T0.5 Calc - Stage 1 - Bracers\" and so on), replacing the last ones, to search at the auction house whenever you like.",
		(not T05:CanSaveList() and paint("Needs Auctionator (a version with its shopping list API).", C.amber))
			or (n == 0 and paint("There is nothing left to buy: saving empties the lists.", C.muted))
			or paint("Ready: this works away from the auction house too.", C.green) }
	readiness(save, saveReady)
end

-- Offsets are in the frame's own units, so a new scale would move the window (off the screen, even): they are converted to stay put.
function UI:ApplyScale()
	local f = self.frame
	local old, s = f:GetScale(), savedScale()
	local point, rel, relPoint, x, y = f:GetPoint()
	f:SetScale(s)
	if point and old ~= s then
		f:ClearAllPoints()
		f:SetPoint(point, rel, relPoint, x * old / s, y * old / s)
		self:SavePosition()
	end
	self:KeepReachable()
end

-- Free to leave the screen, the window could be left with none of it showing by a new scale or a smaller screen: it is nudged back
-- until a strip does.
function UI:KeepReachable()
	local f = self.frame
	local left = f:GetLeft()
	if not left then return end                  -- no point yet
	local s = f:GetScale()
	local function nudge(lo, hi, size)           -- how far to move so that KEEP of lo..hi lies within 0..size
		if hi < KEEP then return KEEP - hi end
		if lo > size - KEEP then return size - KEEP - lo end
		return 0
	end
	local dx = nudge(left * s, f:GetRight() * s, UIParent:GetWidth())
	local dy = nudge(f:GetBottom() * s, f:GetTop() * s, UIParent:GetHeight())
	if dx == 0 and dy == 0 then return end
	local point, rel, relPoint, x, y = f:GetPoint()
	f:ClearAllPoints()
	f:SetPoint(point, rel, relPoint, x + dx / s, y + dy / s)
	self:SavePosition()
end

-- /t05 reset: for a window dragged or sized somewhere awkward
function UI:ResetWindow()
	T05CalcDB.scale, T05CalcDB.height = nil, nil
	if self.frame then
		self:ApplyScale()
		self.frame:SetHeight(H)
		self.frame:ClearAllPoints()
		self.frame:SetPoint("CENTER")
	end
	T05CalcDB.pos = nil
end

function UI:CreateHeader(f)
	-- the set: class icon, set name, and what it replaces
	self.classIcon = CreateFrame("Frame", nil, f)
	self.classIcon:SetSize(46, 46)
	self.classIcon:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -16)
	self.classIcon.edge = Kit.Fill(self.classIcon, C.gold, 1, "BACKGROUND")
	self.classIcon.edge:SetAllPoints()
	self.classIcon.tex = self.classIcon:CreateTexture(nil, "ARTWORK")
	self.classIcon.tex:SetPoint("TOPLEFT", self.classIcon, "TOPLEFT", 2, -2)
	self.classIcon.tex:SetPoint("BOTTOMRIGHT", self.classIcon, "BOTTOMRIGHT", -2, 2)

	self.title = Kit.Line(f, F.title, C.text, "LEFT", 420)
	self.title:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 58, -14)
	self.subtitle = Kit.Line(f, F.body, C.muted, "LEFT", 440)
	self.subtitle:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 58, -42)

	local close = Kit.Button(f, 26, 26, "×", F.section, function() f:Hide() end)
	close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -12)
	close.tip = { "Close", "Escape closes it too." }

	-- faction: the prices are the same, the quests are not
	self.factionButtons = {}
	local horde = Kit.Button(f, 78, 26, "Horde", F.body, function() T05.viewFaction = "H"; UI:Refresh() end)
	horde:SetPoint("RIGHT", close, "LEFT", -12, 0)
	local alliance = Kit.Button(f, 78, 26, "Alliance", F.body, function() T05.viewFaction = "A"; UI:Refresh() end)
	alliance:SetPoint("RIGHT", horde, "LEFT", -2, 0)
	horde.tip = { "Horde", "Show the Horde's quests and NPCs." }
	alliance.tip = { "Alliance", "Show the Alliance's quests and NPCs." }
	self.factionButtons.H, self.factionButtons.A = horde, alliance

	-- the class to plan for
	self.classButtons = {}
	for i, token in ipairs(D.classOrder) do
		local b = CreateFrame("Button", nil, f)
		b:SetSize(32, 32)
		b:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + (i - 1) * 38, -78)
		b.edge = Kit.Border(b, C.line, 1)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
		b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
		classIconTexture(b.icon, token)
		b.wash = Kit.Fill(b, { 1, 1, 1 }, 0, "OVERLAY")
		b.wash:SetAllPoints()
		b:RegisterForClicks("LeftButtonUp")
		b:SetScript("OnClick", function() T05.viewClass = token; UI:Refresh() end)
		b:SetScript("OnEnter", function(self)
			self.wash:SetColorTexture(1, 1, 1, 0.12)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			local c = Kit.classColor(token)
			GameTooltip:SetText(T05:ClassName(token), c[1], c[2], c[3])
			GameTooltip:AddLine(D.sets[token].t0 .. " » " .. D.sets[token].t05, 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function(self) self.wash:SetColorTexture(1, 1, 1, 0); GameTooltip:Hide() end)
		self.classButtons[token] = b
	end

	self.meButton = Kit.Button(f, 150, 26, "My character", F.small, function()
		T05.viewClass, T05.viewFaction = T05:PlayerClass(), T05:PlayerFaction()
		UI:Refresh()
	end)
	self.meButton:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -81)
	self.meButton.tip = { "My character", "Go back to your own class and faction, where your progress and your bags count." }
end

function UI:CreateTabs(f)
	self.tabButtons = {}
	local x = PAD
	for _, t in ipairs(TABS) do
		local b = Kit.Button(f, 104, 30, t.label, F.body, function()
			T05CalcDB.tab = t.key
			UI.scroll:ScrollTo(0)
			UI.jump = true
			UI:Refresh()
		end)
		b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -118)
		self.tabButtons[t.key] = b
		x = x + 108
	end
	self.tabLine = Kit.Fill(f, C.line, 1)
	self.tabLine:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -149)
	self.tabLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -149)
	self.tabLine:SetHeight(1)

	-- where the prices come from, and whether to trust them
	local badge = CreateFrame("Button", nil, f)
	badge:SetSize(330, 24)
	badge:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -121)
	badge:RegisterForClicks("LeftButtonUp")
	badge.dot = Kit.Fill(badge, C.green, 1, "ARTWORK")
	badge.dot:SetSize(8, 8)
	badge.dot:SetPoint("RIGHT", badge, "RIGHT", 0, 0)
	badge.text = Kit.Line(badge, F.small, C.muted, "RIGHT", 312)
	badge.text:SetPoint("RIGHT", badge.dot, "LEFT", -8, 0)
	badge:SetScript("OnClick", function() UI:Refresh() end)
	badge:SetScript("OnEnter", function(self) Kit.ShowTip(self, self.tip, "ANCHOR_BOTTOMLEFT") end)
	badge:SetScript("OnLeave", Kit.HideTip)
	self.badge = badge
end

function UI:CreateFooter(f)
	local line = Kit.Fill(f, C.line, 1)
	line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 42)
	line:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 42)
	line:SetHeight(1)

	self.toggles = {}
	local function toggle(key, label, tip)
		local t = Kit.Toggle(f, label, tip,
			function() return T05CalcDB[key] and true or false end,
			function(on) T05CalcDB[key] = on; UI:Refresh() end)
		self.toggles[#self.toggles + 1] = t
		return t
	end
	toggle("useInv", "Count what I own",
		"Items in your bags and bank (the bank is remembered from your last visit) are taken off what is left to buy, and T0 pieces you hold count as done.")
	toggle("buyT0", "Buy missing T0 pieces on the AH",
		"Adds what the Bind on Equip T0 pieces cost on the auction house. Turn it off if you will loot them yourself.")
	toggle("ahOnly", "AH prices only",
		"Counts craftable items at the AH price of the finished item, without crafting them. Useful if you lack the profession or it has a cooldown, like Mooncloth.")
	if D.hasDuke then
		self.dukeToggle = toggle("duke", "I summon the Duke",
			"Adds the Twilight Trappings set, 3 Abyssal Crests, the medallion's Large Brilliant Shard and the Signet of Beckoning: Fire.")
	end
	local x = PAD
	for _, t in ipairs(self.toggles) do
		t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 10)
		x = x + t:GetWidth() + 22
	end

	self.stamp = Kit.Line(f, F.small, C.faint, "RIGHT", 56)
	self.stamp:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 14)
end

---------------------------------------------------------------------------
-- Overview: made once, filled in on every refresh
---------------------------------------------------------------------------
local CHIP_W = floor((CW - 3 * 10) / 4)

function UI:CreateOverview(content)
	local ov = {}
	self.ov = ov
	local root = CreateFrame("Frame", nil, content)
	root:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
	root:SetSize(CW, OVERVIEW_H)
	ov.root = root

	-- the number
	local hero = Kit.Card(root, 470, 128)
	hero:SetPoint("TOPLEFT", root, "TOPLEFT", 0, 0)
	hero.bar = Kit.Fill(hero, C.gold, 1, "ARTWORK")
	hero.bar:SetPoint("TOPLEFT"); hero.bar:SetPoint("BOTTOMLEFT"); hero.bar:SetWidth(3)
	ov.hero = hero
	ov.heroLabel = Kit.Line(hero, F.body, C.muted, "LEFT", 430)
	ov.heroLabel:SetPoint("TOPLEFT", hero, "TOPLEFT", 20, -12)
	ov.heroValue = Kit.Line(hero, F.hero, C.gold, "LEFT", 440)
	ov.heroValue:SetPoint("TOPLEFT", hero, "TOPLEFT", 20, -28)
	ov.heroValue:SetHeight(44)
	ov.heroSub = Kit.Line(hero, F.body, C.muted, "LEFT", 440)
	ov.heroSub:SetPoint("TOPLEFT", hero, "TOPLEFT", 20, -74)
	ov.track = Kit.Fill(hero, C.line, 0.8, "ARTWORK")
	ov.track:SetPoint("BOTTOMLEFT", hero, "BOTTOMLEFT", 20, 14)
	ov.track:SetSize(430, 6)
	ov.fill = Kit.Fill(hero, C.gold, 1, "OVERLAY")
	ov.fill:SetPoint("BOTTOMLEFT", hero, "BOTTOMLEFT", 20, 14)
	ov.fill:SetSize(1, 6)
	ov.progress = Kit.Line(hero, F.small, C.muted, "LEFT", 430)
	ov.progress:SetPoint("TOPLEFT", hero, "TOPLEFT", 20, -92)

	-- where it goes
	local split = Kit.Card(root, CW - 470 - 10, 128)
	split:SetPoint("TOPLEFT", root, "TOPLEFT", 480, 0)
	ov.split = split
	local st = Kit.Text(split, F.body, C.text)
	st:SetPoint("TOPLEFT", split, "TOPLEFT", 16, -12)
	st:SetText("Where the gold goes")
	ov.splitW = CW - 470 - 10 - 32
	ov.segments, ov.legend = {}, {}
	local parts = {
		{ key = "questGold", label = "Quests", color = C.blue },
		{ key = "vendorGold", label = "Vendors", color = C.violet },
		{ key = "ahBest", label = "Auction House", color = C.amber },
		{ key = "t0Gold", label = "T0 pieces", color = C.teal },
	}
	ov.parts = parts
	ov.splitTrack = Kit.Fill(split, C.line, 0.6, "ARTWORK")
	ov.splitTrack:SetPoint("TOPLEFT", split, "TOPLEFT", 16, -36)
	ov.splitTrack:SetSize(ov.splitW, 8)
	for i, p in ipairs(parts) do
		local seg = Kit.Fill(split, p.color, 1, "OVERLAY")
		seg:SetHeight(8)
		ov.segments[i] = seg
		local y = -54 - (i - 1) * 16
		local sq = Kit.Fill(split, p.color, 1, "ARTWORK")
		sq:SetSize(8, 8)
		sq:SetPoint("TOPLEFT", split, "TOPLEFT", 16, y - 4)
		local label = Kit.Line(split, F.small, C.muted, "LEFT", 120)
		label:SetPoint("TOPLEFT", split, "TOPLEFT", 32, y)
		label:SetText(p.label)
		local amount = Kit.Line(split, F.num, C.text, "RIGHT", 110)
		amount:SetPoint("TOPRIGHT", split, "TOPRIGHT", -16, y + 1)
		ov.legend[i] = amount
	end

	-- the route: four stages
	ov.chips = {}
	for s = 1, #D.stages do
		local chip = Kit.Card(root, CHIP_W, 62)
		chip:SetPoint("TOPLEFT", root, "TOPLEFT", (s - 1) * (CHIP_W + 10), -138)
		chip.kicker = Kit.Line(chip, F.small, C.muted, "LEFT", CHIP_W - 70)
		chip.kicker:SetPoint("TOPLEFT", chip, "TOPLEFT", 12, -8)
		chip.state = Kit.Line(chip, F.small, C.muted, "RIGHT", 60)
		chip.state:SetPoint("TOPRIGHT", chip, "TOPRIGHT", -12, -8)
		chip.name = Kit.Line(chip, F.section, C.text, "LEFT", CHIP_W - 24)
		chip.name:SetPoint("TOPLEFT", chip, "TOPLEFT", 12, -22)
		chip.quests = Kit.Line(chip, F.small, C.muted, "LEFT", 80)
		chip.quests:SetPoint("BOTTOMLEFT", chip, "BOTTOMLEFT", 12, 8)
		chip.cost = Kit.Line(chip, F.num, C.text, "RIGHT", CHIP_W - 100)
		chip.cost:SetPoint("BOTTOMRIGHT", chip, "BOTTOMRIGHT", -12, 8)
		ov.chips[s] = chip
	end

	-- the next step, and what to bring to it
	local nextCard = Kit.Card(root, CW, 84)
	nextCard:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -210)
	nextCard.bar = Kit.Fill(nextCard, C.gold, 1, "ARTWORK")
	nextCard.bar:SetPoint("TOPLEFT"); nextCard.bar:SetPoint("BOTTOMLEFT"); nextCard.bar:SetWidth(3)
	ov.next = nextCard
	nextCard.kicker = Kit.Line(nextCard, F.small, C.muted, "LEFT", 400)
	nextCard.kicker:SetPoint("TOPLEFT", nextCard, "TOPLEFT", 18, -9)
	nextCard.title = Kit.Line(nextCard, F.section, C.text, "LEFT", 420)
	nextCard.title:SetPoint("TOPLEFT", nextCard, "TOPLEFT", 18, -24)
	nextCard.note = Kit.Text(nextCard, F.small, C.muted, "LEFT")
	nextCard.note:SetPoint("TOPLEFT", nextCard, "TOPLEFT", 18, -46)
	nextCard.note:SetWidth(420)
	nextCard.note:SetHeight(30)
	nextCard.note:SetJustifyV("TOP")
	nextCard.note:SetMaxLines(2)
	nextCard.bring = {}
	for k = 1, 6 do
		local tile = CreateFrame("Button", nil, nextCard)
		tile:SetSize(48, 60)
		tile:SetPoint("TOPRIGHT", nextCard, "TOPRIGHT", -10 - (6 - k) * 50, -12)
		tile.icon = Kit.ItemIcon(tile, 34)
		tile.icon:SetPoint("TOP", tile, "TOP", 0, 0)
		tile.count = Kit.Line(tile, F.small, C.text, "CENTER", 48)
		tile.count:SetPoint("TOP", tile.icon, "BOTTOM", 0, -4)
		tile:SetScript("OnEnter", rowEnter)
		tile:SetScript("OnLeave", rowLeave)
		tile:SetScript("OnClick", rowClick)
		tile.hoverable = true
		nextCard.bring[k] = tile
	end
	nextCard.way = wayButton(nextCard)
	nextCard.gold = Kit.Line(nextCard, F.num, C.gold, "RIGHT", 100)
	nextCard.gold:SetPoint("TOPRIGHT", nextCard, "TOPRIGHT", -14, -9)

	-- the T0 pieces to turn in
	ov.t0Title = Kit.Text(root, F.section, C.text)
	ov.t0Title:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -306)
	ov.t0Title:SetText("T0 pieces to turn in")
	ov.t0Hint = Kit.Line(root, F.small, C.muted, "RIGHT", 440)
	ov.t0Hint:SetPoint("TOPRIGHT", root, "TOPRIGHT", 0, -308)
	ov.tiles = {}
	for k, slot in ipairs(D.slotOrder) do
		local tile = Kit.Card(root, CHIP_W, 56)
		tile:EnableMouse(true)
		tile:SetPoint("TOPLEFT", root, "TOPLEFT", ((k - 1) % 4) * (CHIP_W + 10), -330 - floor((k - 1) / 4) * 64)
		tile.icon = Kit.ItemIcon(tile, 38)
		tile.icon:SetPoint("LEFT", tile, "LEFT", 9, 0)
		tile.name = Kit.Line(tile, F.small, C.text, "LEFT", CHIP_W - 64)
		tile.name:SetPoint("TOPLEFT", tile, "TOPLEFT", 56, -8)
		tile.slot = Kit.Line(tile, F.small, C.muted, "LEFT", CHIP_W - 64)
		tile.slot:SetPoint("TOPLEFT", tile, "TOPLEFT", 56, -23)
		tile.price = Kit.Line(tile, F.num, C.text, "LEFT", CHIP_W - 64)
		tile.price:SetPoint("TOPLEFT", tile, "TOPLEFT", 56, -37)
		tile:SetScript("OnEnter", rowEnter)
		tile:SetScript("OnLeave", rowLeave)
		tile:SetScript("OnMouseUp", rowClick)
		tile.hoverable = true
		tile.slotKey = slot
		ov.tiles[k] = tile
	end

	-- prices
	ov.notes = Kit.Text(root, F.small, C.muted, "LEFT")
	ov.notes:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -NOTES_Y)
	ov.notes:SetWidth(CW)
	ov.notes:SetJustifyV("TOP")
end

local function currentQuest(r)
	for s, stage in ipairs(D.stages) do
		for qi, q in ipairs(stage.quests) do
			if not r.prog.done[s][qi] then return s, qi, q end
		end
	end
end

-- What a quest asks you to bring: its items, your class's component, and the T0 pieces it turns in
local function questNeeds(q, class, faction)
	local list = {}
	for _, it in ipairs(q.items or {}) do list[#list + 1] = { id = T05:ResolveItem(it[1], faction), need = it[2] } end
	if q.choice then
		local id = D.classComponents[class] and D.classComponents[class][q.component]
		if id then list[#list + 1] = { id = id, need = 1 } end
	end
	if q.ids == "CLASS" and q.t0 then
		for _, slot in ipairs(q.t0) do list[#list + 1] = { id = D.sets[class][slot][1], need = 1 } end
	end
	return list
end

function UI:UpdateOverview(r, z)
	local ov, acc = self.ov, self.accent
	local totalQuests = 0
	for _, st in ipairs(D.stages) do totalQuests = totalQuests + #st.quests end
	local doneQuests = 0
	for _, st in ipairs(r.stages) do doneQuests = doneQuests + st.done end

	ov.hero.bar:SetColorTexture(acc[1], acc[2], acc[3], 1)
	ov.heroLabel:SetText(r.own and "Left to pay" or "Total cost")
	ov.heroValue:SetText(Kit.moneyBig(r.totalBest))
	if r.own then
		ov.heroSub:SetText(money(z.totalBest) .. paint("  from scratch", C.muted))
		ov.progress:SetText(string.format("%d of %d quests turned in  ·  %d of 8 T0.5 pieces", doneQuests, totalQuests, r.prog.owned))
		ov.fill:SetColorTexture(acc[1], acc[2], acc[3], 1)
		ov.fill:SetWidth(max(1, floor(430 * doneQuests / totalQuests)))
	else
		ov.heroSub:SetText(paint("Planning mode: your own progress is only tracked on your character.", C.muted))
		ov.progress:SetText("")
		ov.fill:SetWidth(1)
	end

	local total = max(1, r.questGold + r.vendorGold + r.ahBest + r.t0Gold)
	local x = 0
	for i, p in ipairs(ov.parts) do
		local v = r[p.key] or 0
		local w = (v > 0) and max(2, floor(ov.splitW * v / total)) or 0
		local seg = ov.segments[i]
		seg:ClearAllPoints()
		seg:SetPoint("TOPLEFT", ov.splitTrack, "TOPLEFT", x, 0)
		seg:SetWidth(max(0.01, w))
		if w == 0 then seg:Hide() else seg:Show() end
		x = x + w
		ov.legend[i]:SetText(money(v))
	end

	-- the route
	local current
	for s = 1, #D.stages do
		if r.own and not r.prog.stageDone[s] then current = current or s end
	end
	for s, chip in ipairs(ov.chips) do
		local st = r.stages[s]
		local done = r.own and r.prog.stageDone[s]
		chip.kicker:SetText("Stage " .. s)
		chip.name:SetText(stageName(D.stages[s].title))
		chip.quests:SetText(string.format("%d/%d quests", st.done, st.quests))
		if done then
			chip.state:SetText(paint("done", C.green))
			chip.cost:SetText(TICK)
			chip.edge:SetColor(C.green, 0.5)
			chip.bg:SetColorTexture(C.card[1], C.card[2], C.card[3], 1)
		else
			chip.cost:SetText(stageCost(st))
			if current == s then
				chip.state:SetText(paint("you are here", acc))
				chip.edge:SetColor(acc, 1)
				chip.bg:SetColorTexture(acc[1] * 0.18 + 0.06, acc[2] * 0.18 + 0.07, acc[3] * 0.18 + 0.10, 1)
			else
				chip.state:SetText("")
				chip.edge:SetColor(C.line, 0.9)
				chip.bg:SetColorTexture(C.card[1], C.card[2], C.card[3], 1)
			end
		end
	end

	-- the next step
	local card = ov.next
	card.bar:SetColorTexture(acc[1], acc[2], acc[3], 1)
	local s, qi, q = currentQuest(r)
	for _, tile in ipairs(card.bring) do tile:Hide() end
	card.gold:SetText("")
	card.way:Hide()
	card.note:SetWidth(420)
	if not q then
		card.kicker:SetText(r.own and "All done" or "")
		card.title:SetText(paint("The set is complete.", C.green))
		card.note:SetText("Every quest of the chain is turned in.")
	else
		local log = r.own and T05:QuestState(q, s, r.class, r.faction)
		local mark = (log == "ready" and paint("? ", C.gold)) or (log == "active" and paint("? ", C.muted)) or (r.own and paint("! ", C.gold)) or ""
		card.kicker:SetText((r.own and string.format("Next step  ·  stage %d, quest %d of %d", s, qi, #D.stages[s].quests)
			or string.format("Where it starts  ·  stage %d", s))
			.. (log == "ready" and "  ·  ready to turn in" or log == "active" and "  ·  in your log" or r.own and "  ·  available" or ""))
		card.title:SetText(mark .. T05:QuestTitle(q, s, r.class, r.faction))
		pointWayButton(card.way, q.npc, r.faction)
		card.way:ClearAllPoints()
		card.way:SetPoint("LEFT", card.title, "LEFT", min(card.title:GetStringWidth(), 420) + 10, 0)
		card.way:Show()
		local npc = T05:NPC(q.npc, r.faction)
		card.note:SetText((npc and (paint(npc, C.text) .. ". ") or "") .. (q.note or ""))
		if q.gold then card.gold:SetText(money(q.gold) .. paint(" to hand in", C.muted)) end
		local needs = questNeeds(q, r.class, r.faction)
		if #needs == 0 then card.note:SetWidth(CW - 40) end
		for k, need in ipairs(needs) do
			local tile = card.bring[k]
			if not tile then break end
			local have = T05CalcDB.useInv and (T05:Count(need.id)) or 0
			tile.icon:SetItem(need.id, T05:ItemQuality(need.id), have < need.need)
			tile.count:SetText(haveText(have, need.need))
			tile.itemID = need.id
			tile.tip = nil
			tile:Show()
		end
	end

	-- T0 pieces
	local bySlot = {}
	for _, p in ipairs(r.t0) do bySlot[p.slot] = p end
	local set = D.sets[r.class]
	ov.t0Hint:SetText(T05CalcDB.useInv and paint("Bind on Equip pieces can be bought on the AH, the others drop where it says", C.muted) or "")
	for _, tile in ipairs(ov.tiles) do
		local slot = tile.slotKey
		local p = bySlot[slot]
		local src = D.t0Source[slot]
		local id = set[slot][1]
		local quality = T05:ItemQuality(id)
		tile.itemID = id
		tile.name:SetText(T05:ItemName(id))
		if not p then
			tile.icon:SetItem(id, quality, true)
			tile.slot:SetText(D.slotNames[slot] .. paint("  ·  turned in", C.muted))
			tile.price:SetText(TICK .. " " .. paint("Done", C.green))
			tile.edge:SetColor(C.green, 0.45)
			tile.tip = { paint("This piece is already upgraded.", C.green) }
		else
			tile.icon:SetItem(id, quality, false)
			tile.slot:SetText(D.slotNames[slot] .. paint("  ·  stage " .. p.stage, C.muted))
			tile.tip = pieceTip(p)
			if p.have then
				tile.price:SetText(TICK .. " " .. paint("You have it", C.green))
				tile.edge:SetColor(C.green, 0.75)
			elseif p.bind == "BoP" and not p.price then
				-- cannot be bought: say where it drops (the full place is in the tooltip)
				tile.price:SetText(src and paint(src.short, C.text) or paint("Bind on Pickup", C.faint))
				tile.edge:SetColor(C.line, 0.9)
			elseif p.price then
				tile.price:SetText((p.boe and (paint("BoE ", C.blue)) or "") .. money(p.price))
				tile.edge:SetColor(p.boe and C.blue or C.line, p.boe and 0.6 or 0.9)
			elseif not (self.sources.source or self.sources.ahtg > 0) then
				tile.price:SetText(paint("No price data", C.faint))
				tile.edge:SetColor(C.line, 0.9)
			else
				tile.price:SetText(paint("Not on the AH", C.amber))
				tile.edge:SetColor(C.line, 0.9)
			end
		end
	end

	-- prices: what is missing, said once
	local lines = {}
	local source = self.sources.source
	if not (source or self.sources.ahtg > 0) then
		lines[#lines + 1] = paint("No price source found. Install Auctionator and run a full scan at the auction house.", C.red)
	else
		if r.unpriced > 0 then
			lines[#lines + 1] = paint(r.unpriced .. (r.unpriced == 1 and " item has" or " items have") .. " no price yet.", C.amber)
				.. " Open the auction house and run a full scan in the Auctionator tab; this window updates when it ends."
		end
		if r.t0Unpriced > 0 and T05CalcDB.buyT0 ~= false then
			lines[#lines + 1] = paint(r.t0Unpriced .. " T0 " .. (r.t0Unpriced == 1 and "piece has" or "pieces have"), C.amber)
				.. " no AH price: a Bind on Pickup piece drops in the dungeons, and a Bind on Equip one was not listed at the last scan."
		end
	end
	if T05.lastAtrError then lines[#lines + 1] = paint("Auctionator error: " .. T05.lastAtrError, C.red) end
	if #lines == 0 then lines[1] = paint("Prices are up to date: everything you still need has one.", C.muted) end

	-- reputation: it decides the Hallowed Brazier's price
	local ad, adName = T05:Standing(D.factions.ARGENT_DAWN)
	local brazier = money((T05:UnitPrice(22014)))
	if ad and ad >= 6 then
		table.insert(lines, 1, paint((adName or "Argent Dawn") .. "  ·  " .. T05:StandingLabel(ad), C.green) .. "   The Hallowed Brazier costs " .. brazier .. ".")
	else
		table.insert(lines, 1, paint((adName or "Argent Dawn") .. "  ·  " .. (ad and T05:StandingLabel(ad) or "not known yet"), C.amber)
			.. "   Honored is needed to buy the Hallowed Brazier (" .. brazier .. " at Honored).")
	end
	if D.hasDuke and T05CalcDB.duke then
		local cc, ccName = T05:Standing(D.factions.CENARION_CIRCLE)
		table.insert(lines, 2, paint((ccName or "Cenarion Circle") .. "  ·  " .. (cc and T05:StandingLabel(cc) or "not known yet"), (cc and cc >= 5) and C.green or C.amber)
			.. "   Friendly is needed for the medallion that lets you summon the Duke yourself.")
	end
	ov.notes:SetText(table.concat(lines, "\n"))
	return NOTES_Y + ov.notes:GetStringHeight() + 14   -- how tall the overview is: the notes can run to several lines
end

---------------------------------------------------------------------------
-- Chrome: header, tabs, the price badge, the footer
---------------------------------------------------------------------------
-- How much of what is still to buy has a price, and from which source
local function countSources(r)
	local n = { auctionator = 0, ahtg = 0, tsm = 0, priced = 0, total = 0, oldest = nil }
	local function see(unit, src, age)
		n.total = n.total + 1
		if not unit then return end
		n.priced = n.priced + 1
		if src == T05.SRC_AUCTIONATOR then n.auctionator = n.auctionator + 1
		elseif src == T05.SRC_AHTG then n.ahtg = n.ahtg + 1
		elseif src == T05.SRC_TSM then n.tsm = n.tsm + 1 end
		if age and (not n.oldest or age > n.oldest) then n.oldest = age end
	end
	for _, e in ipairs(r.items) do
		if e.src == "ah" and e.missing > 0 then see(e.unit, e.unitSrc, e.age) end
	end
	if T05CalcDB.buyT0 ~= false then
		for _, p in ipairs(r.t0) do
			if not p.have and p.bind ~= "BoP" then see(p.price, p.priceSrc, p.age) end
		end
	end
	return n
end

function UI:UpdateChrome(r, z)
	local f, acc, class = self.frame, self.accent, r.class
	local set = D.sets[class]
	f.top:SetColorTexture(acc[1], acc[2], acc[3], 1)
	classIconTexture(self.classIcon.tex, class)
	self.classIcon.edge:SetColorTexture(acc[1], acc[2], acc[3], 1)
	self.title:SetText(set.t05)
	self.title:SetTextColor(acc[1], acc[2], acc[3], 1)
	self.subtitle:SetText(paint(set.t0 .. " » " .. set.t05, C.text) .. paint("  ·  " .. T05:ClassName(class) .. ", " .. (r.faction == "H" and "Horde" or "Alliance"), C.muted))

	for token, b in pairs(self.classButtons) do
		if token == class then
			b.edge:SetColor(Kit.classColor(token), 1)
			b.icon:SetVertexColor(1, 1, 1, 1)
		else
			b.edge:SetColor(C.line, 0.9)
			b.icon:SetVertexColor(0.55, 0.55, 0.6, 1)
		end
	end
	for key, b in pairs(self.factionButtons) do
		local on = (key == r.faction)
		b:SetActive(on, key == "H" and C.red or C.blue)
		local c = on and (key == "H" and { 1, 0.45, 0.42 } or { 0.5, 0.72, 1 }) or C.muted
		b.label:SetTextColor(c[1], c[2], c[3], 1)
	end
	local mine = (class == T05:PlayerClass() and r.faction == T05:PlayerFaction())
	self.meButton:SetLabel(mine and paint("Showing my character", C.muted) or paint("Back to my character", C.text))
	self.meButton.wash:SetColorTexture(1, 1, 1, 0)

	local tab = currentTab()
	for key, b in pairs(self.tabButtons) do b:SetActive(key == tab, acc) end
	for _, t in ipairs(self.toggles) do t:Update(acc) end

	-- the badge
	local n = countSources(r)
	self.sources = n
	local badge = self.badge
	local source, color
	if n.auctionator > 0 or T05:HasAuctionator() then source = "Auctionator"
	elseif n.ahtg > 0 then source = "Auction House To Go"
	elseif n.tsm > 0 or T05:HasTSM() then source = "TradeSkillMaster"
	end
	n.source = source
	local text
	if not source then
		color, text = C.red, "No prices: install Auctionator and scan"
	elseif n.total == 0 then
		color, text = C.green, source .. "  ·  nothing left to price"
	else
		local old = n.oldest and n.oldest >= 3
		color = (n.priced < n.total) and C.amber or (old and C.amber or C.green)
		text = string.format("%s  ·  %d of %d priced", source, n.priced, n.total)
		if n.oldest then text = text .. string.format("  ·  scan %d day%s old", n.oldest, n.oldest == 1 and "" or "s") end
		if n.ahtg > 0 and source ~= "Auction House To Go" then text = text .. "  ·  + Auction House To Go" end
	end
	badge.dot:SetColorTexture(color[1], color[2], color[3], 1)
	badge.text:SetText(text)
	badge.tip = { "Prices",
		"Read at " .. (T05.lastRead or "?") .. ". They are read again when this window opens, while the auction house is open, and when a scan ends.",
		"Auctionator is the main source. Auction House To Go's saved prices fill in what Auctionator has not seen (they are written when you log out or reload), then TradeSkillMaster.",
		"Click to read them again." }
	self.stamp:SetText("v" .. T05.version)
end

---------------------------------------------------------------------------
-- Sets tab, and the specialization names that lead to it
---------------------------------------------------------------------------
-- What a version's tooltip says: who it is for, and each piece (with a tick on the ones you have)
local function versionTip(class, n, own)
	local v = D.versions[class][n]
	local tip = { v.spec .. (v.role and ("  ·  " .. v.role) or "") }
	for i, slot in ipairs(D.slotOrder) do
		local id = v[i][1]
		tip[#tip + 1] = D.slotNames[slot] .. ":  " .. T05:ItemName(id) .. ((own and T05:HasItem(id)) and ("  " .. TICK) or "")
	end
	tip[#tip + 1] = paint("Click to see every piece on the Sets tab.", C.faint)
	return tip
end

-- The specialization names of a class as small buttons: hover for the version's pieces, click to go to them
local function specChips(class, own)
	local chips = {}
	for n, v in ipairs(D.versions[class] or {}) do
		chips[#chips + 1] = { label = v.spec, tip = versionTip(class, n, own), pick = function() UI:ShowVersion(n) end }
	end
	return chips
end

-- Opens the Sets tab at one version of the class on show
function UI:ShowVersion(n)
	T05CalcDB.tab = "sets"
	self.setsFocus = n
	self.jump = true
	self.scroll:ScrollTo(0)
	self:Refresh()
end

-- The versions to show: the game's own on WoW Forever, and on Classic Era the one set there is
local function versionsOf(class)
	local list = D.versions[class]
	if list and #list > 0 then return list end
	local only = {}
	for i, slot in ipairs(D.slotOrder) do only[i] = { D.sets[class][slot][2] } end
	return { only }
end

function UI:SetsRows(r, z, rows)
	local class = r.class
	local set = D.sets[class]
	local list = versionsOf(class)
	local function add(s) rows[#rows + 1] = s end
	local stageOf = {}
	for s, stage in ipairs(D.stages) do
		for _, slot in ipairs(stage.slots) do stageOf[slot] = s end
	end

	add({ kind = "note", text = paint(#list > 1
		and "You pick one version at each turn-in, and every version costs the same. Hover a piece for its stats."
		or "This class has one version of each piece. Hover a piece for its stats.", C.muted) })

	-- the version the player has the most of is where the tab opens (when it was not asked for another)
	local owned, best, bestCount = {}, nil, 0
	for n, v in ipairs(list) do
		owned[n] = 0
		if r.own then
			for i = 1, #D.slotOrder do if T05:HasItem(v[i][1]) then owned[n] = owned[n] + 1 end end
		end
		if owned[n] > bestCount then best, bestCount = n, owned[n] end
	end
	local focus = self.setsFocus or best

	for n, v in ipairs(list) do
		add({ kind = "gap" })
		add({ kind = "section", anchor = (n == focus), text = (v.spec or set.t05) .. (v.role and paint("   " .. v.role, C.faint) or ""),
			c4 = r.own and paint(string.format("%d of %d", owned[n], #D.slotOrder), owned[n] == #D.slotOrder and C.green or C.muted) or nil,
			tip = v.spec and { v.spec .. (v.role and ("  ·  " .. v.role) or ""), "One of the versions the game offers at each turn-in." } or nil })
		for i, slot in ipairs(D.slotOrder) do
			local id = v[i][1]
			local have = r.own and T05:HasItem(id)
			add({ kind = "item", icon = id, quality = T05:ItemQuality(id), itemID = id, zebra = (i % 2 == 0),
				text = T05:ItemName(id),
				c1 = r.own and (have and (TICK .. paint(" have", C.green)) or paint("-", C.faint)) or "",
				c2 = paint(D.slotNames[slot], C.muted), c3 = paint("stage " .. stageOf[slot], C.faint),
				tip = { "Replaces " .. T05:ItemName(set[slot][1]) .. " (Tier 0)", paint("Turned in at stage " .. stageOf[slot] .. ".", C.faint) } })
		end
	end
end

---------------------------------------------------------------------------
-- Quests tab
---------------------------------------------------------------------------
-- A row for an item: what is needed, what you have, its price, what it costs
local function itemRow(id, qty, e, opts)
	opts = opts or {}
	local have = T05CalcDB.useInv and (T05:Count(id)) or 0
	local row = { kind = "item", icon = id, quality = T05:ItemQuality(id), itemID = id, indent = opts.indent, zebra = opts.zebra,
		text = qty .. "x " .. T05:ItemName(id) .. (opts.suffix or "") }
	if not e then e = { id = id, need = qty, have = have, missing = max(0, qty - have), src = "farm" } end
	local view = { id = id, need = qty, have = have, missing = max(0, qty - have), src = e.src, unit = e.unit, unitSrc = e.unitSrc,
		age = e.age, craft = e.craft, craftParts = e.craftParts, craftNpc = e.craftNpc, craftYield = e.craftYield, best = e.best,
		bestSrc = e.bestSrc, where = e.where, buyable = e.buyable, listPrice = e.listPrice, listSrc = e.listSrc, listAge = e.listAge }
	row.tip = priceTip(view)
	-- where to go for it (what you farm, and a vendor's goods), until it is turned in or you have enough
	local spot = D.items[id] and D.items[id].way
	if spot and not opts.done and view.missing > 0 then row.way = { npc = spot, faction = opts.faction } end
	row.c1 = opts.done and paint("turned in", C.faint) or haveText(have, qty)
	if opts.done then
		row.c2, row.c3, row.c4 = "", "", ""
	elseif e.src == "farm" then
		if e.buyable then row.c2 = paint(T05.PlainMoney(e.listPrice), C.faint) end   -- what the AH asks, which is not counted
		row.c4 = paint(e.buyable and "buy/farm" or "farm", C.faint)
	elseif e.src == "vendor" then
		row.c2 = paint(e.unitSrc == T05.VENDOR_SCANNED and "vendor" or "vendor (est.)", C.faint)
		row.c4 = money((e.unit or 0) * qty)
	else
		local craftWins = e.craft and e.bestSrc == "craft"
		row.c2 = e.unit and (craftWins and paint(T05.PlainMoney(e.unit), C.faint) or money(e.unit)) or paint("no price", C.amber)
		if D.items[id] and D.items[id].craft then
			row.c3 = e.craft and (craftWins and money(e.craft) or paint(T05.PlainMoney(e.craft), C.faint)) or paint("?", C.faint)
		end
		row.c4 = e.best and money(e.best * qty) or paint("?", C.faint)
	end
	if opts.done then row.dim = true end
	return row
end

-- A row for a T0 piece you turn in
local function pieceRow(p, opts)
	opts = opts or {}
	local name = T05:ItemName(p.t0)
	local row = { kind = "item", icon = p.t0, quality = T05:ItemQuality(p.t0), itemID = p.t0, indent = opts.indent, zebra = opts.zebra,
		text = name .. paint("  »  ", C.faint) .. paint(T05:ItemName(p.t05), C.muted), tip = pieceTip(p) }
	if opts.done then
		row.c1, row.c2, row.c4, row.dim = paint("turned in", C.faint), "", "", true
		return row
	end
	if opts.owned05 then
		row.c1 = paint("T0.5 ", C.green) .. TICK
	else
		row.c1 = p.have and (TICK .. paint(" have", C.green)) or paint("0/1", C.amber)
	end
	if p.have then
		row.c2, row.c4 = "", ""
	elseif p.bind == "BoP" then
		row.c2, row.c4 = paint("Bind on Pickup", C.faint), paint("drops", C.faint)
	elseif p.price then
		row.c2 = (p.boe and paint("BoE ", C.blue) or "") .. money(p.price)
		row.c4 = p.cost and money(p.cost) or paint("not counted", C.faint)
	else
		row.c2, row.c4 = paint("no listing", C.amber), paint("?", C.faint)
	end
	return row
end

function UI:QuestRows(r, z, rows)
	local class, faction = r.class, r.faction
	local set = D.sets[class]
	local byId = {}
	for _, e in ipairs(z.items) do byId[e.id] = e end
	local t0 = {}
	for _, p in ipairs(r.t0) do t0[p.t0] = p end
	local function add(s) rows[#rows + 1] = s end

	local currentFound = false
	local openStage
	for s = 1, #D.stages do
		if r.own and not r.prog.stageDone[s] then openStage = openStage or s end
	end
	for s, stage in ipairs(D.stages) do
		local st = r.stages[s]
		local done = r.own and r.prog.stageDone[s]
		local stageOpen = not done or self.open.stage[s]
		add({ kind = "gap" })
		add({ kind = "section", anchor = (s == openStage), text = string.format("Stage %d  ·  %s", s, stageName(stage.title)),
			c3 = done and paint(stageOpen and "done · hide" or "done · show", C.green)
				or paint(string.format("%d of %d quests", st.done, st.quests), C.muted),
			c4 = done and TICK or stageCost(z.stages[s]),
			toggle = done and function() self.open.stage[s] = not self.open.stage[s] end or nil,
			tip = { stage.title, "What the whole stage costs from scratch: " .. T05.PlainMoney(z.stages[s].cost),
				done and "Every quest of it is turned in. Click to show or hide them." or nil } })

		for qi, q in ipairs(stageOpen and stage.quests or {}) do
			local isDone = r.prog.done[s][qi]
			local key = s .. ":" .. qi
			local minimized = r.own and isDone and not self.open.quest[key]
			local state = "todo"
			if r.own then
				if isDone then
					state = "done"
				else
					local log = T05:QuestState(q, s, class, faction)
					if log == "ready" or log == "active" then
						state, currentFound = log, true               -- taken: the ? of a quest in the log, and no other is offered
					elseif not currentFound then
						state, currentFound = "available", true       -- the first quest not done, and not taken yet: the !
					end
				end
			end
			local ids = T05:QuestIDs(q, s, class, faction)
			local title = T05:QuestTitle(q, s, class, faction)
			local npc = T05:NPC(q.npc, faction)
			local tip = { title }
			if title ~= q.name then tip[#tip + 1] = paint(q.name, C.muted) end
			tip[#tip + 1] = paint("NPC: ", C.gold) .. (npc or "?")
			if q.gold then tip[#tip + 1] = paint("Gold to hand in: ", C.gold) .. T05.PlainMoney(q.gold) end
			if q.note then tip[#tip + 1] = q.note end
			tip[#tip + 1] = paint("Quest ID " .. table.concat(ids, ", "), C.faint)
			if r.own and isDone then tip[#tip + 1] = paint("Turned in. Click to show or hide what it asked for.", C.green) end
			add({ kind = "quest", state = state, tip = tip, npc = npc,
				text = isDone and paint(title, C.faint) or paint(title, (state == "available" or state == "ready") and C.gold or C.text),
				way = not (r.own and isDone) and { npc = q.npc, faction = faction } or nil,
				c4 = (r.own and isDone) and paint(minimized and "show" or "hide", C.faint) or (q.gold and money(q.gold) or nil),
				toggle = (r.own and isDone) and function() self.open.quest[key] = not self.open.quest[key] end or nil })

			if not minimized then   -- a turned-in quest shows only its own line until it is opened
				local zebra = false
				for _, it in ipairs(q.items or {}) do
					local id = T05:ResolveItem(it[1], faction)
					add(itemRow(id, it[2], byId[id], { indent = 1, done = isDone, zebra = zebra, faction = faction }))
					zebra = not zebra
				end

				if q.name == "Three Kings of Flame" and T05CalcDB.duke and D.hasDuke then
					for _, it in ipairs(D.dukeExtras) do
						add(itemRow(it[1], it[2], byId[it[1]], { indent = 1, done = isDone, zebra = zebra, faction = faction, suffix = paint(" (Duke)", C.faint) }))
						zebra = not zebra
					end
				end

				if q.choice then
					-- the version of the component depends on the class: yours first
					local mine = D.classComponents[class] and D.classComponents[class][q.component]
					local list = {}
					for _, opt in ipairs(q.choice) do
						if opt.item == mine then table.insert(list, 1, opt) else list[#list + 1] = opt end
					end
					for _, opt in ipairs(list) do
						local isMine = (opt.item == mine)
						local have = T05CalcDB.useInv and (T05:Count(opt.item)) or 0
						local spot = D.items[opt.item] and D.items[opt.item].way
						add({ kind = "item", indent = 1, zebra = zebra, icon = opt.item, quality = T05:ItemQuality(opt.item), itemID = opt.item,
							dim = not isMine, way = (isMine and not isDone and spot) and { npc = spot, faction = faction } or nil,
							text = (isMine and paint("For you:  ", C.gold) or paint("Other class:  ", C.faint))
								.. paint(T05:ItemName(opt.item), isMine and C.text or C.faint)
								.. ((isMine and not isDone and spot) and "" or paint("   " .. opt.where, C.faint)),   -- with a way button, the place is in the tooltips
							c1 = (isMine and not isDone) and haveText(have, 1) or "",
							c4 = isMine and paint((opt.boss:match("^(.-) %-") or opt.boss), C.muted) or nil,
							tip = { "Where: " .. opt.where, "The boss you summon next: " .. opt.boss,
								isMine and paint("The version for your class, according to the guides.", C.green) or paint("Another class's version.", C.faint) } })
						zebra = not zebra
					end
				end

				if q.ids == "CLASS" and q.t0 then
					if #(D.versions[class] or {}) > 1 then
						add({ kind = "note", indent = 1, text = paint("Reward by specialization:", C.gold), chips = specChips(class, r.own),
							tip = { "Specialization versions (WoW Forever)", "Hover a name to see that version's pieces, click it to see them on the Sets tab.",
								"The cost is the same whichever version you pick." } })
					end
					for _, slot in ipairs(q.t0) do
						local p = t0[set[slot][1]] or { t0 = set[slot][1], t05 = set[slot][2], slot = slot, stage = s, have = false, bind = T05:BindType(set[slot][1]) }
						local owned05 = r.own and T05:Has05(class, slot)
						add(pieceRow(p, { indent = 1, zebra = zebra, owned05 = owned05, done = isDone }))
						zebra = not zebra
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Shopping list tab
---------------------------------------------------------------------------
function UI:ShoppingRows(r, z, rows)
	local function add(s) rows[#rows + 1] = s end
	add({ kind = "actions" })           -- room for the two buttons above the list
	add({ kind = "note", text = paint("Of the AH and craft prices, the brighter one is the cheaper, and it is the one counted. Hover a row for details.", C.muted) })

	local groups = {
		{ src = "ah", title = "Buy at the auction house" },
		{ src = "t0", title = "T0 pieces to turn in" },
		{ src = "vendor", title = "Buy from vendors" },
		{ src = "farm", title = "Quest items and loot to collect" },
	}
	for _, g in ipairs(groups) do
		local list, sum = {}, 0
		if g.src == "t0" then
			for _, p in ipairs(r.t0) do list[#list + 1] = p; sum = sum + (p.cost or 0) end
		else
			for _, e in ipairs(r.items) do
				if e.src == g.src then list[#list + 1] = e; sum = sum + (e.total or 0) end
			end
		end
		if #list > 0 then
			add({ kind = "gap" })
			add({ kind = "section", text = g.title .. paint("   " .. #list, C.faint) })
			local zebra = false
			for _, e in ipairs(list) do
				if g.src == "t0" then
					add(pieceRow(e, { zebra = zebra }))
				else
					local row = itemRow(e.id, e.need, e, { zebra = zebra, faction = r.faction, suffix = paint("   stage " .. e.stage, C.faint) })
					row.c1 = haveText(e.have, e.need)
					row.tip = priceTip(e)
					if e.src ~= "farm" then
						if e.missing == 0 then
							row.dim = true
							row.c4 = paint("have enough", C.green)
						elseif e.total then
							row.c4 = money(e.total)
						end
					end
					add(row)
				end
				zebra = not zebra
			end
			if g.src ~= "farm" then add({ kind = "subtotal", text = "Total", c4 = money(sum) }) end   -- what you farm has no price
		end
	end

	add({ kind = "gap" })
	add({ kind = "total", text = "Still to pay", c4 = money(r.totalBest),
		tip = { "Still to pay", "Quest gold: " .. T05.PlainMoney(r.questGold), "Vendors: " .. T05.PlainMoney(r.vendorGold),
			"Auction house (the cheaper of buying and crafting): " .. T05.PlainMoney(r.ahBest),
			"T0 pieces on the AH: " .. T05.PlainMoney(r.t0Gold),
			"If you bought every material instead of crafting: " .. T05.PlainMoney(r.totalBuy) } })
	if r.ahBuy > r.ahBest then
		add({ kind = "note", text = paint("Crafting instead of buying saves " .. T05.PlainMoney(r.ahBuy - r.ahBest) .. ".", C.green) })
	end
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
function UI:Toggle()
	self:Create()
	if self.frame:IsShown() then self.frame:Hide() else self.frame:Show() end
end

function UI:Refresh()
	if not self.frame then return end
	local class, faction = T05.viewClass or T05:PlayerClass(), T05.viewFaction or T05:PlayerFaction()
	if not D.sets[class] then class = "WARRIOR" end
	T05.viewClass, T05.viewFaction = class, faction
	self.accent = Kit.classColor(class)

	T05.lastAtrError = nil
	local r, z = T05:Report(class, faction)
	T05.lastRead = date and date("%H:%M:%S") or "?"
	self.report = r
	self:UpdateChrome(r, z)

	local tab = currentTab()
	self.shopButtons.search:Hide()
	self.shopButtons.save:Hide()
	if tab == "overview" then
		self.list:Hide()
		self.head:Hide()
		self.ov.root:Show()
		self.scroll:SetContentHeight(max(OVERVIEW_H, self:UpdateOverview(r, z)))
	else
		self.ov.root:Hide()
		self.list:Show()
		self:UpdateHead(tab)
		local rows = {}
		if tab == "quests" then self:QuestRows(r, z, rows)
			elseif tab == "sets" then self:SetsRows(r, z, rows)
			else self:ShoppingRows(r, z, rows) end
		self:SetRows(rows)
		if tab == "shopping" then
			self.shopButtons.search:Show()
			self.shopButtons.save:Show()
			self:UpdateShopButtons(r)
		end
		-- the Quests tab opens at the stage you are on, not at stage 1 (but a refresh while you read does not move it)
		if self.jump and (tab == "quests" or tab == "sets") and self.anchorY then self.scroll:ScrollTo(self.anchorY - HEAD_H - 6) end
	end
	self.jump, self.setsFocus = false, nil

	-- rows and tiles are reused, so a tooltip that is open now describes whatever was in that row a moment ago
	local owner = GameTooltip:IsShown() and GameTooltip:GetOwner()
	if owner and owner.hoverable then
		if owner:IsVisible() and (owner.itemID or owner.tip) then rowEnter(owner) else GameTooltip:Hide() end
	elseif owner and not owner:IsVisible() then
		GameTooltip:Hide()                  -- a button (a way button, a specialization) that went with the rows it was on
	end
end
