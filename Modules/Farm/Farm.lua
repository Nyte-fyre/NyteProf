-- Modules/Farm/Farm.lua: the Farming tracker, for the gathering
-- professions (and cloth or anything else you farm). It counts the
-- materials you loot (trade goods, plus whatever a fishing catch gives),
-- what they're worth on the AH (MarketData), and gold per hour over the
-- time you were actually farming: gaps over 5 minutes between loots don't
-- count. One session per character, kept across reloads.
local _, NP = ...
local MD = NP.MarketData

local Farm = NP:RegisterModule("farm", { title = "Farming", order = 50 })
NP.Farm = Farm

Farm.DEFAULTS = {
  afterCut = true,   -- value net of the AH cut
  showOnLoot = false, -- open the window on the first counted loot
  allLoot = false,   -- count every looted item, not just materials
  gap = 300,         -- seconds without loot before the clock stops
}

local TRADESKILL = (Enum and Enum.ItemClass and Enum.ItemClass.Tradegoods) or 7
local function P() return NP.db.profile.farm end

function Farm.Session()
  local c = NP.db.char
  c.farm = type(c.farm) == "table" and c.farm or {}
  c.farm.items = type(c.farm.items) == "table" and c.farm.items or {}
  return c.farm
end

-- "You receive loot: %sx%d." -> a Lua pattern capturing the link and count
local function toPattern(fmt) -- also Farm.Pattern (Hunt uses it)
  if type(fmt) ~= "string" then return nil end
  -- placeholders out of the way first ("%1$s" in some locales), then escape
  local p = fmt:gsub("%%%d?%$?s", "\001"):gsub("%%%d?%$?d", "\002")
  p = p:gsub("([%(%)%.%+%-%*%?%[%]%^%$%%])", "%%%1")
  p = p:gsub("\001", "(.+)"):gsub("\002", "(%%d+)")
  return "^" .. p .. "$"
end

Farm.Pattern = toPattern
local patterns
local function lootPatterns()
  if patterns then return patterns end
  patterns = {}
  local multi = toPattern(_G.LOOT_ITEM_SELF_MULTIPLE)
  local single = toPattern(_G.LOOT_ITEM_SELF)
  if multi then patterns[#patterns + 1] = { multi, true } end
  if single then patterns[#patterns + 1] = { single, false } end
  return patterns
end

-- itemID, count of a "You receive loot" line, or nil (someone else's loot,
-- a crafted item, money...).
function Farm.ParseLoot(msg)
  if type(msg) ~= "string" then return nil end
  for _, p in ipairs(lootPatterns()) do
    local link, n = msg:match(p[1])
    if link then
      local id = tonumber(link:match("|Hitem:(%d+)"))
      if id then return id, p[2] and tonumber(n) or 1 end
    end
  end
end

local function classOf(id)
  local info = C_Item and C_Item.GetItemInfoInstant or _G.GetItemInfoInstant
  if not info then return nil end
  local ok, _, _, _, _, _, classID = pcall(info, id)
  return ok and classID or nil
end

function Farm:Counts(id)
  if P().allLoot then return true end
  if self.fishingUntil and GetTime() < self.fishingUntil then return true end
  return classOf(id) == TRADESKILL
end

-- Adds a loot to the session. now: time() (seconds).
function Farm:Record(id, qty, now)
  local s = Farm.Session()
  if s.paused then return false end
  now = now or time()
  if not s.start then
    s.start, s.last, s.active, s.loots = now, now, 0, 0
  end
  local gap = now - (s.last or now)
  if gap > 0 and gap <= (P().gap or 300) then s.active = (s.active or 0) + gap end
  s.last = now
  s.items[id] = (s.items[id] or 0) + (qty or 1)
  s.loots = (s.loots or 0) + 1
  return true
end

function Farm:Loot(msg)
  local id, qty = Farm.ParseLoot(msg)
  if not (id and self:Counts(id)) then return end
  if not self:Record(id, qty) then return end
  if P().showOnLoot and NP.FarmWindow and not (NP.FarmWindow.frame and NP.FarmWindow.frame:IsShown()) then
    NP.FarmWindow:Show()
  end
  if NP.FarmWindow then NP.FarmWindow:Render() end
end

function Farm:Pause()
  local s = Farm.Session()
  if s.paused then
    s.paused = nil
    s.last = time() -- the pause doesn't count
  else
    s.paused = true
  end
end

function Farm:Reset()
  NP.db.char.farm = {}
  NP.Log:Add("farmReset", {})
end

-- { items = { { id, name, qty, unit, value } } (by value), total, active
-- (seconds), perHour (nil under a minute of farming), loots, paused, start }
function Farm:Summary()
  local s = Farm.Session()
  local cut = P().afterCut and (1 - MD:CutRate()) or 1
  local items, total, unpriced = {}, 0, 0
  for id, qty in pairs(s.items) do
    local price = MD:Price(id)
    local it = { id = id, name = NP.GetItemInfo(id) or ("item:" .. id), qty = qty }
    if price then
      it.unit = price * cut
      it.value = it.unit * qty
      total = total + it.value
    else
      unpriced = unpriced + 1
    end
    items[#items + 1] = it
  end
  table.sort(items, function(a, b)
    local x, y = a.value or -1, b.value or -1
    if x ~= y then return x > y end
    return a.name < b.name
  end)
  local active = s.active or 0
  return {
    items = items, total = total, unpriced = unpriced, active = active, loots = s.loots or 0,
    perHour = active >= 60 and total / active * 3600 or nil, paused = s.paused, start = s.start,
  }
end

function Farm:Init()
  NP:On("CHAT_MSG_LOOT", function(_, msg) Farm:Loot(msg) end)
  NP:On("LOOT_READY", function()
    if IsFishingLoot and IsFishingLoot() then Farm.fishingUntil = GetTime() + 10 end
  end)
  NP:On("LOOT_CLOSED", function()
    -- the loot lines arrive while the window is open; a moment of slack
    if Farm.fishingUntil then Farm.fishingUntil = math.min(Farm.fishingUntil, GetTime() + 1) end
  end)
end

function Farm:Toggle()
  if not NP:ModuleEnabled("farm") then
    NP.Print("the Farming module is off (/nyte > Prof).")
    return
  end
  NP.FarmWindow:Toggle()
end
