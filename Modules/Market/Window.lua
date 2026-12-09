-- Modules/Market/Window.lua: the Disenchant deals window. Built from
-- NyteCore parts (panel, buttons, check, text, colors); the row list and
-- its scrollbar are drawn here because NyteCore has no list widget.
--
-- Click a row: search for it on the Auction House (you buy it yourself).
-- Shift-click: put its link in chat. Click a column header: sort by it.
local _, NP = ...
local MD, Calc, Deals = NP.MarketData, NP.MarketCalc, NP.MarketDeals
local W = { offset = 0, list = {} }
NP.MarketWindow = W

local FLAT = "Interface\\Buttons\\WHITE8X8"
W.MOVER = "nyteprof:market"
local ROW_H, NUM_ROWS = 18, 18
local PAD = 10
local LIST_TOP = -80
local WIDTH = 676
local HEIGHT = -LIST_TOP + ROW_H * NUM_ROWS + 30

local COLS = {
  { key = "name", title = "Item", w = 200, justify = "LEFT", sort = "name" },
  { key = "ilvl", title = "iLvl", w = 34, justify = "RIGHT", sort = "ilvl" },
  { key = "buyout", title = "Buyout", w = 78, justify = "RIGHT", sort = "buyout" },
  { key = "value", title = "DE value", w = 78, justify = "RIGHT", sort = "value" },
  { key = "profit", title = "Profit", w = 82, justify = "RIGHT", sort = "profit" },
  { key = "pct", title = "%", w = 52, justify = "RIGHT", sort = "pct" },
  { key = "age", title = "Age", w = 40, justify = "RIGHT", sort = "age" },
  { key = "source", title = "Data", w = 50, justify = "RIGHT" },
}
local COL_GAP = 4

local SOURCE_SHORT = { scan = "Scan", guild = "Guild", daily = "Daily", import = "Import" }
local SOURCE_LONG = {
  scan = "your own scan",
  guild = "a guildmate's scan",
  daily = "Goonberg Data (Blizzard's daily prices, not a live scan)",
  import = "imported (Auctionator / seed)",
}

local function P() return NP.db.profile.market end
local function NC() return NP.NC end
local function color(name) return NP.NC.style.colors[name] end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
local function cellText(parent, justify)
  local fs = NC():CreateText(parent, "")
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function layoutCells(parent, cells, height, iconSpace)
  local x = 4
  for _, c in ipairs(COLS) do
    local fs = cells[c.key]
    local left = x + ((c.key == "name" and iconSpace) and iconSpace or 0)
    fs:SetPoint("LEFT", parent, "LEFT", left, 0)
    fs:SetWidth(c.w - (left - x))
    fs:SetHeight(height)
    x = x + c.w + COL_GAP
  end
end

local function buildRow(list, i)
  local r = CreateFrame("Button", nil, list)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  r:SetPoint("RIGHT", list, "RIGHT", 0, 0)
  r:RegisterForClicks("LeftButtonUp")
  r.tint = r:CreateTexture(nil, "BACKGROUND")
  r.tint:SetTexture(FLAT)
  r.tint:SetAllPoints()
  r.stripe = r:CreateTexture(nil, "BACKGROUND", nil, 1)
  r.stripe:SetTexture(FLAT)
  r.stripe:SetAllPoints()
  r.stripe:SetVertexColor(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture(FLAT)
  hl:SetAllPoints()
  local a = color("accent")
  hl:SetVertexColor(a[1], a[2], a[3], 0.18)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ROW_H - 2, ROW_H - 2)
  r.icon:SetPoint("LEFT", 4, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.cells = {}
  for _, c in ipairs(COLS) do r.cells[c.key] = cellText(r, c.justify) end
  layoutCells(r, r.cells, ROW_H, ROW_H + 2)
  r:SetScript("OnEnter", function(self) W.ShowTooltip(self) end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self) W.ClickRow(self.data) end)
  r:EnableMouseWheel(true)
  r:SetScript("OnMouseWheel", function(_, delta) W:ScrollBy(delta) end)
  return r
end

