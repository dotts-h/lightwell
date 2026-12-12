local addonName, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Group = ns.Group
local Features = ns.Features
local Layout = ns.Layout
local Profile = ns.Profile
local Lockdown = ns.Lockdown

-- Lightwell's spine: the class gate, the saved settings (Profile.lua), the spec choice, the spellbook walk on the
-- refresh events, one event frame that routes events to the features and redraws the icon HUD (and the optional
-- text panel) at most every 0.1 s, a 1 s ticker that runs only while a timer shows, and the slash commands. On
-- any class but Paladin it unregisters its one event and does nothing else.
local Core = {}
ns.Core = Core

local COALESCE = 0.1
-- A burst of learn events (one trainer visit fires several) makes one walk 0.2 s after the last, at most 1 s after
-- the first (HealKit Bindings.lua:304 waits 0.2 s after SPELLS_CHANGED for the same reason).
Core.WALK_AFTER = 0.2
Core.WALK_CAP = 1
local NOTICE_FOR = 4

Core.DETECT_EVENTS = {
  SPELLS_CHANGED = true,
  LEARNED_SPELL_IN_SKILL_LINE = true,
  PLAYER_TALENT_UPDATE = true,
  TRAIT_CONFIG_UPDATED = true,
  PLAYER_LEVEL_UP = true,
  PLAYER_ENTERING_WORLD = true,
}
-- Registered once in pcall and dropped at once, only so the report can say whether the client has it (round 3:
-- refused on this client).
Core.PROBE_EVENTS = { "LEARNED_SPELL_IN_TAB", "ACTIVE_TALENT_GROUP_CHANGED" }

Core.BASE_EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE",
  "SPELL_UPDATE_COOLDOWN", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED" }

-- Events about the player only, registered with RegisterUnitEvent.
Core.PLAYER_EVENTS = {
  UNIT_SPELLCAST_SENT = true,
  UNIT_SPELLCAST_SUCCEEDED = true,
  UNIT_INVENTORY_CHANGED = true,
}

local frame = CreateFrame("Frame")
local db
local snapshot
local combat
local groupSet = {}
local pending = false
local ticker
local notice
local alerted = {}
local spec = { name = "prot", rule = 3 }
local walk = { first = nil, last = nil, queued = false }
Core.failedEvents = {}
Core.notes = {}
Core.walks = { count = 0, inCombat = 0 }

local function now()
  return GetTime()
end

-- The spec and profile a draw uses: in combat those the applied record names, so a profile switch never lands
-- mid-fight (Fable R4 settings W4); else the live choice.
function Core.ActiveSpec()
  local record = Layout.Record()
  if Lockdown.InCombat() and record ~= nil then
    return record.spec
  end
  return spec.name
end

function Core.ProfileName()
  local record = Layout.Record()
  if Lockdown.InCombat() and record ~= nil then
    return record.profileName
  end
  return Profile.NameFor(spec.name)
end

function Core.Profile()
  return Profile.Get(Core.ProfileName())
end

-- The families drawn, for features that put a border on the first of a set.
local function members(profile)
  local record = Layout.Record()
  local hidden = (Lockdown.InCombat() and record ~= nil) and record.settings.hidden or profile.hidden
  return Layout.Members(snapshot, hidden)
end

function Core.Context()
  local profile = Core.Profile()
  return {
    now = now(),
    combat = combat,
    snapshot = snapshot,
    settings = profile,
    db = db,
    spec = Core.ActiveSpec(),
    members = members(profile),
    leftOut = ns.Icons.view and ns.Icons.view.plan.leftOut or {},
    healKit = ns.HealKit.Read(),
  }
end

-- Picks the spec (Layout.Choose) from the pin, the talent trees or the spells, and keeps what decided.
function Core.ChooseSpec()
  local points, why = Read.TreePoints()
  spec = { points = points, why = why }
  spec.name, spec.rule = Layout.Choose(snapshot, db.pin, points)
  return spec
end

function Core.Spec()
  return spec
end

-- A short reply to a slash command, shown as a HUD row for a few seconds instead of in chat.
function Core.Notice(text)
  notice = { text = text, expires = now() + NOTICE_FOR }
  Core.Redraw()
end

