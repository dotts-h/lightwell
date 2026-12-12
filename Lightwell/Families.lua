local _, ns = ...

-- One row per spell family: every rank of one spell, drawn as at most one icon (docs/DESIGN-R4.md, Spell
-- families). No level appears here. ranks are lowest first, from the Wowhead Forever search pages through
-- tools/ranks.py (spec/families_spec.lua compares them with tools/ranks.txt). extra: IDs that only match a
-- cast. sets: a second rank list Forever gives under the same name (Exorcism). passive: read by features only.
local Families = {}
ns.Families = Families

Families.GROUPS = { "auras", "buffs", "heals", "utilities", "none" }
Families.STRIPS = { "strike", "guard" }

Families.LIST = {
  -- Auras: party auras, one at a time.
  { id = "devotion", name = "Devotion Aura", group = "auras", order = 10, self = true,
    ranks = { 465, 10290, 643, 10291, 1032, 10292, 10293 } },
  { id = "retribution", name = "Retribution Aura", group = "auras", order = 20, self = true,
    ranks = { 7294, 10298, 10299, 10300, 10301 } },
  { id = "concentration", name = "Concentration Aura", group = "auras", order = 30, self = true, ranks = { 19746 } },
  { id = "shadowResistance", name = "Shadow Resistance Aura", group = "auras", order = 40, self = true,
    ranks = { 19876, 19895, 19896 } },
  { id = "frostResistance", name = "Frost Resistance Aura", group = "auras", order = 50, self = true,
    ranks = { 19888, 19897, 19898 } },
  { id = "fireResistance", name = "Fire Resistance Aura", group = "auras", order = 60, self = true,
    ranks = { 19891, 19899, 19900 } },
  { id = "sanctity", name = "Sanctity Aura", group = "auras", order = 70, self = true, ranks = { 20218 },
    flag = "Uncategorized on Forever, no trainer" },

  -- Buffs: seals, Righteous Fury and the long Blessings, all cast on yourself.
  { id = "sealRighteousness", name = "Seal of Righteousness", group = "buffs", shelf = "seal", order = 10, self = true,
    ranks = { 20154, 20287, 20288, 20289, 20290, 20291, 20292, 20293 }, extra = { 21084 } },
  { id = "sealCrusader", name = "Seal of the Crusader", group = "buffs", shelf = "seal", order = 20, self = true,
    ranks = { 21082, 20162, 20305, 20306, 20307, 20308 } },
  { id = "sealFury", name = "Seal of Fury", group = "buffs", shelf = "seal", order = 30, self = true,
    ranks = { 1311649, 1311656, 20163, 20419, 20421, 20422, 20423 }, flag = "Forever's tank seal" },
  { id = "sealJustice", name = "Seal of Justice", group = "buffs", shelf = "seal", order = 40, self = true, ranks = { 20164 } },
  { id = "sealLight", name = "Seal of Light", group = "buffs", shelf = "seal", order = 50, self = true,
    ranks = { 20165, 20347, 20348, 20349 } },
  { id = "sealWisdom", name = "Seal of Wisdom", group = "buffs", shelf = "seal", order = 60, self = true,
    ranks = { 20166, 20356, 20357 } },
  { id = "sealCommand", name = "Seal of Command", group = "buffs", shelf = "seal", order = 70, self = true,
    ranks = { 20375, 20915, 20918, 20919, 20920 }, flag = "Retribution talent" },
  { id = "righteousFury", name = "Righteous Fury", group = "buffs", shelf = "blessing", order = 80, self = true,
    ranks = { 407627, 25780 }, flag = "Two Forever IDs, not ranks" },
  { id = "might", name = "Blessing of Might", group = "buffs", shelf = "blessing", order = 90, self = true,
    ranks = { 19740, 19834, 19835, 19836, 19837, 19838, 25291 } },
  { id = "wisdom", name = "Blessing of Wisdom", group = "buffs", shelf = "blessing", order = 100, self = true,
    ranks = { 19742, 19850, 19852, 19853, 19854, 25290 } },
  { id = "kings", name = "Blessing of Kings", group = "buffs", shelf = "blessing", order = 110, self = true, ranks = { 20217 } },
  { id = "light", name = "Blessing of Light", group = "buffs", shelf = "blessing", order = 120, self = true, ranks = { 26650 },
    flag = "Uncategorized on Forever, no trainer" },
  { id = "greaterMight", name = "Greater Blessing of Might", group = "buffs", variantOf = "might", ranks = { 25782, 25916 } },
  { id = "greaterWisdom", name = "Greater Blessing of Wisdom", group = "buffs", variantOf = "wisdom", ranks = { 25894, 25918 } },
  { id = "greaterKings", name = "Greater Blessing of Kings", group = "buffs", variantOf = "kings", ranks = { 25898 } },

  -- Heals: cast again and again on a friend.
  { id = "holyLight", name = "Holy Light", group = "heals", aim = "help", order = 10,
    ranks = { 635, 639, 647, 1026, 1042, 3472, 10328, 10329, 25292 } },
  { id = "flash", name = "Flash of Light", group = "heals", aim = "help", order = 20,
    ranks = { 19750, 19939, 19940, 19941, 19942, 19943 } },
  { id = "holyShock", name = "Holy Shock", group = "heals", aim = "help", order = 30,
    ranks = { 1311606, 20473, 20929, 20930 }, flag = "Holy talent" },
  { id = "divineFavor", name = "Divine Favor", group = "heals", order = 40, self = true, ranks = { 20216 } },
  { id = "vigil", name = "Light's Vigil", group = "heals", aim = "help", order = 50,
    ranks = { 1310911, 1311590, 1311595 }, flag = "Forever Holy talent" },
  { id = "oath", name = "Oath of Light", group = "heals", aim = "help", order = 60, ranks = { 1328548 },
    flag = "Forever Holy talent" },

  -- Utilities, Strike: aimed at an enemy, the strip under the feet.
  { id = "judgement", name = "Judgement", group = "utilities", strip = "strike", aim = "harm", order = 10, ranks = { 20271 } },
  { id = "swiftJudgement", name = "Swift Judgement", group = "utilities", strip = "strike", aim = "harm", order = 15,
    ranks = { 1310994 }, flag = "Forever talent" },
  { id = "holyStrike", name = "Holy Strike", group = "utilities", strip = "strike", aim = "harm", order = 20,
    ranks = { 679, 678, 1866, 680, 2495, 5569, 10332, 10333 } },
  { id = "consecration", name = "Consecration", group = "utilities", strip = "strike", order = 30,
    ranks = { 26573, 20116, 20922, 20923, 20924 } },
  { id = "holyShield", name = "Holy Shield", group = "utilities", strip = "strike", order = 40,
    ranks = { 20925, 20927, 20928, 1239570 }, flag = "20925 is the Classic rank 1" },
  { id = "exorcism", name = "Exorcism", group = "utilities", strip = "strike", aim = "harm", order = 50,
    ranks = { 879, 5614, 5615, 10312, 10313, 10314 }, sets = { nil, { 415068, 415069, 415070, 415071, 415072, 415073 } },
    flag = "Two rank sets on Forever" },
  { id = "hammerOfWrath", name = "Hammer of Wrath", group = "utilities", strip = "strike", aim = "harm", order = 60,
    ranks = { 24275, 24274, 24239 } },
  { id = "holyWrath", name = "Holy Wrath", group = "utilities", strip = "strike", order = 70, ranks = { 2812, 10318 } },
  { id = "repentance", name = "Repentance", group = "utilities", strip = "strike", aim = "harm", order = 75, ranks = { 20066 },
    flag = "Retribution talent" },
  { id = "hammer", name = "Hammer of Justice", group = "utilities", strip = "strike", aim = "harm", order = 80,
    ranks = { 853, 5588, 5589, 10308 } },
  { id = "turnUndead", name = "Turn Undead", group = "utilities", strip = "strike", aim = "harm", order = 90,
    ranks = { 2878, 5627, 10326 } },

  -- Utilities, Guard: aimed at a friend or yourself, right and outer.
  { id = "divineProtection", name = "Divine Protection", group = "utilities", strip = "guard", order = 110, self = true,
    forbearance = true, ranks = { 498, 5573 } },
  { id = "divineShield", name = "Divine Shield", group = "utilities", strip = "guard", order = 120, self = true,
    forbearance = true, ranks = { 642, 1020 } },
  { id = "bop", name = "Blessing of Protection", group = "utilities", strip = "guard", aim = "help", order = 130,
    forbearance = true, ranks = { 1022, 5599, 10278 } },
  { id = "layOnHands", name = "Lay on Hands", group = "utilities", strip = "guard", aim = "help", order = 140,
    forbearance = true, ranks = { 633, 2800, 10310 } },
  { id = "purify", name = "Purify", group = "utilities", strip = "guard", aim = "help", order = 150, ranks = { 1152 } },
  { id = "cleanse", name = "Cleanse", group = "utilities", strip = "guard", aim = "help", order = 150, replaces = "purify",
    ranks = { 4987 } },
  { id = "freedom", name = "Blessing of Freedom", group = "utilities", strip = "guard", aim = "help", order = 160,
    ranks = { 1044 } },
  { id = "sacrifice", name = "Blessing of Sacrifice", group = "utilities", strip = "guard", aim = "help", order = 170,
    ranks = { 6940, 20729 } },
  { id = "divineIntervention", name = "Divine Intervention", group = "utilities", strip = "guard", aim = "help", order = 180,
    ranks = { 19752 } },
  { id = "redemption", name = "Redemption", group = "utilities", strip = "guard", aim = "help", order = 190,
    ranks = { 7328, 10322, 10324, 20772, 20773 }, flag = "out of combat only" },

  -- No group: in the book, never an icon.
  { id = "senseUndead", name = "Sense Undead", group = "none", ranks = { 5502 }, why = "tracking toggle" },
  { id = "warhorse", name = "Summon Warhorse", group = "none", ranks = { 13819, 1279399 }, why = "mount" },
  { id = "charger", name = "Summon Charger", group = "none", ranks = { 23214 }, why = "mount" },
  { id = "infusion", name = "Infusion of Light", group = "none", passive = true, ranks = { 426065, 437063 }, why = "passive talent" },
  { id = "illumination", name = "Illumination", group = "none", passive = true, ranks = { 20210 }, why = "passive talent" },
  { id = "sanctified", name = "Sanctified Judgement", group = "none", passive = true, ranks = { 1311074 }, why = "passive talent" },
  { id = "reverence", name = "Reverence", group = "none", passive = true, ranks = { 1310899 }, why = "passive talent" },
}

