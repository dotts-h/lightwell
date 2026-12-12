local _, ns = ...

-- The API boundary. Every WoW query Lightwell makes goes through here. Forever can answer any of
-- them with a secret value, a missing API or an error; each read turns that into a plain value or
-- nil, and the aura reads into a status ("plain", "none" or "secret"), so no feature ever compares
-- a secret or mistakes an unreadable aura for a missing one.
local Read = {}
ns.Read = Read

-- How each kind of read answered this session, for the report: paths[kind][status] = count.
Read.paths = {}

local function note(kind, status)
  local bucket = Read.paths[kind]
  if bucket == nil then
    bucket = {}
    Read.paths[kind] = bucket
  end
  bucket[status] = (bucket[status] or 0) + 1
end

local function isSecret(value)
  if issecretvalue == nil then
    return false
  end
  local ok, answer = pcall(issecretvalue, value)
  return not ok or answer == true
end
Read.IsSecret = isSecret

local function plain(value, kind)
  if isSecret(value) or type(value) ~= kind then
    return nil
  end
  return value
end
Read.Plain = plain

-- value when it is a function the client provides, else nil.
local function api(value)
  return type(value) == "function" and value or nil
end

-- fn's first result when it is plain and of kind; else nil and why ("missing", "error" or "secret").
local function call(kind, fn, ...)
  if fn == nil then
    return nil, "missing"
  end
  local ok, value = pcall(fn, ...)
  if not ok then
    return nil, "error"
  end
  if isSecret(value) then
    return nil, "secret"
  end
  if type(value) ~= kind then
    return nil, "none"
  end
  return value, "plain"
end

function Read.Class()
  if UnitClass == nil then
    return nil
  end
  local ok, _, token = pcall(UnitClass, "player")
  if not ok then
    return nil
  end
  return plain(token, "string")
end

function Read.InCombat()
  local fn = InCombatLockdown
  if fn == nil then
    return false
  end
  local ok, value = pcall(fn)
  if not ok or isSecret(value) or type(value) ~= "boolean" then
    return nil
  end
  return value
end

function Read.AddOnLoaded(name)
  local value = call("boolean", api(C_AddOns and C_AddOns.IsAddOnLoaded), name)
  return value == true
end

-- { name, spellID, iconID } for a spell name or ID, or nil.
function Read.SpellInfo(spell)
  local info = call("table", api(C_Spell and C_Spell.GetSpellInfo), spell)
  if info == nil then
    return nil
  end
  local spellID = plain(info.spellID, "number")
  local name = plain(info.name, "string")
  if spellID == nil or name == nil then
    return nil
  end
  return { name = name, spellID = spellID, iconID = plain(info.iconID, "number") }
end

function Read.SpellTexture(spellID)
  local texture = call("number", api(C_Spell and C_Spell.GetSpellTexture), spellID)
  return texture
end

-- true, false, or nil when the client keeps the answer secret.
function Read.Known(spellID)
  local fn = api(C_SpellBook and C_SpellBook.IsSpellKnown) or IsPlayerSpell
  local value, status = call("boolean", fn, spellID)
  if status == "secret" or status == "error" or status == "missing" then
    return nil
  end
  return value == true
end

-- Whether a spell has a plain spellbook slot, flyouts left out: a granted spell can read not known and still
-- be in the book (HealKit BuffHelper.lua:233-240; the Blessings flyout lists every blessing, learned or not).
function Read.BookSlot(spellID)
  local fn = api(C_SpellBook and C_SpellBook.FindSpellBookSlotForSpell)
  if fn == nil then
    return false
  end
  local ok, slot = pcall(fn, spellID, false, false, false)
  return ok and not isSecret(slot) and type(slot) == "number"
end

