local _, ns = ...
local Read = ns.Read
local Families = ns.Families

-- What the player knows, by family (Families.lua). A family is known when the spellbook walk (Book.lua) finds
-- it OR the per-family check does (Fable R4 B1): the check asks C_Spell.GetSpellInfo(name) first, which answers
-- with the highest rank you know, then every rank ID highest first, then, for a granted spell that reads not
-- known, FindSpellBookSlotForSpell with flyouts left out (HealKit BuffHelper.lua:238-240). Also the auras read
-- on other units and the consumable items.
local Spells = {}
ns.Spells = Spells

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

-- The cast-match set: every rank ID of every family -> { key, rank }. Unlisted IDs the walk matched by name join
-- it for the session (docs/DESIGN-R4.md, walk step 7).
Spells.byID = {}
for spellID, rank in pairs(Families.byRank) do
  Spells.byID[spellID] = { key = rank.id, rank = rank.rank }
end

-- The client's name for each family -> family id, filled by Localize (Fable R4B W9).
Spells.byName = {}
for _, row in ipairs(Families.LIST) do
  Spells.byName[row.name] = row.id
end

-- Every ID the per-family check tries, highest rank first, each set, then the match-only extras.
local function candidateIDs(row)
  local ids = {}
  for _, list in pairs(Families.Sets(row)) do
    for index = #list, 1, -1 do
      ids[#ids + 1] = list[index]
    end
  end
  for _, id in ipairs(row.extra or {}) do
    ids[#ids + 1] = id
  end
  return ids
end

-- The highest listed rank ID of a family (its art and cooldown before anything is known).
function Spells.TopID(key)
  local row = Families.byId[key]
  return row.ranks[#row.ranks]
end

-- The client's name for a family or aura key (localized when the client answers).
function Spells.Name(key)
  local row = Families.byId[key]
  if row ~= nil then
    return row.localName or row.name
  end
  local aura = Spells.AURAS[key]
  return aura.localName or aura.name
end

-- Fills localized names once the client is up (PLAYER_LOGIN): C_Spell's name for the lowest rank.
function Spells.Localize()
  for _, row in ipairs(Families.LIST) do
    local info = Read.SpellInfo(row.ranks[1])
    row.localName = info and info.name or row.name
    Spells.byName[row.localName] = row.id
  end
  for _, aura in pairs(Spells.AURAS) do
    local info = Read.SpellInfo(aura.id)
    aura.localName = info and info.name or aura.name
  end
end

local function detectOne(row, previous, ranks)
  local spell = { known = false, id = Spells.TopID(row.id) }
  local info = Read.SpellInfo(row.localName or row.name)
  local candidates = {}
  if info ~= nil then
    candidates[1] = info.spellID
  end
  for _, id in ipairs(candidateIDs(row)) do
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
  if not spell.known and not sawSecret and info ~= nil and Read.BookSlot(info.spellID) then
    spell.known, spell.id = true, info.spellID
  end
  local rank = ranks[row.localName or row.name] or ranks[row.name]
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
  spell.via = spell.known == true and "check" or nil
  return spell
end

-- The walk and the check together. The walk's ID wins when it found the family; the walk alone never removes a
-- family: one leaves only when the walk was plain and non-empty and the check also says no. A walk of 0 items
-- (spell data not loaded yet) removes nothing.
-- A walk that could not be read keeps what earlier walks found (Fable R4B M1 W2); talent ranks stay the talent
-- tree's, never the book position (W4).
local function merge(row, spell, found, book, previous)
  if found ~= nil then
    spell.via = spell.via == "check" and "both" or "book"
    spell.known, spell.secret = true, nil
    if found.spellID ~= nil then
      spell.id = found.spellID
    end
    if spell.maxRank == nil and not row.passive then
      spell.rank = found.rank
    end
    spell.rankText = found.rankText
    return spell
  end
  local keep = previous ~= nil and previous.known == true and spell.known ~= true
    and (book.status == "empty" or (book.status == "unreadable" and (previous.via == "book" or previous.via == "both")))
  if keep then
    spell.known, spell.secret, spell.id, spell.via = true, nil, previous.id, previous.via
    spell.rank, spell.rankText = previous.rank, previous.rankText
  end
  return spell
end

-- The detection snapshot: key -> { known = true | false | nil, id, rank, rankText, via }, plus book (the last
-- walk) and unsorted (the walk's spells in no family, each with a runtime family row).
function Spells.Detect(previous, book)
  previous = previous or {}
  book = book or { status = "unreadable", found = {}, unlisted = {}, unsorted = {}, probe = {} }
  local ranks, path = Read.TalentRanks()
  local snapshot = { talentPath = path, book = book }
  for _, row in ipairs(Families.LIST) do
    snapshot[row.id] = merge(row, detectOne(row, previous[row.id], ranks), book.found[row.id], book, previous[row.id])
  end
  for _, entry in ipairs(book.unlisted) do
    Spells.byID[entry.spellID] = Spells.byID[entry.spellID] or { key = entry.id }
  end
  local unsorted = book.unsorted
  if book.status ~= "plain" and previous.unsorted ~= nil then
    unsorted = previous.unsorted
  end
  snapshot.unsorted = unsorted
  for _, entry in ipairs(unsorted) do
    Families.Runtime(entry)
    snapshot[entry.key] = { known = true, id = entry.spellID, via = "book" }
  end
  return snapshot
end

function Spells.Known(snapshot, key)
  local spell = snapshot[key]
  return spell ~= nil and spell.known == true
end

-- The ids of the list the snapshot knows, in list order.
function Spells.KnownOf(snapshot, ids)
  local known = {}
  for _, key in ipairs(ids) do
    if Spells.Known(snapshot, key) then
      known[#known + 1] = key
    end
  end
  return known
end
