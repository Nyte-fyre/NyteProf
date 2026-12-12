-- Core/Options.lua: the "Prof" tab in the shared Nyte settings window
-- (/nyte). Controls read and write NP.db.profile directly; the window
-- re-reads them each time the tab opens, so a profile switch shows up.
local _, NP = ...
local Options = {}
NP.Options = Options

local COL_W = 280

local function market() return NP.db.profile.market end
local function rerender() if NP.MarketWindow then NP.MarketWindow:Render() end end
local function rebuild() if NP.MarketWindow then NP.MarketWindow:Refresh(true) end end

function Options.Build(parent)
  local NC = NP.NC
  local mod = function(id)
    return function() return NP:ModuleEnabled(id) end, function(v)
      NP.db.profile.modules[id] = v and true or false
      NP.Print("module change takes effect after /reload.")
    end
  end
  local marketGet, marketSet = mod("market")
  local browserGet, browserSet = mod("browser")
  local planGet, planSet = mod("plan")
  local farmGet, farmSet = mod("farm")
  local gatherGet, gatherSet = mod("gather")
  local huntGet, huntSet = mod("hunt")
  local plan = function() return NP.db.profile.plan end
  local farm = function() return NP.db.profile.farm end

  local left = {
    NC:CreateHeader(parent, "Market: disenchant deals", COL_W),
    NC:CreateCheck(parent, "Market module on", marketGet, marketSet, COL_W),
    NC:CreateCheck(parent, "Open with the Auction House", function() return market().openWithAH end,
      function(v) market().openWithAH = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Dock beside the Auction House", function() return market().dock end,
      function(v) market().dock = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Scan the AH when it opens (no Goonberg)", function()
        local s = NP.PriceScan.Store() return not s or s.auto ~= false end,
      function(v) local s = NP.PriceScan.Store() if s then s.auto = v and true or false end end, COL_W),
    NC:CreateCheck(parent, "Subtract the AH cut from DE value", function() return market().subtractCut end,
      function(v) market().subtractCut = v and true or false rerender() end, COL_W),
    NC:CreateSlider(parent, "Break-even band (yellow), +-%", 0, 30, 1,
      function() return math.floor((market().band or 0.10) * 100 + 0.5) end,
      function(v) market().band = v / 100 rerender() end, COL_W - 10),
    NC:CreateSlider(parent, "Leave out listings older than (hours)", 1, 168, 1,
      function() return market().maxAgeHours or 24 end,
      function(v) market().maxAgeHours = v rebuild() end, COL_W - 10),
    NC:CreateSlider(parent, "Flag prices as stale after (minutes)", 15, 360, 15,
      function() return market().staleMinutes or 60 end,
      function(v) market().staleMinutes = v rerender() end, COL_W - 10),
    NC:CreateButton(parent, "Open the deals window", function() NP.Market:Toggle() end, 180),
    NC:CreateHeader(parent, "Browser: recipe window", COL_W),
    NC:CreateCheck(parent, "Browser module on", browserGet, browserSet, COL_W),
    NC:CreateCheck(parent, "Open with the profession window", function() return NP.db.profile.browser.openWithProfession end,
      function(v) NP.db.profile.browser.openWithProfession = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Dock beside the profession window", function() return NP.db.profile.browser.dock end,
      function(v) NP.db.profile.browser.dock = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Replace Blizzard's profession window (test)", function() return NP.db.profile.browser.replace end,
      function(v) NP.db.profile.browser.replace = v and true or false end, COL_W),
    NC:CreateButton(parent, "Open the recipe browser", function() NP.Browser:Toggle() end, 180),
    NC:CreateHeader(parent, "Shopping list", COL_W),
    NC:CreateCheck(parent, "Shopping list module on", planGet, planSet, COL_W),
    NC:CreateCheck(parent, "Open beside the AH when materials are missing", function() return plan().openWithAH end,
      function(v) plan().openWithAH = v and true or false end, COL_W),
    NC:CreateButton(parent, "Open the shopping list", function() NP.Shopping:Toggle() end, 180),
    NC:CreateHeader(parent, "Farming: gold per hour", COL_W),
    NC:CreateCheck(parent, "Gathering guide on", gatherGet, gatherSet, COL_W),
    NC:CreateButton(parent, "Open the gathering guide", function() NP.Gather:Toggle() end, 180),
    NC:CreateCheck(parent, "Farming module on", farmGet, farmSet, COL_W),
    NC:CreateCheck(parent, "Open when I loot materials", function() return farm().showOnLoot end,
      function(v) farm().showOnLoot = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Count every looted item", function() return farm().allLoot end,
      function(v) farm().allLoot = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Value after the AH cut", function() return farm().afterCut end,
      function(v) farm().afterCut = v and true or false if NP.FarmWindow then NP.FarmWindow:Render() end end, COL_W),
    NC:CreateButton(parent, "Open the farming tracker", function() NP.Farm:Toggle() end, 180),
    NC:CreateCheck(parent, "Pattern hunt on (/prof hunt [item])", huntGet, huntSet, COL_W),
  }
  local y = NC:StackWidgets(parent, left, 0, 0)

  -- right column: customers, then where the prices come from
  local cust = function() return NP.db.profile.customers end
  local listen = function(ch)
    return function() return cust().listen[ch] end, function(v) cust().listen[ch] = v and true or false end
  end
  local custGet, custSet = mod("customers")
  -- keywords: one profession at a time (picked in the dropdown)
  local keywordProfs = function()
    local items = {}
    for _, id in ipairs(NP.professionOrder) do
      local def = NP.professions[id]
      if not def.noRecipes then items[#items + 1] = { id, def.name } end
    end
    return items
  end
  Options.keywordProf = Options.keywordProf or NP.professionOrder[1]
  local keywordBox, adBox
  local right = {
    NC:CreateHeader(parent, "Customers: crafting requests", COL_W),
    NC:CreateCheck(parent, "Customers module on", custGet, custSet, COL_W),
    NC:CreateCheck(parent, "Listen to whispers", listen("whisper")),
    NC:CreateCheck(parent, "Listen to party", listen("party")),
    NC:CreateCheck(parent, "Listen to guild", listen("guild")),
    NC:CreateCheck(parent, "Listen to say and yell", listen("say")),
    NC:CreateDropdown(parent, "Keywords for", keywordProfs, function() return Options.keywordProf end,
      function(v) Options.keywordProf = v if keywordBox then keywordBox:Refresh() end if adBox then adBox:Refresh() end end, COL_W),
    (function()
      keywordBox = NC:CreateEditBox(parent, "Keywords", function()
        local id = Options.keywordProf
        local k = cust().keywords[id]
        if type(k) == "string" and k:find("%S") then return k end
        local def = NP:Profession(id)
        return table.concat(def and def.keywords or {}, ", ")
      end, function(v) cust().keywords[Options.keywordProf] = v end, COL_W)
      return keywordBox
    end)(),
    NC:CreateCheck(parent, "Invite automatically", function() return cust().autoInvite end,
      function(v) cust().autoInvite = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Open the queue on a new request", function() return cust().openOnRequest end,
      function(v) cust().openOnRequest = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Whisper back the materials and their price", function() return cust().whisperMats end,
      function(v) cust().whisperMats = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Whisper \"Still need: ...\" after a short trade", function() return cust().whisperStillNeed ~= false end,
      function(v) cust().whisperStillNeed = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Warn when their gold doesn't cover your materials", function() return cust().moneyWarning ~= false end,
      function(v) cust().moneyWarning = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Say in chat what a trade gave you", function() return cust().printReceived ~= false end,
      function(v) cust().printReceived = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Pop-up icon while trading a customer", function() return cust().tradeIcon ~= false end,
      function(v) cust().tradeIcon = v and true or false NP.CustomersWindow:Refresh() end, COL_W),
    NC:CreateCheck(parent, "Sound on a new request", function() return cust().sound end,
      function(v) cust().sound = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Whisper \"I don't have that one\"", function() return cust().whisperUnknown end,
      function(v) cust().whisperUnknown = v and true or false end, COL_W),
    NC:CreateCheck(parent, "Whisper \"Done, thanks!\" after the trade", function() return cust().whisperDone end,
      function(v) cust().whisperDone = v and true or false end, COL_W),
    NC:CreateHeader(parent, "Advertisement", COL_W),
    (function()
      adBox = NC:CreateEditBox(parent, "Ad text (for the profession picked above)", function()
        local t = cust().adTexts and cust().adTexts[Options.keywordProf]
        if type(t) == "string" and t:find("%S") then return t end
        return NP.Advert.DEFAULT
      end, function(v)
        cust().adTexts = type(cust().adTexts) == "table" and cust().adTexts or {}
        cust().adTexts[Options.keywordProf] = (v ~= NP.Advert.DEFAULT) and v or nil
      end, COL_W)
      return adBox
    end)(),
    NC:CreateDropdown(parent, "Post it in", function() return { { "trade", "Trade channel" }, { "say", "Say" }, { "yell", "Yell" }, { "guild", "Guild" } } end,
      function() return cust().adChannel or "trade" end, function(v) cust().adChannel = v end, COL_W),
    NC:CreateButton(parent, "Preview the ad (only you see it)", function() NP.Advert:Preview(Options.keywordProf) end, 220),
    NC:CreateButton(parent, "Open the customer queue", function() NP.Customers:Toggle() end, 180),
    NC:CreateHeader(parent, "Price source", COL_W),
  }
  local x = COL_W + 20
  local y2 = NC:StackWidgets(parent, right, x, 0)
  local info = NC:CreateText(parent, "", nil, "textDim")
  info:SetPoint("TOPLEFT", x, y2 - 4)
  info:SetWidth(COL_W)
  info:SetJustifyH("LEFT")
  Options.info = info
  Options.Refresh()

  return math.max(-y, -y2 + 120)
end

function Options.Refresh()
  local info = Options.info
  if not info then return end
  local MD = NP.MarketData
  local status, reason = MD:Status()
  local lines = {}
  if status == "ok" and MD:Source() == "own" then
    local scan = MD:LastScan()
    lines[#lines + 1] = "|cff9be070Nyte Prof's own prices|r (Goonberg Terminal not installed)"
    lines[#lines + 1] = "Market: " .. MD:MarketName()
    lines[#lines + 1] = "Newest scan: " .. (scan and (NP.Ago(time() - scan) .. " ago") or "?")
    lines[#lines + 1] = " "
    lines[#lines + 1] = "Nyte Prof scans the Auction House when you open it (Blizzard allows one full scan every 15 minutes; /prof scan to ask), remembers vendor prices when you visit a merchant, and values disenchants from the standard tables. Goonberg Terminal, if you install it, adds guild scans, daily prices and learned disenchants: Nyte Prof then uses it instead."
  elseif status == "ok" then
    local scan = MD:LastScan()
    lines[#lines + 1] = "|cff9be070Goonberg Terminal " .. (MD:GoonbergVersion() or "") .. "|r"
    lines[#lines + 1] = "Market: " .. MD:MarketName()
    lines[#lines + 1] = "Newest data: " .. (scan and (NP.Ago(time() - scan) .. " ago") or "?")
    lines[#lines + 1] = " "
    lines[#lines + 1] = "Nyte Prof only reads Goonberg's prices. It never starts a scan: Goonberg scans when the AH opens and every 15 minutes while it's open."
    lines[#lines + 1] = " "
    lines[#lines + 1] = "Data column: Scan = your scan, Guild = a guildmate's, Daily = Goonberg Data (Blizzard's daily prices, not live), Import = Auctionator."
  else
    lines[#lines + 1] = "|cffff6060" .. reason .. "|r"
  end
  info:SetText(table.concat(lines, "\n"))
end

function Options.Register(NC)
  NC:RegisterModule("nyteprof", { title = "Prof", order = 60, build = Options.Build, refresh = Options.Refresh }, NP.db)
end
