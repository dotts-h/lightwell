local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Auras = ns.Auras

-- The one seal icon: the seal on you as Auras.lua tracks it (read, payload, your cast, or kept), its art and its
-- timer. "No seal" only when the tracker says none; a hidden read shows the last seal, or "?".
local KEYS = Spells.With("seal")

local function art(seal, snapshot)
  if seal.icon ~= nil then
    return seal.icon
  end
  local key = seal.key
  if key == nil then
    key = Spells.KnownWith(snapshot, "seal")[1]
  end
  return key ~= nil and snapshot[key] ~= nil and Read.SpellTexture(snapshot[key].id) or nil
end

ns.Features.Register({
  key = "seal",
  label = Text.SEAL_FEATURE,
  needs = KEYS,
  events = { "UNIT_AURA", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" },
  icons = function(ctx)
    Auras.Refresh(ctx)
    local seal = Auras.Group("seal")
    local patch = { show = true, texture = art(seal, ctx.snapshot) }
    if seal.state == "on" then
      patch.lit = true
      if seal.expires ~= nil and seal.length ~= nil then
        patch.cooldownAt = { seal.expires - seal.length, seal.length }
      else
        patch.duration = seal.duration
      end
    elseif seal.state == "unknown" then
      patch.lit, patch.text, patch.tone = "unknown", Text.UNKNOWN_NAME, "info"
    else
      patch.lit = false
      patch.missing = ctx.combat == true or nil
    end
    return { seal = patch }
  end,
})
