-- Professions/Skinning.lua: the Skinning definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...
-- Gathering only: no profession window, no recipes.

NP:RegisterProfession({
  id = "skinning",
  name = "Skinning",
  skillLineID = 393,
  gather = true,
  noRecipes = true, -- no profession window to read
})
