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
  -- Gathering list (Modules/Gather): what you can mine, by the skill it
  -- needs; zones best first.
  gatherNodes = {
    { name = "Poor Copper Vein", item = 2770, skill = 1, note = "New in Forever: starting zones only.",
      zones = { "Durotar", "Mulgore", "Tirisfal Glades", "Elwynn Forest", "Dun Morogh", "Zephras Isle" } },
    { name = "Copper Vein", item = 2770, skill = 1,
      zones = { "Durotar", "Mulgore", "Elwynn Forest", "Dun Morogh", "Tirisfal Glades", "Darkshore", "Loch Modan", "Westfall", "Silverpine Forest", "The Barrens", "Redridge Mountains", "Stonetalon Mountains", "Ashenvale", "Thousand Needles", "Hillsbrad Foothills", "Duskwood", "Wetlands" } },
    { name = "Tin Vein", item = 2771, skill = 65,
      zones = { "Hillsbrad Foothills", "Redridge Mountains", "Wetlands", "Duskwood", "Ashenvale", "The Barrens", "Westfall", "Loch Modan", "Silverpine Forest", "Thousand Needles", "Stonetalon Mountains", "Darkshore", "Arathi Highlands", "Stranglethorn Vale", "Desolace" } },
    { name = "Incendicite Mineral Vein", item = 3340, skill = 65, note = "Quest ore, in Thelgen Rock.",
      zones = { "Wetlands" } },
    { name = "Silver Vein", item = 2775, skill = 75, note = "Rare: appears in place of a tin or iron vein.",
      zones = { "Hillsbrad Foothills", "Wetlands", "Duskwood", "Redridge Mountains", "Ashenvale", "Arathi Highlands", "Stranglethorn Vale", "Alterac Mountains", "Badlands", "Westfall", "Loch Modan", "Silverpine Forest", "The Barrens", "The Hinterlands", "Swamp of Sorrows" } },
    { name = "Lesser Bloodstone Deposit", item = 4278, skill = 75, note = "Quest ore, in Drywhisker Gorge.",
      zones = { "Arathi Highlands" } },
    { name = "Iron Deposit", item = 2772, skill = 125,
      zones = { "Arathi Highlands", "Thousand Needles", "Stranglethorn Vale", "Alterac Mountains", "Badlands", "Desolace", "Wetlands", "Duskwood", "Ashenvale", "Hillsbrad Foothills", "Swamp of Sorrows", "The Hinterlands", "Feralas", "Searing Gorge", "Stonetalon Mountains", "Dustwallow Marsh" } },
    { name = "Indurium Mineral Vein", item = 5833, skill = 150, note = "Quest ore, inside Uldaman (Badlands).",
      zones = {  } },
    { name = "Gold Vein", item = 2776, skill = 155, note = "Rare: appears in place of an iron or mithril vein.",
      zones = { "Arathi Highlands", "Badlands", "Stranglethorn Vale", "Alterac Mountains", "The Hinterlands", "Searing Gorge", "Burning Steppes", "Tanaris", "Swamp of Sorrows", "Blasted Lands", "Wetlands", "Duskwood", "Thousand Needles", "Hillsbrad Foothills", "Eastern Plaguelands", "Western Plaguelands" } },
    { name = "Mithril Deposit", item = 3858, skill = 175,
      zones = { "Badlands", "The Hinterlands", "Searing Gorge", "Burning Steppes", "Arathi Highlands", "Stranglethorn Vale", "Tanaris", "Blasted Lands", "Alterac Mountains", "Swamp of Sorrows", "Azshara", "Desolace", "Feralas", "Western Plaguelands", "Eastern Plaguelands", "Un'Goro Crater", "Silithus", "Winterspring", "Felwood" } },
    { name = "Truesilver Deposit", item = 7911, skill = 230, note = "Rare: appears in place of a mithril or thorium vein.",
      zones = { "Burning Steppes", "The Hinterlands", "Badlands", "Searing Gorge", "Blasted Lands", "Arathi Highlands", "Alterac Mountains", "Tanaris", "Western Plaguelands", "Eastern Plaguelands", "Un'Goro Crater", "Silithus", "Winterspring", "Azshara", "Felwood" } },
    { name = "Dark Iron Deposit", item = 11370, skill = 230, note = "Also in Blackrock Depths and Molten Core.",
      zones = { "Searing Gorge", "Burning Steppes" } },
    { name = "Small Thorium Vein", item = 10620, skill = 245,
      zones = { "Un'Goro Crater", "Burning Steppes", "Winterspring", "Eastern Plaguelands", "The Hinterlands", "Blasted Lands", "Searing Gorge", "Silithus", "Western Plaguelands", "Tanaris", "Felwood" } },
    { name = "Rich Thorium Vein", item = 10620, skill = 275, note = "Also in Dire Maul.",
      zones = { "Winterspring", "Burning Steppes", "Eastern Plaguelands", "Un'Goro Crater", "Azshara", "Western Plaguelands" } },
    { name = "Heavy Thorium Vein", item = 248815, skill = 300, note = "New in Forever.",
      zones = { "Mount Hyjal" } },
  },
  -- side "A", "H" or "AH" (both). junior: starting-zone trainer, teaches
  -- Apprentice only; everyone else teaches every rank.
  gatherTrainers = {
    { name = "Makaru", side = "H", zone = "Orgrimmar", place = "Valley of Honor" },
    { name = "Brek Stonehoof", side = "H", zone = "Thunder Bluff" },
    { name = "Brom Killian", side = "H", zone = "Undercity", place = "War Quarter" },
    { name = "Krunn", side = "H", zone = "Durotar", place = "Razor Hill" },
    { name = "Johan Focht", side = "H", zone = "Silverpine Forest", place = "The Sepulcher" },
    { name = "Norzsh", side = "H", zone = "Durotar", place = "The Den", junior = true },
    { name = "Vartha Rockmane", side = "H", zone = "Mulgore", place = "Camp Narache", junior = true },
    { name = "Walter Mason", side = "H", zone = "Tirisfal Glades", place = "Deathknell", junior = true },
    { name = "Gelman Stonehand", side = "A", zone = "Stormwind City", place = "Dwarven District" },
    { name = "Geofram Bouldertoe", side = "A", zone = "Ironforge" },
    { name = "Yarr Hammerstone", side = "A", zone = "Dun Morogh", place = "Steelgrill's Depot" },
    { name = "Dank Drizzlecut", side = "A", zone = "Dun Morogh", place = "Gol'Bolar Quarry" },
    { name = "Brock Stoneseeker", side = "A", zone = "Loch Modan", place = "Thelsamar" },
    { name = "Kurdram Stonehammer", side = "A", zone = "Darkshore", place = "Auberdine" },
    { name = "Matt Johnson", side = "A", zone = "Duskwood", place = "Darkshire" },
    { name = "Kelsey Fargo", side = "A", zone = "Elwynn Forest", place = "Northshire", junior = true },
    { name = "Sally Swiftwrench", side = "A", zone = "Dun Morogh", place = "Coldridge Valley", junior = true },
    { name = "Fanorran Stilloak", side = "A", zone = "Teldrassil", place = "Aldrassil", junior = true },
    { name = "Pikkle", side = "AH", zone = "Tanaris", place = "Gadgetzan" },
    { name = "Grungle", side = "AH", zone = "Riverglades", place = "Powderfuse Port" },
    { name = "Halavuul Cragwind", side = "AH", zone = "Zephras Isle", place = "Valanaar" },
    { name = "Messana Crestwind", side = "AH", zone = "Zephras Isle", place = "Shen'dar Village" },
  },
})
