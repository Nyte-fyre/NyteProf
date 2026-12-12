-- Modules/Gather/Gather.lua: the gathering guide (Herbalism, Mining,
-- Skinning). One list per profession, by skill: everything you can gather,
-- colored for your skill, with the trainer steps in between where you need
-- them. It shows inside the profession window, for the gathering
-- professions you have. The lists are in Professions/<Name>.lua
-- (gatherNodes, gatherTrainers, gatherPath). No frames here (see Window.lua).
local _, NP = ...

local Gather = NP:RegisterModule("gather", { title = "Gathering", order = 55 })
NP.Gather = Gather

-- Trainer ranks: skill you can learn it from, the cap before it, the new
-- cap, and the price (before a reputation discount, in copper).
Gather.RANKS = {
  { name = "Apprentice", from = 0, at = 0, max = 75, cost = 10 },
  { name = "Journeyman", from = 50, at = 75, max = 150, cost = 500 },
  { name = "Expert", from = 125, at = 150, max = 225, cost = 5000 },
  { name = "Artisan", from = 200, at = 225, max = 300, cost = 50000 },
}

-- Skill-ups in Forever, from the skill a node needs: orange (always) up to
-- +25, yellow (often) to +65, green (seldom) to +100, then grey (never).
Gather.YELLOW, Gather.GREEN, Gather.GREY = 25, 65, 100

Gather.COLORS = {
  locked = { 0.85, 0.25, 0.25 }, orange = { 1, 0.5, 0.25 }, yellow = { 1, 1, 0 },
  green = { 0.25, 0.75, 0.25 }, grey = { 0.5, 0.5, 0.5 }, unknown = { 0.9, 0.9, 0.9 },
}

-- Usual monster levels per zone (capitals have none).
Gather.ZONES = {
  ["Alterac Mountains"] = "30-40", ["Arathi Highlands"] = "30-40", ["Ashenvale"] = "18-30",
  ["Azshara"] = "45-55", ["Badlands"] = "35-45", ["Blasted Lands"] = "45-55",
  ["Burning Steppes"] = "50-58", ["Darkshore"] = "10-20", ["Desolace"] = "30-40",
  ["Dun Morogh"] = "1-10", ["Durotar"] = "1-10", ["Duskwood"] = "18-30",
  ["Dustwallow Marsh"] = "35-45", ["Eastern Plaguelands"] = "53-60", ["Elwynn Forest"] = "1-10",
  ["Felwood"] = "48-55", ["Feralas"] = "40-50", ["Hillsbrad Foothills"] = "20-30",
  ["Loch Modan"] = "10-20", ["Mulgore"] = "1-10", ["Redridge Mountains"] = "15-25",
  ["Searing Gorge"] = "43-50", ["Silithus"] = "55-60", ["Silverpine Forest"] = "10-20",
  ["Stonetalon Mountains"] = "15-27", ["Stranglethorn Vale"] = "30-45", ["Swamp of Sorrows"] = "35-45",
  ["Tanaris"] = "40-50", ["Teldrassil"] = "1-10", ["The Barrens"] = "10-25",
  ["The Hinterlands"] = "40-50", ["Thousand Needles"] = "25-35", ["Tirisfal Glades"] = "1-10",
  ["Un'Goro Crater"] = "48-55", ["Western Plaguelands"] = "51-58", ["Westfall"] = "10-20",
  ["Wetlands"] = "20-30", ["Winterspring"] = "53-60",
}

-- Zones that belong to one side.
Gather.ZONE_SIDE = {
  ["Dun Morogh"] = "A", ["Elwynn Forest"] = "A", ["Teldrassil"] = "A", ["Darkshore"] = "A", ["Loch Modan"] = "A",
  ["Westfall"] = "A", ["Durotar"] = "H", ["Mulgore"] = "H", ["Tirisfal Glades"] = "H", ["Silverpine Forest"] = "H",
}

