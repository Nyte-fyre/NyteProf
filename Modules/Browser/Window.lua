-- Modules/Browser/Window.lua: a searchable recipe window for any
-- profession with saved recipes. It sits beside Blizzard's profession
-- window (which stays fully usable: nothing of Blizzard's is replaced or
-- hooked) or opens on its own with /prof browser from the saved list.
--
-- Search: every word must appear in the name, description or slot.
-- Filters: slot / type, can make now, skill-ups only, favorites. Sort by
-- clicking a column header. Profit shows for recipes that make an item
-- (sale after the AH cut minus materials). Click a recipe for its
-- materials, cost and buttons.
local _, NP = ...
local Data, R, Log = NP.BrowserData, NP.Recipes, NP.Log
local W = { offset = 0, list = {}, rows = {} }
NP.BrowserWindow = W

local FLAT = "Interface\\Buttons\\WHITE8X8"
W.MOVER = "nyteprof:browser"
local ROW_H, NUM_ROWS = 18, 20
local PAD = 10
local LIST_TOP = -86
local LIST_W = 450
local DETAIL_X = LIST_W + PAD + 20
local WIDTH = DETAIL_X + 250 + PAD
local HEIGHT = -LIST_TOP + ROW_H * NUM_ROWS + 30

local COLS = {
  { key = "name", title = "Recipe", w = 196, justify = "LEFT", sort = "name" },
  { key = "group", title = "Slot", w = 80, justify = "LEFT", sort = "group" },
  { key = "make", title = "Make", w = 34, justify = "RIGHT", sort = "makeable" },
  { key = "cost", title = "Cost", w = 58, justify = "RIGHT", sort = "cost" },
  { key = "profit", title = "Profit", w = 58, justify = "RIGHT", sort = "profit" },
}
local COL_GAP = 4

local function P() return NP.db.profile.browser end
local function NC() return NP.NC end
local function color(name) return NP.NC.style.colors[name] end

local function favorites(profId)
  local p = P()
  p.favorites = type(p.favorites) == "table" and p.favorites or {}
  p.favorites[profId] = type(p.favorites[profId]) == "table" and p.favorites[profId] or {}
  return p.favorites[profId]
end

-- the profession being shown: a guide you picked, the open profession, the
-- saved choice, the first you have
W.recipesFor = {} -- [id] = true: a gathering profession showing its recipes
function W:Profession()
  if W.picked and NP.Gather.Has(W.picked) then return W.picked end
  local open = R:OpenProfession()
  if open and (R:Scanned(open.id) or NP.Gather.Has(open.id)) then return open.id end
  local p = P()
  if p.profession and (R:Scanned(p.profession) or NP.Gather.Has(p.profession)) then return p.profession end
  local list = Data.Professions()
  return list[1] and list[1][1] or nil
end

-- Herbalism, Mining, Skinning: the gathering guide instead of the recipes
-- (unless you switched to the recipes it has: smelting, camp items).
function W:InGuide(id)
  return id ~= nil and NP.Gather.Has(id) and not (W.recipesFor[id] and R:Scanned(id))
end

function W:ShowGuide(id)
  P().profession = id
  W.picked = id
  W.recipesFor[id] = nil
  self:Build():Show()
  self:Render()
