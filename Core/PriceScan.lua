-- Core/PriceScan.lua: NyteProf's own Auction House prices, for players
-- without Goonberg Terminal. With Goonberg installed this stays idle
-- (Goonberg's data is richer, and Blizzard allows only one full scan every
-- 15 minutes per account: two addons would fight over it).
--
-- When the AH opens (and the 15 minutes have passed), one full scan
-- (C_AuctionHouse.ReplicateItems) is asked for. The answer is read a slice
-- per frame (a big AH is tens of thousands of auctions) and saved per
-- realm and market: the faction AH and the neutral (goblin) AH have
-- different prices. Also remembered: what vendors sell materials for,
-- seen whenever you open a merchant.
--
-- Saved in NP.db.global.prices:
--   markets[key] = { items = { [itemID] = { min, qty, cnt, seen } }, lastScan }
--   lastRequest   when the last full scan was asked for (the 15 minutes)
--   vendor[itemID] = what a vendor sells it for (copper per unit)
--   auto          false: don't scan on your own (only /prof scan)
local _, NP = ...
local PS = { state = "idle", version = 0, market = "home" }
NP.PriceScan = PS

PS.COOLDOWN = 15 * 60
PS.BUDGET_MS = 8      -- reading time per frame
PS.WAIT = 180         -- give up waiting for the answer after this long

local function store()
  local g = NP.db and NP.db.global
  if not g then return nil end
  g.prices = type(g.prices) == "table" and g.prices or {}
  local p = g.prices
  p.markets = type(p.markets) == "table" and p.markets or {}
  p.vendor = type(p.vendor) == "table" and p.vendor or {}
  return p
end
PS.Store = store

-- Goonberg present: it does the scanning, we only read it.
function PS:Active()
  local g = _G.GoonbergTerminal
  return not (type(g) == "table" and type(g.db) == "table")
end

local function faction()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return type(f) == "string" and f or "Neutral"
end

-- "Realm-Alliance" (faction AH) or "Realm-neutral"
function PS.Key(market)
  local realm = (GetRealmName and GetRealmName()) or "?"
  return realm .. "-" .. ((market == "neutral") and "neutral" or faction())
end

function PS:Market(market)
  local s = store()
  if not s then return nil end
  local key = PS.Key(market or self.market)
  local m = s.markets[key]
  if type(m) ~= "table" then
    m = { items = {}, lastScan = 0 }
    s.markets[key] = m
  end
  m.items = type(m.items) == "table" and m.items or {}
  return m
end

-- The goblin auctioneers are neither Alliance nor Horde.
function PS.AtNeutralAH()
  if UnitExists and UnitExists("npc") and UnitFactionGroup then
    local f = UnitFactionGroup("npc")
    return f ~= "Alliance" and f ~= "Horde"
  end
  return false
end

function PS:CooldownLeft()
  local s = store()
  local last = s and s.lastRequest or 0
  return math.max(0, last + PS.COOLDOWN - time())
end

local function changed()
  PS.version = PS.version + 1
  if NP.MarketData and NP.MarketData.Changed then NP.MarketData:Changed("NP_SCAN_DONE") end
end

---------------------------------------------------------------------------
-- Asking for the scan
---------------------------------------------------------------------------
-- manual: /prof scan (prints why not). true when the scan was asked for.
function PS:Start(manual)
  local say = manual and NP.Print or function() end
  if not self:Active() then say("Goonberg Terminal does the scanning: Nyte Prof reads its prices.") return false end
  if not self.ahOpen then say("open the Auction House to scan it.") return false end
  if self.state ~= "idle" then say("a scan is already running.") return false end
  local AH = C_AuctionHouse
  if not (AH and AH.ReplicateItems and AH.GetNumReplicateItems and AH.GetReplicateItemInfo) then
    say("this client has no full Auction House scan.")
    return false
  end
  local left = self:CooldownLeft()
  if left > 0 then
    say(string.format("next scan in %d min (Blizzard allows one every 15 minutes).", math.ceil(left / 60)))
    return false
  end
  local ok, err = pcall(AH.ReplicateItems)
  NP.Log:Add("scanAsk", { ok = ok, err = not ok and tostring(err) or nil, market = self.market })
  if not ok then say("the Auction House refused the scan.") return false end
  store().lastRequest = time()
  self.state = "waiting"
  self.asked = GetTime()
  self.askMarket = self.market
  local token = self.asked
  C_Timer.After(PS.WAIT, function()
    if PS.state == "waiting" and PS.asked == token then
      PS.state = "idle"
      NP.Log:Add("scanNoAnswer", { market = PS.askMarket })
      NP.Print("the Auction House didn't answer the scan. Blizzard allows one full scan every 15 minutes, counting other addons' scans too: try again later.")
    end
  end)
  NP.Print("scanning the Auction House for prices. Keep it open...")
  return true
end

---------------------------------------------------------------------------
-- Reading the answer, a slice per frame
---------------------------------------------------------------------------
local worker = CreateFrame("Frame")
worker:Hide()
local clock = debugprofilestop or function() return GetTime() * 1000 end

function PS:Begin(total)
  self.state = "reading"
  self.total, self.done, self.acc = total, 0, {}
  worker:Show()
end

