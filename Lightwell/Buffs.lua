local _, ns = ...
local Read = ns.Read
local Text = ns.Text
local Spells = ns.Spells
local Layout = ns.Layout

-- Buff state on the icons: your aura and Righteous Fury (the seal has its own icon, Seal.lua). A known icon
-- whose buff is up is lit, one whose buff is down is dimmed, and one whose read was secret is "unknown" (drawn
-- lit, never as down). When the whole family is down, its first icon in the layout gets the warn border.

-- patches[key] for each known key in keys: lit from the aura on you. Returns whether any was up and
-- whether any read was secret.
local function light(patches, keys, filter)
  local up, secret = false, false
  for _, key in ipairs(keys) do
    local status = Read.Aura("player", Spells.Name(key), filter)
    if status == "plain" then
      patches[key] = { lit = true }
      up = true
    elseif status == "secret" then
      patches[key] = { lit = "unknown" }
      secret = true
    else
      patches[key] = { lit = false }
    end
  end
  return up, secret
end

local function flag(patches, ctx, keys)
  local set = {}
  for _, key in ipairs(keys) do
    set[key] = true
  end
  local first = Layout.First(ctx.layout, set, ctx.snapshot, patches)
  if first ~= nil then
    patches[first].missing = true
  end
end

local NEEDS = { "righteousFury" }
for _, key in ipairs(Spells.With("aura")) do
  NEEDS[#NEEDS + 1] = key
end

ns.Features.Register({
  key = "buffs",
  label = Text.BUFFS,
  needs = NEEDS,
  events = { "UNIT_AURA", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE" },
  icons = function(ctx)
    local patches = {}
    local auras = Spells.KnownWith(ctx.snapshot, "aura")
    local auraUp, auraSecret = light(patches, auras, "HELPFUL|PLAYER")
    if #auras > 0 and not auraUp and not auraSecret then
      flag(patches, ctx, auras)
    end
    if Spells.Known(ctx.snapshot, "righteousFury") then
      local furyUp, furySecret = light(patches, { "righteousFury" }, "HELPFUL")
      if not furyUp and not furySecret and ctx.layout == "prot" and Read.InGroup() then
        patches.righteousFury.missing = true
      end
    end
    return patches
  end,
})
