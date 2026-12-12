-- Professions/Fishing.lua: the Fishing definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...
-- Secondary, gathering only: no recipes.

NP:RegisterProfession({
  id = "fishing",
  name = "Fishing",
  skillLineID = 356,
  secondary = 2, -- icon order, after the main professions
  icon = "Interface\\Icons\\Trade_Fishing", barColor = { 0.25, 0.58, 0.92 }, -- the window's icon and skill bar
  gather = true,
  noRecipes = true, -- no profession window to read
})
