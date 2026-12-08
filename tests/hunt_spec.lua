-- hunt_spec.lua: the pattern hunt. Start from a link, kills from the
-- "You have slain" / party "has slain" lines (strangers' kills ignored),
-- corpses looted by GUID (each once), only-this-mob, the drop (yours or a
-- party member's) resetting "since", the window, stop and back.
local ROOT = (arg and arg[0] or ""):match("^(.*)/tests/[^/]*$") or "."
local M = dofile(ROOT .. "/tests/mock.lua")
local failures = 0
local function check(cond, msg)
  if not cond then failures = failures + 1 io.write("FAIL: " .. msg .. "\n") end
end

local PATTERN = 4292 -- Pattern: Green Woolen Bag
local S = { party = { Pal = true }, target = nil, loot = {} }
_G.UnitName = function(u)
  if u == "player" then return "Nyte" end
  if u == "target" and S.target then return S.target.name end
end
_G.UnitExists = function(u) return u == "target" and S.target ~= nil end
_G.UnitIsPlayer = function() return false end
_G.UnitGUID = function(u) if u == "target" and S.target then return S.target.guid end end
_G.UnitInParty = function(n) return S.party[n] end
_G.UnitInRaid = function() return nil end
_G.Ambiguate = function(n) return (n:gsub("%-.*$", "")) end
_G.SELFKILLOTHER = "You have slain %s!"
_G.PARTYKILLOTHER = "%s has slain %s!"
_G.LOOT_ITEM_SELF = "You receive loot: %s."
_G.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
_G.LOOT_ITEM = "%s receives loot: %s."
_G.LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d."
_G.GetNumLootItems = function() return #S.loot end
_G.GetLootSourceInfo = function(slot) return S.loot[slot], 1 end
M.itemDB[PATTERN] = { "Pattern: Green Woolen Bag", 2, 1, 9, 0, 10, "" }

local ns = M.loadToc(ROOT, "NyteProf")
M.fire("ADDON_LOADED", "NyteProf")
M.fire("PLAYER_LOGIN")
local Hunt, HW = ns.Hunt, ns.HuntWindow
local LINK = "|cff1eff00|Hitem:" .. PATTERN .. "::::|h[Pattern: Green Woolen Bag]|h|r"
local function guid(npc, spawn) return "Creature-0-1-2-3-" .. npc .. "-" .. spawn end

check(Hunt.NpcID(guid(1726, "00AB")) == 1726, "npc id from a GUID")
check(Hunt.NpcID("Player-1-0ABC") == nil, "players aren't creatures")

SlashCmdList.NYTEPROF("hunt " .. LINK)
local h = Hunt:Current()
check(h and h.name == "Pattern: Green Woolen Bag" and HW.frame:IsShown(), "/prof hunt [link] starts and opens the window")

M.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Defias Bandit!")
M.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Pal has slain Defias Bandit!")
M.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Stranger has slain Defias Bandit!")
M.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Defias Bandit dies.")
check(h.kills == 2 and h.sinceKills == 2, "your kills and your party's, not strangers' (" .. tostring(h.kills) .. ")")

S.loot = { guid(116, "A1"), guid(116, "A2") }
M.fire("LOOT_READY")
M.fire("LOOT_READY") -- the same corpses again
check(h.looted == 2, "two corpses looted, each counted once")
check(HW.frame.count.text:find("2 kills", 1, true), "window shows kills")

-- only one mob
S.target = { name = "Defias Bandit", guid = guid(116, "B1") }
SlashCmdList.NYTEPROF("hunt mob")
check(h.mob and h.mob.name == "Defias Bandit" and h.mob.npc == 116, "only this mob, from the target")
M.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Kobold Vermin!")
M.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Defias Bandit!")
S.loot = { guid(6, "C1"), guid(116, "C2") }
M.fire("LOOT_READY")
check(h.kills == 3 and h.looted == 3, "other mobs don't count")

-- a party member gets it
M.fire("CHAT_MSG_LOOT", "Pal receives loot: " .. LINK .. ".")
check(#h.drops == 1 and h.drops[1].kills == 3 and h.drops[1].who == "Pal" and h.sinceKills == 0, "party drop recorded after 3 kills")
-- someone else's other loot doesn't
M.fire("CHAT_MSG_LOOT", "Pal receives loot: |cffffffff|Hitem:2589::::|h[Linen Cloth]|h|r.")
check(#h.drops == 1, "other items aren't drops")
M.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Defias Bandit!")
M.fire("CHAT_MSG_LOOT", "You receive loot: " .. LINK .. ".")
check(#h.drops == 2 and h.drops[2].kills == 1 and h.drops[2].who == "Nyte", "your drop after 1 more kill")
check(HW.frame.info.text:find("2 drops: after 3, 1", 1, true), "window lists the drops: " .. tostring(HW.frame.info.text))

-- looted-only when no kill lines ever came
SlashCmdList.NYTEPROF("hunt reset")
check(h.kills == 0 and #h.drops == 0, "reset")
S.loot = { guid(116, "D1") }
M.fire("LOOT_READY")
local main, _, unit = Hunt.Main(h)
check(main == 1 and unit == "looted", "corpses looted is the count when no kill lines arrive")

SlashCmdList.NYTEPROF("hunt stop")
check(Hunt:Current() == nil and not HW.frame:IsShown(), "stop")
M.fire("CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Defias Bandit!")
SlashCmdList.NYTEPROF("hunt " .. PATTERN)
check(Hunt:Current() == h and h.looted == 1 and h.kills == 0, "hunting it again keeps its counts")

check(#M.errors == 0, "no errors: " .. table.concat(M.errors, " | "))
return failures
