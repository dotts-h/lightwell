local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells

-- Feature 6: the mana forecast for a long fight, in combat. Measured when your mana is plain: the net
-- slope over the last 30 s, which already counts every Illumination refund, with potion and rune jumps
-- (a rise of more than 10 % of max in one sample) left out. Modelled when mana is secret: your own
-- casts times their plain cost, less regen while casting and the expected Illumination refund.
local WINDOW = 30
local MIN_SPAN = 10
local JUMP = 0.10

local Mana = {}
ns.Mana = Mana

-- Net mana lost per second from samples { t, mana } over the window, or nil with too little data.
function Mana.Slope(samples, now, max)
  local spent, first, last = 0, nil, nil
  local previous
  for _, sample in ipairs(samples) do
    if now - sample.t <= WINDOW then
      if previous ~= nil then
        local change = sample.mana - previous.mana
        if change <= JUMP * max then
          spent = spent - change
        end
      end
      first = first or sample.t
      last = sample.t
      previous = sample
    end
  end
  if first == nil or last - first < MIN_SPAN then
    return nil
  end
  return spent / (last - first)
end

-- Modelled net mana per second from your casts in the window, over the part of it the fight has lasted.
function Mana.Model(casts, now, since, regen, refund)
  local cost = 0
  for _, cast in ipairs(casts) do
    if now - cast.t <= WINDOW then
      cost = cost + cast.cost
    end
  end
  local span = math.max(MIN_SPAN, math.min(WINDOW, now - (since or now - WINDOW)))
  return cost * (1 - refund) / span - (regen or 0)
end

local function trim(list, now)
  while list[1] ~= nil and now - list[1].t > WINDOW do
    table.remove(list, 1)
  end
end

local function expectedRefund(ctx)
  local crit = Read.SpellCrit()
  if crit == nil then
    return 0
  end
  local pct = ns.Values.IlluminationRefund(ctx.snapshot, ctx.settings)
  return crit / 100 * ns.Values.IlluminationChance(ctx.snapshot) * pct / 100
end

-- "Pot 1:12 · Rune ready" for the potions and runes in your bags, or nil.
-- The forecast in combat: mana and max (nil when secret), the net loss per second (nil until known), its
-- label, seconds to empty (nil when not falling or unknown), and whether that outlasts the fight.
local function forecast(ctx, state)
  local mana, max, path = Read.Mana()
  local net, label
  if path ~= nil then
    net, label = Mana.Slope(state.samples, ctx.now, max), Text.MEASURED
  else
    local _, casting = Read.ManaRegen()
    if casting ~= nil and #state.casts > 0 then
      net, label = Mana.Model(state.casts, ctx.now, state.fightStart, casting, expectedRefund(ctx)), Text.MODELLED
    end
  end
  state.path = path or (net and "model") or "none"
  local elapsed = ctx.now - (state.fightStart or ctx.now)
  local goal = math.max(0, ctx.settings.fightMinutes * 60 - elapsed)
  local oom = net ~= nil and mana ~= nil and net > 0 and mana / net or nil
  local outlast
  if net ~= nil then
    outlast = oom == nil or oom >= goal
  end
  return { mana = mana, max = max, net = net, label = label, oom = oom, outlast = outlast }
end

