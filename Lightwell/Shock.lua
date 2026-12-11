local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells

-- Feature 3: Holy Shock's cooldown. The client's cooldown is the truth when it is plain. When it is
-- secret or missing, Lightwell times your own casts: a Holy Shock sent at the player who held your
-- Light's Vigil starts no cooldown; any other starts the base cooldown the client reports; and one
-- whose Vigil holder could not be read shows "?" rather than a guess.
local UNKNOWN_FOR = 10

local function isShock(spellID)
  local info = spellID ~= nil and Read.SpellInfo(spellID)
  return info and info.name == Spells.Name("holyShock")
end

ns.Features.Register({
  key = "shock",
  label = Text.SHOCK,
  needs = { "holyShock" },
  events = { "SPELL_UPDATE_COOLDOWN", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_AURA" },
  on = {
    UNIT_SPELLCAST_SENT = function(state, _, unit, target, _, spellID)
      if unit ~= "player" or not isShock(Read.Plain(spellID, "number")) then
        return
      end
      local status, holder = ns.Vigil.Holder()
      target = Read.Plain(target, "string")
      if status == "none" then
        state.sentFree = false
      elseif status == "plain" and holder ~= nil and target ~= nil then
        state.sentFree = target == holder
      else
        state.sentFree = nil
      end
    end,
    UNIT_SPELLCAST_SUCCEEDED = function(state, ctx, unit, _, spellID)
      spellID = Read.Plain(spellID, "number")
      if unit ~= "player" or not isShock(spellID) then
        return
      end
      state.timer, state.unknownAt, state.freeAt = nil, nil, nil
      if state.sentFree == false then
        local length = Read.BaseCooldown(spellID)
        if length ~= nil then
          state.timer = { from = ctx.now, length = length }
        else
          state.unknownAt = ctx.now
        end
      elseif state.sentFree == true then
        state.freeAt = ctx.now
      else
        state.unknownAt = ctx.now
      end
      state.sentFree = nil
    end,
  },
  icons = function(ctx, state)
    local patch = {}
    if state.timer ~= nil and ctx.now < state.timer.from + state.timer.length then
      patch.cooldownAt = { state.timer.from, state.timer.length }
    elseif state.unknownAt ~= nil and ctx.now - state.unknownAt < UNKNOWN_FOR and Read.Cooldown(ctx.snapshot.holyShock.id) == nil then
      patch.text, patch.tone = Text.UNKNOWN_NAME, "info"
    end
    return { holyShock = patch }
  end,
  view = function(ctx, state)
    local spellID = ctx.snapshot.holyShock.id
    local row = { spell = "holyShock", tone = "ok", timed = true }
    local cooldown = Read.Cooldown(spellID)
    local left
    if cooldown ~= nil then
      left = cooldown.duration > 0 and math.max(0, cooldown.start + cooldown.duration - ctx.now) or 0
    elseif state.timer ~= nil then
      left = math.max(0, state.timer.from + state.timer.length - ctx.now)
    elseif state.unknownAt ~= nil and ctx.now - state.unknownAt < UNKNOWN_FOR then
      row.text = Text.SHOCK_UNKNOWN
      row.tone = "info"
    else
      row.duration = Read.CooldownObject(spellID)
      row.text = Text.SHOCK
    end
    if left ~= nil then
      row.text = left > 0 and string.format(Text.SHOCK_WAIT, Text.Time(left)) or Text.SHOCK_READY
      row.tone = left > 0 and "info" or "ok"
    end
    local status, holder = ns.Vigil.Holder()
    if status == "plain" and holder ~= nil and Spells.Known(ctx.snapshot, "vigil") then
      row.text = row.text .. string.format(Text.SHOCK_FREE, holder)
      row.tone = "cue"
    elseif state.freeAt ~= nil and ctx.now - state.freeAt < 3 then
      row.text = row.text .. Text.SHOCK_FREE_USED
    end
    return { row }
  end,
})
