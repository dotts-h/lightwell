local addonName, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Group = ns.Group
local Features = ns.Features

-- Lightwell's spine: the class gate, the saved settings, one event frame that routes events to the
-- features and redraws the HUD at most every 0.1 s, a 1 s ticker that runs only while a timer shows,
-- and the slash commands. On any class but Paladin it unregisters its one event and does nothing else.
local Core = {}
ns.Core = Core

local SCHEMA = 1
local COALESCE = 0.1
local NOTICE_FOR = 4

Core.DEFAULTS = {
  sound = false,
  oathWarnMinutes = 5,
  fightMinutes = 8,
  illuminationRefundPct = 50,
  sanctifiedMaxPct = 60,
  hud = { x = 0, y = -160 },
  report = { x = 0, y = 40 },
  options = { x = 300, y = 40 },
}

Core.DETECT_EVENTS = {
  SPELLS_CHANGED = true,
  LEARNED_SPELL_IN_TAB = true,
  LEARNED_SPELL_IN_SKILL_LINE = true,
  PLAYER_TALENT_UPDATE = true,
  TRAIT_CONFIG_UPDATED = true,
  PLAYER_LEVEL_UP = true,
}

Core.BASE_EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE" }

-- Events about the player only, registered with RegisterUnitEvent.
Core.PLAYER_EVENTS = {
  UNIT_SPELLCAST_SENT = true,
  UNIT_SPELLCAST_SUCCEEDED = true,
  UNIT_INVENTORY_CHANGED = true,
}

local frame = CreateFrame("Frame")
local settings
local snapshot
local combat
local groupSet = {}
local pending = false
local ticker
local notice
local alerted = {}
Core.failedEvents = {}
Core.notes = {}

local function now()
  return GetTime()
end

local function copyDefaults(target, defaults)
  for key, value in pairs(defaults) do
    if type(value) == "table" then
      if type(target[key]) ~= "table" then
        target[key] = {}
      end
      copyDefaults(target[key], value)
    elseif type(target[key]) ~= type(value) then
      target[key] = value
    end
  end
end

local function loadSettings()
  if type(LightwellDB) ~= "table" then
    LightwellDB = {}
  end
  local db = LightwellDB
  db.schema = SCHEMA
  if type(db.features) ~= "table" then
    db.features = {}
  end
  copyDefaults(db, Core.DEFAULTS)
  if db.tankName ~= nil and type(db.tankName) ~= "string" then
    db.tankName = nil
  end
  return db
end

function Core.Context()
  return {
    now = now(),
    combat = combat,
    snapshot = snapshot,
    settings = settings,
    healKit = ns.HealKit.Read(),
  }
end

-- A short reply to a slash command, shown as a HUD row for a few seconds instead of in chat.
function Core.Notice(text)
  notice = { text = text, expires = now() + NOTICE_FOR }
  Core.Redraw()
end

-- Every new alert key in rows plays the warning sound once, when sound is on.
local function playAlerts(rows)
  local current = {}
  for _, row in ipairs(rows) do
    if row.alert ~= nil then
      current[row.alert] = true
      if not alerted[row.alert] and settings.sound and PlaySound ~= nil and SOUNDKIT ~= nil then
        pcall(PlaySound, SOUNDKIT.RAID_WARNING)
      end
    end
  end
  alerted = current
end

local function tick()
  local ctx = Core.Context()
  for _, feature in ipairs(Features.list) do
    if feature.tick ~= nil then
      feature.tick(feature.state, ctx)
    end
  end
  Core.Redraw()
end

