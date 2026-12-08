-- Modules/Farm/Window.lua: the Farming window. Time farmed, what the loot
-- is worth, gold per hour, and the materials by value (shift-click links
-- one). Pause stops the clock; Reset starts a new session.
local _, NP = ...
local Farm = NP.Farm
local W = { offset = 0, rows = {} }
NP.FarmWindow = W

local FLAT = "Interface\\Buttons\\WHITE8X8"
W.MOVER = "nyteprof:farm"
local PAD, ROW_H, NUM_ROWS = 10, 18, 10
local WIDTH = 300
local LIST_TOP = -100
local HEIGHT = -LIST_TOP + NUM_ROWS * ROW_H + 44

local function NC() return NP.NC end
local function color(name) return NP.NC.style.colors[name] end

local function duration(sec)
  sec = math.floor(sec or 0)
  if sec < 3600 then return math.floor(sec / 60) .. "m" end
  return string.format("%dh %02dm", math.floor(sec / 3600), math.floor(sec / 60) % 60)
end
W.Duration = duration

local function buildRow(f, i)
  local nc = NC()
  local r = CreateFrame("Button", nil, f)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", PAD, LIST_TOP - (i - 1) * ROW_H)
  r:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture(FLAT)
  hl:SetAllPoints()
  local a = color("accent")
  hl:SetVertexColor(a[1], a[2], a[3], 0.15)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ROW_H - 2, ROW_H - 2)
  r.icon:SetPoint("LEFT", 0, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.value = nc:CreateText(r, "")
  r.value:SetPoint("RIGHT", 0, 0)
  r.value:SetWidth(70)
  r.value:SetJustifyH("RIGHT")
  r.text = nc:CreateText(r, "")
  r.text:SetPoint("LEFT", ROW_H + 2, 0)
  r.text:SetPoint("RIGHT", r.value, "LEFT", -4, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r:SetScript("OnClick", function(self)
    if not (self.data and IsShiftKeyDown()) then return end
    local link = select(2, NP.GetItemInfo(self.data.id))
    if not (link and ChatEdit_InsertLink and ChatEdit_InsertLink(link)) then NP.Print(link or self.data.name) end
  end)
  r:SetScript("OnEnter", function(self)
    if not self.data then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(self.data.id)
    if self.data.unit then
      GameTooltip:AddDoubleLine("Worth each", NP.Money(self.data.unit), 1, 1, 1, 1, 1, 1)
    end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:EnableMouseWheel(true)
  r:SetScript("OnMouseWheel", function(_, d) W:ScrollBy(d) end)
  return r
end

function W:Build()
  if self.frame then return self.frame end
  local nc = NC()
  local f = nc:CreatePanel(UIParent, "NyteProfFarmFrame")
  self.frame = f
  f:SetSize(WIDTH, HEIGHT)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() f:StartMoving() end)
  f:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    if nc.SaveMoverFromFrame then pcall(nc.SaveMoverFromFrame, nc, W.MOVER) end
  end)
  f:Hide()

  f.title = nc:CreateText(f, "Farming", "title", "accent")
  f.title:SetPoint("TOPLEFT", PAD, -8)
  f.close = nc:CreateButton(f, "X", function() f:Hide() end, 22)
  f.close:SetPoint("TOPRIGHT", -4, -4)
  f.worth = nc:CreateText(f, "", "section")
  f.worth:SetPoint("TOPLEFT", PAD, -36)
  f.rate = nc:CreateText(f, "", nil, "ok")
  f.rate:SetPoint("TOPRIGHT", -PAD, -38)
  f.rate:SetJustifyH("RIGHT")
  f.info = nc:CreateText(f, "", "small", "textDim")
  f.info:SetPoint("TOPLEFT", PAD, -58)
  f.info:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
  f.info:SetJustifyH("LEFT")
  f.listHeader = nc:CreateText(f, "Materials", "small", "accent")
  f.listHeader:SetPoint("TOPLEFT", PAD, LIST_TOP + 16)
  for i = 1, NUM_ROWS do self.rows[i] = buildRow(f, i) end
  f.empty = nc:CreateText(f, "Loot herbs, ore, leather, cloth or fish\nand they show up here.", "small", "textDim")
  f.empty:SetPoint("TOPLEFT", PAD, LIST_TOP - 6)
  f.empty:SetJustifyH("LEFT")

  f.pause = nc:CreateButton(f, "Pause", function() Farm:Pause() W:Render() end, 80)
  f.pause:SetPoint("BOTTOMLEFT", PAD, 10)
  f.reset = nc:CreateButton(f, "Reset", function()
    if f.reset.armed then
      f.reset.armed = false
      f.reset:SetLabel("Reset")
      Farm:Reset()
      W:Render()
    else
      f.reset.armed = true
      f.reset:SetLabel("Sure?")
      C_Timer.After(3, function() f.reset.armed = false f.reset:SetLabel("Reset") end)
    end
  end, 70)
  f.reset:SetPoint("LEFT", f.pause, "RIGHT", 4, 0)

  f:SetScript("OnShow", function() W:Render() end)
  nc:RegisterMover(f, W.MOVER, { "RIGHT", -60, 120 }, "Nyte Prof: Farming", NP.db)
  return f
end

function W:ScrollBy(delta)
  local n = #(self.summary and self.summary.items or {})
  self.offset = math.min(math.max(0, n - NUM_ROWS), math.max(0, self.offset - delta * 3))
  self:ShowRows()
end

function W:ShowRows()
  local items = self.summary and self.summary.items or {}
  for i, r in ipairs(self.rows) do
    local it = items[self.offset + i]
    r.data = it
    if it then
      r.icon:SetTexture(NP.GetItemIcon and NP.GetItemIcon(it.id) or 134400)
      r.text:SetText(it.name .. "  |cff888888x" .. it.qty .. "|r")
      r.value:SetText(it.value and NP.ShortMoney(it.value) or "|cff888888no price|r")
      r:Show()
    else
      r:Hide()
    end
  end
end

function W:Render()
  local f = self.frame
  if not (f and f:IsShown()) then return end
  local s = Farm:Summary()
  self.summary = s
  self.offset = math.min(self.offset, math.max(0, #s.items - NUM_ROWS))
  f.worth:SetText(NP.Money(s.total))
  f.rate:SetText(s.perHour and (NP.ShortMoney(s.perHour) .. " / hour") or "")
  local bits = {}
  if s.start then
    bits[#bits + 1] = "Farming " .. duration(s.active)
    bits[#bits + 1] = s.loots .. (s.loots == 1 and " loot" or " loots")
  end
  if s.paused then bits[#bits + 1] = "|cffffd100paused|r" end
  if s.unpriced > 0 then bits[#bits + 1] = s.unpriced .. " unpriced" end
  bits[#bits + 1] = NP.db.profile.farm.afterCut and "after the AH cut" or "before the AH cut"
  f.info:SetText(table.concat(bits, "  |  "))
  f.empty:SetShown(#s.items == 0)
  f.listHeader:SetShown(#s.items > 0)
  f.pause:SetLabel(s.paused and "Resume" or "Pause")
  self:ShowRows()
end

function W:Show() self:Build():Show() end
function W:Hide() if self.frame then self.frame:Hide() end end
function W:Toggle()
  local f = self:Build()
  if f:IsShown() then f:Hide() else f:Show() end
end
