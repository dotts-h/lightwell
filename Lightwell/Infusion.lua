local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells

-- Feature 4: Infusion of Light. A Holy Shock or Flash of Light crit makes your next Holy Light faster.
-- Forever gives addons no combat log, so crits cannot be seen: the proc is read from its buff on you.
ns.Features.Register({
  key = "infusion",
  label = Text.INFUSION,
  needs = { "infusion" },
  events = { "UNIT_AURA" },
  view = function(ctx)
    local status, aura = Read.Aura("player", Spells.Name("infusion"), "HELPFUL")
    if status ~= "plain" then
      return {}
    end
    local left = Read.AuraLeft(aura, ctx.now)
    return { {
      text = string.format(Text.INFUSION_UP, Text.Time(left)),
      tone = "cue",
      spell = "holyLight",
      duration = left == nil and Read.AuraDuration("player", aura) or nil,
      timed = true,
    } }
  end,
  icons = function(ctx)
    local status, aura = Read.Aura("player", Spells.Name("infusion"), "HELPFUL")
    if status ~= "plain" then
      return {}
    end
    return {
      holyLight = { glow = true, text = Text.Time(Read.AuraLeft(aura, ctx.now)), tone = "cue" },
      flash = { glow = true },
    }
  end,
  lines = function()
    return { Text.INFUSION_SOURCE }
  end,
})
