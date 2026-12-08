-- Core/Start.lua: start-up (after the NyteCore election) and /nyteprof.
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
  print("  /nyteprof  |cff888888open or close the disenchant deals window|r")
  print("  /nyteprof status  |cff888888what Nyte Prof sees in Goonberg's prices|r")
  print("  /nyteprof options  |cff888888the settings (same as /nyte, Prof tab)|r")
end

local function onSlash(msg)
  local cmd = string.lower((msg or ""):match("^%s*(%S*)") or "")
  if cmd == "" or cmd == "market" or cmd == "deals" then
    NP.Market:Toggle()
  elseif cmd == "status" then
    NP.Market:PrintStatus()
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

  SLASH_NYTEPROF1 = "/nyteprof"
  SLASH_NYTEPROF2 = "/nprof"
  SlashCmdList.NYTEPROF = onSlash
end

NyteCoreReady(start)
