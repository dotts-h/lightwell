local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Group = ns.Group

-- Feature 1: Oath of Light. One per Paladin, 60 min. Who wears yours, the time left, and a warning when
-- the main tank lacks it or it is about to run out.
ns.Features.Register({
  key = "oath",
  label = Text.OATH,
  needs = { "oath" },
  events = { "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_FOCUS_CHANGED" },
  view = function(ctx, state)
    local status, unit, aura = Group.FindAura(Spells.Name("oath"), "HELPFUL|PLAYER")
    local tankUnit, tankName = Group.Tank(ctx.settings, state.lastHolder)
    if status == "secret" or (status == "none" and tankUnit ~= nil and Read.Visible(tankUnit) ~= true) then
      return { { text = Text.OATH_UNKNOWN, tone = "info", spell = "oath" } }
    end
    if status == "none" then
      if tankName == nil then
        return { { text = Text.OATH_NONE, tone = "info", spell = "oath" } }
      end
      return { {
        text = string.format(Text.OATH_MISSING, tankName),
        tone = "warn",
        spell = "oath",
        alert = not ctx.healKit.oath and "oath" or nil,
      } }
    end
    local holder = Read.UnitName(unit) or Text.UNKNOWN_NAME
    state.lastHolder = holder
    local left = Read.AuraLeft(aura, ctx.now)
    local rows = {}
    local low = left ~= nil and left < ctx.settings.oathWarnMinutes * 60
    rows[1] = {
      text = string.format(Text.OATH_ON, holder, Text.Time(left)),
      tone = low and "warn" or "ok",
      spell = "oath",
      duration = left == nil and Read.AuraDuration(unit, aura) or nil,
      timed = true,
    }
    if tankUnit ~= nil and unit ~= tankUnit then
      rows[2] = { text = string.format(Text.OATH_NOT_TANK, tankName), tone = "warn" }
    end
    return rows
  end,
  icons = function(ctx, state)
    local status, unit, aura = Group.FindAura(Spells.Name("oath"), "HELPFUL|PLAYER")
    local tankUnit = Group.Tank(ctx.settings, state.lastHolder)
    if status == "secret" or (status == "none" and tankUnit ~= nil and Read.Visible(tankUnit) ~= true) then
      return { oath = { lit = "unknown", text = Text.UNKNOWN_NAME } }
    end
    if status == "none" then
      return { oath = { lit = false, glow = tankUnit ~= nil or nil } }
    end
    state.lastHolder = Read.UnitName(unit) or state.lastHolder
    local left = Read.AuraLeft(aura, ctx.now)
    local low = left ~= nil and left < ctx.settings.oathWarnMinutes * 60
    local offTank = tankUnit ~= nil and not Read.IsUnit(unit, tankUnit)
    return { oath = { lit = true, text = Text.Time(left), tone = low and "warn" or nil, glow = offTank or nil, missing = low or nil } }
  end,
  lines = function(ctx, state)
    local _, tankName, source = Group.Tank(ctx.settings, state.lastHolder)
    return { string.format(Text.OATH_TANK_LINE, tankName or Text.NONE, source or Text.NONE) }
  end,
})
