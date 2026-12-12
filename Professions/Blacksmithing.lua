-- Professions/Blacksmithing.lua: the Blacksmithing definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...

NP:RegisterProfession({
  id = "blacksmithing",
  name = "Blacksmithing",
  skillLineID = 164,
  icon = "Interface\\Icons\\Trade_BlackSmithing", barColor = { 0.80, 0.42, 0.22 }, -- the window's icon and skill bar
  keywords = { "bs", "blacksmith", "blacksmithing" },
  linkTypes = { "enchant", "spell" }, -- trade skill recipe links
  recipeItemPrefixes = { "Plans: " },
  -- Customers: you craft the item and hand it over in the trade window.
  service = { kind = "craft", verb = "Craft" },
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
