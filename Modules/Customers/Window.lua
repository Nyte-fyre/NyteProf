-- Modules/Customers/Window.lua: the customer queue and the one-click
-- action button (enchant their item / craft / put it in the trade).
--
-- The cast button is a SecureActionButtonTemplate. When everything is ready
-- (trading with the customer, their item in the service slot, materials in
-- your bags, the profession window open), YOUR click on it:
--   1. PreClick (plain Lua, inside your click): C_TradeSkillUI.CraftRecipe
--      starts the recipe, which puts the spell-targeting cursor up;
--   2. the secure macro "/click TradeRecipientItem7ItemButton" puts that
--      cursor on the customer's "will not be traded" slot.
-- One real click per enchant, nothing automated. Attributes only change out
-- of combat (NyteCore:AfterCombat).
--
-- Craft service (every other profession): the same button, no macro. Its
-- PreClick crafts the item (C_TradeSkillUI.CraftRecipe), and once it's in
-- your bags and they're trading, the next click puts it in the trade.
local _, NP = ...
local Q, R, Log = NP.CustomersQueue, NP.Recipes, NP.Log
local W = { entries = {} }
NP.CustomersWindow = W

local FLAT = "Interface\\Buttons\\WHITE8X8"
W.MOVER = "nyteprof:customers"
local WIDTH, ENTRY_H, MAX_ENTRIES = 380, 60, 6
local PAD = 10
local LIST_TOP = -34
local FOOTER_H = 70

local STATE_TEXT = {
  waiting = "Waiting", trading = "Trading", enchanted = "Enchanted", placed = "In trade", done = "Done",
}

local function NC() return NP.NC end
local function color(name) return NP.NC.style.colors[name] end
local function hex(c) return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end

---------------------------------------------------------------------------
-- Entries
---------------------------------------------------------------------------
local function buildEntry(f, i)
  local nc = NC()
  local e = CreateFrame("Frame", nil, f)
  e:SetPoint("TOPLEFT", PAD, LIST_TOP - (i - 1) * ENTRY_H)
  e:SetPoint("TOPRIGHT", -PAD, LIST_TOP - (i - 1) * ENTRY_H)
  e:SetHeight(ENTRY_H - 4)
  nc:StyleFrame(e, { bg = "bgAlt" })
  e.title = nc:CreateText(e, "")
  e.title:SetPoint("TOPLEFT", 6, -5)
  e.title:SetPoint("RIGHT", e, "RIGHT", -80, 0)
  e.title:SetWordWrap(false)
  e.state = nc:CreateText(e, "", "small", "textDim")
  e.state:SetPoint("TOPRIGHT", -6, -6)
  e.state:SetJustifyH("RIGHT")
  e.mats = nc:CreateText(e, "", "small")
  e.mats:SetPoint("TOPLEFT", 6, -21)
  e.mats:SetPoint("RIGHT", e, "RIGHT", -6, 0)
  e.mats:SetWordWrap(false)
  e.mode = nc:CreateButton(e, "I supply", function() W.ToggleMode(e.req) end, 110)
  e.mode:SetHeight(18)
  e.mode:SetPoint("BOTTOMLEFT", 4, 4)
  e.invite = nc:CreateButton(e, "Invite", function()
    if e.req then Q:Invite(e.req, true) W:Refresh() end
  end, 56)
  e.invite:SetHeight(18)
  e.invite:SetPoint("LEFT", e.mode, "RIGHT", 4, 0)
  e.remove = nc:CreateButton(e, "X", function()
    if e.req then Q:Remove(e.req) W:Refresh() end
  end, 20)
  e.remove:SetHeight(18)
  e.remove:SetPoint("BOTTOMRIGHT", -4, 4)
  e.note = nc:CreateText(e, "", "small", "warning")
  e.note:SetPoint("LEFT", e.invite, "RIGHT", 6, 0)
  e.note:SetPoint("RIGHT", e.remove, "LEFT", -4, 0)
  e.note:SetWordWrap(false)
  e:EnableMouse(true)
  e:SetScript("OnEnter", function(self) W.ShowEntryTooltip(self) end)
  e:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return e
end

