local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Lockdown = ns.Lockdown
local Profile = ns.Profile
local Families = ns.Families
local Groups = ns.Groups
local Window = ns.Window

-- The /lw settings window (docs/DESIGN-R4.md, Settings panel): four pages, Spells, Display, Layout and Profiles,
-- each changing the profile in use. Every change is saved at once; a layout change made in a fight shows in a red
-- pending line and applies when the fight ends. Plain frames only, so it opens and works in combat. Every control
-- that takes the mouse comes from Window.lua. The game's Options > AddOns list gets a short entry with a button
-- that opens this window.
local Panel = {}
ns.Panel = Panel

Panel.PAGES = { "spells", "display", "layout", "profiles" }
Panel.WIDTH, Panel.HEIGHT = 440, 460
Panel.CONFIRM_FOR = 3
Panel.NUDGES = {
  { label = "<", x = -10, y = 0 },
  { label = ">", x = 10, y = 0 },
  { label = "^", x = 0, y = 10 },
  { label = "v", x = 0, y = -10 },
}
Panel.COALESCE = 0.2
Panel.SIDE_ORDER = { "left", "right", "under" }

local frame
local pages = {}
local holders = {}
local tabs = {}
local controls = {}
local current = "spells"
local stepped = {}
local confirm = {}
local relayoutQueued = false
local addOns = "missing"
local broken

local function core()
  return ns.Core
end

local function profile()
  return core().Profile()
end

local function inCombat()
  return Lockdown.InCombat()
end

local function say(text)
  if frame ~= nil then
    frame.status:SetText(text or "")
  end
end
Panel.Say = say

