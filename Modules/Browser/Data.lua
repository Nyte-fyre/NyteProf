-- Modules/Browser/Data.lua: the recipe list behind the Browser, for any
-- profession. Reads the saved recipes (Core/Recipes.lua), groups them with
-- the profession's own browse rules (Enchanting: by slot from the name),
-- and adds what's live: materials in your bags, how many you can make, the
-- cost to make one and, for recipes that make an item, what it sells for
-- and the profit (MarketData, Goonberg's crafting prices). No frames here.
local _, NP = ...
local R, MD = NP.Recipes, NP.MarketData
local Data = {}
NP.BrowserData = Data

-- relativeDifficulty: 0 optimal (orange), 1 medium (yellow), 2 easy (green), 3 trivial (grey)
Data.DIFFICULTY = {
  [0] = { key = "orange", label = "Orange", color = { 1.00, 0.50, 0.25 } },
  [1] = { key = "yellow", label = "Yellow", color = { 1.00, 1.00, 0.00 } },
  [2] = { key = "green", label = "Green", color = { 0.25, 0.75, 0.25 } },
  [3] = { key = "grey", label = "Grey", color = { 0.50, 0.50, 0.50 } },
}

-- rough skill points one craft gives by color (orange always; yellow most
-- of the time; green rarely; grey never), for "cheapest skill-up"
Data.POINTS = { [0] = 1, [1] = 0.6, [2] = 0.15 }

local GetItemCount = (C_Item and C_Item.GetItemCount) or _G.GetItemCount

-- group, detail for a recipe name under the profession's browse rules
function Data.Group(def, entry)
  local b = def and def.browse
  if b and b.namePattern then
    local group, detail = entry.name:match(b.namePattern)
    if group then return group, detail end
    return b.otherGroup or "Other", nil
  end
  return entry.catName or "Other", nil
end

-- Every saved recipe of a profession as a list of rows:
--   { id, name, icon, group, detail, desc, diff, r (flat reagents), search }
function Data.Rows(profId)
  local def = NP:Profession(profId)
  local s = NP.db and NP.db.char.recipes and NP.db.char.recipes[profId]
  local rows = {}
  if not (def and s) then return rows end
  for id, e in pairs(s.list) do
    local group, detail = Data.Group(def, e)
    rows[#rows + 1] = {
      id = id, name = e.name, icon = e.icon, group = group, detail = detail, desc = e.desc,
      diff = e.diff, r = e.r or {}, o = e.o, n = e.n or 1,
      search = string.lower(table.concat({ e.name, e.desc or "", group or "", e.catName or "" }, "\n")),
    }
  end
  return rows
end

-- Live numbers: mats { id, name, need, have, price, src }, makeable, cost,
-- costPartial; for item recipes also value (one craft's sale after the AH
-- cut), unit, profit (value - cost), margin (%).
function Data.Enrich(row)
  local mats, makeable, cost, partial = {}, nil, 0, false
  for i = 1, #row.r, 2 do
    local id, need = row.r[i], row.r[i + 1]
    local have = (GetItemCount and GetItemCount(id)) or 0
    local price, src = MD:ReagentPrice(id, need)
    if price then cost = cost + price * need else partial = true end
    mats[#mats + 1] = { id = id, name = NP.GetItemInfo(id) or ("item:" .. id), need = need, have = have, price = price, src = src }
    local n = need > 0 and math.floor(have / need) or 0
    if makeable == nil or n < makeable then makeable = n end
  end
  row.mats, row.makeable, row.cost, row.costPartial = mats, makeable or 0, cost, partial
  if #mats == 0 then row.cost = nil end
  -- what one skill point costs, roughly (materials over the expected points)
  local pts = row.diff and Data.POINTS[row.diff]
  row.perPoint = (pts and row.cost and not partial) and row.cost / pts or nil
  row.value, row.unit, row.profit, row.margin = nil, nil, nil, nil
  if row.o then
    local v = MD:CraftValue(row.o, row.n, row.r)
    if v then
      row.value, row.unit = v.sell, v.unit
      if row.cost and not partial then
        row.profit = v.sell - row.cost
        if row.cost > 0 then row.margin = row.profit / row.cost * 100 end
      end
    end
  end
  return row
end

-- The groups present, sorted: { "Boots", "Bracer", ... , "Other" last }
function Data.Groups(rows, def)
  local seen, list = {}, {}
  for _, r in ipairs(rows) do
    if r.group and not seen[r.group] then seen[r.group] = true list[#list + 1] = r.group end
  end
  local other = def and def.browse and def.browse.otherGroup or "Other"
  table.sort(list, function(a, b)
    if a == other then return false end
    if b == other then return true end
    return a < b
  end)
  return list
end

-- opts: { text, group, makeable (bool), favorites (set or nil), difficulty (0-3 or nil) }
-- Every word of `text` must appear in the name, description or group.
function Data.Filter(rows, opts)
  local words = {}
  for w in string.lower(opts.text or ""):gmatch("%S+") do words[#words + 1] = w end
  local out = {}
  for _, r in ipairs(rows) do
    local keep = true
    if opts.group and r.group ~= opts.group then keep = false end
    if keep and opts.makeable and (r.makeable or 0) < 1 then keep = false end
    if keep and opts.favorites and not opts.favorites[r.id] then keep = false end
    if keep and opts.difficulty and r.diff ~= opts.difficulty then keep = false end
    if keep then
      for _, w in ipairs(words) do
        if not r.search:find(w, 1, true) then keep = false break end
      end
    end
    if keep then out[#out + 1] = r end
  end
  return out
end

Data.SORTS = {
  name = function(a, b) return a.name < b.name end,
  group = function(a, b)
    if a.group ~= b.group then return (a.group or "") < (b.group or "") end
    return a.name < b.name
  end,
  cost = function(a, b)
    local x, y = a.cost or math.huge, b.cost or math.huge
    if x ~= y then return x < y end
    return a.name < b.name
  end,
  makeable = function(a, b)
    if (a.makeable or 0) ~= (b.makeable or 0) then return (a.makeable or 0) > (b.makeable or 0) end
    return a.name < b.name
  end,
  profit = function(a, b)
    local x, y = a.profit or -math.huge, b.profit or -math.huge
    if x ~= y then return x > y end
    return a.name < b.name
  end,
  skillup = function(a, b)
    local x, y = a.perPoint or math.huge, b.perPoint or math.huge
    if x ~= y then return x < y end
    local da, db = a.diff or 9, b.diff or 9
    if da ~= db then return da < db end
    return a.name < b.name
  end,
  difficulty = function(a, b)
    local x, y = a.diff or 9, b.diff or 9
    if x ~= y then return x < y end
    return a.name < b.name
  end,
}

-- Sorts whose value can be missing (no price): those rows stay last
-- in both directions.
Data.MISSING = { cost = "cost", profit = "profit", skillup = "perPoint" }
-- the value each sort compares (equal values: names A to Z either way)
Data.VALUE = { cost = "cost", profit = "profit", skillup = "perPoint", makeable = "makeable", difficulty = "diff", group = "group" }

-- reverse: the other direction (most expensive first, lowest profit first...)
function Data.Sort(rows, key, reverse)
  local base = Data.SORTS[key] or Data.SORTS.group
  if not reverse then
    table.sort(rows, base)
    return rows
  end
  local field = Data.MISSING[key]
  table.sort(rows, function(a, b)
    if field then
      local ma, mb = a[field] == nil, b[field] == nil
      if ma ~= mb then return mb end
      if ma and mb then return a.name < b.name end
    end
    local v = Data.VALUE[key]
    if v and a[v] == b[v] then return a.name < b.name end
    return base(b, a)
  end)
  return rows
end

-- Professions with saved recipes, in registration order: { {id, name} }
function Data.Professions()
  local out = {}
  for _, id in ipairs(NP.professionOrder) do
    if R:Scanned(id) or NP.Gather.Has(id) then out[#out + 1] = { id, NP.professions[id].name } end
  end
  -- main professions A to Z, then Cooking, Fishing, First Aid
  table.sort(out, function(a, b)
    local sa, sb = NP.professions[a[1]].secondary or 0, NP.professions[b[1]].secondary or 0
    if sa ~= sb then return sa < sb end
    return a[2] < b[2]
  end)
  return out
end