local function matsText(req)
  local m = Q:Mats(req)
  if not m then
    local def = NP:Profession(req.prof)
    return hex(color("textDim")) .. "Materials unknown: open " .. (def and def.name or "the profession") .. " once.|r", nil
  end
  local ok, bad, dim = hex(color("ok")), hex(color("danger")), hex(color("textDim"))
  local parts = {}
  for _, x in ipairs(m.list) do
    local c = x.have >= x.need and ok or bad
    local t = ""
    if req.mode == "them" and x.trade > 0 then t = dim .. " +" .. x.trade .. " in trade|r" end
    parts[#parts + 1] = string.format("%s%s %d/%d|r%s", c, x.name, x.have, x.need, t)
  end
  if #parts == 0 then parts[1] = dim .. "No materials.|r" end
  local cost = ""
  if req.mode == "me" and m.cost > 0 then cost = dim .. "  ~" .. NP.Money(m.cost) .. (m.costPartial and "+" or "") .. "|r" end
  return table.concat(parts, ", ") .. cost, m
end

local function stateText(req)
  if req.state == "waiting" then
    if req.crafted then return "Made" end
    if req.grouped then return "In group" end
    if req.invited then return "Invited" end
  end
  return STATE_TEXT[req.state] or req.state
end

local function fillEntry(e, req)
  e.req = req
  local trading = Q.trade and Q.trade.req == req
  local a = color("accent")
  e.title:SetText(req.short .. "  " .. hex(a) .. req.recipeName .. "|r")
  e.state:SetText(stateText(req))
  local sc = trading and color("ok") or (req.state == "done" and color("ok")) or color("textDim")
  e.state:SetTextColor(sc[1], sc[2], sc[3], 1)
  e.mats:SetText((matsText(req)))
  e.mode:SetLabel(req.mode == "them" and "They supply" or "I supply")
  e.invite:SetShown(not req.grouped and req.state ~= "done")
  e.note:SetText(req.note or "")
  NC():SetBorderColor(e, trading and "accent" or "border")
  e:Show()
end

function W.ToggleMode(req)
  if not req then return end
  Q:SetMode(req, req.mode == "them" and "me" or "them")
  W:Refresh()
end

function W.ShowEntryTooltip(e)
  local req = e.req
  if not req then return end
  local tip = GameTooltip
  tip:SetOwner(e, "ANCHOR_LEFT")
  tip:AddLine(req.short .. ": " .. req.recipeName)
  local dim = color("textDim")
  tip:AddDoubleLine("Asked in", req.channel or "?", dim[1], dim[2], dim[3], 1, 1, 1)
  tip:AddDoubleLine("Asked", NP.Ago(GetTime() - req.at) .. " ago", dim[1], dim[2], dim[3], 1, 1, 1)
  local m = Q:Mats(req)
  if m then
    for _, x in ipairs(m.list) do
      tip:AddDoubleLine(x.name, string.format("%d / %d%s", x.have, x.need, x.trade > 0 and (" (+" .. x.trade .. " in trade)") or ""),
        1, 1, 1, x.have >= x.need and 0.6 or 1, x.have >= x.need and 0.9 or 0.3, 0.3)
    end
    if m.cost > 0 then tip:AddDoubleLine("Materials cost", NP.Money(m.cost) .. (m.costPartial and " +" or ""), dim[1], dim[2], dim[3], 1, 1, 1) end
  end
  tip:AddLine("I supply: materials from your bags. They supply: they trade you the materials first.", dim[1], dim[2], dim[3], true)
  tip:Show()
end

---------------------------------------------------------------------------
-- The cast button
---------------------------------------------------------------------------
local function slotButtonName(req)
  return "TradeRecipientItem" .. Q.ServiceSlot(req) .. "ItemButton"
end

-- mode: "macro" (enchant: secure /click on their slot), "lua" (craft or
-- place: PreClick does it), "open" (profession window needed), "off"
local function applyButton(b, mode, macro)
  b.castMode = mode
  if mode == "macro" then
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", macro)
  else
    b:SetAttribute("type", nil)
    b:SetAttribute("macrotext", nil)
  end
  if mode == "off" then b:Disable() else b:Enable() end
  if b.NyteRefresh then b:NyteRefresh() end
end

function W:UpdateButton()
  local f = self.frame
  local b = f.cast
  local req = Q:ActionRequest()
  local ready, reason, action = Q:Ready(req)
  local def = req and NP:Profession(req.prof)
  local verb = def and def.service and def.service.verb or "Craft"
  local mode, label = "off", "Waiting"
  if ready and action == "place" then
    mode, label = "lua", "Put in trade: " .. req.recipeName
    reason = "Click to put it in the trade for " .. req.short .. "."
  elseif ready then
    if not R:IsOpen(req.prof) then
      mode, label = "open", "Open " .. (def and def.name or "profession") .. " first"
      reason = "The recipe can only be used with the profession window open."
    elseif action == "cast" then
      mode, label = "macro", verb .. ": " .. req.recipeName
      reason = "Click once to " .. string.lower(verb) .. " " .. req.short .. "'s item."
    else
      mode, label = "lua", verb .. ": " .. req.recipeName
      reason = "Click once to make it for " .. req.short .. "."
    end
  elseif req then
    label = verb .. ": " .. req.recipeName
  end
  f.status:SetText(reason or "")
  b:SetLabel(label)
  b.actionReq, b.action = req, action
  local macro = (mode == "macro" and req) and ("/click " .. slotButtonName(req)) or nil
  if InCombatLockdown and InCombatLockdown() then
    f.status:SetText("In combat: the button updates after combat.")
    NC():AfterCombat(function() W:UpdateButton() end, "nyteprof:castbutton")
    return
  end
  if b.castMode ~= mode or b:GetAttribute("macrotext") ~= macro then
    applyButton(b, mode, macro)
  end
  self:UpdateIcon(req, mode, macro, reason, action)
  self:CheckMoney()
end

---------------------------------------------------------------------------
-- The pop-up icon: shown while you trade with a queued customer. It is
-- the same secure button as the queue's (same PreClick and macro), with
-- the recipe's icon, so the queue window can stay closed.
---------------------------------------------------------------------------
W.ICON_MOVER = "nyteprof:tradeicon"
local ICON = 56
local FALLBACK_ICON = 134400 -- question mark

function W:BuildIcon()
  if self.icon then return self.icon end
  local nc = NC()
  local b = CreateFrame("Button", "NyteProfTradeIcon", UIParent, "SecureActionButtonTemplate")
  self.icon = b
  b:SetSize(ICON, ICON)
  b:SetFrameStrata("DIALOG")
  b:SetClampedToScreen(true)
  b:SetMovable(true)
  b:RegisterForClicks("LeftButtonUp")
  b:RegisterForDrag("RightButton")
  b:SetScript("OnDragStart", function(self) self:StartMoving() end)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if nc.SaveMoverFromFrame then pcall(nc.SaveMoverFromFrame, nc, W.ICON_MOVER) end
  end)
  nc:StyleFrame(b, { bg = "bgAlt" })
  b.tex = b:CreateTexture(nil, "ARTWORK")
  b.tex:SetPoint("TOPLEFT", 2, -2)
  b.tex:SetPoint("BOTTOMRIGHT", -2, 2)
  b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT")
  b.hl:SetAllPoints(b.tex)
  b.hl:SetColorTexture(1, 1, 1, 0.15)
  b.label = nc:CreateText(b, "", "small")
  b.label:SetPoint("TOP", b, "BOTTOM", 0, -4)
  b.label:SetWidth(200)
  b.label:SetJustifyH("CENTER")
  b.label:SetWordWrap(true)
  b:SetScript("PreClick", W.PreCast)
  b:SetScript("PostClick", W.PostCast)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(self.title or "Nyte Prof")
    if self.reason then GameTooltip:AddLine(self.reason, 1, 1, 1, true) end
    GameTooltip:AddLine("Right-drag to move.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Hide()
  nc:RegisterMover(b, W.ICON_MOVER, { "CENTER", 0, 160 }, "Nyte Prof: trade icon", NP.db)
  return b
end

---------------------------------------------------------------------------
-- Money warning: once they accept (or the enchant / item is in), the gold
-- they put in must cover the materials you supply. If not, a pop-up you
-- close yourself. It comes back if the gold changes and is still short.
---------------------------------------------------------------------------
function W:BuildWarning()
  if self.warn then return self.warn end
  local nc = NC()
  local f = nc:CreatePanel(UIParent, "NyteProfMoneyWarning")
  self.warn = f
  f:SetSize(320, 118)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  f:SetPoint("CENTER", 0, 60)
  f:EnableMouse(true)
  f.title = nc:CreateText(f, "Warning: Losing money on this trade", "title", "danger")
  f.title:SetPoint("TOP", 0, -14)
  f.text = nc:CreateText(f, "", nil)
  f.text:SetPoint("TOP", 0, -40)
  f.text:SetWidth(296)
  f.text:SetJustifyH("CENTER")
  f.text:SetWordWrap(true)
  f.ok = nc:CreateButton(f, "Got it", function()
    f.dismissed = f.money
    f:Hide()
  end, 100)
  f.ok:SetPoint("BOTTOM", 0, 12)
  f:Hide()
  return f
end

function W:CheckMoney()
  local p = NP.db.profile.customers
  local t = Q.trade
  local req = t and t.req
  local short, cost, money, partial = false
  if p.moneyWarning ~= false and req then short, cost, money, partial = Q:MoneyCheck() end
  local stage = t and (t.theyAccepted or (req and (req.state == "enchanted" or req.state == "placed")))
  local f = self.warn
  if not (short and stage) then
    if f then f:Hide() if not t then f.dismissed = nil end end
    return false
  end
  f = self:BuildWarning()
  if f.dismissed == money then return true end
  f.money = money
  f.text:SetText(string.format("%s's materials you supply are worth about %s%s.\nThey put in %s.",
    req.short, NP.Money(cost), partial and "+" or "", money > 0 and NP.Money(money) or "no gold"))
  if not f:IsShown() then
    f:Show()
    if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959) end
    Log:Add("moneyWarning", { who = req.short, cost = cost, money = money })
  end
  return true
