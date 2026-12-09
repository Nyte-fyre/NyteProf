-- Core/MarketData.lua: the ONLY file that reads Goonberg Terminal.
-- Without Goonberg, prices come from NyteProf's own AH scan (PriceScan),
-- vendor prices it has seen, and the standard disenchant table.
-- Everything else in NyteProf asks this layer for prices, listings and
-- salvage (disenchant, later prospect/mill) values. If Goonberg changes its
-- format, only this file changes. It never writes to Goonberg's tables,
-- never calls its scanner, and never patches its files.
--
-- Goonberg facts this relies on (see NOTES.md):
--   _G.GoonbergTerminal          its namespace; .db is set at ADDON_LOADED
--   GT:Realm()                   the market being shown (faction or neutral AH)
--   GT:Item(id, realm)           read-only item view (own scans + daily pack)
--     .min .qty .cnt .seen .packT .shared .imported .src
--   GT:CutRate()                 0.05 faction AH, 0.15 neutral
--   GT.Disenchant:Value(id)      value (before the AH cut), complete, parts
--   GT:On(event, fn)             FI_SCAN_DONE, FI_DATA_MERGED, FI_MARKET_CHANGED,
--                                FI_DISENCHANT_LEARNED
local _, NP = ...
local MD = { bump = 0, listeners = {} }
NP.MarketData = MD

local function GT()
  local g = _G.GoonbergTerminal
  if type(g) == "table" and type(g.db) == "table" and type(g.Realm) == "function" then return g end
end
MD._GT = GT -- (tests swap _G.GoonbergTerminal; nothing else should call this)

-- Goonberg installed (even if not ready yet): read only Goonberg
local function goonInstalled()
  if _G.GoonbergTerminal then return true end
  return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("GoonbergTerminal") and true or false
end
local function PS() return NP.PriceScan end

-- "goonberg" or "own": where prices come from
function MD:Source() return goonInstalled() and "goonberg" or "own" end

local function ownMarket() return PS():Market() end

local function realmOf(g)
  local ok, realm = pcall(g.Realm, g)
  if ok and type(realm) == "table" and type(realm.items) == "table" then return realm end
end

-- "ok", "missing" (Goonberg not installed / not loaded) or "noscan" (loaded,
-- but no prices on this market yet). Second value: a reason for the UI.
function MD:Status()
  local g = GT()
  if not g and not goonInstalled() then
    local m = ownMarket()
    if m and next(m.items) then return "ok" end
    return "noscan", "No Auction House prices yet. Open the Auction House: Nyte Prof scans it (once every 15 minutes)."
  end
  if not g then
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("GoonbergTerminal")
    if loaded then return "missing", "Goonberg Terminal is loaded but not ready yet." end
    return "missing", "Goonberg Terminal not found. Install or enable it to see disenchant deals."
  end
  local realm = realmOf(g)
  if not realm or next(realm.items) == nil then
    return "noscan", "No Auction House prices yet on this market. Open the AH and let Goonberg Terminal scan."
  end
  return "ok"
end

function MD:Available() return self:Status() == "ok" end

function MD:GoonbergVersion()
  local g = GT()
  return g and g.version or nil
end

-- A key that changes whenever prices or values could have changed: cached
-- results are good while it stays the same.
function MD:Version()
  local g = GT()
  if not g then
    if goonInstalled() then return "none" end
    local m = ownMarket()
    return table.concat({ "own", PS().Key(PS().market), tostring(m and m.lastScan or 0),
      tostring(PS().version), tostring(self.bump) }, "|")
  end
  local realm = realmOf(g)
  return table.concat({ tostring(g.realmKey), tostring(g.market), tostring(realm and realm.lastScan or 0),
    tostring(realm and realm.liveScan or 0), tostring(self.bump) }, "|")
end

function MD:MarketName()
  local g = GT()
  if not g and not goonInstalled() then
    return PS().market == "neutral" and "Neutral AH" or ((UnitFactionGroup and UnitFactionGroup("player") or "Your") .. " AH")
  end
  if not g or type(g.MarketName) ~= "function" then return "?" end
  local ok, name = pcall(g.MarketName, g)
  return ok and name or "?"
end

-- The AH's cut on a sale at the market being shown (0.05 = 5%).
function MD:CutRate()
  local g = GT()
  if g and type(g.CutRate) == "function" then
    local ok, cut = pcall(g.CutRate, g)
    if ok and type(cut) == "number" then return cut end
  end
  if not g and not goonInstalled() and PS().market == "neutral" then return 0.15 end
  return 0.05