-- Every new alert key in rows plays the warning sound once, when sound is on.
local function playAlerts(rows, profile)
  local current = {}
  for _, row in ipairs(rows) do
    if row.alert ~= nil then
      current[row.alert] = true
      if not alerted[row.alert] and profile.sound and PlaySound ~= nil and SOUNDKIT ~= nil then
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
  local states = Features.Gate(snapshot, ctx.settings)
  local patches = Features.Patches(ctx, states, Core.notes)
  local shown = ns.Icons.Render({ snapshot = snapshot, profile = ctx.settings, profileName = Core.ProfileName(),
    perSpec = db.perSpec, pin = db.pin, spec = ctx.spec }, patches)
  for _, state in ipairs(states) do
    if state.active and state.feature.view ~= nil then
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
  playAlerts(rows, ctx.settings)
  -- With the text panel off it still shows a slash command's short reply, alone, for a few seconds.
  local panel = {}
  for _, row in ipairs(ctx.settings.text and rows or {}) do
    panel[#panel + 1] = row
  end
  if notice ~= nil and notice.expires > ctx.now then
    panel[#panel + 1] = { text = notice.text, tone = "cue", timed = true }
  else
    notice = nil
  end
  ns.Hud.Render(panel, snapshot)
  local timed = false
  for _, row in ipairs(panel) do
    timed = timed or row.timed == true
  end
  for _, row in ipairs(rows) do
    timed = timed or row.timed == true
  end
  for _, patch in pairs(patches) do
    timed = timed or patch.text ~= nil
  end
  if timed and ticker == nil then
    ticker = C_Timer.NewTicker(1, tick)
  elseif not timed and ticker ~= nil then
    ticker:Cancel()
    ticker = nil
  end
  return rows, shown
end

local function redrawSoon()
  if pending then
    return
  end
  pending = true
  C_Timer.After(COALESCE, Core.Redraw)
end

-- One walk of the spellbook and the per-family check. A walk only reads, so it runs in combat too; the plan and
-- the buttons wait for the layout job after the fight.
function Core.Detect(event)
  local before = db and Core.ProfileName()
  local ok, book = pcall(ns.Book.Read, Spells.byName)
  Core.walks.error = not ok and tostring(book) or nil
  snapshot = Spells.Detect(snapshot, ok and book or nil)
  Core.walks.count = Core.walks.count + 1
  Core.walks.last = { at = now(), event = event or "PLAYER_LOGIN" }
  if Lockdown.InCombat() then
    Core.walks.inCombat = Core.walks.inCombat + 1
  end
  Core.ChooseSpec()
  ns.Panel.Refresh()
  -- A spec change can switch the profile (perSpec): its zoom setting and its feet point follow (Fable R4B M1 W6).
  if before ~= nil and before ~= Core.ProfileName() then
    ns.Zoom.Update()
    ns.Icons.Place(Core.Profile().icons)
  end
  return snapshot
end

local function walkWhenQuiet()
  local at = now()
  if at - walk.last < Core.WALK_AFTER - 1e-6 and at - walk.first < Core.WALK_CAP then
    C_Timer.After(Core.WALK_AFTER - (at - walk.last), walkWhenQuiet)
    return
  end
  walk.queued, walk.first = false, nil
  Core.Detect(walk.event)
  Core.Redraw()
end

function Core.DetectSoon(event)
  local at = now()
  walk.first, walk.last, walk.event = walk.first or at, at, event
  if not walk.queued then
    walk.queued = true
    C_Timer.After(Core.WALK_AFTER, walkWhenQuiet)
  end
end

function Core.Snapshot()
  return snapshot
end

function Core.Db()
  return db
end

function Core.Handle(event, ...)
  if Core.DETECT_EVENTS[event] then
    Core.DetectSoon(event)
  end
  if event == "PLAYER_REGEN_DISABLED" then
    ns.Panel.FlushRelayout()
    combat = true
    ns.Unlock.Lock()
    ns.Panel.StepAside("combat")
  elseif event == "PLAYER_REGEN_ENABLED" then
    combat = false
    Lockdown.Flush()
  elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
    groupSet = Group.Set()
  elseif event == "UNIT_AURA" and not groupSet[(...)] then
    return
  end
  local ctx = Core.Context()
  if event == "UNIT_SPELLCAST_SUCCEEDED" and (...) == "player" then
    ns.Auras.Cast(ctx, select(3, ...))
  elseif event == "UNIT_AURA" and (...) == "player" then
    ns.Auras.Refresh(ctx, select(2, ...))
  end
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
  return ok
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
  for _, event in ipairs(Core.PROBE_EVENTS) do
    if register(event) then
      pcall(frame.UnregisterEvent, frame, event)
    end
  end
end

local COMMANDS = {}

function COMMANDS.report()
  ns.Window.OpenReport(db, ns.Report.Text)
end

-- /lw opens the settings window; /lw options is another name for it.
function COMMANDS.options()
  ns.Panel.Open()
end
COMMANDS[""] = COMMANDS.options

-- /lw unlock: drag mode, out of combat only. /lw lock ends it.
function COMMANDS.unlock()
  local ok, why = ns.Unlock.Unlock()
  Core.Notice(ok and Text.UNLOCKED_NOTICE or why)
end

function COMMANDS.lock()
  Core.Notice(ns.Unlock.Lock() and Text.LOCKED_NOTICE or Text.ALREADY_LOCKED)
end

function COMMANDS.tank(rest)
  if rest == "clear" then
    db.tankName = nil
    return Core.Notice(Text.TANK_CLEARED)
  end
  local name = rest ~= "" and rest or (Read.UnitExists("target") and Read.UnitName("target"))
  if not name then
    return Core.Notice(Text.TANK_USAGE)
  end
  local unit, found = Group.Find(name)
  db.tankName = found or name
  Core.Notice(string.format(unit and Text.TANK_SET or Text.TANK_ABSENT, db.tankName))
end

-- A short reply naming the profile written, with "applies when combat ends" when the secure part had to wait.
local function reply(text, ran)
  text = string.format(Text.IN_PROFILE, text, Core.ProfileName())
  Core.Notice(ran == false and string.format(Text.AFTER_COMBAT, text) or text)
end
Core.Reply = reply

-- Saves a profile value and, when it changes the layout, relayouts through the secure queue.
function Core.SetValue(key, value, layout)
  local kept = Profile.Set(Core.ProfileName(), key, value)
  ns.Zoom.Update()
  local ran = true
  if layout then
    ran = ns.Icons.Relayout()
  end
  Core.Redraw()
  ns.Panel.Refresh()
  return kept, ran
end

-- /lw move <x> <y> moves the icons' feet point; /lw move text <x> <y> moves the text panel.
function COMMANDS.move(rest)
  local panel, rest2 = rest:match("^(text)%s+(.*)$")
  local x, y = (rest2 or rest):match("^(-?%d+)%s+(-?%d+)$")
  if x == nil then
    return Core.Notice(Text.MOVE_USAGE)
  end
  local spot = { x = tonumber(x), y = tonumber(y) }
  if panel then
    db.textPanel = spot
    ns.Hud.Place(spot)
    return Core.Notice(string.format(Text.MOVED, spot.x, spot.y))
  end
  local kept = Core.SetValue("icons", spot, true)
  reply(string.format(Text.MOVED, kept.x, kept.y), ns.Icons.Place(kept))
end

-- Profile operations change many keys at once, so they are refused in combat (Fable R4 settings 2, W4).
local function refusedInCombat()
  if Lockdown.InCombat() then
    Core.Notice(Text.NOT_IN_COMBAT)
    return true
  end
  return false
end
Core.RefusedInCombat = refusedInCombat

function COMMANDS.spec(rest)
  local word = rest:lower()
  if word ~= "holy" and word ~= "prot" and word ~= "auto" then
    return Core.Notice(Text.SPEC_USAGE)
  end
  if refusedInCombat() then
    return
  end
  db.pin = word
  Core.ChooseSpec()
  ns.Zoom.Update()
  ns.Icons.Place(Core.Profile().icons)
  Core.Redraw()
  Core.Notice(string.format(Text.SPEC_SET, word, Text.SPEC_NAMES[spec.name]))
end
COMMANDS.layout = COMMANDS.spec

-- /lw zoom on|off: the HUD follows the camera distance, or keeps the fixed layout. No word: the state.
function COMMANDS.zoom(rest)
  local word = rest:lower()
  if word ~= "on" and word ~= "off" then
    local state = ns.Zoom.Current()
    return Core.Notice(string.format(Text.ZOOM_USAGE, Core.Profile().zoom and Text.ON or Text.OFF, tostring(state.source)))
  end
  local _, ran = Core.SetValue("zoom", word == "on", true)
  reply(word == "on" and Text.ZOOM_ON or Text.ZOOM_OFF, ran)
end

-- /lw click on|off: left-click casts, or the icons are click-through as before round 3.
function COMMANDS.click(rest)
  local word = rest:lower()
  if word ~= "on" and word ~= "off" then
    return Core.Notice(string.format(Text.CLICK_USAGE, Core.Profile().click and Text.ON or Text.OFF))
  end
  local _, ran = Core.SetValue("click", word == "on", true)
  reply(word == "on" and Text.CLICK_ON or Text.CLICK_OFF, ran)
end

-- /lw fade <0.3-1>|off: the out-of-combat opacity. It only feeds the fade of plain frames, so it applies at once,
-- in combat too.
function COMMANDS.fade(rest)
  local word = rest:lower()
  local value = word == "off" and 1 or tonumber(word)
  if value == nil or value ~= value then
    return Core.Notice(string.format(Text.FADE_USAGE, Core.Profile().fade))
  end
  local kept = Core.SetValue("fade", value)
  reply(string.format(Text.FADE_SET, kept), true)
end

-- /lw scale <0.7-1.4>: the icon size. It moves secure buttons, so in combat it waits for the layout job.
function COMMANDS.scale(rest)
  local value = tonumber(rest)
  if value == nil or value ~= value then
    return Core.Notice(string.format(Text.SCALE_USAGE, Core.Profile().scale))
  end
  local kept, ran = Core.SetValue("scale", value, true)
  reply(string.format(Text.SCALE_SET, kept), ran)
end

function COMMANDS.text(rest)
  Core.SetValue("text", rest:lower() == "on")
  ns.Panel.Refresh()
  Core.Notice(Core.Profile().text and Text.TEXT_ON or Text.TEXT_OFF)
end

function COMMANDS.reset()
  if refusedInCombat() then
    return
  end
  Profile.Reset(Core.ProfileName())
  ns.Zoom.Update()
  local ran = ns.Icons.Place(Core.Profile().icons)
  ns.Panel.Refresh()
  Core.Redraw()
  reply(Text.RESET, ran)
end

local SETTABLE = {
  illum = "illuminationRefundPct",
  sanctified = "sanctifiedMaxPct",
  fight = "fightMinutes",
  oathwarn = "oathWarnMinutes",
  warnshort = "warnShort",
  warnlong = "warnLong",
}

-- Clamped to the same range as the settings sliders.
function COMMANDS.set(rest)
  local name, value = rest:match("^(%a+)%s+(%d+%.?%d*)$")
  local key = name and SETTABLE[name:lower()]
  if key == nil then
    return Core.Notice(Text.SET_USAGE)
  end
  local kept = Core.SetValue(key, tonumber(value))
  ns.Panel.Refresh()
  Core.Notice(string.format(Text.SET_DONE, name:lower(), kept))
end

function COMMANDS.sound(rest)
  Core.SetValue("sound", rest == "on")
  ns.Panel.Refresh()
  Core.Notice(Core.Profile().sound and Text.SOUND_ON or Text.SOUND_OFF)
end

function Core.Slash(message)
  local command, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
  local handler = COMMANDS[command:lower()]
  if handler == nil then
    return Core.Notice(Text.HELP)
  end
  handler(rest)
end
Core.COMMANDS = COMMANDS

local function start()
  db = Profile.Load()
  Spells.Localize()
  Core.Detect("PLAYER_LOGIN")
  combat = Read.InCombat()
  groupSet = Group.Set()
  ns.Icons.Build(Core.Profile().icons)
  ns.Zoom.Start(Core.Profile)
  ns.Hud.Build(db)
  ns.Panel.RegisterAddOns()
  registerAll()
  SLASH_LIGHTWELL1 = "/lw"
  SLASH_LIGHTWELL2 = "/lightwell"
  SlashCmdList.LIGHTWELL = Core.Slash
  local _, shown = Core.Redraw()
  print(string.format(Text.LOADED, shown, Text.SPEC_NAMES[spec.name]))
end

-- The freeze is dropped, and one layout job always follows, so every lockdown-off Flush ends with a fresh record
-- (Fable R4B M1 W5).
Lockdown.OnFlush(function()
  Layout.Drop()
  Lockdown.Queue("layout", ns.Icons.Redraw)
end)
Lockdown.AfterFlush(function()
  ns.Panel.ComeBack("combat")
  ns.Panel.Refresh()
end)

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