end

function W:UpdateIcon(req, mode, macro, reason, action)
  local p = NP.db.profile.customers
  local want = p.tradeIcon ~= false and Q.trade and Q.trade.req ~= nil and req == Q.trade.req
  if InCombatLockdown and InCombatLockdown() then
    NC():AfterCombat(function() W:Refresh() end, "nyteprof:tradeicon")
    return
  end
  local b = self.icon
  if not want then
    if b then b:Hide() end
    return
  end
  b = self:BuildIcon()
  local entry = req.recipeID and R:Get(req.prof, req.recipeID)
  b.tex:SetTexture(entry and entry.icon or FALLBACK_ICON)
  local def = NP:Profession(req.prof)
  local verb = def and def.service and def.service.verb or "Craft"
  b.title = req.short .. ": " .. req.recipeName
  b.reason = reason
  local text
  if mode == "macro" then
    text = verb .. ": click, then their item"
  elseif mode == "lua" and action == "place" then
    text = "Click: put it in the trade"
  elseif mode == "lua" then
    text = "Click: make it"
  elseif mode == "open" then
    text = "Click: open " .. (def and def.name or "the profession")
  else
    text = reason or "Waiting"
  end
  b.label:SetText(text)
  b.tex:SetDesaturated(mode == "off")
  b.tex:SetAlpha(mode == "off" and 0.5 or 1)
  b.actionReq, b.action = req, action
  if b.castMode ~= mode or b:GetAttribute("macrotext") ~= macro then
    applyButton(b, mode, macro)
  end
  if not b:IsShown() then
    b:Show()
    if mode ~= "off" and PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN) or 850) end
  end
