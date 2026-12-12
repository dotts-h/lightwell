local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Layout = ns.Layout

-- The ability HUD: one native action-button icon per visible key, hung off the feet point F (Moonwell's
-- Feet.lua method: the character stands at screen centre). Each paint reads the spell's cooldown, range and
-- usable state for its highest known rank and lays the features' merged patch over it: lit or dimmed,
-- Forbearance, timer and count text, the warn border, the proc glow. Each spell icon sits on a secure
-- action button the player's own left click casts (round 3, Horia's request); everything drawn is a plain
-- child frame with the mouse turned off and read back. Anything secure (create, show, hide, move, scale,
-- attributes, mouse) runs out of combat only, through Lockdown; in combat only the drawing changes.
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
-- Moonwell Range.TINT, Range.WASH_ALPHA and Stack.COLORS.mana.
Icons.RANGE_TINT = { 0.8, 0.1, 0.1 }
Icons.WASH_ALPHA = 0.5
Icons.MANA_TINT = { 122 / 255, 180 / 255, 1 }
Icons.WARN = { 1, 0.45, 0.1 }
Icons.DIM_ALPHA = 0.5
Icons.LABEL_ALPHA = 0.5
Icons.TICK = 0.2
Icons.TONES = {
  ok = { 1, 1, 1 },
  info = { 0.8, 0.8, 0.8 },
  cue = { 1, 0.82, 0 },
  warn = { 1, 0.3, 0.2 },
}

local Lockdown = ns.Lockdown
local Families = ns.Families
local Groups = ns.Groups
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

-- Whether a key's icon casts on click: every family; a tracker never does.
function Icons.Clickable(key)
  return Layout.TRACKERS[key] == nil
end

-- A button's attributes, in order: the spell by its rank-free name (CastSpellByName casts the highest rank,
-- SecureTemplates.lua:387-395), on yourself for a self family, else on the target like an action button. Each
-- seal and aura is its own button, so a seal swap in combat is a click on that seal.
function Icons.Attributes(key)
  local row = Families.byId[key]
  local name = Spells.Name(key)
  return {
    { "useOnKeyDown", false },
    { "type1", "spell" },
    { "spell1", name },
    { "unit1", row.self and "player" or nil },
  }
end

-- Hover only sets a flag the fade reads (Fable R4 clear-zone review, W2).
local function track()
  for key, widget in pairs(widgets) do
    if (Icons.shown and Icons.shown[key]) or widget.pending then
      ns.Fade.Track(key, widget.frame, { state = widget.stateAlpha, glow = widget.glowing, warn = widget.ending,
        hover = widget.holder.hover })
    else
      ns.Fade.Untrack(key)
    end
  end
end

local function refade()
  if last ~= nil then
    track()
    ns.Fade.Update(last.context.profile.fade, GetTime())
  end
end

local function showTip(button)
  button.hover = true
  refade()
  local info = Read.SpellInfo(button:GetAttribute("spell1") or "")
  if info ~= nil then
    pcall(GameTooltip.SetOwner, GameTooltip, button, "ANCHOR_RIGHT")
    pcall(GameTooltip.SetSpellByID, GameTooltip, info.spellID)
    pcall(GameTooltip.Show, GameTooltip)
  end
end

local function hideTip(button)
  button.hover = nil
  refade()
  pcall(GameTooltip.Hide, GameTooltip)
end

-- The secure icon button factory: with the two windows, the only frames in Lightwell that take the mouse. The
-- mouse lint allows input calls only inside this function and buttonMouse.
local function newButton(parent, key)
  local button = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
  button:RegisterForClicks("AnyUp", "AnyDown")
  button:SetScript("OnEnter", showTip)
  button:SetScript("OnLeave", hideTip)
  button.key = key
  return button
end

-- A button's mouse on or off. On lets the right button pass through to the world, so a right-drag that starts
-- on an icon still turns the camera (HealKit Bindings.lua:190); a client that refuses that gets the mouse off.
local function buttonMouse(button, on)
  if not on then
    button.hover = nil
  end
  if on and not pcall(button.SetPassThroughButtons, button, "RightButton", "MiddleButton", "Button4", "Button5") then
    on, button.passFailed = false, true
  end
  button:EnableMouse(on)
  button.mouseOn = on
end