local function add(page, control)
  controls[#controls + 1] = control
  control.page = page
  return control
end

-- A slider drag out of combat relayouts at most every 0.2 s; the call is trailing, so the last value lands
-- (Fable R4 settings N3, settings 2 N2).
local function relayoutNow()
  if not relayoutQueued then
    return
  end
  relayoutQueued = false
  ns.Icons.Relayout()
  core().Redraw()
  Panel.Refresh()
end

local function relayoutSoon()
  if relayoutQueued then
    return
  end
  relayoutQueued = true
  C_Timer.After(Panel.COALESCE, relayoutNow)
end

-- A fight that starts inside the coalesce window gets the relayout first, so the record it freezes on is the one
-- the buttons were placed by (Fable R4B M3 W3). In lockdown already, the layout job simply waits.
function Panel.FlushRelayout()
  relayoutNow()
end

-- Saves a value in the profile in use. layout: it moves buttons, so it goes through the layout job (and waits in
-- combat); coalesce: a slider's relayout is coalesced out of combat.
local function set(key, value, layout, coalesce)
  Profile.Set(core().ProfileName(), key, value)
  ns.Zoom.Update()
  if layout and coalesce and not inCombat() then
    relayoutSoon()
  elseif layout then
    ns.Icons.Relayout()
  end
  core().Redraw()
  Panel.Refresh()
end

-- A second click within 3 s confirms, so no StaticPopup is needed.
local function confirmed(key)
  local now = GetTime()
  if confirm[key] ~= nil and now - confirm[key] <= Panel.CONFIRM_FOR then
    confirm[key] = nil
    return true
  end
  confirm[key] = now
  say(Text.CONFIRM)
  return false
end

-- Refused in combat: a profile operation changes many keys at once (Fable R4 settings 2, W4).
local function refused()
  if inCombat() then
    say(Text.NOT_IN_COMBAT)
    return true
  end
  return false
end

local function label(parent, text, font, x, y)
  local region = Window.Label(parent, text, font or "GameFontNormal")
  region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  return region
end

local function button(parent, text, x, y, onClick, width)
  local region = Window.Button(parent, text, onClick)
  region:SetSize(width or 96, 22)
  region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  return region
end

local function percent(value)
  return string.format("%d%%", math.floor(value * 100 + 0.5))
end

-- The layout keys a change waits on, named, from the saved profile and the record the HUD is frozen on.
local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then
    return a == b
  end
  for key, value in pairs(a) do
    if not same(value, b[key]) then
      return false
    end
  end
  for key in pairs(b) do
    if a[key] == nil then
      return false
    end
  end
  return true
end

function Panel.Pending()
  local record = ns.Layout.Record()
  if not inCombat() or record == nil then
    return {}
  end
  local names = {}
  local saved = Profile.Get(record.profileName)
  if Profile.NameFor(core().Spec().name) ~= record.profileName then
    names[#names + 1] = Text.PENDING_NAMES.profile
  end
  for _, key in ipairs(ns.Layout.FROZEN_KEYS) do
    local was, now = record.settings[key], saved[key]
    if key == "hidden" then
      for id in pairs(now) do
        if not was[id] and Families.byId[id] ~= nil then
          names[#names + 1] = string.format(Text.PENDING_HIDE, ns.Spells.Name(id))
        end
      end
      for id in pairs(was) do
        if not now[id] and Families.byId[id] ~= nil then
          names[#names + 1] = string.format(Text.PENDING_SHOW, ns.Spells.Name(id))
        end
      end
    elseif key == "place" then
      for _, group in ipairs(Groups.PRIORITY) do
        if was[group] ~= now[group] then
          names[#names + 1] = string.format(Text.PENDING_PLACE, Groups.LABEL_NAMES[group])
        end
      end
    elseif not same(was, now) then
      names[#names + 1] = Text.PENDING_NAMES[key]
    end
  end
  return names
end

-- The clock mark on a control whose key waits for the end of combat, right of the control (or of a check box's label).
local function marked(control, key, anchor)
  control.waitKey = key
  control.clock = Window.Label(control, Text.CLOCK_MARK, "GameFontNormalSmall", { 1, 0.3, 0.2 })
  control.clock:SetPoint("LEFT", anchor or control, "RIGHT", 6, 0)
  control.clock:Hide()
  Window.Tip(control, function()
    return control.clock:IsShown() and Text.APPLIES_AFTER or nil
  end)
  return control
end

local function waiting(key)
  local record = ns.Layout.Record()
  if not inCombat() or record == nil or key == nil then
    return false
  end
  return not same(record.settings[key], Profile.Get(record.profileName)[key])
end

-- Spells ----------------------------------------------------------------------------------------------------------

local SPELL_GROUPS = {
  { group = "auras", header = Text.LABEL_AURAS },
  { group = "buffs", header = Text.LABEL_BUFFS },
  { group = "heals", header = Text.LABEL_HEALS },
  { header = Text.LABEL_UTILITIES },
  { group = "strike", sub = Text.STRIP_STRIKE },
  { group = "guard", sub = Text.STRIP_GUARD },
}

-- Every family you know that has a group, hidden or not, by group in slot order.
function Panel.SpellRows(snapshot)
  local rows = {}
  local members = ns.Layout.Members(snapshot, nil)
  for _, entry in ipairs(SPELL_GROUPS) do
    rows[#rows + 1] = { header = entry.header, sub = entry.sub }
    for _, key in ipairs(entry.group and members[entry.group] or {}) do
      rows[#rows + 1] = { key = key }
    end
  end
  return rows
end

local function spellText(key, snapshot)
  local spell = snapshot[key] or {}
  if spell.rank ~= nil then
    return string.format(Text.SPELL_RANK, ns.Spells.Name(key), spell.rank)
  end
  return ns.Spells.Name(key)
end

local function buildSpells(page)
  page.scroll = Window.Scroll(page)
  page.scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 10, -10)
  page.scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -28, 40)
  page.rows = {}
  page.showAll = marked(Window.Button(page, Text.SHOW_ALL, function()
    set("hidden", {}, true)
  end), "hidden")
  page.showAll:SetSize(110, 22)
  page.showAll:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 10, 8)
  add(page, page.showAll)
  page.refresh = function()
    local snapshot = core().Snapshot()
    local rows = Panel.SpellRows(snapshot)
    local child = page.scroll.child
    for index, data in ipairs(rows) do
      local row = page.rows[index]
      if row == nil then
        row = {}
        row.text = Window.Label(child, "", "GameFontNormal")
        row.check = Window.Check(child, "", function()
          return row.key ~= nil and not profile().hidden[row.key]
        end, function(on)
          local hidden = Profile.Copy(profile().hidden)
          hidden[row.key] = (not on) or nil
          set("hidden", hidden, true)
        end)
        row.icon = child:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        page.rows[index] = row
      end
      local y = -(index - 1) * 22
      row.key = data.key
      if data.key ~= nil then
        row.text:Hide()
        row.check:ClearAllPoints()
        row.check:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT", row.check, "RIGHT", 2, 0)
        row.icon:SetTexture(Read.SpellTexture(snapshot[data.key] and snapshot[data.key].id or 0))
        row.icon:Show()
        row.check.label:ClearAllPoints()
        row.check.label:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
        row.check.label:SetText(spellText(data.key, snapshot))
        row.check.refresh()
        row.check:Show()
      else
        row.check:Hide()
        row.icon:Hide()
        row.text:SetFontObject(data.header and "GameFontNormal" or "GameFontHighlightSmall")
        row.text:SetText(data.header or data.sub)
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", child, "TOPLEFT", data.header and 0 or 8, y - 4)
        row.text:Show()
      end
    end
    for index = #rows + 1, #page.rows do
      page.rows[index].check:Hide()
      page.rows[index].icon:Hide()
      page.rows[index].text:Hide()
    end
    child:SetHeight(#rows * 22)
    page.count = #rows
  end
end

-- Display ---------------------------------------------------------------------------------------------------------

local function slider(page, key, x, y, format, layout)
  local number = Profile.Number(key)
  local control = Window.Slider(page, number, function()
    return profile()[key]
  end, function(value)
    set(key, value, layout, true)
  end, format)
  control:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
  if layout then
    marked(control, key)
  end
  return add(page, control)
end

local function check(page, text, x, y, get, write)
  local control = Window.Check(page, text, get, write)
  control:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
  return add(page, control)
end

local function buildDisplay(page)
  local y = -10
  slider(page, "fade", 10, y, function(value)
    return value >= 1 and string.format(Text.SLIDER_FADE, Text.NO_FADE) or string.format(Text.SLIDER_FADE, percent(value))
  end)
  y = y - 28
  slider(page, "scale", 10, y, function(value)
    return string.format(Text.SLIDER_SCALE, percent(value))
  end, true)
  y = y - 30
  check(page, Text.OPT_LABELS, 10, y, function()
    return profile().labels
  end, function(on)
    set("labels", on)
  end)
  y = y - 24
  local zoom = check(page, Text.OPT_ZOOM, 10, y, function()
    return profile().zoom
  end, function(on)
    set("zoom", on, true)
  end)
  marked(zoom, "zoom", zoom.label)
  y = y - 24
  local clickBox = check(page, Text.OPT_CLICK, 10, y, function()
    return profile().click
  end, function(on)
    set("click", on, true)
  end)
  marked(clickBox, "click", clickBox.label)
  y = y - 30
  label(page, Text.OPT_DIVIDER, "GameFontNormal", 10, y)
  y = y - 20
  for _, feature in ipairs(ns.Features.list) do
    check(page, feature.label, 10, y, function()
      return profile().features[feature.key] ~= false
    end, function(on)
      local features = Profile.Copy(profile().features)
      features[feature.key] = on
      set("features", features, feature.kind == "layout")
    end)
    y = y - 22
  end
  check(page, Text.OPT_TEXT, 10, y, function()
    return profile().text
  end, function(on)
    set("text", on)
  end)
  y = y - 22
  check(page, Text.OPT_SOUND, 10, y, function()
    return profile().sound
  end, function(on)
    set("sound", on)
  end)
  y = y - 26
  for _, number in ipairs(Profile.NUMBERS) do
    if number.label ~= nil then
      slider(page, number.key, 10, y, function(value)
        return string.format(number.label, value)
      end)
      y = y - 26
    end
  end
  page.height = -y + 10
end

-- Layout ----------------------------------------------------------------------------------------------------------

-- The groups on each side after the profile's placement is checked, inner to outer.
local function sides()
  local resolved = Groups.Place(profile().place, Profile.PLACE)
  return resolved
end

-- Whether group can move to side: at most three groups on a side and two under.
function Panel.Room(group, side)
  local count = 0
  for other, where in pairs(sides()) do
    if other ~= group and where == side then
      count = count + 1
    end
  end
  return count < Groups.SIDE_LIMIT[side]
end

-- One line per side: what fits there, from the live plan.
function Panel.FitLines()
  local view = ns.Layout.Live({ snapshot = core().Snapshot(), profile = profile(), profileName = core().ProfileName() })
  local lines = {}
  for _, side in ipairs(Panel.SIDE_ORDER) do
    local parts, over = {}, false
    for _, group in ipairs(Groups.PRIORITY) do
      local entry = view.plan.groups[group]
      if entry ~= nil and entry.side == side then
        local per = entry.kind == "columns" and Groups.PER_COLUMN or Groups.PER_LINE
        local wanted = #view.members[group]
        local room = entry.capacity * per
        if wanted > room or #entry.overflow > 0 then
          over = true
          parts[#parts + 1] = string.format(Text.FIT_OVER, Groups.LABEL_NAMES[group], wanted, room, #entry.overflow)
        else
          parts[#parts + 1] = string.format(Text.FIT_PART, Groups.LABEL_NAMES[group], wanted, room)
        end
      end
    end
    lines[#lines + 1] = { text = string.format(Text.FIT_SIDE, Text.SIDE_NAMES[side], #parts > 0 and table.concat(parts, Text.THEN)
      or Text.NONE), over = over }
  end
  return lines
end

local function buildLayout(page)
  local y = -10
  label(page, Text.LAYOUT_WHERE, "GameFontNormal", 10, y)
  y = y - 22
  page.place = {}
  for _, group in ipairs({ "auras", "buffs", "heals", "strike", "guard" }) do
    label(page, Groups.LABEL_NAMES[group], "GameFontHighlight", 10, y - 4)
    page.place[group] = {}
    for index, side in ipairs(Panel.SIDE_ORDER) do
      local choice = button(page, Text.SIDE_NAMES[side], 140 + (index - 1) * 74, y, function()
        if profile().place[group] == side then
          return
        end
        if not Panel.Room(group, side) then
          return say(string.format(Text.SIDE_FULL, Text.SIDE_NAMES[side], side == "under" and Text.TWO or Text.THREE))
        end
        local place = Profile.Copy(profile().place)
        place[group] = side
        set("place", place, true)
        say("")
      end, 70)
      page.place[group][side] = choice
    end
    page.placeClock = page.placeClock or {}
    page.placeClock[group] = Window.Label(page, Text.CLOCK_MARK, "GameFontNormalSmall", { 1, 0.3, 0.2 })
    page.placeClock[group]:SetPoint("LEFT", page.place[group].under, "RIGHT", 4, 0)
    page.placeClock[group]:Hide()
    y = y - 26
  end
  page.fits = {}
  for index = 1, #Panel.SIDE_ORDER do
    page.fits[index] = label(page, "", "GameFontHighlightSmall", 10, y)
    y = y - 16
  end
  y = y - 6
  slider(page, "gap", 10, y, function(value)
    return string.format(Text.SLIDER_GAP, value)
  end, true)
  y = y - 28
  slider(page, "zone", 10, y, function(value)
    return string.format(Text.SLIDER_ZONE, percent(value))
  end, true)
  y = y - 32
  page.position = label(page, "", "GameFontHighlight", 10, y - 4)
  page.unlock = button(page, Text.UNLOCK_DRAG, 160, y, function()
    local ok, why = ns.Unlock.Unlock()
    if not ok then
      say(why)
    end
  end, 120)
  page.center = add(page, marked(button(page, Text.CENTER, 290, y, function()
    set("icons", { x = 0, y = Profile.ICONS.y.default }, true)
    ns.Icons.Place(profile().icons)
  end, 80), "icons"))
  y = y - 28
  for index, nudge in ipairs(Panel.NUDGES) do
    button(page, nudge.label, 10 + (index - 1) * 34, y, function()
      local icons = profile().icons
      set("icons", { x = icons.x + nudge.x, y = icons.y + nudge.y }, true)
      ns.Icons.Place(profile().icons)
    end, 30)
  end
  y = y - 32
  page.reset = button(page, Text.RESET_LAYOUT, 10, y, function()
    if refused() or not confirmed("layout") then
      return
    end
    Profile.ResetLayout(core().ProfileName())
    ns.Zoom.Update()
    ns.Icons.Place(profile().icons)
    ns.Icons.Relayout()
    core().Redraw()
    say(Text.LAYOUT_RESET_DONE)
    Panel.Refresh()
  end, 120)
  y = y - 30
  local note = label(page, Text.LAYOUT_NOTE, "GameFontHighlightSmall", 10, y)
  note:SetWidth(Panel.WIDTH - 60)
  page.height = -y + 40
  page.refresh = function()
    local resolved = sides()
    local record = ns.Layout.Record()
    for group, choices in pairs(page.place) do
      for side, choice in pairs(choices) do
        Window.Lit(choice, resolved[group] == side)
        Window.Dim(choice, resolved[group] ~= side and not Panel.Room(group, side))
      end
      local waits = inCombat() and record ~= nil and record.settings.place[group] ~= profile().place[group]
      if waits then
        page.placeClock[group]:Show()
      else
        page.placeClock[group]:Hide()
      end
    end
    for index, line in ipairs(Panel.FitLines()) do
      page.fits[index]:SetText(line.text)
      local color = line.over and { 1, 0.5, 0.1 } or { 0.9, 0.9, 0.9 }
      page.fits[index]:SetTextColor(color[1], color[2], color[3])
    end
    page.position:SetText(string.format(Text.POSITION, profile().icons.x, profile().icons.y))
    Window.Dim(page.unlock, inCombat())
  end
end

-- Profiles --------------------------------------------------------------------------------------------------------

-- GetActiveTalentGroup and GetNumTalentGroups are UNVERIFIED-IN-CLIENT: probe only, in pcall.
local function probe(name)
  local fn = rawget(_G, name)
  if type(fn) ~= "function" then
    return Text.MISSING
  end
  local ok, value = pcall(fn)
  return tostring(ok and Read.Plain(value, "number") or "?")
end

local function talentGroups()
  return probe("GetActiveTalentGroup"), probe("GetNumTalentGroups")
end
Panel.TalentGroups = talentGroups

local function specLine()
  local spec = core().Spec()
  local points = spec.points and string.format("%d/%d/%d", spec.points[1], spec.points[2], spec.points[3]) or Text.UNREADABLE
  local db = core().Db()
  local who = db.pin == "auto" and Text.SPEC_AUTO or Text.SPEC_PINNED
  return string.format(Text.SPEC_LINE, who, Text.SPEC_NAMES[spec.name] or tostring(spec.name), points)
end

local function buildProfiles(page)
  local y = -10
  page.perSpec = add(page, Window.Check(page, Text.PER_SPEC, function()
    return core().Db().perSpec
  end, function(on, box)
    if refused() then
      box:SetChecked(not on)
      return
    end
    Profile.SetPerSpec(on)
    ns.Zoom.Update()
    ns.Icons.Place(profile().icons)
    ns.Icons.Relayout()
    core().Redraw()
    Panel.Refresh()
  end))
  page.perSpec:SetPoint("TOPLEFT", page, "TOPLEFT", 10, y)
  y = y - 32
  label(page, Text.SPEC_HEADER, "GameFontNormal", 10, y)
  y = y - 22
  page.spec = {}
  for index, pin in ipairs({ "auto", "prot", "holy" }) do
    page.spec[pin] = button(page, Text.PIN_NAMES[pin], 10 + (index - 1) * 104, y, function()
      if refused() then
        return
      end
      core().COMMANDS.spec(pin)
      Panel.Refresh()
    end, 100)
  end
  y = y - 26
  page.decided = label(page, "", "GameFontHighlightSmall", 10, y)
  y = y - 26
  page.copy = button(page, Text.COPY_SHARED, 10, y, function()
    if refused() then
      return
    end
    local name = core().ProfileName()
    if name == "shared" then
      return say(Text.COPY_NEEDS_SPEC)
    end
    if not confirmed("copy") then
      return
    end
    Profile.CopyShared(name)
    ns.Zoom.Update()
    ns.Icons.Place(profile().icons)
    ns.Icons.Relayout()
    core().Redraw()
    say(Text.COPIED)
    Panel.Refresh()
  end, 260)
  y = y - 30
  page.reset = button(page, Text.RESET_PROFILE, 10, y, function()
    if refused() or not confirmed("profile") then
      return
    end
    Profile.Reset(core().ProfileName())
    ns.Zoom.Update()
    ns.Icons.Place(profile().icons)
    ns.Icons.Relayout()
    core().Redraw()
    say(Text.RESET)
    Panel.Refresh()
  end, 160)
  y = y - 34
  page.dual = label(page, "", "GameFontHighlightSmall", 10, y)
  y = y - 20
  page.note = label(page, Text.AUTO_NOTE, "GameFontHighlightSmall", 10, y)
  page.note:SetWidth(Panel.WIDTH - 40)
  page.refresh = function()
    local db = core().Db()
    for pin, choice in pairs(page.spec) do
      Window.Lit(choice, db.pin == pin)
      Window.Dim(choice, inCombat())
    end
    Window.Dim(page.copy, inCombat() or not db.perSpec)
    Window.Dim(page.reset, inCombat())
    page.decided:SetText(specLine())
    local active = talentGroups()
    page.dual:SetText(active == Text.MISSING and Text.DUAL_MISSING or string.format(Text.DUAL_FOUND, active))
    if db.perSpec and db.pin == "auto" then
      page.note:Show()
    else
      page.note:Hide()
    end
  end
end

-- The window -------------------------------------------------------------------------------------------------------

local BUILDERS = { spells = buildSpells, display = buildDisplay, layout = buildLayout, profiles = buildProfiles }

function Panel.Show(name)
  current = name
  for _, key in ipairs(Panel.PAGES) do
    if key == name then
      holders[key]:Show()
    else
      holders[key]:Hide()
    end
    tabs[key].select(key == name)
  end
  say("")
  Panel.Refresh()
end

-- Built into a local and kept only once every page is built, so a page that raises leaves no half-built window
-- for the core paths to trip on (Fable R4B M3 W1). The Display and Layout pages scroll: they are taller than the
-- page area.
local SCROLLED = { display = true, layout = true }

local function build()
  local db = core().Db()
  local window = Window.Settings("LightwellSettings", Panel.WIDTH, Panel.HEIGHT, Text.SETTINGS_TITLE, "settingsWindow", db)
  window:SetScript("OnHide", function()
    stepped.closed = true
  end)
  window.profile = Window.Label(window, "", "GameFontHighlightSmall")
  window.profile:SetPoint("TOPRIGHT", window, "TOPRIGHT", -14, -34)
  window.pending = Window.Label(window, "", "GameFontNormalSmall", { 1, 0.3, 0.2 })
  window.pending:SetPoint("TOPLEFT", window, "TOPLEFT", 14, -76)
  window.pending:SetWidth(Panel.WIDTH - 28)
  window.status = Window.Label(window, "", "GameFontHighlightSmall")
  window.status:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 14, 44)
  for index, name in ipairs(Panel.PAGES) do
    local tab = Window.Tab(window, Text.PAGE_NAMES[name], function()
      Panel.Show(name)
    end)
    tab:SetPoint("TOPLEFT", window, "TOPLEFT", 14 + (index - 1) * 102, -48)
    if not tab.native then
      tab:SetSize(98, 22)
    end
    tabs[name] = tab
    local holder = CreateFrame("Frame", nil, window)
    holder:SetPoint("TOPLEFT", window, "TOPLEFT", 4, -92)
    holder:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 60)
    local page = holder
    if SCROLLED[name] then
      local scroll = Window.Scroll(holder)
      scroll:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
      scroll:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -24, 0)
      page = scroll.child
      page:SetWidth(Panel.WIDTH - 40)
    end
    BUILDERS[name](page)
    if page.height ~= nil then
      page:SetHeight(page.height)
    end
    holders[name], pages[name] = holder, page
  end
  frame = window
  Panel.frame = frame
  Panel.pages = pages
  Panel.controls = controls
end

-- Redraws every control from the profile in use, the pending line and the profile label.
function Panel.Refresh()
  if frame == nil or not frame:IsShown() then
    return
  end
  local name = core().ProfileName()
  frame.profile:SetText(string.format(Text.PROFILE_LABEL, name == "shared" and Text.SHARED or Text.SPEC_NAMES[name] or tostring(name)))
  local pending = Panel.Pending()
  if #pending > 0 then
    frame.pending:SetText(string.format(#pending == 1 and Text.PENDING_LINE_ONE or Text.PENDING_LINE, #pending,
      table.concat(pending, ", ")))
  elseif inCombat() then
    frame.pending:SetText(Text.IN_COMBAT_NONE)
  else
    frame.pending:SetText("")
  end
  for _, control in ipairs(controls) do
    if control.refresh ~= nil and control.page == pages[current] then
      control.refresh()
    end
    if control.clock ~= nil then
      if waiting(control.waitKey) then
        control.clock:Show()
      else
        control.clock:Hide()
      end
    end
  end
  if pages[current].refresh ~= nil then
    pages[current].refresh()
  end
end

-- /lw: opens the window at its saved spot, in combat too (your own choice; it then takes the mouse wherever it is).
function Panel.Open(page)
  if broken ~= nil then
    return core().Notice(string.format(Text.SETTINGS_BROKEN, broken))
  end
  if frame == nil then
    local ok, err = pcall(build)
    if not ok then
      -- One failed build, reported once: no half-built window, and no second LightwellSettings on the next /lw.
      broken = tostring(err)
      controls, tabs, holders, pages = {}, {}, {}, {}
      local half = rawget(_G, "LightwellSettings")
      if type(half) == "table" then
        Window.Try(half, "Hide")
      end
      return core().Notice(string.format(Text.SETTINGS_BROKEN, broken))
    end
  end
  stepped.combat, stepped.unlock = nil, nil
  frame:Show()
  stepped.closed = nil
  Panel.Show(page or current)
end

function Panel.IsOpen()
  return frame ~= nil and frame:IsShown() == true
end

-- An open window steps aside for a fight or a drag, and comes back afterwards unless it was closed meanwhile.
function Panel.StepAside(reason)
  if Panel.IsOpen() then
    stepped[reason] = true
    frame:Hide()
    stepped.closed = nil
  end
end

function Panel.ComeBack(reason)
  if stepped[reason] and not stepped.closed and frame ~= nil then
    stepped[reason] = nil
    frame:Show()
    stepped.closed = nil
    Panel.Refresh()
  end
  stepped[reason] = nil
end

-- Options > AddOns: a short entry whose button opens this window (Shapeledge Window.lua:980-994), when the
-- client has the Settings calls.
function Panel.RegisterAddOns()
  local settings = rawget(_G, "Settings")
  if type(settings) ~= "table" or type(settings.RegisterCanvasLayoutCategory) ~= "function"
    or type(settings.RegisterAddOnCategory) ~= "function" then
    addOns = "missing"
    return addOns
  end
  local canvas = CreateFrame("Frame", nil, UIParent)
  canvas:SetSize(400, 120)
  local text = Window.Label(canvas, Text.ADDONS_TEXT, "GameFontHighlight")
  text:SetPoint("TOPLEFT", canvas, "TOPLEFT", 16, -16)
  canvas.open = Window.Button(canvas, Text.ADDONS_OPEN, function()
    Panel.Open()
    Window.Try(frame, "SetFrameStrata", "DIALOG")
    Window.Try(frame, "Raise")
  end)
  canvas.open:SetSize(220, 22)
  canvas.open:SetPoint("TOPLEFT", canvas, "TOPLEFT", 16, -44)
  local ok = pcall(function()
    local category = settings.RegisterCanvasLayoutCategory(canvas, Text.SETTINGS_TITLE)
    settings.RegisterAddOnCategory(category)
  end)
  addOns = ok and "on" or "refused"
  Panel.canvas = canvas
  return addOns
end

-- The Settings section of /lw report (docs/DESIGN-R4.md, Settings API evidence).
function Panel.Lines()
  local settings = rawget(_G, "Settings")
  local function has(tbl, name)
    return type(tbl) == "table" and type(tbl[name]) == "function" and Text.YES or Text.MISSING
  end
  local lines = {
    string.format(Text.SETTINGS_API, has(settings, "RegisterCanvasLayoutCategory"), has(settings, "RegisterAddOnCategory"),
      has(settings, "OpenToCategory"), has(_G, "InterfaceOptions_AddCategory"), has(_G, "InterfaceOptionsFrame_OpenToCategory"),
      addOns),
  }
  if frame == nil then
    lines[#lines + 1] = Text.TEMPLATES_NOT_BUILT
  else
    local t = Window.templates
    lines[#lines + 1] = string.format(Text.TEMPLATES_LINE, t.ButtonFrameTemplate or "?", t.PanelTopTabButtonTemplate or "?",
      t.MinimalSliderWithSteppersTemplate or "?", t.UICheckButtonTemplate or "?", t.UIPanelScrollFrameTemplate or "?")
  end
  local active, count = talentGroups()
  local failed = false
  for _, event in ipairs(core().failedEvents) do
    failed = failed or event == "ACTIVE_TALENT_GROUP_CHANGED"
  end
  local spec = core().Spec()
  local points = spec.points and string.format("%d/%d/%d", spec.points[1], spec.points[2], spec.points[3]) or Text.UNREADABLE
  lines[#lines + 1] = string.format(Text.TALENT_GROUPS, active, count, failed and Text.REFUSED or Text.OK, tostring(spec.name),
    points, tostring(core().ProfileName()))
  if broken ~= nil then
    lines[#lines + 1] = string.format(Text.SETTINGS_BROKEN, broken)
  end
  local pending = Panel.Pending()
  lines[#lines + 1] = string.format(Text.SETTINGS_STATE, ns.Unlock.IsUnlocked() and Text.UNLOCKED or Text.LOCKED,
    #pending > 0 and table.concat(pending, ", ") or Text.NONE)
  return lines
end
