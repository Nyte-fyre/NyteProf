-- Core/Recipes.lua: which recipes this character knows, for every
-- profession. WoW: Forever uses C_TradeSkillUI, which only answers while a
-- profession window is open, so recipes are read then and saved per
-- character (db.char.recipes[professionId]). Nothing here is specific to
-- one profession: a profession definition gives its skillLineID.
local _, NP = ...
local R = {}
NP.Recipes = R

local function TS() return C_TradeSkillUI end
local secret = issecretvalue or function() return false end
local function ok(v) return v ~= nil and not secret(v) end

local function store()
  if not (NP.db and NP.db.char) then return nil end
  NP.db.char.recipes = type(NP.db.char.recipes) == "table" and NP.db.char.recipes or {}
  return NP.db.char.recipes
end

-- The profession definition of the open profession window (yours, not a
-- linked or guild one), or nil.
function R:OpenProfession()
  local ts = TS()
  if not (ts and ts.GetBaseProfessionInfo) then return nil end
  if ts.IsTradeSkillLinked and ts.IsTradeSkillLinked() then return nil end
  if ts.IsTradeSkillGuild and ts.IsTradeSkillGuild() then return nil end
  local okCall, info = pcall(ts.GetBaseProfessionInfo)
  if not okCall or type(info) ~= "table" then return nil end
  for _, id in ipairs(NP.professionOrder) do
    local def = NP.professions[id]
    if def.skillLineID and (info.professionID == def.skillLineID or info.parentProfessionID == def.skillLineID) then
      return def, info
    end
    if def.name and ok(info.professionName) and info.professionName == def.name then return def, info end
  end
  return nil, info
end

function R:IsOpen(profId)
  local def = self:OpenProfession()
  return def ~= nil and def.id == profId
end

-- Opens a profession window (insecure call; works on Forever).
function R:Open(profId)
  local def = NP:Profession(profId)
  local ts = TS()
  if not (def and def.skillLineID and ts and ts.OpenTradeSkill) then return false end
  local okCall, result = pcall(ts.OpenTradeSkill, def.skillLineID)
  NP.Log:Add("openProfession", { prof = profId, ok = okCall, result = result })
  return okCall and result ~= false
end

