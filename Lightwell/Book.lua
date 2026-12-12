local _, ns = ...
local Read = ns.Read
local Families = ns.Families

-- The spellbook walk (docs/DESIGN-R4.md, The spellbook walk), the way HealKit's cooldown catalogue and
-- Huntledge's scanBook read the book on this client. A pure read, run on the refresh events, never per frame.
-- Every client call is in pcall: a missing or throwing skill-line call makes the walk "unreadable", and then
-- only the per-family check decides what is known.
local Book = {}
ns.Book = Book

local SPELL, FUTURE, FLYOUT = 1, 2, 4

local function fn(value)
  return type(value) == "function" and value or nil
end

-- Whether each spellbook call the walk and its probes use exists on this client.
function Book.Api()
  local book = type(C_SpellBook) == "table" and C_SpellBook or {}
  return {
    GetNumSpellBookSkillLines = fn(book.GetNumSpellBookSkillLines) ~= nil,
    GetSpellBookSkillLineInfo = fn(book.GetSpellBookSkillLineInfo) ~= nil,
    GetSpellBookItemInfo = fn(book.GetSpellBookItemInfo) ~= nil,
    IsSpellBookItemLowRank = fn(book.IsSpellBookItemLowRank) ~= nil,
    FindSpellBookSlotForSpell = fn(book.FindSpellBookSlotForSpell) ~= nil,
    GetNumSpellTabs = fn(rawget(_G, "GetNumSpellTabs")) ~= nil,
    GetSpellTabInfo = fn(rawget(_G, "GetSpellTabInfo")) ~= nil,
    GetSpellBookItemInfoGlobal = fn(rawget(_G, "GetSpellBookItemInfo")) ~= nil,
  }
end

local function enums()
  local enum = type(Enum) == "table" and Enum or {}
  local bank = type(enum.SpellBookSpellBank) == "table" and enum.SpellBookSpellBank.Player or 0
  local kinds = type(enum.SpellBookItemType) == "table" and enum.SpellBookItemType or {}
  return bank, kinds.Spell or SPELL, kinds.FutureSpell or FUTURE, kinds.Flyout or FLYOUT
end

local function call(f, ...)
  local ok, value = pcall(f, ...)
  if not ok then
    return nil, "error"
  end
  if Read.IsSecret(value) then
    return nil, "secret"
  end
  return value, "plain"
end

-- "Rank 3" -> 3.
function Book.RankOf(text)
  text = Read.Plain(text, "string")
  return text and tonumber(text:match("(%d+)")) or nil
end

local function unreadable(probe, why)
  probe.via = "rank IDs"
  probe.why = why
  return { status = "unreadable", found = {}, unlisted = {}, unsorted = {}, probe = probe }
end

-- How a book item outranks the one kept so far: a listed rank by its place in its list, then an extra ID, then
-- an ID in no list (which wins only when no listed rank of the family is in the book).
local function weight(candidate)
  if candidate.listed then
    return 1000 + candidate.position
  end
  return candidate.extra and 0 or 1
end

local function helpfulness(spellID)
  local spell = type(C_Spell) == "table" and C_Spell or {}
  local helpful = fn(spell.IsSpellHelpful) and call(spell.IsSpellHelpful, spellID)
  local harmful = fn(spell.IsSpellHarmful) and call(spell.IsSpellHarmful, spellID)
  if harmful == true and helpful ~= true then
    return "strike", "harm"
  end
  return "guard", helpful == true and "help" or nil
end

-- A lower rank shown with the game's "show all spell ranks" option, or a secret answer. Without the call, or when
-- it throws, the item is kept and the walk picks the highest rank by its place in the family's list (Fable R4B
-- M1 W3: an erroring call must not skip every spell).
local function lowRank(book, slot, bank, probe)
  if fn(book.IsSpellBookItemLowRank) == nil then
    return false
  end
  local low, status = call(book.IsSpellBookItemLowRank, slot, bank)
  if status == "error" then
    probe.lowErrors = probe.lowErrors + 1
    return false
  end
  return status == "secret" or low == true
end