end

-- When the newest data on this market was taken (scan or merge), or nil.
function MD:LastScan()
  local g = GT()
  if not g and not goonInstalled() then
    local m = ownMarket()
    return m and (m.lastScan or 0) > 0 and m.lastScan or nil
  end
  local realm = g and realmOf(g)
  if not realm then return nil end
  local t = math.max(realm.liveScan or 0, realm.lastScan or 0)
  return t > 0 and t or nil
end

-- Every item id with price data on the market being shown.
function MD:ItemIDs()
  local g = GT()
  local ids = {}
  if not g and not goonInstalled() then
    local m = ownMarket()
    for id in pairs(m and m.items or {}) do
      if type(id) == "number" then ids[#ids + 1] = id end
    end
    return ids
  end
  local realm = g and realmOf(g)
  if not realm then return ids end
  for id in pairs(realm.items) do
    if type(id) == "number" then ids[#ids + 1] = id end
  end
  return ids
end

-- The cheapest current listing of an item:
--   { id, buyout (copper per unit), qty, auctions, time, age, source, srcName }
-- source: "scan" (your scan), "guild" (a guildmate's scan), "daily"
-- (Goonberg Data, Blizzard's daily prices), "import" (Auctionator / seed).
-- nil when it isn't listed.
function MD:Listing(id, now)
  local g = GT()
  if not g and not goonInstalled() then
    local it = PS():Item(id)
    if type(it) ~= "table" or not it.min or not it.seen then return nil end
    now = now or time()
    return { id = id, buyout = it.min, qty = it.qty, auctions = it.cnt, time = it.seen,
      age = math.max(0, now - it.seen), source = "scan" }
  end
  local realm = g and realmOf(g)
  if not realm then return nil end
  local ok, it = pcall(g.Item, g, id, realm)
  if not ok or type(it) ~= "table" then it = realm.items[id] end
  if type(it) ~= "table" then return nil end
  local seen, packT = it.seen or 0, it.packT or 0
  local buyout = it.min
  if not buyout and packT > seen then buyout = it.mkt end
  if type(buyout) ~= "number" or buyout <= 0 then return nil end
  local t = math.max(seen, packT)
  if t <= 0 then return nil end
  local source
  if packT > 0 and packT >= seen then source = "daily"
  elseif it.shared then source = "guild"
  elseif it.imported and it.imported >= seen then source = "import"
  else source = "scan" end
  now = now or time()
  return {
    id = id, buyout = buyout, qty = it.qty, auctions = it.cnt, time = t, age = math.max(0, now - t),
    source = source, srcName = it.src,
  }
end

-- What one unit of an item is worth (Goonberg's "value price": its market
-- price, capped by its usual price). For material costs in later phases.
function MD:Price(id)
  local g = GT()
  if not g then
    if goonInstalled() then return nil end
    return PS():Price(id) or PS():Vendor(id)
  end
  local fn = g.ValuePrice or g.Price
  if type(fn) ~= "function" then return nil end
  local ok, p = pcall(fn, g, id)
  if ok and type(p) == "number" and p > 0 then return p end
end

-- Goonberg's own window when it's docked beside the AH (so NyteProf can sit
-- next to it instead of on top of it), else nil.
function MD:GoonbergDockedFrame()
  local g = GT()
  local f = g and type(g.UI) == "table" and g.UI.frame
  if type(f) == "table" and f.IsShown and f:IsShown() and f.docked then return f end
end

---------------------------------------------------------------------------
-- Crafting prices (Goonberg's crafting maths, GT.Crafting).
---------------------------------------------------------------------------
-- What getting `qty` of a reagent costs per unit: the cheaper of an NPC
-- vendor and buying it on the AH. unit, source ("vendor" | "ah") or nil.
-- Falls back to the plain AH price when Goonberg has no crafting module.
function MD:ReagentPrice(id, qty)
  local g = GT()
  local K = g and g.Crafting
  if K and type(K.ReagentPrice) == "function" then
    local ok, unit, src = pcall(K.ReagentPrice, K, id, qty or 1)
    if ok and type(unit) == "number" and unit > 0 then return unit, src end
  end
  if not g and not goonInstalled() then
    local ah, vendor = PS():Price(id), PS():Vendor(id)
    if vendor and (not ah or vendor <= ah) then return vendor, "vendor" end
    if ah then return ah, "ah" end
    return nil
  end
  local p = self:Price(id)
  if p then return p, "ah" end
end

-- What one craft of an item-making recipe is worth on the AH, after the
-- cut: { sell, unit, made, cost, profit, margin, complete } or nil when
-- the item has no recent price. outputID, made (avg per craft), reagents
-- (flat id, qty list).
function MD:CraftValue(outputID, made, reagents)
  local g = GT()
  if not g and outputID and not goonInstalled() then
    local unit = PS():Price(outputID)
    if not unit then return nil end
    made = made or 1
    local cost, complete = 0, true
    reagents = reagents or {}
    for i = 1, #reagents, 2 do
      local p = self:ReagentPrice(reagents[i], reagents[i + 1])
      if p then cost = cost + p * (reagents[i + 1] or 1) else complete = false end
    end
    local sell = unit * made * (1 - self:CutRate())
    return { sell = sell, unit = unit, made = made, cost = cost, profit = sell - cost,
      margin = cost > 0 and (sell - cost) / cost * 100 or nil, complete = complete }
  end
  local K = g and g.Crafting
  if not (outputID and K and type(K.Evaluate) == "function") then return nil end
  local ok, res = pcall(K.Evaluate, K, { o = outputID, n = made or 1, r = reagents or {} })
  if not ok or type(res) ~= "table" or res.noSell or type(res.sell) ~= "number" then return nil end
  return { sell = res.sell, unit = res.unit, made = made or 1, cost = res.cost, profit = res.profit,
    margin = res.margin, complete = res.complete and true or false }
end

---------------------------------------------------------------------------
-- Salvage values, by kind. Each returns value (copper, BEFORE the AH cut),
-- complete (every result that matters has a price), parts
-- ({ id, chance, qty, price, converted, sellAs, t }), and a 4th value
-- `pending` = true while the item's info is still loading (ask again later).
---------------------------------------------------------------------------
local KINDS = {}

KINDS.disenchant = function(g, id)
  local D = g.Disenchant
  if type(D) ~= "table" or type(D.Value) ~= "function" then return nil end
  local value, complete, parts = D:Value(id)
  if value == nil and type(D.Band) == "function" then
    local band, known = D:Band(id)
    if band == nil and known == false then return nil, nil, nil, true end
  end
  return value, complete, parts
end

function MD:SalvageKinds()
  local list = {}
  for k in pairs(KINDS) do list[#list + 1] = k end
  table.sort(list)
  return list
end

function MD:SalvageValue(kind, id)
  local g = GT()
  if not g and kind == "disenchant" and not goonInstalled() and NP.DisenchantTable then
    local ok, value, complete, parts, pending = pcall(NP.DisenchantTable.Value, id, function(m) return MD:Price(m) end)
    if not ok then return nil end
    if type(value) ~= "number" or value <= 0 then return nil, nil, parts, pending end
    return value, complete and true or false, parts
  end
  local fn = KINDS[kind]
  if not (g and fn) then return nil end
  local ok, value, complete, parts, pending = pcall(fn, g, id)
  if not ok then return nil end
  if type(value) ~= "number" or value <= 0 then return nil, nil, parts, pending end
  return value, complete and true or false, parts
end

-- How many of your own disenchants back an item's numbers (0 = table only).
function MD:SalvageSamples(kind, id)
  local g = GT()
  if kind ~= "disenchant" or not (g and g.Disenchant and g.Disenchant.Samples) then return 0 end
  local ok, n = pcall(g.Disenchant.Samples, g.Disenchant, id)
  return ok and n or 0
end

---------------------------------------------------------------------------
-- Change notifications: fn() after a scan, a merge, a market switch or a
-- learned disenchant. Hooked into Goonberg's own dispatcher once.
---------------------------------------------------------------------------
local hooked = false
local EVENTS = { "FI_SCAN_DONE", "FI_DATA_MERGED", "FI_MARKET_CHANGED", "FI_DISENCHANT_LEARNED" }

local function changed(event)
  MD.bump = MD.bump + 1
  for _, fn in ipairs(MD.listeners) do
    local ok, err = pcall(fn, event)
    if not ok then NP.Error("MarketData listener", err) end
  end
end

function MD:Hook()
  if hooked then return true end
  local g = GT()
  if not (g and type(g.On) == "function") then return false end
  for _, ev in ipairs(EVENTS) do pcall(g.On, g, ev, changed) end
  hooked = true
  return true
end

-- NyteProf's own scan finished (PriceScan)
function MD:Changed(event) changed(event) end

function MD:OnChange(fn)
  self.listeners[#self.listeners + 1] = fn
end
