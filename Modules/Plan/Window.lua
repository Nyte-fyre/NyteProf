-- Modules/Plan/Window.lua: the shopping list window. Top: the crafts on the
-- list (- / + / x each). Bottom: every material they need together, what's
-- missing and what buying it costs; click one to search it on the AH
-- (shift-click links it). Craft next makes the first thing you can.
local _, NP = ...
local Plan = NP.Plan
local W = { craftOffset = 0, matOffset = 0, crafts = {}, mats = {} }
NP.PlanWindow = W

local FLAT = "Interface\\Buttons\\WHITE8X8"
W.MOVER = "nyteprof:plan"
local PAD, ROW_H = 10, 18
local WIDTH = 340
local CRAFT_ROWS, MAT_ROWS = 6, 10
local CRAFT_TOP = -50
local MAT_TOP = CRAFT_TOP - CRAFT_ROWS * ROW_H - 30
local HEIGHT = -MAT_TOP + MAT_ROWS * ROW_H + 56

local function NC() return NP.NC end
local function color(name) return NP.NC.style.colors[name] end
local function hex(name)
  local c = color(name)
  return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255)
end

local function rowBase(parent, i, top)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", PAD, top - (i - 1) * ROW_H)
  r:SetPoint("RIGHT", parent, "RIGHT", -PAD, 0)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture(FLAT)
  hl:SetAllPoints()
  local a = color("accent")
  hl:SetVertexColor(a[1], a[2], a[3], 0.15)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ROW_H - 2, ROW_H - 2)
  r.icon:SetPoint("LEFT", 0, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r:EnableMouseWheel(true)
  return r
end

local function buildCraftRow(f, i)
  local nc = NC()
  local r = rowBase(f, i, CRAFT_TOP)
  r.del = nc:CreateButton(r, "x", function() if r.data then Plan:Remove(r.data.index) end end, 18)
  r.del:SetPoint("RIGHT", 0, 0)
  r.del:SetHeight(ROW_H - 2)
  r.plus = nc:CreateButton(r, "+", function()
    if r.data then Plan:Bump(r.data.index, IsShiftKeyDown() and 5 or 1) end
  end, 18)
  r.plus:SetPoint("RIGHT", r.del, "LEFT", -2, 0)
  r.plus:SetHeight(ROW_H - 2)
  r.minus = nc:CreateButton(r, "-", function()
    if r.data then Plan:Bump(r.data.index, IsShiftKeyDown() and -5 or -1) end
  end, 18)
  r.minus:SetPoint("RIGHT", r.plus, "LEFT", -2, 0)
  r.minus:SetHeight(ROW_H - 2)
  r.make = nc:CreateText(r, "", "small", "textDim")
  r.make:SetPoint("RIGHT", r.minus, "LEFT", -6, 0)
  r.make:SetJustifyH("RIGHT")
  r.text = nc:CreateText(r, "")
  r.text:SetPoint("LEFT", ROW_H + 2, 0)
  r.text:SetPoint("RIGHT", r.make, "LEFT", -4, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r:SetScript("OnMouseWheel", function(_, d) W:Scroll("craft", d) end)
  return r
end

local function buildMatRow(f, i)
  local nc = NC()
  local r = rowBase(f, i, MAT_TOP)
  r:RegisterForClicks("LeftButtonUp")
  r.cost = nc:CreateText(r, "")
  r.cost:SetPoint("RIGHT", 0, 0)
  r.cost:SetWidth(62)
  r.cost:SetJustifyH("RIGHT")
  r.count = nc:CreateText(r, "", "small")
  r.count:SetPoint("RIGHT", r.cost, "LEFT", -6, 0)
  r.count:SetWidth(56)
  r.count:SetJustifyH("RIGHT")
  r.text = nc:CreateText(r, "")
  r.text:SetPoint("LEFT", ROW_H + 2, 0)
  r.text:SetPoint("RIGHT", r.count, "LEFT", -4, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r:SetScript("OnClick", function(self) W.ClickMat(self.data) end)
  r:SetScript("OnEnter", function(self) W.MatTooltip(self) end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnMouseWheel", function(_, d) W:Scroll("mat", d) end)
  return r
end

function W:Build()
  if self.frame then return self.frame end
  local nc = NC()
  local f = nc:CreatePanel(UIParent, "NyteProfPlanFrame")
  self.frame = f
  f:SetSize(WIDTH, HEIGHT)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:Hide()
  tinsert(UISpecialFrames, "NyteProfPlanFrame")

  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT")
  bar:SetPoint("TOPRIGHT")
  bar:SetHeight(28)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function() f:StartMoving() end)
  bar:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    f.docked = false
    if nc.SaveMoverFromFrame then pcall(nc.SaveMoverFromFrame, nc, W.MOVER) end
  end)
  f.title = nc:CreateText(bar, "Shopping list", "title", "accent")
  f.title:SetPoint("LEFT", PAD, -2)
  f.close = nc:CreateButton(bar, "X", function() f:Hide() end, 22)
  f.close:SetPoint("TOPRIGHT", -4, -4)

  f.craftHeader = nc:CreateText(f, "To make", "small", "accent")
  f.craftHeader:SetPoint("TOPLEFT", PAD, CRAFT_TOP + 16)
  for i = 1, CRAFT_ROWS do self.crafts[i] = buildCraftRow(f, i) end
  f.craftEmpty = nc:CreateText(f, "Nothing yet. In the recipe browser, pick a recipe\nand click Add to list.", "small", "textDim")
  f.craftEmpty:SetPoint("TOPLEFT", PAD, CRAFT_TOP - 8)
  f.craftEmpty:SetJustifyH("LEFT")

  f.matHeader = nc:CreateText(f, "Materials", "small", "accent")
  f.matHeader:SetPoint("TOPLEFT", PAD, MAT_TOP + 16)
  f.matHint = nc:CreateText(f, "have / need    buy", "small", "textDim")
  f.matHint:SetPoint("TOPRIGHT", -PAD, MAT_TOP + 16)
  for i = 1, MAT_ROWS do self.mats[i] = buildMatRow(f, i) end

  f.total = nc:CreateText(f, "", nil)
  f.total:SetPoint("BOTTOMLEFT", PAD, 38)
  f.total:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
  f.total:SetJustifyH("LEFT")
  f.craftNext = nc:CreateButton(f, "Craft next", function() Plan:CraftNext() W:Render() end, 200)
  f.craftNext:SetPoint("BOTTOMLEFT", PAD, 10)
  f.clear = nc:CreateButton(f, "Clear", function()
    if f.clear.armed then
      f.clear.armed = false
      Plan:Clear()
    else
      f.clear.armed = true
      f.clear:SetLabel("Sure?")
      C_Timer.After(3, function() f.clear.armed = false f.clear:SetLabel("Clear") end)
    end
  end, 60)
  f.clear:SetPoint("BOTTOMRIGHT", -PAD, 10)

  f:SetScript("OnShow", function() W:Render() end)
  f:SetScript("OnHide", function() GameTooltip:Hide() end)
  nc:RegisterMover(f, W.MOVER, { "CENTER", -300, 40 }, "Nyte Prof: Shopping list", NP.db)
  return f
end

function W:Scroll(which, delta)
  if which == "craft" then
    self.craftOffset = math.min(math.max(0, #(self.entries or {}) - CRAFT_ROWS), math.max(0, self.craftOffset - delta))
  else
    self.matOffset = math.min(math.max(0, #(self.shopping or {}) - MAT_ROWS), math.max(0, self.matOffset - delta * 3))
  end
  self:ShowRows()
end

function W:ShowRows()
  local ok, bad, dim = hex("ok"), hex("danger"), hex("textDim")
  for i, r in ipairs(self.crafts) do
    local e = self.entries[self.craftOffset + i]
    r.data = e
    if e then
      r.icon:SetTexture(e.icon or 134400)
      local def = NP:Profession(e.prof)
      r.text:SetText(string.format("%dx %s%s", e.count, e.name, e.known and "" or (bad .. " (unknown)|r")))
      r.make:SetText(e.makeable > 0 and (ok .. "can make " .. e.makeable .. "|r")
        or (dim .. (def and def.name or "") .. "|r"))
      r:Show()
    else
      r:Hide()
    end
  end
  for i, r in ipairs(self.mats) do
    local m = self.shopping[self.matOffset + i]
    r.data = m
    if m then
      r.icon:SetTexture(NP.GetItemIcon and NP.GetItemIcon(m.id) or 134400)
      local name = m.name
      if m.make then name = name .. dim .. "  (you make it)|r" end
      r.text:SetText(name)
      r.count:SetText(string.format("%s%d|r / %d", m.missing > 0 and bad or ok, m.have, m.need))
      if m.missing > 0 then
        r.cost:SetText(m.cost and NP.ShortMoney(m.cost) or (dim .. "no price|r"))
      else
        r.cost:SetText(ok .. "ready|r")
      end
      r:Show()
    else
      r:Hide()
    end
  end
end

function W:Render()
  local f = self.frame
  if not (f and f:IsShown()) then return end
  self.entries = Plan:Entries()
  self.shopping, self.totals = Plan:Shopping()
  self.craftOffset = math.min(self.craftOffset, math.max(0, #self.entries - CRAFT_ROWS))
  self.matOffset = math.min(self.matOffset, math.max(0, #self.shopping - MAT_ROWS))
  f.craftEmpty:SetShown(#self.entries == 0)
  f.matHeader:SetShown(#self.entries > 0)
  f.matHint:SetShown(#self.entries > 0)
  local t = self.totals
  if #self.entries == 0 then
    f.total:SetText("")
  elseif t.missing == 0 then
    f.total:SetText(hex("ok") .. "You have every material.|r")
  else
    f.total:SetText("Still to buy: " .. NP.Money(t.cost)
      .. (t.unpriced > 0 and (hex("textDim") .. "  + " .. t.unpriced .. " unpriced|r") or ""))
  end
  local e, action, n = Plan:Next()
  if action == "craft" then
    local def = NP:Profession(e.prof)
    local verb = def and def.service and def.service.verb or "Craft"
    f.craftNext:SetLabel(string.format("%s: %s%s", verb, e.name, n > 1 and (" x" .. n) or ""))
    f.craftNext:Enable()
  elseif action == "open" then
    local def = NP:Profession(e.prof)
    f.craftNext:SetLabel("Open " .. (def and def.name or "profession"))
    f.craftNext:Enable()
  else
    f.craftNext:SetLabel(e and "Missing materials" or "Craft next")
    f.craftNext:Disable()
  end
  self:ShowRows()
end

function W.ClickMat(m)
  if not m then return end
  local link = select(2, NP.GetItemInfo(m.id))
  if IsShiftKeyDown() then
    if link and ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return end
    NP.Print(link or m.name)
    return
  end
  if NP.MarketWindow and NP.MarketWindow.SearchAH then
    NP.MarketWindow.SearchAH({ id = m.id, name = NP.GetItemInfo(m.id), link = link })
  end
end

function W.MatTooltip(r)
  local m = r.data
  if not m then return end
  local tip = GameTooltip
  tip:SetOwner(r, "ANCHOR_RIGHT")
  tip:SetItemByID(m.id)
  tip:AddLine(" ")
  tip:AddDoubleLine("Need / have", m.need .. " / " .. m.have, 1, 1, 1, 1, 1, 1)
  if m.missing > 0 then
    tip:AddDoubleLine("Missing", tostring(m.missing), 1, 1, 1, 1, 0.4, 0.4)
    if m.bank > 0 then tip:AddLine(m.bank .. " more in your bank.", 0.6, 0.8, 1, true) end
    if m.price then
      tip:AddDoubleLine(m.src == "vendor" and "Vendor price" or "AH price",
        NP.Money(m.price) .. " each", 1, 1, 1, 1, 1, 1)
    end
    if m.make then
      local def = NP:Profession(m.make.prof)
      tip:AddLine("You can make it: " .. m.make.name .. " (" .. (def and def.name or m.make.prof) .. ")", 0.6, 1, 0.6, true)
    end
  end
  tip:AddLine("Click: search the AH.  Shift-click: link.", 0.6, 0.6, 0.6, true)
  tip:Show()
end

function W:Show() self:Build():Show() end
function W:Hide() if self.frame then self.frame:Hide() end end
function W:Toggle()
  local f = self:Build()
  if f:IsShown() then f:Hide() else f:Show() end
end

-- Left of the AH (the deals window sits on its right).
function W:Dock()
  local f = self:Build()
  local ah = _G.AuctionHouseFrame or _G.AuctionFrame
  if not (ah and ah:IsShown()) then return false end
  f:ClearAllPoints()
  f:SetPoint("TOPRIGHT", ah, "TOPLEFT", -4, 0)
  f.docked = true
  return true
end

function W:Undock()
  local f = self.frame
  if not (f and f.docked) then return end
  f.docked = false
  NC():ApplyMover(W.MOVER)
end
