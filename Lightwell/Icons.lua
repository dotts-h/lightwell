local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Layout = ns.Layout

-- The ability HUD: one native action-button icon per visible key, hung off the feet point F (Moonwell's
-- Feet.lua method: the character stands at screen centre). Each paint reads the spell's cooldown, range and
-- usable state for its highest known rank and lays the features' merged patch over it: lit or dimmed,
-- Forbearance, timer and count text, the warn border, the proc glow. Every frame is click-through: built
-- plain or from a native template that takes no input, turned mouse-off, and then read back.
local Icons = {}
ns.Icons = Icons

-- Moonwell Kit.ICONS.spell: Blizzard_ActionBar's 45 u button, drawn at each group's size by scale.
Icons.KIT = {
  size = 45,
  frame = "UI-HUD-ActionBar-IconFrame",
  frameWidth = 46,
  frameHeight = 45,
  mask = "UI-HUD-ActionBar-IconFrame-Mask",
  slot = "UI-HUD-ActionBar-IconFrame-Background",
  slotArt = "ui-hud-actionbar-iconframe-slot",
  flat = "raidframe-hp-bg-white",
}
Icons.GROUPS = {
  row = { size = 36, pitch = 40, top = -24 },
  flank = { size = 32, pitch = 36, top = 170, x = 120 },
}
-- Moonwell Range.TINT, Range.WASH_ALPHA and Stack.COLORS.mana.
Icons.RANGE_TINT = { 0.8, 0.1, 0.1 }
Icons.WASH_ALPHA = 0.5
Icons.MANA_TINT = { 122 / 255, 180 / 255, 1 }
Icons.WARN = { 1, 0.45, 0.1 }
Icons.DIM_ALPHA = 0.5
Icons.TICK = 0.2
Icons.TONES = {
  ok = { 1, 1, 1 },
  info = { 0.8, 0.8, 0.8 },
  cue = { 1, 0.82, 0 },
  warn = { 1, 0.3, 0.2 },
}

local root
local widgets = {}
local last
local ticker
local mouse = { checked = 0, taken = 0, hidden = {} }
local glowState = "unused"
-- broken[key]: a build that threw, so the icon stays hidden this session. failed[key]: the last paint error;
-- that icon is skipped for that paint and tried again on the next.
local broken = {}
local failed = {}
local ranges = {}

local function newCooldown(parent)
  return CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")
end

local function newAlert(parent)
  return CreateFrame("Frame", nil, parent, "ActionButtonSpellAlertTemplate")
end

-- Turns the mouse off on a frame and everything under it, then reads each back. Returns how many frames
-- were read and how many still take (or may take) the mouse.
local function mouseOff(region)
  local checked, taken = 0, 0
  local function walk(node)
    if not pcall(node.EnableMouse, node, false) then
      taken = taken + 1
    end
    local ok, on = pcall(node.IsMouseEnabled, node)
    checked = checked + 1
    if not ok or Read.IsSecret(on) or on ~= false then
      taken = taken + 1
    end
    local okChildren, children = pcall(function()
      return { node:GetChildren() }
    end)
    for _, child in ipairs(okChildren and children or {}) do
      walk(child)
    end
  end
  walk(region)
  return checked, taken
end

local function atlas(texture, name, useAtlasSize)
  pcall(texture.SetAtlas, texture, name, useAtlasSize)
end

local function cover(frame, layer, name)
  local texture = frame:CreateTexture(nil, layer)
  texture:SetAllPoints(frame)
  atlas(texture, name)
  return texture
end

