-- Modules/Browser/Browser.lua: the Browser module (Phase 3). Opens the
-- recipe window beside Blizzard's profession window when that opens (the
-- Blizzard window stays usable: it's the fallback), and refreshes the
-- numbers when bags or recipes change.
local _, NP = ...
local W, R = NP.BrowserWindow, NP.Recipes

local Browser = NP:RegisterModule("browser", { title = "Browser", order = 30 })
NP.Browser = Browser

Browser.DEFAULTS = {
  openWithProfession = true, -- show beside the profession window when it opens
  dock = true,
  sort = "group",
  group = nil,
  makeableOnly = false,
  skillupsOnly = false,
  favoritesOnly = false,
  favorites = {},            -- [professionId] = { [recipeID] = true }
}

local function P() return NP.db.profile.browser end

local function onProfession(what)
  if what == "show" then
    if not P().openWithProfession then return end
    local def = R:OpenProfession()
    if not def then return end -- a profession NyteProf doesn't cover yet
    W:Build()
    Browser.openedWithProfession = not W.frame:IsShown()
    C_Timer.After(0.1, function()
      local pf, name = W.ProfessionFrame()
      NP.Log:Add("professionFrame", { name = name })
      if P().dock and pf then W:Dock() end
      W:Show()
      W:Render()
    end)
  elseif what == "close" then
    if W.frame then
      if Browser.openedWithProfession then W:Hide() end
      Browser.openedWithProfession = false
      W:Undock()
    end
  else
    W:Render()
  end
end

function Browser:Init()
  R:Listen(onProfession)
  local pending = false
  NP:On("BAG_UPDATE_DELAYED", function()
    if pending or not (W.frame and W.frame:IsShown()) then return end
    pending = true
    C_Timer.After(0.3, function() pending = false W:Render() end)
  end)
end

function Browser:Toggle()
  if not NP:ModuleEnabled("browser") then
    NP.Print("the Browser module is off (/nyte > Prof).")
    return
  end
  W:Toggle()
end
