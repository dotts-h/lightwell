local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells

-- Your own buffs, one record per group: the seal, your paladin aura, Righteous Fury and each Blessing you can
-- cast. Forever hides your auras from addons in a fight (a lookup by name answers nil, an indexed read raises),
-- so a record is fed, in order, by a plain read while auras are open, UNIT_AURA's payload, your own cast
-- (UNIT_SPELLCAST_SUCCEEDED), and what was last known. A hidden read never turns a buff off: "none" is said
-- only by a list read while auras are open, or a plain payload removal.
local Auras = {}
ns.Auras = Auras

-- A seal's length when nothing read says (Forever's seals last 30 s; Seal.lua 06754ec).
Auras.SEAL_LENGTH = 30
-- A timer that ends within this many seconds counts as ended (the expiry event can land just before it).
local ENDING = 0.2

-- exclusive: one buff of the group at a time, so a cast of one ends the others. cast: your cast says the buff is
-- on you (a Blessing's cast may land on someone else, so Blessings follow reads only).
Auras.GROUPS = {
  { key = "seal", label = Text.GROUP_SEAL, keys = ns.Families.Where("shelf", "seal"), filter = "HELPFUL", exclusive = true, cast = true,
    fallback = Auras.SEAL_LENGTH, prefix = "Seal of " },
  { key = "aura", label = Text.GROUP_AURA, keys = ns.Families.Where("group", "auras"), filter = "HELPFUL|PLAYER", exclusive = true, cast = true },
  { key = "righteousFury", label = Text.GROUP_FURY, keys = { "righteousFury" }, filter = "HELPFUL", cast = true },
  { key = "might", label = Text.GROUP_MIGHT, keys = { "might", "greaterMight" }, filter = "HELPFUL" },
  { key = "wisdom", label = Text.GROUP_WISDOM, keys = { "wisdom", "greaterWisdom" }, filter = "HELPFUL" },
  { key = "kings", label = Text.GROUP_KINGS, keys = { "kings", "greaterKings" }, filter = "HELPFUL" },
  { key = "light", label = Text.GROUP_LIGHT, keys = { "light" }, filter = "HELPFUL" },
}

local groupOf = {}
local byKey = {}
for _, group in ipairs(Auras.GROUPS) do
  byKey[group.key] = group
  group.record = { state = "unknown", via = "none" }
  group.learned = {}
  for _, key in ipairs(group.keys) do
    groupOf[key] = group
  end
end

local function matchKey(group, aura)
  local id = Read.Plain(aura.spellId, "number")
  local entry = id ~= nil and Spells.byID[id] or nil
  if entry ~= nil and groupOf[entry.key] == group then
    return entry.key, true
  end
  local name = Read.Plain(aura.name, "string")
  if name == nil then
    return nil, false
  end
  for _, key in ipairs(group.keys) do
    if name == Spells.Name(key) or name == ns.Families.byId[key].name then
      return key, true
    end
  end
  return nil, group.prefix ~= nil and name:sub(1, #group.prefix) == group.prefix
end

-- The length a buff's last plain read gave, per spell key (a Blessing and its Greater differ).
local function lengthFor(group, key, length)
  if length ~= nil and length > 0 then
    group.learned[key or ""] = length
    return length
  end
  return group.learned[key or ""] or group.fallback
end

-- A matched aura as the group's record, or nil when it is not the group's. key: the buff a lookup by name already
-- proved, used when the aura's own fields are not plain. fresh: just applied (a payload add), so a secret expiry
-- is taken as now plus the buff's length.
local function record(group, aura, via, now, key, fresh)
  local matched, belongs = matchKey(group, aura)
  if not belongs and key == nil then
    return nil
  end
  key = matched or key
  local expires = Read.Plain(aura.expirationTime, "number")
  local rawLength = Read.Plain(aura.duration, "number")
  local length = lengthFor(group, key, rawLength)
  expires = expires ~= nil and expires > 0 and expires or nil
  if expires == nil and fresh and rawLength ~= 0 and length ~= nil then
    expires = now + length
  end
  local spellID = Read.Plain(aura.spellId, "number")
  return {
    state = "on",
    key = key,
    via = via,
    name = Read.Plain(aura.name, "string") or (key and Spells.Name(key)),
    spellID = spellID,
    icon = Read.Plain(aura.icon, "number"),
    instance = Read.Plain(aura.auraInstanceID, "number"),
    expires = expires,
    length = expires ~= nil and length or nil,
    duration = Read.AuraDuration("player", aura),
  }
end

-- The scans this refresh made, by filter: { list, status, count }.
local scans = {}
local lastScanAt

local function scan(filter, now, open, how)
  if lastScanAt ~= now then
    scans, lastScanAt = {}, now
  end
  if scans[filter] == nil then
    if not open and how == "client" then
      scans[filter] = { list = {}, status = "secret" }
    else
      local list, status = Read.Auras("player", filter)
      scans[filter] = { list = list, status = status }
    end
  end
  return scans[filter]
end

-- Whether a list with none of the group's buffs in it can be believed: only a plain list while auras are open.
-- A plain partial list in a fight is never taken as "none" (Fable R3 M1 warning 1).
local function believable(result, open)
  return result.status == "plain" and open
end

local function fromScan(group, now, open, how)
  local result = scan(group.filter, now, open, how)
  for _, aura in ipairs(result.list) do
    if Read.Plain(aura.spellId, "number") == nil and Read.Plain(aura.name, "string") == nil then
      result.status = "secret"
    else
      local found = record(group, aura, "scan", now)
      if found ~= nil then
        return found
      end
    end
  end
  return nil, believable(result, open)
end

local function fromName(group, now)
  for _, key in ipairs(group.keys) do
    local status, aura = Read.Aura("player", Spells.Name(key), group.filter)
    if status == "plain" then
      return record(group, aura, "name", now, key)
    end
  end
  return nil
end

local function plainList(value)
  if Read.IsSecret(value) or type(value) ~= "table" then
    return nil
  end
  return value
end

local function holds(current, list)
  for _, id in ipairs(list or {}) do
    if not Read.IsSecret(id) and id == current.instance then
      return true
    end
  end
  return false
end

-- UNIT_AURA's payload for one group: a plain add, the plain removal of the buff held, or a re-cast of it (an
-- update). The second return says the payload hid something that could have been the group's.
local function fromPayload(group, info, now)
  if Read.IsSecret(info) then
    return nil, true
  end
  if type(info) ~= "table" then
    return nil, false
  end
  local current = group.record
  local hidden = Read.IsSecret(info.isFullUpdate) or info.isFullUpdate == true or Read.IsSecret(info.addedAuras)
  for _, aura in ipairs(plainList(info.addedAuras) or {}) do
    if Read.IsSecret(aura) or type(aura) ~= "table" then
      hidden = true
    else
      local found = record(group, aura, "payload", now, nil, true)
      if found ~= nil then
        return found, false
      end
      hidden = hidden or (Read.Plain(aura.spellId, "number") == nil and Read.Plain(aura.name, "string") == nil)
    end
  end
  if current.state == "on" and current.instance ~= nil then
    if holds(current, plainList(info.removedAuraInstanceIDs)) then
      return { state = "none", via = "payload" }, false
    end
    if holds(current, plainList(info.updatedAuraInstanceIDs)) then
      local ok, aura = pcall(Read.AuraByInstance, "player", current.instance)
      local found = ok and aura ~= nil and record(group, aura, "payload", now, current.key, true) or nil
      if found == nil then
        found = current
        found.via = "payload"
        if found.length ~= nil then
          found.expires = now + found.length
        end
      end
      return found, false
    end
  end
  return nil, hidden
end

-- One redraw per expiry, kept on the group so a fresh record of the same buff schedules no second timer.
local function wakeAt(group, now)
  local current = group.record
  if current.state ~= "on" or current.expires == nil or group.wake == current.expires then
    return
  end
  group.wake = current.expires
  C_Timer.After(math.max(0, current.expires - now) + ENDING, function()
    ns.Core.Redraw()
  end)
end

local function settle(group, found, readable, hidden, now)
  local current = group.record
  if found ~= nil then
    current = found
    current.kept = nil
  elseif readable then
    current = { state = "none", via = "scan" }
  elseif current.state == "on" and (current.expires == nil or now < current.expires - ENDING) then
    current.kept = true
  elseif current.state == "none" and current.via == "payload" and not hidden then
    return
  else
    current = { state = "unknown", via = "none", key = current.key, icon = current.icon, name = current.name,
      spellID = current.spellID }
  end
  current.error = group.record.error
  group.record = current
end

local function refreshGroup(group, ctx, info)
  local open, how = Read.AurasOpen()
  local found, readable = fromScan(group, ctx.now, open, how)
  local hidden = false
  if found == nil and open then
    found = fromName(group, ctx.now)
  end
  if found == nil then
    found, hidden = fromPayload(group, info, ctx.now)
  end
  settle(group, found, readable, hidden, ctx.now)
  group.record.open, group.record.combat = open, ctx.combat
  wakeAt(group, ctx.now)
end

-- One failing group keeps its last record and logs the error; the others still refresh.
local function guarded(group, fn, ...)
  local ok, err = pcall(fn, group, ...)
  if not ok then
    group.record.error = tostring(err)
  end
end

local refreshedAt

-- Re-reads every group. info: UNIT_AURA's payload for the player, when there is one.
function Auras.Refresh(ctx, info)
  if info == nil and refreshedAt == ctx.now then
    return
  end
  refreshedAt = ctx.now
  for _, group in ipairs(Auras.GROUPS) do
    guarded(group, refreshGroup, ctx, info)
  end
end

-- The spell key a plain cast ID is for: any listed rank, else the client's name for it.
local function castKey(spellID)
  local entry = Spells.byID[spellID]
  if entry ~= nil then
    return entry.key
  end
  local info = Read.SpellInfo(spellID)
  if info == nil then
    return nil
  end
  for key in pairs(groupOf) do
    if info.name == Spells.Name(key) or info.name == ns.Families.byId[key].name then
      return key
    end
  end
  return nil
end

Auras.casts = { plain = 0, secret = 0 }

local function castGroup(group, ctx, key, spellID)
  local length = group.learned[key] or group.fallback
  group.record = {
    state = "on",
    key = key,
    via = "cast",
    name = Spells.Name(key),
    spellID = spellID,
    icon = Read.SpellTexture(spellID),
    expires = length and ctx.now + length or nil,
    length = length,
    open = (Read.AurasOpen()),
    combat = ctx.combat,
    error = group.record.error,
  }
  wakeAt(group, ctx.now)
end

-- UNIT_SPELLCAST_SUCCEEDED for the player: a buff you cast is on you, with the length its last plain read gave.
function Auras.Cast(ctx, spellID)
  if Read.IsSecret(spellID) or type(spellID) ~= "number" then
    Auras.casts.secret = Auras.casts.secret + 1
    return
  end
  Auras.casts.plain = Auras.casts.plain + 1
  local ok, key = pcall(castKey, spellID)
  local group = ok and key and groupOf[key] or nil
  if group == nil or not group.cast then
    return
  end
  guarded(group, castGroup, ctx, key, spellID)
end

function Auras.Group(key)
  return byKey[key].record
end

-- Seconds left on a group's buff, or nil when not plain.
function Auras.Left(key, now)
  local current = byKey[key].record
  if current.state ~= "on" or current.expires == nil then
    return nil
  end
  return math.max(0, current.expires - now)
end

-- Whether the buff on is shown by the icon key: the same spell, or a Greater Blessing on its Blessing's icon.
function Auras.Covers(key, onKey)
  if key == onKey then
    return true
  end
  local group = groupOf[key]
  return group ~= nil and not group.exclusive and groupOf[onKey] == group
end

-- The patch for one icon key from its group: lit with the aura's sweep, dimmed when another buff of the group or
-- none is on, "unknown" (drawn lit) while hidden. Never dimmed on a hidden read.
function Auras.Patch(key)
  local current = groupOf[key].record
  if current.state == "unknown" then
    return { lit = "unknown" }
  end
  if current.state ~= "on" or not Auras.Covers(key, current.key) then
    return { lit = false }
  end
  local patch = { lit = true }
  if current.expires ~= nil and current.length ~= nil then
    patch.auraAt = { current.expires - current.length, current.length }
  else
    patch.duration = current.duration
  end
  return patch
end

local function rankText(current)
  local entry = current.spellID and Spells.byID[current.spellID]
  if entry == nil or entry.rank == nil then
    return current.name or Text.NONE
  end
  return string.format(Text.AURA_RANK, current.name or Spells.Name(entry.key), entry.rank)
end

-- Report lines: per group the last read, and how many of your casts this session had a plain spell ID.
function Auras.Lines(now)
  local lines = {}
  for _, group in ipairs(Auras.GROUPS) do
    local current = group.record
    lines[#lines + 1] = string.format(Text.AURA_LINE, group.label, Text.SEAL_STATES[current.state],
      tostring(current.spellID or "?"), rankText(current), current.via .. (current.kept and Text.SEAL_KEPT or ""),
      current.state == "on" and Text.YES or Text.NO, tostring(current.length or "?"),
      current.expires and string.format("%.1f", current.expires) or "?",
      current.expires and Text.Time(math.max(0, current.expires - now)) or "?", group.filter,
      current.combat == true and Text.YES or current.combat == false and Text.NO or "?",
      current.open == false and Text.AURAS_HIDDEN or Text.AURAS_OPEN, current.error or Text.NONE)
  end
  lines[#lines + 1] = string.format(Text.CAST_IDS, Auras.casts.plain, Auras.casts.secret)
  return lines
end
