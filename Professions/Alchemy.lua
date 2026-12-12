-- Professions/Alchemy.lua: the Alchemy definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...

NP:RegisterProfession({
  id = "alchemy",
  name = "Alchemy",
  skillLineID = 171,
  icon = "Interface\\Icons\\Trade_Alchemy", barColor = { 0.18, 0.72, 0.62 }, -- the window's icon and skill bar
  keywords = { "alch", "alchemy", "alchemist" },
  linkTypes = { "enchant", "spell" }, -- trade skill recipe links
  recipeItemPrefixes = { "Recipe: " },
  -- Customers: you craft the item and hand it over in the trade window.
  service = { kind = "craft", verb = "Craft" },
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
