-- T05Calc - Interface: window with Summary / Quests / Items tabs

local ADDON, T05 = ...
local D = T05.Data
local API = T05.API

local UI = {}
T05.UI = UI

local WIDTH, HEIGHT = 900, 580
local ROW_H = 18
local CONTENT_W = WIDTH - 52

local ICON_OK   = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
local ICON_NO   = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14|t"
local ICON_WAIT = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:14:14|t"
local DOT       = "|cff777777·|r"

local GREEN, ORANGE, GREY, GOLD, WHITE = "|cff40ff40", "|cffffa040", "|cff9d9d9d", "|cffffd100", "|cffffffff"

local TABS = {
	{ key = "summary", label = "Summary" },
	{ key = "quests", label = "Quests" },
	{ key = "items", label = "Items" },
}

---------------------------------------------------------------------------
-- Rows (reused)
---------------------------------------------------------------------------
local function rowOnEnter(self)
	if not (self.itemID or self.tip) then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if self.itemID then
		if GameTooltip.SetItemByID then
			GameTooltip:SetItemByID(self.itemID)
		else
			GameTooltip:SetHyperlink("item:" .. self.itemID)
		end
		if self.tip then
			GameTooltip:AddLine(" ")
			for _, l in ipairs(self.tip) do GameTooltip:AddLine(l, 1, 1, 1, true) end
		end
	else
		GameTooltip:SetText(self.tip[1], 1, 0.82, 0, 1, true)
		for i = 2, #self.tip do GameTooltip:AddLine(self.tip[i], 1, 1, 1, true) end
	end
	GameTooltip:Show()
end

local function rowOnLeave() GameTooltip:Hide() end

local function rowOnClick(self)
	if self.itemID and IsShiftKeyDown() then
		local _, link = API.GetItemInfo(self.itemID)
		local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
		if link and insert then insert(link) end
	end
end

function UI:GetRow(i)
	self.rows = self.rows or {}
	local row = self.rows[i]
	if row then return row end
	row = CreateFrame("Button", nil, self.content)
	row:SetHeight(ROW_H)
	row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -(i - 1) * ROW_H)
	row:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row:RegisterForClicks("LeftButtonUp")
	row:SetScript("OnEnter", rowOnEnter)
	row:SetScript("OnLeave", rowOnLeave)
	row:SetScript("OnClick", rowOnClick)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)

	row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.text:SetJustifyH("LEFT")
	if row.text.SetWordWrap then row.text:SetWordWrap(false) end

	local function col(rightEdge, width)
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetJustifyH("RIGHT")
		fs:SetWidth(width)
		fs:SetPoint("RIGHT", row, "LEFT", rightEdge, 0)
		if fs.SetWordWrap then fs:SetWordWrap(false) end
		return fs
	end
	row.c3 = col(CONTENT_W - 4, 110)   -- cost used
	row.cm = col(CONTENT_W - 118, 110) -- cost at AH price (quantity x AH price)
	row.cf = col(CONTENT_W - 232, 95)  -- crafting cost (per unit)
	row.c2 = col(CONTENT_W - 331, 95)  -- item AH price (per unit)
	row.c1 = col(CONTENT_W - 430, 60)  -- owned / required

	self.rows[i] = row
	return row
end

