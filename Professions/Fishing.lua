-- Professions/Fishing.lua: the Fishing definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...
-- Secondary, gathering only: no recipes.

NP:RegisterProfession({
  id = "fishing",
  name = "Fishing",
  skillLineID = 356,
  gather = true,
  noRecipes = true, -- no profession window to read
})
