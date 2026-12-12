-- browser_spec.lua: the recipe Browser against the mock client: recipes
-- read from a fake profession window, grouping by slot, search, filters,
-- sorting, docking beside the profession window, craft and link.
local ROOT = (arg and arg[0] or ""):match("^(.*)/tests/[^/]*$") or "."
local M = dofile(ROOT .. "/tests/mock.lua")
local failures = 0
local function check(cond, msg)
  if not cond then failures = failures + 1 io.write("FAIL: " .. msg .. "\n") end
end

local S = { open = false, crafted = {}, bag = {} }
_G.UnitName = function(u) if u == "player" then return "Nyte" end end
_G.SpellIsTargeting = function() return #S.crafted > 0 end
local RECIPES = {
  [7418] = { name = "Enchant Bracer - Minor Health", diff = 3, desc = "Permanently enchant bracers to increase health by 5.", mats = { 10940, 1 } },
  [7457] = { name = "Enchant Bracer - Minor Stamina", diff = 1, desc = "Permanently enchant bracers to increase Stamina by 1.", mats = { 10940, 3 } },
  [7426] = { name = "Enchant Chest - Minor Absorption", diff = 0, desc = "Permanently enchant chest armor to absorb 10 damage.", mats = { 10940, 2, 10938, 1 } },
  [7421] = { name = "Runed Copper Rod", diff = 2, desc = "", mats = { 10940, 1 } },
}
_G.C_TradeSkillUI = {
  GetBaseProfessionInfo = function() if S.open then return { professionID = 333, professionName = "Enchanting", skillLevel = 75, maxSkillLevel = 150 } end end,
  IsTradeSkillReady = function() return true end,
  GetAllRecipeIDs = function() local t = {} for id in pairs(RECIPES) do t[#t + 1] = id end return t end,
  GetRecipeInfo = function(id)
    local r = RECIPES[id]
    return { learned = true, name = r.name, icon = 1000 + id, categoryID = 1, relativeDifficulty = r.diff }
  end,
  GetCategoryInfo = function() return { name = "Enchantments" } end,
  GetRecipeDescription = function(id) return RECIPES[id].desc end,
  GetRecipeSchematic = function(id)
    local slots, m = {}, RECIPES[id].mats
    for i = 1, #m, 2 do slots[#slots + 1] = { required = true, reagentType = 1, quantityRequired = m[i + 1], reagents = { { itemID = m[i] } } } end
    return { reagentSlotSchematics = slots, outputItemID = (id == 7421) and 6218 or nil }
  end,
  OpenTradeSkill = function(id) S.opened = id return true end,
  CraftRecipe = function(id, n) S.crafted[#S.crafted + 1] = id S.craftedN = S.craftedN or {} S.craftedN[#S.craftedN + 1] = n end,
}
M.itemDB[10940] = { "Strange Dust", 1, 1, 7, 0, 10, "" }
M.itemDB[10938] = { "Lesser Magic Essence", 2, 1, 7, 0, 10, "" }
C_Item.GetItemCount = function(id) return S.bag[id] or 0 end
local inserted
_G.ChatEdit_InsertLink = function(l) inserted = l return true end

local ns = M.loadToc(ROOT, "NyteProf")
M.fire("ADDON_LOADED", "NyteProf")
M.fire("PLAYER_LOGIN")
local W, Data = ns.BrowserWindow, ns.BrowserData

-- before any recipes: a clear message
SlashCmdList.NYTEPROF("browser")
check(W.frame and W.frame.shown, "/prof browser opens it")
check(W.frame.empty.text:find("No recipes read yet", 1, true), "empty message before recipes")
W:Hide()

-- the profession window opens: recipes read, browser docks beside it
local PF = CreateFrame("Frame", "ProfessionsFrame", UIParent)
S.open = true
M.fire("TRADE_SKILL_SHOW")
M.runTimers()
check(W.frame.shown and W.frame.docked and W.frame.points[1][2] == PF, "opens docked beside the profession window")
local sk = W.frame.skill
check(sk.label.text == "75 / 150" and sk.goal == 0.5 and sk.value == 0, "skill shown, the bar starts empty")
for _ = 1, 200 do if sk.scripts.OnUpdate then sk.scripts.OnUpdate(sk, 0.02) end end
check(sk.value == 0.5 and not sk.scripts.OnUpdate, "the bar fills to your skill and stops")
check(#W.allRows == 4 and #W.list == 4, "all recipes listed")

-- grouping
local groups = Data.Groups(W.allRows, ns:Profession("enchanting"))
check(table.concat(groups, ",") == "Bracer,Chest,Other", "groups by slot, Other last")
local rod
for _, r in ipairs(W.allRows) do if r.id == 7421 then rod = r end end
check(rod.group == "Other", "non-enchant recipe under Other")

-- search: name, effect text, several words
local function search(t) W.frame.search.editBox:SetText(t) W.frame.search.editBox.scripts.OnTextChanged(W.frame.search.editBox) end
search("stamina")
check(#W.list == 1 and W.list[1].id == 7457, "search by stat")
search("absorb")
check(#W.list == 1 and W.list[1].id == 7426, "search by effect text")
search("bracer health")
check(#W.list == 1 and W.list[1].id == 7418, "all words must match")
search("")
check(#W.list == 4, "clearing the search shows all")

-- filters
ns.db.profile.browser.group = "Bracer"
W:Render()
check(#W.list == 2, "slot filter")
ns.db.profile.browser.group = nil
ns.db.profile.browser.skillupsOnly = true
W:Render()
check(#W.list == 2, "skill-ups: orange and yellow only")
ns.db.profile.browser.skillupsOnly = false
S.bag[10940] = 2
W:Render()
ns.db.profile.browser.makeableOnly = true
W:Render()
check(#W.list == 2, "can make now (2 dust: the 1-dust recipes)")
ns.db.profile.browser.makeableOnly = false

-- sort by cost (no prices without Goonberg: names decide), by difficulty
ns.db.profile.browser.sort = "difficulty"
W:Render()
check(W.list[1].id == 7426, "difficulty sort: orange first")

-- select, favorite, link, craft
W.selected = 7426
W:Render()
check(W.current and W.current.id == 7426, "detail shows the selection")
check(W.frame.detail.mats.text:find("Lesser Magic Essence", 1, true), "detail lists materials")
W.ToggleFavorite()
ns.db.profile.browser.favoritesOnly = true
W:Render()
check(#W.list == 1 and W.list[1].id == 7426, "favorites filter")
ns.db.profile.browser.favoritesOnly = false
W.LinkRecipe(W.current)
check(inserted and inserted:find("|Henchant:7426|h", 1, true), "link built from the profession's link type")
W.Craft()
check(S.crafted[1] == 7426, "craft calls CraftRecipe while the profession is open")

-- profession closed: craft opens it, the browser closes with it (it opened with it)
S.open = false
PF:Hide()
M.fire("TRADE_SKILL_CLOSE")
check(not W.frame.shown and not W.frame.docked, "closes with the profession window")
W:Show()
W.selected = 7418
W:Render()
check(W.frame.detail.craft.nyteText.text == "Open Enchanting", "craft button opens the profession when closed")
W.Craft()
check(S.opened == 333, "opened Enchanting")
check(W.frame.footer.text:find("4 recipes", 1, true), "footer counts")

-- Replacing Blizzard's window: it stays open but invisible; ours takes over
-- like the game: closing fires TRADE_SKILL_CLOSE at once
C_TradeSkillUI.CloseTradeSkill = function()
  S.closedTS = (S.closedTS or 0) + 1
  S.open = false
  M.fire("TRADE_SKILL_CLOSE")
end
PF.SetScale = function(self, v) self.scaled = v end
PF.GetScale = function() return 1 end
PF.GetAlpha = function(self) return self.alpha or 1 end
PF.pts = { { "TOPLEFT", UIParent, "TOPLEFT", 16, -116 } }
PF.ClearAllPoints = function(self) self.pts = {} end
PF.SetPoint = function(self, ...) self.pts[#self.pts + 1] = { ... } end
PF.GetNumPoints = function(self) return #self.pts end
PF.GetPoint = function(self, i) return unpack(self.pts[i]) end
PF.GetRight = function(self) return self.pts[1] and self.pts[1][4] < 0 and self.pts[1][4] or 800 end
local function at(x) return #PF.pts == 1 and PF.pts[1][4] == x end
W:Hide()
ns.db.profile.browser.replace = true
S.open = true
PF:Show()
M.fire("TRADE_SKILL_SHOW")
M.runTimers()
check(W.frame.shown and not W.frame.docked, "replace: our window shows, not docked")
check(PF.alpha == 0 and at(-3000) and not PF.scaled and PF:IsShown(), "Blizzard's window parked off-screen, its size untouched, still open")
PF:ClearAllPoints() -- the game's panel layout moves it back in
PF:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -100)
check(at(-3000), "moved back in: parked again")
PF.alpha = 1
W.Watch(1)
check(PF.alpha == 0, "shown again: invisible again")
check(W.frame.blizz.shown, "\"Blizzard window\" button shown")
-- the button brings Blizzard's back for this time
W.frame.blizz.scripts.OnClick(W.frame.blizz)
check(PF.alpha == 1 and at(40) and not PF.scaled and W.frame.docked, "Blizzard's back, ours docked beside it")
S.open = false
PF:Hide()
M.fire("TRADE_SKILL_CLOSE")
check(not W.frame.shown, "closed with the profession")
-- next time it takes over again; closing ours closes the profession
S.open = true
PF:Show()
M.fire("TRADE_SKILL_SHOW")
M.runTimers()
check(PF.alpha == 0 and W.frame.shown, "taken over again next time")
W.frame.close.scripts.OnClick(W.frame.close)
check(S.closedTS == 1 and PF.alpha == 1 and at(40), "closing ours ends the profession and restores Blizzard's")
S.open = false
PF:Hide()
M.fire("TRADE_SKILL_CLOSE")
check(S.closedTS == 1, "no second close")
ns.db.profile.browser.replace = false

-- craft count box and the enchant target slot
S.open = true
PF:Show()
M.fire("TRADE_SKILL_SHOW")
M.runTimers()
W.selected = 7421 -- the rod: makes an item
W:Render()
check(W.frame.detail.count.shown and not W.frame.detail.target.shown, "count box for items")
local tipItem, tipSpell
local oldItem, oldSpell = rawget(GameTooltip, "SetItemByID"), rawget(GameTooltip, "SetSpellByID")
GameTooltip.SetItemByID = function(_, id) tipItem = id end
GameTooltip.SetSpellByID = function(_, id) tipSpell = id end
local hit = W.frame.detail.iconHit
hit.scripts.OnEnter(hit)
check(tipItem ~= nil and tipItem == ns.Recipes:Get("enchanting", 7421).o and not tipSpell, "hovering the picture: the item's tooltip")
W.frame.detail.count.editBox:SetText("3")
local n0 = #S.crafted
W.Craft(W.CraftCount())
check(S.craftedN and S.craftedN[#S.craftedN] == 3, "crafts the number in the box")
W.selected = 7418
W:Render()
check(W.frame.detail.target.shown and not W.frame.detail.count.shown, "enchant: item slot, no count")
tipItem = nil
hit.scripts.OnEnter(hit)
check(tipSpell == 7418 and not tipItem, "an enchant: its own tooltip")
GameTooltip.SetItemByID, GameTooltip.SetSpellByID = oldItem, oldSpell

-- /prof: opens the profession you used last, closes it when open; the deals button
check(ns.db.char.lastProfession == "enchanting", "last profession remembered")
check(W.frame.salvage.shown and W.frame.salvage.nyteText.text == "Disenchant deals", "Enchanting's window has the deals button")
S.opened = nil
local wasOpen = S.open
S.open = false
check(ns.OpenMainProfession() == "enchanting" and S.opened == 333, "/prof opens Enchanting")
S.open = true
local closes = S.closedTS or 0
check(ns.OpenMainProfession() == "closed" and S.closedTS == closes + 1, "/prof again closes it")
S.open = wasOpen

-- "can u enchant this [item]?": the enchants for its slot, best first
local sent = {}
_G.SendChatMessage = function(t, kind, _, to) sent[#sent + 1] = { t = t, to = to } end
M.itemDB[5000] = { "Test Bracers", 2, 20, 4, 0, 100, "INVTYPE_WRIST" }
M.itemDB[5001] = { "Test Staff", 2, 20, 2, 0, 100, "INVTYPE_2HWEAPON" }
C_Item.GetItemStats = function(link)
  if link:find("item:5000", 1, true) then return { ITEM_MOD_STAMINA_SHORT = 3 } end
  return {}
end
ns.CustomersQueue.WHISPER_BURST = 1000
M.fire("CHAT_MSG_WHISPER", M.link(5000) .. "can u enchant this?", "Pookah")
check(sent[1] and sent[1].t:find("^For .*Test Bracers.* I can do: 1%) Bracer %- Minor Stamina  2%) Bracer %- Minor Health$"), "bracer enchants offered, stamina first: " .. tostring(sent[1] and sent[1].t))
local nq = #ns.CustomersQueue.list
M.fire("CHAT_MSG_WHISPER", "1", "Pookah")
local last = ns.CustomersQueue.list[#ns.CustomersQueue.list]
check(#ns.CustomersQueue.list == nq + 1 and last.recipeID == 7457, "answer 1: Minor Stamina requested")
M.fire("CHAT_MSG_WHISPER", "enchant " .. M.link(5001) .. " pls", "Other")
check(sent[#sent].t:find("don't have enchanting recipes for that slot", 1, true), "no recipes for the slot: said so")
M.fire("CHAT_MSG_WHISPER", "nice " .. M.link(5000), "Third")
check(sent[#sent].to ~= "Third", "an item link without the keyword is ignored")

-- the scrollbar: clicking / dragging it scrolls
local fake = {}
for i = 1, 60 do fake[i] = { id = 90000 + i, name = "Fake " .. i } end
W.list = fake
local tr = W.frame.track
tr.GetTop = function() return 400 end
tr.GetBottom = function() return 40 end
tr.GetEffectiveScale = function() return 1 end
_G.GetCursorPosition = function() return 0, 220 end -- halfway down
W.frame.grab.scripts.OnMouseDown(W.frame.grab)
check(W.offset == 20, "click halfway: halfway through the list (" .. tostring(W.offset) .. ")")
_G.GetCursorPosition = function() return 0, 10 end -- below the bottom
W.frame.grab.scripts.OnUpdate(W.frame.grab)
check(W.offset == 40, "drag to the bottom: last page (" .. tostring(W.offset) .. ")")
W.frame.grab.scripts.OnMouseUp(W.frame.grab)
_G.GetCursorPosition = function() return 0, 400 end
W.frame.grab.scripts.OnUpdate(W.frame.grab)
check(W.offset == 40, "no scrolling after the button is let go")

check(#M.errors == 0, "no errors: " .. table.concat(M.errors, " | "))
return failures
