-- Professions/Alchemy.lua: the Alchemy definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...

NP:RegisterProfession({
  id = "alchemy",
  name = "Alchemy",
  skillLineID = 171,
  keywords = { "alch", "alchemy", "alchemist" },
  linkTypes = { "enchant", "spell" }, -- trade skill recipe links
  recipeItemPrefixes = { "Recipe: " },
  -- Customers: you craft the item and hand it over in the trade window.
  service = { kind = "craft", verb = "Craft" },
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