end

-- PreClick: plain Lua inside the player's click, before the secure macro.
function W.PreCast(b)
  local req = b.actionReq
  if not req then return end
  if b.castMode == "open" then
    R:Open(req.prof)
    return
  end
  if b.castMode == "lua" and b.action == "place" then
    Q:PlaceInTrade(req)
    return
  end
  if b.castMode ~= "macro" and b.castMode ~= "lua" then return end
  local ts = C_TradeSkillUI
  local targeting = SpellIsTargeting and SpellIsTargeting()
  local entry = { recipe = req.recipeID, action = b.action, before = targeting }
  Q.castReq = req
  req.castAt = GetTime()
  req.castSpellID = req.recipeID
  if b.action == "craft" then
    if ts and ts.CraftRecipe then entry.craftOk, entry.craftResult = pcall(ts.CraftRecipe, req.recipeID, 1) end
    Log:Add("cast", entry)
    if not entry.craftOk then req.note = "The recipe didn't start (see the log)." end
    return
  end
  entry.slotButton = _G[slotButtonName(req)] ~= nil
  if ts and ts.CraftRecipe then
    entry.craftOk, entry.craftResult = pcall(ts.CraftRecipe, req.recipeID, 1)
    entry.afterCraft = SpellIsTargeting and SpellIsTargeting()
  end
  if not entry.afterCraft and ts and ts.CraftEnchant then
    entry.enchantOk, entry.enchantResult = pcall(ts.CraftEnchant, req.recipeID, 1)
    entry.afterEnchant = SpellIsTargeting and SpellIsTargeting()
  end
  Log:Add("cast", entry)
  if not (entry.afterCraft or entry.afterEnchant) then
    req.note = "The recipe didn't start (see the log)."
  end
end

function W.PostCast()
  C_Timer.After(0.2, function() W:Refresh() end)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
