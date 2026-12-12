local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Group = ns.Group

-- Feature 2: Light's Vigil. One per Paladin per party, 30 s. Your next Holy Shock on its holder heals
-- their whole party and starts no Holy Shock cooldown, so the cue names who to Shock.
local Vigil = {}
ns.Vigil = Vigil

-- "plain" and the holder's name, unit and aura; "none"; or "secret".
function Vigil.Holder()
  local status, unit, aura = Group.FindAura(Spells.Name("vigil"), "HELPFUL|PLAYER")
  if status ~= "plain" then
    return status
  end
  return "plain", Read.UnitName(unit), unit, aura
end

-- Seconds left under which the Vigil cue turns urgent.
local URGENT = 8
local NAME_CHARS = 6

ns.Features.Register({
  key = "vigil",
  label = Text.VIGIL,
  needs = { "vigil" },
  events = { "UNIT_AURA", "GROUP_ROSTER_UPDATE" },
  icons = function(ctx)
    local status, name, _, aura = Vigil.Holder()
    if status == "secret" then
      return { vigil = { lit = "unknown" } }
    end
    if status == "none" then
      return { vigil = { lit = false } }
    end
    local left = Read.AuraLeft(aura, ctx.now)
    local urgent = left ~= nil and left < URGENT
    local patches = { vigil = { lit = true, text = Text.Time(left), tone = urgent and "warn" or nil, glow = urgent or nil } }
    if Spells.Known(ctx.snapshot, "holyShock") then
      patches.holyShock = { glow = true, text = Text.Short(name or Text.UNKNOWN_NAME, NAME_CHARS), tone = "cue" }
    end
    return patches
  end,
  view = function(ctx)
    local status, name, unit, aura = Vigil.Holder()
    if status == "secret" then
      return { { text = Text.VIGIL_UNKNOWN, tone = "info", spell = "vigil" } }
    end
    if status == "none" then
      return {}
    end
    name = name or Text.UNKNOWN_NAME
    local left = Read.AuraLeft(aura, ctx.now)
    local rows = { {
      text = string.format(Text.VIGIL_ON, name, Text.Time(left)),
      tone = "ok",
      spell = "vigil",
      duration = left == nil and Read.AuraDuration(unit, aura) or nil,
      timed = true,
    } }
    if Spells.Known(ctx.snapshot, "holyShock") then
      local urgent = left ~= nil and left < URGENT
      rows[2] = { text = string.format(Text.VIGIL_CUE, name), tone = urgent and "warn" or "cue", spell = "holyShock" }
    end
    return rows
  end,
})
