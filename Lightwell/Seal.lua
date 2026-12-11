local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells

-- The seal on you, and the one seal icon that shows it. v1 asked the client by name per seal and read a nil
-- as "no seal"; on Forever that lookup answers nil while auras are hidden, so it said "No seal" with one up.
-- Here the buffs are scanned by index and matched by spell ID (every rank) or name, the lookup by name and
-- the UNIT_AURA payload are fallbacks, and "none" is said only when the buff list was readable. Anything else
-- is "unknown", which keeps the last seal while its own timer still runs.
local Seal = {}
ns.Seal = Seal

-- A seal's length when the aura does not say (Forever's seals last 30 s).
Seal.LENGTH = 30
Seal.PREFIX = "Seal of "

local KEYS = Spells.With("seal")
local byID = {}
for _, key in ipairs(KEYS) do
  for _, id in ipairs(Spells.byKey[key].ids) do
    byID[id] = key
  end
end

-- state: "on", "none" or "unknown". key: the seal's Spells key, or nil for a "Seal of ..." buff the table
-- lacks. via: "scan", "name", "payload" or "none". kept: true while a seal is held through unreadable reads.
-- Also name, spellID, icon, instance, expires, length.
local current = { state = "unknown", via = "none" }
local lastSeen = {}

local function matchKey(aura)
  local id = Read.Plain(aura.spellId, "number")
  if id ~= nil and byID[id] ~= nil then
    return byID[id], true
  end
  local name = Read.Plain(aura.name, "string")
  if name == nil then
    return nil, false
  end
  for _, key in ipairs(KEYS) do
    if name == Spells.Name(key) or name == Spells.byKey[key].name then
      return key, true
    end
  end
  return nil, name:sub(1, #Seal.PREFIX) == Seal.PREFIX
end

-- A seal's timer that ends within this many seconds counts as ended (the expiry event can land just before it).
local ENDING = 0.2

-- A matched aura as the seal record, or nil when the aura is not a seal. key: the seal a lookup by name
-- already proved, used when the aura's own fields are not plain. fresh: the aura was just applied (a payload
-- add), so a secret expiry is taken as now plus the seal's length.
local function record(aura, via, now, key, fresh)
  local matched, isSeal = matchKey(aura)
  if not isSeal and key == nil then
    return nil
  end
  key = matched or key
  local expires = Read.Plain(aura.expirationTime, "number")
  local length = Read.Plain(aura.duration, "number")
  length = length ~= nil and length > 0 and length or Seal.LENGTH
  expires = expires ~= nil and expires > 0 and expires or nil
  if expires == nil and fresh then
    expires = now + length
  end
  return {
    state = "on",
    key = key,
    via = via,
    name = Read.Plain(aura.name, "string") or (key and Spells.Name(key)),
    spellID = Read.Plain(aura.spellId, "number"),
    icon = Read.Plain(aura.icon, "number"),
    instance = Read.Plain(aura.auraInstanceID, "number"),
    expires = expires,
    length = length,
    duration = Read.AuraDuration("player", aura),
  }
end

-- Whether a buff list with no seal in it can be believed. The client's own answer decides when it gives
-- one; without it, out of combat, or when other buffs read plainly.
local function believable(status, count)
  if status ~= "plain" then
    return false
  end
  local open = Read.AurasOpen()
  if open ~= nil then
    return open
  end
  return Read.InCombat() == false or count > 0
end