-- One slice: reads auctions until the time budget is used. true when done.
function PS:Step()
  local AH = C_AuctionHouse
  local acc = self.acc
  local start = clock()
  while self.done < self.total do
    local i = self.done
    local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = AH.GetReplicateItemInfo(i)
    self.done = i + 1
    if type(itemID) == "number" and type(buyout) == "number" and buyout > 0
      and not (issecretvalue and (issecretvalue(buyout) or issecretvalue(itemID))) then
      count = (type(count) == "number" and count > 0) and count or 1
      local unit = math.floor(buyout / count + 0.5)
      local it = acc[itemID]
      if not it then
        acc[itemID] = { min = unit, qty = count, cnt = 1 }
      else
        if unit < it.min then it.min = unit end
        it.qty = it.qty + count
        it.cnt = it.cnt + 1
      end
    end
    if clock() - start > PS.BUDGET_MS then return false end
  end
  return true
end

-- Saves what was read: this scan's items get today's prices; items not
-- in it keep their older ones (with their older time).
function PS:Finish()
  worker:Hide()
  local m = self:Market(self.askMarket)
  local now = time()
  local n = 0
  for id, it in pairs(self.acc) do
    it.seen = now
    m.items[id] = it
    n = n + 1
  end
  m.lastScan = now
  NP.Log:Add("scanDone", { market = self.askMarket, auctions = self.total, items = n })
  self.state, self.acc = "idle", nil
  NP.Print(string.format("Auction House scanned: %d items priced.", n))
  changed()
end

worker:SetScript("OnUpdate", function()
  local ok, done = pcall(PS.Step, PS)
  if not ok then
    worker:Hide()
    PS.state, PS.acc = "idle", nil
    NP.Error("PriceScan", done)
    return
  end
  if done then PS:Finish() end
end)

function PS:ListUpdated()
  if self.state ~= "waiting" or not self.ahOpen then return end
  -- the answer says nothing of which AH it's from: only read it at the
  -- auction house it was asked at
  if self.market ~= self.askMarket then return end
  local total = C_AuctionHouse.GetNumReplicateItems() or 0
  if total == 0 then return end -- still getting ready
  self:Begin(total)
end

---------------------------------------------------------------------------
-- Reading prices
---------------------------------------------------------------------------
PS.MAX_AGE = 7 * 24 * 3600 -- older than a week: not a price any more

-- Item view for the market being shown (or nil).
function PS:Item(id, market)
  local m = self:Market(market)
  return m and m.items[id]
end

-- Lowest unit buyout from a scan in the last week, or nil.
function PS:Price(id)
  local it = self:Item(id)
  if it and it.min and (time() - (it.seen or 0)) <= PS.MAX_AGE then return it.min end
end

function PS:Vendor(id)
  local s = store()
  return s and s.vendor[id]
end

---------------------------------------------------------------------------
-- The button on top of the Auction House: scans, and says how it's going
---------------------------------------------------------------------------
function PS:ButtonText()
  if self.state == "waiting" then return "Scanning: waiting for the AH" end
  if self.state == "reading" then
    return string.format("Scanning: %d%%", math.floor(100 * (self.done or 0) / math.max(1, self.total or 1)))
  end
  local left = self:CooldownLeft()
  if left > 0 then return string.format("Next scan in %d min", math.ceil(left / 60)) end
  return "Scan prices"
end

function PS:ShowButton()
  local ah = _G.AuctionHouseFrame or _G.AuctionFrame
  if not (ah and NP.NC and self:Active()) then
    if self.button then self.button:Hide() end
    return
  end
  local b = self.button
  if not b then
    b = NP.NC:CreateButton(ah, "Scan prices", function() PS:Start(true) end, 190)
    self.button = b
    b:SetPoint("BOTTOMRIGHT", ah, "TOPRIGHT", 0, 4)
    NP.Tip(b, "Nyte Prof: scan prices", "Reads every auction's price for your recipes, shopping list and disenchant deals. It also starts on its own when you open the Auction House. Blizzard allows one full scan every 15 minutes.")
    local t = 0
    b:HookScript("OnUpdate", function(_, elapsed)
      t = t + (elapsed or 0)
      if t < 0.25 then return end
      t = 0
      b:SetLabel(PS:ButtonText())
    end)
  end
  b:SetLabel(self:ButtonText())
  b:Show()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
NP:On("AUCTION_HOUSE_SHOW", function()
  PS.ahOpen = true
  PS.market = PS.AtNeutralAH() and "neutral" or "home"
  PS:ShowButton()
  local s = store()
  if s and s.auto ~= false and PS:Active() then
    -- a moment after the AH settles
    C_Timer.After(1, function() if PS.ahOpen then PS:Start(false) end end)
  end
end)
NP:On("AUCTION_HOUSE_CLOSED", function()
  PS.ahOpen = false
  if PS.state == "waiting" then PS.state = "idle" end
end)
NP:On("REPLICATE_ITEM_LIST_UPDATE", function() PS:ListUpdated() end)

-- What vendors sell: whenever a merchant is open (materials only matter,
-- but every price is cheap to keep).
NP:On("MERCHANT_SHOW", function()
  local s = store()
  if not (s and GetMerchantNumItems and GetMerchantItemInfo and GetMerchantItemID) then return end
  for i = 1, GetMerchantNumItems() or 0 do
    local _, _, price, qty, _, _, _, extended = GetMerchantItemInfo(i)
    local id = GetMerchantItemID(i)
    if type(id) == "number" and type(price) == "number" and price > 0 and not extended then
      s.vendor[id] = math.floor(price / ((type(qty) == "number" and qty > 0) and qty or 1) + 0.5)
    end
  end
end)
