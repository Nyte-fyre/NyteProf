-- Modules/Customers/Advert.lua: the one-click advertisement.
-- The text is the player's own template (Customers settings), with tokens:
--   %prof%   the clickable link to your profession ([Enchanting]: shows
--            your recipes), or its name before the window was opened once
--   %profname% just the name
--   %kw%     its first request keyword ("ench")
--   %link%   the link of your first favorite recipe
--   %links%  links of your favorites (as many as fit)
--   %list%   short names of your favorites ("Crusader, Fiery Weapon")
-- Raid-icon tags ({star}, {moon}, {purple}...) are the game's own and pass
-- through. Favorites are the Recipe browser's (its Favorite button).
-- Sending needs a real click (a button, or typing /prof ad): the game
-- only lets channel messages through on a key press or click.
local _, NP = ...
local R, Q, Log = NP.Recipes, NP.CustomersQueue, NP.Log
local Ad = {}
NP.Advert = Ad

Ad.MAX = 255
Ad.DEFAULT = "{star} %prof% {star} %links% and more. Whisper \"%kw% name\" for the materials and price!"
Ad.lastSent = nil

local function P() return NP.db.profile.customers end

-- "Enchant Weapon - Crusader" -> "Crusader"; names without " - " stay.
function Ad.ShortName(name)
  name = tostring(name or "")
  return name:match(" %- (.+)$") or name
end