function Mana.Timers(now)
  local parts = {}
  local items = ns.Spells.ITEMS
  if Read.ItemCount(items.manaPotion.id) > 0 then
    local left = Read.ItemCooldown(items.manaPotion.id, now)
    parts[#parts + 1] = string.format(Text.POTION, left == nil and "?" or left > 0 and Text.Time(left) or Text.READY)
  end
  for _, key in ipairs({ "demonicRune", "darkRune" }) do
    if Read.ItemCount(items[key].id) > 0 then
      local left = Read.ItemCooldown(items[key].id, now)
      parts[#parts + 1] = string.format(Text.RUNE, left == nil and "?" or left > 0 and Text.Time(left) or Text.READY)
      break
    end
  end
  return #parts > 0 and table.concat(parts, Text.SEP) or nil
end

ns.Features.Register({
  key = "mana",
  label = Text.MANA,
  needs = { "holyLight" },
  events = { "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_COOLDOWN" },
  state = { samples = {}, casts = {} },
  on = {
    PLAYER_REGEN_DISABLED = function(state, ctx)
      state.samples, state.casts, state.fightStart = {}, {}, ctx.now
    end,
    PLAYER_REGEN_ENABLED = function(state)
      state.fightStart = nil
    end,
    UNIT_SPELLCAST_SUCCEEDED = function(state, ctx, unit, _, spellID)
      spellID = Read.Plain(spellID, "number")
      local cost = unit == "player" and spellID and Read.ManaCost(spellID)
      if cost and cost > 0 then
        state.casts[#state.casts + 1] = { t = ctx.now, cost = cost }
      end
      trim(state.casts, ctx.now)
    end,
  },
  tick = function(state, ctx)
    if ctx.combat ~= true then
      return
    end
    local mana, max = Read.Mana()
    if mana ~= nil then
      state.samples[#state.samples + 1] = { t = ctx.now, mana = mana, max = max }
    end
    trim(state.samples, ctx.now)
    trim(state.casts, ctx.now)
  end,
  icons = function(ctx, state)
    if ctx.combat ~= true or ctx.spec ~= "holy" then
      return {}
    end
    local f = forecast(ctx, state)
    local patch = { show = true, tone = f.outlast == false and "warn" or "info", glow = f.outlast == false or nil }
    if f.oom ~= nil then
      patch.text = Text.Time(f.oom)
    elseif f.mana ~= nil then
      patch.text = string.format(Text.MANA_SHORT, 100 * f.mana / f.max)
    end
    return { mana = patch }
  end,
  view = function(ctx, state)
    if ctx.combat ~= true then
      return {}
    end
    local f = forecast(ctx, state)
    local mana, max, net = f.mana, f.max, f.net
    local rows = {}
    local text
    if net == nil then
      text = mana and string.format(Text.MANA_SAMPLING, 100 * mana / max) or Text.MANA_UNKNOWN
      rows[1] = { text = text, tone = "info", spell = "holyLight", timed = true }
    else
      local percent = mana and string.format(Text.MANA_PERCENT, 100 * mana / max) or Text.MANA_SECRET
      local tail = f.oom and string.format(Text.MANA_OOM, Text.Time(f.oom)) or (net <= 0 and Text.MANA_GAINING or "")
      text = string.format(Text.MANA_LINE, percent, math.floor(-net + 0.5) + 0, tail, f.label)
      rows[1] = { text = text, tone = f.outlast and "ok" or "warn", spell = "holyLight", timed = true }
    end
    local timers = Mana.Timers(ctx.now)
    if timers ~= nil then
      rows[#rows + 1] = { text = timers, tone = "info", timed = true }
    end
    return rows
  end,
  lines = function(ctx, state)
    local pct, source = ns.Values.IlluminationRefund(ctx.snapshot, ctx.settings)
    local lines = { string.format(Text.MANA_PATH_LINE, state.path or "not in combat yet") }
    if Spells.Known(ctx.snapshot, "illumination") then
      local spell = ctx.snapshot.illumination
      lines[#lines + 1] = string.format(Text.ILLUMINATION_LINE, tostring(spell.rank or "?"), tostring(spell.maxRank or "?"), pct, source)
      for _, key in ipairs({ "holyLight", "flash" }) do
        local cost = Spells.Known(ctx.snapshot, key) and Read.ManaCost(ctx.snapshot[key].id)
        if cost then
          lines[#lines + 1] = string.format(Text.ILLUMINATION_REFUND, Spells.Name(key), cost * pct / 100)
        end
      end
    else
      lines[#lines + 1] = string.format(Text.ILLUMINATION_OFF, pct, source)
    end
    return lines
  end,
})
