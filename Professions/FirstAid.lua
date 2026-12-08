-- Professions/FirstAid.lua: the First Aid definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...
-- Secondary. Bandages are rarely asked for, so no chat keyword by default
-- (players can add one in /nyte > Prof).

NP:RegisterProfession({
  id = "firstaid",
  name = "First Aid",
  skillLineID = 129,
  recipeItemPrefixes = { "Manual: " },
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
