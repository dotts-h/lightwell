local _, ns = ...
local Read = ns.Read
local Text = ns.Text

-- Talent numbers Lightwell needs but must not hardcode: Forever's talent tooltips can show 0 %
-- placeholders. Each value is read from the talent's own tooltip first (any parse failure or 0 % counts
-- as unreadable), else it is a setting with a labelled default. Every answer carries its source.
local Values = {}
ns.Values = Values

local REFUND_WORDS = { "refund", "return", "restor" }

-- Illumination: the % of a healing spell's base mana cost refunded on a crit.
function Values.IlluminationRefund(snapshot, settings)
  local spell = snapshot.illumination
  local read = spell and spell.known and Read.TooltipPercent(spell.id, REFUND_WORDS)
  if read then
    return read, Text.SOURCE_TOOLTIP
  end
  return settings.illuminationRefundPct, string.format(Text.SOURCE_SETTING, "illum", Text.DEFAULT_ILLUMINATION)
end

-- Sanctified Judgement: the % of the seal's cost a Judgement returns at your current rank.
function Values.SanctifiedReturn(snapshot, settings)
  local spell = snapshot.sanctified
  if spell == nil or spell.known ~= true then
    return nil, Text.SOURCE_UNLEARNED
  end
  local read = Read.TooltipPercent(spell.id, REFUND_WORDS)
  if read then
    return read, Text.SOURCE_TOOLTIP
  end
  local pct = settings.sanctifiedMaxPct
  if spell.rank ~= nil and spell.maxRank ~= nil and spell.maxRank > 0 then
    pct = pct * spell.rank / spell.maxRank
    return pct, string.format(Text.SOURCE_SCALED, settings.sanctifiedMaxPct, Text.DEFAULT_SANCTIFIED, spell.rank, spell.maxRank)
  end
  return pct, string.format(Text.SOURCE_SETTING, "sanctified", Text.DEFAULT_SANCTIFIED)
end

-- The share of a crit's refund Illumination grants at your rank: rank / maxRank (the guide's 20 % a rank,
-- 100 % at 5/5), or 1 when the rank is unreadable. Used only by the modelled mana path.
function Values.IlluminationChance(snapshot)
  local spell = snapshot.illumination
  if spell == nil or spell.known ~= true then
    return 0
  end
  if spell.rank ~= nil and spell.maxRank ~= nil and spell.maxRank > 0 then
    return spell.rank / spell.maxRank
  end
  return 1
end
