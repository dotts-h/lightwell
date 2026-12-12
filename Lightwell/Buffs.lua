local _, ns = ...
local Read = ns.Read
local Text = ns.Text
local Spells = ns.Spells
local Layout = ns.Layout
local Auras = ns.Auras
local Families = ns.Families

-- Your aura and Righteous Fury on their icons, from Auras.lua: lit with the time left while on, dimmed while
-- another aura or none is on, "unknown" (drawn lit) while the client hides your buffs. The warn border goes on
-- the first aura drawn only when the tracker plainly says none is on.

local AURAS = Families.Where("group", "auras")

local function flag(patches, ctx, keys)
  local set = {}
  for _, key in ipairs(keys) do
    set[key] = true
  end
  local first = Layout.FirstOf(set, ctx.members, ctx.leftOut)
  if first ~= nil then
    patches[first].missing = true
  end
end

local NEEDS = { "righteousFury" }
for _, key in ipairs(AURAS) do
  NEEDS[#NEEDS + 1] = key
end

ns.Features.Register({
  key = "buffs",
  label = Text.BUFFS,
  needs = NEEDS,
  events = { "UNIT_AURA", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE" },
  icons = function(ctx)
    Auras.Refresh(ctx)
    local patches = {}
    local auras = Spells.KnownOf(ctx.snapshot, AURAS)
    for _, key in ipairs(auras) do
      patches[key] = Auras.Patch(key)
    end
    if #auras > 0 and Auras.Group("aura").state == "none" then
      flag(patches, ctx, auras)
    end
    if Spells.Known(ctx.snapshot, "righteousFury") then
      patches.righteousFury = Auras.Patch("righteousFury")
      if Auras.Group("righteousFury").state == "none" and ctx.spec == "prot" and Read.InGroup() then
        patches.righteousFury.missing = true
      end
    end
    return patches
  end,
})
