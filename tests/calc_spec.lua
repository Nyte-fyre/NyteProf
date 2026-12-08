-- calc_spec.lua: the deals math (profit, colors, filter, sort), no frames.
local ROOT = (arg and arg[0] or ""):match("^(.*)/tests/[^/]*$") or "."
local failures = 0
local function check(cond, msg)
  if not cond then failures = failures + 1 io.write("FAIL: " .. msg .. "\n") end
end

local NP = {}
assert(loadfile(ROOT .. "/Modules/Market/Calc.lua"))("NyteProf", NP)
local Calc = NP.MarketCalc

-- profit with and without the AH cut
local r = Calc.Apply({ id = 1, buyout = 50000, value = 100000 }, 0.05, true)
check(r.net == 95000 and r.profit == 45000, "net and profit after 5% cut")
check(math.abs(r.pct - 0.9) < 1e-9, "pct = profit / buyout")
check(math.abs(r.margin - 45000 / 95000) < 1e-9, "margin = (net - buyout) / net")
Calc.Apply(r, 0.05, false)
check(r.net == 100000 and r.profit == 50000, "cut off: net = value")
Calc.Apply(r, 0.15, true)
check(r.net == 85000, "neutral AH cut 15%")

-- buckets around the yellow band
check(Calc.Bucket(0.11, 0.10) == "green", "11% under = green")
check(Calc.Bucket(0.10, 0.10) == "yellow", "band edge = yellow")
check(Calc.Bucket(-0.05, 0.10) == "yellow", "5% over = yellow")
check(Calc.Bucket(-0.2, 0.10) == "red", "20% over = red")

-- colors: yellow center, green / red ends, no jump at the band edge
local function near(a, b) return math.abs(a - b) < 0.02 end
local yr, yg, yb = Calc.Color(0, 0.10)
check(near(yr, 1) and near(yg, 0.85) and yb < 0.3, "break-even is yellow")
local gr, gg = Calc.Color(0.8, 0.10)
check(gr < 0.3 and gg > 0.95, "big profit is bright green")
local rr, rg = Calc.Color(-0.8, 0.10)
check(rr > 0.95 and rg < 0.25, "big loss is deep red")
local a1, b1, c1 = Calc.Color(0.0999, 0.10)
local a2, b2, c2 = Calc.Color(0.1001, 0.10)
check(near(a1, a2) and near(b1, b2) and near(c1, c2), "continuous at the green band edge")
a1, b1, c1 = Calc.Color(-0.0999, 0.10)
a2, b2, c2 = Calc.Color(-0.1001, 0.10)
check(near(a1, a2) and near(b1, b2) and near(c1, c2), "continuous at the red band edge")
local m1r = Calc.Color(-0.2, 0.10)
local m2g = select(2, Calc.Color(-0.4, 0.10))
check(m1r > 0.9 and m2g < select(2, Calc.Color(-0.2, 0.10)), "deeper red for a bigger loss")

-- filter and sort
local rows = {
  Calc.Apply({ id = 1, buyout = 10000, value = 30000, ilvl = 20 }, 0.05, true),  -- green
  Calc.Apply({ id = 2, buyout = 28000, value = 30000, ilvl = 40 }, 0.05, true),  -- yellow
  Calc.Apply({ id = 3, buyout = 90000, value = 30000, ilvl = 30 }, 0.05, true),  -- red
}
check(#Calc.Filter(rows, "all", 0.10) == 3, "all keeps everything")
check(#Calc.Filter(rows, "nored", 0.10) == 2, "hide red")
local g = Calc.Filter(rows, "green", 0.10)
check(#g == 1 and g[1].id == 1, "green only")
local s = Calc.Sort(Calc.Filter(rows, "all"), "profit", true)
check(s[1].id == 1 and s[3].id == 3, "profit descending")
s = Calc.Sort(s, "ilvl", true)
check(s[1].id == 2, "ilvl descending")
s = Calc.Sort(s, "buyout", false)
check(s[1].id == 1, "buyout ascending")
local c = Calc.Counts(rows, 0.10)
check(c.green == 1 and c.yellow == 1 and c.red == 1, "counts per bucket")

return failures