-- Whether auras are readable, and who said so: "client" (C_Secrets.ShouldAurasBeSecret answered plainly) or
-- "combat" (no answer, so out of combat only, as Huntledge's Read.aurasOpen). While they are not, Forever
-- answers a lookup by name with nil for an aura that is up and raises on an indexed read.
function Read.AurasOpen()
  local secrets = C_Secrets
  local fn = type(secrets) == "table" and api(secrets.ShouldAurasBeSecret) or nil
  if fn ~= nil then
    local ok, hidden = pcall(fn)
    if ok and not isSecret(hidden) and type(hidden) == "boolean" then
      return not hidden, "client"
    end
  end
  return Read.InCombat() == false, "combat"
end

-- "plain" and the aura, "none", or "secret" (also for a missing API, an error, or a nil while auras are hidden:
-- the 06754ec in-combat bug read that nil as "none" and greyed every buff icon).
function Read.Aura(unit, name, filter)
  local aura, status = call("table", api(C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName), unit, name, filter)
  if status == "none" and not Read.AurasOpen() then
    status = "hidden"
  end
  note("aura", status == "none" and "plain" or status)
  if status == "plain" then
    return "plain", aura
  end
  if status == "none" then
    return "none"
  end
  return "secret"
end

-- One aura on unit by its instance ID, when the client hands a plain table; else nil.
function Read.AuraByInstance(unit, instance)
  return (call("table", api(C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID), unit, instance))
end

-- Every aura on unit by index, as the client hands them: the plain tables, and "plain" or "secret" (some entry,
-- or the read, was secret or failed). Stops at the first plain nil.
function Read.Auras(unit, filter)
  local fn = api(C_UnitAuras and C_UnitAuras.GetAuraDataByIndex)
  if fn == nil then
    note("auraScan", "missing")
    return {}, "secret"
  end
  local list, hidden = {}, false
  for index = 1, 40 do
    local ok, aura = pcall(fn, unit, index, filter)
    if not ok then
      hidden = true
      break
    end
    if isSecret(aura) then
      hidden = true
    elseif type(aura) == "table" then
      list[#list + 1] = aura
    else
      break
    end
  end
  note("auraScan", hidden and "secret" or "plain")
  return list, hidden and "secret" or "plain"
end

-- The first harmful aura the player can dispel on unit ("HARMFUL|RAID"), as Read.Aura answers.
function Read.Dispellable(unit)
  local open, how = Read.AurasOpen()
  if not open and how == "client" then
    note("dispel", "hidden")
    return "secret"
  end
  local aura, status = call("table", api(C_UnitAuras and C_UnitAuras.GetAuraDataByIndex), unit, 1, "HARMFUL|RAID")
  note("dispel", status == "none" and "plain" or status)
  if status == "plain" then
    return "plain", aura
  end
  if status == "none" then
    return "none"
  end
  return "secret"
end

-- Seconds left on a plain aura, math.huge when it never ends, nil when secret.
function Read.AuraLeft(aura, now)
  local expires = plain(aura.expirationTime, "number")
  if expires == nil then
    return nil
  end
  if expires == 0 then
    return math.huge
  end
  return math.max(0, expires - now)
end

-- The aura's duration object for a Cooldown widget, or nil. It may hold secrets; only widgets read it.
function Read.AuraDuration(unit, aura)
  local fn = api(C_UnitAuras and C_UnitAuras.GetAuraDuration)
  if fn == nil or isSecret(aura.auraInstanceID) then
    return nil
  end
  local ok, duration = pcall(fn, unit, aura.auraInstanceID)
  return ok and duration or nil
end

-- { start, duration } of a spell's cooldown when plain, else nil and the status. A GCD reads as ready.
function Read.Cooldown(spellID)
  local info, status = call("table", api(C_Spell and C_Spell.GetSpellCooldown), spellID)
  if info == nil then
    note("cooldown", status)
    return nil, status
  end
  local start, duration = plain(info.startTime, "number"), plain(info.duration, "number")
  local onGCD = info.isOnGCD
  if start == nil or duration == nil or isSecret(onGCD) then
    note("cooldown", "secret")
    return nil, "secret"
  end
  note("cooldown", "plain")
  if onGCD == true then
    return { start = 0, duration = 0 }, "plain"
  end
  return { start = start, duration = duration }, "plain"
end

-- The spell's cooldown duration object for a Cooldown widget, or nil.
function Read.CooldownObject(spellID)
  local fn = api(C_Spell and C_Spell.GetSpellCooldownDuration)
  if fn == nil then
    return nil
  end
  local ok, duration = pcall(fn, spellID)
  return ok and duration or nil
end

-- True only when the client plainly says the spell's cooldown is the global cooldown.
function Read.OnGCD(spellID)
  local info = call("table", api(C_Spell and C_Spell.GetSpellCooldown), spellID)
  return info ~= nil and not isSecret(info.isOnGCD) and info.isOnGCD == true
end

-- Moonwell's Range.Read: C_Spell.IsSpellInRange first, the global 1/0 form second. Returns the answer and
-- "plain" (true or false), "secret" (the answer is a secret only a widget may read), or "none".
function Read.InRange(spellID, name, unit)
  local secret
  local fn = api(C_Spell and C_Spell.IsSpellInRange)
  if fn ~= nil then
    local ok, answer = pcall(fn, spellID, unit)
    if ok and isSecret(answer) then
      secret = answer
    elseif ok and type(answer) == "boolean" then
      note("range", "plain")
      return answer, "plain"
    end
  end
  fn = api(IsSpellInRange)
  if fn ~= nil then
    local ok, answer = pcall(fn, name, unit)
    if ok and not isSecret(answer) and (answer == 1 or answer == 0) then
      note("range", "plain")
      return answer == 1, "plain"
    end
  end
  if secret ~= nil then
    note("range", "secret")
    return secret, "secret"
  end
  note("range", "none")
  return nil, "none"
end

-- "ok", "noMana", "no", or nil when the answer is secret or missing. Both returns must be plain.
function Read.Usable(spellID)
  local fn = api(C_Spell and C_Spell.IsSpellUsable)
  if fn == nil then
    note("usable", "missing")
    return nil
  end
  local ok, usable, noMana = pcall(fn, spellID)
  if not ok or isSecret(usable) or isSecret(noMana) or type(usable) ~= "boolean" then
    note("usable", "secret")
    return nil
  end
  note("usable", "plain")
  if noMana == true then
    return "noMana"
  end
  return usable and "ok" or "no"
end

-- Points spent in { Holy, Protection, Retribution }, read as Moonwell's Mode.lua reads the Priest's: the
-- class tree's three display groups in tab order. Returns the points, or nil and why ("missing", "secret",
-- "unusable"). Zero points spent is a plain answer.
function Read.TreePoints()
  local traits, talents = C_Traits, C_ClassTalents
  if type(talents) ~= "table" or api(talents.GetActiveConfigID) == nil or type(traits) ~= "table"
    or api(traits.GetConfigInfo) == nil or api(traits.GetGroupDisplayInfoByTreeID) == nil
    or api(traits.GetGroupCurrencyInfo) == nil then
    return nil, "missing"
  end
  local function need(value, kind)
    if isSecret(value) then
      error("secret", 0)
    end
    if type(value) ~= kind then
      error("unusable", 0)
    end
    return value
  end
  local ok, result = pcall(function()
    local configID = need(talents.GetActiveConfigID(), "number")
    local config = need(traits.GetConfigInfo(configID), "table")
    local treeID = need(need(config.treeIDs, "table")[1], "number")
    local groups = need(traits.GetGroupDisplayInfoByTreeID(treeID), "table")
    if #groups ~= 3 then
      error("unusable", 0)
    end
    local groupIDs = {}
    for index = 1, 3 do
      groupIDs[index] = need(need(groups[index], "table").groupID, "number")
    end
    local spentBy = {}
    for _, info in ipairs(need(traits.GetGroupCurrencyInfo(configID, groupIDs), "table")) do
      local currency = need(need(need(info, "table").currencyInfos, "table")[1], "table")
      spentBy[need(info.traitNodeGroupID, "number")] = need(currency.spent, "number")
    end
    local points = {}
    for index = 1, 3 do
      points[index] = spentBy[groupIDs[index]] or 0
    end
    return points
  end)
  if ok then
    return result
  end
  return nil, result == "secret" and "secret" or "unusable"
end

-- An item's icon file ID, or nil.
function Read.ItemIcon(itemID)
  return (call("number", api(C_Item and C_Item.GetItemIconByID), itemID))
end

-- The spell's base cooldown in seconds, or nil.
function Read.BaseCooldown(spellID)
  local ms = call("number", GetSpellBaseCooldown, spellID)
  if ms == nil or ms <= 0 then
    return nil
  end
  return ms / 1000
end

-- The mana cost of a spell when plain, else nil.
function Read.ManaCost(spellID)
  local costs = call("table", api(C_Spell and C_Spell.GetSpellPowerCost), spellID)
  if costs == nil then
    return nil
  end
  for _, cost in ipairs(costs) do
    if not isSecret(cost) and type(cost) == "table" and plain(cost.type, "number") == 0 then
      return plain(cost.cost, "number")
    end
  end
  return nil
end

-- Current and max mana, and the path that answered ("power", "percent"), or nil.
function Read.Mana()
  local max = call("number", UnitPowerMax, "player", 0)
  local value = call("number", UnitPower, "player", 0)
  if value ~= nil and max ~= nil and max > 0 then
    note("mana", "power")
    return value, max, "power"
  end
  local percent = call("number", UnitPowerPercent, "player", 0, false, CurveConstants and CurveConstants.ScaleTo100)
  if percent ~= nil and max ~= nil and max > 0 then
    note("mana", "percent")
    return max * percent / 100, max, "percent"
  end
  note("mana", "secret")
  return nil, max, nil
end

-- Base (not casting) and casting mana regen per second, each plain or nil.
function Read.ManaRegen()
  if GetManaRegen == nil then
    return nil, nil
  end
  local ok, base, casting = pcall(GetManaRegen)
  if not ok then
    return nil, nil
  end
  return plain(base, "number"), plain(casting, "number")
end

function Read.SpellCrit()
  return (call("number", GetSpellCritChance, 2))
end

function Read.UnitName(unit)
  return (call("string", UnitName, unit))
end

function Read.UnitExists(unit)
  return call("boolean", UnitExists, unit) == true
end

function Read.CanAssist(unit)
  return call("boolean", UnitCanAssist, "player", unit) == true
end

function Read.CanAttack(unit)
  return call("boolean", UnitCanAttack, "player", unit) == true
end

-- Whether the client holds the unit's auras: true, false (out of range), or nil when secret.
-- true only for a plainly dead or ghost unit.
function Read.Dead(unit)
  return call("boolean", api(UnitIsDeadOrGhost), unit) == true
end

function Read.Visible(unit)
  return (call("boolean", UnitIsVisible, unit))
end

-- A group member worth checking: connected, alive and in sight. A secret answer counts as no.
function Read.Eligible(unit)
  local connected = call("boolean", UnitIsConnected, unit)
  local dead = call("boolean", UnitIsDeadOrGhost, unit)
  return connected == true and dead == false and Read.Visible(unit) == true
end

function Read.Role(unit)
  return (call("string", UnitGroupRolesAssigned, unit))
end

function Read.MainTank(unit)
  return call("boolean", GetPartyAssignment, "MAINTANK", unit) == true
end

function Read.IsUnit(a, b)
  return call("boolean", UnitIsUnit, a, b) == true
end

function Read.InRaid()
  return call("boolean", IsInRaid) == true
end

function Read.InGroup()
  return call("boolean", IsInGroup) == true
end

function Read.GroupSize()
  return call("number", GetNumGroupMembers) or 0
end

-- The instance type ("party", "raid", ...) when inside one, else nil.
function Read.Instance()
  if IsInInstance == nil then
    return nil
  end
  local ok, inside, kind = pcall(IsInInstance)
  if not ok or plain(inside, "boolean") ~= true then
    return nil
  end
  return plain(kind, "string")
end

function Read.ItemCount(itemID)
  return call("number", api(C_Item and C_Item.GetItemCount), itemID) or 0
end

-- The name of an item's use spell (the buff a flask or elixir gives), or nil.
function Read.ItemSpell(itemID)
  return (call("string", api(C_Item and C_Item.GetItemSpell), itemID))
end

-- Seconds left on an item's cooldown (0 when ready), or nil.
function Read.ItemCooldown(itemID, now)
  local fn = api(C_Container and C_Container.GetItemCooldown)
  if fn == nil then
    return nil
  end
  local ok, start, duration = pcall(fn, itemID)
  start, duration = ok and plain(start, "number"), ok and plain(duration, "number")
  if not start or not duration then
    return nil
  end
  if duration <= 1.5 then
    return 0
  end
  return math.max(0, start + duration - now)
end

-- true when the main hand has a temporary enchant (an oil or a stone), false, or nil.
function Read.MainHandEnchant()
  if GetWeaponEnchantInfo == nil then
    return nil
  end
  local ok, has = pcall(GetWeaponEnchantInfo)
  if not ok then
    return nil
  end
  local value = plain(has, "boolean")
  return value
end

-- The first non-zero percent in a spell's tooltip text after one of the words, or nil (no tooltip, a
-- secret line, a 0 % placeholder, or no match). A 0 % is a placeholder, never a value.
function Read.TooltipPercent(spellID, words)
  local tip = call("table", api(C_TooltipInfo and C_TooltipInfo.GetSpellByID), spellID)
  if tip == nil or isSecret(tip.lines) or type(tip.lines) ~= "table" then
    return nil
  end
  for _, line in ipairs(tip.lines) do
    local text = not isSecret(line) and type(line) == "table" and plain(line.leftText, "string")
    if text then
      local lower = text:lower()
      for _, word in ipairs(words) do
        local at = lower:find(word, 1, true)
        if at ~= nil then
          local percent = tonumber(lower:sub(at):match("(%d+%.?%d*)%%"))
          if percent ~= nil and percent > 0 then
            return percent
          end
        end
      end
    end
  end
  return nil
