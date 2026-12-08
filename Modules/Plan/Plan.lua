-- Modules/Plan/Plan.lua: the shopping list. Recipes you want to make (any
-- profession, added from the Browser with a count), the materials all of
-- them need together, what's missing from your bags and what buying it
-- costs (MarketData). Crafting one lowers its count. No frames here.
--
-- Saved per character: db.char.plan = { { prof, id, count }, ... }
local _, NP = ...
local R, MD = NP.Recipes, NP.MarketData
local Plan = {}
NP.Plan = Plan

local GetItemCount = (C_Item and C_Item.GetItemCount) or _G.GetItemCount

local function list()
  local c = NP.db and NP.db.char
  if not c then return {} end
  c.plan = type(c.plan) == "table" and c.plan or {}
  return c.plan
end
Plan.List = list

function Plan:Changed()
  if self.onChange then
    local ok, err = pcall(self.onChange)
    if not ok then NP.Error("Plan change", err) end
  end
end

-- Adds n crafts of a recipe (merged with one already there). true when added.
function Plan:Add(prof, id, n)
  n = math.floor(tonumber(n) or 1)
  if n < 1 or not R:Get(prof, id) then return false end
  for _, e in ipairs(list()) do
    if e.prof == prof and e.id == id then
      e.count = e.count + n
      self:Changed()
      return true
    end
  end
  local l = list()
  l[#l + 1] = { prof = prof, id = id, count = n }
  NP.Log:Add("planAdd", { prof = prof, recipe = id, count = n })
  self:Changed()
  return true
end

-- Changes an entry's count by delta (removed at 0).
function Plan:Bump(i, delta)
  local l = list()
  local e = l[i]
  if not e then return end
  e.count = e.count + delta
  if e.count < 1 then table.remove(l, i) end
  self:Changed()
end

function Plan:Remove(i)
  local l = list()
  if l[i] then table.remove(l, i) self:Changed() end
end

function Plan:Clear()
  local c = NP.db and NP.db.char
  if c then c.plan = {} end
  self:Changed()
end

function Plan:Count()
  local n = 0
  for _, e in ipairs(list()) do n = n + e.count end
  return n
end

local function have(id)
  return (GetItemCount and GetItemCount(id)) or 0
end
local function haveWithBank(id)
  if not GetItemCount then return 0 end
  local ok, n = pcall(GetItemCount, id, true)
  return ok and type(n) == "number" and n or have(id)
end

-- The entries with their recipe: { index, prof, id, count, name, icon, made
-- (item recipes: avg per craft), o, makeable (from bags now), known }
function Plan:Entries()
  local out = {}
  for i, e in ipairs(list()) do
    local r = R:Get(e.prof, e.id)
    local row = { index = i, prof = e.prof, id = e.id, count = e.count, known = r ~= nil,
      name = r and r.name or ("recipe " .. e.id), icon = r and r.icon, o = r and r.o, n = r and r.n or 1 }
    local makeable
    if r then
      for j = 1, #r.r, 2 do
        local need = r.r[j + 1]
        local m = need > 0 and math.floor(have(r.r[j]) / need) or 0
        if makeable == nil or m < makeable then makeable = m end
      end
    end
    row.makeable = makeable or 0
    out[#out + 1] = row
  end
  return out
end

-- A recipe of any read profession that makes this item: prof, recipeID, entry
function Plan.MakeFrom(itemID)
  for _, pid in ipairs(NP.professionOrder) do
    local id, e = R:FindByOutput(pid, itemID)
    if id then return pid, id, e end
  end
end

-- Every material of the list together:
--   { { id, name, need, have, bank (more in the bank), missing, price (per
--   unit), src, cost (missing * price), make = { prof, id, name } }, ... }
-- plus totals { cost (all missing, priced), unpriced (missing kinds with no
-- price), missing (kinds still short) }. Sorted: missing first, by cost.
function Plan:Shopping()
  local need, order = {}, {}
  for _, e in ipairs(list()) do
    local r = R:Get(e.prof, e.id)
    if r then
      for j = 1, #r.r, 2 do
        local id, qty = r.r[j], r.r[j + 1]
        if not need[id] then order[#order + 1] = id need[id] = 0 end
        need[id] = need[id] + qty * e.count
      end
    end
  end
  local mats, totals = {}, { cost = 0, unpriced = 0, missing = 0 }
  for _, id in ipairs(order) do
    local h = have(id)
    local m = { id = id, name = NP.GetItemInfo(id) or ("item:" .. id), need = need[id], have = h }
    m.missing = math.max(0, m.need - h)
    m.bank = math.max(0, math.min(m.missing, haveWithBank(id) - h))
    m.price, m.src = MD:ReagentPrice(id, math.max(1, m.missing))
    if m.missing > 0 then
      totals.missing = totals.missing + 1
      if m.price then
        m.cost = m.price * m.missing
        totals.cost = totals.cost + m.cost
      else
        totals.unpriced = totals.unpriced + 1
      end
      local pid, rid, re = Plan.MakeFrom(id)
      if rid then m.make = { prof = pid, id = rid, name = re.name } end
    end
    mats[#mats + 1] = m
  end
  table.sort(mats, function(a, b)
    if (a.missing > 0) ~= (b.missing > 0) then return a.missing > 0 end
    local x, y = a.cost or -1, b.cost or -1
    if x ~= y then return x > y end
    return a.name < b.name
  end)
  return mats, totals
end

-- The entry the Craft next button works on: the first one of the open
-- profession you can make now; else the first of any profession (to open).
-- entry, action ("craft" | "open" | nil), count
function Plan:Next()
  local open = R:OpenProfession()
  local first
  for _, e in ipairs(self:Entries()) do
    if e.known then
      first = first or e
      if open and open.id == e.prof and e.makeable > 0 then
        local n = 1
        if e.o then n = math.min(e.count, e.makeable) end -- enchants: one at a time (they target)
        return e, "craft", n
      end
    end
  end
  if first and not (open and open.id == first.prof) then return first, "open", 0 end
  return first, nil, 0
end

-- Craft next (inside a click). true when something started.
function Plan:CraftNext()
  local e, action, n = self:Next()
  if not e then return false end
  if action == "open" then return R:Open(e.prof) end
  if action ~= "craft" then
    NP.Print("not enough materials for anything on the list.")
    return false
  end
  local ts = C_TradeSkillUI
  local ok, result = false, nil
  if ts and ts.CraftRecipe then ok, result = pcall(ts.CraftRecipe, e.id, n) end
  self.crafting = { id = e.id, prof = e.prof, at = GetTime() }
  NP.Log:Add("planCraft", { recipe = e.id, count = n, ok = ok, result = result })
  if not ok then NP.Print("couldn't start " .. e.name .. ".") end
  return ok
end

-- A craft finished (UNIT_SPELLCAST_SUCCEEDED of the player): one off the
-- list when it's a recipe on it. Works for crafts started anywhere (the
-- Browser, Blizzard's window) while that profession is the open one.
function Plan:SpellSucceeded(spellID)
  if not spellID then return end
  for i, e in ipairs(list()) do
    if e.id == spellID then
      local open = R:OpenProfession()
      if open and open.id == e.prof then
        NP.Log:Add("planCrafted", { recipe = e.id, left = e.count - 1 })
        self:Bump(i, -1)
      end
      return
    end
  end
end
