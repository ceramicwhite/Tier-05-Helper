-- T05Calc - Engine: inventory, quest progress, Auctionator prices, totals

local ADDON, T05 = ...
local D = T05.Data
local CALLER = "T05Calc"

T05.version = "0.0.1"

---------------------------------------------------------------------------
-- API compatibility (Classic Era / SoD / Hardcore / Anniversary)
---------------------------------------------------------------------------
local API = {}
T05.API = API

API.GetItemInfo   = (C_Item and C_Item.GetItemInfo) or GetItemInfo
API.GetItemCount  = (C_Item and C_Item.GetItemCount) or GetItemCount
API.GetItemIcon   = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
API.IsEquipped    = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
API.RequestItem   = C_Item and C_Item.RequestLoadItemDataByID
API.IsQuestDone   = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted

local function safe(f, ...)
	if type(f) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(f, ...)
	if ok then return a, b, c, d end
	return nil
end
T05.safe = safe

---------------------------------------------------------------------------
-- Utilities
---------------------------------------------------------------------------
local floor, max, min = math.floor, math.max, math.min

function T05:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ccffT0.5|r " .. tostring(msg))
end

local function plainMoney(c)
	c = floor((c or 0) + 0.5)
	local g, s, cu = floor(c / 10000), floor((c % 10000) / 100), c % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. "g" end
	if s > 0 then out[#out + 1] = s .. "s" end
	if cu > 0 or #out == 0 then out[#out + 1] = cu .. "c" end
	return table.concat(out, " ")
end
T05.PlainMoney = plainMoney

function T05:Money(c)
	c = floor((c or 0) + 0.5)
	local f = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or GetCoinTextureString
	local s = safe(f, c)
	if type(s) == "string" and s ~= "" then return s end
	return plainMoney(c)
end

function T05:PlayerClass()
	local _, token = UnitClass("player")
	return token
end

function T05:PlayerFaction()
	local f = UnitFactionGroup("player")
	return (f == "Horde") and "H" or "A"
end

function T05:ClassName(token)
	return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]) or token
end

function T05:ClassColor(token)
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
	if c and type(c.colorStr) == "string" then return c.colorStr end
	if c then
		return string.format("ff%02x%02x%02x", floor(c.r * 255 + 0.5), floor(c.g * 255 + 0.5), floor(c.b * 255 + 0.5))
	end
	return "ffffffff"
end

---------------------------------------------------------------------------
-- Items: name, icon, count (bags + remembered bank)
---------------------------------------------------------------------------
function T05:ItemName(id)
	local name, link = API.GetItemInfo(id)
	if name then return name, link end
	if API.RequestItem then safe(API.RequestItem, id) end
	local info = D.items[id]
	return (info and info.n) or ("Item " .. id), nil
end

function T05:ItemIcon(id)
	local icon = safe(API.GetItemIcon, id)
	return icon or 134400 -- question mark
end

