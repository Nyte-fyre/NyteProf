-- plan_spec.lua: the Shopping list (recipes from two professions, the
-- materials together, what's missing and its cost, "you make it" from
-- another profession, Craft next, a craft taking one off), the Browser's
-- Add to list and cheapest skill-up sort, and the Farming tracker (loot
-- lines, materials only, gold per hour without the long gaps, pause).
local ROOT = (arg and arg[0] or ""):match("^(.*)/tests/[^/]*$") or "."
local M = dofile(ROOT .. "/tests/mock.lua")
local failures = 0
local function check(cond, msg)
  if not cond then failures = failures + 1 io.write("FAIL: " .. msg .. "\n") end
end

local PANTS, PANTS_ITEM, BAR, ORE, SMELT = 2662, 2852, 2840, 2770, 2657
local S = { open = nil, crafted = {}, bag = {}, now = 5000 }
_G.UnitName = function(u) if u == "player" then return "Nyte" end end
_G.SpellIsTargeting = function() return false end
_G.time = function() return S.now end
_G.LOOT_ITEM_SELF = "You receive loot: %s."
_G.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
local PROFS = {
  [164] = { name = "Blacksmithing", recipes = {
    [PANTS] = { name = "Copper Chain Pants", out = PANTS_ITEM, mats = { BAR, 4 }, diff = 1 } } },
  [186] = { name = "Mining", recipes = {
    [SMELT] = { name = "Smelt Copper", out = BAR, mats = { ORE, 1 }, diff = 0 } } },
}
local function cur() return S.open and PROFS[S.open] end
_G.C_TradeSkillUI = {
  GetBaseProfessionInfo = function()
    if S.open then return { professionID = S.open, professionName = PROFS[S.open].name, skillLevel = 50, maxSkillLevel = 75 } end
  end,
  IsTradeSkillReady = function() return true end,
  GetAllRecipeIDs = function() local t = {} for id in pairs(cur().recipes) do t[#t + 1] = id end return t end,
  GetRecipeInfo = function(id) local r = cur().recipes[id] return { learned = true, name = r.name, categoryID = 1, relativeDifficulty = r.diff } end,
  GetCategoryInfo = function() return { name = "Stuff" } end,
  GetRecipeSchematic = function(id)
    local r = cur().recipes[id]
    return { outputItemID = r.out, quantityMin = 1, quantityMax = 1,
      reagentSlotSchematics = { { required = true, reagentType = 1, quantityRequired = r.mats[2], reagents = { { itemID = r.mats[1] } } } } }
  end,
  OpenTradeSkill = function(id) S.opened = id return true end,
  CraftRecipe = function(id, n) S.crafted[#S.crafted + 1] = { id, n } end,
}
M.itemDB[BAR] = { "Copper Bar", 1, 1, 7, 0, 10, "" }
M.itemDB[ORE] = { "Copper Ore", 1, 1, 7, 0, 10, "" }
M.itemDB[PANTS_ITEM] = { "Copper Chain Pants", 1, 1, 4, 0, 10, "" }
M.itemDB[3000] = { "Peacebloom", 1, 1, 7, 0, 10, "" }
M.itemDB[3001] = { "Linen Shirt", 1, 1, 4, 0, 10, "" }
C_Item.GetItemCount = function(id, bank) return (S.bag[id] or 0) + (bank and (S.bank or {})[id] or 0) end
_G.GoonbergTerminal = {
  db = {}, Realm = function() return { items = {} } end,
  ValuePrice = function(_, id)
    if id == BAR then return 500 end
    if id == 3000 then return 2000 end
  end,
  Crafting = { ReagentPrice = function(_, id) if id == BAR then return 400, "ah" end end,
    Evaluate = function() return { noSell = true } end },
}

local ns = M.loadToc(ROOT, "NyteProf")
M.fire("ADDON_LOADED", "NyteProf")
M.fire("PLAYER_LOGIN")
local Plan, PW, Farm, FW = ns.Plan, ns.PlanWindow, ns.Farm, ns.FarmWindow
check(Plan and PW and Farm and FW, "modules loaded")

-- read both professions
S.open = 186 M.fire("TRADE_SKILL_SHOW") M.fire("TRADE_SKILL_CLOSE")
S.open = 164 M.fire("TRADE_SKILL_SHOW") M.fire("TRADE_SKILL_CLOSE")
S.open = nil

check(not Plan:Add("blacksmithing", 9999, 1), "unknown recipe not added")
check(Plan:Add("blacksmithing", PANTS, 2), "recipe added")
Plan:Add("blacksmithing", PANTS, 1)
check(#Plan.List() == 1 and Plan.List()[1].count == 3, "same recipe merged (3)")

S.bag[BAR] = 4
S.bank = { [BAR] = 2 }
local mats, totals = Plan:Shopping()
local bar = mats[1]
check(bar and bar.id == BAR and bar.need == 12 and bar.have == 4 and bar.missing == 8, "12 bars needed, 8 missing")
check(bar.bank == 2, "bank count shown")
check(bar.cost == 3200 and totals.cost == 3200 and totals.missing == 1, "missing bars priced (8 x 40s)")
check(bar.make and bar.make.prof == "mining" and bar.make.id == SMELT, "bars: you make them (Mining)")

-- Craft next: open Blacksmithing first, then one craft (4 bars = 1 pants)
local e, action = Plan:Next()
check(e and action == "open", "craft next opens the profession")
Plan:CraftNext()
check(S.opened == 164, "opened Blacksmithing")
S.open = 164
e, action = Plan:Next()
local _, _, n = Plan:Next()
check(action == "craft" and n == 1, "craft next makes what the bars allow (1)")
Plan:CraftNext()
check(S.crafted[1] and S.crafted[1][1] == PANTS and S.crafted[1][2] == 1, "CraftRecipe(pants, 1)")
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", PANTS)
check(Plan.List()[1].count == 2, "a finished craft comes off the list")
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 12345)
check(Plan.List()[1].count == 2, "other spells don't")

-- the window
SlashCmdList.NYTEPROF("list")
check(PW.frame and PW.frame:IsShown(), "/prof list opens the shopping list")
check(PW.crafts[1]:IsShown() and PW.crafts[1].text.text:find("2x Copper Chain Pants", 1, true), "craft row shows 2x")
check(PW.mats[1]:IsShown() and PW.mats[1].text.text:find("Copper Bar", 1, true), "material row shows bars")
check(PW.frame.total.text:find("Still to buy", 1, true), "total line")
check(PW.frame.craftNext.nyteText.text:find("Craft: Copper Chain Pants", 1, true), "craft next button names the recipe")
PW.mats[1].scripts.OnEnter(PW.mats[1])
local tipText = table.concat(GameTooltip.lines, "\n")
check(tipText:find("Smelt Copper", 1, true), "tooltip says you can make it")
PW.frame:Hide()

-- AH opens with bars missing: the list docks beside it
local ah = M.makeAH()
ah:Show()
M.fire("AUCTION_HOUSE_SHOW")
M.runTimers()
check(PW.frame:IsShown() and PW.frame.docked, "list opens docked at the AH")
PW.mats[1].scripts.OnClick(PW.mats[1])
check(M.searches[#M.searches] == "Copper Bar", "click searches the AH")
ah:Hide()
M.fire("AUCTION_HOUSE_CLOSED")
check(not PW.frame:IsShown(), "closes with the AH")

-- -/x
Plan:Bump(1, -2)
check(#Plan.List() == 0, "down to 0 removes it")

-- Browser: Add to list and skill-up sort
local BW, Data = ns.BrowserWindow, ns.BrowserData
BW:Show()
BW.selected = PANTS
BW:Render()
check(BW.frame.detail.add:IsShown(), "Add to list button shown")
BW.AddToList(1)
check(#Plan.List() == 1 and Plan.List()[1].id == PANTS, "Add to list adds the recipe")
BW:ShowDetail()
check(BW.frame.detail.add.nyteText.text:find("On list: 1", 1, true), "button shows how many are on the list")
local rows = { { name = "a", cost = 100, diff = 1 }, { name = "b", cost = 80, diff = 0 }, { name = "c", cost = 10, diff = 3 } }
for _, r in ipairs(rows) do r.r = {} r.mats = {} end
for _, r in ipairs(rows) do r.perPoint = Data.POINTS[r.diff] and r.cost / Data.POINTS[r.diff] or nil end
Data.Sort(rows, "skillup")
check(rows[1].name == "b" and rows[2].name == "a" and rows[3].name == "c", "cheapest skill point first, grey last")
local real = Data.Rows("blacksmithing")
Data.Enrich(real[1])
check(real[1].perPoint and math.abs(real[1].perPoint - 1600 / 0.6) < 0.01, "per-point cost on a yellow recipe")

-- Farming
check(Farm.ParseLoot("You receive loot: |cffffffff|Hitem:3000::::|h[Peacebloom]|h|rx3.") == 3000, "multi loot parsed")
local id, q = Farm.ParseLoot("You receive loot: |cffffffff|Hitem:3000::::|h[Peacebloom]|h|rx3.")
check(q == 3, "count parsed")
id, q = Farm.ParseLoot("You receive loot: |cffffffff|Hitem:3000::::|h[Peacebloom]|h|r.")
check(id == 3000 and q == 1, "single loot parsed")
check(Farm.ParseLoot("Bob receives loot: |cffffffff|Hitem:3000::::|h[Peacebloom]|h|r.") == nil, "someone else's loot ignored")

local function loot(itemID, qty)
  local l = "|cffffffff|Hitem:" .. itemID .. "::::|h[x]|h|r"
  M.fire("CHAT_MSG_LOOT", qty and ("You receive loot: " .. l .. "x" .. qty .. ".") or ("You receive loot: " .. l .. "."))
end
loot(3000, 2)                 -- t=5000
S.now = 5000 + 240 loot(3000)  -- +4 min
S.now = 5240 + 1200 loot(3000) -- 20 min gap: not counted
S.now = 6440 + 60 loot(3001) -- a shirt: not a material
local s = Farm:Summary()
check(#s.items == 1 and s.items[1].qty == 4, "4 Peacebloom counted, the shirt not")
check(s.active == 240, "only the 4 minutes of farming count (" .. tostring(s.active) .. ")")
check(math.abs(s.total - 4 * 2000 * 0.95) < 0.01, "worth after the AH cut")
check(s.perHour and math.abs(s.perHour - s.total * 15) < 0.01, "gold per hour over the active time")
Farm:Pause()
S.now = S.now + 60 loot(3000)
check(Farm:Summary().items[1].qty == 4, "paused: nothing counted")
Farm:Pause()
SlashCmdList.NYTEPROF("farm")
check(FW.frame and FW.frame:IsShown() and FW.rows[1]:IsShown(), "/prof farm opens the tracker")
check(FW.frame.rate.text:find("/ hour", 1, true), "rate shown")
Farm:Reset()
FW:Render()
check(#Farm:Summary().items == 0 and FW.frame.empty:IsShown(), "reset clears the session")
ns.db.profile.farm.allLoot = true
loot(3001)
check(#Farm:Summary().items == 1, "count every item option")

check(#M.errors == 0, "no errors: " .. table.concat(M.errors, " | "))
return failures
