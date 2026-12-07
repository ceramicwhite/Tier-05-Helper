-- T05Calc - Interface kit: the look (colors and fonts) and the few widgets the window is built from.
-- Nothing here needs a Blizzard template: every surface is a colored texture, so the window looks the same in every client.

local ADDON, T05 = ...

local Kit = {}
T05.Kit = Kit

local floor, max, min = math.floor, math.max, math.min

---------------------------------------------------------------------------
-- Colors: ink-blue surfaces, warm off-white text, gold for money. The accent is the class color of the set on show.
---------------------------------------------------------------------------
local C = {
	bg     = { 0.055, 0.063, 0.086 },
	card   = { 0.098, 0.114, 0.153 },
	raised = { 0.145, 0.165, 0.216 },
	line   = { 0.200, 0.230, 0.300 },
	text   = { 0.910, 0.900, 0.860 },
	muted  = { 0.580, 0.610, 0.680 },
	faint  = { 0.400, 0.430, 0.500 },
	gold   = { 1.000, 0.820, 0.300 },
	silver = { 0.780, 0.800, 0.840 },
	copper = { 0.800, 0.520, 0.320 },
	green  = { 0.360, 0.820, 0.490 },
	amber  = { 0.960, 0.660, 0.230 },
	red    = { 0.920, 0.380, 0.380 },
	blue   = { 0.380, 0.650, 1.000 },
	violet = { 0.690, 0.500, 0.940 },
	teal   = { 0.250, 0.820, 0.700 },
}
Kit.C = C

function Kit.hex(c)
	return string.format("|cff%02x%02x%02x", floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5))
end

function Kit.paint(text, c) return Kit.hex(c) .. text .. "|r" end

-- The set's class color, as { r, g, b }
function Kit.classColor(token)
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
	if c and c.r then return { c.r, c.g, c.b } end
	return { C.gold[1], C.gold[2], C.gold[3] }
end

local QUALITY = {
	[0] = { 0.62, 0.62, 0.62 }, [1] = { 0.88, 0.88, 0.88 }, [2] = { 0.12, 1.00, 0.00 },
	[3] = { 0.00, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1.00, 0.50, 0.00 },
}
function Kit.qualityColor(q)
	local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c and c.r then return { c.r, c.g, c.b } end
	return QUALITY[q] or C.line
end

---------------------------------------------------------------------------
-- Fonts. Numbers use Arial Narrow where the client has Latin letters, so columns of figures line up and stay narrow.
---------------------------------------------------------------------------
local BODY = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local LATIN = { enUS = true, enGB = true, deDE = true, frFR = true, esES = true, esMX = true, itIT = true, ptBR = true }
local NUMS = LATIN[GetLocale and GetLocale() or "enUS"] and "Fonts\\ARIALN.TTF" or BODY

local function makeFont(name, path, size, flags)
	local font = CreateFont(name)
	if font:SetFont(path, size, flags or "") == false then font:SetFont(BODY, size, flags or "") end
	font:SetShadowColor(0, 0, 0, 0.7)
	font:SetShadowOffset(1, -1)
	return font
end

Kit.fonts = {
	body    = makeFont("T05FontBody", BODY, 12),
	small   = makeFont("T05FontSmall", BODY, 11),
	section = makeFont("T05FontSection", BODY, 14),
	title   = makeFont("T05FontTitle", BODY, 20),
	hero    = makeFont("T05FontHero", NUMS, 36),
	num     = makeFont("T05FontNum", NUMS, 13),
	numBig  = makeFont("T05FontNumBig", NUMS, 15),
}