end

-- Talent ranks by spell name, read from the active talent config, and the path ("traits" or why not).
function Read.TalentRanks()
  local ranks = {}
  if api(C_ClassTalents and C_ClassTalents.GetActiveConfigID) == nil or api(C_Traits and C_Traits.GetConfigInfo) == nil
    or api(C_Traits and C_Traits.GetTreeNodes) == nil or api(C_Traits and C_Traits.GetNodeInfo) == nil
    or api(C_Traits and C_Traits.GetEntryInfo) == nil or api(C_Traits and C_Traits.GetDefinitionInfo) == nil then
    return ranks, "missing"
  end
  local ok, err = pcall(function()
    local config = call("number", C_ClassTalents.GetActiveConfigID)
    local info = config and call("table", C_Traits.GetConfigInfo, config)
    local trees = info and plain(info.treeIDs, "table")
    if trees == nil then
      error("no config")
    end
    for _, tree in ipairs(trees) do
      for _, node in ipairs(call("table", C_Traits.GetTreeNodes, tree) or {}) do
        local nodeInfo = call("table", C_Traits.GetNodeInfo, config, node)
        local entry = nodeInfo and plain(nodeInfo.activeEntry, "table")
        local entryID = entry and plain(entry.entryID, "number")
        local entryInfo = entryID and call("table", C_Traits.GetEntryInfo, config, entryID)
        local definitionID = entryInfo and plain(entryInfo.definitionID, "number")
        local definition = definitionID and call("table", C_Traits.GetDefinitionInfo, definitionID)
        local spellID = definition and plain(definition.spellID, "number")
        local spell = spellID and Read.SpellInfo(spellID)
        local rank, max = plain(nodeInfo and nodeInfo.currentRank, "number"), plain(nodeInfo and nodeInfo.maxRanks, "number")
        if spell ~= nil and rank ~= nil then
          ranks[spell.name] = { rank = rank, maxRank = max }
        end
      end
    end
  end)
  if not ok then
    return {}, tostring(err):find("no config", 1, true) and "unreadable" or "error"
  end
  return ranks, "traits"
end

-- A global table the client or another addon owns, when it is a plain table.
function Read.GlobalTable(name)
  return plain(_G[name], "table")
end
