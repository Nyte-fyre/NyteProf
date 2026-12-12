-- Professions/Skinning.lua: the Skinning definition. Profession specifics live
-- here; the modules only read these fields (see Professions/Enchanting.lua).
local _, NP = ...
-- Gathering only: no profession window, no recipes.

NP:RegisterProfession({
  id = "skinning",
  name = "Skinning",
  skillLineID = 393,
  icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", barColor = { 0.78, 0.60, 0.42 }, -- the window's icon and skill bar
  gather = true,
  noRecipes = true, -- nothing to sell or advertise (the guide shows instead)
  -- Gathering list (Modules/Gather): what you can skin, by the skill it
  -- needs; zones best first. skill = the lowest beast in
  -- the band, full = all of them (level x 5; 10 per level from 11 to 20).
  gatherNodes = {
    { name = "Beasts level 1-10", item = 2934, skill = 1, full = 1, note = "Gives Ruined Leather Scraps, Light Leather.", spot = "Starting-zone beasts count up to 75.",
      best = { "Durotar", "Mulgore", "Tirisfal Glades", "Elwynn Forest", "Dun Morogh", "Teldrassil", "Zephras Isle" },
      zones = { "Durotar", "Mulgore", "Tirisfal Glades", "Elwynn Forest", "Dun Morogh", "Teldrassil", "Zephras Isle" } },
    { name = "Beasts level 11-15", item = 2318, skill = 10, full = 50, note = "Gives Light Leather.",
      zones = { "The Barrens", "Silverpine Forest", "Loch Modan", "Darkshore", "Westfall" } },
    { name = "Beasts level 16-20", item = 2318, skill = 60, full = 100, note = "Gives Light Leather, some Medium.", spot = "Barrens: raptors west of Northwatch Hold.",
      best = { "The Barrens", "Loch Modan" },
      zones = { "The Barrens", "Darkshore", "Loch Modan", "Redridge Mountains", "Ashenvale", "Stonetalon Mountains" } },
    { name = "Beasts level 21-25", item = 2319, skill = 105, full = 125, note = "Gives Medium Leather, some Light.", spot = "Hillsbrad: bears and lions by the yeti cave.",
      best = { "Hillsbrad Foothills" },
      zones = { "Hillsbrad Foothills", "Wetlands", "Ashenvale", "Duskwood", "Stonetalon Mountains", "The Barrens" } },
    { name = "Beasts level 26-30", item = 2319, skill = 130, full = 150, note = "Gives Medium Leather, some Heavy.", spot = "Duskwood: worgen in the Rotting Orchard.",
      best = { "Wetlands", "Duskwood", "Thousand Needles" },
      zones = { "Thousand Needles", "Wetlands", "Hillsbrad Foothills", "Duskwood", "Ashenvale" } },
    { name = "Beasts level 31-35", item = 4234, skill = 155, full = 175, note = "Gives Heavy Leather, some Medium.", spot = "Hillsbrad: yetis in Foothill Caverns (30-32).",
      best = { "Hillsbrad Foothills", "Thousand Needles" },
      zones = { "Hillsbrad Foothills", "Thousand Needles", "Stranglethorn Vale", "Arathi Highlands", "Desolace", "Alterac Mountains" } },
    { name = "Beasts level 36-40", item = 4234, skill = 180, full = 200, note = "Gives Heavy Leather, some Thick.",
      zones = { "Stranglethorn Vale", "Badlands", "Desolace", "Dustwallow Marsh", "Swamp of Sorrows" } },
    { name = "Beasts level 41-45", item = 4304, skill = 205, full = 225, note = "Gives Thick Leather, some Heavy.", spot = "Feralas: yetis and hippogryphs, Feral Scar Vale.",
      best = { "Feralas" },
      zones = { "Feralas", "Tanaris", "Swamp of Sorrows", "The Hinterlands", "Dustwallow Marsh", "Badlands" } },
    { name = "Beasts level 46-50", item = 4304, skill = 230, full = 250, note = "Gives Thick Leather, some Rugged.", spot = "Un'Goro: raptors in the east (48-51).",
      best = { "Un'Goro Crater", "Feralas" },
      zones = { "The Hinterlands", "Feralas", "Tanaris", "Un'Goro Crater", "Blasted Lands", "Azshara" } },
    { name = "Beasts level 51-55", item = 8170, skill = 255, full = 275, note = "Gives Rugged Leather, some Thick.", spot = "Un'Goro: diemetradons, northwest (52-55).",
      best = { "Un'Goro Crater" },
      zones = { "Un'Goro Crater", "Felwood", "Western Plaguelands", "Burning Steppes", "Winterspring", "Blasted Lands", "Azshara" } },
    { name = "Beasts level 56-60", item = 8170, skill = 280, full = 300, note = "Gives Rugged Leather.",
      zones = { "Winterspring", "Eastern Plaguelands", "Burning Steppes", "Silithus", "Un'Goro Crater" } },
  },
  -- side "A", "H" or "AH" (both). junior: starting-zone trainer, teaches
  -- Apprentice only; everyone else teaches every rank.
  gatherTrainers = {
    { name = "Thuwd", side = "H", zone = "Orgrimmar", place = "The Drag" },
    { name = "Mooranta", side = "H", zone = "Thunder Bluff" },
    { name = "Killian Hagey", side = "H", zone = "Undercity", place = "Rogues' Quarter" },
    { name = "Yonn Deepcut", side = "H", zone = "Mulgore", place = "Bloodhoof Village" },
    { name = "Rand Rhobart", side = "H", zone = "Tirisfal Glades", place = "southeast of Brill" },
    { name = "Dranh", side = "H", zone = "The Barrens", place = "Camp Taurajo" },
    { name = "Malux", side = "H", zone = "Desolace", place = "Shadowprey Village" },
    { name = "Kulleg Stonehorn", side = "H", zone = "Feralas", place = "Camp Mojache" },
    { name = "Kagil", side = "H", zone = "Durotar", place = "The Den", junior = true },
    { name = "Nawka Wildsong", side = "H", zone = "Mulgore", place = "Camp Narache", junior = true },
    { name = "Margaret Weaver", side = "H", zone = "Tirisfal Glades", place = "Deathknell", junior = true },
    { name = "Maris Granger", side = "A", zone = "Stormwind City", place = "Old Town" },
    { name = "Balthus Stoneflayer", side = "A", zone = "Ironforge" },
    { name = "Eladriel", side = "A", zone = "Darnassus", place = "Craftsmen's Terrace" },
    { name = "Helene Peltskinner", side = "A", zone = "Elwynn Forest", place = "Goldshire" },
    { name = "Radnaal Maneweaver", side = "A", zone = "Teldrassil" },
    { name = "Wilma Ranthal", side = "A", zone = "Redridge Mountains" },
    { name = "Jayla", side = "A", zone = "Ashenvale", place = "Silverwind Refuge" },
    { name = "Riley Peltskinner", side = "A", zone = "Elwynn Forest", place = "Northshire", junior = true },
    { name = "Brighid Stormflayer", side = "A", zone = "Dun Morogh", place = "Coldridge Valley", junior = true },
    { name = "Terunne Bearshaper", side = "A", zone = "Teldrassil", place = "Aldrassil", junior = true },
    { name = "Ishlee Breezewhisper", side = "AH", zone = "Zephras Isle", place = "Valanaar" },
    { name = "Mendalass Tattermend", side = "AH", zone = "Zephras Isle", place = "Shen'dar Village" },
  },
  -- Where to level, by skill (A / H when the sides differ).
  gatherPath = {
    { to = 75, A = { "Elwynn Forest", "Dun Morogh", "Teldrassil", "Zephras Isle" },
      H = { "Durotar", "Mulgore", "Tirisfal Glades", "Zephras Isle" } },
    { to = 150, A = { "Loch Modan", "Wetlands" },
      H = { "The Barrens" } },
    { to = 225, A = { "Hillsbrad Foothills", "Duskwood", "Thousand Needles" },
      H = { "Hillsbrad Foothills", "Thousand Needles" } },
    { to = 250, zones = { "Feralas" } },
    { to = 300, zones = { "Un'Goro Crater" } },
  },
})