function T05:TrackedItems()
	if self._tracked then return self._tracked end
	local t, seen = {}, {}
	local function add(id) if id and not seen[id] then seen[id] = true; t[#t + 1] = id end end
	for id in pairs(D.items) do add(id) end
	for _, set in pairs(D.sets) do
		for _, slot in ipairs(D.slotOrder) do add(set[slot][1]); add(set[slot][2]) end
	end
	self._tracked = t
	return t
end

function T05:SnapshotBank()
	if not self.bankOpen or not T05CalcCharDB then return end
	local bank = T05CalcCharDB.bank
	for _, id in ipairs(self:TrackedItems()) do
		local total = API.GetItemCount(id, true) or 0
		local bags = API.GetItemCount(id, false) or 0
		local n = total - bags
		bank[id] = (n > 0) and n or nil
	end
end

-- Owned count: bags + bank (the bank is remembered on every visit)
function T05:Count(id)
	local bags = API.GetItemCount(id, false) or 0
	local total = API.GetItemCount(id, true) or 0
	if self.bankOpen then return total, bags end
	local saved = (T05CalcCharDB and T05CalcCharDB.bank[id]) or 0
	return max(total, bags + saved), bags
end

function T05:HasItem(id)
	if (self:Count(id)) > 0 then return true end
	return safe(API.IsEquipped, id) and true or false
end

---------------------------------------------------------------------------
-- Prices: Auctionator (last scan), TSM as fallback, fixed vendor prices
---------------------------------------------------------------------------
function T05:HasAuctionator()
	return Auctionator and Auctionator.API and Auctionator.API.v1
		and type(Auctionator.API.v1.GetAuctionPriceByItemID) == "function" and true or false
end

function T05:HasTSM()
	return TSM_API and type(TSM_API.GetCustomPriceValue) == "function" and true or false
end

function T05:BrazierPrice()
	local standing = self:Standing(D.factions.ARGENT_DAWN)
	local disc = D.repDiscount[standing or 0] or D.repDiscount[6]
	return floor(D.BRAZIER_BASE * (1 - disc) + 0.5)
end

-- Returns unit price (copper), source ("Auctionator", "TSM"), scan age (days)
function T05:AHPrice(id)
	if self:HasAuctionator() then
		local v1 = Auctionator.API.v1
		local ok, p = pcall(v1.GetAuctionPriceByItemID, CALLER, id)
		if not ok then self.lastAtrError = tostring(p); p = nil end
		if type(p) == "number" and p > 0 then
			local age = safe(v1.GetAuctionAgeByItemID, CALLER, id)
			return p, "Auctionator", (type(age) == "number") and age or nil
		end
	end
	if self:HasTSM() then
		local p = safe(TSM_API.GetCustomPriceValue, "dbminbuyout", "i:" .. id)
		if not (type(p) == "number" and p > 0) then
			p = safe(TSM_API.GetCustomPriceValue, "dbmarket", "i:" .. id)
		end
		if type(p) == "number" and p > 0 then return p, "TSM" end
	end
	return nil
end

T05.VENDOR_SCANNED = "Vendor (scanned)"
T05.VENDOR_ESTIMATED = "Vendor (estimated)"

function T05:UnitPrice(id)
	local info = D.items[id]
	if not info then return nil end
	if info.src == "vendor" then
		-- price actually read at the merchant, otherwise an estimate
		local seen = T05CalcCharDB and T05CalcCharDB.vendorPrices and T05CalcCharDB.vendorPrices[id]
		if seen then return seen, T05.VENDOR_SCANNED end
		if info.price == "BRAZIER" then return self:BrazierPrice(), T05.VENDOR_ESTIMATED end
		return info.price, T05.VENDOR_ESTIMATED
	elseif info.src == "ah" then
		return self:AHPrice(id)
	end
	return nil
end

-- Reagent price: the cheaper of the AH and crafting it yourself (recursive, 3 levels max).
-- Returns price, isNPC, viaCrafting
function T05:ReagentPrice(rid, depth)
	local rinfo = D.items[rid]
	if rinfo and rinfo.src == "npc" then return 0, true end
	local p = self:AHPrice(rid)
	if rinfo and rinfo.craft and (depth or 0) < 3 then
		local c = self:CraftPrice(rid, (depth or 0) + 1)
		if c and (not p or c < p) then return c, false, true end
	end
	return p
end

-- Cost to craft 1 item from its reagents (bought on the AH or crafted).
-- Returns unit cost, reagents, NPC vial required, unpriced reagent, yield.
function T05:CraftPrice(id, depth)
	local info = D.items[id]
	if not (info and info.craft) then return nil end
	local yield = info.yield or 1
	local total, parts, npcPart = 0, {}, false
	for _, r in ipairs(info.craft) do
		local rid, qty = r[1], r[2]
		local p, isNpc, viaCraft = self:ReagentPrice(rid, depth)
		if isNpc then
			npcPart = true
			parts[#parts + 1] = { id = rid, qty = qty, npc = true }
		elseif not p then
			return nil, nil, nil, rid, yield
		else
			total = total + p * qty
			parts[#parts + 1] = { id = rid, qty = qty, unit = p, crafted = viaCraft }
		end
	end
	return total / yield, parts, npcPart, nil, yield
end

---------------------------------------------------------------------------
-- Reputation
---------------------------------------------------------------------------
function T05:Standing(factionID)
	if C_Reputation and C_Reputation.GetFactionDataByID then
		local d = safe(C_Reputation.GetFactionDataByID, factionID)
		if type(d) == "table" then return d.reaction, d.name end
	end
	if GetFactionInfoByID then
		local name, _, standingID = safe(GetFactionInfoByID, factionID)
		return standingID, name
	end
	return nil
end

function T05:StandingLabel(standing)
	return (standing and _G["FACTION_STANDING_LABEL" .. standing]) or "?"
end

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------
local function questTitle(id)
	if not C_QuestLog then return nil end
	local t = safe(C_QuestLog.GetTitleForQuestID, id)
	if type(t) == "string" and t ~= "" then return t end
	t = safe(C_QuestLog.GetQuestInfo, id)
	if type(t) == "string" and t ~= "" then return t end
	return nil
end

-- Quest IDs for a class/faction. IDs for the requested faction come first.
function T05:QuestIDs(q, stageIndex, class, faction)
	local src = q.ids
	if src == "CLASS" then src = D.sets[class].quests[stageIndex] end
	local list = {}
	if src.A or src.H then
		local other = (faction == "A") and "H" or "A"
		if src[faction] then list[#list + 1] = src[faction] end
		if src[other] then list[#list + 1] = src[other] end
	else
		for _, id in ipairs(src) do list[#list + 1] = id end
	end
	return list
end

function T05:QuestTitle(q, stageIndex, class, faction)
	local ids = self:QuestIDs(q, stageIndex, class, faction)
	if #ids <= 2 and ids[1] then
		local t = questTitle(ids[1])
		if t then return t end
	end
	return q.name
end

function T05:QuestFlagged(ids)
	for _, id in ipairs(ids) do
		if safe(API.IsQuestDone, id) then return true end
	end
	return false
end

function T05:NPC(key, faction)
	local v = D.npc[key]
	if type(v) == "table" then return v[faction] end
	return v or key
end

function T05:ResolveItem(id, faction)
	if id == "SAMPLE" then return D.sample[faction] end
	return id
end

-- Character progress. For another class/faction, nothing is treated as done.
function T05:ComputeProgress(class, faction, own)
	local set = D.sets[class]
	local prog = { done = {}, stageDone = {}, owned = 0, flat = {} }
	for s, stage in ipairs(D.stages) do
		prog.done[s] = {}
		for qi, q in ipairs(stage.quests) do
			prog.flat[#prog.flat + 1] = { s = s, qi = qi, q = q }
		end
	end
	if not own then return prog end

	local lastDone = 0
	for i, e in ipairs(prog.flat) do
		local flagged = self:QuestFlagged(self:QuestIDs(e.q, e.s, class, faction))
		if not flagged and e.q.ids == "CLASS" then
			-- already owns every T0.5 piece of the stage » stage done
			local all = true
			for _, slot in ipairs(D.stages[e.s].slots) do
				if not self:HasItem(set[slot][2]) then all = false end
			end
			flagged = all
		end
		if flagged then lastDone = i end
	end
	-- the chain is linear: everything before a completed quest is done
	for i, e in ipairs(prog.flat) do
		if i <= lastDone then prog.done[e.s][e.qi] = true end
	end
	for s, stage in ipairs(D.stages) do
		prog.stageDone[s] = prog.done[s][#stage.quests] and true or false
	end
	for _, slot in ipairs(D.slotOrder) do
		if self:HasItem(set[slot][2]) then prog.owned = prog.owned + 1 end
	end
	return prog
end

---------------------------------------------------------------------------
-- Requirements and cost calculation
---------------------------------------------------------------------------
-- opts: useInv (count inventory), useProgress (skip completed quests), duke (Duke option)
function T05:Compute(class, faction, opts)
	local own = (class == self:PlayerClass() and faction == self:PlayerFaction())
	local prog = self:ComputeProgress(class, faction, own and opts.useProgress)
	local set = D.sets[class]

	local need, order, firstStage, rankOf = {}, {}, {}, {}
	local function addItem(id, qty, s)
		if not need[id] then need[id] = 0; order[#order + 1] = id; firstStage[id] = s; rankOf[id] = #order end
		need[id] = need[id] + qty
	end

	local res = { class = class, faction = faction, own = own, prog = prog,
		questGold = 0, vendorGold = 0, ahBuy = 0, ahBest = 0, unpriced = 0, oldestAge = nil,
		items = {}, t0 = {} }

	for s, stage in ipairs(D.stages) do
		for qi, q in ipairs(stage.quests) do
			if not prog.done[s][qi] then
				if q.gold then res.questGold = res.questGold + q.gold end
				if q.items then
					for _, it in ipairs(q.items) do addItem(self:ResolveItem(it[1], faction), it[2], s) end
				end
				if q.ids == "CLASS" and q.t0 then
					for _, slot in ipairs(q.t0) do
						local t0id, t05id = set[slot][1], set[slot][2]
						res.t0[#res.t0 + 1] = { slot = slot, stage = s, t0 = t0id, t05 = t05id,
							have = opts.useInv and self:HasItem(t0id) or false }
					end
				end
				-- Duke materials: only while "Three Kings of Flame" is not turned in
				if opts.duke and D.hasDuke and s == D.dukeStage and q.name == "Three Kings of Flame" then
					for _, it in ipairs(D.dukeExtras) do addItem(it[1], it[2], s) end
				end
			end
		end
	end

	for _, id in ipairs(order) do
		local info = D.items[id] or { src = "farm" }
		local have = opts.useInv and (self:Count(id)) or 0
		local missing = max(0, need[id] - have)
		local e = { id = id, need = need[id], have = have, missing = missing, src = info.src,
			stage = firstStage[id], where = info.where, order = rankOf[id] }
		local unit, usrc, age = self:UnitPrice(id)
		e.unit, e.unitSrc, e.age = unit, usrc, age
		if info.craft then
			e.craft, e.craftParts, e.craftNpc, e.craftMissing, e.craftYield = self:CraftPrice(id)
		end
		if unit and e.craft and not opts.ahOnly then
			e.best, e.bestSrc = (e.craft < unit) and e.craft or unit, (e.craft < unit) and "craft" or "buy"
		elseif unit then
			e.best, e.bestSrc = unit, "buy"
		elseif e.craft then
			e.best, e.bestSrc = e.craft, "craft"
		end

		if info.src == "vendor" then
			e.total = (unit or 0) * missing
			res.vendorGold = res.vendorGold + e.total
		elseif info.src == "ah" then
			if missing > 0 then
				if unit then
					e.totalBuy = unit * missing
					res.ahBuy = res.ahBuy + e.totalBuy
				end
				if e.best then
					e.total = e.best * missing
					res.ahBest = res.ahBest + e.total
				else
					res.unpriced = res.unpriced + 1
				end
				if age and (not res.oldestAge or age > res.oldestAge) then res.oldestAge = age end
			else
				e.total = 0
			end
		end
		res.items[#res.items + 1] = e
	end

	-- sort: AH, then vendor, then farm; within each, by stage then quest order
	local rank = { ah = 1, vendor = 2, farm = 3 }
	table.sort(res.items, function(a, b)
		local ra, rb = rank[a.src] or 4, rank[b.src] or 4
		if ra ~= rb then return ra < rb end
		if a.stage ~= b.stage then return a.stage < b.stage end
		return a.order < b.order
	end)

	res.fixedGold = res.questGold + res.vendorGold
	res.totalBest = res.fixedGold + res.ahBest
	res.totalBuy = res.fixedGold + res.ahBuy
	return res
end

-- Full report: what's left (per options) + total cost from scratch
function T05:Report(class, faction)
	local db = T05CalcDB
	local remaining = self:Compute(class, faction, { useInv = db.useInv, useProgress = true, duke = db.duke, ahOnly = db.ahOnly })
	local scratch = self:Compute(class, faction, { useInv = false, useProgress = false, duke = db.duke, ahOnly = db.ahOnly })
	return remaining, scratch
end

---------------------------------------------------------------------------
-- Deferred refresh
---------------------------------------------------------------------------
function T05:RequestRefresh()
	if self._pending then return end
	self._pending = true
	C_Timer.After(0.4, function()
		T05._pending = false
		if T05.UI and T05.UI.frame and T05.UI.frame:IsShown() then T05.UI:Refresh() end
	end)
end

---------------------------------------------------------------------------
-- Chat output
---------------------------------------------------------------------------
function T05:PrintSummary()
	local class, faction = self.viewClass, self.viewFaction
	local r, z = self:Report(class, faction)
	self:Print(string.format("|c%s%s|r - %s (%s)", self:ClassColor(class), D.sets[class].t05,
		self:ClassName(class), faction == "H" and "Horde" or "Alliance"))
	self:Print("Total cost from scratch: " .. self:Money(z.totalBest)
		.. "  (quest gold " .. self:Money(z.questGold) .. ", vendor " .. self:Money(z.vendorGold)
		.. ", AH " .. self:Money(z.ahBest) .. ")")
	self:Print("Left to pay: " .. self:Money(r.totalBest)
		.. "  (quests " .. self:Money(r.questGold) .. ", vendor " .. self:Money(r.vendorGold)
		.. ", AH " .. self:Money(r.ahBest) .. ")")
	if r.unpriced > 0 or z.unpriced > 0 then
		self:Print(string.format("|cffff8800%d item(s) without a price|r: run an Auctionator scan at the auction house.",
			max(r.unpriced, z.unpriced)))
	end
	if not self:HasAuctionator() then
		self:Print("|cffff4444Auctionator not detected|r: AH prices are unavailable.")
	end
end

function T05:PrintList()
	local r = self:Report(self.viewClass, self.viewFaction)
	self:Print("Missing items:")
	for _, e in ipairs(r.items) do
		if e.missing > 0 then
			local _, link = self:ItemName(e.id)
			local name = link or self:ItemName(e.id)
			local price = e.total and e.total > 0 and (" - " .. self:Money(e.total)) or ""
			local detail = ""
			if e.src == "ah" then
				detail = "  [AH " .. (e.unit and self:Money(e.unit) or "?")
				if e.craft then detail = detail .. " · craft " .. self:Money(e.craft) end
				detail = detail .. "]"
			end
			self:Print(string.format("  %dx %s (%d/%d)%s%s", e.missing, name, e.have, e.need, price, detail))
		end
	end
end

---------------------------------------------------------------------------
-- Auctionator: end-of-scan callback + diagnostics
---------------------------------------------------------------------------
function T05:HookAuctionator()
	if self.atrHooked or not self:HasAuctionator() then return end
	local reg = Auctionator.API.v1.RegisterForDBUpdate
	if type(reg) ~= "function" then return end
	local ok = pcall(reg, CALLER, function()
		-- Auctionator reports a database update: re-read shortly after
		C_Timer.After(1, function() T05:RequestRefresh() end)
	end)
	self.atrHooked = ok
end

local function addonVersion(name)
	local f = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	return safe(f, name, "Version")
end

function T05:PriceDebug()
	if not Auctionator then
		self:Print("|cffff4444Auctionator is not loaded.|r Check that it is enabled in the addon list (Forever version).")
		return
	end
	self:Print("Auctionator loaded, version " .. tostring(addonVersion("Auctionator") or "?"))
	if not self:HasAuctionator() then
		self:Print("|cffff4444Auctionator.API.v1.GetAuctionPriceByItemID not found|r: update Auctionator.")
		return
	end
	self:Print("End-of-scan callback: " .. (self.atrHooked and "|cff40ff40active|r" or "|cffffa040unavailable|r (prices re-read when the AH closes)"))
	local v1, total, priced = Auctionator.API.v1, 0, 0
	for id, info in pairs(D.items) do
		if info.src == "ah" then
			total = total + 1
			local ok, p = pcall(v1.GetAuctionPriceByItemID, CALLER, id)
			if ok and type(p) == "number" and p > 0 then priced = priced + 1 end
		end
	end
	for _, id in ipairs({ 14344, 20520, 12810, 11371, 14342, 13512, 13468 }) do
		local ok, p = pcall(v1.GetAuctionPriceByItemID, CALLER, id)
		local age = safe(v1.GetAuctionAgeByItemID, CALLER, id)
		local _, link = self:ItemName(id)
		local txt
		if not ok then txt = "|cffff4444error: " .. tostring(p) .. "|r"
		elseif type(p) == "number" and p > 0 then
			txt = self:Money(p) .. (type(age) == "number" and string.format(" (scanned %d day(s) ago)", age) or "")
		else txt = "|cffffa040no price|r" end
		self:Print(string.format("  %s (%d): %s", link or self:ItemName(id), id, txt))
	end
	self:Print(string.format("%d/%d AH items have an Auctionator price.", priced, total))
	if self.lastAtrError then self:Print("|cffff4444Last Auctionator error:|r " .. self.lastAtrError) end
	if priced == 0 then
		self:Print("Run a full scan in the Auctionator tab at the AH, close the AH, then type /t05 price.")
	end
end

---------------------------------------------------------------------------
-- Vendor price capture (Fel Elemental Rod from Vi'el, Hallowed Brazier from the quartermaster)
---------------------------------------------------------------------------
local VENDOR_IDS = { [21939] = true, [22014] = true }

function T05:ScanMerchant()
	if not T05CalcCharDB then return end
	local n = safe(GetMerchantNumItems) or 0
	local found = false
	for i = 1, n do
		local id = safe(GetMerchantItemID, i)
		if not id and C_MerchantFrame then id = safe(C_MerchantFrame.GetItemID, i) end
		if id and VENDOR_IDS[id] then
			local price
			if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
				local info = safe(C_MerchantFrame.GetItemInfo, i)
				if type(info) == "table" then price = info.price end
			end
			if not price and GetMerchantItemInfo then
				local _, _, p = safe(GetMerchantItemInfo, i)
				price = p
			end
			if type(price) == "number" and price > 0 then
				T05CalcCharDB.vendorPrices[id] = price
				found = true
			end
		end
	end
	if found then self:RequestRefresh() end
end

-- Addon compartment (minimap menu button in modern clients / Forever)
function T05Calc_OnAddonCompartmentClick()
	T05.UI:Toggle()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
T05.eventFrame = ev

local function register(event)
	pcall(ev.RegisterEvent, ev, event)
end

local function preload()
	for _, id in ipairs(T05:TrackedItems()) do
		if API.RequestItem then safe(API.RequestItem, id) else API.GetItemInfo(id) end
	end
	if C_QuestLog and C_QuestLog.RequestLoadQuestByID then
		for _, stage in ipairs(D.stages) do
			for _, q in ipairs(stage.quests) do
				if type(q.ids) == "table" then
					for _, id in pairs(q.ids) do safe(C_QuestLog.RequestLoadQuestByID, id) end
				end
			end
		end
	end
end

ev:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		T05CalcDB = T05CalcDB or {}
		local db = T05CalcDB
		if db.useInv == nil then db.useInv = true end
		if db.duke == nil then db.duke = false end
		if db.ahOnly == nil then db.ahOnly = false end
		db.tab = db.tab or "summary"
		T05CalcCharDB = T05CalcCharDB or {}
		T05CalcCharDB.bank = T05CalcCharDB.bank or {}
		T05CalcCharDB.vendorPrices = T05CalcCharDB.vendorPrices or {}
	elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
		T05:ScanMerchant()
	elseif event == "PLAYER_LOGIN" then
		T05.viewClass = T05:PlayerClass()
		T05.viewFaction = T05:PlayerFaction()
		if not D.sets[T05.viewClass] then T05.viewClass = "WARRIOR" end
		preload()
		T05:HookAuctionator()
		if T05.SetupLauncher then T05:SetupLauncher() end
	elseif event == "AUCTION_HOUSE_SHOW" then
		-- while the AH is open, re-read prices regularly (scan in progress)
		T05:HookAuctionator()
		if T05.ahTicker then T05.ahTicker:Cancel() end
		if C_Timer.NewTicker then
			T05.ahTicker = C_Timer.NewTicker(5, function() T05:RequestRefresh() end)
		end
	elseif event == "AUCTION_HOUSE_CLOSED" then
		if T05.ahTicker then T05.ahTicker:Cancel(); T05.ahTicker = nil end
		-- let Auctionator finish saving the scan, then re-read
		C_Timer.After(1.5, function() T05:RequestRefresh() end)
	elseif event == "BANKFRAME_OPENED" then
		T05.bankOpen = true
		T05:SnapshotBank()
		T05:RequestRefresh()
	elseif event == "BANKFRAME_CLOSED" then
		T05:SnapshotBank()
		T05.bankOpen = false
	elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYERBANKSLOTS_CHANGED" then
		if T05.bankOpen then T05:SnapshotBank() end
		T05:RequestRefresh()
	else
		T05:RequestRefresh()
	end
end)

for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
	"BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE",
	"GET_ITEM_INFO_RECEIVED", "QUEST_DATA_LOAD_RESULT", "UPDATE_FACTION", "PLAYER_EQUIPMENT_CHANGED",
	"AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_SHOW", "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do
	register(e)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local classAliases = {
	warrior = "WARRIOR", war = "WARRIOR",
	paladin = "PALADIN", pal = "PALADIN",
	hunter = "HUNTER", hunt = "HUNTER",
	rogue = "ROGUE",
	priest = "PRIEST",
	shaman = "SHAMAN", sham = "SHAMAN",
	mage = "MAGE",
	warlock = "WARLOCK", lock = "WARLOCK",
	druid = "DRUID",
}

SLASH_T05CALC1 = "/t05"
SLASH_T05CALC2 = "/t05calc"
SlashCmdList["T05CALC"] = function(msg)
	msg = string.lower(strtrim and strtrim(msg or "") or (msg or ""))
	local cmd, rest = msg:match("^(%S*)%s*(.-)$")
	if cmd == "" then
		T05.UI:Toggle()
	elseif cmd == "total" then
		T05:PrintSummary()
	elseif cmd == "price" or cmd == "debug" then
		T05:PriceDebug()
		if T05.UI.frame and T05.UI.frame:IsShown() then T05.UI:Refresh() end
	elseif cmd == "list" then
		T05:PrintList()
	elseif cmd == "class" then
		local token = classAliases[rest] or string.upper(rest)
		if D.sets[token] then
			T05.viewClass = token
			T05:Print("Showing class: " .. T05:ClassName(token))
			if T05.UI.frame and T05.UI.frame:IsShown() then T05.UI:Refresh() end
		else
			T05:Print("Unknown class. Example: /t05 class druid")
		end
	elseif cmd == "faction" then
		T05.viewFaction = (rest:sub(1, 1) == "h") and "H" or "A"
		T05:Print("Showing faction: " .. (T05.viewFaction == "H" and "Horde" or "Alliance"))
		if T05.UI.frame and T05.UI.frame:IsShown() then T05.UI:Refresh() end
	else
		T05:Print("/t05 - open the window")
		T05:Print("/t05 total - total cost and amount left to pay, in chat")
		T05:Print("/t05 list - missing items")
		T05:Print("/t05 price - re-read Auctionator prices and check the scan")
		T05:Print("/t05 class <name> - view another class (warrior, mage, druid...)")
		T05:Print("/t05 faction alliance or /t05 faction horde")
	end
end