local function buildHeader(f)
  local h = CreateFrame("Frame", nil, f)
  h:SetPoint("TOPLEFT", PAD, LIST_TOP + 20)
  h:SetPoint("TOPRIGHT", -PAD - 10, LIST_TOP + 20)
  h:SetHeight(18)
  local rule = h:CreateTexture(nil, "ARTWORK")
  rule:SetTexture(FLAT)
  rule:SetHeight(1)
  rule:SetPoint("BOTTOMLEFT")
  rule:SetPoint("BOTTOMRIGHT")
  local a = color("accent")
  rule:SetVertexColor(a[1], a[2], a[3], 0.35)
  h.buttons = {}
  local x = 4
  for _, c in ipairs(COLS) do
    local b = CreateFrame("Button", nil, h)
    b:SetPoint("LEFT", x, 0)
    b:SetSize(c.w, 18)
    b.text = NC():CreateText(b, c.title, "small", "textDim")
    b.text:SetAllPoints()
    b.text:SetJustifyH(c.justify)
    b.col = c
    if c.sort then
      b:SetScript("OnClick", function()
        local p = P()
        if p.sort == c.sort then
          p.sortDesc = not p.sortDesc
        else
          p.sort = c.sort
          p.sortDesc = c.sort ~= "name" and c.sort ~= "buyout" and c.sort ~= "age"
        end
        W:Render()
      end)
      b:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1, 1) end)
      b:SetScript("OnLeave", function() W:UpdateHeader() end)
    end
    h.buttons[#h.buttons + 1] = b
    x = x + c.w + COL_GAP
  end
  return h
end

function W:UpdateHeader()
  local h = self.frame and self.frame.header
  if not h then return end
  local p = P()
  for _, b in ipairs(h.buttons) do
    local on = b.col.sort and b.col.sort == p.sort
    local title = b.col.title
    if b.col.key == "value" then title = self.valueTitle or title end
    if on then title = title .. (p.sortDesc and " v" or " ^") end
    b.text:SetText(title)
    local c = on and color("accent") or color("textDim")
    b.text:SetTextColor(c[1], c[2], c[3], 1)
  end
end

local function buildScrollbar(f, list)
  local track = f:CreateTexture(nil, "ARTWORK")
  track:SetTexture(FLAT)
  local bg = color("bgAlt")
  track:SetVertexColor(bg[1], bg[2], bg[3], 1)
  track:SetWidth(6)
  track:SetPoint("TOPLEFT", list, "TOPRIGHT", 4, 0)
  track:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", 4, 0)
  local thumb = f:CreateTexture(nil, "OVERLAY")
  thumb:SetTexture(FLAT)
  local a = color("accent")
  thumb:SetVertexColor(a[1], a[2], a[3], 0.8)
  thumb:SetWidth(6)
  f.track, f.thumb = track, thumb
  f.grab = NP.ScrollGrab(f, track, {
    total = function() return #W.list end, visible = NUM_ROWS,
    set = function(o) if o ~= W.offset then W.offset = o W:ShowRows() end end,
    wheel = function(d) W:ScrollBy(d) end,
  })
end

function W:Build()
  if self.frame then return self.frame end
  local nc = NC()
  local f = nc:CreatePanel(UIParent, "NyteProfMarketFrame")
  self.frame = f
  f:SetSize(WIDTH, HEIGHT)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:Hide()
  tinsert(UISpecialFrames, "NyteProfMarketFrame")

  -- title bar: drag to move (that also undocks it from the AH)
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT")
  bar:SetPoint("TOPRIGHT")
  bar:SetHeight(28)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function() f:StartMoving() end)
  bar:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    if f.docked then
      f.docked = false
      P().dock = false
      NP.Print("undocked from the Auction House (turn docking back on in /nyte > Prof).")
    end
    if nc.SaveMoverFromFrame then pcall(nc.SaveMoverFromFrame, nc, W.MOVER) end
  end)
  f.title = nc:CreateText(bar, "Disenchant deals", "title", "accent")
  f.title:SetPoint("LEFT", PAD, -2)
  f.status = nc:CreateText(bar, "", "small", "textDim")
  f.status:SetPoint("LEFT", f.title, "RIGHT", 10, -1)
  f.close = nc:CreateButton(bar, "X", function() f:Hide() end, 22)
  f.close:SetPoint("TOPRIGHT", -4, -4)

  -- toolbar
  f.filterButtons = {}
  local x = PAD
  for _, fl in ipairs({ { "all", "All" }, { "nored", "Hide red" }, { "green", "Green only" } }) do
    local key = fl[1]
    local b = nc:CreateButton(f, fl[2], function()
      P().filter = key
      W.offset = 0
      W:Render()
    end, 84)
    b:SetPoint("TOPLEFT", x, -32)
    f.filterButtons[key] = b
    x = x + 88
  end
  f.cut = nc:CreateCheck(f, "Subtract AH cut", function() return P().subtractCut end, function(v)
    P().subtractCut = v and true or false
    W:Render()
  end, 150)
  f.cut:SetPoint("TOPLEFT", x + 10, -33)
  f.refresh = nc:CreateButton(f, "Refresh", function() W:Refresh(true) end, 70)
  f.refresh:SetPoint("TOPRIGHT", -PAD, -32)

  f.header = buildHeader(f)

  local list = CreateFrame("Frame", nil, f)
  list:SetPoint("TOPLEFT", PAD, LIST_TOP)
  list:SetPoint("TOPRIGHT", -PAD - 10, LIST_TOP)
  list:SetHeight(ROW_H * NUM_ROWS)
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, delta) W:ScrollBy(delta) end)
  f.list = list
  f.rows = {}
  for i = 1, NUM_ROWS do f.rows[i] = buildRow(list, i) end
  buildScrollbar(f, list)

  f.empty = nc:CreateText(list, "", nil, "textDim")
  f.empty:SetPoint("CENTER", 0, 20)
  f.empty:SetWidth(WIDTH - 80)
  f.empty:SetJustifyH("CENTER")

  f.footer = nc:CreateText(f, "", "small", "textDim")
  f.footer:SetPoint("BOTTOMLEFT", PAD, 10)
  f.hint = nc:CreateText(f, "Click: search the AH  |  Shift-click: link", "small", "textDim")
  f.hint:SetPoint("BOTTOMRIGHT", -PAD, 10)

  f:SetScript("OnShow", function() W:Refresh() end)
  f:SetScript("OnHide", function() GameTooltip:Hide() end)

  nc:RegisterMover(f, W.MOVER, { "CENTER", 0, 60 }, "Nyte Prof: Market", NP.db)
  Deals.onUpdate = function() W:Render() end
  return f
