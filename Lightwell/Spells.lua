local _, ns = ...
local Read = ns.Read

-- The spells, talents, auras and items Lightwell knows about. The name is the key the client is
-- asked first: C_Spell.GetSpellInfo(name) answers with the highest rank you know, so a rank this
-- table does not list still matches. The IDs are the fallback when the name lookup fails, and the
-- way localized names are found. Sources: "wh" = a wowhead.com/forever link in the saved Forever
-- guides (Dec 2026); "classic" = the Classic-era ID, not on those pages, to be confirmed in game.
local Spells = {}
ns.Spells = Spells

Spells.LIST = {
  { key = "holyLight", name = "Holy Light", ids = { 10329, 635 }, source = "wh 10329; classic 635" },
  { key = "flash", name = "Flash of Light", ids = { 19943, 19750 }, source = "wh 19943; classic 19750" },
  { key = "holyShock", name = "Holy Shock", ids = { 1311606, 20930, 20473 }, source = "wh 1311606, 20930; classic 20473" },
  { key = "vigil", name = "Light's Vigil", ids = { 1311595, 1310911 }, source = "wh" },
  { key = "oath", name = "Oath of Light", ids = { 1328548 }, source = "wh" },
  { key = "divineFavor", name = "Divine Favor", ids = { 20216 }, source = "wh" },
  { key = "layOnHands", name = "Lay on Hands", ids = { 10310, 633 }, source = "wh 10310; classic 633" },
  { key = "divineShield", name = "Divine Shield", ids = { 1020, 642 }, source = "wh" },
  { key = "divineProtection", name = "Divine Protection", ids = { 5573, 498 }, source = "wh 5573; classic 498" },
  { key = "bop", name = "Blessing of Protection", ids = { 10278, 5599, 1022 }, source = "wh 10278; classic 1022, 5599" },
  { key = "purify", name = "Purify", ids = { 1152 }, source = "classic" },
  { key = "cleanse", name = "Cleanse", ids = { 4987 }, source = "wh" },
  { key = "judgement", name = "Judgement", ids = { 20271 }, source = "wh" },
  { key = "swiftJudgement", name = "Swift Judgement", ids = { 1310994 }, source = "wh talent" },
  { key = "holyStrike", name = "Holy Strike", ids = { 10333, 10332, 5569, 2495, 680, 1866, 678, 679 }, source = "wh, 8 ranks" },
  { key = "hammer", name = "Hammer of Justice", ids = { 10308, 5589, 5588, 853 }, source = "wh, 4 ranks" },
  { key = "consecration", name = "Consecration", ids = { 20924, 20923, 20922, 20116, 26573 }, source = "wh, 5 ranks" },
  { key = "holyShield", name = "Holy Shield", ids = { 1239570, 20928, 20927, 20925 }, source = "wh, 4 ranks" },
  { key = "righteousFury", name = "Righteous Fury", ids = { 25780 }, source = "wh" },
  { key = "sealRighteousness", name = "Seal of Righteousness", ids = { 20293, 20292, 20291, 20290, 20289, 20288, 20287, 20154, 21084 },
    seal = true, source = "wh, 8 ranks and 21084" },
  { key = "sealCrusader", name = "Seal of the Crusader", ids = { 20308, 20307, 20306, 20305, 20162, 21082 }, seal = true,
    source = "wh, 6 ranks" },
  { key = "sealLight", name = "Seal of Light", ids = { 20349, 20348, 20347, 20165 }, seal = true, source = "wh, 4 ranks" },
  { key = "sealWisdom", name = "Seal of Wisdom", ids = { 20357, 20356, 20166 }, seal = true, source = "wh, 3 ranks" },
  { key = "sealFury", name = "Seal of Fury", ids = { 20423, 20422, 20421, 20419, 20163, 1311656, 1311649 }, seal = true,
    source = "wh, 7 ranks (Forever ranks at 10 and 18)" },
  { key = "sealJustice", name = "Seal of Justice", ids = { 20164 }, seal = true, source = "wh" },
  { key = "sealCommand", name = "Seal of Command", ids = { 20920, 20919, 20918, 20915, 20375 }, seal = true, source = "wh, 5 ranks" },
  { key = "might", name = "Blessing of Might", ids = { 25291, 19740 }, blessing = true, source = "wh 25291; classic 19740" },
  { key = "wisdom", name = "Blessing of Wisdom", ids = { 25290, 19742 }, blessing = true, source = "wh 25290; classic 19742" },
  { key = "kings", name = "Blessing of Kings", ids = { 20217 }, blessing = true, source = "wh" },
  { key = "sanctuary", name = "Blessing of Sanctuary", ids = { 20911 }, blessing = true, source = "classic" },
  { key = "greaterMight", name = "Greater Blessing of Might", ids = { 25916, 25782 }, blessing = true, source = "wh 25916" },
  { key = "greaterWisdom", name = "Greater Blessing of Wisdom", ids = { 25918, 25894 }, blessing = true, source = "wh 25918" },
  { key = "greaterKings", name = "Greater Blessing of Kings", ids = { 25898 }, blessing = true, source = "wh" },
  { key = "greaterSanctuary", name = "Greater Blessing of Sanctuary", ids = { 25899 }, blessing = true, source = "classic" },
  { key = "devotion", name = "Devotion Aura", ids = { 10293, 465 }, aura = true, source = "wh 10293; classic 465" },
  { key = "retribution", name = "Retribution Aura", ids = { 10301, 7294 }, aura = true, source = "wh 10301; classic 7294" },
  { key = "concentration", name = "Concentration Aura", ids = { 19746 }, aura = true, source = "wh" },
  { key = "shadowResistance", name = "Shadow Resistance Aura", ids = { 19896 }, aura = true, source = "wh" },
  { key = "frostResistance", name = "Frost Resistance Aura", ids = { 19898 }, aura = true, source = "wh" },
  { key = "fireResistance", name = "Fire Resistance Aura", ids = { 19900 }, aura = true, source = "wh" },
  { key = "sanctity", name = "Sanctity Aura", ids = { 20218 }, aura = true, source = "classic" },
  { key = "infusion", name = "Infusion of Light", ids = { 426065, 437063 }, talent = true, source = "wh" },
  { key = "illumination", name = "Illumination", ids = { 20210 }, talent = true, source = "wh" },
  { key = "sanctified", name = "Sanctified Judgement", ids = { 1311074 }, talent = true, source = "wh" },
  { key = "reverence", name = "Reverence", ids = { 1310899 }, talent = true, source = "wh" },
}