-- byId: id -> row. byRank: spellID -> { id, rank, set } for every rank of every set; an extra ID has no rank.
Families.byId = {}
Families.byRank = {}

-- Every rank list of a row: ranks first, then each further set.
function Families.Sets(row)
  local sets = { row.ranks }
  for index, list in pairs(row.sets or {}) do
    sets[index] = list
  end
  return sets
end

local ALLOWED = {}
for _, name in ipairs(Families.GROUPS) do
  ALLOWED[name] = true
end

local orders = {}
for _, row in ipairs(Families.LIST) do
  assert(Families.byId[row.id] == nil, "Lightwell family listed twice: " .. row.id)
  assert(ALLOWED[row.group], "Lightwell family " .. row.id .. " has no allowed group")
  assert(row.group ~= "utilities" or row.strip == "strike" or row.strip == "guard", "Lightwell utility " .. row.id .. " has no strip")
  Families.byId[row.id] = row
  for set, list in pairs(Families.Sets(row)) do
    for rank, spellID in ipairs(list) do
      assert(Families.byRank[spellID] == nil, "Lightwell rank ID listed twice: " .. spellID)
      Families.byRank[spellID] = { id = row.id, rank = rank, set = set }
    end
  end
  for _, spellID in ipairs(row.extra or {}) do
    assert(Families.byRank[spellID] == nil, "Lightwell rank ID listed twice: " .. spellID)
    Families.byRank[spellID] = { id = row.id, extra = true }
  end
  if row.group ~= "none" and row.replaces == nil and row.variantOf == nil then
    local bucket = row.group .. "/" .. (row.strip or "")
    orders[bucket] = orders[bucket] or {}
    assert(orders[bucket][row.order] == nil, "Lightwell order used twice in " .. bucket .. ": " .. row.id)
    orders[bucket][row.order] = row.id
  end