end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
local function buildRow(list, i)
  local nc = NC()
  local r = CreateFrame("Button", nil, list)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  r:SetPoint("RIGHT", list, "RIGHT", 0, 0)
  r:RegisterForClicks("LeftButtonUp")
  r.sel = r:CreateTexture(nil, "BACKGROUND")
  r.sel:SetTexture(FLAT)
  r.sel:SetAllPoints()
  local a = color("accent")
  r.sel:SetVertexColor(a[1], a[2], a[3], 0.25)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture(FLAT)
  hl:SetAllPoints()
  hl:SetVertexColor(a[1], a[2], a[3], 0.15)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ROW_H - 2, ROW_H - 2)
  r.icon:SetPoint("LEFT", 2, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.cells = {}
  local x = 2
  for _, c in ipairs(COLS) do
    local fs = nc:CreateText(r, "")
    fs:SetJustifyH(c.justify)
    fs:SetWordWrap(false)
    local left = x + (c.key == "name" and ROW_H + 2 or 0)
    fs:SetPoint("LEFT", left, 0)
    fs:SetWidth(c.w - (left - x))
    r.cells[c.key] = fs
    x = x + c.w + COL_GAP
  end
  r:SetScript("OnClick", function(self)
    if not self.data then return end
    if IsShiftKeyDown() then W.LinkRecipe(self.data) return end
    W.selected = self.data.id
    W:ShowRows()
    W:ShowDetail()
  end)
  r:EnableMouseWheel(true)
  r:SetScript("OnMouseWheel", function(_, d) W:ScrollBy(d) end)
  return r
end

local function buildHeader(f)
  local nc = NC()
  local h = CreateFrame("Frame", nil, f)
  h:SetPoint("TOPLEFT", PAD, LIST_TOP + 20)
  h:SetSize(LIST_W, 18)
  local rule = h:CreateTexture(nil, "ARTWORK")
  rule:SetTexture(FLAT)
  rule:SetHeight(1)
  rule:SetPoint("BOTTOMLEFT")
  rule:SetPoint("BOTTOMRIGHT")
  local a = color("accent")
  rule:SetVertexColor(a[1], a[2], a[3], 0.35)
  h.buttons = {}
  local x = 2
  for _, c in ipairs(COLS) do
    local b = CreateFrame("Button", nil, h)
    b:SetPoint("LEFT", x, 0)
    b:SetSize(c.w, 18)
    b.text = nc:CreateText(b, c.title, "small", "textDim")
    b.text:SetAllPoints()
    b.text:SetJustifyH(c.justify)
    b.col = c
    -- click: sort by it; click again: the other direction
    b:SetScript("OnClick", function()
      local p = P()
      local current = (p.skillupsOnly and not p.skillupSortSet) and "skillup" or (p.sort or "group")
      if current == c.sort then
        p.sortReverse = not p.sortReverse or nil
      else
        p.sort = c.sort
        p.sortReverse = nil
      end
      p.skillupSortSet = p.skillupsOnly or nil
      W:Render()
    end)
    h.buttons[#h.buttons + 1] = b
    x = x + c.w + COL_GAP
  end
  return h
end

-- a live search box (NyteCore's edit box saves on Enter; this filters as you type)
local function buildSearch(f)
  local nc = NC()
  local holder = CreateFrame("Frame", nil, f)
  holder:SetSize(180, 22)
  nc:StyleFrame(holder, { bg = "bgAlt" })
  local e = CreateFrame("EditBox", nil, holder)
  e:SetPoint("TOPLEFT", 1, -1)
  e:SetPoint("BOTTOMRIGHT", -1, 1)
  e:SetAutoFocus(false)
  e:SetTextInsets(6, 6, 0, 0)
  nc:StyleFont(e)
  e.hint = nc:CreateText(holder, "Search name, effect, stat", "small", "textDim")
  e.hint:SetPoint("LEFT", 7, 0)
  e:SetScript("OnTextChanged", function(self)
    local t = self:GetText() or ""
    self.hint:SetShown(t == "")
    if W.searchText ~= t then
      W.searchText = t
      W.offset = 0
      W:Render()
    end
  end)
  e:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  holder.editBox = e
  return holder
end

local function toggleButton(f, label, key, width)
  local b = NC():CreateButton(f, label, function()
    P()[key] = not P()[key]
    if key == "skillupsOnly" then P().skillupSortSet = nil end
    W.offset = 0
    W:Render()
  end, width)
  b.key = key
  return b
end

local function buildDetail(f)
  local nc = NC()
  local d = CreateFrame("Frame", nil, f)
  d:SetPoint("TOPLEFT", DETAIL_X, LIST_TOP + 20)
  d:SetPoint("BOTTOMRIGHT", -PAD, 34)
  nc:StyleFrame(d, { bg = "bgAlt" })
  d.icon = d:CreateTexture(nil, "ARTWORK")
  d.icon:SetSize(32, 32)
  d.icon:SetPoint("TOPLEFT", 8, -8)
  d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- hover the picture: the item's tooltip (an enchant's own, it makes no item)
  d.iconHit = CreateFrame("Frame", nil, d)
  d.iconHit:SetAllPoints(d.icon)
  d.iconHit:EnableMouse(true)
  d.iconHit:SetScript("OnEnter", function(self)
    local row = W.current
    if not row then return end
    local entry = R:Get(W:Profession(), row.id)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if entry and entry.o then
      pcall(GameTooltip.SetItemByID, GameTooltip, entry.o)
    else
      pcall(GameTooltip.SetSpellByID, GameTooltip, row.id)
    end
    GameTooltip:Show()
  end)
  d.iconHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  d.name = nc:CreateText(d, "", "section")
  d.name:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 8, 0)
  d.name:SetPoint("RIGHT", d, "RIGHT", -8, 0)
  d.name:SetWordWrap(true)
  d.group = nc:CreateText(d, "", "small", "textDim")
  d.group:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -2)
  d.desc = nc:CreateText(d, "", "small")
  d.desc:SetPoint("TOPLEFT", 8, -50)
  d.desc:SetPoint("RIGHT", d, "RIGHT", -8, 0)
  d.desc:SetWordWrap(true)
  d.matsHeader = nc:CreateText(d, "Materials", "small", "accent")
  d.mats = nc:CreateText(d, "", "small")
  d.mats:SetJustifyH("LEFT")
  d.mats:SetPoint("RIGHT", d, "RIGHT", -8, 0)
  d.mats:SetWordWrap(true)
  d.cost = nc:CreateText(d, "", "small", "textDim")
  d.cost:SetPoint("RIGHT", d, "RIGHT", -8, 0)
  d.cost:SetJustifyH("LEFT")
  d.cost:SetWordWrap(true)
  d.craft = nc:CreateButton(d, "Craft", function() W.Craft(W.CraftCount()) end, 96)
  d.craft:SetPoint("BOTTOMLEFT", 8, 32)
  -- how many (items only)
  local box = CreateFrame("Frame", nil, d)
  box:SetSize(34, 22)
  box:SetPoint("LEFT", d.craft, "RIGHT", 4, 0)
  nc:StyleFrame(box, { bg = "bg" })
  local e = CreateFrame("EditBox", nil, box)
  e:SetPoint("TOPLEFT", 1, -1)
  e:SetPoint("BOTTOMRIGHT", -1, 1)
  e:SetAutoFocus(false)
  e:SetNumeric(true)
  e:SetMaxLetters(3)
  e:SetJustifyH("CENTER")
  nc:StyleFont(e)
  e:SetText("1")
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box.editBox = e
  d.count = box
  d.craftAll = nc:CreateButton(d, "Craft all", function() W.Craft("all") end, 100)
  d.craftAll:SetPoint("LEFT", box, "RIGHT", 4, 0)
  -- enchants: the item to put it on (drop an item here, right-click clears)
  local t = CreateFrame("Button", nil, d)
  t:SetSize(30, 30)
  t:SetPoint("BOTTOMLEFT", 8, 60)
  nc:StyleFrame(t, { bg = "bg" })
  t.icon = t:CreateTexture(nil, "ARTWORK")
  t.icon:SetPoint("TOPLEFT", 2, -2)
  t.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  t.text = nc:CreateText(d, "", "small", "textDim")
  t.text:SetPoint("LEFT", t, "RIGHT", 6, 0)
  t.text:SetPoint("RIGHT", d, "RIGHT", -8, 0)
  t.text:SetWordWrap(true)
  t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  t:SetScript("OnClick", function(_, button)
    if button == "RightButton" then W.SetTarget(nil) else W.TargetFromCursor() end
  end)
  t:SetScript("OnReceiveDrag", function() W.TargetFromCursor() end)
  t:SetScript("OnEnter", function(self)
    if not W.targetLink then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, W.targetLink)
    GameTooltip:Show()
  end)
  t:SetScript("OnLeave", function() GameTooltip:Hide() end)
  d.target = t
  d.link = nc:CreateButton(d, "Link", function() if W.current then W.LinkRecipe(W.current) end end, 50)
  d.link:SetPoint("BOTTOMLEFT", 8, 8)
  d.fav = nc:CreateButton(d, "Favorite", function() W.ToggleFavorite() end, 70)
  d.fav:SetPoint("LEFT", d.link, "RIGHT", 4, 0)
  d.add = nc:CreateButton(d, "Add to list", function() W.AddToList(IsShiftKeyDown() and 5 or 1) end, 100)
  d.add:SetPoint("LEFT", d.fav, "RIGHT", 4, 0)
  NP.Tip(d.add, "Add to list", "Puts it on your shopping list. Shift-click adds 5.")
  NP.Tip(d.fav, "Favorite", "Favorites can be filtered, and they go in your advertisement.")
  NP.Tip(d.link, "Link", "Puts the recipe link in chat (shift-click a row does the same).")
  NP.Tip(d.count, "How many", "How many Craft makes.")
  d.empty = nc:CreateText(d, "Click a recipe.", nil, "textDim")
  d.empty:SetPoint("CENTER")
  return d
