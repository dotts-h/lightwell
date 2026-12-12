local _, ns = ...
local Text = ns.Text
local Spells = ns.Spells
local Families = ns.Families
local Groups = ns.Groups

-- Which icons the HUD draws and where, from the spellbook (docs/DESIGN-R4.md): the members of each group (known
-- families, hidden ones and replaced ones left out, unsorted spells at the end of their strip), the live plan,
-- and the applied record: the inputs and the plan the last out-of-combat layout applied. While in combat every
-- draw reads the record, never the live inputs (the freeze); a family that first appears in combat takes the
-- next free slot of a column or line its group already had open, from an overlay on top of the record.
local Layout = {}
ns.Layout = Layout

-- Trackers: not spells; shown only while a feature patches show = true. item: the default art.
Layout.TRACKERS = { mana = { item = 13444 }, consumables = { item = 13511 } }
-- The layout settings the record keeps (Fable R4 settings B3); the fade and the labels apply at once and are
-- read live from the profile the record names (Fable R4B B1).
Layout.FROZEN_KEYS = { "hidden", "place", "gap", "zone", "scale", "zoom", "click", "icons" }

-- The spec, and the rule that chose it: 1 pinned with /lw spec, 2 talent points (Holy when it has more points
-- than the other two trees together), 3 spells when the trees are unreadable.
function Layout.Choose(snapshot, pinned, points)
  if pinned == "holy" or pinned == "prot" then
    return pinned, 1
  end
  if points ~= nil then
    return points[1] > points[2] + points[3] and "holy" or "prot", 2
  end
  local holy = (Spells.Known(snapshot, "holyShock") or Spells.Known(snapshot, "divineFavor"))
    and not Spells.Known(snapshot, "holyShield")
  return holy and "holy" or "prot", 3
end

local function orderOf(key)
  local row = Families.byId[key]
  return row and row.order or 0
end

local function byOrder(a, b)
  local oa, ob = orderOf(a), orderOf(b)
  if oa ~= ob then
    return oa < ob
  end
  return a < b
end

-- Why a family has no icon, or nil when it has one: "unlearned", "secret", "replaced", "hidden", "none".
function Layout.Why(key, snapshot, hidden)
  local row = Families.byId[key]
  if Families.Group(row) == nil then
    return "none"
  end
  local spell = snapshot[key]
  if spell == nil or spell.known ~= true then
    return (spell ~= nil and spell.known == nil) and "secret" or "unlearned"
  end
  for _, other in ipairs(Families.LIST) do
    if other.replaces == key and Spells.Known(snapshot, other.id) then
      return "replaced"
    end
  end
  if hidden ~= nil and hidden[key] then
    return "hidden"
  end
  return nil
end

-- The families to draw, per planner group, in slot order.
function Layout.Members(snapshot, hidden)
  local members = { auras = {}, buffs = {}, heals = {}, strike = {}, guard = {} }
  for _, row in ipairs(Families.LIST) do
    if Layout.Why(row.id, snapshot, hidden) == nil then
      table.insert(members[Families.Group(row)], row.id)
    end
  end
  for _, entry in ipairs(snapshot.unsorted or {}) do
    if not (hidden and hidden[entry.key]) then
      table.insert(members[entry.strip], entry.key)
    end
  end
  for _, list in pairs(members) do
    table.sort(list, byOrder)
  end
  return members
end

