-- Modules/Customers/Parse.lua: turns a chat message into recipe requests.
-- No frames and no game state here (the offline tests run it directly);
-- recipe lookups come in through `lookup`.
--
-- A request needs a profession keyword as a whole word ("ench", not
-- "bench") AND a recipe link in the same message. Keywords come from the
-- profession definition, or the player's own list in the settings.
local _, NP = ...
local Parse = {}
NP.CustomersParse = Parse

Parse.MAX_LINKS = 3 -- more recipe links than this in one message: only the first 3

-- Every link: { type, payload, text, raw }
function Parse.Links(msg)
  local out = {}
  for raw, ltype, payload, text in msg:gmatch("(|H(%a+):([^|]*)|h%[([^%]]*)%]|h)") do
    out[#out + 1] = { type = ltype, payload = payload, text = text, raw = raw }
  end
  return out
end

-- The message without links and color codes, lower case.
function Parse.Plain(msg)
  local s = msg:gsub("|H.-|h.-|h", " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  return string.lower(s)
end

local function escape(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end

function Parse.HasKeyword(plain, keywords)
  for _, kw in ipairs(keywords or {}) do
    kw = string.lower(kw)
    if kw ~= "" and plain:find("%f[%w]" .. escape(kw) .. "%f[^%w]") then return kw end
  end
end

-- "ench, Enchant ,x" -> { "ench", "enchant", "x" }
function Parse.SplitKeywords(text)
  local out = {}
  for w in tostring(text or ""):gmatch("[^,%s]+") do out[#out + 1] = string.lower(w) end
  return out
end

local function contains(list, v)
  for _, x in ipairs(list or {}) do if x == v then return true end end
  return false
end

-- "Enchanting: Enchant Bracer - Minor Health" -> "Enchant Bracer - Minor Health"
local function stripPrefix(def, text)
  if def.name and text:sub(1, #def.name + 2) == def.name .. ": " then return text:sub(#def.name + 3) end
  return text
end

-- "Blacksmithing: Copper Bracers" when the prefix is ANOTHER profession's
-- name: the link belongs to that profession, not this one.
local function otherProfession(def, text)
  local prefix = text:match("^(.-): ")
  if not prefix or prefix == def.name then return false end
  for _, other in pairs(NP.professions or {}) do
    if other.name == prefix then return true end
  end
  return false
end

-- One link -> { recipeID?, name } for this profession, or nil.
-- lookup(profId, recipeID) -> entry|nil|false ; lookupName(profId, name) -> recipeID, entry
-- lookupOutput(profId, itemID) -> recipeID, entry (the recipe that makes the item)
function Parse.Recipe(def, link, lookup, lookupName, lookupOutput)
  if contains(def.linkTypes, link.type) then
    local id = tonumber(link.payload:match("^(%d+)"))
    if not id or otherProfession(def, link.text) then return nil end
    local name = stripPrefix(def, link.text)
    local known = lookup and lookup(def.id, id)
    if known == nil and lookupName then
      -- the link's ID may not be the recipe ID: try the name
      local byName, entry = lookupName(def.id, name)
      if byName then return { recipeID = byName, name = entry and entry.name or name, linkID = id } end
    end
    return { recipeID = id, name = name, linkID = id }
  end
  if link.type == "item" then
    for _, prefix in ipairs(def.recipeItemPrefixes or {}) do
      if link.text:sub(1, #prefix) == prefix then
        local name = link.text:sub(#prefix + 1)
        local id, entry = nil, nil
        if lookupName then id, entry = lookupName(def.id, name) end
        return { recipeID = id, name = entry and entry.name or name, fromItem = true }
      end
    end
    -- a link to the crafted item itself ("bs [Copper Bracers]")
    local itemID = tonumber(link.payload:match("^(%d+)"))
    if itemID and lookupOutput then
      local id, entry = lookupOutput(def.id, itemID)
      if id then return { recipeID = id, name = entry and entry.name or link.text, fromItem = true, itemID = itemID } end
    end
  end
end

-- A typed request without a link: "ench crusader", "bs copper bracers".
-- Stricter than a link: the keyword must START the message. Returns
-- { profession = def, keyword, query } for each profession whose keyword
-- starts it (a list), or nil.
function Parse.MatchName(msg, professions, keywordsFor)
  if type(msg) ~= "string" or msg:find("|H", 1, true) then return nil end
  local plain = string.lower(msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
  plain = plain:gsub("^%s+", "")
  local out = {}
  for _, def in ipairs(professions) do
    for _, kw in ipairs(keywordsFor(def) or {}) do
      kw = string.lower(kw)
      if kw ~= "" and plain:find("^" .. escape(kw) .. "%f[^%w]") then
        local query = plain:sub(#kw + 1):gsub("^[%s:,%-]+", ""):gsub("[%s%?!%.]+$", "")
        if query ~= "" then out[#out + 1] = { profession = def, keyword = kw, query = query } end
        break
      end
    end
  end
  return #out > 0 and out or nil
end

-- msg -> list of { profession = def, keyword, recipes = { {recipeID, name, linkID}... }, links }
-- or nil when nothing matched. keywordsFor(def) gives the keywords to use.
function Parse.Match(msg, professions, keywordsFor, lookup, lookupName, lookupOutput)
  if type(msg) ~= "string" or not msg:find("|H", 1, true) then return nil end
  local links = Parse.Links(msg)
  if #links == 0 then return nil end
  local plain = Parse.Plain(msg)
  for _, def in ipairs(professions) do
    local kw = Parse.HasKeyword(plain, keywordsFor(def))
    if kw then
      local recipes = {}
      for _, link in ipairs(links) do
        local r = Parse.Recipe(def, link, lookup, lookupName, lookupOutput)
        if r then
          recipes[#recipes + 1] = r
          if #recipes >= Parse.MAX_LINKS then break end
        end
      end
      if #recipes > 0 then return { profession = def, keyword = kw, recipes = recipes, links = links } end
    end
  end
end
