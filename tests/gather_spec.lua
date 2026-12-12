-- gather_spec.lua: the gathering guide. Lists in order with the trainer
-- steps between, colors by skill, gloves, zones and trainers of a row, the
-- window (tabs, click, scroll), /prof with only gathering professions.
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
      check(G.ZONES[z] or z == "Zephras Isle" or z == "Mount Hyjal", n.name .. ": zone " .. z)
      check(not seen[z], n.name .. ": " .. z .. " once")
      seen[z] = true
    end
  end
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
check(line("yellow at 150, green at 190, grey at 225"), "when it changes color")
title, lines = G.Detail(herb, select(2, find(rows, "Expert")))
check(title == "Expert Herbalism" and line("from skill 125") and line("Telurinon Moonshadow").here, "the trainer step")
check(line("Tannysa") and line("Flora Silverwind") and not line("Jandi") and not line("Nancy Songflower"), "your side and neutral, no starting-zone trainers")
S.side = "Horde"
title, lines = G.Detail(herb, select(2, find(rows, "Apprentice")))
check(line("Jandi") and line("Zor'la") and not line("Tannysa"), "Horde, and starting-zone ones for Apprentice")
S.side = "Alliance"

-- the window
SlashCmdList.NYTEPROF("herb")
check(W.frame and W.frame.shown, "/prof herb opens it")
check(W.frame.skill.text == "Herbalism 130 / 150", "your skill: " .. tostring(W.frame.skill.text))
check(W.frame.detailTitle.text == "Wild Steelbloom", "something is selected: " .. tostring(W.frame.detailTitle.text))
W:SetOffset(0)
check(W.rows[1].text.text == "Trainer: Apprentice (to 75)" and W.rows[2].text.text == "Peacebloom", "top of the list")
W.rows[2].scripts.OnClick(W.rows[2])
check(W.frame.detailTitle.text == "Peacebloom", "click shows its detail")
W:SetOffset(999)
check(W.offset == #W.list - W.NUM_ROWS and W.rows[W.NUM_ROWS].text.text == "Marefoil", "scrolls to the end, not past it")
M.fire("SKILL_LINES_CHANGED")
check(W.frame.detailTitle.text == "Peacebloom" and W.offset == #W.list - W.NUM_ROWS, "a skill-up keeps your place")
for _, b in ipairs(W.tabs) do if b.id == "skinning" then b.scripts.OnClick(b) end end
check(W.def.id == "skinning" and W.frame.skill.text == "You don't have Skinning." and W.frame.detailTitle.text ~= "", "the Skinning tab")
W:Hide()
SlashCmdList.NYTEPROF("mining")
check(W.def.id == "mining" and W.frame.shown and W.frame.detailTitle.text ~= "", "another profession after closing")
SlashCmdList.NYTEPROF("mining")
check(not W.frame.shown, "again closes it")
SlashCmdList.NYTEPROF("")
check(W.frame.shown, "/prof with only gathering professions")

check(#M.errors == 0, "no errors: " .. table.concat(M.errors, " | "))
return failures
