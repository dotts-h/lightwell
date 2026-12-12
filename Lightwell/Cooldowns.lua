local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells

-- Feature 5: Divine Favor and Lay on Hands: ready, the time left, or blocked by Forbearance on you.
local Cooldowns = {}
ns.Cooldowns = Cooldowns

-- A cooldown row for a known spell key: plain seconds when the client gives them, else the game's sweep.
function Cooldowns.Row(ctx, key, label)
  local spellID = ctx.snapshot[key].id
  local row = { spell = key, timed = true }
  local cooldown = Read.Cooldown(spellID)
  if cooldown == nil then
    row.text, row.tone, row.duration = label, "info", Read.CooldownObject(spellID)
    return row
  end
  local left = cooldown.duration > 0 and math.max(0, cooldown.start + cooldown.duration - ctx.now) or 0
  if left > 0 then
    row.text, row.tone = string.format(Text.COOLDOWN_WAIT, label, Text.Time(left)), "info"
  else
    row.text, row.tone = string.format(Text.COOLDOWN_READY, label), "ok"
  end
  return row, left
end

ns.Features.Register({
  key = "cooldowns",
  label = Text.COOLDOWNS,
  needs = { "divineFavor", "layOnHands" },
  events = { "SPELL_UPDATE_COOLDOWN", "UNIT_AURA" },
  view = function(ctx)
    local rows = {}
    if Spells.Known(ctx.snapshot, "divineFavor") then
      rows[#rows + 1] = Cooldowns.Row(ctx, "divineFavor", Spells.Name("divineFavor"))
    end
    if Spells.Known(ctx.snapshot, "layOnHands") then
      local row, left = Cooldowns.Row(ctx, "layOnHands", Spells.Name("layOnHands"))
      local status, aura = Read.Aura("player", Spells.Name("forbearance"), "HARMFUL")
      if status == "plain" and (left == nil or left == 0) then
        row.text = string.format(Text.LOH_BLOCKED, Spells.Name("layOnHands"), Text.Time(Read.AuraLeft(aura, ctx.now)))
        row.tone = "warn"
      end
      rows[#rows + 1] = row
    end
    return rows
  end,
})
