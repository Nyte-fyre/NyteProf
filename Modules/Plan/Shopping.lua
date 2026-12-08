-- Modules/Plan/Shopping.lua: the Shopping list module. Opens the list
-- beside the Auction House when something on it is still missing, keeps it
-- fresh when bags change, and takes a craft off the list when it lands.
local _, NP = ...
local Plan, W, R = NP.Plan, NP.PlanWindow, NP.Recipes

local Shopping = NP:RegisterModule("plan", { title = "Shopping list", order = 40 })
NP.Shopping = Shopping

Shopping.DEFAULTS = {
  openWithAH = true, -- show the list beside the AH when materials are missing
  dock = true,
}

local function P() return NP.db.profile.plan end

local function onAHShow()
  local p = P()
  if not p.openWithAH or #Plan.List() == 0 then return end
  local _, totals = Plan:Shopping()
  if totals.missing == 0 then return end
  W:Build()
  Shopping.openedWithAH = not W.frame:IsShown()
  C_Timer.After(0.3, function()
    local ah = _G.AuctionHouseFrame or _G.AuctionFrame
    if not (ah and ah:IsShown()) then return end
    if p.dock then W:Dock() end
    W:Show()
  end)
end

local function onAHClosed()
  if not W.frame then return end
  if Shopping.openedWithAH then W:Hide() end
  Shopping.openedWithAH = false
  W:Undock()
end

function Shopping:Init()
  Plan.onChange = function()
    W:Render()
    if NP.BrowserWindow then NP.BrowserWindow:Render() end
  end
  NP:On("AUCTION_HOUSE_SHOW", onAHShow)
  NP:On("AUCTION_HOUSE_CLOSED", onAHClosed)
  NP:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
    if unit == "player" then Plan:SpellSucceeded(spellID) end
  end)
  local pending = false
  NP:On("BAG_UPDATE_DELAYED", function()
    if pending or not (W.frame and W.frame:IsShown()) then return end
    pending = true
    C_Timer.After(0.3, function() pending = false W:Render() end)
  end)
  R:Listen(function() W:Render() end)
end

function Shopping:Toggle()
  if not NP:ModuleEnabled("plan") then
    NP.Print("the Shopping list module is off (/nyte > Prof).")
    return
  end
  W:Toggle()
end