-- The first key of set in slot order among the members drawn, or nil (the warn border's icon). A key the planner
-- left out for space is skipped (leftOut).
function Layout.FirstOf(set, members, leftOut)
  local best
  for _, list in pairs(members or {}) do
    for _, key in ipairs(list) do
      if set[key] and not (leftOut and leftOut[key]) and (best == nil or byOrder(key, best)) then
        best = key
      end
    end
  end
  return best
end

local function copy(value)
  if type(value) ~= "table" then
    return value
  end
  local out = {}
  for key, inner in pairs(value) do
    out[key] = copy(inner)
  end
  return out
end

local function screen()
  local parent = UIParent
  local ok, w = pcall(parent.GetWidth, parent)
  local okH, h = pcall(parent.GetHeight, parent)
  w = ok and ns.Read.Plain(w, "number") or nil
  h = okH and ns.Read.Plain(h, "number") or nil
  if w == nil or w <= 0 or h == nil or h <= 0 then
    return { w = 1365, h = 768, guessed = true }
  end
  return { w = w, h = h }
end

-- The live view: members and plan from the live snapshot, zoom and profile. context: { snapshot, profile,
-- profileName, perSpec, pin, spec }.
local cache = {}

local function signature(members, inputs)
  local parts = {}
  for _, group in ipairs(Groups.PRIORITY) do
    parts[#parts + 1] = group .. "=" .. table.concat(members[group], ",") .. ";" .. tostring(inputs.place[group])
  end
  for _, key in ipairs({ "spread", "zoomScale", "scale", "gap", "zone" }) do
    parts[#parts + 1] = tostring(inputs[key])
  end
  parts[#parts + 1] = inputs.offset.x .. "," .. inputs.offset.y .. "," .. inputs.screen.w .. "x" .. inputs.screen.h
  return table.concat(parts, "|")
end

function Layout.Live(context)
  local profile = context.profile
  local members = Layout.Members(context.snapshot, profile.hidden)
  local zoom = ns.Zoom.Current()
  local inputs = { spread = zoom.spread, zoomScale = zoom.scale, scale = profile.scale, gap = profile.gap, zone = profile.zone,
    place = profile.place, offset = { x = profile.icons.x, y = profile.icons.y }, screen = screen() }
  local key = signature(members, inputs)
  if cache.key ~= key then
    cache.key, cache.plan = key, Groups.Plan(members, inputs)
  end
  local settings = {}
  for _, name in ipairs(Layout.FROZEN_KEYS) do
    settings[name] = copy(profile[name])
  end
  return { plan = cache.plan, members = members, inputs = inputs, settings = settings, profileName = context.profileName,
    perSpec = context.perSpec, pin = context.pin, spec = context.spec }
end

local record
local overlay

-- Saves the view an out-of-combat draw applied: the freeze for the next fight.
function Layout.Save(view, now)
  record = view
  record.at = now
  overlay = { used = {}, slots = {}, waits = {} }
end

-- Dropped inside Lockdown.Flush, just before the queued jobs run (Fable R4 B2).
function Layout.Drop()
  record, overlay = nil, nil
end

function Layout.Record()
  return record
end

-- The view a draw in combat reads: the record, or, when none exists (a load in combat, a layout job that raised),
-- the live inputs, which then become the record.
function Layout.Frozen(context, now)
  if record == nil then
    Layout.Save(Layout.Live(context), now)
    record.fromCombat = true
  end
  overlay.waits = {}
  return { plan = record.plan, members = Layout.Members(context.snapshot, record.settings.hidden), settings = record.settings,
    profileName = record.profileName, spec = record.spec, frozen = true }
end

local function fitsAt(view, key, b)
  local plan = view.plan
  if Groups.Overlaps(b, plan.zone) then
    return false
  end
  local safe = plan.safe
  if b.l < safe.l or b.r > safe.r or b.b < safe.b or b.t > safe.t then
    return false
  end
  for other, slot in pairs(plan.slots) do
    if other ~= key and Groups.Overlaps(b, Groups.Box(slot.x, slot.y, slot.size, slot.size)) then
      return false
    end
  end
  for other, slot in pairs(overlay.slots) do
    if other ~= key and Groups.Overlaps(b, Groups.Box(slot.x, slot.y, slot.size, slot.size)) then
      return false
    end
  end
  for _, slot in pairs(plan.trackers) do
    if Groups.Overlaps(b, Groups.Box(slot.x, slot.y, slot.size, slot.size)) then
      return false
    end
  end
  for _, label in ipairs(plan.labels) do
    if not label.hidden and Groups.Overlaps(b, label.box) then
      return false
    end
  end
  return true
end

-- The slot of a family that first appears in combat: the next free slot of its shelf's column, or of a line its
-- group already had open, never a new column or line, and only where it clears everything else (Fable R4B W4).
-- nil and the reason it waits otherwise.
function Layout.Arrive(key, group)
  if overlay.slots[key] ~= nil then
    return overlay.slots[key]
  end
  local entry = record.plan.groups[group]
  local row = Families.byId[key]
  local shelf = row and row.shelf or nil
  local per = entry.kind == "columns" and Groups.PER_COLUMN or Groups.PER_LINE
  local chosen
  for index, cell in ipairs(entry.cells) do
    if entry.kind == "lines" or cell.shelf == shelf or (cell.used == 0 and cell.shelf == nil) then
      chosen = index
    end
  end
  if chosen ~= nil then
    local cell = entry.cells[chosen]
    local used = cell.used + (overlay.used[group .. chosen] or 0)
    local free = used + 1
    if entry.marker ~= nil and chosen == #entry.cells then
      per = per - 1
    end
    if free <= per then
      local spot = cell.slots[free]
      local slot = { x = spot.x, y = spot.y, size = entry.size, group = group, arrival = true }
      if fitsAt(record, key, Groups.Box(slot.x, slot.y, slot.size, slot.size)) then
        overlay.used[group .. chosen] = (overlay.used[group .. chosen] or 0) + 1
        overlay.slots[key] = slot
        return slot
      end
    end
  end
  local why = string.format(entry.kind == "columns" and Text.WAITS_COLUMN or Text.WAITS_LINE, Groups.LABEL_NAMES[group])
  overlay.waits[#overlay.waits + 1] = string.format(Text.WAITS_ONE, Spells.Name(key), why)
  return nil, why
end

-- Report lines for the spells waiting for the end of combat, or nil.
function Layout.Waits()
  return overlay and overlay.waits or {}
end
