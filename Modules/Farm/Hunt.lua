-- Modules/Farm/Hunt.lua: the pattern hunt. Pick an item you're farming
-- for (a pattern, plans, a recipe drop: `/prof hunt [link]`) and Nyte Prof
-- counts the mobs killed until it drops, and how many each drop took.
--
-- Forever has no combat log for addons, so kills are counted two ways and
-- both are shown:
--   kills   "You have slain X!" / "<party member> has slain X!" chat lines
--   looted  corpses you opened (by their GUID, each counted once)
-- The main number is kills when the client sends those lines, else looted.
-- Optionally only one mob counts ("Only this mob", from your target).
--
-- Saved per character: db.char.hunts[itemID] = { name, kills, looted,
-- sinceKills, sinceLooted, drops = { { kills, looted, at, who } }, mob =
-- { name, npc } }, db.char.huntItem = the one being hunted.
local _, NP = ...
local Farm = NP.Farm
local Hunt = NP:RegisterModule("hunt", { title = "Pattern hunt", order = 55 })
NP.Hunt = Hunt

local secret = issecretvalue or function() return false end

local function C() return NP.db.char end
function Hunt:Current()
  local c = C()
  c.hunts = type(c.hunts) == "table" and c.hunts or {}
  local id = c.huntItem
  return id and c.hunts[id], id
end

local function changed()
  if NP.HuntWindow then NP.HuntWindow:Render() end
end

-- Starts (or goes back to) hunting an item. link: an item link or an id.
function Hunt:Start(link)
  local id = type(link) == "number" and link or tonumber(tostring(link or ""):match("|Hitem:(%d+)") or tostring(link or ""):match("^%s*(%d+)%s*$"))
  if not id then return false end
  local c = C()
  c.hunts = type(c.hunts) == "table" and c.hunts or {}
  local h = c.hunts[id]
  if not h then
    local name = NP.GetItemInfo(id) or tostring(link):match("|h%[(.-)%]|h") or ("item " .. id)
    h = { name = name, kills = 0, looted = 0, sinceKills = 0, sinceLooted = 0, drops = {}, start = time() }
    c.hunts[id] = h
  end
  c.huntItem = id
  NP.Log:Add("huntStart", { item = id, name = h.name })
  changed()
  return true, h
end

function Hunt:Stop()
  C().huntItem = nil
  changed()
end

function Hunt:Reset()
  local h = self:Current()
  if not h then return end
  h.kills, h.looted, h.sinceKills, h.sinceLooted, h.drops, h.start = 0, 0, 0, 0, {}, time()
  changed()
end

-- Only one mob counts: your target (or nothing to count every mob again).
function Hunt:SetMobFromTarget()
  local h = self:Current()
  if not h then return end
  local name = UnitExists and UnitExists("target") and not (UnitIsPlayer and UnitIsPlayer("target")) and UnitName("target")
  if not name or secret(name) then
    h.mob = nil
    changed()
    return nil
  end
  local guid = UnitGUID and UnitGUID("target")
  local npc = guid and not secret(guid) and Hunt.NpcID(guid) or nil
  h.mob = { name = name, npc = npc }
  changed()
  return h.mob
end

-- The npc id of a creature GUID ("Creature-0-1-2-3-<npc>-<spawn>"), or nil.
function Hunt.NpcID(guid)
  if type(guid) ~= "string" then return nil end
  local kind, npc = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind == "Creature" or kind == "Vehicle" then return tonumber(npc) end
end

-- The number a drop is measured in: kills when kill lines arrive, else corpses looted.
function Hunt.Main(h)
  if (h.kills or 0) > 0 then return h.kills, h.sinceKills, "kills" end
  return h.looted or 0, h.sinceLooted or 0, "looted"
end