-- Auras read on units that are not spells you cast: the names are localized from these IDs.
Spells.AURAS = {
  forbearance = { name = "Forbearance", id = 25771, source = "classic" },
  judgementWisdom = { name = "Judgement of Wisdom", id = 20186, source = "classic" },
  judgementLight = { name = "Judgement of Light", id = 20185, source = "classic" },
  judgementCrusader = { name = "Judgement of the Crusader", id = 21183, source = "classic" },
  judgementJustice = { name = "Judgement of Justice", id = 20184, source = "classic" },
  flask = { name = "Distilled Wisdom", id = 17627, source = "classic" },
  magebloodPotion = { name = "Mana Regeneration", id = 24363, source = "classic" },
}

Spells.JUDGEMENTS = { "judgementWisdom", "judgementLight", "judgementCrusader", "judgementJustice" }

Spells.ITEMS = {
  manaPotion = { name = "Major Mana Potion", id = 13444, source = "wh" },
  demonicRune = { name = "Demonic Rune", id = 12662, source = "wh" },
  darkRune = { name = "Dark Rune", id = 20520, source = "wh" },
  flask = { name = "Flask of Distilled Wisdom", id = 13511, source = "wh" },
  magebloodPotion = { name = "Mageblood Potion", id = 20007, source = "classic" },
  magebloodElixir = { name = "Greater Mageblood Elixir", id = 250341, source = "wh" },
  brilliantOil = { name = "Brilliant Mana Oil", id = 20748, source = "classic" },
  lesserOil = { name = "Lesser Mana Oil", id = 20747, source = "wh" },
}

Spells.byKey = {}
for _, entry in ipairs(Spells.LIST) do
  Spells.byKey[entry.key] = entry
end

local function localName(name, id)
  local info = Read.SpellInfo(id)
  return info and info.name or name
end

-- The client's name for a spell key or aura key (localized when the client answers).
function Spells.Name(key)
  local entry = Spells.byKey[key]
  if entry ~= nil then
    return entry.localName or entry.name
  end
  local aura = Spells.AURAS[key]
  return aura.localName or aura.name
end

-- Fills localized names once the client is up (PLAYER_LOGIN).
function Spells.Localize()
  for _, entry in ipairs(Spells.LIST) do
    entry.localName = localName(entry.name, entry.ids[1])
  end
  for _, aura in pairs(Spells.AURAS) do
    aura.localName = localName(aura.name, aura.id)
  end
end

local function detectOne(entry, previous, ranks)
  local spell = { known = false, id = entry.ids[1] }
  local info = Read.SpellInfo(entry.localName or entry.name)
  local candidates = {}
  if info ~= nil then
    candidates[1] = info.spellID
  end
  for _, id in ipairs(entry.ids) do
    candidates[#candidates + 1] = id
  end
  local sawSecret = false
  for _, id in ipairs(candidates) do
    local known = Read.Known(id)
    if known == true then
      spell.known, spell.id = true, id
      break
    elseif known == nil then
      sawSecret = true
    end
  end
  local rank = ranks[entry.localName or entry.name] or ranks[entry.name]
  if rank ~= nil then
    spell.rank, spell.maxRank = rank.rank, rank.maxRank
    if rank.rank > 0 then
      spell.known = true
    end
  end
  if not spell.known and sawSecret then
    spell.known = nil
  end
  -- Sticky: a spell seen as known stays known until the client plainly says it is not.
  if spell.known == nil and previous ~= nil and previous.known == true then
    spell.known, spell.id = true, previous.id
  end
  if spell.known == nil then
    spell.secret = true
  end
  return spell
end

-- The detection snapshot: key -> { known = true | false | nil, id, rank, maxRank }.
function Spells.Detect(previous)
  previous = previous or {}
  local ranks, path = Read.TalentRanks()
  local snapshot = { talentPath = path }
  for _, entry in ipairs(Spells.LIST) do
    snapshot[entry.key] = detectOne(entry, previous[entry.key], ranks)
  end
  return snapshot
end

function Spells.Known(snapshot, key)
  local spell = snapshot[key]
  return spell ~= nil and spell.known == true
end

-- The keys of entries carrying flag ("seal", "blessing", "aura") that the snapshot knows.
function Spells.KnownWith(snapshot, flag)
  local keys = {}
  for _, entry in ipairs(Spells.LIST) do
    if entry[flag] and Spells.Known(snapshot, entry.key) then
      keys[#keys + 1] = entry.key
    end
  end
  return keys
end

function Spells.With(flag)
  local keys = {}
  for _, entry in ipairs(Spells.LIST) do
    if entry[flag] then
      keys[#keys + 1] = entry.key
    end
  end
  return keys
end
