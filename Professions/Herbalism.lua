-- Professions/Herbalism.lua: the Herbalism definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...
-- Gathering only: no profession window, no recipes. Registered so the
-- suite knows the profession (later: herb values).

NP:RegisterProfession({
  id = "herbalism",
  name = "Herbalism",
  skillLineID = 182,
  gather = true,
  noRecipes = true, -- no profession window to read
})
