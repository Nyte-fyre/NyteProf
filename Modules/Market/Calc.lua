-- Modules/Market/Calc.lua: the math of the deals list, with no frames, so
-- the offline tests can check it.
--
--   net    = salvage value after the AH's cut on the materials (optional)
--   profit = net - buyout                     (copper per item)
--   pct    = profit / buyout                  (return on what you pay)
--   margin = (net - buyout) / net             (how far under the DE value)
--
-- Colors run on margin: a yellow plateau of +-band around break-even (the
-- buyout within band of the DE value), then a smooth blend to green (under
-- the value) or red (over it), at full strength `span` away.
local _, NP = ...
local Calc = {}
NP.MarketCalc = Calc

Calc.SPAN = 0.5 -- 50% under / over the value = the brightest green / deepest red

function Calc.Apply(row, cut, subtractCut)
  local net = row.value
  if subtractCut then net = net * (1 - (cut or 0)) end
  row.net = net
  row.profit = net - row.buyout
  row.pct = row.buyout > 0 and row.profit / row.buyout or 0
  row.margin = net > 0 and (net - row.buyout) / net or -1
  return row
end

-- "green", "yellow" or "red"
function Calc.Bucket(margin, band)
  band = band or 0.10
  if margin > band then return "green" end
  if margin < -band then return "red" end
  return "yellow"
end

local YELLOW = { 1.00, 0.85, 0.20 }
local GREEN = { 0.20, 1.00, 0.30 }
local RED = { 1.00, 0.18, 0.15 }
local GREEN_SOFT = { 0.70, 0.95, 0.25 } -- just out of the yellow band
local RED_SOFT = { 1.00, 0.55, 0.20 }

local function mix(a, b, t)
  return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end

-- r, g, b for a margin. Continuous: yellow inside the band, then from a soft
-- green / orange at the band's edge to full green / red at `span`.
function Calc.Color(margin, band, span)
  band, span = band or 0.10, span or Calc.SPAN
  if span <= band then span = band + 0.01 end
  local a = math.abs(margin)
  if a <= band then
    -- lean a little toward the side it's on so the plateau isn't flat
    local t = band > 0 and (a / band) * 0.35 or 0
    if margin >= 0 then return mix(YELLOW, GREEN_SOFT, t) end
    return mix(YELLOW, RED_SOFT, t)
  end
  local t = math.min(1, (a - band) / (span - band))
  t = t * t * (3 - 2 * t) -- smoothstep
  if margin > 0 then
    local r, g, b = mix(YELLOW, GREEN_SOFT, 0.35)
    return mix({ r, g, b }, GREEN, t)
  end
  local r, g, b = mix(YELLOW, RED_SOFT, 0.35)
  return mix({ r, g, b }, RED, t)
end

-- Rows kept by the filter: "all", "nored" (hide red) or "green" (green only).
function Calc.Filter(rows, mode, band)
  if mode ~= "nored" and mode ~= "green" then
    local out = {}
    for i, r in ipairs(rows) do out[i] = r end
    return out
  end
  local out = {}
  for _, r in ipairs(rows) do
    local b = Calc.Bucket(r.margin, band)
    if (mode == "green" and b == "green") or (mode == "nored" and b ~= "red") then out[#out + 1] = r end
  end
  return out
end

-- Sort keys a column header can pick.
Calc.SORTS = {
  profit = function(r) return r.profit end,
  pct = function(r) return r.pct end,
  buyout = function(r) return r.buyout end,
  value = function(r) return r.net end,
  ilvl = function(r) return r.ilvl or 0 end,
  age = function(r) return r.age or 0 end,
  name = function(r) return r.name or "" end,
}

function Calc.Sort(rows, key, desc)
  local get = Calc.SORTS[key] or Calc.SORTS.profit
  table.sort(rows, function(a, b)
    local x, y = get(a), get(b)
    if x == y then return a.id < b.id end
    if desc then return x > y end
    return x < y
  end)
  return rows
end

-- Counts per bucket.
function Calc.Counts(rows, band)
  local c = { green = 0, yellow = 0, red = 0 }
  for _, r in ipairs(rows) do
    local b = Calc.Bucket(r.margin, band)
    c[b] = c[b] + 1
  end
  return c
end