-- Professions with a gathering list: { id, name }
function Gather.Professions()
  local out = {}
  for _, id in ipairs(NP.professionOrder) do
    local def = NP.professions[id]
    if def.gatherNodes then out[#out + 1] = { id, def.name } end
  end
  table.sort(out, function(a, b) return a[2] < b[2] end)
  return out
end

-- Your skill: rank, max, bonus (gloves and so on), or nil when you don't
-- have the profession.
function Gather.Skill(def)
  if GetProfessions and GetProfessionInfo then
    local ok, rank, max, bonus = pcall(function()
      local slots = { GetProfessions() }
      for i = 1, 8 do
        if slots[i] then
          local _, _, r, m, _, _, line, mod = GetProfessionInfo(slots[i])
          if line == def.skillLineID then return r, m, mod end
        end
      end
    end)
    if ok and type(rank) == "number" then return rank, max or 0, bonus or 0 end
  end
  local S = C_SkillInfo
  if S and S.GetSkillLineInfoByID then
    local ok, info = pcall(S.GetSkillLineInfoByID, def.skillLineID)
    if ok and type(info) == "table" and type(info.rank) == "number" and info.rank > 0 then
      return info.rank, info.maxRank or 0, info.modifier or 0
    end
  end
  return nil
end

-- "locked", "orange", "yellow", "green", "grey" ("unknown" without the
-- profession). A bonus lets you gather it; skill-ups go by your own skill.
function Gather.Status(node, rank, bonus)
  if not rank then return "unknown" end
  if rank + (bonus or 0) < node.skill then return "locked" end
  if node.last then return rank < node.last and "orange" or "grey" end -- (the starting areas' small ones)
  -- a band of beasts: by the hardest one you can skin
  local need = math.min(node.full or node.skill, math.max(node.skill, rank))
  if rank < need + Gather.YELLOW then return "orange" end
  if rank < need + Gather.GREEN then return "yellow" end
  if rank < need + Gather.GREY then return "green" end
  return "grey"
end

-- "done", "now" (learn it today), "later", or "unknown"
function Gather.RankStatus(step, rank, max)
  if not rank then return step.from == 0 and "now" or "later" end
  if max >= step.max then return "done" end
  if rank >= step.from and max >= step.at then return "now" end
  return "later"
end

-- The list: { { kind = "node", node, status } | { kind = "trainer", step, status } },
-- by skill. A trainer step sits at the cap it lifts, before what needs it.
-- second value: the row to look at first (your best skill-ups).
function Gather.Rows(def)
  local rank, max, bonus = Gather.Skill(def)
  local rows = {}
  for i, n in ipairs(def.gatherNodes) do
    rows[#rows + 1] = { kind = "node", node = n, status = Gather.Status(n, rank, bonus), at = n.skill, i = i + 10 }
  end
  for i, s in ipairs(Gather.RANKS) do
    rows[#rows + 1] = { kind = "trainer", step = s, status = Gather.RankStatus(s, rank, max), at = s.at, i = i }
  end
  table.sort(rows, function(a, b)
    if a.at ~= b.at then return a.at < b.at end
    return a.i < b.i
  end)
  local focus = 1
  if rank then
    for i, r in ipairs(rows) do
      if r.status == "now" or r.status == "orange" then focus = i break end
    end
  end
  return rows, focus, rank, max, bonus
end

function Gather.Side()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end

function Gather.Here()
  local z = GetRealZoneText and GetRealZoneText()
  return type(z) == "string" and not (issecretvalue and issecretvalue(z)) and z or nil
end

-- Trainers your side can use for a rank: where you are first, starting-zone
-- ones only for Apprentice.
function Gather.Trainers(def, step)
  local side, here, out = Gather.Side(), Gather.Here(), {}
  for i, t in ipairs(def.gatherTrainers or {}) do
    local mine = not side or t.side == "AH" or t.side == side
    if mine and (not t.junior or step.from == 0) then
      out[#out + 1] = { t = t, i = i, here = here ~= nil and t.zone == here }
    end
  end
  table.sort(out, function(a, b)
    if a.here ~= b.here then return a.here end
    return a.i < b.i
  end)
  return out
end

-- Where to level at your skill: zones, the skill it's good until. nil when
-- you don't have the profession or it's 300.
function Gather.LevelAt(def, rank)
  if not rank or rank >= 300 then return nil end
  local side = Gather.Side()
  for _, s in ipairs(def.gatherPath or {}) do
    if rank < s.to then return s.zones or s[side or "A"], s.to end
  end
end

-- A node's zones: best for leveling (not the other side's), and the rest
-- (the other side's last).
function Gather.SplitZones(node)
  local side = Gather.Side()
  local function theirs(z) local s = Gather.ZONE_SIDE[z] return s and side and s ~= side or false end
  local best, rest, enemy, isBest = {}, {}, {}, {}
  for _, z in ipairs(node.best or {}) do
    if not theirs(z) then best[#best + 1] = z isBest[z] = true end
  end
  for _, z in ipairs(node.zones) do
    if theirs(z) then enemy[#enemy + 1] = z elseif not isBest[z] then rest[#rest + 1] = z end
  end
  for _, z in ipairs(enemy) do rest[#rest + 1] = z end
  return best, rest
end

-- The right side for a row: title, and lines { text, right, color, here }
-- (color: a NyteCore color name).
function Gather.Detail(def, row)
  local lines = {}
  local function add(text, color, right, here)
    lines[#lines + 1] = { text = text, color = color, right = right, here = here }
  end
  if row.kind == "trainer" then
    local s = row.step
    add(s.from > 0 and ("Learn it from skill " .. s.from .. ". Raises your cap to " .. s.max .. ".")
      or ("Teaches you " .. def.name .. ", up to skill " .. s.max .. "."), "text")
    add("Costs " .. NP.Money(s.cost) .. " (less with reputation).", "textDim")
    if row.status == "done" then add("You already have this one.", "ok")
    elseif row.status == "now" then add("You can learn this now.", "ok") end
    add(" ")
    add("Trainers", "accent")
    for _, e in ipairs(Gather.Trainers(def, s)) do
      local t = e.t
      add(t.zone .. (t.place and (", " .. t.place) or ""), "text", t.name, e.here)
    end
    return s.name .. " " .. def.name, lines
  end
  local n = row.node
  if n.full and n.full > n.skill then
    add("Needs skill " .. n.skill .. " (" .. n.full .. " for the whole range).", "text")
  else
    add("Needs skill " .. n.skill .. ".", "text")
  end
  local top = n.full or n.skill
  if n.last then add("Stops giving skill-ups at " .. n.last .. ".", "textDim") end
  local function at(x, name) if x < 300 then return name .. " at " .. x end end
  local ups = {}
  for _, v in ipairs({ at(top + Gather.YELLOW, "yellow"), at(top + Gather.GREEN, "green"), at(top + Gather.GREY, "grey") }) do
    ups[#ups + 1] = v
  end
  if not n.last then add(#ups > 0 and ("Turns " .. table.concat(ups, ", ") .. ".") or "Gives skill-ups all the way to 300.", "textDim") end
  local price = NP.MarketData:Price(n.item)
  if price then
    local name = NP.GetItemInfo(n.item) or "Item"
    add(name .. ": " .. NP.Money(price) .. " each", "textDim")
  end
  if n.note then add(n.note, "textDim") end
  if n.spot then add(n.spot, "textDim") end
  local here = Gather.Here()
  local best, rest = Gather.SplitZones(n)
  local function zones(title, list)
    if #list == 0 then return end
    add(" ")
    add(title, "accent", "Levels")
    for _, z in ipairs(list) do
      local side = Gather.ZONE_SIDE[z]
      add(z .. (side == "A" and " (Alliance)" or side == "H" and " (Horde)" or ""), "text", Gather.ZONES[z] or "", here == z)
    end
  end
  zones("Best for leveling", best)
  zones(#best > 0 and "Also found in" or "Zones", rest)
  return n.name, lines
end

-- Has this character learned it (and is the guide on)?
function Gather.Has(id)
  local def = NP.professions[id]
  return def ~= nil and def.gatherNodes ~= nil and NP:ModuleEnabled("gather") and Gather.Skill(def) ~= nil
end

-- The first gathering profession you have, or nil.
function Gather.First()
  for _, e in ipairs(Gather.Professions()) do if Gather.Has(e[1]) then return e[1] end end
end

function Gather:Init()
  local function refresh() NP.BrowserWindow:Render() end
  NP:On("SKILL_LINES_CHANGED", refresh)
  NP:On("ZONE_CHANGED_NEW_AREA", refresh)
  -- what trainers really teach, for checking the list (log only)
  NP:On("TRAINER_SHOW", function()
    if not (NP.Log:Session() and GetNumTrainerServices and GetTrainerServiceInfo) then return end
    local npc = UnitGUID and tostring(UnitGUID("npc")) or nil
    C_Timer.After(1, function() -- the list arrives a moment after the window
      local names = {}
      for i = 1, math.min(GetNumTrainerServices() or 0, 8) do
        local name, kind, state = GetTrainerServiceInfo(i)
        names[#names + 1] = tostring(name) .. "/" .. tostring(state or kind)
      end
      NP.Log:Add("trainer", { npc = npc, zone = Gather.Here(), services = table.concat(names, ", ") })
    end)
  end)
end

-- id: "herbalism"... (nil: the one showing, or the first you have). Shows
-- it in the profession window, or closes that when it's already there.
function Gather:Toggle(id)
  if not NP:ModuleEnabled("gather") then
    NP.Print("the Gathering guide is off (/nyte > Prof).")
    return
  end
  local W = NP.BrowserWindow
  local now = W.frame and W.frame:IsShown() and W:Profession()
  id = id or (now and Gather.Has(now) and now) or Gather.First()
  if not id then NP.Print("you don't have Herbalism, Mining or Skinning.") return end
  if not Gather.Has(id) then NP.Print("you don't have " .. NP.professions[id].name .. ".") return end
  if now == id and W:InGuide(id) then W:Hide() else W:ShowGuide(id) end
end