-- spec: { text, icon, c1, c2, c3, indent, itemID, tip, font }
function UI:SetRows(specs)
	for i, s in ipairs(specs) do
		local row = self:GetRow(i)
		local x = 4 + (s.indent or 0) * 14
		row.icon:ClearAllPoints()
		if s.icon then
			row.icon:SetPoint("LEFT", row, "LEFT", x, 0)
			row.icon:SetTexture(s.icon)
			row.icon:Show()
			x = x + 20
		else
			row.icon:Hide()
		end
		row.text:SetFontObject(s.font or GameFontHighlightSmall)
		row.text:ClearAllPoints()
		row.text:SetPoint("LEFT", row, "LEFT", x, 0)
		local right = s.wide and (CONTENT_W - 8) or (s.c1 and (CONTENT_W - 494)) or (s.c2 and (CONTENT_W - 430))
			or (s.cf and (CONTENT_W - 331)) or (s.cm and (CONTENT_W - 232)) or (CONTENT_W - 118)
		row.text:SetWidth(math.max(40, right - x))
		row.text:SetText(s.text or "")
		row.c1:SetText(s.c1 or "")
		row.c2:SetText(s.c2 or "")
		row.c3:SetText(s.c3 or "")
		row.cf:SetText(s.cf or "")
		row.cm:SetText(s.cm or "")
		row.itemID = s.itemID
		row.tip = s.tip
		row:EnableMouse((s.itemID or s.tip) and true or false)
		row:Show()
	end
	for i = #specs + 1, #(self.rows or {}) do self.rows[i]:Hide() end
	self.content:SetHeight(math.max(1, #specs * ROW_H))
end

---------------------------------------------------------------------------
-- Window construction
---------------------------------------------------------------------------
function UI:Create()
	if self.frame then return end
	local db = T05CalcDB

	-- inherited templates, with a fallback if a client version no longer has them
	local ok, f = pcall(CreateFrame, "Frame", "T05CalcFrame", UIParent, "BasicFrameTemplateWithInset")
	if not ok or not f then
		f = CreateFrame("Frame", "T05CalcFrame", UIParent, "BackdropTemplate")
		if f.SetBackdrop then
			f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
				insets = { left = 8, right = 8, top = 8, bottom = 8 } })
		end
		local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
	end
	self.frame = f
	f:SetSize(WIDTH, HEIGHT)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, rel, x, y = self:GetPoint()
		T05CalcDB.pos = { point, rel, x, y }
	end)
	if db.pos then
		f:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
	else
		f:SetPoint("CENTER")
	end
	f:Hide()
	f:SetScript("OnShow", function() UI:Refresh() end)
	tinsert(UISpecialFrames, "T05CalcFrame")

	local title = (type(f.TitleText) == "table") and f.TitleText
	if not title then
		title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		title:SetPoint("TOP", f, "TOP", 0, -5)
	end
	title:SetText("T0.5 - Costs, quests and items  |cff9d9d9d" .. (D.isForever and "WoW Forever" or "Classic")
		.. " · v" .. T05.version .. "|r")

	-- Class selection
	self.classButtons = {}
	for i, token in ipairs(D.classOrder) do
		local b = CreateFrame("Button", nil, f)
		b:SetSize(26, 26)
		b:SetPoint("TOPLEFT", f, "TOPLEFT", 14 + (i - 1) * 31, -30)
		b.sel = b:CreateTexture(nil, "BACKGROUND")
		b.sel:SetPoint("TOPLEFT", -2, 2)
		b.sel:SetPoint("BOTTOMRIGHT", 2, -2)
		b.sel:SetColorTexture(1, 0.82, 0, 0.9)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[token]
		if coords then
			b.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
			b.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
		else
			b.icon:SetColorTexture(0.2, 0.2, 0.2, 1)
			local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			fs:SetPoint("CENTER")
			fs:SetText(token:sub(1, 2))
		end
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b:SetScript("OnClick", function()
			T05.viewClass = token
			UI:Refresh()
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText("|c" .. T05:ClassColor(token) .. T05:ClassName(token) .. "|r")
			GameTooltip:AddLine(D.sets[token].t0 .. " » " .. D.sets[token].t05, 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", rowOnLeave)
		self.classButtons[token] = b
	end

	local fb = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	fb:SetSize(84, 22)
	fb:SetPoint("TOPLEFT", f, "TOPLEFT", 14 + #D.classOrder * 31 + 8, -32)
	fb:SetScript("OnClick", function()
		T05.viewFaction = (T05.viewFaction == "A") and "H" or "A"
		UI:Refresh()
	end)
	self.factionButton = fb

	local rb = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	rb:SetSize(84, 22)
	rb:SetPoint("LEFT", fb, "RIGHT", 6, 0)
	rb:SetText("Refresh")
	rb:SetScript("OnClick", function() UI:Refresh() end)

	local mb = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	mb:SetSize(84, 22)
	mb:SetPoint("LEFT", rb, "RIGHT", 6, 0)
	mb:SetText("Me")
	mb:SetScript("OnClick", function()
		T05.viewClass, T05.viewFaction = T05:PlayerClass(), T05:PlayerFaction()
		UI:Refresh()
	end)

	-- Tabs
	self.tabButtons = {}
	for i, t in ipairs(TABS) do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(90, 22)
		b:SetPoint("TOPLEFT", f, "TOPLEFT", 14 + (i - 1) * 94, -64)
		b:SetText(t.label)
		b:SetScript("OnClick", function()
			T05CalcDB.tab = t.key
			UI.scroll:SetVerticalScroll(0)
			UI:Refresh()
		end)
		self.tabButtons[t.key] = b
	end

	-- Options
	local function check(label, x, key, tip)
		local c = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
		c:SetSize(22, 22)
		c:SetPoint("TOPLEFT", f, "TOPLEFT", x, -64)
		local fs = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
		fs:SetText(label)
		c:SetScript("OnClick", function(self)
			T05CalcDB[key] = self:GetChecked() and true or false
			UI:Refresh()
		end)
		c:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText(label)
			GameTooltip:AddLine(tip, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		c:SetScript("OnLeave", rowOnLeave)
		return c
	end
	self.checkInv = check("Deduct my inventory", 310, "useInv",
		"Items in your bags and bank (remembered on every bank visit) are deducted from the amount left to pay.")
	self.checkDuke = check("I summon the Duke myself", 480, "duke",
		"Adds the Twilight Trappings set, 3 Abyssal Crests, the medallion's Large Brilliant Shard and the Signet of Beckoning: Fire.")
	if not D.hasDuke then self.checkDuke:Hide() end -- Forever: no more Duke of Cynders
	self.checkAH = check("AH prices only", D.hasDuke and 660 or 480, "ahOnly",
		"Counts craftable items at the AH price of the finished item, without crafting them (useful if you lack the profession or it has a cooldown, like Mooncloth).")

	-- Scroll area
	local okS, sf = pcall(CreateFrame, "ScrollFrame", "T05CalcScroll", f, "UIPanelScrollFrameTemplate")
	if not okS or not sf then sf = CreateFrame("ScrollFrame", "T05CalcScroll2", f) end
	if not (sf.ScrollBar or _G["T05CalcScrollScrollBar"]) then
		-- no scrollbar provided by the template: scroll with the mouse wheel
		sf:EnableMouseWheel(true)
		sf:SetScript("OnMouseWheel", function(self, delta)
			local maxScroll = math.max(0, UI.content:GetHeight() - self:GetHeight())
			local v = math.min(maxScroll, math.max(0, self:GetVerticalScroll() - delta * ROW_H * 3))
			self:SetVerticalScroll(v)
		end)
	end
	sf:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -94)
	sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -32, 10)
	local content = CreateFrame("Frame", nil, sf)
	content:SetSize(CONTENT_W, 1)
	sf:SetScrollChild(content)
	self.scroll, self.content = sf, content
end

function UI:Toggle()
	self:Create()
	if self.frame:IsShown() then self.frame:Hide() else self.frame:Show() end
end

---------------------------------------------------------------------------
-- Display helpers
---------------------------------------------------------------------------
local function haveText(have, need)
	local color = (have >= need) and GREEN or ORANGE
	return color .. have .. "/" .. need .. "|r"
end

local function money(c) return T05:Money(c) end

local function priceTip(e)
	local tip = {}
	if e.where then tip[#tip + 1] = GOLD .. "Where:|r " .. e.where end
	tip[#tip + 1] = string.format("Required: %d  ·  owned: %d  ·  missing: %d", e.need, e.have, e.missing)
	if e.src == "ah" then
		if e.unit then
			local age = e.age and (e.age == 0 and " (scanned today)" or string.format(" (scanned %d day(s) ago)", e.age)) or ""
			tip[#tip + 1] = "AH buyout (" .. (e.unitSrc or "?") .. "): " .. money(e.unit) .. age
		else
			tip[#tip + 1] = ORANGE .. "No AH price: run an Auctionator scan.|r"
		end
		if e.craft then
			tip[#tip + 1] = "Crafting: " .. money(e.craft) .. " each" .. (e.craftNpc and "  + vendor vial" or "")
				.. ((e.craftYield or 1) > 1 and string.format(" (%d per craft)", e.craftYield) or "")
			for _, p in ipairs(e.craftParts) do
				local name = T05:ItemName(p.id)
				if p.npc then
					tip[#tip + 1] = string.format("   %dx %s (vendor)", p.qty, name)
				else
					tip[#tip + 1] = string.format("   %dx %s at %s%s", p.qty, name, money(p.unit), p.crafted and " (crafted)" or "")
				end
			end
		elseif D.items[e.id] and D.items[e.id].craft then
			tip[#tip + 1] = GREY .. "Crafting: a reagent has no price.|r"
		end
		if e.bestSrc == "craft" then tip[#tip + 1] = GREEN .. "» Cheaper to craft.|r" end
	elseif e.src == "vendor" then
		tip[#tip + 1] = (e.unitSrc or "Vendor") .. ": " .. money(e.unit or 0)
		if e.unitSrc ~= T05.VENDOR_SCANNED then
			tip[#tip + 1] = GREY .. "Open the merchant window once to capture the exact price.|r"
		end
	else
		tip[#tip + 1] = GREY .. "Quest item or loot: collect it yourself.|r"
	end
	tip[#tip + 1] = GREY .. "Shift+click: link in chat|r"
	return tip
end

-- AH price of the item itself (already crafted), green if it's the cheapest
local function unitText(e)
	if e.src == "farm" then return GREY .. "farm|r" end
	if e.src == "vendor" then return money(e.unit or 0) end
	if not e.unit then return GREY .. "no price|r" end
	local s = money(e.unit)
	if e.craft and e.bestSrc == "buy" then s = GREEN .. s .. "|r" end
	return s
end

-- Cost to craft one unit, green if it's the cheapest
local function craftText(e)
	local info = D.items[e.id]
	if not (info and info.craft) or e.src ~= "ah" then return nil end
	if not e.craft then return GREY .. "?|r" end
	local s = money(e.craft)
	if e.unit and e.bestSrc == "craft" then s = GREEN .. s .. "|r" end
	if T05CalcDB.ahOnly then s = GREY .. T05.PlainMoney(e.craft) .. "|r" end
	return s
end

-- Cost of a quantity at the item's AH price
local function ahCost(e, qty)
	if e.src ~= "ah" or not e.unit or not qty or qty <= 0 then return nil end
	return money(e.unit * qty)
end

---------------------------------------------------------------------------
-- Summary tab
---------------------------------------------------------------------------
function UI:BuildSummary(r, z, rows)
	local class, faction = r.class, r.faction
	local set = D.sets[class]
	local function add(s) rows[#rows + 1] = s end

	add({ text = "|c" .. T05:ClassColor(class) .. set.t05 .. "|r  " .. GREY .. "(" .. set.t0 .. " » T0.5)|r",
		font = GameFontNormal, wide = true })
	local fname = (faction == "H") and "Horde" or "Alliance"
	if r.own then
		local current
		for s = 1, #D.stages do
			if not r.prog.stageDone[s] then current = s; break end
		end
		add({ text = string.format("%s · %s · %d/8 T0.5 pieces · %s", T05:ClassName(class), fname, r.prog.owned,
			current and ("in progress: " .. D.stages[current].title) or (GREEN .. "set complete!|r")), wide = true })
	else
		add({ text = string.format("%s · %s · %splanning mode (not your character)|r", T05:ClassName(class),
			fname, GREY), wide = true })
	end
	add({ text = "" })

	add({ text = "Total cost from scratch", font = GameFontNormal, c3 = money(z.totalBest),
		tip = { "Total cost from scratch", "All quests, no items owned.",
			"AH materials at the best price (buy or craft, based on the last Auctionator scan)." } })
	add({ text = "Gold required by quests (20g + 40g)", indent = 1, c3 = money(z.questGold) })
	add({ text = "Vendor purchases: Fel Elemental Rod + Hallowed Brazier", indent = 1, c3 = money(z.vendorGold) })
	add({ text = T05CalcDB.ahOnly and "AH materials (AH price, no crafting)" or "AH materials (best of buy or craft)",
		indent = 1, c3 = money(z.ahBest) })
	add({ text = GREY .. "AH materials if everything is bought|r", indent = 1, c3 = GREY .. T05.PlainMoney(z.ahBuy) .. "|r" })
	add({ text = "" })

	add({ text = "Left to pay", font = GameFontNormal, c3 = money(r.totalBest),
		tip = { "Left to pay", "Quests already turned in are ignored.",
			T05CalcDB.useInv and "Items in your bags and bank are deducted." or "Inventory not deducted (option unchecked)." } })
	add({ text = "Gold for remaining quests", indent = 1, c3 = money(r.questGold) })
	add({ text = "Remaining vendor purchases", indent = 1, c3 = money(r.vendorGold) })
	add({ text = "Missing AH materials (best price)", indent = 1, c3 = money(r.ahBest) })
	if r.ahBuy > r.ahBest then
		add({ text = GREEN .. "Savings from crafting instead of buying|r", indent = 1, c3 = money(r.ahBuy - r.ahBest) })
	end
	add({ text = "" })

	add({ text = "Auctionator prices", font = GameFontNormal })
	if T05:HasAuctionator() then
		local age = r.oldestAge or z.oldestAge
		add({ text = ICON_OK .. " Auctionator detected - prices from the last AH scan", indent = 1, wide = true })
		if age then
			add({ text = string.format("Oldest scan used: %d day(s) ago", age), indent = 1, wide = true })
		end
	elseif T05:HasTSM() then
		add({ text = ICON_WAIT .. " Auctionator missing - using TSM prices instead", indent = 1, wide = true })
	else
		add({ text = ICON_NO .. " Auctionator not detected: install it and run a full scan at the AH", indent = 1, wide = true })
	end
	local nAh, nPriced = 0, 0
	for _, e in ipairs(z.items) do
		if e.src == "ah" then
			nAh = nAh + 1
			if e.unit then nPriced = nPriced + 1 end
		end
	end
	add({ text = string.format("%d/%d AH items priced · prices read at %s", nPriced, nAh, T05.lastRead or "?"),
		indent = 1, wide = true,
		tip = { "Price refresh", "Prices are re-read when the window opens, every 5 s while the AH is open,"
			.. " when the AH closes, and when Auctionator reports a finished scan.",
			"Use the Refresh button or /t05 price to re-read manually." } })
	if T05.lastAtrError then
		add({ text = ICON_NO .. " Auctionator error: " .. T05.lastAtrError, indent = 1, wide = true })
	end
	local unpriced = math.max(r.unpriced, z.unpriced)
	if unpriced > 0 then
		add({ text = ORANGE .. unpriced .. " item(s) without a price|r: scan the AH (see the Items tab for details)", indent = 1, wide = true })
	end
	add({ text = "" })

	add({ text = "Reputations", font = GameFontNormal })
	local ad, adName = T05:Standing(D.factions.ARGENT_DAWN)
	add({ text = string.format("%s %s: %s", (ad and ad >= 6) and ICON_OK or ICON_NO, adName or "Argent Dawn",
		T05:StandingLabel(ad)), indent = 1, c3 = "Honored required",
		tip = { "Argent Dawn", "Honored required to buy the Hallowed Brazier.",
			"Price used: " .. money((T05:UnitPrice(22014))) .. " (" .. (select(2, T05:UnitPrice(22014)) or "") .. ")" } })
	if D.hasDuke then
		local cc, ccName = T05:Standing(D.factions.CENARION_CIRCLE)
		add({ text = string.format("%s %s: %s", (cc and cc >= 5) and ICON_OK or ICON_WAIT, ccName or "Cenarion Circle",
			T05:StandingLabel(cc)), indent = 1, c3 = "Friendly (optional)",
			tip = { "Cenarion Circle", "Friendly required for the medallion that lets you summon the Duke of Cynders yourself.",
				"Not needed if someone in your group summons him." } })
	end
	add({ text = "" })

	add({ text = "T0 pieces to turn in", font = GameFontNormal })
	if #r.t0 == 0 then
		add({ text = GREEN .. "None: every piece has already been upgraded.|r", indent = 1 })
	end
	for _, p in ipairs(r.t0) do
		local name = T05:ItemName(p.t0)
		local t05name = T05:ItemName(p.t05)
		add({ icon = T05:ItemIcon(p.t0), itemID = p.t0, indent = 1,
			text = name .. GREY .. "  » " .. t05name .. "|r",
			c1 = T05CalcDB.useInv and (p.have and ICON_OK or ICON_NO) or "",
			c3 = GREY .. D.slotNames[p.slot] .. "|r",
			tip = { "Turned in at stage " .. p.stage .. ": " .. D.stages[p.stage].title } })
	end
end

---------------------------------------------------------------------------
-- Quests tab
---------------------------------------------------------------------------
function UI:BuildQuests(r, z, rows)
	local class, faction = r.class, r.faction
	local set = D.sets[class]
	local byId = {}
	for _, e in ipairs(z.items) do byId[e.id] = e end
	local function add(s) rows[#rows + 1] = s end

	add({ text = GREY .. "Line costs calculated from scratch|r",
		c1 = GOLD .. "Owned|r", c2 = GOLD .. "AH price|r", cf = GOLD .. "Crafting|r", cm = GOLD .. "AH cost|r",
		c3 = GOLD .. "Cost used|r" })

	local currentFound = false
	for s, stage in ipairs(D.stages) do
		-- stage cost from scratch
		local cost = 0
		for _, q in ipairs(stage.quests) do
			cost = cost + (q.gold or 0)
			for _, it in ipairs(q.items or {}) do
				local e = byId[T05:ResolveItem(it[1], faction)]
				if e and e.src ~= "farm" then cost = cost + (e.best or e.unit or 0) * it[2] end
			end
		end
		if T05CalcDB.duke and s == D.dukeStage then
			for _, it in ipairs(D.dukeExtras) do
				local e = byId[it[1]]
				if e then cost = cost + (e.best or 0) * it[2] end
			end
		end
		local sdone = r.prog.stageDone[s]
		add({ text = "" })
		add({ text = stage.title, font = GameFontNormal, c1 = r.own and (sdone and ICON_OK or "") or "",
			c3 = money(cost), tip = { stage.title, "Estimated stage cost from scratch: " .. T05.PlainMoney(cost) } })

		for qi, q in ipairs(stage.quests) do
			local done = r.prog.done[s][qi]
			local mark = DOT
			if r.own then
				if done then mark = ICON_OK
				elseif not currentFound then mark = ICON_WAIT; currentFound = true end
			end
			local ids = T05:QuestIDs(q, s, class, faction)
			local title = T05:QuestTitle(q, s, class, faction)
			local npc = T05:NPC(q.npc, faction)
			local tip = { title }
			if title ~= q.name then tip[#tip + 1] = GREY .. q.name .. "|r" end
			tip[#tip + 1] = GOLD .. "NPC:|r " .. (npc or "?")
			if q.gold then tip[#tip + 1] = GOLD .. "Gold required:|r " .. T05.PlainMoney(q.gold) end
			if q.note then tip[#tip + 1] = q.note end
			tip[#tip + 1] = GREY .. "ID: " .. table.concat(ids, ", ") .. "|r"
			add({ text = mark .. " " .. (done and GREY or WHITE) .. title .. "|r" .. GREY .. "  - " .. (npc or "") .. "|r",
				indent = 1, c3 = q.gold and money(q.gold) or nil, tip = tip })

			for _, it in ipairs(q.items or {}) do
				local id, qty = T05:ResolveItem(it[1], faction), it[2]
				local e = byId[id] or { id = id, need = qty, have = 0, missing = qty, src = "farm" }
				local have = T05CalcDB.useInv and (T05:Count(id)) or 0
				local line = (e.src ~= "farm" and e.best) and money(e.best * qty) or ""
				local re = { id = id, need = qty, have = have, missing = math.max(0, qty - have), src = e.src,
					unit = e.unit, unitSrc = e.unitSrc, age = e.age, craft = e.craft, craftParts = e.craftParts,
					craftNpc = e.craftNpc, craftYield = e.craftYield, best = e.best, bestSrc = e.bestSrc, where = e.where }
				add({ icon = T05:ItemIcon(id), itemID = id, indent = 2,
					text = qty .. "x " .. T05:ItemName(id),
					c1 = done and (GREY .. "turned in|r") or haveText(have, qty),
					c2 = unitText(re), cf = craftText(re), cm = ahCost(re, qty), c3 = line, tip = priceTip(re) })
			end

			if q.name == "Three Kings of Flame" and T05CalcDB.duke and D.hasDuke then
				for _, it in ipairs(D.dukeExtras) do
					local e = byId[it[1]]
					if e then
						local have = T05CalcDB.useInv and (T05:Count(it[1])) or 0
						add({ icon = T05:ItemIcon(it[1]), itemID = it[1], indent = 2,
							text = it[2] .. "x " .. T05:ItemName(it[1]) .. GREY .. " (Duke)|r",
							c1 = done and (GREY .. "-|r") or haveText(have, it[2]), c2 = unitText(e), cf = craftText(e),
							cm = ahCost(e, it[2]),
							c3 = e.best and money(e.best * it[2]) or "", tip = priceTip(e) })
					end
				end
			end

			if q.choice then
				-- the component version depends on the class: show it first
				local mine = D.classComponents[class] and D.classComponents[class][q.component]
				local list = {}
				for _, opt in ipairs(q.choice) do
					if opt.item == mine then table.insert(list, 1, opt) else list[#list + 1] = opt end
				end
				for _, opt in ipairs(list) do
					local have = T05CalcDB.useInv and (T05:Count(opt.item)) or 0
					local isMine = (opt.item == mine)
					add({ icon = T05:ItemIcon(opt.item), itemID = opt.item, indent = 2,
						text = (isMine and (GOLD .. "For you:|r ") or (GREY .. "other class:|r ")) .. (isMine and WHITE or GREY)
							.. T05:ItemName(opt.item) .. "|r" .. GREY .. " - " .. opt.where .. "|r",
						c1 = (have > 0 and not done) and haveText(have, 1) or "",
						c3 = isMine and (GREY .. (opt.boss:match("^(.-) %-") or opt.boss) .. "|r") or nil,
						tip = { "Location: " .. opt.where, "Boss to summon next: " .. opt.boss,
							isMine and (GREEN .. "Expected version for your class (according to guides).|r")
								or (GREY .. "Another class's version.|r") } })
				end
			end

			if q.ids == "CLASS" and q.t0 then
				if D.isForever and D.specVersions[class] then
					add({ text = GOLD .. "Reward choice by spec:|r " .. D.specVersions[class], indent = 2, wide = true,
						tip = { "Specialization versions (WoW Forever)", D.specVersions[class],
							"The cost is the same whichever version you pick." } })
				end
				for _, slot in ipairs(q.t0) do
					local t0id, t05id = set[slot][1], set[slot][2]
					local owned05 = r.own and T05:HasItem(t05id)
					local have0 = T05:HasItem(t0id)
					add({ icon = T05:ItemIcon(t0id), itemID = t0id, indent = 2,
						text = T05:ItemName(t0id) .. GREY .. "  » |r" .. T05:ItemName(t05id),
						c1 = owned05 and (GREEN .. "T0.5|r " .. ICON_OK) or (T05CalcDB.useInv and (have0 and ICON_OK or ICON_NO) or ""),
						c3 = GREY .. D.slotNames[slot] .. "|r",
						tip = { "T0 piece to turn in: " .. T05:ItemName(t0id), "Reward: " .. T05:ItemName(t05id) } })
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Items tab
---------------------------------------------------------------------------
function UI:BuildItems(r, z, rows)
	local function add(s) rows[#rows + 1] = s end
	local inv = T05CalcDB.useInv

	add({ text = GREY .. "Still to do: turned-in quests ignored" .. (inv and ", inventory deducted" or "") .. "|r",
		c1 = GOLD .. "Owned|r", c2 = GOLD .. "AH price|r", cf = GOLD .. "Crafting|r", cm = GOLD .. "Missing (AH)|r",
		c3 = GOLD .. "Cost used|r" })

	local groups = {
		{ src = "ah", title = "Auction House (Auctionator prices)" },
		{ src = "vendor", title = "Vendor purchases" },
		{ src = "farm", title = "To collect (quest items and loot)" },
	}
	for _, g in ipairs(groups) do
		local list, sum, sumBuy = {}, 0, 0
		for _, e in ipairs(r.items) do
			if e.src == g.src then
				list[#list + 1] = e
				sum = sum + (e.total or 0)
				sumBuy = sumBuy + (e.totalBuy or 0)
			end
		end
		if #list > 0 then
			add({ text = "" })
			add({ text = g.title, font = GameFontNormal, c3 = (g.src ~= "farm") and money(sum) or nil,
				cm = (g.src == "ah") and money(sumBuy) or nil })
			for _, e in ipairs(list) do
				local cost
				if g.src == "farm" then
					cost = GREY .. "farm|r"
				elseif e.missing == 0 then
					cost = GREEN .. "OK|r"
				elseif e.total then
					cost = money(e.total)
				else
					cost = GREY .. "?|r"
				end
				add({ icon = T05:ItemIcon(e.id), itemID = e.id, indent = 1,
					text = e.need .. "x " .. T05:ItemName(e.id) .. GREY .. "  (stage " .. e.stage .. ")|r",
					c1 = haveText(e.have, e.need), c2 = (g.src == "farm") and "" or unitText(e), cf = craftText(e),
					cm = ahCost(e, e.missing), c3 = cost,
					tip = priceTip(e) })
			end
		end
	end

	if #r.t0 > 0 then
		add({ text = "" })
		add({ text = "T0 pieces (Bind on Pickup, loot them in dungeons)", font = GameFontNormal })
		for _, p in ipairs(r.t0) do
			add({ icon = T05:ItemIcon(p.t0), itemID = p.t0, indent = 1,
				text = T05:ItemName(p.t0) .. GREY .. "  (stage " .. p.stage .. ")|r",
				c1 = inv and (p.have and (GREEN .. "1/1|r") or (ORANGE .. "0/1|r")) or "1",
				c3 = GREY .. D.slotNames[p.slot] .. "|r" })
		end
	end

	add({ text = "" })
	add({ text = "Total remaining", font = GameFontNormal, c3 = money(r.totalBest), cm = money(r.totalBuy),
		tip = { "Total remaining", "Quest gold: " .. T05.PlainMoney(r.questGold),
			"Vendor: " .. T05.PlainMoney(r.vendorGold), "AH (cost used): " .. T05.PlainMoney(r.ahBest),
			"If everything is bought on the AH: " .. T05.PlainMoney(r.totalBuy) } })
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
function UI:Refresh()
	if not self.frame then return end
	local class, faction = T05.viewClass or T05:PlayerClass(), T05.viewFaction or T05:PlayerFaction()
	if not D.sets[class] then class = "WARRIOR" end
	T05.viewClass, T05.viewFaction = class, faction

	for token, b in pairs(self.classButtons) do
		if token == class then b.sel:Show() else b.sel:Hide() end
	end
	self.factionButton:SetText(faction == "H" and "|cffff5050Horde|r" or "|cff5090ffAlliance|r")
	local tab = T05CalcDB.tab or "summary"
	for key, b in pairs(self.tabButtons) do
		if key == tab then b:LockHighlight() else b:UnlockHighlight() end
	end
	self.checkInv:SetChecked(T05CalcDB.useInv)
	self.checkDuke:SetChecked(T05CalcDB.duke)
	self.checkAH:SetChecked(T05CalcDB.ahOnly)

	T05.lastAtrError = nil
	local r, z = T05:Report(class, faction)
	T05.lastRead = date and date("%H:%M:%S") or "?"
	local rows = {}
	if tab == "quests" then
		self:BuildQuests(r, z, rows)
	elseif tab == "items" then
		self:BuildItems(r, z, rows)
	else
		self:BuildSummary(r, z, rows)
	end
	self:SetRows(rows)
end

---------------------------------------------------------------------------
-- LibDataBroker launcher (minimap icon if LibDBIcon is present)
---------------------------------------------------------------------------
function T05:SetupLauncher()
	local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
	if not LDB then return end
	local obj = LDB:NewDataObject("T05Calc", {
		type = "launcher",
		text = "T0.5",
		icon = "Interface\\Icons\\INV_Misc_Coin_01",
		OnClick = function() UI:Toggle() end,
		OnTooltipShow = function(tt)
			tt:AddLine("T0.5 - Costs")
			tt:AddLine("Click: open / close", 1, 1, 1)
		end,
	})
	local icon = LibStub("LibDBIcon-1.0", true)
	if icon and obj then
		T05CalcDB.minimap = T05CalcDB.minimap or {}
		icon:Register("T05Calc", obj, T05CalcDB.minimap)
	end
end
