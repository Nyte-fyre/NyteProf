-- Modules/Customers/Queue.lua: customer requests and their life cycle.
--   waiting -> (invited / in group) -> trading -> enchanted -> done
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

function Q:Whisper(name, text)
  if not (name and text and text ~= "" and SendChatMessage) then return false end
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

-- Can the cast button fire for this request? ok, reason
function Q:Ready(req)
  if not req then return false, "No request for this trade partner." end
  if not (self.trade and self.trade.req == req) then return false, "Waiting for " .. req.short .. " to open a trade." end
  if req.state == "enchanted" then return false, "Done: accept the trade." end
  if not req.recipeID then
    local def = NP:Profession(req.prof)
    return false, "Unknown recipe: open " .. (def and def.name or "the profession") .. " once so Nyte Prof can read it."
  end
  if not self:TargetItem(req) then return false, "Waiting for their item in \"Will not be traded\"." end
  local m = self:Mats(req)
  if m and not m.haveAll then
    if req.mode == "them" and m.tradeAll then
      return false, "Their materials are in the trade: accept it, then trade again for the enchant."
    end
    return false, req.mode == "them" and "Waiting for their materials." or "You're short on materials."
  end
  return true
end

function Q:TradeShown()
  local partner = UnitName and UnitName("NPC")
  if secret(partner) then partner = nil end
  local req = partner and self:Find(partner)
  self.trade = { partner = partner, req = req, at = GetTime() }
  if req then req.state = "trading" req.note = nil end
  Log:Add("tradeShow", { partner = partner and Q.Short(partner), matched = req ~= nil, recipe = req and req.recipeID })
end

function Q:TradeItemChanged()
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
  if not req or not open(req) then return end
  local p = P()
  if t.completed and req.state == "enchanted" then
    req.state = "done"
    req.doneAt = GetTime()
    if p.whisperDone then self:Whisper(req.name, p.doneText or "Done, thanks!") end
    Log:Add("done", { who = req.short, recipe = req.recipeID })
    C_Timer.After(Q.DONE_LINGER, function()
      if req.state == "done" then Q:Remove(req) if Q.onChange then pcall(Q.onChange) end end
    end)
  else
    if req.state == "enchanted" or req.state == "trading" then req.state = "waiting" end
    req.castAt, req.castSeen = nil, nil
    if not t.completed then req.note = "Trade closed." end
    Log:Add("tradeEnd", { who = req.short, completed = t.completed and true or false })
  end
end

-- the cast: UNIT_SPELLCAST_SUCCEEDED / FAILED for the recipe while trading
function Q:SpellEvent(event, spellID)
  local req = self.trade and self.trade.req
  if not req or not req.castAt or GetTime() - req.castAt > 15 then return end
  if spellID ~= req.recipeID and spellID ~= req.castSpellID then return end
  Log:Add("spell", { e = event, spell = spellID })
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    req.state = "enchanted"
    req.castSeen = true
    req.note = nil
  else
    req.note = "The cast failed."
  end
end

function Q:ErrorMessage(msg)
  local req = self.trade and self.trade.req
  if not req or not req.castAt or GetTime() - req.castAt > 5 then return end
  if type(msg) == "string" and not secret(msg) then
    req.note = msg
    Log:Add("castError", { msg = msg })
  end
end