-- names: the client's name for each family -> family id (Spells.Localize builds it).
function Book.Read(names)
  names = names or {}
  local probe = { lines = {}, read = 0, classItems = 0, lowSkipped = 0, lowErrors = 0, futureSkipped = 0, flyoutSkipped = 0,
    passiveSkipped = 0, secretItems = 0, flyouts = {}, via = "skill lines" }
  local api = Book.Api()
  probe.api = api
  if not (api.GetNumSpellBookSkillLines and api.GetSpellBookSkillLineInfo and api.GetSpellBookItemInfo) then
    return unreadable(probe, "missing")
  end
  local book = C_SpellBook
  local count, status = call(book.GetNumSpellBookSkillLines)
  if status ~= "plain" or type(count) ~= "number" then
    return unreadable(probe, status)
  end
  local bank, spellType, futureType, flyoutType = enums()
  local found, unlisted, unsortedByName, order = {}, {}, {}, {}
  for line = 1, count do
    local info, lineStatus = call(book.GetSpellBookSkillLineInfo, line)
    if lineStatus == "error" then
      return unreadable(probe, "error")
    end
    if type(info) == "table" and Read.Plain(info.shouldHide, "boolean") ~= true then
      local offset = Read.Plain(info.itemIndexOffset, "number")
      local items = Read.Plain(info.numSpellBookItems, "number")
      if offset == nil or items == nil then
        return unreadable(probe, "secret")
      end
      probe.lines[#probe.lines + 1] = { name = Read.Plain(info.name, "string") or "?", count = items }
      for slot = offset + 1, offset + items do
        local item, itemStatus = call(book.GetSpellBookItemInfo, slot, bank)
        if itemStatus == "error" then
          return unreadable(probe, "error")
        end
        if type(item) ~= "table" then
          probe.secretItems = probe.secretItems + 1
        else
          probe.read = probe.read + 1
          if line > 1 then
            probe.classItems = probe.classItems + 1
          end
          local kind = Read.Plain(item.itemType, "number")
          local spellID = Read.Plain(item.spellID, "number")
          local name = Read.Plain(item.name, "string")
          if Read.Plain(item.isPassive, "boolean") == true then
            probe.passiveSkipped = probe.passiveSkipped + 1
          elseif kind ~= nil and kind ~= spellType then
            if kind == flyoutType then
              probe.flyoutSkipped = probe.flyoutSkipped + 1
              probe.flyouts[#probe.flyouts + 1] = { name = name, id = Read.Plain(item.actionID, "number") }
            elseif kind == futureType then
              probe.futureSkipped = probe.futureSkipped + 1
            end
          elseif lowRank(book, slot, bank, probe) then
            probe.lowSkipped = probe.lowSkipped + 1
          elseif spellID == nil and name == nil then
            probe.secretItems = probe.secretItems + 1
          else
            local rank = spellID and Families.byRank[spellID]
            local id = rank and rank.id or (name and names[name])
            if id ~= nil then
              local candidate = { spellID = spellID, slot = slot, rankText = Read.Plain(item.subName, "string"),
                listed = rank ~= nil and not rank.extra, extra = rank ~= nil and rank.extra, position = rank and rank.rank or 0,
                set = rank and rank.set }
              candidate.rank = candidate.listed and rank.rank or Book.RankOf(candidate.rankText)
              if rank == nil and spellID ~= nil then
                unlisted[#unlisted + 1] = { id = id, spellID = spellID }
              end
              local kept = found[id]
              if kept == nil or weight(candidate) >= weight(kept) then
                found[id] = candidate
              end
            elseif line > 1 and name ~= nil and spellID ~= nil then
              if unsortedByName[name] == nil then
                order[#order + 1] = name
              end
              unsortedByName[name] = { name = name, spellID = spellID, slot = slot }
            end
          end
        end
      end
    end
  end
  local unsorted = {}
  for _, name in ipairs(order) do
    local entry = unsortedByName[name]
    entry.key = "u" .. entry.spellID
    entry.strip, entry.aim = helpfulness(entry.spellID)
    unsorted[#unsorted + 1] = entry
  end
  local exorcism = found.exorcism
  probe.exorcismSet = exorcism and (exorcism.set == 2 and "415068-415073" or "879-10314") or "none"
  -- Only a class line with items counts as a read book: General alone is a half-loaded book (Fable R4B M1 W2).
  return { status = probe.classItems > 0 and "plain" or "empty", found = found, unlisted = unlisted, unsorted = unsorted,
    probe = probe }
end
