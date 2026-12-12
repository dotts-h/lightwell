local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells

-- Feature 9: seal and Judgement. Your active seal, Judgement's cooldown, your Judgement debuff on a
-- hostile target, and what Sanctified Judgement returns at your rank.
local SHORT = {
  judgementWisdom = "JoW",
  judgementLight = "JoL",
  judgementCrusader = "JotC",
  judgementJustice = "JoJ",
}

-- The seal on you, as Auras.lua tracks it: its name and seconds left, or nil and whether the read was unknown.
local function activeSeal(ctx)
  ns.Auras.Refresh(ctx)
  local seal = ns.Auras.Group("seal")
  if seal.state == "on" then
    return seal.name or Text.UNKNOWN_NAME, ns.Auras.Left("seal", ctx.now)
  end
  return nil, nil, seal.state == "unknown"
end

-- Your Judgement debuff on a hostile target: its key and seconds left, or nil.
local function judged(ctx)
  if not Read.UnitExists("target") or not Read.CanAttack("target") then
    return nil
  end
  for _, key in ipairs(Spells.JUDGEMENTS) do
    local status, aura = Read.Aura("target", Spells.Name(key), "HARMFUL|PLAYER")
    if status == "plain" then
      return key, Read.AuraLeft(aura, ctx.now)
    end
  end
  return nil
end

local function targetJudgement(ctx)
  local key, left = judged(ctx)
  if key == nil then
    return nil
  end
  return string.format(Text.JUDGED, SHORT[key], Text.Time(left))
end

ns.Features.Register({
  key = "judgement",
  label = Text.JUDGEMENT,
  needs = { "judgement", "sealRighteousness", "sealCrusader", "sealLight", "sealWisdom", "sealFury", "sealJustice", "sealCommand" },
  events = { "UNIT_AURA", "SPELL_UPDATE_COOLDOWN", "PLAYER_TARGET_CHANGED" },
  icons = function(ctx)
    local key, left = judged(ctx)
    if key == nil then
      return {}
    end
    return { judgement = { text = Text.Time(left) } }
  end,
  view = function(ctx)
    local parts = {}
    local seal, left, secret = activeSeal(ctx)
    local tone = "ok"
    if seal ~= nil then
      parts[1] = string.format(Text.SEAL_ON, seal, Text.Time(left))
    elseif secret then
      parts[1] = Text.SEAL_UNKNOWN
    elseif #Spells.KnownOf(ctx.snapshot, ns.Families.Where("shelf", "seal")) > 0 then
      parts[1] = Text.SEAL_NONE
      tone = ctx.combat == true and "warn" or "info"
    end
    local row = { spell = "judgement", timed = true }
    if Spells.Known(ctx.snapshot, "judgement") then
      local judgement = ns.Cooldowns.Row(ctx, "judgement", Spells.Name("judgement"))
      parts[#parts + 1] = judgement.text
      row.duration = judgement.duration
    end
    parts[#parts + 1] = targetJudgement(ctx)
    local pct = ns.Values.SanctifiedReturn(ctx.snapshot, ctx.settings)
    if pct ~= nil then
      parts[#parts + 1] = string.format(Text.SANCTIFIED_SHORT, pct)
    end
    row.text, row.tone = table.concat(parts, Text.SEP), tone
    return { row }
  end,
  lines = function(ctx)
    local pct, source = ns.Values.SanctifiedReturn(ctx.snapshot, ctx.settings)
    if pct == nil then
      return { string.format(Text.SANCTIFIED_LINE_OFF, source) }
    end
    return { string.format(Text.SANCTIFIED_LINE, pct, source) }
  end,
})
