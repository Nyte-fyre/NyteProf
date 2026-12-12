-- gather_spec.lua: the gathering guide. Lists in order with the trainer
-- steps between, colors by skill, gloves, zones and trainers of a row, the
-- page inside the profession window (click, scroll, recipes button), only
-- the professions you have, /prof with only gathering professions.
local ROOT = (arg and arg[0] or ""):match("^(.*)/tests/[^/]*$") or "."
local M = dofile(ROOT .. "/tests/mock.lua")
local failures = 0
local function check(cond, msg)
  if not cond then failures = failures + 1 io.write("FAIL: " .. msg .. "\n") end
end

local S = { line = 182, rank = 130, max = 150, bonus = 0, zone = "Wetlands", side = "Alliance" }
_G.GetProfessions = function() if S.rank then return nil, 7 end end
_G.GetProfessionInfo = function(i) if i == 7 then return "Herbalism", 1, S.rank, S.max, 0, 0, S.line, S.bonus end end
_G.UnitFactionGroup = function() return S.side end
_G.GetRealZoneText = function() return S.zone end

local ns = M.loadToc(ROOT, "NyteProf")
M.fire("ADDON_LOADED", "NyteProf")
M.fire("PLAYER_LOGIN")
local G, W = ns.Gather, ns.GatherWindow
local herb = ns.professions.herbalism

