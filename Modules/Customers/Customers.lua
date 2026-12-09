-- Modules/Customers/Customers.lua: the Customers module. Listens for
-- "<keyword> [recipe link]" ("ench [Enchant Bracer - ...]", "bs [Copper
-- Bracers]") in whisper, party, guild, say and yell (not trade or general),
-- queues the request, invites the player, and follows the trade window.
-- The window and its action button are in Window.lua.
local _, NP = ...
local Parse, Q, W, R, Log = NP.CustomersParse, NP.CustomersQueue, NP.CustomersWindow, NP.Recipes, NP.Log

local Customers = NP:RegisterModule("customers", { title = "Customers", order = 20 })
NP.Customers = Customers

Customers.DEFAULTS = {
  listen = { whisper = true, party = true, guild = true, say = false },
  keywords = {},          -- [professionId] = "ench, enchant" (empty: the profession's own)
  autoInvite = true,
  inviteCooldown = 60,    -- seconds between automatic invites of one player
  whisperUnknown = false, -- whisper back when you don't know the recipe
  unknownText = "Sorry, I don't have %s.",
  whisperDone = false,    -- whisper when the trade completes
  doneText = "Done, thanks!",
  openOnRequest = false,  -- show the window when a request comes in (off: a chat line instead)
  whisperMats = true,     -- whisper the materials and their market value back
  quoteEnd = "",          -- last line of that whisper (empty: the default for the service)
  printReceived = true,   -- "Received 1x [item] from X." after a trade
  tradeIcon = true,       -- the pop-up icon while trading with a customer
  whisperStillNeed = true, -- after a trade short of materials: "Still need: ..."
  moneyWarning = true,    -- warn when their gold doesn't cover the materials you supply
  adTexts = {},           -- [professionId] = the advertisement (empty: Advert.lua's default)
  adChannel = "trade",    -- trade, say, yell, guild
  adCooldown = 30,        -- seconds between two ads
  sound = true,
}

local CHANNELS = {
  CHAT_MSG_WHISPER = "whisper",
  CHAT_MSG_PARTY = "party", CHAT_MSG_PARTY_LEADER = "party",
  CHAT_MSG_GUILD = "guild",
  CHAT_MSG_SAY = "say", CHAT_MSG_YELL = "say",
}

local function P() return NP.db.profile.customers end
local secret = issecretvalue or function() return false end

function Customers.KeywordsFor(def)
  local mine = P().keywords and P().keywords[def.id]
  if type(mine) == "string" and mine:find("%S") then return Parse.SplitKeywords(mine) end
  return def.keywords or {}
end

-- Professions that take requests: they have keywords AND this character has
-- the profession (its recipes were read). A profession with a name pattern
-- (Enchanting) also takes requests before its first read, by name only.
function Customers.Professions()
  local list = {}
  for _, id in ipairs(NP.professionOrder) do
    local def = NP.professions[id]
    local hasKeywords = def.keywords or (P().keywords and P().keywords[id])
    if hasKeywords and not def.noRecipes and (R:Scanned(id) or def.recipeNamePattern) then list[#list + 1] = def end
  end
  return list
end

local function lookup(profId, id) return R:Known(profId, id) end
local function lookupName(profId, name) return R:FindByName(profId, name) end
local function lookupOutput(profId, itemID) return R:FindByOutput(profId, itemID) end

-- "ench crusader" (no link): searched among your recipes by name. One
-- match is a request; several get a numbered "Which one?" whisper
-- (whispers only), and their answer ("2", "lesser intellect") within two
-- minutes picks one, no keyword needed.
local asked, pending = {}, {}
Customers.pending = pending
Customers.PENDING_FOR = 120

local function askWhich(sender, def, keyword, query, hits, intro)
  local k = string.lower(Q.Short(sender))
  pending[k] = { at = GetTime(), def = def, keyword = keyword, hits = hits }
  local names = {}
  for i = 1, math.min(#hits, 4) do names[i] = i .. ") " .. (hits[i].short or hits[i].name) end
  local text = (intro or "Which one? ") .. table.concat(names, "  ")
  if #hits > 4 then text = text .. "  (+" .. (#hits - 4) .. " more)" end
  if #text > 250 then text = #hits .. " recipes match \"" .. Customers.Clean(query) .. "\": add a word or send the link." end
  Q:Whisper(sender, text)
  Q:Whisper(sender, "Reply with the number or the name.")
  Log:Add("requestWhich", { who = Q.Short(sender), q = query, hits = #hits })
end

local function picked(def, keyword, hit, query)
  return { profession = def, keyword = keyword, recipes = { hit }, links = {}, typed = query }
end

-- An answer to "Which one?": a number or words narrowing the list.
function Customers.MatchAnswer(msg, sender)
  local k = string.lower(Q.Short(sender))
  local pend = pending[k]
  if not pend then return nil end
  if GetTime() - pend.at > Customers.PENDING_FOR then pending[k] = nil return nil end
  if type(msg) ~= "string" or msg:find("|H", 1, true) then return nil end
  local n = tonumber(msg:match("^%s*#?(%d)%s*%)?%s*$") or "")
  if n and pend.hits[n] and n <= 4 then
    pending[k] = nil
    return picked(pend.def, pend.keyword, pend.hits[n], msg)
  end
  local hits = R:Search(pend.def.id, msg, pend.hits)
  if #hits == 1 then
    pending[k] = nil
    return picked(pend.def, pend.keyword, hits[1], msg)
  end
  if #hits > 1 and #hits < #pend.hits then askWhich(sender, pend.def, pend.keyword, msg, hits) end
  return nil
end

-- Their words, safe to whisper back: no escape codes, not too long.
function Customers.Clean(text)
  text = tostring(text or ""):gsub("|", ""):gsub("%s+", " ")
  if #text > 40 then text = text:sub(1, 40) .. "..." end
  return text
end

function Customers.MatchTyped(msg, sender, channel)
  -- typed names (no link) only count in whispers: in guild or party,
  -- "ench boots are nice" is chatter, not an order
  if channel ~= "whisper" then return nil end
  local cands = Parse.MatchName(msg, Customers.Professions(), Customers.KeywordsFor)
  if not cands then
    if channel == "whisper" then return Customers.MatchAnswer(msg, sender) end
    return nil
  end
  local p = P()
  for _, c in ipairs(cands) do
    if R:Scanned(c.profession.id) then
      local hits = R:Search(c.profession.id, c.query)
      local k = string.lower(Q.Short(sender))
      if #hits == 1 then
        pending[k] = nil
        return picked(c.profession, c.keyword, hits[1], c.query)
      end
      local now = GetTime()
      if channel == "whisper" and p.whisperMats and not (asked[k] and now - asked[k] < 10) then
        asked[k] = now
        if #hits > 1 then
          askWhich(sender, c.profession, c.keyword, c.query, hits)
          return nil
        end
        -- nothing of yours matches: say so, so they know they were heard
        Q:Whisper(sender, string.format(p.unknownText or "Sorry, I don't have %s.", "\"" .. Customers.Clean(c.query) .. "\""))
      end
      Log:Add("requestTyped", { who = Q.Short(sender), q = c.query, hits = #hits })
    end
  end
end

---------------------------------------------------------------------------
-- "can you enchant this [item]?": the recipes for that item's slot, best
-- first. Best = matches a stat the item has (an Intellect staff gets
-- Intellect first), then the stronger rank word, then the pricier
-- materials. Whispers only; they answer with a number or a name.
---------------------------------------------------------------------------
Customers.STAT_WORDS = {
  ITEM_MOD_INTELLECT_SHORT = { "Intellect" }, ITEM_MOD_AGILITY_SHORT = { "Agility" },
  ITEM_MOD_STRENGTH_SHORT = { "Strength" }, ITEM_MOD_SPIRIT_SHORT = { "Spirit" },
  ITEM_MOD_STAMINA_SHORT = { "Stamina" },
  ITEM_MOD_SPELL_POWER_SHORT = { "Spell Power", "Healing" }, ITEM_MOD_SPELL_HEALING_DONE_SHORT = { "Healing" },
  ITEM_MOD_ATTACK_POWER_SHORT = { "Strength", "Agility" },
}
-- rank words in recipe names, weakest to strongest
Customers.RANKS = { inferior = 1, minor = 2, lesser = 3, greater = 5, superior = 6, major = 7 }

local function itemStats(link)
  local fn = (C_Item and C_Item.GetItemStats) or _G.GetItemStats
  if not fn then return {} end
  local ok, stats = pcall(fn, link)
  if not ok or type(stats) ~= "table" then return {} end
  local words = {}
  for key in pairs(stats) do
    for _, w in ipairs(Customers.STAT_WORDS[key] or {}) do words[#words + 1] = w end
  end
  return words
end

local function rank(name)
  local best = 4 -- no rank word: in the middle
  for w in string.lower(name):gmatch("%a+") do
    if Customers.RANKS[w] then best = Customers.RANKS[w] end
  end
  return best
end

-- Recipes of def for the item (link), best first. Each { recipeID, name, short }.
function Customers.ForItem(def, link)
  local slots = def.itemSlots
  local pattern = def.browse and def.browse.namePattern
  local saved = NP.db.char.recipes and NP.db.char.recipes[def.id]
  if not (slots and pattern and saved and saved.list) then return nil end
  local instant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
  local equipLoc = instant and select(4, instant(link))
  local wanted = equipLoc and slots[equipLoc]
  if not wanted then return nil end
  local want = {}
  for i, g in ipairs(wanted) do want[g] = i end
  local stats = itemStats(link)
  local out = {}
  for id, entry in pairs(saved.list) do
    local group, detail = tostring(entry.name):match(pattern)
    if group and want[group] then
      local statHit = false
      for _, w in ipairs(stats) do if detail:find(w, 1, true) then statHit = true end end
      local m = Q:Mats({ prof = def.id, recipeID = id })
      out[#out + 1] = { recipeID = id, name = entry.name, short = group .. " - " .. detail,
        statHit = statHit, rank = rank(detail), cost = m and m.cost or 0, slotOrder = want[group] }
    end
  end
  table.sort(out, function(a, b)
    if a.statHit ~= b.statHit then return a.statHit end
    if a.rank ~= b.rank then return a.rank > b.rank end
    if a.cost ~= b.cost then return a.cost > b.cost end
    if a.slotOrder ~= b.slotOrder then return a.slotOrder < b.slotOrder end
    return a.name < b.name
  end)
  return out, equipLoc
end

-- Asks back; never makes a request by itself. true when it handled the message.
function Customers.MatchItem(msg, sender, channel)
  if channel ~= "whisper" or type(msg) ~= "string" or not msg:find("|Hitem:", 1, true) then return false end
  local p = P()
  if not p.whisperMats then return false end
  local plain = Parse.Plain(msg)
  local links = Parse.Links(msg)
  for _, def in ipairs(Customers.Professions()) do
    if def.itemSlots and R:Scanned(def.id) and Parse.HasKeyword(plain, Customers.KeywordsFor(def)) then
      for _, l in ipairs(links) do
        if l.type == "item" then
          local hits, slot = Customers.ForItem(def, l.raw)
          if hits then
            local k = string.lower(Q.Short(sender))
            local now = GetTime()
            if asked[k] and now - asked[k] < 10 then return true end
            asked[k] = now
            Log:Add("requestItem", { who = Q.Short(sender), slot = slot, hits = #hits })
            if #hits == 0 then
              Q:Whisper(sender, "Sorry, I don't have " .. string.lower(def.name) .. " recipes for that slot.")
            elseif #hits == 1 then
              return false, hits[1], def
            else
              askWhich(sender, def, def.keywords and def.keywords[1] or "", l.text, hits, "For " .. l.raw .. " I can do: ")
            end
            return true
          end
        end
      end
    end
  end
  return false
end

-- One message. Returns the number of new requests.
function Customers:Handle(msg, sender, channel)
  local m = Parse.Match(msg, Customers.Professions(), Customers.KeywordsFor, lookup, lookupName, lookupOutput)
  if not m then m = Customers.MatchTyped(msg, sender, channel) end
  if not m then
    -- an item link with the keyword: offer the recipes for it
    local _, only, def = Customers.MatchItem(msg, sender, channel)
    if only then m = { profession = def, keyword = "", recipes = { only }, links = {}, typed = "item" } end
  end
  if not m then return 0 end
  local raws = {}
  for _, l in ipairs(m.links) do raws[#raws + 1] = l.raw end
  local p = P()
  local added, results, new = 0, {}, {}
  for _, recipe in ipairs(m.recipes) do
    local req, why = Q:Add(sender, channel, m.profession, recipe)
    results[#results + 1] = why
    if why == "new" then added = added + 1 new[#new + 1] = req end
  end
  Log:Add("request", { ch = channel, who = Q.Short(sender), kw = m.keyword, links = raws, typed = m.typed,
    results = results, recipe = m.recipes[1] and m.recipes[1].recipeID })
  if p.whisperMats and not Customers.faking then
    for _, req in ipairs(new) do Q:SendQuote(req) end
  end
  if added > 0 then
    if p.sound and PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081) end
    if p.openOnRequest then W:Show()
    elseif not (W.frame and W.frame:IsShown()) then
      local r = new[1]
      NP.Print(string.format("%s asked for %s%s. |cff888888/prof customers to open the queue.|r",
        Q.Short(sender), r and r.recipeName or "a recipe", (r and r.quoted) and " (materials whispered)" or ""))
    end
  end
  W:Refresh()
  return added
end

local function onChat(event, msg, sender)
  local channel = CHANNELS[event]
  if not channel or not P().listen[channel] then return end
  if secret(msg) or secret(sender) or type(msg) ~= "string" or type(sender) ~= "string" then return end
  -- a whisper to yourself is fine (that's how to test alone), but not the
  -- addon's own replies coming back, or your own party/guild lines
  if Q:JustSent(msg) then return end
  local me = UnitName and UnitName("player")
  if channel ~= "whisper" and me and Q.Same(sender, me) then return end
  Customers:Handle(msg, sender, channel)
end

local function probe()
  local ts = C_TradeSkillUI or {}
  Log:Set("probe", {
    tradeSkill = {
      OpenTradeSkill = ts.OpenTradeSkill ~= nil, CraftRecipe = ts.CraftRecipe ~= nil,
      CraftEnchant = ts.CraftEnchant ~= nil, GetBaseProfessionInfo = ts.GetBaseProfessionInfo ~= nil,
      GetRecipeSchematic = ts.GetRecipeSchematic ~= nil, GetRecipeLink = ts.GetRecipeLink ~= nil,
      GetTradeSkillListLink = ts.GetTradeSkillListLink ~= nil,
    },
    invite = { C_PartyInfo = C_PartyInfo and C_PartyInfo.InviteUnit ~= nil, InviteUnit = _G.InviteUnit ~= nil },
    trade = {
      GetTradeTargetItemInfo = _G.GetTradeTargetItemInfo ~= nil, ClickTargetTradeButton = _G.ClickTargetTradeButton ~= nil,
      slot7Button = _G.TradeRecipientItem7ItemButton ~= nil, TRADE_ENCHANT_SLOT = _G.TRADE_ENCHANT_SLOT,
    },
    container = {
      PickupContainerItem = (C_Container and C_Container.PickupContainerItem or _G.PickupContainerItem) ~= nil,
      ClickTradeButton = _G.ClickTradeButton ~= nil, GetTradePlayerItemLink = _G.GetTradePlayerItemLink ~= nil,
    },
    SpellIsTargeting = _G.SpellIsTargeting ~= nil,
    scanned = (function()
      local out = {}
      for _, id in ipairs(NP.professionOrder) do if R:Scanned(id) then out[#out + 1] = id end end
      return out
    end)(),
  })
end

function Customers:Init(NC)
  -- 0.5.1: the queue no longer pops open by itself, and say/yell (city spam) is off
  local p = P()
  if not p.quiet051 then
    p.openOnRequest = false
    if p.listen then p.listen.say = false end
    p.quiet051 = true
  end
  for event in pairs(CHANNELS) do NP:On(event, onChat) end
  -- open on a trade only when the partner is a queued customer
  -- a trade with a queued customer pops up the action icon (Window.lua)
  NP:On("TRADE_SHOW", function() Q:TradeShown() W:Refresh() end)
  NP:On("TRADE_CLOSED", function() Q:TradeClosed() W:Refresh() end)
  NP:On("TRADE_REQUEST_CANCEL", function() Q:TradeClosed() W:Refresh() end)
  NP:On("TRADE_TARGET_ITEM_CHANGED", function() Q:TradeItemChanged() W:Refresh() end)
  NP:On("TRADE_PLAYER_ITEM_CHANGED", function() Q:TradePlayerChanged() W:Refresh() end)
  NP:On("TRADE_ACCEPT_UPDATE", function(_, _, theirs)
    if Q.trade then Q.trade.theyAccepted = (theirs == 1 or theirs == true) end
    Q:SnapshotTrade()
    W:Refresh()
  end)
  NP:On("TRADE_MONEY_CHANGED", function() Q:SnapshotTrade() W:Refresh() end)
  NP:On("BAG_UPDATE_DELAYED", function() W:Refresh() end)
  NP:On("UI_INFO_MESSAGE", function(_, _, msg)
    if msg == _G.ERR_TRADE_COMPLETE then Q:TradeComplete() W:Refresh() end
  end)
  NP:On("UI_ERROR_MESSAGE", function(_, _, msg) Q:ErrorMessage(msg) W:Refresh() end)
  for _, ev in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
    NP:On(ev, function(event, unit, _, spellID)
      if unit == "player" then Q:SpellEvent(event, spellID) W:Refresh() end
    end)
  end
  NP:On("GROUP_ROSTER_UPDATE", function() Q:RosterChanged() W:Refresh() end)
  R:Listen(function(what, profId)
    if what == "change" and profId then Customers.WarmProfession(profId) end
    W:Refresh()
  end)
  for _, id in ipairs(NP.professionOrder) do Customers.WarmProfession(id) end
  Q.onChange = function() W:Refresh() end
  -- built now, out of combat: the cast button is a secure frame
  NC:AfterCombat(function() W:Build() end, "nyteprof:customersBuild")
  probe()
end

-- Loads every reagent of a profession's recipes into the game's item
-- cache, so whispers carry real links (not "item 7078").
function Customers.WarmProfession(profId)
  local s = NP.db.char.recipes and NP.db.char.recipes[profId]
  if not (s and s.list) then return end
  local ids, seen = {}, {}
  for _, entry in pairs(s.list) do
    for i = 1, #(entry.r or {}), 2 do
      local id = entry.r[i]
      if not seen[id] then seen[id] = true ids[#ids + 1] = id end
    end
  end
  Q.WarmItems(ids)
end

function Customers:Toggle()
  if not NP:ModuleEnabled("customers") then
    NP.Print("the Customers module is off (/nyte > Prof).")
    return
  end
  W:Toggle()
end

-- "/prof fake <link>": a request from "Testcustomer" (no whisper needed).
-- With a keyword first ("/prof fake bs [link]") that profession is used;
-- without one, the first profession that takes requests.
function Customers:Fake(rest)
  rest = rest or ""
  local msg = rest
  if not Parse.Match(rest, Customers.Professions(), Customers.KeywordsFor, lookup, lookupName, lookupOutput) then
    local first = Customers.Professions()[1]
    local kw = first and Customers.KeywordsFor(first)[1] or "ench"
    msg = kw .. " " .. rest
  end
  Customers.faking = true -- no whispers to a player who doesn't exist
  local ok, n = pcall(Customers.Handle, Customers, msg, "Testcustomer", "whisper")
  Customers.faking = false
  if not ok then error(n) end
  if n == 0 then NP.Print("no request made: shift-click a recipe link after /prof fake.") end
  W:Show()
end
