-- Core/Init.lua: the shared namespace, the module and profession registries,
-- events and small helpers. NyteCore doesn't exist yet at file load (it's
-- elected at PLAYER_LOGIN, see Start.lua), so nothing here touches it.
--
-- Design rule: nothing in Core or Modules knows about a specific profession.
-- Each profession is a definition in Professions\ (see RegisterProfession);
-- modules ask the registry what's there.
local addonName, NP = ...
_G.NyteProf = NP -- for /dump while developing; nothing else should rely on it

NP.NAME = "Nyte Prof"
NP.MIN_NYTECORE_API = 1
do
  local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
  local ok, v = pcall(getMeta or function() end, addonName, "Version")
  NP.VERSION = (ok and type(v) == "string" and v) or "dev"
end

---------------------------------------------------------------------------
-- Chat
---------------------------------------------------------------------------
function NP.Print(msg)
  print("|cff8a7dffNyte Prof|r: " .. tostring(msg))
end

function NP.Error(where, err)
  if NP.NC and NP.NC.Error then
    pcall(NP.NC.Error, NP.NC, "NyteProf " .. tostring(where), err)
  else
    local h = geterrorhandler and geterrorhandler()
    if h then h("NyteProf " .. tostring(where) .. ": " .. tostring(err)) end
  end
end

---------------------------------------------------------------------------
-- Events: one frame, many listeners; one broken listener can't stop the rest
---------------------------------------------------------------------------
local handlers = {}
local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do
    local ok, err = pcall(list[i], event, ...)
    if not ok then NP.Error(event, err) end
  end
end)

