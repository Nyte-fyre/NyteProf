-- Modules/Farm/HuntWindow.lua: a small window for the pattern hunt: the
-- item, kills (and corpses looted), how many since the last drop, and how
-- many each drop took. Buttons: Only this mob (from your target), Reset,
-- Stop.
local _, NP = ...
local Hunt = NP.Hunt
local W = {}
NP.HuntWindow = W

W.MOVER = "nyteprof:hunt"
local PAD, WIDTH, HEIGHT = 10, 290, 150

local function NC() return NP.NC end

function W:Build()
  if self.frame then return self.frame end
  local nc = NC()
  local f = nc:CreatePanel(UIParent, "NyteProfHuntFrame")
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

  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(22, 22)
  f.icon:SetPoint("TOPLEFT", PAD, -8)
  f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.title = nc:CreateText(f, "", "section", "accent")
  f.title:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
  f.title:SetPoint("RIGHT", f, "RIGHT", -32, 0)
  f.title:SetJustifyH("LEFT")
  f.title:SetWordWrap(false)
  f.close = nc:CreateButton(f, "X", function() f:Hide() end, 22)
  f.close:SetPoint("TOPRIGHT", -4, -4)
  f.count = nc:CreateText(f, "", "section")
  f.count:SetPoint("TOPLEFT", PAD, -38)
  f.since = nc:CreateText(f, "", nil, "ok")
  f.since:SetPoint("TOPRIGHT", -PAD, -40)
  f.since:SetJustifyH("RIGHT")
  f.info = nc:CreateText(f, "", "small", "textDim")
  f.info:SetPoint("TOPLEFT", PAD, -60)
  f.info:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
  f.info:SetJustifyH("LEFT")
  f.info:SetWordWrap(true)

  f.mob = nc:CreateButton(f, "Only this mob", function()
    local h = Hunt:Current()
    if h and h.mob then
      h.mob = nil
      W:Render()
    elseif not Hunt:SetMobFromTarget() then
      NP.Print("target the mob first.")
    end
  end, 110)
  f.mob:SetPoint("BOTTOMLEFT", PAD, 10)
  f.reset = nc:CreateButton(f, "Reset", function()
    if f.reset.armed then
      f.reset.armed = false
      f.reset:SetLabel("Reset")
      Hunt:Reset()
    else
      f.reset.armed = true
      f.reset:SetLabel("Sure?")
      C_Timer.After(3, function() f.reset.armed = false f.reset:SetLabel("Reset") end)
    end
  end, 64)
  f.reset:SetPoint("LEFT", f.mob, "RIGHT", 4, 0)
  f.stop = nc:CreateButton(f, "Stop", function() Hunt:Stop() f:Hide() end, 60)
  f.stop:SetPoint("LEFT", f.reset, "RIGHT", 4, 0)

  f:SetScript("OnShow", function() W:Render() end)
  nc:RegisterMover(f, W.MOVER, { "RIGHT", -60, -120 }, "Nyte Prof: Pattern hunt", NP.db)
  return f
end

function W:Render()
  local f = self.frame
  if not (f and f:IsShown()) then return end
  local h, id = Hunt:Current()
  if not h then
    f.title:SetText("Pattern hunt")
    f.icon:SetTexture(134400)
    f.count:SetText("")
    f.since:SetText("")
    f.info:SetText("Type /prof hunt and shift-click the item you're farming for (a pattern, plans, a recipe).")
    return
  end
  f.icon:SetTexture(NP.GetItemIcon and NP.GetItemIcon(id) or 134400)
  f.title:SetText(h.name)
  local main, since, unit = Hunt.Main(h)
  f.count:SetText(main .. (unit == "kills" and " kills" or " looted"))
  f.since:SetText(#h.drops > 0 and (since .. " since the last drop") or "")
  local lines = {}
  if unit == "kills" then
    lines[#lines + 1] = (h.looted or 0) .. " corpses looted."
  end
  if #h.drops == 0 then
    lines[#lines + 1] = "No drop yet."
  else
    local each, sum = {}, 0
    for i = math.max(1, #h.drops - 4), #h.drops do
      local d = h.drops[i]
      local n = unit == "kills" and d.kills or d.looted
      each[#each + 1] = tostring(n)
    end
    for _, d in ipairs(h.drops) do sum = sum + (unit == "kills" and d.kills or d.looted) end
    lines[#lines + 1] = string.format("%d %s: after %s. About %d each.", #h.drops, #h.drops == 1 and "drop" or "drops",
      table.concat(each, ", "), math.floor(sum / #h.drops + 0.5))
  end
  if h.mob then lines[#lines + 1] = "Only " .. h.mob.name .. " counts." end
  f.info:SetText(table.concat(lines, "\n"))
  f.mob:SetLabel(h.mob and "Any mob" or "Only this mob")
end

function W:Show() self:Build():Show() end
function W:Hide() if self.frame then self.frame:Hide() end end
function W:Toggle()
  local f = self:Build()
  if f:IsShown() then f:Hide() else f:Show() end
end
