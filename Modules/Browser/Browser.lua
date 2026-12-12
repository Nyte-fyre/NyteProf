-- Modules/Browser/Browser.lua: the Browser module (Phase 3). Opens the
-- recipe window beside Blizzard's profession window when that opens, and
-- refreshes the numbers when bags or recipes change.
--
-- "Replace Blizzard's window" (off by default): Blizzard's window is made
-- invisible and parked off-screen (never resized or hidden, since
-- hiding it ends the profession session and crafting with it), and the
-- recipe window takes its place. Closing the recipe window closes the
-- profession. "Blizzard window" in its title bar brings Blizzard's back
-- until the profession closes.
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
  replace = false,           -- take over from Blizzard's profession window
}

local function P() return NP.db.profile.browser end

local function onProfession(what)
  if what == "show" then
    local def = R:OpenProfession()
    if not def then return end -- a profession NyteProf doesn't cover (or a linked one)
    NP.db.char.lastProfession = def.id -- for /prof
    W.picked = nil
    local replace = P().replace and not Browser.blizzardThisTime
    if not (P().openWithProfession or replace) then return end
    W:Build()
    Browser.openedWithProfession = Browser.openedWithProfession or not W.frame:IsShown()
    C_Timer.After(0.1, function()
      local pf, name = W.ProfessionFrame()
      NP.Log:Add("professionFrame", { name = name, replace = replace or nil })
      if replace and pf then
        W:TakeOver(pf)
        W:Undock()
      elseif P().dock and pf then
        W:Dock()
      end
      W:Show()
      W:Render()
    end)
  elseif what == "close" then
    W:GiveBack()
    Browser.blizzardThisTime = false
    W.target, W.targetLink = nil, nil
    if W.frame then
      if Browser.openedWithProfession then
        W.closingWithProfession = true
        W:Hide()
        W.closingWithProfession = false
      end
      Browser.openedWithProfession = false
      W:Undock()
    end
  else
    W:Render()
  end
end

-- "Blizzard window" button: Blizzard's window back until this profession closes
function Browser:ShowBlizzard()
  Browser.blizzardThisTime = true
  W:GiveBack()
  if W.ProfessionFrame() then W:Dock() end
  W:Render()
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