---------------------------------------------------------------------------
-- Money: 3,214g 52s, in gold and silver letters
---------------------------------------------------------------------------
local function comma(n)
	local s = tostring(floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
Kit.comma = comma

-- "3,214g" from 1,000 gold up, "214g 52s" below that, "52s 10c" under one gold. nil for no price.
function Kit.money(copper)
	if type(copper) ~= "number" then return Kit.paint("-", C.faint) end
	local c = floor(copper + 0.5)
	local g, s, cu = floor(c / 10000), floor((c % 10000) / 100), c % 100
	local out = {}
	if g > 0 then out[#out + 1] = Kit.paint(comma(g), C.gold) .. Kit.paint("g", C.copper) end
	if s > 0 and g < 1000 then out[#out + 1] = Kit.paint(s, C.silver) .. Kit.paint("s", C.faint) end
	if cu > 0 and g == 0 then out[#out + 1] = Kit.paint(cu, C.copper) .. Kit.paint("c", C.faint) end
	if #out == 0 then return Kit.paint("0", C.gold) .. Kit.paint("g", C.copper) end
	return table.concat(out, " ")
end

-- The headline figure: gold and silver only, in the number's own large type. (The game's coin textures are small pictures: blown up
-- to the size of this figure they come out blurred and far bigger than the digits, so the letters do the job, as everywhere else.)
function Kit.moneyBig(copper)
	local c = floor((copper or 0) + 0.5)
	local g, s = floor(c / 10000), floor((c % 10000) / 100)
	local gold = Kit.paint(comma(g), C.gold) .. Kit.paint("g", C.copper)
	local silver = Kit.paint(s, C.silver) .. Kit.paint("s", C.faint)
	if g >= 1000 or (g > 0 and s == 0) then return gold end
	if g > 0 then return gold .. " " .. silver end
	return silver
end

---------------------------------------------------------------------------
-- Surfaces
---------------------------------------------------------------------------
function Kit.Fill(parent, c, a, layer)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND")
	t:SetColorTexture(c[1], c[2], c[3], a or 1)
	return t
end

-- A one-pixel outline made of four textures; returns them so a state can recolor them.
function Kit.Border(frame, c, a)
	local edges = {}
	for i, spec in ipairs({
		{ "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
		{ "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil },
	}) do
		local t = Kit.Fill(frame, c, a, "BORDER")
		t:SetPoint(spec[1])
		t:SetPoint(spec[2])
		if spec[3] then t:SetWidth(spec[3]) else t:SetHeight(spec[4]) end
		edges[i] = t
	end
	function edges.SetColor(self, col, alpha)
		for i = 1, 4 do self[i]:SetColorTexture(col[1], col[2], col[3], alpha or 1) end
	end
	return edges
end

function Kit.Card(parent, w, h)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)
	f.bg = Kit.Fill(f, C.card)
	f.bg:SetAllPoints()
	f.edge = Kit.Border(f, C.line, 0.9)
	return f
end

function Kit.Text(parent, font, color, justify, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs:SetFontObject(font or Kit.fonts.body)
	local c = color or C.text
	fs:SetTextColor(c[1], c[2], c[3], 1)
	fs:SetJustifyH(justify or "LEFT")
	fs:SetJustifyV("MIDDLE")
	return fs
end

-- One line that is cut short rather than wrapped
function Kit.Line(parent, font, color, justify, width)
	local fs = Kit.Text(parent, font, color, justify)
	if width then fs:SetWidth(width) end
	fs:SetWordWrap(false)
	fs:SetMaxLines(1)
	return fs
end

---------------------------------------------------------------------------
-- Tooltips: spec = { title, line, line, ... }; lines may carry color codes
---------------------------------------------------------------------------
function Kit.ShowTip(owner, spec, anchor)
	if not spec then return end
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	GameTooltip:SetText(spec[1] or "", 1, 0.82, 0, 1, true)
	for i = 2, #spec do GameTooltip:AddLine(spec[i], 1, 1, 1, true) end
	GameTooltip:Show()
end

function Kit.HideTip() GameTooltip:Hide() end

function Kit.TipOn(frame, getSpec, anchor)
	frame:SetScript("OnEnter", function(self)
		local spec = type(getSpec) == "function" and getSpec(self) or getSpec
		Kit.ShowTip(self, spec, anchor)
	end)
	frame:SetScript("OnLeave", Kit.HideTip)
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------
-- A flat button: label, a hover wash, and an optional underline when it is the current choice.
function Kit.Button(parent, w, h, label, font, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	b:RegisterForClicks("LeftButtonUp")
	b.wash = Kit.Fill(b, { 1, 1, 1 }, 0)
	b.wash:SetAllPoints()
	b.label = Kit.Text(b, font or Kit.fonts.body, C.muted, "CENTER")
	b.label:SetPoint("CENTER")
	b.label:SetText(label or "")
	b.under = Kit.Fill(b, C.gold, 0, "ARTWORK")
	b.under:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.under:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
	b.under:SetHeight(2)
	b:SetScript("OnEnter", function(self)
		self.wash:SetColorTexture(1, 1, 1, 0.07)
		if self.tip then Kit.ShowTip(self, self.tip, "ANCHOR_BOTTOM") end
	end)
	b:SetScript("OnLeave", function(self)
		self.wash:SetColorTexture(1, 1, 1, 0)
		Kit.HideTip()
	end)
	if onClick then b:SetScript("OnClick", onClick) end
	function b:SetLabel(text, color)
		self.label:SetText(text)
		if color then self.label:SetTextColor(color[1], color[2], color[3], 1) end
	end
	-- active: the current tab or choice (text bright, underline in `accent`)
	function b:SetActive(on, accent)
		local c = on and C.text or C.muted
		self.label:SetTextColor(c[1], c[2], c[3], 1)
		local u = accent or C.gold
		self.under:SetColorTexture(u[1], u[2], u[3], on and 1 or 0)
	end
	return b
end

-- A switch with a label: `get()` says whether it is on, `set(on)` is called when it is clicked.
function Kit.Toggle(parent, label, tip, get, set)
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp")
	b.box = Kit.Fill(b, C.raised)
	b.box:SetSize(14, 14)
	b.box:SetPoint("LEFT", b, "LEFT", 0, 0)
	b.boxEdge = Kit.Border(b, C.line, 1)
	for i = 1, 4 do b.boxEdge[i]:ClearAllPoints() end
	-- the outline is drawn around the box, not around the whole button
	b.boxEdge[1]:SetPoint("TOPLEFT", b.box, "TOPLEFT"); b.boxEdge[1]:SetPoint("TOPRIGHT", b.box, "TOPRIGHT")
	b.boxEdge[2]:SetPoint("BOTTOMLEFT", b.box, "BOTTOMLEFT"); b.boxEdge[2]:SetPoint("BOTTOMRIGHT", b.box, "BOTTOMRIGHT")
	b.boxEdge[3]:SetPoint("TOPLEFT", b.box, "TOPLEFT"); b.boxEdge[3]:SetPoint("BOTTOMLEFT", b.box, "BOTTOMLEFT")
	b.boxEdge[4]:SetPoint("TOPRIGHT", b.box, "TOPRIGHT"); b.boxEdge[4]:SetPoint("BOTTOMRIGHT", b.box, "BOTTOMRIGHT")
	b.mark = Kit.Fill(b, C.gold, 1, "ARTWORK")
	b.mark:SetSize(8, 8)
	b.mark:SetPoint("CENTER", b.box, "CENTER")
	b.text = Kit.Text(b, Kit.fonts.small, C.muted)
	b.text:SetPoint("LEFT", b.box, "RIGHT", 7, 0)
	b.text:SetText(label)
	b:SetSize(14 + 7 + max(20, b.text:GetStringWidth()) + 4, 22)
	function b:Update(accent)
		local on = get() and true or false
		local a = accent or C.gold
		self.mark:SetColorTexture(a[1], a[2], a[3], on and 1 or 0)
		local t = on and C.text or C.muted
		self.text:SetTextColor(t[1], t[2], t[3], 1)
		self.boxEdge:SetColor(on and a or C.line, 1)
	end
	b:SetScript("OnClick", function(self) set(not get()) end)
	b:SetScript("OnEnter", function(self) Kit.ShowTip(self, { label, tip }, "ANCHOR_TOP") end)
	b:SetScript("OnLeave", Kit.HideTip)
	return b
end

---------------------------------------------------------------------------
-- Item icon with a border in the item's quality color
---------------------------------------------------------------------------
function Kit.ItemIcon(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.border = Kit.Fill(f, C.line, 1, "BACKGROUND")
	f.border:SetAllPoints()
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
	f.tex:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
	f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	function f:SetItem(id, quality, dim)
		self.tex:SetTexture(T05:ItemIcon(id))
		local c = Kit.qualityColor(quality)
		self.border:SetColorTexture(c[1], c[2], c[3], quality and 1 or 0.6)
		local v = dim and 0.55 or 1
		self.tex:SetVertexColor(v, v, v, 1)
	end
	return f
end

---------------------------------------------------------------------------
-- Scrolling: a scroll frame with the mouse wheel and a slim bar that can be dragged.
-- The content's height is told to it (SetContentHeight), so nothing depends on when the game updates its own range.
---------------------------------------------------------------------------
function Kit.Scroll(parent, contentWidth)
	local sf = CreateFrame("ScrollFrame", nil, parent)
	local content = CreateFrame("Frame", nil, sf)
	content:SetSize(contentWidth, 1)
	sf:SetScrollChild(content)
	sf.content, sf.contentHeight = content, 1

	local bar = CreateFrame("Frame", nil, parent)
	bar:SetWidth(6)
	bar:SetPoint("TOPLEFT", sf, "TOPRIGHT", 8, 0)
	bar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 8, 0)
	bar.track = Kit.Fill(bar, C.line, 0.45)
	bar.track:SetAllPoints()
	local thumb = CreateFrame("Button", nil, bar)
	thumb:SetWidth(6)
	thumb.fill = Kit.Fill(thumb, C.muted, 0.85, "ARTWORK")
	thumb.fill:SetAllPoints()
	sf.bar, sf.thumb = bar, thumb

	local function range() return max(0, sf.contentHeight - sf:GetHeight()) end

	local function sync()
		local r, view = range(), sf:GetHeight()
		if r <= 0 or view <= 0 then bar:Hide(); return end
		bar:Show()
		local track = bar:GetHeight()
		local h = max(28, track * view / sf.contentHeight)
		thumb:SetHeight(h)
		thumb:ClearAllPoints()
		thumb:SetPoint("TOP", bar, "TOP", 0, -((track - h) * sf:GetVerticalScroll() / r))
	end

	function sf:ScrollTo(v)
		self:SetVerticalScroll(max(0, min(range(), v)))
		sync()
	end

	function sf:SetContentHeight(h)
		self.contentHeight = max(1, h)
		content:SetHeight(self.contentHeight)
		self:UpdateScrollChildRect()   -- the game's own range is brought up to date now, not a frame later, so a scroll just after clamps right
		if self:GetVerticalScroll() > range() then self:SetVerticalScroll(range()) end
		sync()
	end

	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(self, delta) self:ScrollTo(self:GetVerticalScroll() - delta * 54) end)
	sf:SetScript("OnVerticalScroll", sync)
	sf:SetScript("OnSizeChanged", function(self) self:ScrollTo(self:GetVerticalScroll()) end)   -- a taller window ends the list sooner

	thumb:SetScript("OnMouseDown", function(self)
		local _, y = GetCursorPosition()
		self.startY, self.startScroll = y / self:GetEffectiveScale(), sf:GetVerticalScroll()
		self:SetScript("OnUpdate", function(s)
			-- the button can be let go while the bar is hidden or off the thumb, and then no OnMouseUp comes
			if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then s:SetScript("OnUpdate", nil); return end
			local _, cy = GetCursorPosition()
			local travel = bar:GetHeight() - s:GetHeight()
			if travel > 0 then
				sf:ScrollTo(s.startScroll + (s.startY - cy / s:GetEffectiveScale()) / travel * range())
			end
		end)
	end)
	thumb:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
	return sf
end