-- the data: in skill order, every zone known, trainers complete
for _, e in ipairs(G.Professions()) do
  local def, last = ns.professions[e[1]], 0
  for _, n in ipairs(def.gatherNodes) do
    check(n.skill >= last and n.skill <= 300 and n.item and n.name, e[1] .. " in order: " .. n.name)
    check(#n.zones > 0 or n.note, n.name .. " says where")
    last = n.skill
    local seen = {}
    for _, z in ipairs(n.zones) do
      check(G.ZONES[z] or z == "Zephras Isle" or z == "Mount Hyjal" or z == "Riverglades", n.name .. ": zone " .. z)
      check(not seen[z], n.name .. ": " .. z .. " once")
      seen[z] = true
    end
  end
  for _, n in ipairs(def.gatherNodes) do
    local at = {}
    for _, z in ipairs(n.zones) do at[z] = true end
    for _, z in ipairs(n.best or {}) do check(at[z], n.name .. ": best zone " .. z .. " is in its zones") end
  end
  local to = 0
  for _, p in ipairs(def.gatherPath) do
    check(p.to > to and (p.zones or (p.A and p.H)), e[1] .. " path in order")
    to = p.to
  end
  check(to == 300, e[1] .. " path goes to 300")
  for _, t in ipairs(def.gatherTrainers) do check(t.side == "A" or t.side == "H" or t.side == "AH", t.name .. " side") end
end
check(#G.Professions() == 3 and #herb.gatherNodes == 30, "three professions, 30 herbs")

-- the order: trainers between what comes before and after their step
local function find(rows, name)
  for i, r in ipairs(rows) do if (r.node or r.step).name == name then return i, r end end
end
local rows, focus, rank = G.Rows(herb)
local bri, jour, str = find(rows, "Briarthorn"), find(rows, "Journeyman"), find(rows, "Stranglekelp")
check(bri == jour - 1 and str == jour + 1, "75 to 150 sits between Briarthorn (70) and Stranglekelp (85)")
check(find(rows, "Apprentice") == 1, "Apprentice first")
local king, exp, life = find(rows, "Kingsblood"), find(rows, "Expert"), find(rows, "Liferoot")
check(king == exp - 1 and life == exp + 1, "150 to 225 sits between Kingsblood (125) and Liferoot (150)")

-- colors at 130/150
local function status(name) return select(2, find(rows, name)).status end
check(rank == 130 and status("Liferoot") == "locked" and status("Kingsblood") == "orange", "locked and orange")
check(status("Mageroyal") == "green" and status("Briarthorn") == "yellow" and status("Peacebloom") == "grey", "yellow, green, grey")
check(status("Journeyman") == "done" and status("Expert") == "now" and status("Artisan") == "later", "trainer steps")
check((rows[focus].node or rows[focus].step).name == "Wild Steelbloom", "starts at the first sure skill-up: " .. (rows[focus].node or rows[focus].step).name)
-- gloves: you can pick it, and it's a sure skill-up
S.bonus = 20
rows = G.Rows(herb)
check(status("Liferoot") == "orange", "a bonus unlocks it")
S.bonus = 0
-- beasts: the band's hardest level counts
local beast = { skill = 110, full = 150 }
check(G.Status(beast, 100) == "locked" and G.Status(beast, 140) == "orange" and G.Status(beast, 180) == "yellow", "beast bands")
S.rank = nil
rows = G.Rows(herb)
check(status("Peacebloom") == "unknown" and status("Apprentice") == "now" and status("Expert") == "later", "without the profession")
S.rank = 130
rows = G.Rows(herb)

-- click a herb: its zones; click a trainer step: your side's trainers
local title, lines = G.Detail(herb, select(2, find(rows, "Kingsblood")))
local function line(text) for _, l in ipairs(lines) do if l.text:find(text, 1, true) or (l.right or ""):find(text, 1, true) then return l end end end
check(title == "Kingsblood" and line("Stranglethorn Vale") and line("Stranglethorn Vale").right == "30-45", "zones with levels")
check(line("Wetlands").here and not line("Ashenvale").here, "marks the zone you're in")
check(lines[6].text == "Best for leveling" or lines[5].text == "Best for leveling" or lines[4].text == "Best for leveling", "best zones first")
check(line("yellow at 150, green at 190, grey at 225"), "when it changes color")
title, lines = G.Detail(herb, select(2, find(rows, "Expert")))
check(title == "Expert Herbalism" and line("from skill 125") and line("Telurinon Moonshadow").here, "the trainer step")
check(line("Tannysa") and line("Flora Silverwind") and not line("Jandi") and not line("Nancy Songflower"), "your side and neutral, no starting-zone trainers")
S.side = "Horde"
title, lines = G.Detail(herb, select(2, find(rows, "Apprentice")))
check(line("Jandi") and line("Zor'la") and not line("Tannysa"), "Horde, and starting-zone ones for Apprentice")
S.side = "Alliance"

-- where to level, and the other side's zones
check(table.concat(G.LevelAt(herb, 75), ",") == "Silverpine Forest,Loch Modan,Darkshore" and select(2, G.LevelAt(herb, 75)) == 115, "level at 75")
check(G.LevelAt(ns.professions.mining, 70)[1] == "Wetlands" and G.LevelAt(herb, 300) == nil, "mining for your side; nothing at 300")
local best, rest = G.SplitZones(herb.gatherNodes[1])
check(best[1] == "Elwynn Forest" and rest[#rest] == "Silverpine Forest", "your starting zones first, theirs last: " .. best[1] .. "/" .. rest[#rest])
local poor = ns.professions.mining.gatherNodes[1]
check(poor.name == "Poor Copper Vein" and G.Status(poor, 10) == "orange" and G.Status(poor, 20) == "grey", "poor copper stops at 20")

-- inside the profession window
local B = ns.BrowserWindow
SlashCmdList.NYTEPROF("herb")
check(B.frame and B.frame.shown and W.frame.shown, "/prof herb: the guide in the profession window")
check(not _G.NyteProfGatherFrame, "no window of its own")
check(not B.frame.list.shown and not B.frame.detail.shown and not B.frame.search.shown and not B.frame.ad.shown, "in place of the recipe list")
check(B.frame.title.text == "Herbalism" and B.frame.skill.label.text == "130 / 150", "title and skill: " .. tostring(B.frame.skill.label.text))
check(W.frame.level.text == "Level now in: Hillsbrad Foothills, Stonetalon Mountains (to 170)", "where to level: " .. tostring(W.frame.level.text))
check(W.frame.detailTitle.text == "Wild Steelbloom", "something is selected: " .. tostring(W.frame.detailTitle.text))
W:SetOffset(0)
check(W.rows[1].text.text == "Trainer: Apprentice (to 75)" and W.rows[2].text.text == "Peacebloom", "top of the list")
W.rows[2].scripts.OnClick(W.rows[2])
check(W.frame.detailTitle.text == "Peacebloom", "click shows its detail")
W:SetOffset(999)
check(W.offset == #W.list - W.NUM_ROWS and W.rows[W.NUM_ROWS].text.text == "Marefoil", "scrolls to the end, not past it")
M.fire("SKILL_LINES_CHANGED")
check(W.frame.detailTitle.text == "Peacebloom" and W.offset == #W.list - W.NUM_ROWS, "a skill-up keeps your place")

-- only what you have
local profs = ns.BrowserData.Professions()
check(#profs == 1 and profs[1][1] == "herbalism", "the list has only Herbalism: " .. #profs)
local n0 = #M.printed
SlashCmdList.NYTEPROF("skinning")
check(table.concat(M.printed, " ", n0 + 1):find("you don't have Skinning", 1, true) and W.def.id == "herbalism", "/prof skinning without it")

-- with recipes read (camp items): a button switches, and back
check(not B.frame.mode.shown, "no recipes read: no button")
ns.db.char.recipes = { herbalism = { at = time(), count = 1, skill = 130, maxSkill = 150,
  list = { [1229705] = { name = "Incense Candle", r = { 2447, 1 } } } } }
B:Render()
check(B.frame.mode.shown and B.frame.mode.nyteText.text == "Recipes" and W.frame.shown, "recipes read: still the guide, with a button")
B.frame.mode.scripts.OnClick(B.frame.mode)
check(not W.frame.shown and B.frame.list.shown and B.frame.mode.nyteText.text == "Guide" and #B.list == 1, "its recipes")
B.frame.mode.scripts.OnClick(B.frame.mode)
check(W.frame.shown and not B.frame.list.shown, "and back to the guide")

-- a profession with recipes beside it: switching swaps the same window
ns.db.char.recipes.alchemy = { at = time(), count = 1, skill = 50, maxSkill = 75, list = { [2334] = { name = "Elixir", r = { 2447, 1 } } } }
B.picked = nil
ns.db.profile.browser.profession = "alchemy"
B:Render()
check(not W.frame.shown and B.frame.list.shown and B.frame.ad.shown and B.frame.title.text == "Alchemy", "Alchemy: the recipes")
local icons = B.frame.prof.icons
check(#icons == 2 and icons[1].shown and icons[2].shown, "an icon for each")
local function icon(id) for _, b in ipairs(icons) do if b.prof == id then return b end end end
check(icon("alchemy").icon.desaturated == false and icon("herbalism").icon.desaturated == true, "Alchemy's is lit")
icon("herbalism").scripts.OnClick(icon("herbalism"))
check(W.frame.shown and B.frame.title.text == "Herbalism" and icon("herbalism").icon.desaturated == false, "its icon shows Herbalism")
icon("alchemy").scripts.OnClick(icon("alchemy"))
check(not W.frame.shown and B.frame.title.text == "Alchemy" and B.frame.skill.label.text == "50 / 75", "and back to Alchemy")
SlashCmdList.NYTEPROF("herb")
check(W.frame.shown and B.frame.title.text == "Herbalism", "back to Herbalism in the same window")
SlashCmdList.NYTEPROF("herb")
check(not B.frame.shown, "again closes it")

-- icon order: main professions A to Z, then Cooking, Fishing, First Aid
for _, id in ipairs({ "firstaid", "tailoring", "cooking", "fishing", "enchanting" }) do
  ns.db.char.recipes[id] = { at = time(), count = 0, list = {} }
end
local order = {}
for _, e in ipairs(ns.BrowserData.Professions()) do order[#order + 1] = e[1] end
check(table.concat(order, " ") == "alchemy enchanting herbalism tailoring cooking fishing firstaid", "icon order: " .. table.concat(order, " "))

ns.db.char.recipes = {}
SlashCmdList.NYTEPROF("")
check(B.frame.shown and W.frame.shown, "/prof with only gathering professions")
SlashCmdList.NYTEPROF("")
check(not B.frame.shown, "/prof again closes it")
-- the game's own Herbalism tab, with "replace Blizzard's window" on
local PF = CreateFrame("Frame", "ProfessionsFrame", UIParent)
_G.ProfessionsFrame = PF
PF:Show()
_G.C_TradeSkillUI = { GetBaseProfessionInfo = function() return { professionID = 182, professionName = "Herbalism" } end,
  CloseTradeSkill = function() _G.C_TradeSkillUI.GetBaseProfessionInfo = function() end M.fire("TRADE_SKILL_CLOSE") end }
ns.db.profile.browser.replace = true
M.fire("TRADE_SKILL_SHOW")
M.runTimers()
check(B.frame.shown and W.frame.shown and B.hidden == PF and B.frame.blizz.shown, "Herbalism's tab: the guide in its place")
B.frame.close.scripts.OnClick(B.frame.close)
check(not B.frame.shown and B.hidden == nil, "X closes the profession too")
S.rank = nil
n0 = #M.printed
SlashCmdList.NYTEPROF("gather")
check(table.concat(M.printed, " ", n0 + 1):find("you don't have Herbalism, Mining or Skinning", 1, true) and not B.frame.shown, "none learned: says so")

-- the test log is off for a new player, and /prof log turns it on
check(NyteProfLogDB.on == false and #NyteProfLogDB.sessions == 0 and not ns.Log:Session(), "no log for a new player")
SlashCmdList.NYTEPROF("log")
check(NyteProfLogDB.on and ns.Log:Session() and #NyteProfLogDB.sessions == 1, "/prof log: on")
SlashCmdList.NYTEPROF("log")
check(NyteProfLogDB.on == false and #NyteProfLogDB.sessions == 0, "/prof log again: off and emptied")

check(#M.errors == 0, "no errors: " .. table.concat(M.errors, " | "))
return failures
