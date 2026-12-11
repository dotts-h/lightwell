local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Group = ns.Group

-- Feature 8: who carries a debuff you can remove. The client's "HARMFUL|RAID" filter answers with the
-- debuffs your own spells can dispel, so Purify (Poison, Disease) and Cleanse (plus Magic) need no type
-- table here. Display only: the click still goes through HealKit.
ns.Features.Register({
  key = "cleanse",
  label = Text.CLEANSE,
  needs = { "purify", "cleanse" },
  events = { "UNIT_AURA", "GROUP_ROSTER_UPDATE" },
  view = function(ctx, state)
    local names, skipped = {}, 0
    for _, unit in ipairs(Group.Units()) do
      if Read.Eligible(unit) then
        local status, aura = Read.Dispellable(unit)
        if status == "plain" then
          local name = Read.UnitName(unit) or Text.UNKNOWN_NAME
          local kind = Read.Plain(aura.dispelName, "string")
          names[#names + 1] = kind and string.format(Text.CLEANSE_TYPED, name, kind) or name
        elseif status == "secret" then
          skipped = skipped + 1
        end
      end
    end
    state.skipped = skipped
    if #names == 0 then
      return {}
    end
    local spell = Spells.Known(ctx.snapshot, "cleanse") and "cleanse" or "purify"
    return { { text = string.format(Text.CLEANSE_LIST, Spells.Name(spell), Group.List(names, 4)), tone = "warn", spell = spell } }
  end,
  lines = function(_, state)
    return { string.format(Text.CLEANSE_SKIPPED, state.skipped or 0) }
  end,
})