function Core.Redraw()
  pending = false
  local ctx = Core.Context()
  local rows = {}
  for _, state in ipairs(Features.Gate(snapshot, settings)) do
    if state.active then
      local ok, list = pcall(state.feature.view, ctx, state.feature.state)
      if ok then
        for _, row in ipairs(list) do
          rows[#rows + 1] = row
        end
      else
        Core.notes[state.feature.key] = tostring(list)
      end
    end
  end
  if notice ~= nil and notice.expires > ctx.now then
    rows[#rows + 1] = { text = notice.text, tone = "cue", timed = true }
  else
    notice = nil
  end
  playAlerts(rows)
  ns.Hud.Render(rows, snapshot)
  local timed = false
  for _, row in ipairs(rows) do
    timed = timed or row.timed == true
  end
  if timed and ticker == nil then
    ticker = C_Timer.NewTicker(1, tick)
  elseif not timed and ticker ~= nil then
    ticker:Cancel()
    ticker = nil
  end
  return rows
end

local function redrawSoon()
  if pending then
    return
  end
  pending = true
  C_Timer.After(COALESCE, Core.Redraw)
end

function Core.Detect()
  snapshot = Spells.Detect(snapshot)
  return snapshot
end

function Core.Snapshot()
  return snapshot
end

function Core.Settings()
  return settings
end

function Core.Handle(event, ...)
  if Core.DETECT_EVENTS[event] then
    Core.Detect()
  elseif event == "PLAYER_REGEN_DISABLED" then
    combat = true
  elseif event == "PLAYER_REGEN_ENABLED" then
    combat = false
  elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
    groupSet = Group.Set()
  elseif event == "UNIT_AURA" and not groupSet[(...)] then
    return
  end
  local ctx = Core.Context()
  for _, feature in ipairs(Features.list) do
    local handler = feature.on[event]
    if handler ~= nil then
      handler(feature.state, ctx, ...)
    end
  end
  redrawSoon()
end

local function register(event)
  local ok
  if Core.PLAYER_EVENTS[event] then
    ok = pcall(frame.RegisterUnitEvent, frame, event, "player")
  else
    ok = pcall(frame.RegisterEvent, frame, event)
  end
  if not ok then
    Core.failedEvents[#Core.failedEvents + 1] = event
  end
end

local function registerAll()
  local seen = {}
  local events = {}
  for _, list in ipairs({ Core.BASE_EVENTS, Features.Events() }) do
    for _, event in ipairs(list) do
      events[#events + 1] = event
    end
  end
  for event in pairs(Core.DETECT_EVENTS) do
    events[#events + 1] = event
  end
  table.sort(events)
  for _, event in ipairs(events) do
    if not seen[event] then
      seen[event] = true
      register(event)
    end
  end
end

local COMMANDS = {}

function COMMANDS.report()
  ns.Window.OpenReport(settings, ns.Report.Text)
end
COMMANDS[""] = COMMANDS.report

function COMMANDS.options()
  ns.Options.Open(settings)
end

function COMMANDS.tank(rest)
  if rest == "clear" then
    settings.tankName = nil
    return Core.Notice(Text.TANK_CLEARED)
  end
  local name = rest ~= "" and rest or (Read.UnitExists("target") and Read.UnitName("target"))
  if not name then
    return Core.Notice(Text.TANK_USAGE)
  end
  local unit, found = Group.Find(name)
  settings.tankName = found or name
  Core.Notice(string.format(unit and Text.TANK_SET or Text.TANK_ABSENT, settings.tankName))
end

function COMMANDS.move(rest)
  local x, y = rest:match("^(-?%d+)%s+(-?%d+)$")
  if x == nil then
    return Core.Notice(Text.MOVE_USAGE)
  end
  settings.hud = { x = tonumber(x), y = tonumber(y) }
  ns.Hud.Place(settings.hud)
  Core.Notice(string.format(Text.MOVED, tonumber(x), tonumber(y)))
end

function COMMANDS.reset()
  for key in pairs(settings) do
    settings[key] = nil
  end
  copyDefaults(settings, Core.DEFAULTS)
  settings.schema, settings.features = SCHEMA, {}
  ns.Hud.Place(settings.hud)
  ns.Options.Refresh()
  Core.Notice(Text.RESET)
end

local SETTABLE = {
  illum = "illuminationRefundPct",
  sanctified = "sanctifiedMaxPct",
  fight = "fightMinutes",
  oathwarn = "oathWarnMinutes",
}

-- Clamped to the same range as the options steppers.
function COMMANDS.set(rest)
  local name, value = rest:match("^(%a+)%s+(%d+%.?%d*)$")
  local key = name and SETTABLE[name:lower()]
  if key == nil then
    return Core.Notice(Text.SET_USAGE)
  end
  value = tonumber(value)
  for _, number in ipairs(ns.Options.NUMBERS) do
    if number.key == key then
      value = math.max(number.min, math.min(number.max, value))
    end
  end
  settings[key] = value
  ns.Options.Refresh()
  Core.Notice(string.format(Text.SET_DONE, name:lower(), value))
end

function COMMANDS.sound(rest)
  settings.sound = rest == "on"
  ns.Options.Refresh()
  Core.Notice(settings.sound and Text.SOUND_ON or Text.SOUND_OFF)
end

function Core.Slash(message)
  local command, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
  local handler = COMMANDS[command:lower()]
  if handler == nil then
    return Core.Notice(Text.HELP)
  end
  handler(rest)
end

local function start()
  settings = loadSettings()
  Spells.Localize()
  Core.Detect()
  combat = Read.InCombat()
  groupSet = Group.Set()
  ns.Hud.Build(settings)
  registerAll()
  SLASH_LIGHTWELL1 = "/lw"
  SLASH_LIGHTWELL2 = "/lightwell"
  SlashCmdList.LIGHTWELL = Core.Slash
  print(Text.LOADED)
  Core.Redraw()
end

frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    frame:UnregisterEvent("PLAYER_LOGIN")
    if Read.Class() == "PALADIN" then
      start()
    end
    return
  end
  Core.Handle(event, ...)
end)
frame:RegisterEvent("PLAYER_LOGIN")
Core.name = addonName
