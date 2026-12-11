local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells

-- Feature 10: Forbearance. Before you reach for Blessing of Protection, Divine Shield, Divine Protection
-- or Lay on Hands, a warning when your friendly target, your mouseover (a HealKit frame under the mouse
-- sets it) or you carry Forbearance. Display only.
local BLOCKED = { "bop", "divineShield", "divineProtection", "layOnHands" }
local SELF_ONLY = { divineShield = true, divineProtection = true }

local function blockedNames(snapshot, self)
  local names = {}
  for _, key in ipairs(BLOCKED) do
    if Spells.Known(snapshot, key) and (self or not SELF_ONLY[key]) then
      names[#names + 1] = Spells.Name(key)
    end
  end
  return table.concat(names, ", ")
end

local function friendly(unit)
  return unit == "player" or (Read.UnitExists(unit) and Read.CanAssist(unit))
end

ns.Features.Register({
  key = "forbearance",
  label = Text.FORBEARANCE,
  needs = BLOCKED,
  events = { "UNIT_AURA", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT" },
  view = function(ctx)
    local rows, seen = {}, {}
    for _, unit in ipairs({ "player", "target", "mouseover" }) do
      local name = friendly(unit) and Read.UnitName(unit)
      if name and not seen[name] then
        seen[name] = true
        local status, aura = Read.Aura(unit, Spells.Name("forbearance"), "HARMFUL")
        if status == "plain" then
          local self = unit == "player" or Read.IsUnit(unit, "player")
          local blocked = blockedNames(ctx.snapshot, self)
          if blocked ~= "" then
            rows[#rows + 1] = {
              text = string.format(Text.FORBEARANCE_ON, self and Text.YOU or name, Text.Time(Read.AuraLeft(aura, ctx.now)), blocked),
              tone = "warn",
              timed = true,
            }
          end
        end
      end
    end
    return rows
  end,
})
