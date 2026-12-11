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

-- A matched aura as the seal record, or nil when the aura is not a seal.
local function record(aura, via)
  local key, isSeal = matchKey(aura)
  if not isSeal then
    return nil
  end
  local expires = Read.Plain(aura.expirationTime, "number")
  local length = Read.Plain(aura.duration, "number")
  return {
    state = "on",
    key = key,
    via = via,
    name = Read.Plain(aura.name, "string") or (key and Spells.Name(key)),
    spellID = Read.Plain(aura.spellId, "number"),
    icon = Read.Plain(aura.icon, "number"),
    instance = Read.Plain(aura.auraInstanceID, "number"),
    expires = expires ~= nil and expires > 0 and expires or nil,
    length = length ~= nil and length > 0 and length or Seal.LENGTH,
    duration = Read.AuraDuration("player", aura),
  }
end

-- The scan: the seal found, and whether the list could be believed when none was.
local function scan()
  local list, status = Read.Auras("player", "HELPFUL")
  local readable = status == "plain"
  lastSeen = {}
  for _, aura in ipairs(list) do
    local id, name = Read.Plain(aura.spellId, "number"), Read.Plain(aura.name, "string")
    if id == nil and name == nil then
      readable = false
    else
      lastSeen[#lastSeen + 1] = string.format("%s %s", name or "?", tostring(id or "?"))
    end
    local found = record(aura, "scan")
    if found ~= nil then
      return found
    end
  end
  return nil, readable and (#list > 0 or Read.AurasOpen())
end

local function byName(snapshot)
  for _, key in ipairs(Spells.KnownWith(snapshot, "seal")) do
    local status, aura = Read.Aura("player", Spells.Name(key), "HELPFUL")
    if status == "plain" then
      local found = record(aura, "name")
      if found ~= nil then
        found.key = found.key or key
        return found
      end
    end
  end
  return nil
end

-- UNIT_AURA's payload: a plain added seal, or the plain removal of the seal we hold.
local function payload(info)
  if Read.IsSecret(info) or type(info) ~= "table" then
    return nil
  end
  local added = info.addedAuras
  if not Read.IsSecret(added) and type(added) == "table" then
    for _, aura in ipairs(added) do
      if not Read.IsSecret(aura) and type(aura) == "table" then
        local found = record(aura, "payload")
        if found ~= nil then
          return found
        end
      end
    end
  end
  local removed = info.removedAuraInstanceIDs
  if current.state == "on" and current.instance ~= nil and not Read.IsSecret(removed) and type(removed) == "table" then
    for _, id in ipairs(removed) do
      if not Read.IsSecret(id) and id == current.instance then
        return { state = "none", via = "payload" }
      end
    end
  end
  return nil
end

-- Re-reads the seal. info: UNIT_AURA's payload for the player, when there is one.
function Seal.Refresh(ctx, info)
  local found, readable = scan()
  found = found or byName(ctx.snapshot) or payload(info)
  if found ~= nil then
    current = found
  elseif readable then
    current = { state = "none", via = "scan" }
  elseif current.state == "on" and current.expires ~= nil and ctx.now < current.expires then
    current.kept = true
  elseif current.state == "none" and current.via == "payload" then
    return current
  else
    local last = current
    current = { state = "unknown", via = "none", key = last.key, icon = last.icon, name = last.name }
  end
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
