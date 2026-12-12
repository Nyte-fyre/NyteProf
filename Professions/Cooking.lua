-- Professions/Cooking.lua: the Cooking definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...

NP:RegisterProfession({
  id = "cooking",
  name = "Cooking",
  skillLineID = 185,
  secondary = 1, -- icon order, after the main professions
  icon = "Interface\\Icons\\INV_Misc_Food_15", barColor = { 0.92, 0.58, 0.20 }, -- the window's icon and skill bar
  keywords = { "cook", "cooking" },
  linkTypes = { "enchant", "spell" }, -- trade skill recipe links
  recipeItemPrefixes = { "Recipe: " },
  -- Customers: you craft the item and hand it over in the trade window.
  service = { kind = "craft", verb = "Craft" },
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
