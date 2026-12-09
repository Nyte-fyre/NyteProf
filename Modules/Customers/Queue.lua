-- Modules/Customers/Queue.lua: customer requests and their life cycle.
-- Two kinds of service, set by the profession definition (service.kind):
--   tradeSlot (Enchanting): waiting -> trading -> enchanted -> done
--     the recipe is cast on their item in the "will not be traded" slot
--   craft (everything else): waiting -> (crafted) -> trading -> placed -> done
--     you craft the item, then put it in the trade window for them
-- A trade that closes before it completes puts the request back to
-- waiting. Profession specifics (which slot, which keywords) come from the
-- profession definition, never from here.
local _, NP = ...
local R, MD, Log = NP.Recipes, NP.MarketData, NP.Log
local Q = { list = {}, recent = {}, invited = {}, seq = 0 }
NP.CustomersQueue = Q

Q.MAX = 20             -- open requests at most
Q.SPAM_LIMIT = 5       -- requests from one player per minute
Q.DONE_LINGER = 30     -- seconds a finished request stays in the list

local function P() return NP.db.profile.customers end
local secret = issecretvalue or function() return false end

function Q.Short(name)
  if type(name) ~= "string" then return "?" end
  if Ambiguate then
    local ok, s = pcall(Ambiguate, name, "none")
    if ok and type(s) == "string" then return s end
  end
  return (name:gsub("%-.*$", ""))
end
local function key(name) return string.lower(Q.Short(name)) end
function Q.Same(a, b) return type(a) == "string" and type(b) == "string" and key(a) == key(b) end

local function open(req) return req.state ~= "done" and req.state ~= "removed" end

