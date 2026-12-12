-- Professions/Leatherworking.lua: the Leatherworking definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...

NP:RegisterProfession({
  id = "leatherworking",
  name = "Leatherworking",
  skillLineID = 165,
  icon = "Interface\\Icons\\INV_Misc_ArmorKit_17", barColor = { 0.72, 0.50, 0.28 }, -- the window's icon and skill bar
  keywords = { "lw", "leatherworker", "leatherworking" },
  linkTypes = { "enchant", "spell" }, -- trade skill recipe links
  recipeItemPrefixes = { "Pattern: " },
  -- Customers: you craft the item and hand it over in the trade window.
  service = { kind = "craft", verb = "Craft" },
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
