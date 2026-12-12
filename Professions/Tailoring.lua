-- Professions/Tailoring.lua: the Tailoring definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...

NP:RegisterProfession({
  id = "tailoring",
  name = "Tailoring",
  skillLineID = 197,
  icon = "Interface\\Icons\\Trade_Tailoring", barColor = { 0.45, 0.52, 0.95 }, -- the window's icon and skill bar
  keywords = { "tailor", "tailoring" },
  linkTypes = { "enchant", "spell" }, -- trade skill recipe links
  recipeItemPrefixes = { "Pattern: " },
  -- Customers: you craft the item and hand it over in the trade window.
  service = { kind = "craft", verb = "Craft" },
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