end

---------------------------------------------------------------------------
-- Filling
---------------------------------------------------------------------------
local function setColor(fs, c, a)
  fs:SetTextColor(c[1], c[2], c[3], a or 1)
end

local function pctText(pct)
  if pct >= 10 then return ">999%" end
  local n = math.floor(pct * 100 + (pct >= 0 and 0.5 or -0.5))
  return (n > 0 and "+" or "") .. n .. "%"
end

local function fillRow(r, d, band, now, staleAfter)
  r.data = d
  local nc = NC()
  r.icon:SetTexture(d.icon or (NP.GetItemIcon and NP.GetItemIcon(d.id)) or 134400)
  local c = r.cells
  c.name:SetText(d.name or ("item:" .. d.id))
  c.name:SetTextColor(nc:QualityColor(d.quality))
  c.ilvl:SetText(d.ilvl and tostring(d.ilvl) or "")
  setColor(c.ilvl, color("textDim"))
  c.buyout:SetText(NP.ShortMoney(d.buyout))
  c.value:SetText((d.complete and "" or "~") .. NP.ShortMoney(d.net))
  local cr, cg, cb = Calc.Color(d.margin, band)
  c.profit:SetText(NP.ShortMoney(d.profit, true))
  c.profit:SetTextColor(cr, cg, cb, 1)
  c.pct:SetText(pctText(d.pct))
  c.pct:SetTextColor(cr, cg, cb, 1)
  r.tint:SetVertexColor(cr, cg, cb, 0.10)
  local age = now - (d.time or now)
  d.age = age
  c.age:SetText(NP.Ago(age))
  if age > staleAfter * 6 then setColor(c.age, color("danger"))
  elseif age > staleAfter then setColor(c.age, color("warning"))
  else setColor(c.age, color("textDim")) end
  c.source:SetText(SOURCE_SHORT[d.source] or "?")
  if d.source == "daily" then setColor(c.source, color("warning"))
  elseif d.source == "scan" then setColor(c.source, color("ok"))
  else setColor(c.source, color("textDim")) end
  r:Show()
end

function W:UpdateScrollbar()
  local f = self.frame
  local total = #self.list
  if total <= NUM_ROWS then
    f.thumb:Hide()
    return
  end
  local h = ROW_H * NUM_ROWS
  local th = math.max(16, h * NUM_ROWS / total)
  local y = (h - th) * (self.offset / (total - NUM_ROWS))
  f.thumb:ClearAllPoints()
  f.thumb:SetPoint("TOPLEFT", f.track, "TOPLEFT", 0, -y)
  f.thumb:SetHeight(th)
  f.thumb:Show()
end

function W:ShowRows()
  local f = self.frame
  local p = P()
  local now = time()
  local staleAfter = (p.staleMinutes or 60) * 60
  for i, r in ipairs(f.rows) do
    local d = self.list[self.offset + i]
    if d then fillRow(r, d, p.band, now, staleAfter) else r.data = nil r:Hide() end
  end
  self:UpdateScrollbar()
