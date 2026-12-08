-- Professions/Enchanting.lua: the Enchanting definition. Everything that is
-- special about Enchanting lives here; the modules only read these fields.
local _, NP = ...

NP:RegisterProfession({
  id = "enchanting",
  name = "Enchanting",
  skillSpellID = 7411, -- Enchanting (Apprentice): for the localized name later

  -- Market: AH gear can be disenchanted into materials. MarketData prices
  -- the "disenchant" kind from Goonberg Terminal's disenchant table.
  salvage = { kind = "disenchant", short = "DE", label = "Disenchant", spellID = 13262 },

  -- Customers (Phase 2): "Ench [recipe link]" in whisper, party, guild, say, yell.
  keywords = { "ench", "enchant" },
  -- Link types to accept for a recipe. To verify from a real link in game
  -- (Phase 2): enchant links on classic-era clients, spell links on modern ones.
  linkTypes = { "enchant", "spell" },
  -- The trade window's "will not be traded" slot holds the customer's item.
  tradeSlot = "notTraded",
})
