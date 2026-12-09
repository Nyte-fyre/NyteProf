-- Core/Start.lua: start-up (after the NyteCore election) and /prof (also /nyteprof).
local addonName, NP = ...

local function defaults()
  local d = { modules = {} }
  for _, id in ipairs(NP.moduleOrder) do
    local mod = NP.modules[id]
    d.modules[id] = true
    if mod.DEFAULTS then d[id] = mod.DEFAULTS end
  end
  return d
end

local function printHelp()
  NP.Print("v" .. NP.VERSION .. " commands:")
  print("  /prof  |cff888888open or close the disenchant deals window|r")
  print("  /prof status  |cff888888what Nyte Prof sees in Goonberg's prices|r")
  print("  /prof customers  |cff888888open or close the customer queue|r")
  print("  /prof fake [keyword] [recipe link]  |cff888888a test request from \"Testcustomer\"|r")
  print("  /prof browser  |cff888888open or close the recipe browser|r")
  print("  /prof list  |cff888888open or close the shopping list|r")
  print("  /prof farm  |cff888888open or close the farming tracker (gold per hour)|r")
  print("  /prof hunt [item link]  |cff888888count kills until that pattern drops (hunt mob / stop / reset)|r")
  print("  /prof ad [profession]  |cff888888post your advertisement (/prof ad preview shows it only to you)|r")
  print("  /prof recipes  |cff888888which recipes Nyte Prof has read|r")
  print("  /prof options  |cff888888the settings (same as /nyte, Prof tab)|r")
end

local function printRecipes()
  local shown = false
  for _, id in ipairs(NP.professionOrder) do
    local def = NP.professions[id]
    local at = NP.Recipes:Scanned(id)
    local s = at and NP.db.char.recipes[id]
    if s then
      print(string.format("  %s: %d recipes, read %s ago.", def.name, s.count or 0, NP.Ago(time() - at)))
      shown = true
    end
  end
  if not shown then NP.Print("no recipes read yet: open a profession window once.") end
end

local function onSlash(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = string.lower(cmd or "")
  if cmd == "" or cmd == "market" or cmd == "deals" then
    NP.Market:Toggle()
  elseif cmd == "status" then
    NP.Market:PrintStatus()
  elseif cmd == "customers" or cmd == "queue" then
    NP.Customers:Toggle()
  elseif cmd == "fake" then
    NP.Customers:Fake(rest)
  elseif cmd == "browser" or cmd == "book" then
    NP.Browser:Toggle()
  elseif cmd == "list" or cmd == "shop" or cmd == "shopping" then
    NP.Shopping:Toggle()
  elseif cmd == "farm" or cmd == "gather" then
    NP.Farm:Toggle()
  elseif cmd == "hunt" then
    NP.Hunt:Slash(rest)
  elseif cmd == "ad" or cmd == "advertise" or cmd == "advert" then
    local arg = string.lower(rest or "")
    local preview = arg:find("^preview") ~= nil or arg:find("^test") ~= nil
    if preview then arg = arg:gsub("^%S+%s*", "") end
    local prof
    for _, id in ipairs(NP.professionOrder) do
      local def = NP.professions[id]
      if arg ~= "" and (arg == id or arg == string.lower(def.name or "")) then prof = id end
      for _, kw in ipairs(def.keywords or {}) do if arg ~= "" and arg == kw then prof = prof or id end end
    end
    if preview then NP.Advert:Preview(prof) else NP.Advert:Send(prof) end
  elseif cmd == "recipes" then
    printRecipes()
  elseif cmd == "options" or cmd == "config" or cmd == "settings" then
    NP.NC:OpenSettings()
  else
    printHelp()
  end
end

local function start(NC)
  if (NC.version or 0) < NP.MIN_NYTECORE_API then
    print("|cffff6060Nyte Prof|r: needs NyteCore API " .. NP.MIN_NYTECORE_API
      .. " or newer (update any Nyte addon). Nyte Prof is off.")
    return
  end
  NP.NC = NC
  NP.db = NC:NewDB(addonName, defaults(), { schema = 1 })
  NP.Log:Start()
  local p = NP.db.profile
  -- settings added in later versions: fill them in for older profiles
  local function fill(into, from)
    for k, v in pairs(from) do
      if into[k] == nil then
        into[k] = type(v) == "table" and fill({}, v) or v
      elseif type(v) == "table" and type(into[k]) == "table" then
        fill(into[k], v)
      end
    end
    return into
  end
  fill(p, defaults())
  if NP.db.RegisterCallback then
    NP.db:RegisterCallback(function()
      fill(NP.db.profile, defaults())
      if NP.MarketWindow then NP.MarketWindow:Render() end
    end)
  end

  for _, id in ipairs(NP.moduleOrder) do
    local mod = NP.modules[id]
    if NP:ModuleEnabled(id) and mod.Init then
      local ok, err = pcall(mod.Init, mod, NC)
      if not ok then NP.Error("module " .. id, err) end
    end
  end
  NP.Options.Register(NC)

  SLASH_NYTEPROF1 = "/prof"
  SLASH_NYTEPROF2 = "/nyteprof"
  SlashCmdList.NYTEPROF = onSlash
end

NyteCoreReady(start)