function NP:On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    pcall(frame.RegisterEvent, frame, event)
  end
  local list = handlers[event]
  list[#list + 1] = fn
end

---------------------------------------------------------------------------
-- Modules: Market, Customers, Browser... Each registers itself at file load
-- and is started from Start.lua once NyteCore and the db exist.
--   NP:RegisterModule("market", { title = "Market", order = 10, Init = function(self, NC) end })
---------------------------------------------------------------------------
NP.modules, NP.moduleOrder = {}, {}

function NP:RegisterModule(id, mod)
  assert(type(id) == "string" and type(mod) == "table", "RegisterModule(id, table)")
  mod.id = id
  mod.title = mod.title or id
  mod.order = mod.order or 100
  if not self.modules[id] then self.moduleOrder[#self.moduleOrder + 1] = id end
  self.modules[id] = mod
  table.sort(self.moduleOrder, function(a, b) return self.modules[a].order < self.modules[b].order end)
  return mod
end

function NP:ModuleEnabled(id)
  local p = self.db and self.db.profile
  return not (p and p.modules and p.modules[id] == false)
end

---------------------------------------------------------------------------
-- Professions. A definition is plain data plus optional functions:
--   id        "enchanting"
--   name      "Enchanting"
--   salvage   { kind = "disenchant", short = "DE", label = "Disenchant" }
--             (anything that turns an AH item into materials: disenchant,
--             later prospect or mill; MarketData knows how to price a kind)
--   keywords  { "ench", "enchant" }   chat trigger words (Customers, Phase 2)
-- Later phases add recipes, reagents and trade-slot behaviour here, never
-- in the modules.
---------------------------------------------------------------------------
NP.professions, NP.professionOrder = {}, {}

function NP:RegisterProfession(def)
  assert(type(def) == "table" and type(def.id) == "string", "RegisterProfession: def.id expected")
  def.name = def.name or def.id
  if not self.professions[def.id] then self.professionOrder[#self.professionOrder + 1] = def.id end
  self.professions[def.id] = def
  return def
end

function NP:Profession(id) return self.professions[id] end

-- Every profession's salvage source (in registration order).
function NP:SalvageSources()
  local list = {}
  for _, id in ipairs(self.professionOrder) do
    local def = self.professions[id]
    if def.salvage and def.salvage.kind then
      list[#list + 1] = { profession = def, kind = def.salvage.kind, short = def.salvage.short or def.salvage.kind,
        label = def.salvage.label or def.salvage.kind }
    end
  end
  return list
end

---------------------------------------------------------------------------
-- Formatting
---------------------------------------------------------------------------
-- "12g 34s 56c" with coin colors; signed adds + / - in front.
local GOLD, SILVER, COPPER = "|cffffd100", "|cffc7c7cf", "|cffeda55f"
function NP.Money(copper, signed)
  if type(copper) ~= "number" then return "-" end
  local neg = copper < 0
  local c = math.floor(math.abs(copper) + 0.5)
  local g, s = math.floor(c / 10000), math.floor(c / 100) % 100
  c = c % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = g .. GOLD .. "g|r" end
  if s > 0 or (g > 0 and c > 0) then parts[#parts + 1] = s .. SILVER .. "s|r" end
  if g == 0 and (c > 0 or s == 0) then parts[#parts + 1] = c .. COPPER .. "c|r" end
  local text = table.concat(parts, " ")
  if neg then return "-" .. text end
  if signed and copper > 0 then return "+" .. text end
  return text
end

-- Short money for narrow columns: "123g", "45s 6c" under a gold.
function NP.ShortMoney(copper, signed)
  if type(copper) ~= "number" then return "-" end
  local a = math.abs(copper)
  if a >= 10000 then
    local g = a / 10000
    local text = (g >= 100 and string.format("%d", g + 0.5) or string.format("%.1f", g)) .. GOLD .. "g|r"
    if copper < 0 then return "-" .. text end
    return (signed and copper > 0 and "+" or "") .. text
  end
  return NP.Money(copper, signed)
end

function NP.Ago(seconds)
  if type(seconds) ~= "number" or seconds < 0 then return "?" end
  if seconds < 60 then return "now" end
  if seconds < 3600 then return math.floor(seconds / 60) .. "m" end
  if seconds < 86400 then return math.floor(seconds / 3600) .. "h" end
  return math.floor(seconds / 86400) .. "d"
end

NP.GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo

-- Makes a drawn scrollbar (track texture) usable: click anywhere on it to
-- jump there, drag to scroll, wheel over it. opts: total() -> rows,
-- visible (rows on screen), set(offset), wheel(delta).
function NP.ScrollGrab(parent, track, opts)
  local b = CreateFrame("Button", nil, parent)
  b:SetPoint("TOPLEFT", track, "TOPLEFT", -5, 0)
  b:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", 5, 0)
  b:SetFrameLevel((parent:GetFrameLevel() or 0) + 5)
  b:EnableMouse(true)
  b:EnableMouseWheel(true)
  b:RegisterForClicks("LeftButtonUp")
  local function jump()
    local maxOff = math.max(0, opts.total() - opts.visible)
    if maxOff == 0 then return end
    local top, bottom = track:GetTop(), track:GetBottom()
    if not (top and bottom) or top <= bottom then return end
    local _, y = GetCursorPosition()
    y = y / (track:GetEffectiveScale() or 1)
    local frac = math.min(1, math.max(0, (top - y) / (top - bottom)))
    opts.set(math.floor(frac * maxOff + 0.5))
  end
  b:SetScript("OnMouseDown", function(self)
    self.dragging = true
    jump()
  end)
  b:SetScript("OnMouseUp", function(self) self.dragging = false end)
  b:SetScript("OnHide", function(self) self.dragging = false end)
  b:SetScript("OnUpdate", function(self)
    if self.dragging then
      if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then self.dragging = false return end
      jump()
    end
  end)
  b:SetScript("OnMouseWheel", function(_, d) opts.wheel(d) end)
  b.Jump = jump
  return b
end

-- A hover tooltip on any button: NP.Tip(button, "Title", "what it does")
function NP.Tip(b, title, text)
  if not (b and b.HookScript) then return b end
  b:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(title)
    if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:HookScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end
NP.GetItemIcon = (C_Item and C_Item.GetItemIconByID) or _G.GetItemIcon
