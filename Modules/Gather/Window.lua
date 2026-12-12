-- Modules/Gather/Window.lua: the Gathering window. A tab per profession;
-- left: the list by skill with the trainer steps in it; right: the zones
-- (or trainers) of the row you clicked.
local _, NP = ...
local Gather = NP.Gather
local W = { offset = 0, detailOffset = 0, rows = {}, lines = {}, tabs = {} }
NP.GatherWindow = W

local FLAT = "Interface\\Buttons\\WHITE8X8"
local TRAINER_ICON = "Interface\\Icons\\INV_Misc_Book_09"
W.MOVER = "nyteprof:gather"
local PAD, ROW_H, NUM_ROWS = 10, 20, 20
local LEFT_W, RIGHT_W = 300, 330
local TOP = -64
W.NUM_ROWS, W.NUM_LINES = NUM_ROWS, NUM_ROWS - 1 -- the detail has a title row
local WIDTH = PAD * 3 + LEFT_W + RIGHT_W
local HEIGHT = -TOP + NUM_ROWS * ROW_H + 34

local function color(name) return NP.NC.style.colors[name] end
local function paint(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

-- A thin bar that shows where a list is, and scrolls it.
local function buildTrack(f, x, top, rows, total, get, set)
  local track = f:CreateTexture(nil, "ARTWORK")
  track:SetTexture(FLAT)
  track:SetVertexColor(1, 1, 1, 0.08)
  track:SetPoint("TOPLEFT", x, top)
  track:SetSize(4, rows * ROW_H)
  local thumb = f:CreateTexture(nil, "OVERLAY")
  thumb:SetTexture(FLAT)
  local a = color("accent")
  thumb:SetVertexColor(a[1], a[2], a[3], 0.7)
  thumb:SetWidth(4)
  local grab = NP.ScrollGrab(f, track, { total = total, visible = rows, set = set,
    wheel = function(d) set(get() - d * 3) end })
  track.Update = function()
    local n, h = total(), rows * ROW_H
    local on = n > rows
    track:SetShown(on)
    thumb:SetShown(on)
    grab:SetShown(on)
    if not on then return end
    local th = math.max(20, h * rows / n)
    thumb:SetHeight(th)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPLEFT", track, "TOPLEFT", 0, -(h - th) * get() / (n - rows))
  end
  return track
end

local function buildRow(f, i)
  local nc = NP.NC
  local r = CreateFrame("Button", nil, f)
  r:SetSize(LEFT_W - 8, ROW_H)
  r:SetPoint("TOPLEFT", PAD, TOP - (i - 1) * ROW_H)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetTexture(FLAT)
  r.bg:SetAllPoints()
  local a = color("accent")
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture(FLAT)
  hl:SetAllPoints()
  hl:SetVertexColor(a[1], a[2], a[3], 0.15)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ROW_H - 4, ROW_H - 4)
  r.icon:SetPoint("LEFT", 2, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.right = nc:CreateText(r, "")
  r.right:SetPoint("RIGHT", -4, 0)
  r.right:SetWidth(76)
  r.right:SetJustifyH("RIGHT")
  r.text = nc:CreateText(r, "")
  r.text:SetPoint("LEFT", ROW_H + 4, 0)
  r.text:SetPoint("RIGHT", r.right, "LEFT", -4, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r:SetScript("OnClick", function(self) if self.data then W:Select(self.data) end end)
  r:EnableMouseWheel(true)
  r:SetScript("OnMouseWheel", function(_, d) W:SetOffset(W.offset - d * 3) end)
  return r
end

local function buildLine(f, i)
  local nc = NP.NC
  local r = CreateFrame("Frame", nil, f)
  r:SetSize(RIGHT_W - 8, ROW_H)
  r:SetPoint("TOPLEFT", PAD * 2 + LEFT_W, TOP - i * ROW_H)
  r.right = nc:CreateText(r, "", "small", "textDim")
  r.right:SetPoint("RIGHT", 0, 0)
  r.right:SetJustifyH("RIGHT")
  r.text = nc:CreateText(r, "", "small")
  r.text:SetPoint("LEFT", 0, 0)
  r.text:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r:EnableMouseWheel(true)
  r:SetScript("OnMouseWheel", function(_, d) W:SetDetailOffset(W.detailOffset - d * 3) end)
  return r
end

function W:Build()
  if self.frame then return self.frame end
  local nc = NP.NC
  local f = nc:CreatePanel(UIParent, "NyteProfGatherFrame")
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
  tinsert(UISpecialFrames, "NyteProfGatherFrame")

  f.title = nc:CreateText(f, "Gathering", "title", "accent")
  f.title:SetPoint("TOPLEFT", PAD, -8)
  f.skill = nc:CreateText(f, "", "small", "textDim")
  f.skill:SetPoint("LEFT", f.title, "RIGHT", 10, -1)
  f.close = nc:CreateButton(f, "X", function() f:Hide() end, 22)
  f.close:SetPoint("TOPRIGHT", -4, -4)
  f.farm = nc:CreateButton(f, "Farming tracker", function() NP.Farm:Toggle() end, 110)
  f.farm:SetPoint("RIGHT", f.close, "LEFT", -6, 0)
  NP.Tip(f.farm, "Farming tracker", "What you gather and its gold per hour (/prof farm).")

  for i, e in ipairs(Gather.Professions()) do
    local b = nc:CreateButton(f, e[2], function() W:SetProfession(e[1]) end, 96)
    b:SetPoint("TOPLEFT", PAD + (i - 1) * 100, -34)
    b.id, b.label = e[1], e[2]
    self.tabs[i] = b
  end

  for i = 1, NUM_ROWS do self.rows[i] = buildRow(f, i) end
  f.detailTitle = nc:CreateText(f, "", "section", "accent")
  f.detailTitle:SetPoint("TOPLEFT", PAD * 2 + LEFT_W, TOP - 2)
  f.detailTitle:SetWidth(RIGHT_W - 8)
  f.detailTitle:SetJustifyH("LEFT")
  f.detailTitle:SetWordWrap(false)
  for i = 1, W.NUM_LINES do self.lines[i] = buildLine(f, i) end

  f.track = buildTrack(f, PAD + LEFT_W - 4, TOP, NUM_ROWS, function() return #(W.list or {}) end,
    function() return W.offset end, function(o) W:SetOffset(o) end)
  f.detailTrack = buildTrack(f, WIDTH - PAD - 4, TOP - ROW_H, W.NUM_LINES, function() return #(W.detail or {}) end,
    function() return W.detailOffset end, function(o) W:SetDetailOffset(o) end)

  local function key(name, text)
    local c = Gather.COLORS[name]
    return string.format("|cff%02x%02x%02x%s|r", c[1] * 255, c[2] * 255, c[3] * 255, text)
  end
  f.legend = nc:CreateText(f, "Skill-ups: " .. key("orange", "always") .. "  " .. key("yellow", "often") .. "  "
    .. key("green", "seldom") .. "  " .. key("grey", "never") .. "    " .. key("locked", "skill too low"), "small", "textDim")
  f.legend:SetPoint("BOTTOMLEFT", PAD, 10)

  f:SetScript("OnShow", function() W.list = nil W:Render() end)
  nc:RegisterMover(f, W.MOVER, { "CENTER", 0, 40 }, "Nyte Prof: Gathering", NP.db)
  return f
end

function W:SetProfession(id)
  NP.db.profile.gather.profession = id
  self.list = nil
  self.selected = nil
  self:Render()
end

local function clamp(o, total, visible) return math.min(math.max(0, total - visible), math.max(0, o)) end

function W:SetOffset(o)
  self.offset = clamp(o, #(self.list or {}), NUM_ROWS)
  self:ShowRows()
end

function W:SetDetailOffset(o)
  self.detailOffset = clamp(o, #(self.detail or {}), W.NUM_LINES)
  self:ShowDetail()
end

-- a row's identity, kept across re-reads of the list
local function keyOf(row) return row.node or row.step end

function W:Select(row)
  self.selected = keyOf(row)
  self.detailOffset = 0
  self:ShowRows()
  self:ShowDetail()
end

function W:ShowRows()
  local a = color("accent")
  for i, r in ipairs(self.rows) do
    local d = self.list[self.offset + i]
    r.data = d
    r:SetShown(d ~= nil)
    if d then
      local picked = keyOf(d) == self.selected
      if d.kind == "trainer" then
        r.icon:SetTexture(TRAINER_ICON)
        r.text:SetText("Trainer: " .. d.step.name .. " (to " .. d.step.max .. ")")
        paint(r.text, d.status == "done" and Gather.COLORS.grey or a)
        r.right:SetText(d.status == "done" and "learned" or d.status == "now" and "learn now" or ("from " .. d.step.from))
        paint(r.right, d.status == "now" and color("ok") or color("textDim"))
        r.bg:SetVertexColor(a[1], a[2], a[3], picked and 0.30 or 0.10)
      else
        r.icon:SetTexture(NP.GetItemIcon and NP.GetItemIcon(d.node.item) or 134400)
        r.text:SetText(d.node.name)
        paint(r.text, Gather.COLORS[d.status])
        r.right:SetText(d.node.skill)
        paint(r.right, Gather.COLORS[d.status])
        r.bg:SetVertexColor(a[1], a[2], a[3], picked and 0.30 or 0)
      end
    end
  end
  self.frame.track.Update()
end

function W:ShowDetail()
  local f = self.frame
  local row
  for _, r in ipairs(self.list) do if keyOf(r) == self.selected then row = r end end
  local title, lines = "", {}
  if row then title, lines = Gather.Detail(self.def, row) end
  f.detailTitle:SetText(title)
  self.detail = lines
  self.detailOffset = clamp(self.detailOffset, #lines, W.NUM_LINES)
  for i, r in ipairs(self.lines) do
    local l = lines[self.detailOffset + i]
    r:SetShown(l ~= nil)
    if l then
      r.text:SetText(l.text .. (l.here and "  (you're here)" or ""))
      paint(r.text, color(l.here and "ok" or l.color or "text"))
      r.right:SetText(l.right or "")
    end
  end
  f.detailTrack.Update()
end

function W:Render()
  local f = self.frame
  if not (f and f:IsShown()) then return end
  local def = Gather:Current()
  local fresh = self.list == nil
  local rows, focus, rank, max, bonus = Gather.Rows(def)
  self.def, self.list = def, rows
  f.skill:SetText(rank and (def.name .. " " .. rank .. (bonus > 0 and (" (+" .. bonus .. ")") or "") .. " / " .. max)
    or ("You don't have " .. def.name .. "."))
  for _, b in ipairs(self.tabs) do
    b:SetLabel(b.id == def.id and ("|cffffffff> " .. b.label .. "|r") or b.label)
  end
  if fresh then
    -- start at what gives you skill-ups, with a little above it
    self.offset = focus - 3
    local found = false
    for _, r in ipairs(rows) do found = found or keyOf(r) == self.selected end
    if not found then self.selected = keyOf(rows[focus]) end
    self.detailOffset = 0
  end
  self:SetOffset(self.offset)
  self:ShowDetail()
end

function W:Show()
  local f = self:Build()
  if f:IsShown() then self.list, self.selected = nil, nil self:Render() else f:Show() end
end
function W:Hide() if self.frame then self.frame:Hide() end end
