local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Group = ns.Group

-- Feature 7: Blessings and your aura, out of combat only. Forever allows one Blessing per player in total
-- and makes them last 60 minutes, so "missing" means no long Blessing (or Greater Blessing) from anyone.
-- When HealKit's Quick Buff already watches party Blessings, Lightwell checks only you.
local LOW = 5 * 60
local LIMIT = 5

local LONG = { "might", "wisdom", "kings", "sanctuary", "greaterMight", "greaterWisdom", "greaterKings", "greaterSanctuary" }
local OWN = { might = "greaterMight", wisdom = "greaterWisdom", kings = "greaterKings", sanctuary = "greaterSanctuary" }
local OWN_ORDER = { "might", "wisdom", "kings", "sanctuary" }

-- "plain" and seconds left on the unit's long Blessing, "none", or "secret".
local function blessing(unit, now)
  local sawSecret = false
  for _, key in ipairs(LONG) do
    local status, aura = Read.Aura(unit, Spells.Name(key), "HELPFUL")
    if status == "plain" then
      return "plain", Read.AuraLeft(aura, now)
    end
    sawSecret = sawSecret or status == "secret"
  end
  return sawSecret and "secret" or "none"
end

local function hasAura()
  local sawSecret = false
  for _, key in ipairs(Spells.With("aura")) do
    local status = Read.Aura("player", Spells.Name(key), "HELPFUL|PLAYER")
    if status == "plain" then
      return true
    end
    sawSecret = sawSecret or status == "secret"
  end
  if sawSecret then
    return nil
  end
  return false
end

-- Who in the group lacks a long Blessing and whose runs low, out of combat. HealKit's Quick Buff
-- already watches the party when it is on, so then only you are checked.
local function scan(ctx, state)
  local units = ctx.healKit.blessings and { "player" } or Group.Units()
  local missing, low, skipped = {}, {}, 0
  for _, unit in ipairs(units) do
    if Read.Eligible(unit) then
      local status, left = blessing(unit, ctx.now)
      local name = unit == "player" and Text.YOU or Read.UnitName(unit) or Text.UNKNOWN_NAME
      if status == "none" then
        missing[#missing + 1] = name
      elseif status == "secret" then
        skipped = skipped + 1
      elseif left ~= nil and left < LOW then
        low[#low + 1] = string.format(Text.BLESSING_LOW_ONE, name, Text.Time(left))
      end
    end
  end
  state.skipped = skipped
  return missing, low, #units
end

-- Lit for each Blessing you know (or its Greater) on you; the warn border and the group's missing count on
-- the first known Blessing when, out of combat, you have no long Blessing at all.
local function icons(ctx, state)
  local patches, known = {}, {}
  for _, key in ipairs(OWN_ORDER) do
    if Spells.Known(ctx.snapshot, key) then
      known[key] = true
      local status = Read.Aura("player", Spells.Name(key), "HELPFUL")
      if status ~= "plain" then
        local greater = Read.Aura("player", Spells.Name(OWN[key]), "HELPFUL")
        status = greater == "plain" and "plain" or (status == "secret" or greater == "secret") and "secret" or "none"
      end
      patches[key] = { lit = status == "plain" or (status == "secret" and "unknown") or false }
    end
  end
  if ctx.combat ~= false or next(known) == nil then
    return patches
  end
  local first = ns.Layout.First(ctx.layout, known, ctx.snapshot, patches)
  if first == nil then
    return patches
  end
  if blessing("player", ctx.now) == "none" then
    patches[first].missing = true
  end
  local missing, _, units = scan(ctx, state)
  if units > 1 and #missing > 0 then
    patches[first].text, patches[first].tone = tostring(#missing), "warn"
  end
  return patches
end

ns.Features.Register({
  key = "blessings",
  label = Text.BLESSINGS,
  needs = LONG,
  events = { "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" },
  icons = icons,
  view = function(ctx, state)
    if ctx.combat ~= false then
      return {}
    end
    local missing, low = scan(ctx, state)
    local rows = {}
    if #missing > 0 then
      rows[#rows + 1] = { text = string.format(Text.BLESSING_MISSING, Group.List(missing, LIMIT)), tone = "warn", spell = "might" }
    end
    if #low > 0 then
      rows[#rows + 1] = { text = string.format(Text.BLESSING_LOW, Group.List(low, LIMIT)), tone = "info", spell = "might" }
    end
    if #Spells.KnownWith(ctx.snapshot, "aura") > 0 and hasAura() == false then
      rows[#rows + 1] = { text = Text.NO_AURA, tone = "warn", spell = "devotion" }
    end
    return rows
  end,
  lines = function(ctx, state)
    local lines = { string.format(Text.BLESSING_SKIPPED, state.skipped or 0) }
    if ctx.healKit.blessings then
      lines[#lines + 1] = Text.BLESSING_HEALKIT
    end
    return lines
  end,
})