-- An icon built in combat (a load or a new spell mid-fight) gets a plain, display-only holder; upgrade swaps in
-- its button once combat ends (Fable R3 M2 W1).
local function build(key)
  local kit = Icons.KIT
  local secure = Icons.Clickable(key) and not Lockdown.InCombat()
  local holder = secure and newButton(root, key) or CreateFrame("Frame", nil, root)
  holder:SetSize(kit.size, kit.size)
  holder:Hide()
  local frame = CreateFrame("Frame", nil, holder)
  frame:SetAllPoints(holder)
  local widget = { key = key, frame = frame, holder = holder, secure = secure,
    displayOnly = Icons.Clickable(key) and not secure or nil }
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
  local row = Families.byId[key]
  local unit = rangeUnit(row and row.aim)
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
  local tracker = Layout.TRACKERS[key]
  if patch.texture ~= nil then
    return patch.texture
  end
  if tracker ~= nil then
    return drawn or Read.ItemIcon(tracker.item)
  end
  return Read.SpellTexture(spell.id)
end

-- Seconds left within which a buff's own text turns warn-red: the short setting for buffs under 5 minutes,
-- the long one for longer buffs.
function Icons.WarnAt(length)
  local profile = last and last.context.profile
  local long = length ~= nil and length >= 300
  return long and (profile and profile.warnLong or 60) or (profile and profile.warnShort or 10)
end

-- A buff's own countdown text and whether it is in its last seconds, or nil when the sweep is not a buff's.
local function clock(widget, patch)
  if widget.sweep ~= "aura" or patch.auraAt == nil then
    return nil
  end
  local left = patch.auraAt[1] + patch.auraAt[2] - GetTime()
  return Text.Clock(left), left <= Icons.WarnAt(patch.auraAt[2])
end

-- Out of combat, a display-only icon gets its button: the drawing moves onto it and the plain holder goes.
local function upgrade(widget)
  local button = newButton(root, widget.key)
  button:SetSize(Icons.KIT.size, Icons.KIT.size)
  button:Hide()
  widget.frame:SetParent(button)
  widget.frame:SetAllPoints(button)
  widget.holder:Hide()
  widget.holder, widget.secure, widget.applied, widget.displayOnly = button, true, nil, nil
end

local function paint(key, snapshot, patch)
  local widget = widgets[key] or build(key)
  if widget.displayOnly then
    if Lockdown.InCombat() then
      Lockdown.Run("layout", Icons.Redraw)
    else
      upgrade(widget)
    end
  end
  if widget.unsafe then
    return nil
  end
  local spell = snapshot[key]
  local art = texture(key, spell, patch, widget.art)
  if art ~= nil and art ~= widget.art then
    widget.icon:SetTexture(art)
    widget.art = art
  end
  if Layout.TRACKERS[key] ~= nil then
    if patch.auraAt ~= nil then
      widget.cooldown:SetCooldown(patch.auraAt[1], patch.auraAt[2])
      widget.sweep = "aura"
    elseif patch.cooldownAt ~= nil then
      widget.cooldown:SetCooldown(patch.cooldownAt[1], patch.cooldownAt[2])
    elseif patch.duration == nil or not pcall(widget.cooldown.SetCooldownFromDurationObject, widget.cooldown, patch.duration, true) then
      widget.cooldown:Clear()
    end
    if patch.auraAt == nil then
      widget.sweep = nil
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
  widget.stateAlpha = patch.lit == false and Icons.DIM_ALPHA or 1
  local left, ending = clock(widget, patch)
  widget.ending = ending or nil
  pcall(widget.cooldown.SetHideCountdownNumbers, widget.cooldown, left ~= nil)
  local words = patch.blocked or patch.text or left
  widget.text:SetText(words or "")
  local tone = Icons.TONES[(patch.blocked or (ending and not patch.text)) and "warn" or patch.tone or "ok"] or Icons.TONES.ok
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

-- The secure state a holder should have: shown, its scale and point, the attributes and the mouse.
-- The plan's slots are final offsets from F; a holder is scaled to the slot's size and placed in its own scale.
local function wanted(widget, shown, slot)
  local want = { shown = shown }
  if shown then
    want.scale = slot.size / Icons.KIT.size
    want.x, want.y = slot.x / want.scale, slot.y / want.scale
  end
  if widget.secure then
    want.attributes = Icons.Attributes(widget.key)
    want.mouse = shown and Icons.view.settings.click ~= false
  end
  return want
end

