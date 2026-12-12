-- Professions/Jewelcrafting.lua: the Jewelcrafting definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...
-- Only active if this client has Jewelcrafting: a profession the game never
-- reports simply stays unused.

NP:RegisterProfession({
  id = "jewelcrafting",
  name = "Jewelcrafting",
  skillLineID = 755,
  icon = "Interface\\Icons\\INV_Misc_Gem_01", barColor = { 0.92, 0.38, 0.70 }, -- the window's icon and skill bar
  keywords = { "jc", "jewelcrafter", "jewelcrafting" },
  linkTypes = { "enchant", "spell" }, -- trade skill recipe links
  recipeItemPrefixes = { "Design: " },
  -- Customers: you craft the item and hand it over in the trade window.
  service = { kind = "craft", verb = "Craft" },
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
