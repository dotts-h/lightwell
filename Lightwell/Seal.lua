local _, ns = ...
local Text = ns.Text
local Spells = ns.Spells
local Auras = ns.Auras
local Families = ns.Families

-- Each seal is its own icon (docs/DESIGN-R4.md, Seals): the seal on you, as Auras.lua tracks it (read, payload,
-- your cast, or kept), is lit with its timer and the other seals are dimmed. "No seal" in combat puts the warn
-- border on the first seal drawn; a hidden read never dims a seal.
local KEYS = Families.Where("shelf", "seal")

ns.Features.Register({
  key = "seal",
  label = Text.SEAL_FEATURE,
  needs = KEYS,
  events = { "UNIT_AURA", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" },
  icons = function(ctx)
    Auras.Refresh(ctx)
    local patches, set = {}, {}
    for _, key in ipairs(Spells.KnownOf(ctx.snapshot, KEYS)) do
      patches[key] = Auras.Patch(key)
      set[key] = true
    end
    if ctx.combat == true and Auras.Group("seal").state == "none" then
      local first = ns.Layout.FirstOf(set, ctx.members, ctx.leftOut)
      if first ~= nil then
        patches[first].missing = true
      end
    end
    return patches
  end,
})