local function same(a, b)
  if a == nil or a.shown ~= b.shown or a.scale ~= b.scale or a.x ~= b.x or a.y ~= b.y or a.mouse ~= b.mouse then
    return false
  end
  for index, pair in ipairs(b.attributes or {}) do
    if a.attributes[index][2] ~= pair[2] then
      return false
    end
  end
  return true
end

local function apply(widget, want)
  local holder = widget.holder
  if want.shown then
    holder:SetScale(want.scale)
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", root, "CENTER", want.x, want.y)
    holder:Show()
  else
    holder:Hide()
  end
  for _, pair in ipairs(want.attributes or {}) do
    holder:SetAttribute(pair[1], pair[2])
  end
  if widget.secure then
    buttonMouse(holder, want.mouse)
  end
  widget.applied = want
end

-- Whether a change must wait for the end of combat: any change to a button, and a move or rescale of a shown
-- plain icon, so trackers never drift over the frozen buttons (Fable R3 M2 B1). A plain icon may still
-- appear or go in combat.
local function waits(widget, want)
  if widget.secure then
    return true
  end
  local applied = widget.applied
  return applied ~= nil and applied.shown and want.shown
end

-- Gives a holder its secure state now, or, in combat, marks it pending and queues one layout.
local function settle(widget, want)
  if same(widget.applied, want) then
    widget.pending = nil
    return
  end
  if waits(widget, want) and Lockdown.InCombat() then
    widget.pending = true
    Lockdown.Run("layout", Icons.Redraw)
    return
  end
  apply(widget, want)
  widget.pending = nil
end

-- An icon leaving the layout. A button that cannot hide in combat stays dimmed and grey until it can, never
-- invisible, so no unseen button casts.
local function hide(widget)
  widget.cooldown:Clear()
  glow(widget, false)
  widget.holder.hover = nil
  settle(widget, wanted(widget, false))
  if widget.pending then
    widget.stateAlpha = Icons.DIM_ALPHA
    widget.icon:SetDesaturated(true)
    widget.text:SetText("")
  end
end

local function place(widget, slot)
  settle(widget, wanted(widget, true, slot))
  widget.slot = slot
end

local labels = {}
local markers = {}

local function fontString(parent, font)
  local text = parent:CreateFontString(nil, "OVERLAY", font)
  text:SetJustifyH("CENTER")
  return text
end

-- The group labels and the +N markers: plain FontStrings on the mouse-off root, placed from the plan the draw uses
-- (the record in combat). Labels show out of combat only, at a flat 0.5; markers fade with the icons.
local function drawExtras(view)
  local plan = view.plan
  local combat = Lockdown.InCombat()
  local showLabels = last.context.profile.labels ~= false and not combat
  local seenLabel, seenMarker = {}, {}
  for _, label in ipairs(plan.labels) do
    local text = labels[label.group] or fontString(root, "GameFontNormalSmall")
    labels[label.group] = text
    if showLabels and not label.hidden then
      text:SetText(label.text)
      if text.x ~= label.x or text.y ~= label.y then
        text:ClearAllPoints()
        text:SetPoint("CENTER", root, "CENTER", label.x, label.y)
        text.x, text.y = label.x, label.y
      end
      text:SetAlpha(Icons.LABEL_ALPHA)
      text:Show()
      seenLabel[label.group] = true
    end
  end
  for group, entry in pairs(plan.groups) do
    if entry.marker ~= nil then
      local text = markers[group] or fontString(root, "GameFontNormal")
      markers[group] = text
      text:SetText(string.format(Text.MARKER, entry.marker.n))
      if text.x ~= entry.marker.x or text.y ~= entry.marker.y then
        text:ClearAllPoints()
        text:SetPoint("CENTER", root, "CENTER", entry.marker.x, entry.marker.y)
        text.x, text.y = entry.marker.x, entry.marker.y
      end
      text:Show()
      seenMarker[group] = true
      ns.Fade.Track("+" .. group, text, { state = 1 })
    end
  end
  for group, text in pairs(labels) do
    if not seenLabel[group] then
      text:Hide()
    end
  end
  for group, text in pairs(markers) do
    if not seenMarker[group] then
      text:Hide()
      ns.Fade.Untrack("+" .. group)
    end
  end
end

function Icons.Label(group)
  return labels[group]
end

function Icons.Marker(group)
  return markers[group]
end

