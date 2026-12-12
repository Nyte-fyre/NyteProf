-- Professions/Engineering.lua: the Engineering definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...

NP:RegisterProfession({
  id = "engineering",
  name = "Engineering",
  skillLineID = 202,
  icon = "Interface\\Icons\\Trade_Engineering", barColor = { 0.90, 0.72, 0.22 }, -- the window's icon and skill bar
  keywords = { "engi", "engineer", "engineering" },
  linkTypes = { "enchant", "spell" }, -- trade skill recipe links
  recipeItemPrefixes = { "Schematic: " },
  -- Customers: you craft the item and hand it over in the trade window.
  service = { kind = "craft", verb = "Craft" },
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
