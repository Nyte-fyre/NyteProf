-- Professions/Mining.lua: the Mining definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...
-- Gathering, but Smelting has a profession window, so its recipes show up
-- in the Browser like any other.

NP:RegisterProfession({
  id = "mining",
  name = "Mining",
  skillLineID = 186,
  gather = true,
  -- Browser: grouped by the game's own recipe categories.
  browse = { groupLabel = "Type" },
})
