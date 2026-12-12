-- crafting_spec.lua: a crafted-item profession (Blacksmithing) end to end
-- against the mock client: recipes read with their output item, "bs
-- [item]" and "bs [recipe]" requests, links of other professions ignored,
-- craft -> put in trade -> done, and the Browser's profit from Goonberg's
-- crafting prices.
local ROOT = (arg and arg[0] or ""):match("^(.*)/tests/[^/]*$") or "."
local M = dofile(ROOT .. "/tests/mock.lua")
_G.NyteProfLogDB = { on = true } -- the test log (off for players)
local failures = 0
local function check(cond, msg)
  if not cond then failures = failures + 1 io.write("FAIL: " .. msg .. "\n") end
end

local PANTS, PANTS_ITEM, BAR = 2662, 2852, 2840 -- Copper Chain Pants, made from Copper Bar x4
local S = { party = {}, whispers = {}, invites = {}, crafted = {}, profOpen = false, bag = {}, myTrade = {} }
_G.UnitName = function(u)
  if u == "player" then return "Nyte" end
  if u == "NPC" then return S.tradePartner end
end
_G.Ambiguate = function(name) return (name:gsub("%-.*$", "")) end
_G.UnitInParty = function(n) return S.party[n] end
_G.UnitInRaid = function() return nil end
_G.IsInGroup = function() return false end
_G.C_PartyInfo = { InviteUnit = function(n) S.invites[#S.invites + 1] = n end }
_G.SendChatMessage = function(text, kind, _, to) S.whispers[#S.whispers + 1] = { text = text, to = to } end
_G.SpellIsTargeting = function() return false end
_G.ERR_TRADE_COMPLETE = "Trade complete."
_G.GetTradeTargetItemInfo = function() end
_G.GetTradeTargetItemLink = function() end
_G.GetTradePlayerItemLink = function(slot)
  local id = S.myTrade[slot]
  return id and ("|cffffffff|Hitem:" .. id .. "::::|h[x]|h|r")
end
_G.ClearCursor = function() S.cursor = nil end
C_Container.PickupContainerItem = function(bag, slot) S.cursor = M.contents[bag .. ":" .. slot] and M.contents[bag .. ":" .. slot][1] end
_G.ClickTradeButton = function(slot) S.myTrade[slot] = S.cursor S.cursor = nil end
_G.C_TradeSkillUI = {
  GetBaseProfessionInfo = function() if S.profOpen then return { professionID = 164, professionName = "Blacksmithing", skillLevel = 50, maxSkillLevel = 75 } end end,
  IsTradeSkillReady = function() return true end,
  GetAllRecipeIDs = function() return { PANTS } end,
  GetRecipeInfo = function() return { learned = true, name = "Copper Chain Pants", categoryID = 5, relativeDifficulty = 1 } end,
  GetCategoryInfo = function() return { name = "Armor" } end,
  GetRecipeSchematic = function()
    return { outputItemID = PANTS_ITEM, quantityMin = 1, quantityMax = 1,
      reagentSlotSchematics = { { required = true, reagentType = 1, quantityRequired = 4, reagents = { { itemID = BAR } } } } }
  end,
  OpenTradeSkill = function(id) S.opened = id return true end,
  CraftRecipe = function(id, n) S.crafted[#S.crafted + 1] = { id, n } end,
}
M.itemDB[BAR] = { "Copper Bar", 1, 1, 7, 0, 10, "" }
M.itemDB[PANTS_ITEM] = { "Copper Chain Pants", 1, 1, 7, 0, 10, "" }
C_Item.GetItemCount = function(id) return S.bag[id] or 0 end

-- Goonberg's crafting maths, as NyteProf calls it
_G.GoonbergTerminal = {
  db = {}, Realm = function() return { items = {} } end,
  ValuePrice = function(_, id) if id == BAR then return 500 end end,
  Crafting = {
    ReagentPrice = function(_, id, qty) if id == BAR then return 400, "ah" end end,
    Evaluate = function(_, rec)
      if rec.o ~= PANTS_ITEM then return { noSell = true } end
      local cost = 1600
      local sell = 3000 * (rec.n or 1) * 0.95
      return { cost = cost, unit = 3000, sell = sell, profit = sell - cost, complete = true }
    end,
  },
}

local ns = M.loadToc(ROOT, "NyteProf")
M.fire("ADDON_LOADED", "NyteProf")
M.fire("PLAYER_LOGIN")
local Q, W, R, C = ns.CustomersQueue, ns.CustomersWindow, ns.Recipes, ns.Customers
Q.WHISPER_BURST = 1000 -- the clock doesn't move here; the limit gets its own test below
check(ns:Profession("blacksmithing") and ns:Profession("blacksmithing").service.kind == "craft", "Blacksmithing registered with the craft service")
check(#ns.professionOrder >= 13, "every profession registered")

local ITEM_LINK = "|cffffffff|Hitem:" .. PANTS_ITEM .. "::::|h[Copper Chain Pants]|h|r"
local RECIPE_LINK = "|cffffd000|Henchant:" .. PANTS .. "|h[Blacksmithing: Copper Chain Pants]|h|r"

-- Not a blacksmith yet (recipes never read): "bs" requests are ignored
M.fire("CHAT_MSG_WHISPER", "bs " .. RECIPE_LINK, "Buyer")
check(#Q.list == 0, "no requests for a profession this character hasn't read")

-- Reading the profession window keeps the output item
S.profOpen = true
M.fire("TRADE_SKILL_SHOW")
local entry = R:Get("blacksmithing", PANTS)
check(entry and entry.o == PANTS_ITEM and entry.n == nil, "recipe read with its output item")
check(R:FindByOutput("blacksmithing", PANTS_ITEM) == PANTS, "recipe found by the item it makes")

-- "bs [the item]" matches the recipe that makes it
M.fire("CHAT_MSG_WHISPER", "can someone bs " .. ITEM_LINK .. "?", "Buyer")
check(#Q.list == 1 and Q.list[1].recipeID == PANTS and Q.list[1].prof == "blacksmithing", "item link request matched to the recipe")
-- the recipe link is the same request
M.fire("CHAT_MSG_WHISPER", "blacksmith " .. RECIPE_LINK, "Buyer")
check(#Q.list == 1, "recipe link merged with the item request")
-- a Blacksmithing link with the enchanting keyword isn't an enchant
M.fire("CHAT_MSG_WHISPER", "ench " .. RECIPE_LINK, "Other")
check(#Q.list == 1, "another profession's link ignored")
-- an item nobody here makes
M.fire("CHAT_MSG_WHISPER", "bs |cffffffff|Hitem:9999::::|h[Arcanite Reaper]|h|r", "Other")
check(#Q.list == 1, "item that no known recipe makes ignored")

-- the new request got the materials whispered back
local quote = {}
for _, w in ipairs(S.whispers) do if w.to == "Buyer" then quote[#quote + 1] = w.text end end
check(quote[1] and quote[1]:find("^Copper Chain Pants: 4x ") and quote[1]:find("About ", 1, true), "materials and price whispered: " .. tostring(quote[1]))
check(quote[#quote] == "Trade me the materials and I'll make it.", "quote ends with what to do")
check(#quote == 2, "one quote for the merged request (" .. #quote .. ")")
check(ns.Customers and Q.list[1].mode == "them", "quoted request: they supply")

-- typed names, no link: "bs copper chain" finds the recipe
M.fire("CHAT_MSG_WHISPER", "bs copper chain pls", "Typer")
check(#Q.list == 2 and Q.list[2].recipeID == PANTS and Q.list[2].short == "Typer", "typed recipe name matched")
Q:Remove(Q.list[2])
-- the keyword must start a typed request, and the words must match
M.fire("CHAT_MSG_WHISPER", "my bs copper chain", "Typer2")
M.fire("CHAT_MSG_WHISPER", "bs mithril spurs", "Typer3")
M.fire("CHAT_MSG_GUILD", "bs later guys", "Typer4")
check(#Q.list == 1, "no request from loose chatter")
check(#R:Search("blacksmithing", "coppers chains pant") == 1, "plurals match")
-- a whisper that matches nothing gets told so; the reply doesn't come back as a request
local nW = #S.whispers
M.fire("CHAT_MSG_WHISPER", "bs mithril spurs", "Typer5")
check(#S.whispers == nW + 1 and S.whispers[#S.whispers].text:find("mithril spurs", 1, true), "no-match reply")
check(Q:JustSent(S.whispers[#S.whispers].text), "own reply remembered")
-- "Which one?" and the answer, without a keyword
local saved = R:Get("blacksmithing", PANTS)
local store = ns.db.char.recipes.blacksmithing.list
store[90001] = { name = "Copper Chain Belt", r = {} }
store[90002] = { name = "Copper Chain Boots", r = {} }
store[90003] = { name = "Copper Chain Vest", r = {} }
nW = #S.whispers
M.fire("CHAT_MSG_WHISPER", "bs copper chain", "Asker")
check(S.whispers[nW + 1] and S.whispers[nW + 1].text:find("^Which one%? 1%) Copper Chain Belt"), "numbered which: " .. tostring(S.whispers[nW + 1] and S.whispers[nW + 1].text))
local before = #Q.list
M.fire("CHAT_MSG_WHISPER", "boots", "Asker")
check(#Q.list == before + 1 and Q.list[#Q.list].recipeID == 90002, "answered by name")
Q:Remove(Q.list[#Q.list])
M.fire("CHAT_MSG_WHISPER", "bs copper chain", "Asker2")
M.fire("CHAT_MSG_WHISPER", "4", "Asker2")
check(#Q.list == before + 1 and Q.list[#Q.list].recipeID == 90003, "answered by number")
Q:Remove(Q.list[#Q.list])
M.fire("CHAT_MSG_WHISPER", "lol ok", "Asker2")
check(#Q.list == before, "chatter after an answer isn't a request")
store[90001], store[90002], store[90003] = nil, nil, nil
check(R:Search("blacksmithing", "chain")[1] and #R:Search("blacksmithing", "xx") == 0, "search needs a 3-letter word")
check(ns.CustomersQueue.PlainMoney(12345) == "1g 23s" and ns.CustomersQueue.PlainMoney(4050) == "40s 50c", "plain money")

local req = Q.list[1]
local tradeItems = { [1] = { BAR, 1, "Copper Bar" } }
local oldInfo, oldLink = GetTradeTargetItemInfo, GetTradeTargetItemLink
_G.GetTradeTargetItemInfo = function(slot) local t = tradeItems[slot] if t then return t[3], nil, t[2] end end
_G.GetTradeTargetItemLink = function(slot) local t = tradeItems[slot] if t then return "|cffffffff|Hitem:" .. t[1] .. "::::|h[" .. t[3] .. "]|h|r" end end
-- a short materials trade (1 of 4 bars): "Still need" in chat and to them
S.tradePartner = "Buyer"
M.fire("TRADE_SHOW")
M.fire("TRADE_TARGET_ITEM_CHANGED", 1)
check(W.icon.reason == "Still need: 3x Copper Bar.", "icon says what's still missing: " .. tostring(W.icon.reason))
local b0, w0 = #M.printed, #S.whispers
M.fire("UI_INFO_MESSAGE", 0, "Trade complete.")
M.fire("TRADE_CLOSED")
M.runTimers()
local said0 = table.concat(M.printed, " | ", b0 + 1)
check(said0:find("Received 1x", 1, true) and said0:find("Still need: 3x |cffffffff|Hitem:" .. BAR, 1, true), "still need in chat: " .. said0)
check(S.whispers[w0 + 1] and S.whispers[w0 + 1].text:find("^Still need: 3x .* for Copper Chain Pants%.$") and S.whispers[w0 + 1].to == "Buyer", "still need whispered")
check(req.received[BAR] == 1 and not req.matsIn, "1 bar counted")

-- the rest (3 bars): the icon shows (dimmed), and chat says what came
tradeItems[1] = { BAR, 3, "Copper Bar" }
S.tradePartner = "Buyer"
M.fire("TRADE_SHOW")
M.fire("TRADE_TARGET_ITEM_CHANGED", 1)
check(W.icon and W.icon:IsShown() and W.icon.castMode == "off", "trade icon up, waiting")
local before = #M.printed
M.fire("UI_INFO_MESSAGE", 0, "Trade complete.")
M.fire("TRADE_CLOSED")
M.runTimers()
local said = table.concat(M.printed, " | ", before + 1)
check(said:find("Received 3x |cffffffff|Hitem:" .. BAR, 1, true) and said:find("from Buyer", 1, true), "received line: " .. said)
check(said:find("That's everything for Copper Chain Pants", 1, true) and req.matsIn, "materials all in")
check(not W.icon:IsShown(), "icon gone after the trade")
_G.GetTradeTargetItemInfo, _G.GetTradeTargetItemLink = oldInfo, oldLink

W:Show()
-- not enough bars: nothing to do
W:Refresh()
check(W.frame.cast.castMode == "off" and W.frame.status.text:find("their materials", 1, true), "waits for materials")
-- bars in bags: the button crafts (no trade needed)
S.bag[BAR] = 4
M.fire("BAG_UPDATE_DELAYED")
check(Q:ActionRequest() == req and W.frame.cast.castMode == "lua" and W.frame.cast.action == "craft", "button crafts when the materials are there")
check(W.frame.cast:GetAttribute("type") == nil, "craft button runs no secure macro")
W.PreCast(W.frame.cast)
check(S.crafted[1] and S.crafted[1][1] == PANTS and S.crafted[1][2] == 1, "PreClick crafted one")
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", PANTS)
check(req.crafted, "craft seen")
-- the item is in the bags now; not trading yet
S.bag[BAR] = 0
S.bag[PANTS_ITEM] = 1
M.contents["0:3"] = { PANTS_ITEM, 1 }
M.fire("BAG_UPDATE_DELAYED")
check(W.frame.cast.castMode == "off" and W.frame.status.text:find("waiting for Buyer", 1, true), "made: waits for the trade")

-- trade: put it in
S.tradePartner = "Buyer"
M.fire("TRADE_SHOW")
check(W.frame.cast.castMode == "lua" and W.frame.cast.action == "place", "button puts the item in the trade")
check(W.icon:IsShown() and W.icon.castMode == "lua" and W.icon.action == "place", "trade icon puts it in too")
W.PreCast(W.frame.cast)
local placeLog
for _, e in ipairs(NyteProfLogDB.sessions[1].entries) do if e.k == "place" then placeLog = e end end
check(S.myTrade[1] == PANTS_ITEM, "item placed in the first trade slot " .. tostring(placeLog and (tostring(placeLog.bag) .. "/" .. tostring(placeLog.tslot) .. "/" .. tostring(placeLog.ok) .. tostring(placeLog.err))))
M.fire("TRADE_PLAYER_ITEM_CHANGED", 1)
check(req.state == "placed", "request marked in trade")
check(W.frame.cast.castMode == "off" and W.frame.status.text:find("accept", 1, true), "button waits for the accept")

-- trade completes: done
M.fire("UI_INFO_MESSAGE", 0, "Trade complete.")
M.fire("TRADE_CLOSED")
M.runTimers()
check(req.state == "done" or req.state == "removed", "request done after the trade")

-- /prof fake with a keyword
SlashCmdList.NYTEPROF("fake bs " .. ITEM_LINK)
local fake = Q:Find("Testcustomer")
check(fake and fake.prof == "blacksmithing", "/prof fake bs [item] makes a Blacksmithing request")

-- Browser: cost from Goonberg's reagent price, value and profit
local Data = ns.BrowserData
local rows = Data.Rows("blacksmithing")
check(#rows == 1 and rows[1].group == "Armor", "grouped by the game's category")
Data.Enrich(rows[1])
check(rows[1].cost == 1600, "cost from the reagent price")
check(rows[1].value == 2850 and rows[1].profit == 1250, "value after the cut and profit")
local list = { { name = "a", profit = 5 }, { name = "b" }, { name = "c", profit = 50 } }
Data.Sort(list, "profit")
check(list[1].name == "c" and list[3].name == "b", "profit sort, unpriced last")
Data.Sort(list, "profit", true)
check(list[1].name == "a" and list[2].name == "c" and list[3].name == "b", "profit sort reversed, unpriced still last")
local costs = { { name = "x", cost = 10 }, { name = "y" }, { name = "z", cost = 500 }, { name = "w", cost = 10 } }
Data.Sort(costs, "cost", true)
check(costs[1].name == "z" and costs[2].name == "w" and costs[3].name == "x" and costs[4].name == "y", "most expensive first, ties by name, unpriced last")
Data.Sort(costs, "cost")
check(costs[1].name == "w" and costs[3].name == "z" and costs[4].name == "y", "cheapest first")

-- Money check: you supply, they pay too little -> a warning to close
local payer = Q:Add("Payer", "whisper", ns:Profession("blacksmithing"), { recipeID = PANTS, name = "Copper Chain Pants" })
payer.mode = "me"
local gold = 0
_G.GetTargetTradeMoney = function() return gold end
S.tradePartner = "Payer"
M.fire("TRADE_SHOW")
check(not (W.warn and W.warn:IsShown()), "no warning before they accept")
M.fire("TRADE_ACCEPT_UPDATE", 0, 1)
check(W.warn and W.warn:IsShown() and W.warn.text.text:find("no gold", 1, true), "warning: losing money")
W.warn.ok.scripts.OnClick(W.warn.ok)
check(not W.warn:IsShown(), "closed with the button")
M.fire("TRADE_ACCEPT_UPDATE", 0, 1)
check(not W.warn:IsShown(), "stays closed for the same gold")
gold = 1000
M.fire("TRADE_MONEY_CHANGED")
check(W.warn:IsShown(), "back when the gold changes and is still short")
gold = 5000
M.fire("TRADE_MONEY_CHANGED")
check(not W.warn:IsShown(), "gone once the gold covers the materials")
M.fire("TRADE_CLOSED")
M.runTimers()
Q:Remove(payer)

-- the quote waits for item data (no "item 2840")
M.uncached[BAR] = true
local w1 = #S.whispers
M.fire("CHAT_MSG_WHISPER", "bs " .. RECIPE_LINK, "Waiter")
check(#S.whispers == w1 and M.requested and M.requested[BAR], "quote held, item data asked for")
M.uncached[BAR] = nil
M.runTimers()
check(S.whispers[w1 + 1] and S.whispers[w1 + 1].text:find("4x |cffffffff|Hitem:" .. BAR, 1, true), "quote sent with the real link: " .. tostring(S.whispers[w1 + 1] and S.whispers[w1 + 1].text))

-- safety: automatic whispers are capped, typed names only count in whispers
Q.WHISPER_BURST = 3
Q.whisperTimes = {}
local w2 = #S.whispers
for i = 1, 5 do Q:Whisper("Flood" .. i, "hi " .. i) end
check(#S.whispers == w2 + 3, "whisper burst capped at 3 (" .. (#S.whispers - w2) .. ")")
Q.WHISPER_BURST = 1000
Q.whisperTimes = {}
local nq = #Q.list
M.fire("CHAT_MSG_GUILD", "bs copper chain pants", "Guildie")
check(#Q.list == nq, "typed name in guild chat isn't a request")
check(C.Clean("a|cffff0000b|r " .. string.rep("x", 60)):find("|", 1, true) == nil and #C.Clean(string.rep("x", 60)) == 43, "echoed text cleaned and cut")

-- Advertisement: favorites go in, raid icons pass through, cut to 255
local Ad = ns.Advert
check(Ad.ShortName("Enchant Weapon - Crusader") == "Crusader" and Ad.ShortName("Copper Chain Pants") == "Copper Chain Pants", "short names")
ns.db.profile.browser.favorites = { blacksmithing = { [PANTS] = true } }
ns.db.profile.customers.adTexts = { blacksmithing = "{moon} Nyte {purple} Smith {star} %prof% {star} %link% get %list% here" }
local text, used = Ad.Text("blacksmithing")
check(text == "{moon} Nyte {purple} Smith {star} Blacksmithing {star} [Copper Chain Pants] get Copper Chain Pants here" and used == 1, "ad text: " .. tostring(text))
-- with the profession link saved (read while the window was open), %prof% is the clickable link
local PLINK = "|cffffd000|Htrade:Player-1-0001:164:164|h[Blacksmithing]|h|r"
ns.db.char.recipes.blacksmithing.listLink = PLINK
text = Ad.Text("blacksmithing")
check(text:find("{star} " .. PLINK .. " {star}", 1, true), "profession link in the ad: " .. text)
ns.db.profile.customers.adTexts.blacksmithing = "%profname% " .. string.rep("y", 200) .. " %prof%"
text = Ad.Text("blacksmithing")
check(#text <= 255 and not text:find("|H", 1, true) and text:find("^Blacksmithing y"), "too long: the name instead of the link (" .. #text .. ")")
ns.db.profile.customers.adTexts.blacksmithing = "{moon} Nyte {purple} Smith {star} %prof% {star} %link% get %list% here"
ns.db.profile.customers.adTexts.blacksmithing = "%links% " .. string.rep("x", 240)
local long, n = Ad.Text("blacksmithing")
check(#long <= 255 and n == 0, "ad cut to fit (" .. #long .. ")")
ns.db.profile.customers.adTexts.blacksmithing = nil
check(Ad.Text("blacksmithing"):find("Whisper \"bs name\"", 1, true), "default ad: " .. Ad.Text("blacksmithing"))
-- Whisper ad: a pop-up for the name (the target's filled in), then a whisper
local wsent = {}
local oldSend = SendChatMessage
_G.SendChatMessage = function(t, kind, _, to) wsent[#wsent + 1] = { t = t, kind = kind, to = to } end
_G.UnitIsPlayer = function(u) return u == "target" and S.target ~= nil end
_G.UnitIsUnit = function() return false end
local oldUnitName = UnitName
_G.UnitName = function(u) if u == "target" then return S.target end return oldUnitName(u) end
S.target = "Buyer"
check(Ad:AskWhisper("blacksmithing") and Ad.ask.shown and Ad.ask.name:GetText() == "Buyer", "pop-up with the target's name")
Ad.ask.name.scripts.OnEnterPressed(Ad.ask.name)
check(wsent[1] and wsent[1].kind == "WHISPER" and wsent[1].to == "Buyer" and wsent[1].t:find("{star}", 1, true) and not Ad.ask.shown, "Enter whispers the ad and closes")
S.target = nil
Ad:AskWhisper("blacksmithing")
check(Ad.ask.name:GetText() == "", "no target: empty name")
Ad.ask.name:SetText("{star}")
Ad.ask.send.scripts.OnClick(Ad.ask.send)
check(#wsent == 1 and Ad.ask.shown, "a bad name isn't sent")
Ad.ask.name:SetText("/w Pookahs Dead ")
Ad.ask.send.scripts.OnClick(Ad.ask.send)
check(wsent[2] and wsent[2].to == "Pookahs Dead", "names with spaces, and \"/w name\" typed out, work")
-- shift-click a name in chat while it's open
Ad:AskWhisper("blacksmithing")
M.shift = true
SetItemRef("player:Pookah-Forever:12:WHISPER:POOKAH", "[Pookah]", "LeftButton")
check(Ad.ask.name:GetText() == "Pookah", "shift-clicked name fills the box (own realm dropped): " .. Ad.ask.name:GetText())
SetItemRef("player:Other-Elsewhere:13", "[Other]", "LeftButton")
check(Ad.ask.name:GetText() == "Other-Elsewhere", "another realm's name keeps its realm")
M.shift = false
SetItemRef("player:Nope:14", "[Nope]", "LeftButton")
check(Ad.ask.name:GetText() == "Other-Elsewhere", "a plain click doesn't")
Ad.ask:Hide()
_G.UnitName = oldUnitName
_G.SendChatMessage = oldSend

-- sending: the trade channel by number
local sent = {}
_G.SendChatMessage = function(t, kind, _, to) sent[#sent + 1] = { t = t, kind = kind, to = to } end
_G.GetChannelList = function() return 1, "General", false, 2, "Trade", false, 4, "LocalDefense", false end
check(Ad:Send("blacksmithing") and sent[1].kind == "CHANNEL" and sent[1].to == 2, "ad posted in Trade")
check(not Ad:Send("blacksmithing") and #sent == 1, "second ad within 30 seconds held back")
Ad.lastSent = nil
_G.GetChannelList = function() return 1, "General", false end
check(not Ad:Send("blacksmithing"), "no Trade channel: not sent")
Ad.lastSent = nil
ns.db.profile.customers.adChannel = "guild"
check(Ad:Send("blacksmithing") and sent[2].kind == "GUILD", "ad to guild")

check(#M.errors == 0, "no errors: " .. table.concat(M.errors, " | "))
return failures