-- The view a draw uses: in combat the applied record (the freeze), else the live plan.
local function currentView()
  if Lockdown.InCombat() then
    return Layout.Frozen(last.context, GetTime())
  end
  return Layout.Live(last.context)
end

-- Draws the plan: every member painted and placed in its slot (a family that first appears in combat in the
-- next free slot the record allows, else not yet), each tracker a feature shows, every other built icon hidden.
-- Out of combat the view drawn becomes the applied record.
local function draw()
  local view = currentView()
  Icons.view = view
  local plan = view.plan
  local seen = {}
  -- A build that fails hides that icon for the session. A paint that fails keeps the icon as last drawn, so
  -- one bad read never greys or blanks it, and the error goes to the report.
  local function put(key, slot)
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
      place(widget, slot)
      seen[key] = true
    end
  end
  for _, group in ipairs(Groups.PRIORITY) do
    for _, key in ipairs(view.members[group]) do
      if plan.leftOut[key] == nil then
        local slot = plan.slots[key]
        if slot == nil and view.frozen then
          slot = Layout.Arrive(key, group)
        end
        if slot ~= nil then
          put(key, slot)
        end
      end
    end
  end
  for _, key in ipairs(Groups.TRACKERS) do
    local patch = last.patches[key]
    if patch ~= nil and patch.show == true then
      put(key, plan.trackers[key])
    end
  end
  for key, widget in pairs(widgets) do
    if not seen[key] then
      pcall(hide, widget)
    end
  end
  Icons.shown = seen
  track()
  drawExtras(view)
  ns.Fade.Update(last.context.profile.fade, GetTime())
  ns.Unlock.Refresh()
  if not view.frozen then
    Layout.Save(view, GetTime())
  end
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

-- Moves the feet point. The root holds the buttons, so in combat the move waits; returns whether it ran now.
function Icons.Place(offset)
  return Lockdown.Run("place", function()
    root:ClearAllPoints()
    root:SetPoint("CENTER", UIParent, "CENTER", offset.x, offset.y)
  end)
end

function Icons.Redraw()
  if last ~= nil then
    draw()
  end
end

-- Redraws the layout through the secure queue: now out of combat, once when combat ends otherwise.
function Icons.Relayout()
  return Lockdown.Run("layout", Icons.Redraw)
end

function Icons.Build(offset)
  root = CreateFrame("Frame", "LightwellIcons", UIParent)
  root:SetSize(1, 1)
  root:SetFrameStrata("MEDIUM")
  local checked, taken = mouseOff(root)
  mouse.checked, mouse.taken = mouse.checked + checked, mouse.taken + taken
  root:SetPoint("CENTER", UIParent, "CENTER", offset.x, offset.y)
  Icons.root = root
end

-- Paints the plan from the context (snapshot, profile in use and its name, spec) and the merged patches, and
-- keeps a 0.2 s repaint running while any icon shows, so range, mana and cooldowns follow movement between
-- events. Returns how many icons show.
function Icons.Render(context, patches)
  last = { context = context, snapshot = context.snapshot, patches = patches }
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

-- Report lines: the click setting, each button's attributes, mouse and whether it waits for the end of combat,
-- and the combat queue.
function Icons.SecureLines()
  local click = Icons.view == nil or Icons.view.settings.click ~= false
  local lines = { string.format(Text.CLICK_LINE, click and Text.ON or Text.OFF) }
  local keys = {}
  for key, widget in pairs(widgets) do
    if widget.secure then
      keys[#keys + 1] = key
    end
  end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local widget = widgets[key]
    local holder = widget.holder
    lines[#lines + 1] = string.format(Text.SECURE_LINE, key, tostring(holder:GetAttribute("type1") or Text.NONE),
      tostring(holder:GetAttribute("spell1") or Text.NONE), tostring(holder:GetAttribute("unit1") or Text.TARGET_UNIT),
      holder.mouseOn and Text.ON or Text.OFF, holder.passFailed and Text.PASS_FAILED or "",
      widget.pending and Text.YES or Text.NO)
  end
  local pending = Lockdown.Pending()
  lines[#lines + 1] = string.format(Text.QUEUE_LINE, #pending, #pending > 0 and table.concat(pending, ", ") or Text.NONE)
  for name, err in pairs(Lockdown.errors) do
    lines[#lines + 1] = string.format(Text.QUEUE_ERROR, name, err)
  end
  return lines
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
