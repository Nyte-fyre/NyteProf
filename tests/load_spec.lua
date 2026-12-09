-- load_spec.lua: loads NyteCore (embedded) and NyteProf against the mock
-- client with a fake Goonberg Terminal: login, the deals build, the
-- window, AH docking and search, and Goonberg missing.
local ROOT = (arg and arg[0] or ""):match("^(.*)/tests/[^/]*$") or "."
local M = dofile(ROOT .. "/tests/mock.lua")
local failures = 0
local function check(cond, msg)
  if not cond then failures = failures + 1 io.write("FAIL: " .. msg .. "\n") end
end
local function printed(s)
  for _, line in ipairs(M.printed) do if line:find(s, 1, true) then return true end end
  return false
end

-- A fake Goonberg Terminal: just the surface MarketData reads.
-- time() is 1000 in the mock.
local GT = {
  db = {}, version = "0.68.1", realmKey = "US PvP - Horde", market = "home", handlers = {},
  realm = {
    lastScan = 990, liveScan = 990,
    items = {
      [19019] = { min = 500000, qty = 1, cnt = 1, seen = 900 },  -- gear, DE 800000
      [5179] = { min = 1000, qty = 2, cnt = 2, seen = 950 },     -- gear, info loading
      [2589] = { min = 10, qty = 200, seen = 990 },               -- cloth: no DE
      [6948] = { mkt = 50, packT = 980, seen = 0 },               -- daily pack only, no DE
    },
  },
}
function GT:Realm() return self.realm end
function GT:Item(id, realm) return realm.items[id] end
function GT:CutRate() return 0.05 end
function GT:MarketName() return "Horde AH" end
function GT:On(ev, fn) self.handlers[ev] = fn end
GT.Disenchant = {
  Value = function(_, id)
    if id == 19019 then
      return 800000, true, { { id = 20725, chance = 1, qty = 1, price = 800000 } }
    end
  end,
  Band = function(_, id)
    if id == 5179 and M.uncached[5179] then return nil, false end
    if id == 5179 then return { key = "2-20-a" }, true end
    return nil, true
  end,
  Samples = function() return 0 end,
}
_G.GoonbergTerminal = GT

local ns = M.loadToc(ROOT, "NyteProf")
check(ns.MarketData and ns.MarketDeals and ns.MarketWindow and ns.Market, "modules exist after load")
check(_G.NyteCore == nil and SlashCmdList.NYTEPROF == nil, "nothing runs before login")
check(ns:Profession("enchanting") and #ns:SalvageSources() == 1, "Enchanting registered with a salvage source")

M.fire("ADDON_LOADED", "NyteProf")
M.fire("PLAYER_LOGIN")
check(ns.NC == _G.NyteCore, "got NyteCore")
check(ns.db and ns.db.profile.market and ns.db.profile.market.band == 0.10, "db with market defaults")
check(type(SlashCmdList.NYTEPROF) == "function", "/nyteprof registered")
check(GT.handlers.FI_SCAN_DONE and GT.handlers.FI_MARKET_CHANGED, "hooked Goonberg's scan events")

-- MarketData
local MD = ns.MarketData
check(MD:Status() == "ok", "status ok with prices")
local l = MD:Listing(19019, 1000)
check(l and l.buyout == 500000 and l.source == "scan" and l.age == 100, "listing from your scan")
local d = MD:Listing(6948, 1000)
check(d and d.source == "daily" and d.buyout == 50, "daily pack price marked daily")
local v1 = MD:Version()
GT.handlers.FI_SCAN_DONE("FI_SCAN_DONE")
check(MD:Version() ~= v1, "a Goonberg scan changes the data version")

-- Deals build
local rows = ns.MarketDeals:BuildNow()
check(#rows == 1 and rows[1].id == 19019, "one disenchantable row")
check(rows[1].name == "Thunderfury" and rows[1].short == "DE", "row has item info and source label")
check(ns.MarketDeals.pendingCount == 1 and M.requested and M.requested[5179], "loading item requested")
M.uncached[5179] = nil

-- Window
-- plain /prof is the profession now (none read here: it says so)
local printed0 = #M.printed
SlashCmdList.NYTEPROF("")
check(table.concat(M.printed, " ", printed0 + 1):find("open one of your professions once", 1, true), "/prof with no profession read yet: says how")
check(not (ns.MarketWindow.frame and ns.MarketWindow.frame.shown), "/prof doesn't open the deals window any more")
SlashCmdList.NYTEPROF("de")
local W = ns.MarketWindow
check(W.frame and W.frame.shown, "/prof de opens the deals window")
M.runTimers()
-- the frame-spread build runs on OnUpdate in game; finish it here
if ns.MarketDeals.job then
  ns.MarketDeals:Step(ns.MarketDeals.job)
  ns.MarketDeals:BuildNow()
end
W:Render()
local row1 = W.frame.rows[1]
check(row1.data and row1.data.id == 19019, "first row is the deal")
check(row1.data.net == 760000 and row1.data.profit == 260000, "profit after the 5% cut")
check(W.frame.footer.text and W.frame.footer.text:find("1 items", 1, true), "footer counts")
ns.db.profile.market.filter = "green"
W:Render()
check(#W.list == 1, "green filter keeps the green deal")
ns.db.profile.market.subtractCut = false
W:Render()
check(row1.data.net == 800000, "AH cut toggle")
ns.db.profile.market.subtractCut = true

-- Tooltip
W.ShowTooltip(row1)
local tipText = table.concat(GameTooltip.lines, "\n")
check(tipText:find("Profit per item", 1, true) and tipText:find("your own scan", 1, true), "tooltip explains the row")

-- Click without the AH open: a hint, no error
W.ClickRow(row1.data)
check(printed("open the Auction House"), "click without AH asks to open it")

-- AH opens: window docks and the click searches by name
W:Hide()
local ah = M.makeAH()
ah:Show()
M.fire("AUCTION_HOUSE_SHOW")
M.runTimers()
check(W.frame.shown and W.frame.docked, "opens docked with the AH")
check(W.frame.points[1] and W.frame.points[1][2] == ah, "anchored to the AH")
W.ClickRow(row1.data)
check(M.searches[#M.searches] == "Thunderfury" and ah.mode == "buy", "click searches the AH on the Buy tab")
M.shift = true
W.ClickRow(row1.data)
M.shift = false
check(#M.searches == 1, "shift-click doesn't search")
ah:Hide()
M.fire("AUCTION_HOUSE_CLOSED")
check(not W.frame.shown and not W.frame.docked, "closes and undocks with the AH")

-- Goonberg missing
_G.GoonbergTerminal = nil
local isLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) if name == "GoonbergTerminal" then return false end return isLoaded(name) end
check(MD:Status() == "missing", "status missing without Goonberg")
W:Show()
check(W.frame.empty.text and W.frame.empty.text:find("Goonberg Terminal not found", 1, true), "clear message without Goonberg")
check(#W.list == 0, "no rows without Goonberg")
SlashCmdList.NYTEPROF("status")
check(printed("not found"), "/nyteprof status says Goonberg is missing")
_G.GoonbergTerminal = GT
SlashCmdList.NYTEPROF("status")
check(printed("1 disenchantable listings"), "/nyteprof status counts deals")

check(#M.errors == 0, "no errors: " .. table.concat(M.errors, " | "))
return failures