---------------------------------------------------------------------------
-- Counting
---------------------------------------------------------------------------
local killPatterns
local function kills()
  if killPatterns then return killPatterns end
  killPatterns = {}
  local you = Farm.Pattern(_G.SELFKILLOTHER)    -- "You have slain %s!"
  local party = Farm.Pattern(_G.PARTYKILLOTHER) -- "%s has slain %s!"
  if you then killPatterns[#killPatterns + 1] = { you, false } end
  if party then killPatterns[#killPatterns + 1] = { party, true } end
  return killPatterns
end

local function inGroup(name)
  if not name then return false end
  name = Ambiguate and Ambiguate(name, "none") or name
  return (UnitInParty and UnitInParty(name)) or (UnitInRaid and UnitInRaid(name)) or false
end

-- A kill line: true when it counted.
function Hunt:KillMessage(msg)
  local h = self:Current()
  if not h or type(msg) ~= "string" or secret(msg) then return false end
  for _, p in ipairs(kills()) do
    local a, b = msg:match(p[1])
    if a then
      local victim = a
      if p[2] then
        if not inGroup(a) then return false end
        victim = b
      end
      if h.mob and h.mob.name ~= victim then return false end
      h.kills = (h.kills or 0) + 1
      h.sinceKills = (h.sinceKills or 0) + 1
      if not self.loggedKill then self.loggedKill = true NP.Log:Add("huntKillLine", { msg = msg }) end
      changed()
      return true
    end
  end
  return false
end

-- Corpses looted, each GUID once (kept for the session, trimmed now and then).
Hunt.seen, Hunt.seenCount = {}, 0
function Hunt:LootOpened()
  local h = self:Current()
  if not (h and GetNumLootItems and GetLootSourceInfo) then return 0 end
  local added = 0
  for slot = 1, GetNumLootItems() or 0 do
    local src = { GetLootSourceInfo(slot) }
    for i = 1, #src, 2 do
      local guid = src[i]
      if type(guid) == "string" and not secret(guid) and not self.seen[guid] then
        local npc = Hunt.NpcID(guid)
        if npc and (not (h.mob and h.mob.npc) or h.mob.npc == npc) then
          if self.seenCount > 2000 then self.seen, self.seenCount = {}, 0 end
          self.seen[guid] = true
          self.seenCount = self.seenCount + 1
          added = added + 1
        end
      end
    end
  end
  if added > 0 and not self.loggedLoot then self.loggedLoot = true NP.Log:Add("huntLooted", { added = added }) end
  if added > 0 then
    h.looted = (h.looted or 0) + added
    h.sinceLooted = (h.sinceLooted or 0) + added
    changed()
  end
  return added
end

local otherPatterns
local function others()
  if otherPatterns then return otherPatterns end
  otherPatterns = {}
  local multi = Farm.Pattern(_G.LOOT_ITEM_MULTIPLE) -- "%s receives loot: %sx%d."
  local single = Farm.Pattern(_G.LOOT_ITEM)         -- "%s receives loot: %s."
  if multi then otherPatterns[#otherPatterns + 1] = multi end
  if single then otherPatterns[#otherPatterns + 1] = single end
  return otherPatterns
end

-- A loot line: the hunted item, for you or someone in your group.
function Hunt:LootMessage(msg)
  local h, item = self:Current()
  if not h or type(msg) ~= "string" or secret(msg) then return false end
  local who
  local id = Farm.ParseLoot(msg)
  if id then
    who = UnitName("player")
  else
    for _, p in ipairs(others()) do
      local name, link = msg:match(p)
      if name and link and inGroup(name) then
        id = tonumber(link:match("|Hitem:(%d+)"))
        who = name
        break
      end
    end
  end
  if id ~= item then return false end
  local main, since, unit = Hunt.Main(h)
  h.drops[#h.drops + 1] = { kills = h.sinceKills or 0, looted = h.sinceLooted or 0, at = time(), who = who }
  h.sinceKills, h.sinceLooted = 0, 0
  NP.Log:Add("huntDrop", { item = item, kills = h.kills, looted = h.looted, who = who })
  NP.Print(string.format("|cff9be070%s dropped|r%s after %d %s (%d %s in all).", h.name,
    who ~= UnitName("player") and (" for " .. tostring(who)) or "", since, unit == "kills" and "kills" or "corpses looted",
    main, unit == "kills" and "kills" or "looted"))
  if PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST) end
  changed()
  return true
end

function Hunt:Init()
  NP:On("CHAT_MSG_COMBAT_HOSTILE_DEATH", function(_, msg) Hunt:KillMessage(msg) end)
  NP:On("LOOT_READY", function() Hunt:LootOpened() end)
  NP:On("CHAT_MSG_LOOT", function(_, msg) Hunt:LootMessage(msg) end)
  -- a hunt going on when you logged out: its window comes back
  if C().huntItem and NP.HuntWindow then NP.HuntWindow:Show() end
end

-- /prof hunt [link] | mob | stop | reset
function Hunt:Slash(rest)
  if not NP:ModuleEnabled("hunt") then
    NP.Print("the Pattern hunt module is off (/nyte > Prof).")
    return
  end
  local word = string.lower(rest or ""):match("^%s*(%S*)")
  if word == "stop" then
    self:Stop()
    if NP.HuntWindow then NP.HuntWindow:Hide() end
    NP.Print("hunt stopped (its counts are kept: hunt the same item again to go on).")
  elseif word == "reset" then
    self:Reset()
  elseif word == "mob" then
    local mob = self:SetMobFromTarget()
    NP.Print(mob and ("only " .. mob.name .. " counts now.") or "every mob counts now.")
  elseif rest and rest:find("%S") then
    if self:Start(rest) then
      NP.HuntWindow:Show()
    else
      NP.Print("type /prof hunt and shift-click the item (a pattern, plans...) into chat.")
    end
  elseif self:Current() then
    NP.HuntWindow:Toggle()
  else
    NP.Print("type /prof hunt and shift-click the item you're farming for into chat.")
  end
end