end

-- The skill bar in the title: fills smoothly to your skill, in the
-- profession's color, with a spark at its edge. bar:Set(def, rank, max, bonus)
local SKILL_W, SKILL_H = 130, 15
local function buildSkillBar(parent)
  local nc = NC()
  local b = CreateFrame("StatusBar", nil, parent)
  b:SetSize(SKILL_W, SKILL_H)
  b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  b:SetMinMaxValues(0, 1)
  b:SetValue(0)
  b.at, b.goal = 0, 0
  local edge = b:CreateTexture(nil, "BACKGROUND", nil, -2)
  edge:SetTexture(FLAT)
  edge:SetVertexColor(0, 0, 0, 1)
  edge:SetPoint("TOPLEFT", -1, 1)
  edge:SetPoint("BOTTOMRIGHT", 1, -1)
  b.well = b:CreateTexture(nil, "BACKGROUND", nil, -1)
  b.well:SetTexture(FLAT)
  b.well:SetAllPoints()
  b.spark = b:CreateTexture(nil, "OVERLAY")
  b.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
  b.spark:SetBlendMode("ADD")
  b.spark:SetSize(14, SKILL_H * 2)
  b.label = nc:CreateText(b, "", "small", "text")
  b.label:SetDrawLayer("OVERLAY", 7)
  b.label:SetPoint("CENTER", 0, 0)
  b.label:SetShadowColor(0, 0, 0, 1)
  b.label:SetShadowOffset(1, -1)

  local function place(self)
    self:SetValue(self.at)
    self.spark:ClearAllPoints()
    self.spark:SetPoint("CENTER", self, "LEFT", SKILL_W * self.at, 0)
    self.spark:SetShown(self.at > 0.02 and self.at < 0.98)
  end
  local function fill(self, elapsed)
    self.at = self.at + (self.goal - self.at) * math.min(1, elapsed * 7)
    if math.abs(self.goal - self.at) < 0.002 then
      self.at = self.goal
      self:SetScript("OnUpdate", nil)
    end
    place(self)
  end
  function b:Set(def, rank, max, bonus)
    if not (def and rank and max and max > 0) then
      self.def = nil
      self:Hide()
      return
    end
    -- another profession (or the window just opened): fill up from empty
    if self.def ~= def then
      self.def, self.at = def, 0
      local c = def.barColor or color("accent")
      self:SetStatusBarColor(c[1], c[2], c[3], 1)
      self.well:SetVertexColor(c[1] * 0.18, c[2] * 0.18, c[3] * 0.18, 1)
    end
    self.rank, self.max, self.bonus = rank, max, bonus or 0
    self.goal = math.min(1, rank / max)
    self.label:SetText(string.format("%d%s / %d", rank, self.bonus > 0 and (" (+" .. self.bonus .. ")") or "", max))
    place(self)
    self:Show()
    if self.at ~= self.goal then self:SetScript("OnUpdate", fill) end
  end
  -- a tooltip, but clicks go through so the title bar still drags
  b:EnableMouse(true)
  if b.SetMouseClickEnabled then b:SetMouseClickEnabled(false) end
  b:SetScript("OnEnter", function(self)
    if not self.def then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(self.def.name .. " " .. self.rank .. " / " .. self.max)
    GameTooltip:AddLine(self.rank < self.max and (self.max - self.rank) .. " to go."
      or self.max >= 300 and "As high as it goes." or "Full: see a trainer for the next rank.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Hide()
  return b
end

-- Your professions as small icons, the one showing lit up.
local ICON, ICON_GAP = 20, 4
local function buildIcon(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(ICON, ICON)
  b.edge = b:CreateTexture(nil, "BACKGROUND")
  b.edge:SetTexture(FLAT)
  b.edge:SetPoint("TOPLEFT", -1, 1)
  b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture(FLAT)
  hl:SetVertexColor(1, 1, 1, 0.25)
  hl:SetAllPoints()
  b:SetScript("OnClick", function(self) W:Pick(self.prof) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(NP:Profession(self.prof).name)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

function W:ShowIcons(prof)
  local box = self.frame.prof
  local list = Data.Professions()
  if #list < 2 then list = {} end
  for i, e in ipairs(list) do
    local b = box.icons[i]
    if not b then
      b = buildIcon(box)
      b:SetPoint("LEFT", (i - 1) * (ICON + ICON_GAP), 0)
      box.icons[i] = b
    end
    local on = e[1] == prof
    b.prof = e[1]
    b.icon:SetTexture(NP:Profession(e[1]).icon or 134400)
    b.icon:SetDesaturated(not on)
    b.icon:SetAlpha(on and 1 or 0.7)
    local c = on and color("accentLight") or color("border")
    b.edge:SetVertexColor(c[1], c[2], c[3], 1)
    b:Show()
  end
  for i = #list + 1, #box.icons do box.icons[i]:Hide() end
  box:SetWidth(math.max(1, #list * (ICON + ICON_GAP) - ICON_GAP))
end

-- Show another of your professions (your click opens its window too when one
-- is open).
function W:Pick(id)
  if id == self:Profession() then return end
  P().profession = id
  W.selected = nil
  W.offset = 0
  local open = R:OpenProfession()
  W.picked = NP.Gather.Has(id) and id or nil
  if open and open.id ~= id and not (NP:Profession(id).noRecipes and not R:Scanned(id)) then R:Open(id) end
  W:Render()
end

function W:Build()
  if self.frame then return self.frame end
  local nc = NC()
  local f = nc:CreatePanel(UIParent, "NyteProfBrowserFrame")
  self.frame = f
  f:SetSize(WIDTH, HEIGHT)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:Hide()
  tinsert(UISpecialFrames, "NyteProfBrowserFrame")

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
      NP.Print("undocked from the profession window (turn docking back on in /nyte > Prof).")
    end
    if nc.SaveMoverFromFrame then pcall(nc.SaveMoverFromFrame, nc, W.MOVER) end
  end)
  f.title = nc:CreateText(bar, "Recipes", "title", "accent")
  f.title:SetPoint("LEFT", PAD, -2)
  f.skill = buildSkillBar(bar)
  f.skill:SetPoint("LEFT", f.title, "RIGHT", 10, 0)
  f.close = nc:CreateButton(bar, "X", function() f:Hide() end, 22)
  f.close:SetPoint("TOPRIGHT", -4, -4)
  f.prof = CreateFrame("Frame", nil, bar)
  f.prof:SetSize(1, ICON)
  f.prof.icons = {}
  f.prof:SetPoint("RIGHT", f.close, "LEFT", -8, 0)
  -- gathering professions with recipes of their own: guide <-> recipes
  f.mode = nc:CreateButton(bar, "Recipes", function()
    local prof = W:Profession()
    W.recipesFor[prof] = not W.recipesFor[prof] or nil
    W:Render()
  end, 66)
  f.mode:SetPoint("LEFT", f.skill, "RIGHT", 10, 0)
  f.mode:Hide()
  -- one click posts your ad for this profession (shift: preview it)
  f.ad = nc:CreateButton(bar, "Advertise", function()
    if not NP.Advert then return end
    if IsShiftKeyDown() then NP.Advert:Preview(W:Profession()) else NP.Advert:Send(W:Profession()) end
  end, 76)
  f.ad:SetPoint("RIGHT", f.prof, "LEFT", -8, 0)
  f.adCopy = nc:CreateButton(bar, "Whisper ad", function()
    if NP.Advert then NP.Advert:AskWhisper(W:Profession()) end
  end, 80)
  f.adCopy:SetPoint("RIGHT", f.ad, "LEFT", -4, 0)
  -- shown while this window stands in for Blizzard's
  f.blizz = nc:CreateButton(bar, "Blizzard window", function() NP.Browser:ShowBlizzard() end, 110)
  f.blizz:SetPoint("RIGHT", f.adCopy, "LEFT", -6, 0)
  f.blizz:Hide()
  NP.Tip(f.ad, "Advertise", "Posts your ad (set it in /nyte > Prof) for this profession. Shift-click to preview it only to you.")
  NP.Tip(f.adCopy, "Whisper ad", "Asks for a name (your target's is filled in) and whispers them your ad.")
  NP.Tip(f.blizz, "Blizzard window", "Shows Blizzard's profession window again until you close this profession.")
  f:HookScript("OnHide", W.OnHide)
  f:HookScript("OnUpdate", function(_, elapsed) if W.hidden then W.Watch(elapsed) end end)

  -- toolbar
  f.search = buildSearch(f)
  f.search:SetPoint("TOPLEFT", PAD, -34)
  f.group = nc:CreateDropdown(f, "Slot", function()
    local items = { { "", "All" } }
    local prof = W:Profession()
    for _, g in ipairs(Data.Groups(W.allRows or {}, prof and NP:Profession(prof))) do items[#items + 1] = { g, g } end
    return items
  end, function() return P().group or "" end, function(v)
    P().group = (v ~= "" and v) or nil
    W.offset = 0
    W:Render()
  end, 250)
  f.group:SetPoint("LEFT", f.search, "RIGHT", 10, 0)
  f.makeable = toggleButton(f, "Can make", "makeableOnly", 76)
  f.makeable:SetPoint("LEFT", f.group, "RIGHT", 8, 0)
  f.skillups = toggleButton(f, "Skill-ups", "skillupsOnly", 72)
  f.skillups:SetPoint("LEFT", f.makeable, "RIGHT", 4, 0)
  f.favs = toggleButton(f, "Favorites", "favoritesOnly", 72)
  f.favs:SetPoint("LEFT", f.skillups, "RIGHT", 4, 0)

  f.header = buildHeader(f)
  local list = CreateFrame("Frame", nil, f)
  list:SetPoint("TOPLEFT", PAD, LIST_TOP)
  list:SetSize(LIST_W, ROW_H * NUM_ROWS)
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, d) W:ScrollBy(d) end)
  f.list = list
  for i = 1, NUM_ROWS do self.rows[i] = buildRow(list, i) end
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
  f.empty = nc:CreateText(list, "", nil, "textDim")
  f.empty:SetPoint("CENTER", 0, 20)
  f.empty:SetWidth(LIST_W - 40)
  f.empty:SetJustifyH("CENTER")

  f.detail = buildDetail(f)
  f.footer = nc:CreateText(f, "", "small", "textDim")
  f.footer:SetPoint("BOTTOMLEFT", PAD, 10)
  -- professions with a salvage market (Enchanting: disenchant deals) get a
  -- button for that window here
  f.salvage = nc:CreateButton(f, "Deals", function()
    if NP.Market then NP.Market:Toggle() end
  end, 130)
  f.salvage:SetHeight(20)
  f.salvage:SetPoint("BOTTOMRIGHT", -PAD, 6)
  f.salvage:Hide()
  NP.Tip(f.salvage, "Deals", "Auction House items worth more as materials than their price (/prof de).")

  f:SetScript("OnShow", function() W:Render() end)
  nc:RegisterMover(f, W.MOVER, { "CENTER", 0, 40 }, "Nyte Prof: Recipes", NP.db)
  return f
end

---------------------------------------------------------------------------
-- Filling
---------------------------------------------------------------------------
local function diffColor(row)
  local d = row.diff and Data.DIFFICULTY[row.diff]
  if d then return d.color[1], d.color[2], d.color[3] end
  return 1, 1, 1
end

function W:ShowRows()
  local f = self.frame
  for i, r in ipairs(self.rows) do
    local d = self.list[self.offset + i]
    r.data = d
    if d then
      r.icon:SetTexture(d.icon or 134400)
      r.cells.name:SetText(d.name)
      r.cells.name:SetTextColor(diffColor(d))
      r.cells.group:SetText(d.group or "")
      local dim = color("textDim")
      r.cells.group:SetTextColor(dim[1], dim[2], dim[3], 1)
      r.cells.make:SetText(d.makeable and d.makeable > 0 and tostring(d.makeable) or "")
      local ok = color("ok")
      r.cells.make:SetTextColor(ok[1], ok[2], ok[3], 1)
      r.cells.cost:SetText(d.cost and NP.ShortMoney(d.cost) or "")
      r.cells.profit:SetText(d.profit and NP.ShortMoney(d.profit, true) or "")
      local pc = color(d.profit and (d.profit >= 0 and "ok" or "danger") or "textDim")
      r.cells.profit:SetTextColor(pc[1], pc[2], pc[3], 1)
      r.sel:SetShown(d.id == self.selected)
      r:Show()
    else
      r:Hide()
    end
  end
  local total = #self.list
  if total <= NUM_ROWS then
    f.thumb:Hide()
  else
    local h = ROW_H * NUM_ROWS
    local th = math.max(16, h * NUM_ROWS / total)
    f.thumb:ClearAllPoints()
    f.thumb:SetPoint("TOPLEFT", f.track, "TOPLEFT", 0, -(h - th) * (self.offset / (total - NUM_ROWS)))
    f.thumb:SetHeight(th)
    f.thumb:Show()
  end
end

function W:ScrollBy(delta)
  local step = IsShiftKeyDown() and NUM_ROWS or 3
  self.offset = math.min(math.max(0, #self.list - NUM_ROWS), math.max(0, self.offset - delta * step))
  self:ShowRows()
end

-- the footer says which way the list is sorted (click a header again to flip it)
W.SORT_WORDS = {
  name = { "A to Z", "Z to A" }, group = { "by slot, A to Z", "by slot, Z to A" },
  cost = { "cheapest first", "most expensive first" }, profit = { "most profit first", "least profit first" },
  makeable = { "most you can make first", "fewest you can make first" },
  skillup = { "cheapest skill-up first", "priciest skill-up first" },
  difficulty = { "orange first", "grey first" },
}

function W:UpdateHeader()
  local sort = P().sort or "group"
  for _, b in ipairs(self.frame.header.buttons) do
    local on = b.col.sort == sort
    local title = b.col.title
    if b.col.key == "group" then
      local prof = W:Profession()
      local def = prof and NP:Profession(prof)
      title = def and def.browse and def.browse.groupLabel or "Group"
    end
    b.text:SetText(title .. (on and (P().sortReverse and " ^" or " v") or ""))
    local c = on and color("accent") or color("textDim")
    b.text:SetTextColor(c[1], c[2], c[3], 1)
  end
end

function W:Render()
  local f = self.frame
  if not (f and f:IsShown()) then return end
  local p = P()
  local prof = self:Profession()
  local def = prof and NP:Profession(prof)
  for _, b in ipairs({ f.makeable, f.skillups, f.favs }) do
    b.nyteSelected = p[b.key] and true or false
    b:NyteRefresh()
  end
  self:ShowIcons(prof)
  -- the gathering guide takes the place of the recipe list
  local guide = self:InGuide(prof)
  for _, part in ipairs({ f.search, f.group, f.makeable, f.skillups, f.favs, f.header, f.list, f.track, f.grab,
    f.detail, f.footer, f.ad, f.adCopy }) do part:SetShown(not guide) end
  f.mode:SetShown(prof ~= nil and NP.Gather.Has(prof) and R:Scanned(prof) ~= nil)
  f.mode:SetLabel(guide and "Recipes" or "Guide")
  if guide then
    f.thumb:Hide()
    f.salvage:Hide()
    f.blizz:SetShown(W.hidden ~= nil)
    f.title:SetText(def.name)
    NP.GatherWindow:Build(f, -28)
    f.skill:Set(def, NP.GatherWindow:Render(def))
    return
  end
  NP.GatherWindow:Hide()
  f.group:Refresh()
  f.group.label:SetText(def and def.browse and def.browse.groupLabel or "Group")
  if not prof then
    self.allRows, self.list = {}, {}
    f.title:SetText("Recipes")
    f.skill:Set(nil)
    f.empty:SetText("No recipes read yet.\nOpen a profession window once and Nyte Prof saves its recipes.")
    f.empty:Show()
    f.footer:SetText("")
    self:UpdateHeader()
    self:ShowRows()
    self:ShowDetail()
    return
  end
  local saved = NP.db.char.recipes[prof]
  f.title:SetText(def.name)
  local salv = def.salvage and NP:ModuleEnabled("market")
  f.salvage:SetShown(salv and true or false)
  if salv then f.salvage:SetLabel((def.salvage.label or "Salvage") .. " deals") end
  -- skill: live while the profession is open, else from the last read
  local skill, maxSkill = saved.skill, saved.maxSkill
  local open, info = R:OpenProfession()
  if open and open.id == prof and type(info) == "table" then
    if type(info.skillLevel) == "number" and not (issecretvalue and issecretvalue(info.skillLevel)) then skill = info.skillLevel end
    if type(info.maxSkillLevel) == "number" and not (issecretvalue and issecretvalue(info.maxSkillLevel)) then maxSkill = info.maxSkillLevel end
  end
  f.skill:Set(def, skill, maxSkill)
  f.blizz:SetShown(W.hidden ~= nil)

  local rows = Data.Rows(prof)
  for _, r in ipairs(rows) do Data.Enrich(r) end
  self.allRows = rows
  local list = Data.Filter(rows, {
    text = self.searchText, group = p.group, makeable = p.makeableOnly,
    favorites = p.favoritesOnly and favorites(prof) or nil,
  })
  if p.skillupsOnly then
    local out = {}
    for _, r in ipairs(list) do if r.diff and r.diff <= 1 then out[#out + 1] = r end end
    list = out
  end
  -- with Skill-ups on, the cheapest point comes first unless a header was clicked
  Data.Sort(list, p.skillupsOnly and not p.skillupSortSet and "skillup" or (p.sort or "group"), p.sortReverse)
  self.list = list
  self.offset = math.min(self.offset, math.max(0, #list - NUM_ROWS))
  f.empty:SetText(#list == 0 and "Nothing matches. Clear the search or filters." or "")
  f.empty:SetShown(#list == 0)
  local sortKey = p.skillupsOnly and not p.skillupSortSet and "skillup" or (p.sort or "group")
  local words = W.SORT_WORDS[sortKey]
  f.footer:SetText(string.format("%d recipes, %d shown%s  |  read %s ago%s", #rows, #list,
    words and (", " .. words[p.sortReverse and 2 or 1]) or "",
    NP.Ago(time() - (saved.at or time())), R:IsOpen(prof) and "" or "  |  open the profession window to craft or refresh"))
  self:UpdateHeader()
  self:ShowRows()
  self:ShowDetail()
end

function W:ShowDetail()
  local d = self.frame.detail
  local row
  for _, r in ipairs(self.allRows or {}) do if r.id == self.selected then row = r break end end
  self.current = row
  local parts = { d.icon, d.iconHit, d.name, d.group, d.desc, d.matsHeader, d.mats, d.cost, d.craft, d.craftAll, d.link, d.fav, d.add }
  for _, w in ipairs(parts) do w:SetShown(row ~= nil) end
  d.empty:SetShown(row == nil)
  d.count:Hide()
  d.target:Hide()
  d.target.text:Hide()
  if not row then return end
  d.icon:SetTexture(row.icon or 134400)
  d.name:SetText(row.name)
  d.name:SetTextColor(diffColor(row))
  local label = row.group or ""
  if row.detail then label = label .. "  |  " .. row.detail end
  d.group:SetText(label)
  d.desc:SetText(row.desc or "")
  d.matsHeader:ClearAllPoints()
  if row.desc then
    d.matsHeader:SetPoint("TOPLEFT", d.desc, "BOTTOMLEFT", 0, -10)
  else
    d.matsHeader:SetPoint("TOPLEFT", 8, -54)
  end
  d.mats:ClearAllPoints()
  d.mats:SetPoint("TOPLEFT", d.matsHeader, "BOTTOMLEFT", 0, -4)
  local lines = {}
  local ok, bad = "|cff9be070", "|cffff6060"
  for _, m in ipairs(row.mats or {}) do
    lines[#lines + 1] = string.format("%s%d/%d|r  %s%s", m.have >= m.need and ok or bad, m.have, m.need, m.name,
      m.price and ("  |cff888888" .. NP.Money(m.price * m.need) .. (m.src == "vendor" and " (vendor)" or "") .. "|r") or "")
  end
  if #lines == 0 then lines[1] = "|cff888888None listed.|r" end
  d.mats:SetText(table.concat(lines, "\n"))
  d.cost:ClearAllPoints()
  d.cost:SetPoint("TOPLEFT", d.mats, "BOTTOMLEFT", 0, -6)
  local costLines = {}
  if row.cost then
    costLines[#costLines + 1] = "Cost to make: " .. NP.Money(row.cost) .. (row.costPartial and " + unpriced" or "")
  end
  if row.perPoint then
    costLines[#costLines + 1] = "Skill-up: about " .. NP.Money(row.perPoint) .. " a point"
  end
  if (row.makeable or 0) > 0 then costLines[#costLines + 1] = "You can make " .. row.makeable .. "." end
  if row.value then
    costLines[#costLines + 1] = "Sells for: " .. NP.Money(row.value) .. " after the AH cut"
      .. ((row.n or 1) ~= 1 and string.format(" (%.1f made)", row.n) or "")
    if row.profit then
      costLines[#costLines + 1] = "Profit: " .. NP.Money(row.profit, true)
        .. (row.margin and string.format(" (%d%%)", math.floor(row.margin + 0.5)) or "")
    end
  elseif row.o then
    costLines[#costLines + 1] = "No recent AH price for what it makes."
  end
  local prof = self:Profession()
  local def = prof and NP:Profession(prof)
  local isOpen = R:IsOpen(prof)
  if isOpen then
    for _, line in ipairs(W.LiveLines(row.id)) do costLines[#costLines + 1] = line end
  end
  d.cost:SetText(table.concat(costLines, "\n"))
  local enchant = W.IsEnchant(row, def)
  d.count:SetShown(isOpen and row.o ~= nil and not enchant)
  d.target:ClearAllPoints()
  d.target:SetPoint("TOPLEFT", d.cost, "BOTTOMLEFT", 0, -8)
  d.target:SetShown(isOpen and enchant)
  d.target.text:SetShown(isOpen and enchant)
  if isOpen and enchant then W.ShowTarget() end
  local verb = (def and def.service and def.service.verb) or "Craft"
  if R:IsOpen(prof) then
    d.craft:SetLabel(verb)
  else
    d.craft:SetLabel("Open " .. (def and def.name or "profession"))
  end
  -- several at once only for recipes that make an item (enchants target one)
  local many = row.o and R:IsOpen(prof) and (row.makeable or 0) > 1
  d.craftAll:SetShown(many and true or false)
  if many then d.craftAll:SetLabel(verb .. " all (" .. row.makeable .. ")") end
  d.fav:SetLabel(favorites(prof)[row.id] and "Unfavorite" or "Favorite")
  local onList = 0
  for _, e in ipairs(NP.Plan and NP.Plan.List() or {}) do
    if e.prof == prof and e.id == row.id then onList = e.count end
  end
  d.add:SetShown(NP:ModuleEnabled("plan"))
  d.add:SetLabel(onList > 0 and ("On list: " .. onList .. " +") or "Add to list")
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
-- Craft / enchant from the Browser (plain C_TradeSkillUI call inside your
-- click; enchants then put up the targeting cursor for you to pick the item).
-- count: 1 or "all" (as many as your materials make).
function W.Craft(count)
  local row = W.current
  local prof = W:Profession()
  if not (row and prof) then return end
  if not R:IsOpen(prof) then
    R:Open(prof)
    return
  end
  local def = NP:Profession(prof)
  local ts = C_TradeSkillUI
  if W.IsEnchant(row, def) then return W.Enchant(row) end
  local n = 1
  if count == "all" and row.o then n = math.max(1, row.makeable or 1)
  elseif type(count) == "number" and row.o then n = math.max(1, math.floor(count)) end
  local okCall, result = false, nil
  if ts and ts.CraftRecipe then okCall, result = pcall(ts.CraftRecipe, row.id, n) end
  Log:Add("browserCraft", { recipe = row.id, count = n, ok = okCall, result = result,
    targeting = SpellIsTargeting and SpellIsTargeting() or false })
  if not okCall then NP.Print("couldn't start " .. row.name .. ".") end
end

-- The number in the count box (1 when empty).
function W.CraftCount()
  local box = W.frame and W.frame.detail.count
  local n = box and box:IsShown() and tonumber(box.editBox:GetText() or "") or 1
  return (n and n >= 1) and n or 1
end

-- Enchant recipes go on an item instead of making one.
function W.IsEnchant(row, def)
  if not row then return false end
  local entry = R:Get(def and def.id or W:Profession(), row.id)
  if entry and entry.enchant then return true end
  return row.o == nil and def ~= nil and def.service ~= nil and def.service.kind == "tradeSlot"
end

-- The item to enchant: picked up on the cursor, then dropped on the slot.
function W.TargetFromCursor()
  if not (CursorHasItem and CursorHasItem()) then
    if not W.target then NP.Print("pick up the item to enchant (from your bags or character window), then click the slot.") end
    return
  end
  local loc = C_Cursor and C_Cursor.GetCursorItem and C_Cursor.GetCursorItem()
  ClearCursor()
  W.SetTarget(loc)
end

function W.SetTarget(loc)
  W.target, W.targetLink = nil, nil
  if loc and C_Item and C_Item.DoesItemExist and C_Item.DoesItemExist(loc) then
    W.target = loc
    W.targetLink = C_Item.GetItemLink and C_Item.GetItemLink(loc)
  end
  W:ShowDetail()
end

function W.ShowTarget()
  local t = W.frame.detail.target
  if W.target and not (C_Item.DoesItemExist and C_Item.DoesItemExist(W.target)) then W.target, W.targetLink = nil, nil end
  if W.target then
    t.icon:SetTexture(C_Item.GetItemIcon and C_Item.GetItemIcon(W.target) or 134400)
    t.icon:Show()
    t.text:SetText((W.targetLink or "?") .. "\n|cff888888Right-click to clear.|r")
  else
    t.icon:Hide()
    t.text:SetText("Item to enchant: drop it here.\n|cff888888Or click Enchant, then the item.|r")
  end
end

function W.Enchant(row)
  local ts = C_TradeSkillUI
  local entry = { recipe = row.id, enchant = true, target = W.targetLink }
  if W.target and ts and ts.CraftEnchant and C_Item.DoesItemExist(W.target) then
    entry.ok, entry.result = pcall(ts.CraftEnchant, row.id, 1, nil, W.target)
    entry.how = "CraftEnchant"
  elseif ts and ts.CraftRecipe then
    entry.ok, entry.result = pcall(ts.CraftRecipe, row.id, 1)
    entry.how = "CraftRecipe"
    entry.targeting = SpellIsTargeting and SpellIsTargeting() or false
    if entry.ok and not entry.targeting then
      NP.Print("drop the item to enchant on the slot above the Enchant button, then click Enchant again.")
    end
  end
  Log:Add("browserCraft", entry)
  if entry.ok == false then NP.Print("couldn't start " .. row.name .. ".") end
end

-- Lines only the open profession can answer: requirements (anvil, rod...)
-- and cooldowns.
function W.LiveLines(id)
  local ts = C_TradeSkillUI
  local out = {}
  if not ts then return out end
  if ts.GetRecipeRequirements then
    local okCall, reqs = pcall(ts.GetRecipeRequirements, id)
    if okCall and type(reqs) == "table" then
      local parts = {}
      for _, r in ipairs(reqs) do
        if type(r) == "table" and type(r.name) == "string" and not (issecretvalue and issecretvalue(r.name)) then
          parts[#parts + 1] = (r.met == false and "|cffff6060" or "|cff9be070") .. r.name .. "|r"
        end
      end
      if #parts > 0 then out[#out + 1] = "Requires: " .. table.concat(parts, ", ") end
    end
  end
  if ts.GetRecipeCooldown then
    local okCall, cd = pcall(ts.GetRecipeCooldown, id)
    if okCall and type(cd) == "number" and not (issecretvalue and issecretvalue(cd)) and cd > 0 then
      out[#out + 1] = "|cffff6060Cooldown: " .. NP.Ago(cd) .. " left|r"
    end
  end
  return out
end

-- n more of the selected recipe on the shopping list (shift-click: 5)
function W.AddToList(n)
  local row, prof = W.current, W:Profession()
  if not (row and prof and NP.Plan) then return end
  if NP.Plan:Add(prof, row.id, n) and NP.PlanWindow then NP.PlanWindow:Show() end
end

function W.ToggleFavorite()
  local row, prof = W.current, W:Profession()
  if not (row and prof) then return end
  local fav = favorites(prof)
  fav[row.id] = (not fav[row.id]) or nil
  W:Render()
end

-- A chat link for a recipe: the game's own when it gives one, else built
-- from the profession's link type.
function W.RecipeLink(row)
  local ts = C_TradeSkillUI
  if ts and ts.GetRecipeLink then
    local okCall, link = pcall(ts.GetRecipeLink, row.id)
    if okCall and type(link) == "string" and link ~= "" then return link end
  end
  local def = NP:Profession(W:Profession())
  local ltype = def and def.linkTypes and def.linkTypes[1] or "spell"
  return string.format("|cffffd000|H%s:%d|h[%s]|h|r", ltype, row.id, row.name)
end

function W.LinkRecipe(row)
  local link = W.RecipeLink(row)
  if ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return end
  if ChatFrameUtil and ChatFrameUtil.InsertLink and pcall(ChatFrameUtil.InsertLink, link) then return end
  NP.Print(link)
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

-- Blizzard's profession window on this client (whichever exists and is shown)
function W.ProfessionFrame()
  for _, name in ipairs({ "ProfessionsFrame", "TradeSkillFrame" }) do
    local fr = _G[name]
    if fr and fr.IsShown and fr:IsShown() then return fr, name end
  end
end

---------------------------------------------------------------------------
-- Replacing Blizzard's window
---------------------------------------------------------------------------
-- Invisible and parked off-screen, but still shown (the profession stays
-- open). Its size is never touched: Blizzard lays its borders out while it's
-- hidden, and at a tiny scale they come back stretched across the screen.
local PARK_X = -3000

function W:TakeOver(pf)
  if not pf or self.hidden == pf then return end
  if InCombatLockdown and InCombatLockdown() and pf.IsProtected and pf:IsProtected() then return end
  self.hidden = pf
  local points = {}
  for i = 1, (pf.GetNumPoints and pf:GetNumPoints() or 0) do points[i] = { n = 5, pf:GetPoint(i) } end
  pf.nyteSaved = { alpha = pf:GetAlpha(), points = points,
    clamped = pf.IsClampedToScreen and pf:IsClampedToScreen() and true or false }
  W.Park(pf)
  if not pf.nyteHooked and pf.HookScript then
    pf.nyteHooked = true
    -- Blizzard re-shows it and its panel layout puts it back in place: note
    -- where it wanted it, and park it again, while we're in charge
    pf:HookScript("OnShow", function(self) if W.hidden == self then W.Park(self) end end)
    if hooksecurefunc then
      hooksecurefunc(pf, "SetPoint", function(self, ...)
        if W.hidden ~= self or W.parking then return end
        self.nyteSaved.points = { { n = select("#", ...), ... } }
        W.Park(self)
      end)
    end
  end
  self.frame.blizz:Show()
  Log:Add("takeOver", { name = pf.GetName and pf:GetName(), scale = pf:GetScale(), points = #points })
  C_Timer.After(1, function()
    if W.hidden == pf then
      Log:Add("takeOverCheck", { scale = pf:GetScale(), alpha = pf:GetAlpha(), right = pf.GetRight and pf:GetRight() or nil,
        over = pf.IsMouseOver and pf:IsMouseOver() or nil })
    end
  end)
end

function W.Park(pf)
  if InCombatLockdown and InCombatLockdown() and pf.IsProtected and pf:IsProtected() then return end
  W.parking = true
  pf:SetAlpha(0)
  if pf.SetClampedToScreen then pf:SetClampedToScreen(false) end
  pf:ClearAllPoints()
  pf:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", PARK_X, 0)
  W.parking = false
end

-- Belt and braces: twice a second while in charge, park it again if
-- anything brought it back.
function W.Watch(elapsed)
  W.watchT = (W.watchT or 0) + (elapsed or 0)
  if W.watchT < 0.5 then return end
  W.watchT = 0
  local pf = W.hidden
  if not pf then return end
  local right = pf.GetRight and pf:GetRight()
  if (pf:GetAlpha() or 0) > 0 or (type(right) == "number" and right > 0) then
    if not W.loggedReturn then
      W.loggedReturn = true
      Log:Add("takeOverReturned", { alpha = pf:GetAlpha(), right = right })
    end
    W.Park(pf)
  end
end

function W:GiveBack()
  local pf = self.hidden
  if not pf then return end
  self.hidden = nil
  local saved = pf.nyteSaved or {}
  pf.nyteSaved = nil
  pf:ClearAllPoints()
  for _, p in ipairs(saved.points or {}) do pf:SetPoint(unpack(p, 1, p.n)) end
  if not (saved.points and saved.points[1]) then pf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116) end
  if pf.SetClampedToScreen then pf:SetClampedToScreen(saved.clamped and true or false) end
  pf:SetAlpha((saved.alpha or 0) > 0 and saved.alpha or 1)
  if self.frame then self.frame.blizz:Hide() end
end

-- Closing the window while it stands in for Blizzard's ends the profession.
function W.OnHide()
  W.frame.skill.def = nil -- fills up again next time
  W.picked = nil
  NP.GatherWindow:Hide()
  if W.hidden and not W.closingWithProfession then
    -- keep it first: closing the profession fires TRADE_SKILL_CLOSE right
    -- away, and that already gives Blizzard's window back
    local pf = W.hidden
    local ts = C_TradeSkillUI
    if ts and ts.CloseTradeSkill then pcall(ts.CloseTradeSkill) end
    W:GiveBack()
    if pf and pf:IsShown() and HideUIPanel then pcall(HideUIPanel, pf) end
  end
end

function W:Dock()
  local f = self:Build()
  local pf = W.ProfessionFrame()
  if not pf then return false end
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", pf, "TOPRIGHT", 4, 0)
  f.docked = true
  return true
end

function W:Undock()
  local f = self.frame
  if not (f and f.docked) then return end
  f.docked = false
  NC():ApplyMover(W.MOVER)
end
