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

-- "Whisper ad": a small pop-up asks for the name (your target's is
-- filled in), Enter or Send whispers the ad to them.
local function targetName()
  if not (UnitIsPlayer and UnitIsPlayer("target")) then return nil end
  if UnitIsUnit and UnitIsUnit("target", "player") then return nil end
  local n, realm = UnitName("target")
  if type(n) ~= "string" or (issecretvalue and issecretvalue(n)) then return nil end
  return (realm and realm ~= "") and (n .. "-" .. realm) or n
end

function Ad:Whisper(profId, name)
  profId = Ad.Profession(profId)
  name = name and name:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^/w%s+", "")
  -- names on this server can have spaces ("Pookahs Dead"); no codes though
  if not profId or not name or name == "" or name:find("[|{}]") then return false end
  local text = Ad.Text(profId)
  local ok = pcall(SendChatMessage, text, "WHISPER", nil, name)
  Log:Add("advertWhisper", { prof = profId, ok = ok, len = #text })
  return ok
end

function Ad:BuildAsk()
  if self.ask then return self.ask end
  local nc = NP.NC
  local f = nc:CreatePanel(UIParent, "NyteProfAdWhisper")
  self.ask = f
  f:SetSize(260, 114)
  f:SetFrameStrata("DIALOG")
  f:SetPoint("CENTER", 0, 120)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:Hide()
  tinsert(UISpecialFrames, "NyteProfAdWhisper")
  f.title = nc:CreateText(f, "Whisper your ad to", "title", "accent")
  f.title:SetPoint("TOP", 0, -10)
  local holder = CreateFrame("Frame", nil, f)
  holder:SetSize(236, 22)
  holder:SetPoint("TOP", 0, -34)
  nc:StyleFrame(holder, { bg = "bgAlt" })
  local e = CreateFrame("EditBox", nil, holder)
  e:SetPoint("TOPLEFT", 1, -1)
  e:SetPoint("BOTTOMRIGHT", -1, 1)
  e:SetAutoFocus(false)
  e:SetMaxLetters(48)
  e:SetTextInsets(6, 6, 0, 0)
  nc:StyleFont(e)
  f.name = e
  f.hint = nc:CreateText(f, "or shift-click their name in chat", "small", "textDim")
  f.hint:SetPoint("TOP", holder, "BOTTOM", 0, -4)
  -- shift-click a player's name in chat while this is open: it fills the box
  if type(SetItemRef) == "function" and hooksecurefunc then
    hooksecurefunc("SetItemRef", function(link) Ad.NameFromLink(link) end)
  end
  local function send()
    local name = e:GetText()
    if Ad:Whisper(f.prof, name) then
      NP.Print("ad whispered to " .. name .. ".")
      f:Hide()
    else
      NP.Print("type a player name first.")
    end
  end
  e:SetScript("OnEnterPressed", send)
  e:SetScript("OnEscapePressed", function() f:Hide() end)
  f.send = nc:CreateButton(f, "Send", send, 80)
  f.send:SetPoint("BOTTOMRIGHT", -12, 10)
  f.cancel = nc:CreateButton(f, "Cancel", function() f:Hide() end, 80)
  f.cancel:SetPoint("RIGHT", f.send, "LEFT", -6, 0)
  f:SetScript("OnHide", function() e:ClearFocus() end)
  return f
end

-- "player:Name-Realm:lineID:..." shift-clicked while the pop-up is open
function Ad.NameFromLink(link)
  local f = Ad.ask
  if not (f and f:IsShown() and IsShiftKeyDown and IsShiftKeyDown()) then return false end
  if type(link) ~= "string" or (issecretvalue and issecretvalue(link)) then return false end
  local kind, name = link:match("^(%a+):([^:]+)")
  if kind ~= "player" or not name or name == "" then return false end
  -- the same realm needs no "-Realm"
  local realm = GetRealmName and GetRealmName()
  if realm then
    local short = realm:gsub("%s", "")
    local n, r = name:match("^(.-)%-(.+)$")
    if n and (r == realm or r == short) then name = n end
  end
  f.name:SetText(name)
  f.name:SetFocus()
  return true
end

function Ad:AskWhisper(profId)
  profId = Ad.Profession(profId)
  if not profId then NP.Print("nothing to advertise yet.") return false end
  local f = self:BuildAsk()
  f.prof = profId
  f.name:SetText(targetName() or "")
  f:Show()
  f.name:SetFocus()
  return true
end