-- The scan: the seal found, and whether the list could be believed when none was.
local function scan(now)
  local list, status = Read.Auras("player", "HELPFUL")
  lastSeen = {}
  for _, aura in ipairs(list) do
    local id, name = Read.Plain(aura.spellId, "number"), Read.Plain(aura.name, "string")
    if id == nil and name == nil then
      status = "secret"
    else
      lastSeen[#lastSeen + 1] = string.format("%s %s", name or "?", tostring(id or "?"))
    end
    local found = record(aura, "scan", now)
    if found ~= nil then
      return found
    end
  end
  return nil, believable(status, #list)
end

local function byName(snapshot, now)
  for _, key in ipairs(Spells.KnownWith(snapshot, "seal")) do
    local status, aura = Read.Aura("player", Spells.Name(key), "HELPFUL")
    if status == "plain" then
      return record(aura, "name", now, key)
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

local function holds(list)
  for _, id in ipairs(list or {}) do
    if not Read.IsSecret(id) and id == current.instance then
      return true
    end
  end
  return false
end

-- UNIT_AURA's payload: a plain added seal, the plain removal of the seal held, or a re-cast of it (an update).
-- The second return says the payload hid something that could have been a seal, so a "none" taken from an
-- earlier payload can no longer be believed.
local function payload(info, now)
  if Read.IsSecret(info) then
    return nil, true
  end
  if type(info) ~= "table" then
    return nil, false
  end
  local hidden = Read.IsSecret(info.isFullUpdate) or info.isFullUpdate == true or Read.IsSecret(info.addedAuras)
  for _, aura in ipairs(plainList(info.addedAuras) or {}) do
    if Read.IsSecret(aura) or type(aura) ~= "table" then
      hidden = true
    else
      local found = record(aura, "payload", now, nil, true)
      if found ~= nil then
        return found, false
      end
      hidden = hidden or (Read.Plain(aura.spellId, "number") == nil and Read.Plain(aura.name, "string") == nil)
    end
  end
  if current.state == "on" and current.instance ~= nil then
    if holds(plainList(info.removedAuraInstanceIDs)) then
      return { state = "none", via = "payload" }, false
    end
    if holds(plainList(info.updatedAuraInstanceIDs)) then
      local aura = Read.AuraByInstance("player", current.instance)
      local found = aura ~= nil and record(aura, "payload", now, current.key, true) or nil
      if found == nil then
        found = current
        found.expires, found.via = now + found.length, "payload"
      end
      return found, false
    end
  end
  return nil, hidden
end

-- Asks for a redraw just after the seal's own timer ends, so a seal held through hidden reads is let go.
local function wakeAt(now)
  if current.state ~= "on" or current.expires == nil or current.wake == current.expires then
    return
  end
  current.wake = current.expires
  C_Timer.After(math.max(0, current.expires - now) + ENDING, function()
    ns.Core.Redraw()
  end)
end

-- Re-reads the seal. info: UNIT_AURA's payload for the player, when there is one.
function Seal.Refresh(ctx, info)
  local found, readable = scan(ctx.now)
  local hidden = false
  if found == nil then
    found = byName(ctx.snapshot, ctx.now)
  end
  if found == nil then
    found, hidden = payload(info, ctx.now)
  end
  if found ~= nil then
    current = found
    current.kept = nil
  elseif readable then
    current = { state = "none", via = "scan" }
  elseif current.state == "on" and current.expires ~= nil and ctx.now < current.expires - ENDING then
    current.kept = true
  elseif current.state == "none" and current.via == "payload" and not hidden then
    return current
  else
    local last = current
    current = { state = "unknown", via = "none", key = last.key, icon = last.icon, name = last.name }
  end
  wakeAt(ctx.now)
  return current
end

function Seal.Current()
  return current
end

-- Seconds left on the seal, or nil when not plain.
function Seal.Left(now)
  if current.state ~= "on" or current.expires == nil then
    return nil
  end
  return math.max(0, current.expires - now)
end

local function art(snapshot)
  if current.icon ~= nil then
    return current.icon
  end
  local key = current.key
  if key == nil then
    key = Spells.KnownWith(snapshot, "seal")[1]
  end
  return key ~= nil and snapshot[key] ~= nil and Read.SpellTexture(snapshot[key].id) or nil
end

ns.Features.Register({
  key = "seal",
  label = Text.SEAL_FEATURE,
  needs = KEYS,
  events = { "UNIT_AURA", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" },
  on = {
    UNIT_AURA = function(_, ctx, unit, info)
      if unit == "player" then
        Seal.Refresh(ctx, info)
      end
    end,
  },
  icons = function(ctx)
    Seal.Refresh(ctx)
    local patch = { show = true, texture = art(ctx.snapshot) }
    if current.state == "on" then
      patch.lit = true
      if current.expires ~= nil then
        patch.cooldownAt = { current.expires - current.length, current.length }
      else
        patch.duration = current.duration
      end
    elseif current.state == "unknown" then
      patch.lit, patch.text, patch.tone = "unknown", Text.UNKNOWN_NAME, "info"
    else
      patch.lit = false
      patch.missing = ctx.combat == true or nil
    end
    return { seal = patch }
  end,
  lines = function(ctx)
    local left = Seal.Left(ctx.now)
    local lines = {
      string.format(Text.SEAL_STATE, Text.SEAL_STATES[current.state], current.name or Text.NONE,
        tostring(current.spellID or "?"), current.via .. (current.kept and Text.SEAL_KEPT or ""), left and Text.Time(left) or "?"),
      string.format(Text.SEAL_BUFFS, #lastSeen > 0 and table.concat(lastSeen, ", ") or Text.NONE),
    }
    return lines
  end,
})
