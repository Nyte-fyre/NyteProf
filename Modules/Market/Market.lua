-- Modules/Market/Market.lua: the Market module (Phase 1). Opens the deals
-- window with the Auction House, docks it beside the AH, and rebuilds when
-- new prices arrive (Goonberg Terminal's, or NyteProf's own scan without it).
local _, NP = ...
local MD, W = NP.MarketData, NP.MarketWindow

local Market = NP:RegisterModule("market", { title = "Market", order = 10 })
NP.Market = Market

Market.DEFAULTS = {
  openWithAH = true,   -- show the deals window when the AH opens
  dock = true,         -- beside the AH (and beside Goonberg's window)
  subtractCut = true,  -- DE value net of the AH's cut on the materials
  band = 0.10,         -- +-10% of the DE value = yellow (break-even)
  filter = "all",      -- all | nored | green
  sort = "profit",
  sortDesc = true,
  maxAgeHours = 24,    -- listings older than this are left out
  staleMinutes = 60,   -- ages past this are flagged (orange; red past 6x)
}

local function P() return NP.db.profile.market end

local function onAHShow()
  if not NP:ModuleEnabled("market") then return end
  local p = P()
  if not p.openWithAH then return end
  W:Build()
  Market.openedWithAH = not W.frame:IsShown()
  -- Goonberg docks its own window on the same event: dock after it
  C_Timer.After(0.3, function()
    local ah = _G.AuctionHouseFrame or _G.AuctionFrame
    if not (ah and ah:IsShown()) then return end
    if p.dock then W:Dock() end
    W:Show()
  end)
end

local function onAHClosed()
  if not W.frame then return end
  if Market.openedWithAH then W:Hide() end
  Market.openedWithAH = false
  W:Undock()
end

function Market:Init(NC)
  MD:Hook()
  MD:OnChange(function()
    -- new prices: rebuild if the window is open, a moment after things settle
    if Market.pending then return end
    Market.pending = true
    C_Timer.After(1, function()
      Market.pending = false
      W:Refresh()
    end)
  end)
  NP:On("AUCTION_HOUSE_SHOW", onAHShow)
  NP:On("AUCTION_HOUSE_CLOSED", onAHClosed)
end

function Market:Toggle()
  if not NP:ModuleEnabled("market") then
    NP.Print("the Market module is off (/nyte > Prof).")
    return
  end
  W:Toggle()
end

-- "/prof status": what NyteProf sees in Goonberg's data.
function Market:PrintStatus()
  local status, reason = MD:Status()
  if MD:Source() == "own" then
    local PS = NP.PriceScan
    local left = PS:CooldownLeft()
    NP.Print("v" .. NP.VERSION .. ", own prices (no Goonberg Terminal). Next scan "
      .. (left > 0 and ("in " .. math.ceil(left / 60) .. " min") or "when you open the AH") .. ".")
  else
    NP.Print("v" .. NP.VERSION .. ", Goonberg Terminal " .. (MD:GoonbergVersion() or "not found") .. ".")
  end
  if status ~= "ok" then
    print("  " .. reason)
    return
  end
  local scan = MD:LastScan()
  print(string.format("  Market: %s, AH cut %d%%, newest data %s ago.", MD:MarketName(),
    math.floor(MD:CutRate() * 100 + 0.5), scan and NP.Ago(time() - scan) or "?"))
  local rows = NP.MarketDeals:BuildNow()
  local p = P()
  local cut = MD:CutRate()
  for _, r in ipairs(rows) do NP.MarketCalc.Apply(r, cut, p.subtractCut) end
  local counts = NP.MarketCalc.Counts(rows, p.band)
  print(string.format("  %d disenchantable listings (%d green, %d yellow, %d red) of %d items priced.",
    #rows, counts.green, counts.yellow, counts.red, #MD:ItemIDs()))
  NP.MarketCalc.Sort(rows, "profit", true)
  for i = 1, math.min(3, #rows) do
    local r = rows[i]
    print(string.format("  %d. %s  buy %s, DE %s, profit %s", i, r.link or r.name, NP.Money(r.buyout),
      NP.Money(r.net), NP.Money(r.profit, true)))
  end
end
