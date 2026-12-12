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

-- Each move takes its design time whatever its distance: up in 0.15 s, down in 0.6 s, a hover release in 0.15 s.
local function step(elapsed)
  local moving = false
  for _, fader in pairs(faders) do
    local alpha, target = fader.alpha, fader.target
    if alpha ~= target then
      local duration = alpha < target and Fade.UP or (fader.quick and Fade.UP or Fade.DOWN)
      local move = math.max(math.abs(target - fader.from), 0.01) / duration * elapsed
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
  if hud.holdUntil ~= nil and GetTime() >= hud.holdUntil then
    Fade.Update(hud.fade, GetTime())
    moving = true
  end
  if not moving and hud.holdUntil == nil then
    driver:SetScript("OnUpdate", nil)
    driver.running = nil
  end
end

local function start()
  if driver == nil then
    driver = CreateFrame("Frame")
  end
  if not driver.running then
    driver.running = true
    driver:SetScript("OnUpdate", function(_, elapsed)
      step(elapsed)
    end)
  end
end

local function snap(fader, alpha)
  fader.alpha, fader.from = alpha, alpha
  pcall(fader.region.SetAlpha, fader.region, alpha)
end

-- Registers or refreshes one faded region. fields: state, glow, warn, hover.
function Fade.Track(key, region, fields)
  local fader = faders[key]
  if fader == nil or fader.region ~= region then
    fader = { region = region, new = true }
    faders[key] = fader
  end
  local state = fields.state or 1
  fader.changed = fader.changed or (fader.state ~= nil and fader.state ~= state)
  fader.state, fader.glow, fader.warn, fader.hover = state, fields.glow, fields.warn, fields.hover
end

function Fade.Untrack(key)
  faders[key] = nil
end

-- A living attackable target lifts the whole HUD.
local function attackable()
  return Read.UnitExists("target") and Read.CanAttack("target") and not Read.Dead("target")
end

-- Recomputes every target and starts the driver when any alpha must move or a hold must end. A new region, or one
-- whose state changed (a button going dim), snaps to its target, so a dead button never looks live (Fable R4B M2
-- B2); only a change of the HUD factor eases.
function Fade.Update(fade, now)
  fade = fade or 0.4
  local combat = Lockdown.InCombat()
  local target = not combat and attackable()
  local hudReason = combat and "combat" or (Fade.unlocked and "unlocked") or (target and "target") or nil
  if hudReason ~= nil then
    hud.lastFull = now
  end
  local holding = hudReason == nil and hud.lastFull ~= nil and now - hud.lastFull < Fade.HOLD
  hud.fade = fade
  hud.reason = hudReason or (holding and "hold") or "idle"
  hud.factor = hud.reason == "idle" and fade or 1
  hud.holdUntil = nil
  local any = false
  for _, fader in pairs(faders) do
    local lastFull = math.max(fader.lastFull or -math.huge, hud.lastFull or -math.huge)
    local goal, reason = Fade.Target({ combat = combat, target = target, unlocked = Fade.unlocked, fade = fade, state = fader.state,
      glow = fader.glow, warn = fader.warn, hover = fader.hover, lastFull = lastFull > -math.huge and lastFull or nil, now = now })
    if reason == "glow" or reason == "warn" then
      fader.lastFull = now
    end
    if reason == "hold" then
      local ends = lastFull + Fade.HOLD
      hud.holdUntil = math.min(hud.holdUntil or ends, ends)
    end
    -- Hover skips the hold and ramps down quickly, until the alpha arrives (no trail of bright icons).
    fader.quick = reason == "idle" and (fader.reason == "hover" or (fader.quick and fader.alpha ~= goal)) or nil
    if fader.target ~= goal then
      fader.from = fader.alpha
    end
    fader.reason, fader.target = reason, goal
    if fader.new or fader.changed then
      snap(fader, goal)
      fader.new, fader.changed = nil, nil
    end
    any = any or fader.alpha ~= goal
  end
  if any or hud.holdUntil ~= nil then
    start()
  end
end

function Fade.Lines()
  return { string.format(Text.FADE_LINE, hud.fade or 0, hud.factor, Text.FADE_REASONS[hud.reason] or hud.reason) }
end
