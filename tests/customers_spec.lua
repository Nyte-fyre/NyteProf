-- customers_spec.lua: the Customers module against the mock client.
-- Recipes read from a fake profession window, "Ench [link]" whispers,
-- spam / unknown / duplicate handling, invite, the trade window, the cast
-- button's PreClick, and the done whisper.
local ROOT = (arg and arg[0] or ""):match("^(.*)/tests/[^/]*$") or "."
local M = dofile(ROOT .. "/tests/mock.lua")
_G.NyteProfLogDB = { on = true } -- the test log (off for players)
local failures = 0
local function check(cond, msg)
  if not cond then failures = failures + 1 io.write("FAIL: " .. msg .. "\n") end
end

-- the client bits Customers uses
local S = { party = {}, whispers = {}, invites = {}, trade = {}, targeting = false, crafted = {}, profOpen = false, bag = {} }
_G.UnitName = function(u)
  if u == "player" then return "Nyte" end
  if u == "NPC" then return S.tradePartner end
end
_G.Ambiguate = function(name) return (name:gsub("%-.*$", "")) end
_G.UnitInParty = function(n) return S.party[n] end
_G.UnitInRaid = function() return nil end
_G.IsInGroup = function() return next(S.party) ~= nil end
_G.IsInRaid = function() return false end
_G.UnitIsGroupLeader = function() return true end
_G.UnitIsGroupAssistant = function() return false end
_G.GetNumGroupMembers = function() local n = 0 for _ in pairs(S.party) do n = n + 1 end return n > 0 and n + 1 or 0 end
_G.C_PartyInfo = { InviteUnit = function(n) S.invites[#S.invites + 1] = n end }
_G.SendChatMessage = function(text, kind, _, to) S.whispers[#S.whispers + 1] = { text = text, to = to } end
_G.SpellIsTargeting = function() return S.targeting end
_G.ERR_TRADE_COMPLETE = "Trade complete."
_G.GetTradeTargetItemInfo = function(slot)
  local it = S.trade[slot]
  if it then return it.name, 1, it.qty or 1, 2, true, it.enchant end
end
_G.GetTradeTargetItemLink = function(slot)
  local it = S.trade[slot]
  return it and ("|cffffffff|Hitem:" .. it.id .. "::::|h[" .. it.name .. "]|h|r")
end
CreateFrame("Button", "TradeRecipientItem7ItemButton", UIParent)
local BRACER = 7418 -- Enchant Bracer - Minor Health
_G.C_TradeSkillUI = {
  GetBaseProfessionInfo = function() if S.profOpen then return { professionID = 333, professionName = "Enchanting" } end end,
  IsTradeSkillReady = function() return true end,
  GetAllRecipeIDs = function() return { BRACER, 7420 } end,
  GetRecipeInfo = function(id)
    if id == BRACER then return { learned = true, name = "Enchant Bracer - Minor Health" } end
    return { learned = false, name = "Enchant Chest - Minor Health" }
  end,
  GetRecipeSchematic = function(id)
    return { reagentSlotSchematics = { { required = true, reagentType = 1, quantityRequired = 1, reagents = { { itemID = 10940 } } } } }
  end,
  OpenTradeSkill = function(id) S.opened = id return true end,
  CraftRecipe = function(id, n) S.crafted[#S.crafted + 1] = id S.targeting = true end,
}
M.itemDB[10940] = { "Strange Dust", 1, 1, 7, 0, 10, "" }
local getCount = C_Item.GetItemCount
C_Item.GetItemCount = function(id) return S.bag[id] or 0 end

local ns = M.loadToc(ROOT, "NyteProf")
M.fire("ADDON_LOADED", "NyteProf")
M.fire("PLAYER_LOGIN")
local Q, W, R = ns.CustomersQueue, ns.CustomersWindow, ns.Recipes
check(ns.Customers and W.frame, "Customers module started and its window built at login")
check(ns.db.profile.customers.listen.whisper == true, "customer defaults")
check(_G.NyteProfLogDB and NyteProfLogDB.sessions[1].probe.tradeSkill.CraftRecipe == true, "API probe logged")

local LINK = "|cffffd000|Henchant:" .. BRACER .. "|h[Enchanting: Enchant Bracer - Minor Health]|h|r"

-- Before the recipes were read: a link that looks like an enchant is taken
M.fire("CHAT_MSG_WHISPER", "hey can you ench " .. LINK .. " pls", "Buyer-Forever")
check(#Q.list == 1 and Q.list[1].recipeID == BRACER, "request from a whisper")
check(Q.list[1].recipeName == "Enchant Bracer - Minor Health", "profession prefix dropped from the name")
check(S.invites[1] == "Buyer-Forever", "auto-invited")
check(not W.frame.shown, "window stays closed on a request (chat line instead)")
check(ns.db.profile.customers.listen.say == false and ns.db.profile.customers.quiet051, "say off, quiet migration ran")

-- keyword must be a whole word, and a link must be there
M.fire("CHAT_MSG_WHISPER", "nice bench " .. LINK, "Other")
M.fire("CHAT_MSG_GUILD", "ench please", "Other")
check(#Q.list == 1, "no request without the keyword or without a link")
-- trade / general aren't listened to
M.fire("CHAT_MSG_CHANNEL", "ench " .. LINK, "Other")
check(#Q.list == 1, "channels are ignored")
-- duplicate
M.fire("CHAT_MSG_WHISPER", "Ench " .. LINK, "Buyer-Forever")
check(#Q.list == 1, "duplicate request merged")
-- my own messages
M.fire("CHAT_MSG_PARTY", "ench " .. LINK, "Nyte")
check(#Q.list == 1, "own messages ignored")
-- a non-enchant link before recipes are read
M.fire("CHAT_MSG_SAY", "ench |cffffffff|Hspell:133|h[Fireball]|h|r", "Mage")
check(#Q.list == 1, "non-enchant link ignored")

-- Reading the profession window
S.profOpen = true
M.fire("TRADE_SKILL_SHOW")
check(R:Known("enchanting", BRACER) == true and R:Known("enchanting", 7420) == false, "recipes read")
-- now an unknown recipe is refused (and whispered when that's on)
ns.db.profile.customers.whisperUnknown = true
M.fire("CHAT_MSG_WHISPER", "ench |cffffd000|Henchant:7420|h[Enchant Chest - Minor Health]|h|r", "Second")
check(#Q.list == 1, "unknown recipe not queued")
check(S.whispers[1] and S.whispers[1].text:find("Enchant Chest", 1, true), "unknown recipe whisper")
ns.db.profile.customers.whisperUnknown = false

-- Formula item links match by name
M.fire("CHAT_MSG_PARTY", "ench |cffffffff|Hitem:6342::::|h[Formula: Enchant Bracer - Minor Health]|h|r", "Third")
check(#Q.list == 2 and Q.list[2].recipeID == BRACER, "recipe item link matched by name")
Q:Remove(Q.list[2])

-- spam guard: 5 a minute
for i = 1, 7 do
  M.fire("CHAT_MSG_GUILD", "ench |cffffd000|Henchant:" .. BRACER .. "|h[Enchant Bracer - Minor Health]|h|r", "Spammer")
end
check(#Q.list == 2, "spammer gets one request")
Q:Remove(Q.list[2])

local req = Q.list[1]
-- Trade: wrong state first
S.party["Buyer"] = true
M.fire("GROUP_ROSTER_UPDATE")
check(req.grouped, "seen joining the group")
S.tradePartner = "Buyer"
M.fire("TRADE_SHOW")
check(req.state == "trading" and Q.trade.req == req, "trade matched to the request")
check(W.icon and W.icon.shown, "trade icon pops up for a queued customer")
check(W.frame.cast.castMode == "off" and W.frame.status.text:find("Will not be traded", 1, true), "button waits for the item")
S.trade[7] = { id = 2000, name = "Cheap Bracers" }
M.fire("TRADE_TARGET_ITEM_CHANGED", 7)
check(W.frame.cast.castMode == "off" and W.frame.status.text:find("short on materials", 1, true), "button waits for materials")
S.bag[10940] = 2
M.fire("BAG_UPDATE_DELAYED")
check(W.frame.cast.castMode == "macro", "button ready (profession open, item in slot, mats)")
check(W.icon.castMode == "macro" and W.icon:GetAttribute("macrotext") == "/click TradeRecipientItem7ItemButton" and W.icon.label.text:find("then their item", 1, true), "trade icon ready to enchant")
check(W.frame.cast:GetAttribute("type") == "macro" and W.frame.cast:GetAttribute("macrotext") == "/click TradeRecipientItem7ItemButton",
  "secure macro clicks the trade slot")

-- profession window closed: the button opens it instead
S.profOpen = false
M.fire("TRADE_SKILL_CLOSE")
check(W.frame.cast.castMode == "open" and W.frame.cast:GetAttribute("type") == nil, "button opens the profession first")
W.PreCast(W.frame.cast)
check(S.opened == 333, "PreClick opened Enchanting")
S.profOpen = true
M.fire("TRADE_SKILL_SHOW")
check(W.frame.cast.castMode == "macro", "ready again")

-- the click: PreClick crafts, which starts targeting
W.PreCast(W.frame.cast)
check(S.crafted[1] == BRACER and req.castAt, "PreClick cast the recipe")
local entries = NyteProfLogDB.sessions[1].entries
local castLog
for _, e in ipairs(entries) do if e.k == "cast" then castLog = e end end
check(castLog and castLog.afterCraft == true and castLog.slotButton == true, "cast logged with targeting state")
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", BRACER)
check(req.state == "enchanted", "enchant landed")
check(W.frame.cast.castMode == "off", "button off after the enchant")

-- trade completes: done, whisper when on
ns.db.profile.customers.whisperDone = true
M.fire("UI_INFO_MESSAGE", 0, "Trade complete.")
M.fire("TRADE_CLOSED")
M.runTimers()
check(req.state == "done", "request done after the trade")
check(S.whispers[#S.whispers].text == "Done, thanks!" and S.whispers[#S.whispers].to == "Buyer-Forever", "done whisper")

-- a cancelled trade goes back to waiting
M.fire("CHAT_MSG_WHISPER", "ench " .. LINK, "Fourth")
local r2 = Q:Find("Fourth")
check(r2 and r2.state == "waiting", "next request")
S.tradePartner = "Fourth"
M.fire("TRADE_SHOW")
M.fire("TRADE_CLOSED")
M.runTimers()
check(r2.state == "waiting" and r2.note == "Trade closed.", "cancelled trade back to waiting")

-- customer mode remembered
Q:SetMode(r2, "them")
M.fire("CHAT_MSG_WHISPER", "ench |cffffd000|Henchant:" .. BRACER .. "|h[x]|h|r", "fourth")
check(Q:ModeFor("Fourth") == "them", "material mode remembered per customer")

-- combat: the button doesn't change until combat ends
M.fire("PLAYER_REGEN_DISABLED")
W:Refresh()
check(W.frame.status.text:find("In combat", 1, true), "combat noted on the button")
M.fire("PLAYER_REGEN_ENABLED")

-- /prof fake
SlashCmdList.NYTEPROF("fake " .. LINK)
check(Q:Find("Testcustomer"), "/prof fake makes a test request")

check(#M.errors == 0, "no errors: " .. table.concat(M.errors, " | "))
return failures
