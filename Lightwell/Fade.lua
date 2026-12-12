local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Lockdown = ns.Lockdown

-- The out-of-combat fade (docs/DESIGN-R4.md, Fade rules). One pure function, Fade.Target, decides the alpha of every
-- faded region: each icon's drawing frame, the +N markers and the trackers' drawing frames. Nothing else writes
-- those alphas. An OnUpdate script on one plain, mouse-off driver frame eases each alpha to its target and stops
-- once all have arrived. It never touches a button or the root, so it needs no lockdown and runs in combat too.
local Fade = {}
ns.Fade = Fade

Fade.UP = 0.15
Fade.DOWN = 0.6
Fade.HOLD = 3

local faders = {}
local driver
local hud = { factor = 1, reason = "combat" }

-- The target alpha: min(state alpha, factor). input: combat, target (a living attackable target), unlocked, fade,
-- state (1, or 0.5 when dimmed), glow, warn (a buff timer in its warn window), hover, lastFull (the last time a reason
-- other than hover held), now. Returns the target and the reason ("combat", "target", "unlocked", "glow", "warn",
-- "hover", "hold" or "idle").
function Fade.Target(input)
  local reason
  if input.combat then
    reason = "combat"
  elseif input.unlocked then
    reason = "unlocked"
  elseif input.target then
    reason = "target"
  elseif input.glow then
    reason = "glow"
  elseif input.warn then
    reason = "warn"
  elseif input.hover then
    reason = "hover"
  elseif input.lastFull ~= nil and input.now - input.lastFull < Fade.HOLD then
    reason = "hold"
  end
  local factor = reason ~= nil and 1 or input.fade
  return math.min(input.state, factor), reason or "idle"
end

local function step(elapsed)
  local moving = false
  for _, fader in pairs(faders) do
    local alpha, target = fader.alpha, fader.target
    if alpha ~= target then
      local rate = alpha < target and 1 / Fade.UP or (fader.quick and 1 / Fade.UP or 1 / Fade.DOWN)
      local move = rate * elapsed
      if math.abs(target - alpha) <= move then
        alpha = target
      else
        alpha = alpha + (alpha < target and move or -move)
        moving = true
      end
      fader.alpha = alpha
      pcall(fader.region.SetAlpha, fader.region, alpha)
    end
  end
  if not moving then
    driver:SetScript("OnUpdate", nil)
    driver.running = nil
  end
end

local function start()
  if driver == nil then
    driver = CreateFrame("Frame", nil, UIParent)
  end
  if not driver.running then
    driver.running = true
    driver:SetScript("OnUpdate", function(_, elapsed)
      step(elapsed)
    end)
  end
end

-- Registers or refreshes one faded region. fields: state, glow, warn, hover.
function Fade.Track(key, region, fields)
  local fader = faders[key]
  if fader == nil or fader.region ~= region then
    fader = { region = region, alpha = 1 }
    faders[key] = fader
    pcall(region.SetAlpha, region, 1)
  end
  fader.state, fader.glow, fader.warn, fader.hover = fields.state or 1, fields.glow, fields.warn, fields.hover
end

function Fade.Untrack(key)
  faders[key] = nil
end

-- A living attackable target lifts the whole HUD.
local function attackable()
  return Read.UnitExists("target") and Read.CanAttack("target") and not Read.Dead("target")
end

-- Recomputes every target from the fade value and starts the driver when any alpha must move.
function Fade.Update(fade, now)
  local combat = Lockdown.InCombat()
  local target = not combat and attackable()
  hud.fade, hud.factor, hud.reason = fade, 1, combat and "combat" or (Fade.unlocked and "unlocked") or (target and "target") or nil
  if hud.reason == nil then
    hud.factor, hud.reason = fade, "idle"
  end
  local any = false
  for _, fader in pairs(faders) do
    local goal, reason = Fade.Target({ combat = combat, target = target, unlocked = Fade.unlocked, fade = fade, state = fader.state,
      glow = fader.glow, warn = fader.warn, hover = fader.hover, lastFull = fader.lastFull, now = now })
    if reason ~= "hover" and reason ~= "hold" and reason ~= "idle" then
      fader.lastFull = now
    end
    -- Hover skips the hold and ramps down quickly, until the alpha arrives (no trail of bright icons).
    fader.quick = reason == "idle" and (fader.reason == "hover" or (fader.quick and fader.alpha ~= goal)) or nil
    fader.reason, fader.target = reason, goal
    any = any or fader.alpha ~= goal
  end
  if any then
    start()
  end
end

function Fade.Lines()
  return { string.format(Text.FADE_LINE, hud.fade or 0, hud.factor, Text.FADE_REASONS[hud.reason] or hud.reason) }
end