end

function W:ScrollBy(delta)
  local step = IsShiftKeyDown() and NUM_ROWS or 3
  local maxOff = math.max(0, #self.list - NUM_ROWS)
  self.offset = math.min(maxOff, math.max(0, self.offset - delta * step))
  self:ShowRows()
end

local function setEmpty(text)
  local f = W.frame
  f.empty:SetText(text or "")
  f.empty:SetShown(text ~= nil)
end

-- Re-sorts and re-filters the last build (cheap: no Goonberg reads).
function W:Render()
  local f = self.frame
  if not (f and f:IsShown()) then return end
  local p = P()
  for key, b in pairs(f.filterButtons) do
    b.nyteSelected = (p.filter == key)
    b:NyteRefresh()
  end
  f.cut:Refresh()

  local status, reason = MD:Status()
  local cut = MD:CutRate()
  self.valueTitle = (p.subtractCut and "DE net" or "DE value")
  if status ~= "ok" then
    self.list = {}
    self.offset = 0
    f.status:SetText("")
    setEmpty(reason)
    f.footer:SetText(status == "missing" and "No price source." or "Waiting for a scan.")
    self:UpdateHeader()
    self:ShowRows()
    return
  end

  local rows = Deals.rows or {}
  for _, row in ipairs(rows) do Calc.Apply(row, cut, p.subtractCut) end
  local list = Calc.Filter(rows, p.filter, p.band)
  Calc.Sort(list, p.sort, p.sortDesc)
  self.list = list
  self.offset = math.min(self.offset, math.max(0, #list - NUM_ROWS))

  f.status:SetText(string.format("%s  |  AH cut %d%%%s", MD:MarketName(), math.floor(cut * 100 + 0.5),
    p.subtractCut and "" or " (not subtracted)"))
  if Deals:Busy() then
    setEmpty(#list == 0 and string.format("Reading Goonberg prices... %d%%", Deals:Progress() * 100) or nil)
  elseif #rows == 0 then
    setEmpty("No disenchantable gear listed in the last " .. (p.maxAgeHours or 24) .. " hours.")
  elseif #list == 0 then
    setEmpty("Nothing matches this filter. Try All.")
  else
    setEmpty(nil)
  end

  local counts = Calc.Counts(rows, p.band)
  local scan = MD:LastScan()
  local parts = {
    string.format("%d items  |cff9be070%d green|r  |cffffd133%d yellow|r  |cffff5040%d red|r",
      #rows, counts.green, counts.yellow, counts.red),
  }
  if scan then parts[#parts + 1] = "newest scan " .. NP.Ago(time() - scan) .. " ago" end
  if (Deals.pendingCount or 0) > 0 then parts[#parts + 1] = Deals.pendingCount .. " still loading" end
  f.footer:SetText(table.concat(parts, "  |  "))
  self:UpdateHeader()
  self:ShowRows()
end

-- Rebuilds from Goonberg when its data changed (or always with force),
-- then renders.
function W:Refresh(force)
  local f = self.frame
  if not (f and f:IsShown()) then return end
  if MD:Status() ~= "ok" then return self:Render() end
  Deals:Request(function() W:Render() end, force)
  if Deals:Busy() then
    self:Render()
    -- show progress while it works
    if not self.ticker and C_Timer and C_Timer.NewTicker then
      self.ticker = C_Timer.NewTicker(0.25, function()
        if not Deals:Busy() then
          if W.ticker then W.ticker:Cancel() W.ticker = nil end
          return
        end
        W:Render()
      end)
    end
  end
end

---------------------------------------------------------------------------
-- Rows: tooltip and clicks
---------------------------------------------------------------------------
function W.ShowTooltip(r)
  local d = r.data
  if not d then return end
  local p = P()
  local cut = MD:CutRate()
  local tip = GameTooltip
  tip:SetOwner(r, "ANCHOR_RIGHT")
  if tip.SetItemByID then
    pcall(tip.SetItemByID, tip, d.id)
  elseif d.link then
    pcall(tip.SetHyperlink, tip, d.link)
  end
  local a, dim = color("accent"), color("textDim")
  tip:AddLine(" ")
  tip:AddLine("Nyte Prof: " .. (d.label or "Salvage") .. " estimate", a[1], a[2], a[3])
  for _, part in ipairs(d.parts or {}) do
    local name = NP.GetItemInfo(part.id) or ("item:" .. tostring(part.id))
    local left = string.format("%d%%  %s x%.1f%s", math.floor(part.chance * 100 + 0.5), name, part.qty or 1,
      part.converted and " *" or "")
    local right = part.price and NP.Money(part.price) or "no recent price"
    tip:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
  end
  tip:AddDoubleLine("Expected value", NP.Money(d.value), dim[1], dim[2], dim[3], 1, 1, 1)
  if p.subtractCut then
    tip:AddDoubleLine(string.format("After AH cut (%d%%)", math.floor(cut * 100 + 0.5)), NP.Money(d.net),
      dim[1], dim[2], dim[3], 1, 1, 1)
  end
  tip:AddDoubleLine("Cheapest buyout", NP.Money(d.buyout), dim[1], dim[2], dim[3], 1, 1, 1)
  local cr, cg, cb = Calc.Color(d.margin, p.band)
  tip:AddDoubleLine("Profit per item", NP.Money(d.profit, true) .. "  (" .. pctText(d.pct) .. ")",
    dim[1], dim[2], dim[3], cr, cg, cb)
  if d.qty then tip:AddDoubleLine("Listed", tostring(d.qty), dim[1], dim[2], dim[3], 1, 1, 1) end
  tip:AddDoubleLine("Price from", (SOURCE_LONG[d.source] or "?"), dim[1], dim[2], dim[3], 1, 1, 1)
  tip:AddDoubleLine("Seen", NP.Ago(time() - (d.time or 0)) .. " ago", dim[1], dim[2], dim[3], 1, 1, 1)
  if not d.complete then
    tip:AddLine("~ Some materials have no recent price, so the value may be low.", dim[1], dim[2], dim[3], true)
  end
  local samples = MD:SalvageSamples(d.kind, d.id)
  if samples > 0 then
    tip:AddLine(string.format("Chances include %d of your own disenchants of similar gear.", samples),
      dim[1], dim[2], dim[3], true)
  end
  if (d.parts and #d.parts > 0) then
    for _, part in ipairs(d.parts) do
      if part.converted then
        tip:AddLine("* priced as the other essence size (3 lesser = 1 greater).", dim[1], dim[2], dim[3], true)
        break
      end
    end
  end
  tip:Show()
end

local function insertLink(link)
  if not link then return false end
  if ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return true end
  if ChatFrameUtil and ChatFrameUtil.InsertLink then return pcall(ChatFrameUtil.InsertLink, link) end
  return false
end

function W.SearchAH(d)
  local ah = _G.AuctionHouseFrame
  local label = d.link or d.name or ("item " .. d.id)
  if not (ah and ah:IsShown()) then
    NP.Print("open the Auction House to search for " .. label .. ".")
    return false
  end
  local bar = ah.SearchBar
  if not (bar and bar.SearchBox and bar.StartSearch and d.name) then
    NP.Print("couldn't reach the AH search box; search for " .. label .. " yourself.")
    return false
  end
  local modes = _G.AuctionHouseFrameDisplayMode
  if modes and ah.GetDisplayMode and ah.SetDisplayMode then
    local m = ah:GetDisplayMode()
    if m ~= modes.Buy and m ~= modes.ItemBuy and m ~= modes.CommoditiesBuy then
      pcall(ah.SetDisplayMode, ah, modes.Buy)
    end
  end
  bar.SearchBox:SetText(d.name)
  local ok = pcall(bar.StartSearch, bar)
  if not ok then NP.Print("the AH search didn't start; search for " .. label .. " yourself.") end
  return ok
end

function W.ClickRow(d)
  if not d then return end
  if IsShiftKeyDown() then
    if not insertLink(d.link) then NP.Print(d.link or d.name or "?") end
    return
  end
  W.SearchAH(d)
end

---------------------------------------------------------------------------
-- Showing, docking
---------------------------------------------------------------------------
function W:Show() self:Build():Show() end
function W:Hide() if self.frame then self.frame:Hide() end end
function W:Toggle()
  local f = self:Build()
  if f:IsShown() then f:Hide() else f:Show() end
end

-- Beside the AH: right of Goonberg's window when it's docked there, else
-- right of the AH itself. Clamped to the screen.
function W:Dock()
  local f = self:Build()
  local ah = _G.AuctionHouseFrame or _G.AuctionFrame
  if not (ah and ah:IsShown()) then return false end
  local anchor = MD:GoonbergDockedFrame() or ah
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
  f.docked = true
  return true
end

function W:Undock()
  local f = self.frame
  if not (f and f.docked) then return end
  f.docked = false
  NC():ApplyMover(W.MOVER)
end
