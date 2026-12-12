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

-- The Forbearance time on unit as text, or nil when it has none (or the read is not plain).
local function blockedFor(unit, now)
  local status, aura = Read.Aura(unit, Spells.Name("forbearance"), "HARMFUL")
  if status ~= "plain" then
    return nil
  end
  return Text.Time(Read.AuraLeft(aura, now))
end

-- Divine Shield and Divine Protection go on you; Blessing of Protection and Lay on Hands on your friendly
-- target, else your mouseover, else you.
local function icons(ctx)
  local patches = {}
  local mine = blockedFor("player", ctx.now)
  local other = mine
  for _, unit in ipairs({ "target", "mouseover" }) do
    if friendly(unit) and not Read.IsUnit(unit, "player") then
      other = blockedFor(unit, ctx.now)
      break
    end
  end
  for _, key in ipairs(BLOCKED) do
    local text = SELF_ONLY[key] and mine or other
    if text ~= nil then
      patches[key] = { blocked = text }
    end
  end
  return patches
end

ns.Features.Register({
  key = "forbearance",
  icons = icons,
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
