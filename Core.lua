-- T05Calc - Engine: inventory, quest progress, Auctionator prices, totals

local ADDON, T05 = ...
local D = T05.Data
local CALLER = "T05Calc"

T05.version = "0.6.0"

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
	return (info and info.n) or D.versionNames[id] or ("Item " .. id), nil
end

-- 0 poor ... 5 legendary once the game has told us about the item, else nil
function T05:ItemQuality(id)
	local ok, q = pcall(function() return (select(3, API.GetItemInfo(id))) end)
	if ok and type(q) == "number" then return q end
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
	for _, versions in pairs(D.versions) do
		for _, v in ipairs(versions) do
			for _, piece in ipairs(v) do add(piece[1]) end
		end
	end
	self._tracked = t
	return t
end

-- "BoE", "BoP", "BoU" or "Quest" once the game has told us about the item (the 14th value of GetItemInfo), else nil.
local BIND = { [1] = "BoP", [2] = "BoE", [3] = "BoU", [4] = "Quest" }
function T05:BindType(id)
	local ok, bind = pcall(function() return (select(14, API.GetItemInfo(id))) end)
	if ok then return BIND[bind] end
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

-- The items that are the Tier 0.5 piece of a slot: the Classic one, and on WoW Forever each version's own (the game gives those).
function T05:Pieces05(class, slot)
	local ids = { D.sets[class][slot][2] }
	for _, v in ipairs(D.versions[class] or {}) do ids[#ids + 1] = v[D.slotIndex[slot]][1] end
	return ids
end

-- Whether the player has the Tier 0.5 piece of a slot, in any version. Second value: which item it is.
function T05:Has05(class, slot)
	for _, id in ipairs(self:Pieces05(class, slot)) do
		if self:HasItem(id) then return true, id end
	end
	return false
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

T05.SRC_AUCTIONATOR, T05.SRC_AHTG, T05.SRC_TSM = "Auctionator", "Auction House To Go", "TSM"

local function isPrice(p) return type(p) == "number" and p > 0 end
local function asAge(a) return (type(a) == "number") and a or nil end

-- Auctionator by item id. (Gear is saved under "g:<id>:<item level>" only from item level 168 up, and "gr:..." only for random-suffix
-- items; the Tier 0 pieces are neither, so they are saved under their plain id like everything else.)
function T05:AuctionatorPrice(id)
	local v1 = Auctionator.API.v1
	local ok, p = pcall(v1.GetAuctionPriceByItemID, CALLER, id)
	if not ok then self.lastAtrError = tostring(p); return nil end
	if isPrice(p) then return p, asAge(safe(v1.GetAuctionAgeByItemID, CALLER, id)) end
end

-- Auction House To Go (optional): the prices block it saves, "last|day,low,high,qty;..." under Auctionator's own keys
-- (its docs/export-contract.md). It is written when the player logs out or reloads, so it is the fallback, never the first choice.
local function packedPrice(text)
	if type(text) ~= "string" then return nil end
	local last, days = text:match("^(%d*)|(.*)$")
	if not last then return nil end
	local day, low
	for d, l in days:gmatch("(%d+),(%d+),%d+") do day, low = tonumber(d), tonumber(l) end
	local price = tonumber(last)
	if not isPrice(price) then price = low end
	if isPrice(price) then return price, day end
end

-- The block is one account's last logout: whatever character logged out last, on whichever auction house it used. Only the
-- block of this realm and this faction is a price for this player.
local function sameMarket(export)
	if type(export.faction) == "string" and UnitFactionGroup and export.faction ~= UnitFactionGroup("player") then return false end
	if type(export.realm) == "string" then
		local mine = (Auctionator and Auctionator.State and Auctionator.State.CurrentRealm) or (GetRealmName and GetRealmName())
		if mine and export.realm ~= mine then return false end
	end
	return true
end

function T05:AHTGPrice(id)
	local export = type(AHTG_DB) == "table" and AHTG_DB.export
	local market = type(export) == "table" and export.market
	if type(market) ~= "table" or not sameMarket(export) then return nil end
	local price, day = packedPrice(market[tostring(id)])
	if not price then return nil end
	local age
	if day and type(export.today) == "number" and type(export.generatedAt) == "number" and time then
		age = math.max(0, export.today + floor((time() - export.generatedAt) / 86400) - day)
	end
	return price, age
end

-- Returns unit price (copper), source (T05.SRC_*), scan age (days, when known)
function T05:AHPrice(id)
	if self:HasAuctionator() then
		local p, age = self:AuctionatorPrice(id)
		if p then return p, T05.SRC_AUCTIONATOR, age end
	end
	local p, age = self:AHTGPrice(id)
	if p then return p, T05.SRC_AHTG, age end
	if self:HasTSM() then
		local p = safe(TSM_API.GetCustomPriceValue, "dbminbuyout", "i:" .. id)
		if not (type(p) == "number" and p > 0) then
			p = safe(TSM_API.GetCustomPriceValue, "dbmarket", "i:" .. id)
		end
		if isPrice(p) then return p, T05.SRC_TSM end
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

-- The NPC's name without the place in brackets: "Deliana (Ironforge)" is "Deliana"
function T05:NPCName(key, faction)
	local full = self:NPC(key, faction) or key
	return (full:gsub(" %b()$", ""))
end

-- What TomTom's /way takes for this NPC, as Wowhead writes it ("Ironforge 44, 51 Deliana"), or nil when he is inside a dungeon.
-- forTomTom: what is handed to TomTom itself, which takes the zone's map id ("#1455") when its own table has exactly one for the name.
function T05:WaypointCommand(key, faction, forTomTom)
	local w = D.npcWay[key]
	if w and not w.zone then w = w[faction] end
	if not w then return nil end
	local zone = w.zone
	if forTomTom then
		local id = type(TomTom) == "table" and type(TomTom.NameToMapId) == "table" and TomTom.NameToMapId[w.zone]
		if type(id) == "number" then zone = "#" .. id end
	end
	return string.format("%s %g, %g %s", zone, w.x, w.y, self:NPCName(key, faction))
end

-- Points TomTom at the NPC. Returns whether it did; when it could not, says why in chat.
function T05:SetWaypoint(key, faction)
	local cmd = self:WaypointCommand(key, faction)
	local name = self:NPCName(key, faction)
	if not cmd then
		self:Print(name .. " is " .. (D.npcInside[key] or "where the map cannot point") .. ": there is no waypoint for him.")
		return false
	end
	local tomtom = SlashCmdList and SlashCmdList["TOMTOM_WAY"]
	if type(tomtom) == "function" and pcall(tomtom, self:WaypointCommand(key, faction, true)) then return true end
	self:Print("TomTom is not available. With it, this points the way to " .. name .. ":  /way " .. cmd)
	return false
end

-- Whether a quest is in the player's log: "ready" (finished, to turn in), "active" (in the log, not finished) or nil. Reads the game's
-- newer quest log calls, then the older ones, so it works on either; a client with neither says nil.
local function onQuest(id)
	local c = C_QuestLog
	if c and c.IsOnQuest then
		local ok, on = pcall(c.IsOnQuest, id)
		if ok then return on and true or false end
	end
	if GetQuestLogIndexByID then
		local ok, index = pcall(GetQuestLogIndexByID, id)
		if ok and type(index) == "number" and index > 0 then return true, index end
	end
	return false
end

local function readyToTurnIn(id, index)
	local c = C_QuestLog
	if c and c.IsComplete then
		local ok, done = pcall(c.IsComplete, id)
		if ok then return done and true or false end
	end
	if IsQuestComplete then
		local ok, done = pcall(IsQuestComplete, id)
		if ok then return done and true or false end
	end
	if index and GetQuestLogTitle then
		local ok, _, _, _, _, _, complete = pcall(GetQuestLogTitle, index)
		if ok then return complete == 1 end
	end
	return false
end

function T05:QuestState(q, stageIndex, class, faction)
	local ids = self:QuestIDs(q, stageIndex, class, faction)
	if q.ids == "CLASS" then
		for _, id in ipairs(D.foreverClassQuests[stageIndex]) do ids[#ids + 1] = id end
	end
	local active
	for _, id in ipairs(ids) do
		local on, index = onQuest(id)
		if on then
			if readyToTurnIn(id, index) then return "ready" end
			active = true
		end
	end
	return active and "active" or nil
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
			-- Forever's own copies of the class quests, whichever one this character has
			flagged = self:QuestFlagged(D.foreverClassQuests[e.s])
		end
		if not flagged and e.q.ids == "CLASS" then
			-- already owns every T0.5 piece of the stage » stage done
			local all = true
			for _, slot in ipairs(D.stages[e.s].slots) do
				if not self:Has05(class, slot) then all = false end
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
		if self:Has05(class, slot) then prog.owned = prog.owned + 1 end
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

	local need, order, firstStage, rankOf, byStage = {}, {}, {}, {}, {}
	local function addItem(id, qty, s)
		if not need[id] then need[id] = 0; order[#order + 1] = id; firstStage[id] = s; rankOf[id] = #order; byStage[id] = {} end
		need[id] = need[id] + qty
		byStage[id][s] = (byStage[id][s] or 0) + qty
	end

	local res = { class = class, faction = faction, own = own, prog = prog,
		questGold = 0, vendorGold = 0, ahBuy = 0, ahBest = 0, unpriced = 0, oldestAge = nil,
		t0Gold = 0, t0Unpriced = 0, buyT0 = opts.buyT0 and true or false, items = {}, t0 = {}, stages = {} }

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
						local p = { slot = slot, stage = s, t0 = t0id, t05 = t05id,
							have = opts.useInv and self:HasItem(t0id) or false, bind = self:BindType(t0id) }
						p.boe = (p.bind == "BoE")
						-- A Bind on Pickup piece cannot be on the AH. Anything else gets the price it has there, if any.
						if p.bind ~= "BoP" then p.price, p.priceSrc, p.age = self:AHPrice(t0id) end
						-- The game has not loaded the item, so it has not said what it binds as, and nobody listed it: what Wowhead's guide says
						-- of that slot (a listing would have shown it is not Bind on Pickup).
						if not p.bind and not p.price and D.t0Source[slot] then
							p.bind = D.t0Source[slot].bind
							p.boe = (p.bind == "BoE")
						end
						if p.price and p.age and (not res.oldestAge or p.age > res.oldestAge) then res.oldestAge = p.age end
						if not p.have then
							if p.price then
								if opts.buyT0 then
									p.cost = p.price
									res.t0Gold = res.t0Gold + p.price
								end
							elseif p.bind ~= "BoP" then
								res.t0Unpriced = res.t0Unpriced + 1
							end
						end
						res.t0[#res.t0 + 1] = p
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
			stage = firstStage[id], byStage = byStage[id], where = info.where, order = rankOf[id] }
		local unit, usrc, age = self:UnitPrice(id)
		e.unit, e.unitSrc, e.age = unit, usrc, age
		-- Loot or a quest item that the auction house has a price for can be bought instead of farmed. (One that binds when picked up, or
		-- is a quest item, is never listed; the price is not counted in the total either way, since you can farm it.)
		if info.src == "farm" then
			local price, psrc, page = self:AHPrice(id)
			local bind = price and self:BindType(id)
			if price and bind ~= "BoP" and bind ~= "Quest" then
				e.buyable, e.listPrice, e.listSrc, e.listAge = true, price, psrc, page
			end
		end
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

	-- what each stage costs: its quests' gold, the items it asks for (all of them, whatever you own) and its T0 pieces
	local byId = {}
	for _, e in ipairs(res.items) do byId[e.id] = e end
	-- cost of qty of an item, and whether it has no price (so the cost is a floor, not the cost)
	local function itemCost(id, qty)
		local e = byId[id]
		if not e then return 0 end
		if e.src == "vendor" then return (e.unit or 0) * qty end
		if e.src == "ah" then
			if e.best then return e.best * qty end
			return 0, true
		end
		return 0
	end
	for s, stage in ipairs(D.stages) do
		local st = { cost = 0, quests = #stage.quests, done = 0, unpriced = 0 }
		local function count(cost, unpriced)
			st.cost = st.cost + cost
			if unpriced then st.unpriced = st.unpriced + 1 end
		end
		for qi, q in ipairs(stage.quests) do
			if prog.done[s][qi] then
				st.done = st.done + 1
			else
				st.cost = st.cost + (q.gold or 0)
				for _, it in ipairs(q.items or {}) do count(itemCost(self:ResolveItem(it[1], faction), it[2])) end
				if opts.duke and D.hasDuke and s == D.dukeStage and q.name == "Three Kings of Flame" then
					for _, it in ipairs(D.dukeExtras) do count(itemCost(it[1], it[2])) end
				end
			end
		end
		res.stages[s] = st
	end
	for _, p in ipairs(res.t0) do
		local st = res.stages[p.stage]
		if p.cost then st.cost = st.cost + p.cost end
		if opts.buyT0 and not p.have and not p.price and p.bind ~= "BoP" then st.unpriced = st.unpriced + 1 end
	end

	res.fixedGold = res.questGold + res.vendorGold
	res.totalBest = res.fixedGold + res.ahBest + res.t0Gold
	res.totalBuy = res.fixedGold + res.ahBuy + res.t0Gold
	return res
end

-- Full report: what's left (per options) + total cost from scratch
function T05:Report(class, faction)
	local db = T05CalcDB
	local buyT0 = db.buyT0 ~= false             -- on unless turned off
	local remaining = self:Compute(class, faction, { useInv = db.useInv, useProgress = true, duke = db.duke, ahOnly = db.ahOnly, buyT0 = buyT0 })
	local scratch = self:Compute(class, faction, { useInv = false, useProgress = false, duke = db.duke, ahOnly = db.ahOnly, buyT0 = buyT0 })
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
	local function t0part(res) return res.t0Gold > 0 and (", T0 pieces " .. self:Money(res.t0Gold)) or "" end
	self:Print("Total cost from scratch: " .. self:Money(z.totalBest)
		.. "  (quest gold " .. self:Money(z.questGold) .. ", vendor " .. self:Money(z.vendorGold)
		.. ", AH " .. self:Money(z.ahBest) .. t0part(z) .. ")")
	self:Print("Left to pay: " .. self:Money(r.totalBest)
		.. "  (quests " .. self:Money(r.questGold) .. ", vendor " .. self:Money(r.vendorGold)
		.. ", AH " .. self:Money(r.ahBest) .. t0part(r) .. ")")
	if r.t0Unpriced > 0 and T05CalcDB.buyT0 ~= false then
		self:Print(string.format("%d T0 piece(s) to find without an AH price: Bind on Pickup drops, or none on the AH at the last scan.", r.t0Unpriced))
	end
	if r.unpriced > 0 or z.unpriced > 0 then
		self:Print(string.format("|cffff8800%d item(s) without a price|r: run an Auctionator scan at the auction house.",
			max(r.unpriced, z.unpriced)))
	end
	if not self:HasAuctionator() then
		self:Print("|cffff4444Auctionator not detected|r: AH prices are unavailable.")
	end
end

-- Which quests the game says are turned in, and which the chain only implies (a quest after them is turned in). For checking that the
-- ids this addon reads are the ones the game sets.
function T05:PrintQuests()
	local class, faction = self.viewClass, self.viewFaction
	if class ~= self:PlayerClass() or faction ~= self:PlayerFaction() then
		self:Print("This reads your own character: switch to your own class and faction first (/t05 class, /t05 faction, or My character in the window).")
		return
	end
	local prog = self:ComputeProgress(class, faction, true)
	self:Print(string.format("Quests of the chain for %s (the game's own flag, C_QuestLog.IsQuestFlaggedCompleted):", self:ClassName(class)))
	local done, total = 0, 0
	for s, stage in ipairs(D.stages) do
		for qi, q in ipairs(stage.quests) do
			total = total + 1
			local ids = self:QuestIDs(q, s, class, faction)
			local flagged = self:QuestFlagged(ids) or (q.ids == "CLASS" and self:QuestFlagged(D.foreverClassQuests[s]))
			local mark, note = "[ ]", ""
			if prog.done[s][qi] then
				done = done + 1
				mark = "[x]"
				if not flagged then note = "  |cffffa040(the chain says so)|r" end
			else
				local state = self:QuestState(q, s, class, faction)
				if state == "ready" then note = "  |cffffd24d(ready to turn in)|r"
				elseif state == "active" then note = "  |cff9d9d9d(in your log)|r" end
			end
			self:Print(string.format("  %s %s  |cff9d9d9d%s|r%s", mark, self:QuestTitle(q, s, class, faction), table.concat(ids, ", "), note))
		end
	end
	self:Print(string.format("%d of %d turned in. A quest you have finished but see as [ ] has an id this addon does not know: tell its title.", done, total))
end

---------------------------------------------------------------------------
-- Auctionator: everything still to buy, searched all at once, or saved as a list for each stage
---------------------------------------------------------------------------
local LIST_NAME = "T0.5 Calc"

-- An item's name as the auction house searches for it: the game's, once it has loaded the item, else the one in the data.
function T05:SearchName(id)
	local ok, name = pcall(API.GetItemInfo, id)
	if ok and type(name) == "string" and name ~= "" then return name end
	local info = D.items[id]
	return info and info.n or nil
end

-- What to search the auction house for to finish the report r: { searchString, quantity, isExact } for each item, and how many items
-- were left out because the game has not told us their name yet. An item that is cheaper to craft is searched for as its reagents
-- (and a reagent that is cheaper to craft as its own), in the amounts the crafts need; vendor items and loot are not on the auction
-- house. The T0 pieces you do not have are included when the report counts them (they cannot be bought if they are Bind on Pickup).
-- upTo: only what stages 1 to upTo ask for (every stage without it).
function T05:ShoppingTerms(r, upTo)
	upTo = upTo or #D.stages
	local want, order = {}, {}
	local function add(id, qty)
		if not want[id] then want[id] = 0; order[#order + 1] = id end
		want[id] = want[id] + qty
	end
	local function need(id, qty, craft, depth)
		local info = D.items[id]
		if craft and info and info.craft and depth < 3 then
			local crafts = math.ceil(qty / (info.yield or 1))
			for _, part in ipairs(info.craft) do
				local rid, rqty = part[1], part[2]
				local rinfo = D.items[rid]
				if not (rinfo and rinfo.src == "npc") then          -- a vial from a vendor is not on the auction house
					local _, isNpc, viaCraft = self:ReagentPrice(rid, depth + 1)
					if not isNpc then need(rid, rqty * crafts, viaCraft, depth + 1) end
				end
			end
		else
			add(id, qty)
		end
	end
	for _, e in ipairs(r.items) do
		if e.src == "ah" then
			local missing = -e.have
			for s = 1, upTo do missing = missing + (e.byStage[s] or 0) end
			if missing > 0 then need(e.id, missing, e.bestSrc == "craft", 0) end
		end
	end
	if r.buyT0 then
		for _, p in ipairs(r.t0) do
			if p.stage <= upTo and not p.have and p.bind ~= "BoP" then add(p.t0, 1) end
		end
	end
	local terms, skipped = {}, 0
	for _, id in ipairs(order) do
		local name = self:SearchName(id)
		if name and not name:find("[;^\"]") then       -- Auctionator refuses a name with these in it
			terms[#terms + 1] = { searchString = name, quantity = want[id], isExact = true }
		else
			skipped = skipped + 1
		end
	end
	return terms, skipped
end

-- The same test Auctionator makes: its window is open, whichever kind of auction house this client has
function T05:AuctionHouseOpen()
	if AuctionHouseFrame and AuctionHouseFrame:IsShown() then return true end
	return AuctionFrame ~= nil and AuctionFrame:IsShown() and true or false
end

local function atrApi(name)
	local v1 = Auctionator and Auctionator.API and Auctionator.API.v1
	return v1 and type(v1[name]) == "function" and v1[name] or nil
end

function T05:CanSearchAH() return atrApi("MultiSearchAdvanced") ~= nil end
function T05:CanSaveList() return atrApi("CreateShoppingList") ~= nil and atrApi("ConvertToSearchString") ~= nil end

local function skippedNote(skipped)
	return skipped > 0 and string.format(" %d more have no name the game has loaded yet: try again in a moment.", skipped) or ""
end

-- Searches the auction house for the whole list at once (Auctionator's multi-search; the auction house must be open)
function T05:SearchAH(r)
	local search = atrApi("MultiSearchAdvanced")
	if not search then
		self:Print("This needs Auctionator (a version with its search API). Install or update it.")
		return false
	end
	if not self:AuctionHouseOpen() then
		self:Print("Open the auction house first, then try again.")
		return false
	end
	local terms, skipped = self:ShoppingTerms(r)
	if #terms == 0 then
		self:Print("There is nothing to search for." .. skippedNote(skipped))
		return false
	end
	local ok, err = pcall(search, CALLER, terms)
	if not ok then
		self:Print("Auctionator refused the search: " .. tostring(err))
		return false
	end
	self:Print(string.format("Searching the auction house for %d items.%s", #terms, skippedNote(skipped)))
	return true
end

-- The shopping terms split by the stage that needs them: stage s gets what buying for stages 1 to s asks for, less what the stages
-- before it already ask for. So what you own goes to the earliest stage, and the stages' terms add up to the whole list.
function T05:StageShoppingTerms(r)
	local stages, before, skipped = {}, {}, 0
	for s = 1, #D.stages do
		local terms
		terms, skipped = self:ShoppingTerms(r, s)
		stages[s] = {}
		for _, t in ipairs(terms) do
			local qty = t.quantity - (before[t.searchString] or 0)
			if qty > 0 then stages[s][#stages[s] + 1] = { searchString = t.searchString, quantity = qty, isExact = true } end
			before[t.searchString] = t.quantity
		end
	end
	return stages, skipped
end

-- Saves a list in Auctionator for each stage, "T0.5 Calc - Stage 1 - Bracers" and so on (replacing the last ones), to run at the
-- auction house whenever. A stage with nothing left to buy gets an empty list, so an old one does not stay behind. Auctionator opens
-- the list made last, so they are made backwards, the empty ones first: the one that opens is the earliest with something to buy.
function T05:SaveShoppingList(r)
	local convert, create = atrApi("ConvertToSearchString"), atrApi("CreateShoppingList")
	if not (convert and create) then
		self:Print("This needs Auctionator (a version with its shopping list API). Install or update it.")
		return false
	end
	local stages, skipped = self:StageShoppingTerms(r)
	local lists, counts, total = {}, {}, 0
	for s, terms in ipairs(stages) do
		lists[s] = {}
		for _, term in ipairs(terms) do
			local ok, str = pcall(convert, CALLER, term)
			if ok and type(str) == "string" then lists[s][#lists[s] + 1] = str end
		end
		counts[s] = string.format("stage %d: %d", s, #lists[s])
		total = total + #lists[s]
	end
	-- nothing to buy still makes the (empty) lists, or what you have bought would stay listed; names not loaded yet must not wipe them
	if total == 0 and skipped > 0 then
		self:Print("There is nothing to put in a list." .. skippedNote(skipped))
		return false
	end
	for _, empty in ipairs({ true, false }) do
		for s = #D.stages, 1, -1 do
			if (#lists[s] == 0) == empty then
				local ok, err = pcall(create, CALLER, LIST_NAME .. " - " .. D.stages[s].title, lists[s])
				if not ok then
					self:Print("Auctionator could not make the list: " .. tostring(err))
					return false
				end
			end
		end
	end
	self:Print(string.format("Saved an Auctionator shopping list for each stage, named \"%s - Stage ...\" (they replace the last ones). Items by %s. They are in Auctionator's Shopping tab at the auction house.%s",
		LIST_NAME, table.concat(counts, ", "), skippedNote(skipped)))
	return true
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
	local any
	for _, p in ipairs(r.t0) do
		if not p.have then
			if not any then self:Print("T0 pieces to turn in:"); any = true end
			local _, link = self:ItemName(p.t0)
			local note = p.price and (" - " .. self:Money(p.price) .. " on the AH")
				or (p.bind == "BoP" and " - Bind on Pickup" or " - not on the AH")
			self:Print("  " .. (link or self:ItemName(p.t0)) .. note)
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

-- How many of the viewed class's T0 pieces have a price, from any source. A Bind on Pickup piece is never counted: nobody can sell it.
function T05:PrintT0PriceCheck()
	local class = self.viewClass or self:PlayerClass()
	local sellable, priced, bound = 0, 0, 0
	for _, slot in ipairs(D.slotOrder) do
		local id = D.sets[class][slot][1]
		if self:BindType(id) == "BoP" then
			bound = bound + 1
		else
			sellable = sellable + 1
			if self:AHPrice(id) then priced = priced + 1 end
		end
	end
	self:Print(string.format("%d/%d of the T0 pieces for %s that can be bought have a price (%d Bind on Pickup).", priced, sellable,
		self:ClassName(class), bound))
end

function T05:PriceDebug()
	if not Auctionator then
		self:Print("|cffff4444Auctionator is not loaded.|r Check that it is enabled in the addon list (Forever version).")
		self:PrintT0PriceCheck()
		return
	end
	self:Print("Auctionator loaded, version " .. tostring(addonVersion("Auctionator") or "?"))
	if not self:HasAuctionator() then
		self:Print("|cffff4444Auctionator.API.v1.GetAuctionPriceByItemID not found|r: update Auctionator.")
		self:PrintT0PriceCheck()
		return
	end
	self:Print("End-of-scan callback: " .. (self.atrHooked and "|cff40ff40active|r" or "|cffffa040unavailable|r (prices re-read when the AH closes)"))
	local total, priced = 0, 0
	for id, info in pairs(D.items) do
		if info.src == "ah" then
			total = total + 1
			if self:AHPrice(id) then priced = priced + 1 end
		end
	end
	for _, id in ipairs({ 14344, 20520, 12810, 11371, 14342, 13512, 13468 }) do
		local p, src, age = self:AHPrice(id)
		local _, link = self:ItemName(id)
		local txt = p and (self:Money(p) .. " (" .. src .. (age and string.format(", %d day(s) old", age) or "") .. ")")
			or "|cffffa040no price|r"
		self:Print(string.format("  %s (%d): %s", link or self:ItemName(id), id, txt))
	end
	self:Print(string.format("%d/%d AH items have a price.", priced, total))
	self:PrintT0PriceCheck()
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
		if db.buyT0 == nil then db.buyT0 = true end
		db.tab = db.tab or "overview"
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
		T05:RequestRefresh()            -- and let the window's search button know the auction house is open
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
	"AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_SHOW", "MERCHANT_SHOW", "MERCHANT_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do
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
	elseif cmd == "quests" then
		T05:PrintQuests()
	elseif cmd == "minimap" then
		T05:ToggleMinimapButton()
	elseif cmd == "class" then
		local token = classAliases[rest] or string.upper(rest)
		if D.sets[token] then
			T05.viewClass = token
			T05:Print("Showing class: " .. T05:ClassName(token))
			if T05.UI.frame and T05.UI.frame:IsShown() then T05.UI:Refresh() end
		else
			T05:Print("Unknown class. Example: /t05 class druid")
		end
	elseif cmd == "scale" then
		local v = tonumber(rest)
		if v and v >= 0.5 and v <= 1.5 then
			T05.UI:Create()                -- built at the old scale first, so that ApplyScale can keep it where it is
			T05CalcDB.scale = v
			T05.UI:ApplyScale()
			T05:Print("Window scale: " .. v)
		else
			T05:Print("Usage: /t05 scale 0.8   (between 0.5 and 1.5; now " .. (T05CalcDB.scale or 1) .. ")")
		end
	elseif cmd == "reset" then
		T05.UI:ResetWindow()
		T05:Print("The window is back in the middle of the screen at its normal size.")
	elseif cmd == "faction" then
		T05.viewFaction = (rest:sub(1, 1) == "h") and "H" or "A"
		T05:Print("Showing faction: " .. (T05.viewFaction == "H" and "Horde" or "Alliance"))
		if T05.UI.frame and T05.UI.frame:IsShown() then T05.UI:Refresh() end
	else
		T05:Print("/t05 - open the window")
		T05:Print("/t05 total - total cost and amount left to pay, in chat")
		T05:Print("/t05 list - missing items")
		T05:Print("/t05 quests - which quests are turned in, as the game reports it")
		T05:Print("/t05 price - re-read Auctionator prices and check the scan")
		T05:Print("/t05 class <name> - view another class (warrior, mage, druid...)")
		T05:Print("/t05 faction alliance or /t05 faction horde")
		T05:Print("/t05 scale <0.5-1.5> - make the window smaller or larger (or drag its bottom right corner)")
		T05:Print("/t05 reset - put the window back in the middle at its normal size")
		T05:Print("/t05 minimap - hide or show the minimap button")
	end
end
