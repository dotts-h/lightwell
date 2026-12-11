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

ns.Features.Register({
  key = "vigil",
  label = Text.VIGIL,
  needs = { "vigil" },
  events = { "UNIT_AURA", "GROUP_ROSTER_UPDATE" },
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
      local urgent = left ~= nil and left < 8
      rows[2] = { text = string.format(Text.VIGIL_CUE, name), tone = urgent and "warn" or "cue", spell = "holyShock" }
    end
    return rows
  end,
})
