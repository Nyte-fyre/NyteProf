-- Core/Disenchant.lua: what gear disenchants into, from the standard
-- (Classic) tables: by quality, item level and armor or weapon. Used only
-- without Goonberg Terminal (Goonberg also learns from real disenchants,
-- which catches custom items this table can get wrong).
local _, NP = ...
local DE = {}
NP.DisenchantTable = DE

-- materials
local STRANGE, SOUL, VISION, DREAM, ILLUSION = 10940, 11083, 11137, 11176, 16204
local LMAGIC, LASTRAL, LMYSTIC, LNETHER, LETERNAL = 10938, 10998, 11134, 11174, 16202
local GMAGIC, GASTRAL, GMYSTIC, GNETHER, GETERNAL = 10939, 11082, 11135, 11175, 16203
local SGLIM, LGLIM, SGLOW, LGLOW, SRAD, LRAD, SBRIL, LBRIL, NEXUS =
  10978, 11084, 11138, 11139, 11177, 11178, 14343, 14344, 20725

-- uncommon (green): up to item level, { dust, dustQty, essence, essQty, shard }
-- armor: 75% dust, 20% essence, 5% shard; weapons swap dust and essence
local GREEN = {
  { 15, STRANGE, 1.5, LMAGIC, 1.5, nil },
  { 20, STRANGE, 2.5, GMAGIC, 1.5, SGLIM },
  { 25, STRANGE, 5, LASTRAL, 1.5, SGLIM },
  { 30, SOUL, 1.5, GASTRAL, 1.5, LGLIM },
  { 35, SOUL, 3.5, LMYSTIC, 1.5, SGLOW },
  { 40, VISION, 1.5, GMYSTIC, 1.5, LGLOW },
  { 45, VISION, 3.5, LNETHER, 1.5, SRAD },
  { 50, DREAM, 1.5, GNETHER, 1.5, LRAD },
  { 55, DREAM, 3.5, LETERNAL, 1.5, SBRIL },
  { 60, ILLUSION, 1.5, GETERNAL, 1.5, LBRIL },
  { 999, ILLUSION, 3.5, GETERNAL, 2.5, LBRIL },
}
-- rare (blue): up to item level, shard
local BLUE = {
  { 25, SGLIM }, { 30, LGLIM }, { 35, SGLOW }, { 40, LGLOW },
  { 45, SRAD }, { 50, LRAD }, { 55, SBRIL }, { 999, LBRIL },
}
-- epic (purple): up to item level, result, qty
local EPIC = {
  { 45, SRAD, 3 }, { 50, LRAD, 3 }, { 55, SBRIL, 3 }, { 60, NEXUS, 1 }, { 999, NEXUS, 1.5 },
}

local function row(tbl, ilvl)
  for _, r in ipairs(tbl) do if ilvl <= r[1] then return r end end
end

-- Results for an item: list of { id, chance, qty }, or nil when it can't be
-- disenchanted; second value true while the item's info is still loading.
function DE.Results(id)
  local _, _, quality, ilvl, _, _, _, _, _, _, _, classID = NP.GetItemInfo(id)
  if quality == nil then
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return nil, true
  end
  if classID ~= 2 and classID ~= 4 then return nil end -- weapons and armor only
  if type(ilvl) ~= "number" or ilvl < 5 then return nil end
  if quality == 2 then
    local r = row(GREEN, ilvl)
    local weapon = classID == 2
    local out = {
      { id = r[2], chance = weapon and 0.20 or 0.75, qty = r[3] },
      { id = r[4], chance = weapon and 0.75 or 0.20, qty = r[5] },
    }
    if r[6] then out[#out + 1] = { id = r[6], chance = 0.05, qty = 1 }
    else out[2].chance = out[2].chance + 0.05 end
    return out
  elseif quality == 3 then
    if ilvl < 11 then return nil end
    local r = row(BLUE, ilvl)
    if r[2] == LBRIL and ilvl > 55 then
      return { { id = LBRIL, chance = 0.995, qty = 1 }, { id = NEXUS, chance = 0.005, qty = 1 } }
    end
    return { { id = r[2], chance = 1, qty = 1 } }
  elseif quality == 4 then
    if ilvl < 40 then return nil end
    local r = row(EPIC, ilvl)
    return { { id = r[2], chance = 1, qty = r[3] } }
  end
end

-- value (before the AH cut), complete, parts, pending; price(id) gives a
-- unit price or nil.
function DE.Value(id, price)
  local results, pending = DE.Results(id)
  if not results then return nil, nil, nil, pending end
  local value, complete, parts = 0, true, {}
  for _, r in ipairs(results) do
    local p = price(r.id)
    parts[#parts + 1] = { id = r.id, chance = r.chance, qty = r.qty, price = p }
    if p then value = value + p * r.qty * r.chance
    elseif r.chance >= 0.1 then complete = false end
  end
  return value, complete, parts
end