-- Basic reagents of a recipe as a flat list: itemID, qty, itemID, qty...
local function reagents(schematic)
  local out = {}
  local slots = schematic and schematic.reagentSlotSchematics
  if type(slots) ~= "table" then return out end
  for _, slot in ipairs(slots) do
    local basic = slot.required ~= false and (slot.reagentType == nil or slot.reagentType == 1
      or (Enum and Enum.CraftingReagentType and slot.reagentType == Enum.CraftingReagentType.Basic))
    local r = basic and slot.reagents and slot.reagents[1]
    local id, qty = r and r.itemID, slot.quantityRequired
    if ok(id) and ok(qty) then
      out[#out + 1] = id
      out[#out + 1] = qty
    end
  end
  return out
end

-- The item a recipe makes (nil for enchants, which make none) and how many
-- one craft makes on average.
local function output(ts, id, sch)
  local out = sch and sch.outputItemID
  if (not ok(out) or out == 0) and ts.GetRecipeItemLink then
    local okCall, link = pcall(ts.GetRecipeItemLink, id)
    out = okCall and type(link) == "string" and not secret(link) and tonumber(link:match("|Hitem:(%d+)")) or nil
  end
  if not (ok(out) and type(out) == "number" and out > 0) then return nil end
  local made = 1
  if sch and ok(sch.quantityMin) and type(sch.quantityMin) == "number" and sch.quantityMin > 0 then
    local hi = ok(sch.quantityMax) and type(sch.quantityMax) == "number" and sch.quantityMax or sch.quantityMin
    made = (sch.quantityMin + hi) / 2
  end
  return out, made
end

local catNames = {}
local function categoryName(ts, catID)
  if catNames[catID] ~= nil then return catNames[catID] or nil end
  local name
  if ts.GetCategoryInfo then
    local okCall, info = pcall(ts.GetCategoryInfo, catID)
    if okCall and type(info) == "table" and ok(info.name) then name = info.name end
  end
  catNames[catID] = name or false
  return name
end

-- Reads every learned recipe of the open profession. true when it worked.
function R:Scan()
  local ts = TS()
  local s = store()
  if not (s and ts and ts.GetAllRecipeIDs and ts.GetRecipeInfo) then return false end
  if ts.IsTradeSkillReady and not ts.IsTradeSkillReady() then return false end
  local def, info = self:OpenProfession()
  if not def then return false end
  local list, count = {}, 0
  for _, id in ipairs(ts.GetAllRecipeIDs() or {}) do
    local r = ts.GetRecipeInfo(id)
    if r and r.learned and ok(r.name) then
      local belongs = true
      if ts.GetProfessionInfoByRecipeID then
        local p = ts.GetProfessionInfoByRecipeID(id)
        if type(p) == "table" and p.professionID and info and info.professionID and p.professionID ~= info.professionID
          and p.parentProfessionID ~= def.skillLineID and p.professionID ~= def.skillLineID then
          belongs = false
        end
      end
      if belongs then
        local sch = ts.GetRecipeSchematic and ts.GetRecipeSchematic(id, false)
        local entry = { name = r.name, r = reagents(sch) }
        entry.o, entry.n = output(ts, id, sch)
        -- enchants go on an item (Enum.TradeskillRecipeType.Enchant = 3)
        local enchantType = Enum and Enum.TradeskillRecipeType and Enum.TradeskillRecipeType.Enchant or 3
        if sch and ok(sch.recipeType) and sch.recipeType == enchantType then entry.enchant = true end
        if entry.n == 1 then entry.n = nil end
        -- for the Browser: icon, category, skill-up color, description
        if ok(r.icon) then entry.icon = r.icon end
        -- the chat link, for the advertisement
        if ts.GetRecipeLink then
          local okLink, link = pcall(ts.GetRecipeLink, id)
          if okLink and ok(link) and type(link) == "string" and link:find("|H", 1, true) then entry.link = link end
        end
        if ok(r.categoryID) then entry.cat = r.categoryID entry.catName = categoryName(ts, r.categoryID) end
        if ok(r.relativeDifficulty) then entry.diff = r.relativeDifficulty end
        if ts.GetRecipeDescription then
          local okDesc, desc = pcall(ts.GetRecipeDescription, id, {})
          if okDesc and ok(desc) and type(desc) == "string" and desc ~= "" then entry.desc = desc end
        end
        list[id] = entry
        count = count + 1
      end
    end
  end
  if count == 0 then return false end
  -- the clickable [Enchanting] link that shows your recipes (for the ad);
  -- the game only gives it while the window is open
  local listLink
  if ts.GetTradeSkillListLink then
    local okLink, link = pcall(ts.GetTradeSkillListLink)
    if okLink and ok(link) and type(link) == "string" and link:find("|H", 1, true) then listLink = link end
  end
  s[def.id] = { at = time(), list = list, count = count, listLink = listLink,
    skill = info and ok(info.skillLevel) and info.skillLevel or nil,
    maxSkill = info and ok(info.maxSkillLevel) and info.maxSkillLevel or nil }
  local sample
  for id, r in pairs(list) do sample = { id = id, name = r.name } break end
  NP.Log:Add("recipesScanned", { prof = def.id, count = count, sample = sample,
    professionID = info and info.professionID, professionName = info and info.professionName })
  self:Notify("change", def.id)
  return true
end

-- true / false when this profession was read; nil when it never was.
function R:Known(profId, recipeID)
  local s = store()
  local p = s and s[profId]
  if not p then return nil end
  return p.list[recipeID] ~= nil
end

function R:Scanned(profId)
  local s = store()
  return s and s[profId] and s[profId].at or nil
end

function R:Get(profId, recipeID)
  local s = store()
  local p = s and s[profId]
  return p and p.list[recipeID]
end

-- recipeID, entry by exact name (case-insensitive).
function R:FindByName(profId, name)
  local s = store()
  local p = s and s[profId]
  if not (p and name) then return nil end
  local want = string.lower(name)
  for id, r in pairs(p.list) do
    if string.lower(r.name) == want then return id, r end
  end
end

-- Typed names: "crusader", "bracer minor health", "agi boots".
-- Every word of the query must start a word of the recipe name (so "agi"
-- finds "Agility"). Filler words ("can", "you", "pls") are dropped first.
-- Returns a list of { recipeID, name } (an exact name match alone if one
-- exists), sorted by name.
local FILLER = {}
for w in ("a an the to me my for on of i can you u pls plz please need want would someone anyone lf wtb who "
  .. "could get have has with and or put enchant enchanting ench"):gmatch("%S+") do FILLER[w] = true end

function R.Words(text, dropFiller)
  local out = {}
  for w in string.lower(tostring(text or "")):gmatch("[%w']+") do
    w = w:gsub("'", "")
    if w ~= "" and not (dropFiller and FILLER[w]) then out[#out + 1] = w end
  end
  return out
end

-- Do the query words (R.Words(query, true)) all start a word of the name?
function R.NameMatches(name, q)
  local words = R.Words(name, false)
  for _, w in ipairs(q) do
    local found = false
    -- "bracers" finds "Bracer", "gloves" finds "Gloves"
    local stem = (#w > 3 and w:sub(-1) == "s") and w:sub(1, -2) or w
    for _, nw in ipairs(words) do
      if nw:sub(1, #w) == w or nw:sub(1, #stem) == stem then found = true break end
    end
    if not found then return false end
  end
  return true
end

-- The query among a list of { recipeID, name } (or every recipe of the
-- profession when list is nil).
function R:Search(profId, query, list)
  local q = R.Words(query, true)
  if #q == 0 then return {} end
  local long = false
  for _, w in ipairs(q) do if #w >= 3 then long = true end end
  if not long then return {} end
  if not list then
    local s = store()
    local p = s and s[profId]
    if not p then return {} end
    list = {}
    for id, r in pairs(p.list) do list[#list + 1] = { recipeID = id, name = r.name } end
  end
  local want = table.concat(q, " ")
  local hits = {}
  for _, r in ipairs(list) do
    if table.concat(R.Words(r.name, true), " ") == want then return { { recipeID = r.recipeID, name = r.name } } end
    if R.NameMatches(r.name, q) then hits[#hits + 1] = { recipeID = r.recipeID, name = r.name } end
  end
  table.sort(hits, function(a, b) return a.name < b.name end)
  return hits
end

-- recipeID, entry of the recipe that makes this item.
function R:FindByOutput(profId, itemID)
  local s = store()
  local p = s and s[profId]
  if not (p and itemID) then return nil end
  for id, r in pairs(p.list) do
    if r.o == itemID then return id, r end
  end
end

-- Listeners: R:Listen(fn) gets fn(what, profId) with what = "change"
-- (recipes read again), "show" or "close" (a profession window).
R.listeners = {}
function R:Listen(fn) self.listeners[#self.listeners + 1] = fn end
function R:Notify(what, profId)
  for _, fn in ipairs(self.listeners) do
    local okCall, err = pcall(fn, what, profId)
    if not okCall then NP.Error("Recipes listener", err) end
  end
end

local pending = false
local function tryScan()
  if pending and R:Scan() then pending = false end
end
NP:On("TRADE_SKILL_SHOW", function() pending = true tryScan() R:Notify("show") end)
NP:On("TRADE_SKILL_DATA_SOURCE_CHANGED", function() pending = true tryScan() end)
NP:On("TRADE_SKILL_LIST_UPDATE", tryScan)
NP:On("TRADE_SKILL_CLOSE", function() pending = false R:Notify("close") end)
NP:On("NEW_RECIPE_LEARNED", function() pending = true end)
-- a skill-up changes recipe colors: read again while the window is open
NP:On("CHAT_MSG_SKILL", function() pending = true tryScan() end)