end
for _, row in ipairs(Families.LIST) do
  assert(row.replaces == nil or Families.byId[row.replaces] ~= nil, "Lightwell " .. row.id .. " replaces an unknown family")
  assert(row.variantOf == nil or Families.byId[row.variantOf] ~= nil, "Lightwell " .. row.id .. " is a variant of an unknown family")
end

-- The planner's group of a row: "auras", "buffs", "heals", "strike", "guard", or nil for none and variants.
function Families.Group(row)
  if row.group == "none" or row.variantOf ~= nil then
    return nil
  end
  if row.group == "utilities" then
    return row.strip
  end
  return row.group
end

-- The ids of rows where field equals value, in table order.
function Families.Where(field, value)
  local ids = {}
  for _, row in ipairs(Families.LIST) do
    if row[field] == value then
      ids[#ids + 1] = row.id
    end
  end
  return ids
end

-- Unsorted spells found in the book get a row made at run time (key "u" .. spellID), so the painter and the
-- report treat them like any other family.
function Families.Runtime(entry)
  local row = Families.byId[entry.key]
  if row == nil then
    row = { id = entry.key, name = entry.name, group = "utilities", strip = entry.strip, aim = entry.aim,
      order = 1000 + entry.slot, ranks = { entry.spellID }, unsorted = true }
    Families.byId[entry.key] = row
  end
  return row
end