function W:Build()
  if self.frame then return self.frame end
  local nc = NC()
  local height = -LIST_TOP + ENTRY_H * MAX_ENTRIES + FOOTER_H
  local f = nc:CreatePanel(UIParent, "NyteProfCustomersFrame")
  self.frame = f
  f:SetSize(WIDTH, height)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:Hide()

  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT")
  bar:SetPoint("TOPRIGHT")
  bar:SetHeight(28)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function() f:StartMoving() end)
  bar:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    if nc.SaveMoverFromFrame then pcall(nc.SaveMoverFromFrame, nc, W.MOVER) end
  end)
  f.title = nc:CreateText(bar, "Customers", "title", "accent")
  f.title:SetPoint("LEFT", PAD, -2)
  f.close = nc:CreateButton(bar, "X", function() f:Hide() end, 22)
  f.close:SetPoint("TOPRIGHT", -4, -4)
  f.clear = nc:CreateButton(bar, "Clear done", function() Q:ClearDone() W:Refresh() end, 80)
  f.clear:SetPoint("RIGHT", f.close, "LEFT", -4, 0)
  f.ad = nc:CreateButton(bar, "Advertise", function()
    if IsShiftKeyDown() then NP.Advert:Preview() else NP.Advert:Send() end
  end, 76)
  f.ad:SetPoint("RIGHT", f.clear, "LEFT", -4, 0)
  f.adCopy = nc:CreateButton(bar, "Copy ad", function() NP.Advert:Copy() end, 64)
  f.adCopy:SetPoint("RIGHT", f.ad, "LEFT", -4, 0)
  NP.Tip(f.adCopy, "Copy ad", "Puts your ad in the chat box as a whisper: to your target, or type the name after /w. Press Enter to send.")
  NP.Tip(f.ad, "Advertise", "Posts your ad for the open profession (or your first one). Shift-click to preview it.")
  NP.Tip(f.clear, "Clear done", "Removes finished requests from the list.")
  tinsert(UISpecialFrames, "NyteProfCustomersFrame")

  for i = 1, MAX_ENTRIES do self.entries[i] = buildEntry(f, i) end
  f.empty = nc:CreateText(f, "", nil, "textDim")
  f.empty:SetPoint("TOP", 0, LIST_TOP - 40)
  f.empty:SetJustifyH("CENTER")
  f.more = nc:CreateText(f, "", "small", "textDim")
  f.more:SetPoint("BOTTOMLEFT", PAD, FOOTER_H - 4)

  f.status = nc:CreateText(f, "", "small", "textDim")
  f.status:SetPoint("BOTTOMLEFT", PAD, 46)
  f.status:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
  f.status:SetWordWrap(true)

  local b = CreateFrame("Button", "NyteProfCastButton", f, "SecureActionButtonTemplate")
  b:SetPoint("BOTTOMLEFT", PAD, PAD)
  b:SetPoint("BOTTOMRIGHT", -PAD, PAD)
  b:SetHeight(30)
  b:RegisterForClicks("LeftButtonUp") -- one event per click: PreClick must run once
  nc:StyleFrame(b, { bg = "button" })
  b.nyteText = nc:CreateText(b, "Waiting")
  b.nyteText:SetPoint("CENTER")
  b.SetLabel = function(self, t) self.nyteText:SetText(t) end
  nc:ApplyButtonStates(b)
  b:SetScript("PreClick", W.PreCast)
  b:SetScript("PostClick", W.PostCast)
  b:Disable()
  f.cast = b

  f:SetScript("OnShow", function() W:Refresh() end)
  nc:RegisterMover(f, W.MOVER, { "RIGHT", -60, 40 }, "Nyte Prof: Customers", NP.db)
  return f
end

function W:Refresh()
  local f = self.frame
  if not f then return end
  -- the button (and the trade icon) follow the trade even with the queue closed
  if not f:IsShown() then self:UpdateButton() return end
  local list = Q.list
  -- the trading request first
  local shown = {}
  if Q.trade and Q.trade.req then shown[1] = Q.trade.req end
  for _, r in ipairs(list) do
    if r ~= shown[1] and r.state ~= "removed" then shown[#shown + 1] = r end
  end
  for i, e in ipairs(self.entries) do
    local r = shown[i]
    if r then fillEntry(e, r) else e.req = nil e:Hide() end
  end
  if #shown == 0 then
    local words = {}
    for _, def in ipairs(NP.Customers.Professions()) do
      local kw = NP.Customers.KeywordsFor(def)[1]
      if kw then words[#words + 1] = "\"" .. kw .. "\"" end
    end
    f.empty:SetText("No requests yet.\nPlayers whisper, party, guild or say "
      .. (#words > 0 and table.concat(words, ", ") or "a keyword") .. " plus a recipe link.")
  end
  f.empty:SetShown(#shown == 0)
  f.more:SetText(#shown > MAX_ENTRIES and ("+" .. (#shown - MAX_ENTRIES) .. " more") or "")
  self:UpdateButton()
end

function W:Show() self:Build():Show() end
function W:Hide() if self.frame then self.frame:Hide() end end
function W:Toggle()
  local f = self:Build()
  if f:IsShown() then f:Hide() else f:Show() end
end