function Q:Open()
  local out = {}
  for _, r in ipairs(self.list) do if open(r) then out[#out + 1] = r end end
  return out
end

-- The oldest open request from this customer (optionally for one recipe).
function Q:Find(name, recipeID, recipeName)
  for _, r in ipairs(self.list) do
    if open(r) and Q.Same(r.name, name) then
      if not recipeID and not recipeName then return r end
      if recipeID and r.recipeID == recipeID then return r end
      if not recipeID and recipeName and r.recipeName == recipeName then return r end
    end
  end
end

---------------------------------------------------------------------------
-- Customers' material mode, remembered per name (account-wide)
---------------------------------------------------------------------------
local function modes()
  NP.db.global.customerModes = type(NP.db.global.customerModes) == "table" and NP.db.global.customerModes or {}
  return NP.db.global.customerModes
end

function Q:ModeFor(name) return modes()[key(name)] or "me" end

function Q:SetMode(req, mode)
  req.mode = (mode == "them") and "them" or "me"
  modes()[key(req.name)] = req.mode
end

---------------------------------------------------------------------------
-- Adding
---------------------------------------------------------------------------
-- Returns req, why ("new", "dup") or nil, why ("spam", "unknown",
-- "notRecipe", "full").
function Q:Add(sender, channel, def, recipe)
  local now = GetTime()
  local k = key(sender)
  local hits = self.recent[k] or {}
  for i = #hits, 1, -1 do if now - hits[i] > 60 then table.remove(hits, i) end end
  self.recent[k] = hits
  if #hits >= Q.SPAM_LIMIT then return nil, "spam" end
  hits[#hits + 1] = now

  local known = recipe.recipeID and R:Known(def.id, recipe.recipeID)
  if known == false then
    local p = P()
    if p.whisperUnknown then self:Whisper(sender, string.format(p.unknownText or "Sorry, I don't have %s.", recipe.name or "that one")) end
    return nil, "unknown"
  end
  if not recipe.recipeID and R:Scanned(def.id) then
    -- a recipe item or name we couldn't match, and this profession's
    -- recipes are known: it isn't one of yours
    local p = P()
    if p.whisperUnknown then self:Whisper(sender, string.format(p.unknownText or "Sorry, I don't have %s.", recipe.name or "that one")) end
    return nil, "unknown"
  end
  if known == nil then
    -- recipes never read (or a recipe item we couldn't match): only take
    -- what looks like a recipe of this profession
    if def.recipeNamePattern and not tostring(recipe.name or ""):find(def.recipeNamePattern) then
      return nil, "notRecipe"
    end
  end

  local existing = self:Find(sender, recipe.recipeID, recipe.name)
  if existing then
    existing.at = now
    return existing, "dup"
  end
  if #self:Open() >= Q.MAX then return nil, "full" end

  self.seq = self.seq + 1
  local req = {
    id = self.seq, name = sender, short = Q.Short(sender), channel = channel,
    prof = def.id, recipeID = recipe.recipeID, recipeName = recipe.name or "?",
    at = now, state = "waiting", known = known, mode = self:ModeFor(sender),
  }
  self.list[#self.list + 1] = req
  self:Invite(req)
  return req, "new"
end

function Q:Remove(req)
  req.state = "removed"
  for i, r in ipairs(self.list) do
    if r == req then table.remove(self.list, i) break end
  end
  if self.trade and self.trade.req == req then self.trade.req = nil end
  if self.castReq == req then self.castReq = nil end
end

function Q:ClearDone()
  for i = #self.list, 1, -1 do
    if self.list[i].state == "done" then table.remove(self.list, i) end
  end
end

---------------------------------------------------------------------------
-- Group
---------------------------------------------------------------------------
local function inGroup(name)
  return ((UnitInParty and UnitInParty(name)) or (UnitInRaid and UnitInRaid(name))) and true or false
end

-- "grouped", "invited", "cooldown", "notLeader", "full", "off"
function Q:Invite(req, manual)
  local p = P()
  if not manual and not p.autoInvite then return "off" end
  if inGroup(req.short) then req.grouped = true return "grouped" end
  local me = UnitName and UnitName("player")
  if me and Q.Same(req.name, me) then return "self" end
  local k = key(req.name)
  if not manual then
    local last = self.invited[k]
    if last and GetTime() - last < (p.inviteCooldown or 60) then return "cooldown" end
  end
  if IsInGroup and IsInGroup() then
    local lead = (UnitIsGroupLeader and UnitIsGroupLeader("player")) or (UnitIsGroupAssistant and UnitIsGroupAssistant("player"))
    if not lead then req.note = "Can't invite: you're not the party leader." return "notLeader" end
    if not (IsInRaid and IsInRaid()) and (GetNumGroupMembers and GetNumGroupMembers() or 0) >= 5 then
      req.note = "Can't invite: the party is full."
      return "full"
    end
  end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or _G.InviteUnit
  local ok = invite and pcall(invite, req.name) or false
  self.invited[k] = GetTime()
  req.invited = true
  req.note = nil
  Log:Add("invite", { who = req.short, ok = ok, manual = manual and true or false })
  return "invited"
end

function Q:RosterChanged()
  for _, r in ipairs(self:Open()) do
    local now = inGroup(r.short)
    if now and not r.grouped then
      r.grouped = true
      r.note = nil
    elseif r.grouped and not now then
      r.grouped = false
      r.note = "Left the group."
    end
  end
end

-- Texts the addon whispered in the last 30 seconds (so a whisper to
-- yourself doesn't read its own reply as a new request).
Q.sent = {}
function Q:JustSent(text)
  local at = self.sent[text]
  return at ~= nil and GetTime() - at < 30
end

-- At most this many automatic whispers in 10 seconds, whoever asks (a
-- flood of requests can't make you spam chat).
Q.WHISPER_BURST = 10
Q.whisperTimes = {}

function Q:Whisper(name, text)
  if not (name and text and text ~= "" and SendChatMessage) then return false end
  local now = GetTime()
  local times = self.whisperTimes
  for i = #times, 1, -1 do if now - times[i] > 10 then table.remove(times, i) end end
  if #times >= Q.WHISPER_BURST then
    Log:Add("whisperHeld", { who = Q.Short(name) })
    return false
  end
  times[#times + 1] = now
  self.sent[text] = now
  local ok = pcall(SendChatMessage, text, "WHISPER", nil, name)
  Log:Add("whisper", { who = Q.Short(name), ok = ok })
  return ok
end

---------------------------------------------------------------------------
-- Trade window
---------------------------------------------------------------------------
local function itemIDFromLink(link)
  return type(link) == "string" and not secret(link) and tonumber(link:match("|Hitem:(%d+)")) or nil
end

-- itemID -> count in the customer's trade slots (1-6).
function Q:TradeCounts()
  local out = {}
  if not (self.trade and GetTradeTargetItemLink) then return out end
  for slot = 1, 6 do
    local id = itemIDFromLink(GetTradeTargetItemLink(slot))
    if id then
      local _, _, qty = GetTradeTargetItemInfo(slot)
      out[id] = (out[id] or 0) + ((type(qty) == "number" and qty) or 1)
    end
  end
  return out
end

local function serviceKind(req)
  local def = req and NP:Profession(req.prof)
  return def and def.service and def.service.kind or "tradeSlot"
end
Q.ServiceKind = serviceKind

local function serviceSlot(req)
  local def = req and NP:Profession(req.prof)
  return def and def.service and def.service.slot or 7
end
Q.ServiceSlot = serviceSlot

-- The customer's item in the service slot: link, name, enchantment text
function Q:TargetItem(req)
  if not (self.trade and GetTradeTargetItemInfo) then return nil end
  local slot = serviceSlot(req or self.trade.req)
  local name, _, _, _, _, enchantment = GetTradeTargetItemInfo(slot)
  if not name or secret(name) then return nil end
  return { name = name, link = GetTradeTargetItemLink and GetTradeTargetItemLink(slot), enchantment = enchantment }
end

local GetItemCount = (C_Item and C_Item.GetItemCount) or _G.GetItemCount

-- Materials of a request: { list = { {id, name, need, have, trade} }, cost,
-- costPartial, haveAll, tradeAll } or nil when the recipe isn't known yet.
function Q:Mats(req)
  local entry = req.recipeID and R:Get(req.prof, req.recipeID)
  if not entry then return nil end
  local inTrade = (self.trade and self.trade.req == req) and self:TradeCounts() or {}
  local out = { list = {}, cost = 0, haveAll = true, tradeAll = true }
  for i = 1, #entry.r, 2 do
    local id, need = entry.r[i], entry.r[i + 1]
    local have = (GetItemCount and GetItemCount(id)) or 0
    local t = inTrade[id] or 0
    local price = MD:Price(id)
    if price then out.cost = out.cost + price * need else out.costPartial = true end
    out.list[#out.list + 1] = { id = id, name = NP.GetItemInfo(id) or ("item:" .. id), need = need, have = have, trade = t }
    if have < need then out.haveAll = false end
    if t < need then out.tradeAll = false end
  end
  return out
end

---------------------------------------------------------------------------
-- The quote whisper: "Enchant X: 1x [Large Brilliant Shard] 1g, ... About 1g 5s."
---------------------------------------------------------------------------
-- Money as plain text for chat (no textures or colors): "1g 5s", "12s 40c".
function Q.PlainMoney(copper)
  local c = math.floor((copper or 0) + 0.5)
  local g, s = math.floor(c / 10000), math.floor(c / 100) % 100
  c = c % 100
  if g > 0 then return s > 0 and (g .. "g " .. s .. "s") or (g .. "g") end
  if s > 0 then return c > 0 and (s .. "s " .. c .. "c") or (s .. "s") end
  return c .. "c"
end

function Q.ItemLink(id)
  local name, link = NP.GetItemInfo(id)
  if type(link) == "string" and not secret(link) then return link end
  if type(name) == "string" and not secret(name) then return "[" .. name .. "]" end
  return "item " .. id
end

Q.QUOTE_END = {
  tradeSlot = "Trade me the materials, then open a trade again with your item in the \"Will not be traded\" slot.",
  craft = "Trade me the materials and I'll make it.",
}

-- The whisper lines (each under the 255 character chat limit), or nil when
-- the recipe's materials aren't known.
function Q:QuoteLines(req)
  local entry = req.recipeID and R:Get(req.prof, req.recipeID)
  if not entry or #entry.r == 0 then return nil end
  local parts, total, partial = {}, 0, false
  for i = 1, #entry.r, 2 do
    local id, need = entry.r[i], entry.r[i + 1]
    local price = MD:Price(id)
    local t = need .. "x " .. Q.ItemLink(id)
    if price then
      t = t .. " " .. Q.PlainMoney(price * need)
      total = total + price * need
    else
      partial = true
    end
    parts[#parts + 1] = t
  end
  local lines, cur = {}, req.recipeName .. ": "
  for i, part in ipairs(parts) do
    local sep = (i > 1) and ", " or ""
    if #cur + #sep + #part > 250 then
      lines[#lines + 1] = cur
      cur, sep = "", ""
    end
    cur = cur .. sep .. part
  end
  local tail = ""
  if total > 0 then tail = ". About " .. Q.PlainMoney(total) .. (partial and "+" or "") .. " at market prices." end
  local p = P()
  local finish = p.quoteEnd
  if type(finish) ~= "string" or not finish:find("%S") then finish = Q.QUOTE_END[serviceKind(req)] or Q.QUOTE_END.craft end
  if #cur + #tail <= 250 then cur = cur .. tail else lines[#lines + 1] = cur cur = tail:gsub("^%. ", "") end
  lines[#lines + 1] = cur
  lines[#lines + 1] = finish
  return lines
end

-- Asks the game for item data it doesn't have yet (a link needs it).
-- true when every item is ready now.
function Q.WarmItems(ids)
  local ready = true
  for _, id in ipairs(ids) do
    local _, link = NP.GetItemInfo(id)
    if not link then
      ready = false
      if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    end
  end
  return ready
end

local function reagentIDs(req)
  local entry = req.recipeID and R:Get(req.prof, req.recipeID)
  local ids = {}
  if entry then for i = 1, #entry.r, 2 do ids[#ids + 1] = entry.r[i] end end
  return ids
end
Q.ReagentIDs = reagentIDs

-- Whispers the quote. Items the game hasn't loaded yet would show as
-- "item 7078", so it waits for them (up to 3 seconds) first.
Q.QUOTE_WAIT, Q.QUOTE_STEP = 3, 0.3
function Q:SendQuote(req, waited)
  if not (req.recipeID and R:Get(req.prof, req.recipeID)) then return false end
  waited = waited or 0
  if not Q.WarmItems(reagentIDs(req)) and waited < Q.QUOTE_WAIT then
    req.quoted = "waiting"
    C_Timer.After(Q.QUOTE_STEP, function()
      if open(req) then Q:SendQuote(req, waited + Q.QUOTE_STEP) end
    end)
    return true
  end
  local lines = self:QuoteLines(req)
  if not lines then return false end
  for _, l in ipairs(lines) do self:Whisper(req.name, l) end
  req.quoted = true
  req.mode = "them" -- they were asked to bring the materials
  return true
end

---------------------------------------------------------------------------
-- What they still owe: materials not yet received (over every trade with
-- them for this request, plus what's in the open trade now), and what
-- those cost at market prices.
---------------------------------------------------------------------------
-- Returns { {id, n, price}... }, cost, partial (some unpriced)
function Q:Missing(req, countTrade)
  local entry = req and req.recipeID and R:Get(req.prof, req.recipeID)
  if not entry then return {}, 0, false end
  local inTrade = (countTrade and self.trade and self.trade.req == req) and self:TradeCounts() or {}
  local got = req.received or {}
  local out, cost, partial = {}, 0, false
  for i = 1, #entry.r, 2 do
    local id, need = entry.r[i], entry.r[i + 1]
    local n = need - (got[id] or 0) - (inTrade[id] or 0)
    if n > 0 then
      local price = MD:Price(id)
      out[#out + 1] = { id = id, n = n, price = price }
      if price then cost = cost + price * n else partial = true end
    end
  end
  return out, cost, partial
end

function Q.MissingText(list, links)
  local parts = {}
  for _, x in ipairs(list) do
    parts[#parts + 1] = x.n .. "x " .. (links and Q.ItemLink(x.id) or (NP.GetItemInfo(x.id) or ("item " .. x.id)))
  end
  return table.concat(parts, ", ")
end

-- Adds a completed trade's materials to the request (only its reagents,
-- up to what it needs). true when any of them came.
function Q:AddReceived(req, t)
  local entry = req and req.recipeID and R:Get(req.prof, req.recipeID)
  if not (entry and t) then return false end
  local need = {}
  for i = 1, #entry.r, 2 do need[entry.r[i]] = entry.r[i + 1] end
  req.received = req.received or {}
  local any = false
  for _, x in ipairs(t.got or {}) do
    if x.id and need[x.id] then
      req.received[x.id] = math.min(need[x.id], (req.received[x.id] or 0) + x.qty)
      any = true
    end
  end
  return any
end

-- Money check while trading: the materials you'd use that they didn't
-- bring, against the gold they put in. short (bool), cost, money, partial
function Q:MoneyCheck()
  local t = self.trade
  local req = t and t.req
  if not req then return false end
  local _, cost, partial = self:Missing(req, true)
  local money = (GetTargetTradeMoney and GetTargetTradeMoney()) or 0
  if type(money) ~= "number" or secret(money) then money = 0 end
  return cost > 0 and money < cost, cost, money, partial
end

-- The item a request's recipe makes (craft service), or nil.
function Q:Output(req)
  local entry = req and req.recipeID and R:Get(req.prof, req.recipeID)
  return entry and entry.o or nil
end

-- Can the action button fire for this request? ok, reason, action
-- action: "cast" (enchant their trade-slot item), "craft" (make the item),
-- "place" (put the made item in the trade window).
function Q:Ready(req)
  if not req then
    return false, self.trade and "No request for this trade partner." or "Waiting for a customer to open a trade."
  end
  if not req.recipeID then
    local def = NP:Profession(req.prof)
    return false, "Unknown recipe: open " .. (def and def.name or "the profession") .. " once so Nyte Prof can read it."
  end
  local trading = self.trade and self.trade.req == req
  if serviceKind(req) == "craft" then return self:ReadyCraft(req, trading) end
  if not trading then return false, "Waiting for " .. req.short .. " to open a trade." end
  if req.state == "enchanted" then return false, "Done: accept the trade." end
  if not self:TargetItem(req) then return false, "Waiting for their item in \"Will not be traded\"." end
  local m = self:Mats(req)
  if m and not m.haveAll then
    if req.mode == "them" and m.tradeAll then
      return false, "Their materials are in the trade: accept it, then trade again for the " .. string.lower(NP:Profession(req.prof) and NP:Profession(req.prof).service and NP:Profession(req.prof).service.verb or "craft") .. "."
    end
    if req.mode == "them" then
      local miss = self:Missing(req, true)
      if #miss > 0 then return false, "Still need: " .. Q.MissingText(miss, false) .. "." end
      return false, "Waiting for their materials."
    end
    return false, "You're short on materials."
  end
  return true, nil, "cast"
end

function Q:ReadyCraft(req, trading)
  local out = self:Output(req)
  if not out then return false, "This recipe makes no item to trade." end
  if req.state == "placed" then return false, "It's in the trade: accept it." end
  local have = (GetItemCount and GetItemCount(out)) or 0
  if have > 0 then
    if trading then return true, nil, "place" end
    return false, "Made: waiting for " .. req.short .. " to open a trade."
  end
  local m = self:Mats(req)
  if m and not m.haveAll then
    if req.mode == "them" and trading and m.tradeAll then
      return false, "Their materials are in the trade: accept it, then craft."
    end
    if req.mode == "them" then
      local miss = self:Missing(req, trading)
      if #miss > 0 then return false, "Still need: " .. Q.MissingText(miss, false) .. "." end
      return false, "Waiting for their materials."
    end
    return false, "You're short on materials."
  end
  return true, nil, "craft"
end

-- The request the action button works on: the trade partner's while
-- trading, else the first craft request that can be made now.
function Q:ActionRequest()
  if self.trade then return self.trade.req end
  for _, r in ipairs(self:Open()) do
    if serviceKind(r) == "craft" then
      local ready, _, action = self:Ready(r)
      if ready and action == "craft" then return r end
    end
  end
  -- nothing to make now: show where the oldest request stands
  return self:Open()[1]
end

---------------------------------------------------------------------------
-- Putting a made item into the trade window (craft service)
---------------------------------------------------------------------------
local C = C_Container
local function bagSlots(bag)
  local fn = (C and C.GetContainerNumSlots) or _G.GetContainerNumSlots
  return fn and fn(bag) or 0
end
local function bagItem(bag, slot)
  local info = C and C.GetContainerItemInfo and C.GetContainerItemInfo(bag, slot)
  if type(info) == "table" then return info.itemID, info.isLocked and true or false end
  local getID = (C and C.GetContainerItemID) or _G.GetContainerItemID
  return getID and getID(bag, slot), false
end

-- bag, slot of an unlocked stack of the item, or nil
function Q.FindInBags(itemID)
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, bagSlots(bag) do
      local id, locked = bagItem(bag, slot)
      if id == itemID and not locked then return bag, slot end
    end
  end
end

-- The first empty slot on your side of the trade (1-6), or nil.
function Q.FreeTradeSlot()
  if not GetTradePlayerItemLink then return nil end
  for i = 1, 6 do
    if not GetTradePlayerItemLink(i) then return i end
  end
end

-- Is the item on your side of the trade?
function Q:InMyTrade(itemID)
  if not (itemID and GetTradePlayerItemLink) then return false end
  for i = 1, 6 do
    local link = GetTradePlayerItemLink(i)
    if type(link) == "string" and not secret(link) and tonumber(link:match("|Hitem:(%d+)")) == itemID then return true end
  end
  return false
end

-- Puts one made item for the request into the trade (inside your click).
function Q:PlaceInTrade(req)
  local out = self:Output(req)
  local bag, slot
  if out then bag, slot = Q.FindInBags(out) end
  local tslot = Q.FreeTradeSlot()
  local entry = { recipe = req.recipeID, item = out, bag = bag, slot = slot, tslot = tslot }
  if not (bag and tslot) then
    req.note = not bag and "Couldn't find it in your bags." or "Your side of the trade is full."
    entry.ok = false
    Log:Add("place", entry)
    return false
  end
  local pickup = (C and C.PickupContainerItem) or _G.PickupContainerItem
  if ClearCursor then ClearCursor() end
  local okPick, errPick = pcall(pickup, bag, slot)
  local okClick, errClick = false, nil
  if okPick then okClick, errClick = pcall(ClickTradeButton, tslot) end
  entry.ok = okPick and okClick
  entry.err = (not okPick and tostring(errPick)) or (not okClick and tostring(errClick)) or nil
  Log:Add("place", entry)
  return entry.ok
end

function Q:TradePlayerChanged()
  local req = self.trade and self.trade.req
  if not req or serviceKind(req) ~= "craft" then return end
  if self:InMyTrade(self:Output(req)) then
    req.state = "placed"
    req.note = nil
  elseif req.state == "placed" then
    req.state = "trading"
  end
end

function Q:TradeShown()
  local partner = UnitName and UnitName("NPC")
  if secret(partner) then partner = nil end
  local req = partner and self:Find(partner)
  self.trade = { partner = partner, req = req, at = GetTime() }
  if req then req.state = "trading" req.note = nil end
  Log:Add("tradeShow", { partner = partner and Q.Short(partner), matched = req ~= nil, recipe = req and req.recipeID })
end

-- What the partner is giving (slots 1-6 and money), kept up to date so it
-- can be printed once the trade completes.
function Q:SnapshotTrade()
  local t = self.trade
  if not t then return end
  local got = {}
  if GetTradeTargetItemLink then
    for slot = 1, 6 do
      local link = GetTradeTargetItemLink(slot)
      if type(link) == "string" and not secret(link) then
        local _, _, qty = GetTradeTargetItemInfo(slot)
        got[#got + 1] = { link = link, id = itemIDFromLink(link), qty = (type(qty) == "number" and qty) or 1 }
      end
    end
  end
  t.got = got
  local money = GetTargetTradeMoney and GetTargetTradeMoney()
  t.money = (type(money) == "number" and not secret(money)) and money or 0
end

-- "Received 1x [Large Brilliant Shard] and 5g from Bob." (nil: nothing came)
function Q.ReceivedText(t)
  if not t then return nil end
  local parts = {}
  for _, x in ipairs(t.got or {}) do parts[#parts + 1] = x.qty .. "x " .. x.link end
  if (t.money or 0) > 0 then parts[#parts + 1] = NP.Money(t.money) end
  if #parts == 0 then return nil end
  local list = parts[1]
  if #parts > 1 then list = table.concat(parts, ", ", 1, #parts - 1) .. " and " .. parts[#parts] end
  return "Received " .. list .. " from " .. Q.Short(t.partner) .. "."
end

-- Did this trade bring every material of the request?
function Q.CoversMats(t, req)
  local entry = req and req.recipeID and R:Get(req.prof, req.recipeID)
  if not (t and entry and #entry.r > 0) then return false end
  local got = {}
  for _, x in ipairs(t.got or {}) do if x.id then got[x.id] = (got[x.id] or 0) + x.qty end end
  for i = 1, #entry.r, 2 do
    if (got[entry.r[i]] or 0) < entry.r[i + 1] then return false end
  end
  return true
end

function Q:TradeItemChanged()
  self:SnapshotTrade()
  local req = self.trade and self.trade.req
  if not req then return end
  local item = self:TargetItem(req)
  if item and item.enchantment and req.castAt and not req.castSeen then
    -- the enchant shows on their item: it landed
    req.castSeen = true
    req.state = "enchanted"
  end
  Log:Add("tradeItem", { item = item and item.name, enchantment = item and item.enchantment })
end

function Q:TradeComplete()
  local t = self.trade or self.lastTrade
  if t then t.completed = true end
  if self.closedPending then self:FinishTrade() end
end

function Q:TradeClosed()
  if not self.trade then return end
  self.lastTrade = self.trade
  self.trade = nil
  self.closedPending = true
  -- the "trade complete" message can come just before or just after
  C_Timer.After(0.5, function() if Q.closedPending then Q:FinishTrade() end end)
end

function Q:FinishTrade()
  self.closedPending = false
  local t = self.lastTrade
  local req = t and t.req
  local p = P()
  if t and t.completed and not t.reported then
    t.reported = true
    local text = p.printReceived ~= false and Q.ReceivedText(t)
    local still
    if req and open(req) and req.state ~= "enchanted" and req.state ~= "placed" and self:AddReceived(req, t) then
      local missing = self:Missing(req, false)
      if #missing == 0 then
        req.matsIn = true
        local def = NP:Profession(req.prof)
        local verb = string.lower(def and def.service and def.service.verb or "craft")
        if text then
          text = text .. " That's everything for " .. req.recipeName
            .. (serviceKind(req) == "tradeSlot" and (": trade again for the " .. verb .. ".") or ".")
        end
      else
        still = missing
        if text then text = text .. " Still need: " .. Q.MissingText(missing, true) .. "." end
      end
    end
    if text then NP.Print(text) end
    if still and p.whisperStillNeed ~= false then
      self:Whisper(req.name, "Still need: " .. Q.MissingText(still, true) .. " for " .. req.recipeName .. ".")
    end
    Log:Add("received", { who = t.partner and Q.Short(t.partner), items = #(t.got or {}), money = t.money,
      mats = req and req.matsIn or nil })
  end
  if not req or not open(req) then return end
  if t.completed and (req.state == "enchanted" or req.state == "placed") then
    req.state = "done"
    req.doneAt = GetTime()
    if p.whisperDone then self:Whisper(req.name, p.doneText or "Done, thanks!") end
    Log:Add("done", { who = req.short, recipe = req.recipeID })
    C_Timer.After(Q.DONE_LINGER, function()
      if req.state == "done" then Q:Remove(req) if Q.onChange then pcall(Q.onChange) end end
    end)
  else
    if req.state == "enchanted" or req.state == "trading" or req.state == "placed" then req.state = "waiting" end
    req.castAt, req.castSeen = nil, nil
    if not t.completed then req.note = "Trade closed." end
    Log:Add("tradeEnd", { who = req.short, completed = t.completed and true or false })
  end
end

-- the cast: UNIT_SPELLCAST_SUCCEEDED / FAILED for the recipe the button started
function Q:SpellEvent(event, spellID)
  local req = self.castReq
  if not req or not req.castAt or GetTime() - req.castAt > 15 then return end
  if spellID ~= req.recipeID and spellID ~= req.castSpellID then return end
  Log:Add("spell", { e = event, spell = spellID })
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    req.castSeen = true
    req.note = nil
    if serviceKind(req) == "craft" then
      req.crafted = true
    else
      req.state = "enchanted"
    end
  else
    req.note = "The cast failed."
  end
end

function Q:ErrorMessage(msg)
  local req = self.castReq
  if not req or not req.castAt or GetTime() - req.castAt > 5 then return end
  if type(msg) == "string" and not secret(msg) then
    req.note = msg
    Log:Add("castError", { msg = msg })
  end
end