function Ad.Favorites(profId)
  local b = NP.db.profile.browser
  local set = b and type(b.favorites) == "table" and b.favorites[profId]
  local out = {}
  if type(set) ~= "table" then return out end
  for id in pairs(set) do
    local entry = R:Get(profId, id)
    if entry then out[#out + 1] = { id = id, name = entry.name, link = entry.link } end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- A recipe's chat link: stored when the profession was read, else asked
-- for now, else its name in brackets.
function Ad.Link(fav)
  if fav.link then return fav.link end
  local ts = C_TradeSkillUI
  if ts and ts.GetRecipeLink then
    local ok, link = pcall(ts.GetRecipeLink, fav.id)
    if ok and type(link) == "string" and not (issecretvalue and issecretvalue(link)) then return link end
  end
  return "[" .. fav.name .. "]"
end

function Ad.Template(profId)
  local p = P()
  local t = type(p.adTexts) == "table" and p.adTexts[profId]
  if type(t) == "string" and t:find("%S") then return t end
  return Ad.DEFAULT
end

-- The ad text for a profession, cut to fit the chat limit by dropping
-- favorites from the end. Returns text, number of favorites used.
function Ad.Text(profId, template, max)
  max = max or Ad.MAX
  local def = NP:Profession(profId)
  if not def then return nil end
  template = template or Ad.Template(profId)
  local favs = Ad.Favorites(profId)
  local kws = NP.Customers.KeywordsFor(def)
  local kw = kws[1] or ""
  local saved = NP.db.char.recipes and NP.db.char.recipes[profId]
  local profLink = saved and saved.listLink
  local function render(n, plainProf)
    local links, names = {}, {}
    for i = 1, n do
      links[i] = Ad.Link(favs[i])
      names[i] = Ad.ShortName(favs[i].name)
    end
    local function sub(s, token, value) return (s:gsub("%%" .. token .. "%%", function() return value end)) end
    local s = template
    s = sub(s, "profname", def.name or profId)
    s = sub(s, "prof", (not plainProf and profLink) or def.name or profId)
    s = sub(s, "kw", kw)
    s = sub(s, "links", table.concat(links, " "))
    s = sub(s, "link", links[1] or "")
    s = sub(s, "list", table.concat(names, ", "))
    s = s:gsub("%s%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return s
  end
  for n = #favs, 0, -1 do
    local s = render(n)
    if #s <= max then return s, n end
  end
  -- still too long: the profession's name instead of its link, then cut
  -- (never in the middle of a link: cut text only)
  local s = render(0, true)
  if #s <= max then return s, 0 end
  s = s:gsub("|c%x+|H.-|h.-|h|r", "")
  return s:sub(1, max), 0
end

-- The profession to advertise: the one given, the open profession window,
-- or the first profession that takes requests.
function Ad.Profession(profId)
  if profId and NP:Profession(profId) then return profId end
  local open = R.OpenProfession and R:OpenProfession()
  if open and open.id then return open.id end
  local first = NP.Customers.Professions()[1]
  return first and first.id
end

-- The trade channel's number, or nil when you're not in one.
function Ad.TradeChannel()
  if not GetChannelList then return nil end
  local list = { GetChannelList() }
  local best
  for i = 1, #list, 3 do
    local id, name, disabled = list[i], list[i + 1], list[i + 2]
    if type(name) == "string" and not disabled then
      local low = string.lower(name)
      if low:find("^trade") then return id end
      if not best and low:find("trade") then best = id end
    end
  end
  return best
end

-- Sends the ad. true, or false and why (printed too).
function Ad:Send(profId)
  local p = P()
  profId = Ad.Profession(profId)
  if not profId then
    NP.Print("nothing to advertise: open a profession window once so Nyte Prof can read it.")
    return false, "noProf"
  end
  local now = GetTime()
  local wait = (p.adCooldown or 30) - (now - (self.lastSent or -1000))
  if wait > 0 then
    NP.Print(string.format("wait %d more seconds before advertising again.", math.ceil(wait)))
    return false, "cooldown"
  end
  local text, used = Ad.Text(profId)
  if not text or text == "" then return false, "empty" end
  local where = p.adChannel or "trade"
  local ok
  if where == "trade" then
    local ch = Ad.TradeChannel()
    if not ch then
      NP.Print("you're not in a Trade channel (only in cities). Change where the ad goes in /prof options.")
      return false, "noChannel"
    end
    ok = pcall(SendChatMessage, text, "CHANNEL", nil, ch)
  else
    ok = pcall(SendChatMessage, text, string.upper(where))
  end
  self.lastSent = now
  Log:Add("advert", { prof = profId, ch = where, ok = ok, len = #text, favs = used })
  if ok and used == 0 and #Ad.Favorites(profId) == 0 then
    NP.Print("tip: favorite recipes in the Recipe browser to put them in your ad.")
  end
  return ok
end

-- What the ad would say, printed only to you.
function Ad:Preview(profId)
  profId = Ad.Profession(profId)
  if not profId then NP.Print("nothing to advertise yet.") return end
  local text = Ad.Text(profId)
  NP.Print("your ad (" .. #(text or "") .. "/" .. Ad.MAX .. "): " .. tostring(text))
end

-- "Copy ad": addons can't reach the clipboard, so the ad goes into your
-- chat box as a whisper: to your target if it's a player, else with the
-- cursor after "/w " for the name. Press Enter to send it.
function Ad:Copy(profId)
  profId = Ad.Profession(profId)
  if not profId then NP.Print("nothing to advertise yet.") return false end
  local name
  if UnitIsPlayer and UnitIsPlayer("target") and not (UnitIsUnit and UnitIsUnit("target", "player")) then
    local n, realm = UnitName("target")
    if type(n) == "string" and not (issecretvalue and issecretvalue(n)) then
      name = (realm and realm ~= "") and (n .. "-" .. realm) or n
    end
  end
  local prefix = "/w " .. (name and (name .. " ") or "")
  local text = Ad.Text(profId, nil, Ad.MAX - #prefix - (name and 0 or 13))
  local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or _G.ChatFrame_OpenChat
  if not open then NP.Print(text) return false end
  open("")
  local eb = (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
    or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow())
  if not eb then NP.Print(text) return false end
  eb:SetText(prefix .. (name and "" or " ") .. text)
  -- no target: put the cursor where the name goes
  if not name and eb.SetCursorPosition then eb:SetCursorPosition(3) end
  Log:Add("advertCopy", { prof = profId, target = name ~= nil, len = #text })
  return true
end
