-- Professions/Enchanting.lua: the Enchanting definition. Everything that is
-- special about Enchanting lives here; the modules only read these fields.
local _, NP = ...

NP:RegisterProfession({
  id = "enchanting",
  name = "Enchanting",
  skillLineID = 333, -- C_TradeSkillUI profession ID (OpenTradeSkill, GetBaseProfessionInfo)
  icon = "Interface\\Icons\\Trade_Engraving", barColor = { 0.62, 0.36, 0.95 }, -- the window's icon and skill bar

  -- Market: AH gear can be disenchanted into materials. MarketData prices
  -- the "disenchant" kind from Goonberg Terminal's disenchant table.
  salvage = { kind = "disenchant", short = "DE", label = "Disenchant", spellID = 13262 },

  -- Customers: "Ench [recipe link]" in whisper, party, guild, say, yell.
  keywords = { "ench", "enchant" },
  -- Link types that carry a recipe's spell ID ("|Henchant:7418|h[...]|h").
  -- The text may start with "Enchanting: ", which is dropped.
  linkTypes = { "enchant", "spell" },
  -- An item link to a recipe item ("Formula: Enchant Bracer - Minor
  -- Health") is matched by name once the prefix is dropped.
  recipeItemPrefixes = { "Formula: " },
  -- Without a saved recipe list, only links whose name looks like an
  -- enchant are taken (spam guard).
  recipeNamePattern = "^Enchant ",
  -- Customer service on the trade window: the recipe is cast onto the
  -- customer's item in the "will not be traded" slot.
  service = { kind = "tradeSlot", slot = 7, verb = "Enchant" },

  -- Browser: "Enchant Bracer - Minor Health" -> slot "Bracer", stat "Minor
  -- Health". Recipes that don't match (rods, oils, wands) go under "Other".
  browse = { namePattern = "^Enchant (.-) %- (.+)$", groupLabel = "Slot", otherGroup = "Other" },

  -- Customers: "can you enchant this [item]?" offers the enchants for its
  -- slot. The item's equip slot -> the slot names above (browse groups).
  itemSlots = {
    INVTYPE_2HWEAPON = { "2H Weapon", "Weapon" },
    INVTYPE_WEAPON = { "Weapon" }, INVTYPE_WEAPONMAINHAND = { "Weapon" }, INVTYPE_WEAPONOFFHAND = { "Weapon" },
    INVTYPE_SHIELD = { "Shield" }, INVTYPE_CLOAK = { "Cloak" },
    INVTYPE_CHEST = { "Chest" }, INVTYPE_ROBE = { "Chest" },
    INVTYPE_WRIST = { "Bracer" }, INVTYPE_HAND = { "Gloves" }, INVTYPE_FEET = { "Boots" },
    INVTYPE_NECK = { "Necklace" }, INVTYPE_FINGER = { "Ring" },
    INVTYPE_HEAD = { "Head" }, INVTYPE_SHOULDER = { "Shoulder" }, INVTYPE_LEGS = { "Legs" },
  },
})