-- Four flat strips just inside the frame, tinted: the static warn border. Each strip is pinned at both corners
-- of its side and given its thickness. 06754ec pinned the same edge twice and left the other undefined, which
-- the client drew as a solid orange square over the icon.
local function border(frame, width, color)
  local sides = {
    { "TOPLEFT", "TOPRIGHT", "SetHeight" },
    { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight" },
    { "TOPLEFT", "BOTTOMLEFT", "SetWidth" },
    { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth" },
  }
  local pieces = {}
  for index, side in ipairs(sides) do
    local piece = frame:CreateTexture(nil, "OVERLAY")
    atlas(piece, Icons.KIT.flat)
    piece:SetVertexColor(color[1], color[2], color[3])
    piece:SetPoint(side[1], frame, side[1], 0, 0)
    piece:SetPoint(side[2], frame, side[2], 0, 0)
    piece[side[3]](piece, width)
    piece:Hide()
    pieces[index] = piece
  end
  return pieces
end

local function build(key)
  local kit = Icons.KIT
  local frame = CreateFrame("Frame", nil, root)
  frame:SetSize(kit.size, kit.size)
  frame:Hide()
  local widget = { key = key, frame = frame }
  cover(frame, "BACKGROUND", kit.slot)
  cover(frame, "BACKGROUND", kit.slotArt)
  widget.icon = frame:CreateTexture(nil, "BORDER")
  widget.icon:SetAllPoints(frame)
  local mask = frame:CreateMaskTexture()
  mask:SetPoint("CENTER", widget.icon, "CENTER", 0, 0)
  atlas(mask, kit.mask, true)
  pcall(widget.icon.AddMaskTexture, widget.icon, mask)
  local edge = frame:CreateTexture(nil, "OVERLAY")
  atlas(edge, kit.frame)
  edge:SetSize(kit.frameWidth, kit.frameHeight)
  edge:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  -- Moonwell's secret-range wash: a red flat on a holder at WASH_ALPHA, whose alpha only the engine sets.
  local wash = CreateFrame("Frame", nil, frame)
  wash:SetAllPoints(frame)
  wash:SetAlpha(Icons.WASH_ALPHA)
  widget.wash = wash:CreateTexture(nil, "ARTWORK")
  widget.wash:SetAllPoints(widget.icon)
  atlas(widget.wash, kit.flat)
  widget.wash:SetVertexColor(Icons.RANGE_TINT[1], Icons.RANGE_TINT[2], Icons.RANGE_TINT[3])
  widget.wash:Hide()
  widget.cooldown = newCooldown(frame)
  widget.cooldown:SetAllPoints(widget.icon)
  widget.cooldown:SetDrawEdge(false)
  pcall(widget.cooldown.SetHideCountdownNumbers, widget.cooldown, false)
  local okDigits, digits = pcall(widget.cooldown.GetCountdownFontString, widget.cooldown)
  if okDigits and not Read.IsSecret(digits) and type(digits) == "table" then
    pcall(digits.SetFontObject, digits, "NumberFontNormal")
  end
  widget.cooldown:SetFrameLevel(wash:GetFrameLevel() + 1)
  -- The face sits over the sweep, so the text and the warn border stay readable on cooldown.
  local face = CreateFrame("Frame", nil, frame)
  face:SetAllPoints(frame)
  face:SetFrameLevel(widget.cooldown:GetFrameLevel() + 1)
  widget.face = face
  widget.edges = border(face, 3, Icons.WARN)
  widget.text = face:CreateFontString(nil, "OVERLAY")
  widget.text:SetFontObject("NumberFontNormal")
  widget.text:SetPoint("BOTTOM", frame, "BOTTOM", 0, 2)
  widget.text:SetJustifyH("CENTER")
  local checked, taken = mouseOff(frame)
  mouse.checked, mouse.taken = mouse.checked + checked, mouse.taken + taken
  widget.unsafe = taken > 0
  if widget.unsafe then
    mouse.hidden[#mouse.hidden + 1] = key
  end
  widgets[key] = widget
  return widget
end

-- The native proc alert (Moonwell Execute.lua): made on first use, its loop played while on. A client
-- without the template, or one whose alert would take the mouse, gets no glow, and the report says so.
local function glow(widget, on)
  if on and widget.alert == nil and not widget.alertRefused then
    local made, alert = pcall(newAlert, widget.face)
    if not made or type(alert) ~= "table" or type(alert.ProcLoop) ~= "table" then
      widget.alertRefused = true
      glowState = "refused"
    else
      local size = Icons.KIT.size * 1.4
      alert:SetSize(size, size)
      alert:SetPoint("CENTER", widget.frame, "CENTER", 0, 0)
      local checked, taken = mouseOff(alert)
      mouse.checked, mouse.taken = mouse.checked + checked, mouse.taken + taken
      if taken > 0 then
        alert:Hide()
        widget.alertRefused = true
        glowState = "mouse"
      else
        widget.alert = alert
        glowState = glowState == "unused" and "native" or glowState
      end
    end
  end
  local alert = widget.alert
  if alert == nil then
    return
  end
  if on then
    alert:Show()
    local ok, playing = pcall(alert.ProcLoop.IsPlaying, alert.ProcLoop)
    if not ok or Read.IsSecret(playing) or playing ~= true then
      pcall(alert.ProcLoop.Play, alert.ProcLoop)
    end
  else
    pcall(alert.ProcLoop.Stop, alert.ProcLoop)
    alert:Hide()
  end
  widget.glowing = on
end

-- The unit a range tint reads against: help, a living friendly target or mouseover other than you; harm, a
-- living attackable target. nil: no tint.
local function rangeUnit(kind)
  if kind == "harm" then
    if Read.UnitExists("target") and Read.CanAttack("target") then
      return "target"
    end
    return nil
  end
  if kind == "help" then
    for _, unit in ipairs({ "target", "mouseover" }) do
      if Read.UnitExists(unit) and Read.CanAssist(unit) and not Read.IsUnit(unit, "player") then
        return unit
      end
    end
  end
  return nil
end

local function tally(key, status)
  ranges[key] = ranges[key] or {}
  ranges[key][status] = (ranges[key][status] or 0) + 1
end

-- The client cooldown owns the sweep: plain times, else its duration object (GCD skipped, as Moonwell's
-- strip does), else a feature's own-cast timer.
local function sweep(widget, spellID, patch)
  local cooldown = widget.cooldown
  local plain = Read.Cooldown(spellID)
  if patch.auraAt ~= nil and (plain == nil or plain.duration == 0) then
    cooldown:SetCooldown(patch.auraAt[1], patch.auraAt[2])
    widget.sweep = "aura"
    return
  end
  if plain ~= nil then
    if plain.duration > 0 then
      cooldown:SetCooldown(plain.start, plain.duration)
    else
      cooldown:Clear()
    end
    widget.sweep = plain.duration > 0 and "plain" or "ready"
    return
  end
  if Read.OnGCD(spellID) then
    cooldown:Clear()
    widget.sweep = "gcd"
    return
  end
  local object = Read.CooldownObject(spellID)
  if object ~= nil and pcall(cooldown.SetCooldownFromDurationObject, cooldown, object, true) then
    widget.sweep = "object"
    return
  end
  if patch.cooldownAt ~= nil then
    cooldown:SetCooldown(patch.cooldownAt[1], patch.cooldownAt[2])
    widget.sweep = "own"
    return
  end
  cooldown:Clear()
  widget.sweep = "none"
end

local function tint(texture, color)
  texture:SetVertexColor(color[1], color[2], color[3])
end

-- Moonwell Range.Paint: a plain miss tints the icon red; a secret answer shows the wash and lets the engine
-- set its alpha. Then Moonwell's no-mana blue, unless the icon is already red.
local function paintTint(widget, key, spellID)
  local icon = Layout.ICONS[key]
  local unit = rangeUnit(icon.range)
  local answer, status
  if unit ~= nil then
    answer, status = Read.InRange(spellID, Spells.Name(key), unit)
    tally(key, status)
  end
  widget.range = status == "secret" and "secret" or (status == "plain" and (answer and "in" or "out")) or nil
  if status == "secret" then
    tint(widget.icon, Icons.TONES.ok)
    widget.wash:Show()
    widget.wash:SetAlphaFromBoolean(answer, 0, 1)
  else
    widget.wash:Hide()
    if widget.range == "out" then
      tint(widget.icon, Icons.RANGE_TINT)
    else
      tint(widget.icon, Icons.TONES.ok)
    end
  end
  widget.usable = Read.Usable(spellID)
  if widget.range ~= "out" and widget.range ~= "secret" and widget.usable == "noMana" then
    tint(widget.icon, Icons.MANA_TINT)
  end
end

-- A tracker without art of its own keeps the art it last drew; only a first draw falls back to the item.
local function texture(key, spell, patch, drawn)
  local icon = Layout.ICONS[key]
  if patch.texture ~= nil then
    return patch.texture
  end
  if icon.tracker then
    return drawn or Read.ItemIcon(icon.item)
  end
  return Read.SpellTexture(spell.id)
end

local function paint(key, snapshot, patch)
  local widget = widgets[key] or build(key)
  if widget.unsafe then
    widget.frame:Hide()
    return nil
  end
  local spell = snapshot[key]
  local art = texture(key, spell, patch, widget.art)
  if art ~= nil and art ~= widget.art then
    widget.icon:SetTexture(art)
    widget.art = art
  end
  if Layout.ICONS[key].tracker then
    if patch.cooldownAt ~= nil then
      widget.cooldown:SetCooldown(patch.cooldownAt[1], patch.cooldownAt[2])
    elseif patch.duration == nil or not pcall(widget.cooldown.SetCooldownFromDurationObject, widget.cooldown, patch.duration, true) then
      widget.cooldown:Clear()
    end
    widget.wash:Hide()
    tint(widget.icon, Icons.TONES.ok)
  else
    sweep(widget, spell.id, patch)
    paintTint(widget, key, spell.id)
  end
  widget.lit = patch.lit
  widget.blocked = patch.blocked ~= nil
  widget.icon:SetDesaturated(widget.blocked or patch.lit == false)
  widget.frame:SetAlpha(patch.lit == false and Icons.DIM_ALPHA or 1)
  local words = patch.blocked or patch.text
  widget.text:SetText(words or "")
  local tone = Icons.TONES[patch.blocked and "warn" or patch.tone or "ok"] or Icons.TONES.ok
  widget.text:SetTextColor(tone[1], tone[2], tone[3])
  widget.missing = patch.missing == true
  for _, piece in ipairs(widget.edges) do
    if widget.missing then
      piece:Show()
    else
      piece:Hide()
    end
  end
  glow(widget, patch.glow == true)
  widget.frame:Show()
  return widget
end

local function hide(widget)
  widget.frame:Hide()
  widget.cooldown:Clear()
  glow(widget, false)
end

local function place(widget, size, x, y)
  local scale = size / Icons.KIT.size
  widget.frame:SetScale(scale)
  widget.frame:ClearAllPoints()
  widget.frame:SetPoint("CENTER", root, "CENTER", x / scale, y / scale)
  widget.slot = { size = size, x = x, y = y }
end

-- Draws the layout: every visible key painted and placed, every other built icon hidden.
local function draw()
  local visible = Layout.Visible(last.layout, last.snapshot, last.patches)
  local seen = {}
  local row, flank = Icons.GROUPS.row, Icons.GROUPS.flank
  -- A build that fails hides that icon for the session. A paint that fails keeps the icon as last drawn, so
  -- one bad read never greys or blanks it, and the error goes to the report.
  local function put(key, size, x, y)
    if broken[key] ~= nil then
      return
    end
    local ok, widget = pcall(paint, key, last.snapshot, last.patches[key] or {})
    if not ok then
      if widgets[key] == nil then
        broken[key] = tostring(widget)
      elseif widgets[key].slot == nil then
        failed[key] = tostring(widget)
        pcall(hide, widgets[key])
      else
        failed[key] = tostring(widget)
        seen[key] = true
      end
    elseif widget ~= nil then
      place(widget, size, x, y)
      seen[key] = true
    end
  end
  for lineIndex, line in ipairs(visible.row) do
    local first = -(#line - 1) * row.pitch / 2
    local y = row.top - row.size / 2 - (lineIndex - 1) * row.pitch
    for index, key in ipairs(line) do
      put(key, row.size, first + (index - 1) * row.pitch, y)
    end
  end
  for side, sign in pairs({ left = -1, right = 1 }) do
    for columnIndex, column in ipairs(visible[side]) do
      local x = sign * (flank.x + (columnIndex - 1) * flank.pitch)
      for index, key in ipairs(column) do
        put(key, flank.size, x, flank.top - flank.size / 2 - (index - 1) * flank.pitch)
      end
    end
  end
  for key, widget in pairs(widgets) do
    if not seen[key] then
      pcall(hide, widget)
    end
  end
  Icons.shown = seen
  return seen
end

local function count(set)
  local total = 0
  for _ in pairs(set) do
    total = total + 1
  end
  return total
end

local function tick()
  if last ~= nil then
    draw()
  end
end

function Icons.Place(offset)
  root:ClearAllPoints()
  root:SetPoint("CENTER", UIParent, "CENTER", offset.x, offset.y)
end

function Icons.Build(settings)
  root = CreateFrame("Frame", "LightwellIcons", UIParent)
  root:SetSize(1, 1)
  root:SetFrameStrata("MEDIUM")
  local checked, taken = mouseOff(root)
  mouse.checked, mouse.taken = mouse.checked + checked, mouse.taken + taken
  Icons.Place(settings.icons)
  Icons.root = root
end

-- Paints the layout from the snapshot and the merged patches, and keeps a 0.2 s repaint running while any
-- icon shows, so range, mana and cooldowns follow movement between events. Returns how many icons show.
function Icons.Render(layout, snapshot, patches)
  last = { layout = layout, snapshot = snapshot, patches = patches }
  local shown = count(draw())
  if shown > 0 and ticker == nil then
    ticker = C_Timer.NewTicker(Icons.TICK, tick)
  elseif shown == 0 and ticker ~= nil then
    ticker:Cancel()
    ticker = nil
  end
  return shown
end

function Icons.Widget(key)
  return widgets[key]
end

-- The error that hid a key's icon (for the session, or for the last paint), or nil.
function Icons.Broken(key)
  return broken[key] or failed[key]
end

-- The patch the last paint used for a key, or nil.
function Icons.Patch(key)
  return last ~= nil and last.patches[key] or nil
end

-- Report lines: the click-through read-back, the glow path, and the range answers per icon.
function Icons.Lines()
  local lines = {
    string.format(Text.ICONS_MOUSE, mouse.checked, mouse.taken),
    string.format(Text.ICONS_GLOW, Text.GLOW_STATES[glowState]),
  }
  for key, err in pairs(broken) do
    lines[#lines + 1] = string.format(Text.ICONS_BROKEN, key, err)
  end
  for key, err in pairs(failed) do
    lines[#lines + 1] = string.format(Text.ICONS_FAILED, key, err)
  end
  if #mouse.hidden > 0 then
    lines[#lines + 1] = string.format(Text.ICONS_MOUSE_HIDDEN, table.concat(mouse.hidden, ", "))
  end
  local keys = {}
  for key in pairs(ranges) do
    keys[#keys + 1] = key
  end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local counts = ranges[key]
    lines[#lines + 1] = string.format(Text.ICONS_RANGE, Spells.Name(key), counts.plain or 0, counts.secret or 0, counts.none or 0)
  end
  return lines
end
