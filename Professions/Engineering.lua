-- Professions/Engineering.lua: the Engineering definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...

NP:RegisterProfession({
  id = "engineering",
  name = "Engineering",
  skillLineID = 202,
  keywords = { "engi", "engineer", "engineering" },
  linkTypes = { "enchant", "spell" }, -- trade skill recipe links
  recipeItemPrefixes = { "Schematic: " },
  -- Customers: you craft the item and hand it over in the trade window.
  service = { kind = "craft", verb = "Craft" },
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
