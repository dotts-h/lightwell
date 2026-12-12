local _, ns = ...
local Text = ns.Text
local Families = ns.Families

-- The planner (docs/DESIGN-R4.md, Where each group sits): a pure function from the families to draw and the
-- layout inputs to every slot. Units are UI units from the feet point F, up positive. The groups sit around a
-- clear zone no slot, label or marker enters; pitch = icon + 4 u, so nothing overlaps at any size. Flank groups
-- fill columns of 5 outward from the zone; groups under the feet fill centred lines of 8 below every flank slot;
-- the trackers sit right of the under lines. Then the fit scans the inputs down until everything is inside the
-- safe box, and the invariant is checked again.
local Groups = {}
ns.Groups = Groups

Groups.ZONE = { half = 224, bottom = -60, top = 330 }
Groups.FLANK_TOP = 150
Groups.FLANK_ICON = 32
Groups.LINE_ICON = 36
Groups.PAD = 4
Groups.MARGIN = 8
Groups.PER_COLUMN = 5
Groups.PER_LINE = 8
Groups.SAFE = { side = 200, top = 8, bottom = 100 }
Groups.HANDLE = { width = 150, height = 22 }
Groups.LABEL = { char = 6, height = 12, above = 12 }
-- Inner to outer on a side, and top to bottom under the feet.
Groups.PRIORITY = { "strike", "heals", "buffs", "guard", "auras" }
Groups.CAPACITY = { auras = 2, buffs = 3, heals = 2, guard = 3, strike = 3 }
Groups.SIDE_LIMIT = { left = 3, right = 3, under = 2 }
Groups.TRACKERS = { "mana", "consumables" }
Groups.LABELS = { auras = Text.LABEL_AURAS, buffs = Text.LABEL_BUFFS, heals = Text.LABEL_HEALS, strike = Text.LABEL_UTILITIES,
  guard = Text.LABEL_UTILITIES }

local rankOf = {}
for index, group in ipairs(Groups.PRIORITY) do
  rankOf[group] = index
end

local function byPriority(a, b)
  return rankOf[a] < rankOf[b]
end

-- Each group's side from a profile's place table, checked key by key (docs/DESIGN-R4.md, settings rule 7): an
-- unknown value takes the default; a side asked by more groups than it holds sends the lowest-priority ones to
-- their default side, or to the first side with room in the order right, left, under. Returns the sides and one
-- line per move.
function Groups.Place(place, defaults)
  place = type(place) == "table" and place or {}
  local sides, moves = {}, {}
  for _, group in ipairs(Groups.PRIORITY) do
    local asked = place[group]
    sides[group] = Groups.SIDE_LIMIT[asked] and asked or defaults[group]
  end
  local function count(side)
    local members = {}
    for _, group in ipairs(Groups.PRIORITY) do
      if sides[group] == side then
        members[#members + 1] = group
      end
    end
    return members
  end
  for _, side in ipairs({ "under", "left", "right" }) do
    local members = count(side)
    while #members > Groups.SIDE_LIMIT[side] do
      local group = members[#members]
      local target = defaults[group]
      if target == side or #count(target) >= Groups.SIDE_LIMIT[target] then
        for _, other in ipairs({ "right", "left", "under" }) do
          if other ~= side and #count(other) < Groups.SIDE_LIMIT[other] then
            target = other
            break
          end
        end
      end
      sides[group] = target
      moves[#moves + 1] = string.format(Text.PLACEMENT_MOVED, Groups.LABEL_NAMES[group], Text.SIDE_NAMES[side],
        Text.SIDE_NAMES[side], Groups.SIDE_LIMIT[side], Text.SIDE_NAMES[target])
      members = count(side)
    end
  end
  return sides, moves
end
Groups.LABEL_NAMES = { auras = Text.GROUP_AURAS, buffs = Text.GROUP_BUFFS, heals = Text.GROUP_HEALS,
  strike = Text.GROUP_STRIKE, guard = Text.GROUP_GUARD }

-- Families into columns of 5: each new shelf starts a column; at most cap columns, the rest left out with the
-- last slot kept for the +N marker (the highest order left out first).
local function columnsOf(keys, cap)
  local columns, shelf = {}, false
  for _, key in ipairs(keys) do
    local row = Families.byId[key]
    local current = columns[#columns]
    local rowShelf = row and row.shelf or nil
    if current == nil or #current.keys >= Groups.PER_COLUMN or rowShelf ~= shelf then
      current = { keys = {}, shelf = rowShelf }
      columns[#columns + 1] = current
    end
    shelf = rowShelf
    current.keys[#current.keys + 1] = key
  end
  if #columns == 0 then
    columns[1] = { keys = {} }
  end
  local hidden = {}
  if #columns > cap then
    for index = cap + 1, #columns do
      for _, key in ipairs(columns[index].keys) do
        hidden[#hidden + 1] = key
      end
      columns[index] = nil
    end
    local last = columns[cap].keys
    while #last >= Groups.PER_COLUMN do
      table.insert(hidden, 1, table.remove(last))
    end
  end
  return columns, hidden
end

local function linesOf(keys, cap)
  local lines = {}
  for index, key in ipairs(keys) do
    local line = math.floor((index - 1) / Groups.PER_LINE) + 1
    lines[line] = lines[line] or { keys = {} }
    table.insert(lines[line].keys, key)
  end
  if #lines == 0 then
    lines[1] = { keys = {} }
  end
  local hidden = {}
  if #lines > cap then
    for index = cap + 1, #lines do
      for _, key in ipairs(lines[index].keys) do
        hidden[#hidden + 1] = key
      end
      lines[index] = nil
    end
    local last = lines[cap].keys
    while #last >= Groups.PER_LINE do
      table.insert(hidden, 1, table.remove(last))
    end
  end
  return lines, hidden
end

local function box(x, y, w, h, name)
  return { l = x - w / 2, r = x + w / 2, b = y - h / 2, t = y + h / 2, name = name }
end
Groups.Box = box

-- One placement at fixed numbers. state: spread, zoomScale, scale, gap, zone. Every open slot, filled or not, is
-- in plan.boxes so the fit and the checks see every place a spell can fill later.
function Groups.Layout(members, sides, state)
  local flank = Groups.FLANK_ICON * state.zoomScale * state.scale
  local lineIcon = Groups.LINE_ICON * state.zoomScale * state.scale
  local flankPitch, linePitch = flank + Groups.PAD, lineIcon + Groups.PAD
  local zoneScale = state.zone * state.spread
  local zone = { l = -Groups.ZONE.half * zoneScale, r = Groups.ZONE.half * zoneScale, b = Groups.ZONE.bottom * zoneScale,
    t = Groups.ZONE.top * zoneScale }
  local top = Groups.FLANK_TOP * state.spread
  local plan = { slots = {}, groups = {}, trackers = {}, zone = zone, boxes = {}, labels = {}, state = state, leftOut = {},
    sizes = { flank = flank, line = lineIcon } }
  local function addBox(b)
    plan.boxes[#plan.boxes + 1] = b
  end
  local lowest
  for side, sign in pairs({ left = -1, right = 1 }) do
    local onSide = {}
    for _, group in ipairs(Groups.PRIORITY) do
      if sides[group] == side then
        onSide[#onSide + 1] = group
      end
    end
    table.sort(onSide, byPriority)
    local x = (Groups.ZONE.half * zoneScale + Groups.MARGIN + flank / 2)
    for _, group in ipairs(onSide) do
      local columns, hidden = columnsOf(members[group] or {}, Groups.CAPACITY[group])
      local entry = { side = side, kind = "columns", size = flank, pitch = flankPitch, cells = {}, capacity = Groups.CAPACITY[group],
        overflow = hidden }
      for columnIndex, column in ipairs(columns) do
        local cx = sign * x
        local cell = { x = cx, shelf = column.shelf, used = #column.keys, slots = {} }
        for slotIndex = 1, Groups.PER_COLUMN do
          local sy = top - (slotIndex - 1) * flankPitch
          cell.slots[slotIndex] = { x = cx, y = sy }
          addBox(box(cx, sy, flank, flank, group .. " c" .. columnIndex .. " s" .. slotIndex))
        end
        for slotIndex, key in ipairs(column.keys) do
          plan.slots[key] = { x = cx, y = cell.slots[slotIndex].y, size = flank, group = group, cell = columnIndex, index = slotIndex }
        end
        entry.cells[columnIndex] = cell
        if columnIndex < #columns then
          x = x + flankPitch
        end
      end
      if #hidden > 0 then
        local cell = entry.cells[#entry.cells]
        local spot = cell.slots[Groups.PER_COLUMN]
        entry.marker = { x = spot.x, y = spot.y, size = flank, n = #hidden }
        for _, key in ipairs(hidden) do
          plan.leftOut[key] = group
        end
      end
      local inner, outer = entry.cells[1].x, entry.cells[#entry.cells].x
      local text = Groups.LABELS[group]
      local width = #text * Groups.LABEL.char
      local cx = (inner + outer) / 2
      local innerEdge = inner - sign * flank / 2
      if sign < 0 then
        cx = math.min(cx, innerEdge - width / 2)
      else
        cx = math.max(cx, innerEdge + width / 2)
      end
      entry.label = { x = cx, y = top + flank / 2 + Groups.LABEL.above, w = width, h = Groups.LABEL.height, text = text, group = group }
      plan.groups[group] = entry
      local bottom = top - (Groups.PER_COLUMN - 1) * flankPitch - flank / 2
      lowest = math.min(lowest or bottom, bottom)
      x = x + flankPitch + state.gap
    end
  end
  local under = {}
  for _, group in ipairs(Groups.PRIORITY) do
    if sides[group] == "under" then
      under[#under + 1] = group
    end
  end
  local stripTop = zone.b - Groups.MARGIN
  if lowest ~= nil then
    stripTop = math.min(stripTop, lowest - Groups.PAD)
  end
  local firstY = stripTop - lineIcon / 2
  local lineIndex = 0
  local lineEdge = 0
  for _, group in ipairs(under) do
    local lines, hidden = linesOf(members[group] or {}, #under == 1 and 2 or 1)
    local entry = { side = "under", kind = "lines", size = lineIcon, pitch = linePitch, cells = {},
      capacity = #under == 1 and 2 or 1, overflow = hidden }
    for index, line in ipairs(lines) do
      lineIndex = lineIndex + 1
      local y = firstY - (lineIndex - 1) * linePitch
      -- A full line with a +N marker is centred on all its slots, so the marker sits in a reserved box.
      local count = (#hidden > 0 and index == #lines) and Groups.PER_LINE or #line.keys
      local first = -(count - 1) * linePitch / 2
      local cell = { y = y, used = #line.keys, slots = {}, first = first }
      for slotIndex = 1, Groups.PER_LINE do
        local sx = (slotIndex - (Groups.PER_LINE + 1) / 2) * linePitch
        addBox(box(sx, y, lineIcon, lineIcon, group .. " l" .. index .. " s" .. slotIndex))
      end
      for slotIndex = 1, Groups.PER_LINE do
        cell.slots[slotIndex] = { x = first + (slotIndex - 1) * linePitch, y = y }
      end
      for slotIndex, key in ipairs(line.keys) do
        plan.slots[key] = { x = cell.slots[slotIndex].x, y = y, size = lineIcon, group = group, cell = index, index = slotIndex }
      end
      entry.cells[index] = cell
      lineEdge = math.max(lineEdge, (Groups.PER_LINE / 2 - 0.5) * linePitch + lineIcon / 2)
    end
    if #hidden > 0 then
      local cell = entry.cells[#entry.cells]
      local spot = cell.slots[Groups.PER_LINE]
      entry.marker = { x = spot.x, y = spot.y, size = lineIcon, n = #hidden }
      for _, key in ipairs(hidden) do
        plan.leftOut[key] = group
      end
    end
    local text = Groups.LABELS[group]
    local width = #text * Groups.LABEL.char
    -- Left of the whole reserved line, so the label never sits in a slot a spell can fill later.
    local cell = entry.cells[1]
    local firstEdge = -(Groups.PER_LINE / 2 - 0.5) * linePitch - lineIcon / 2
    entry.label = { x = firstEdge - Groups.MARGIN - width / 2, y = cell.y, w = width, h = Groups.LABEL.height, text = text,
      group = group }
    plan.groups[group] = entry
  end
  local trackerX = math.max(zone.r, lineEdge) + Groups.MARGIN + lineIcon / 2
  for index, key in ipairs(Groups.TRACKERS) do
    local tx = trackerX + (index - 1) * linePitch
    plan.trackers[key] = { x = tx, y = firstY, size = lineIcon }
    addBox(box(tx, firstY, lineIcon, lineIcon, key))
  end
  for _, group in ipairs(Groups.PRIORITY) do
    local entry = plan.groups[group]
    if entry ~= nil then
      local label = entry.label
      label.box = box(label.x, label.y, label.w, label.h, "label " .. group)
      plan.labels[#plan.labels + 1] = label
    end
  end
  local handleRight = zone.l - Groups.MARGIN
  plan.handle = { l = handleRight - Groups.HANDLE.width, r = handleRight, b = zone.t - Groups.HANDLE.height, t = zone.t }
  return plan
end

local function overlaps(a, b)
  return a.l < b.r and b.l < a.r and a.b < b.t and b.b < a.t
end
Groups.Overlaps = overlaps

-- The safe box in F's units: UIParent minus 200 u each side, 8 u at the top and 100 u at the bottom.
function Groups.Safe(offset, screen)
  local halfW, halfH = screen.w / 2, screen.h / 2
  return { l = -halfW + Groups.SAFE.side - offset.x, r = halfW - Groups.SAFE.side - offset.x,
    b = -halfH + Groups.SAFE.bottom - offset.y, t = halfH - Groups.SAFE.top - offset.y }
end

local function inside(b, safe)
  return b.l >= safe.l - 1e-6 and b.r <= safe.r + 1e-6 and b.b >= safe.b - 1e-6 and b.t <= safe.t + 1e-6
end

-- A label whose box would cross the zone, a slot or an earlier label is not drawn (Fable R4B W2).
local function settleLabels(plan)
  local kept = {}
  for _, label in ipairs(plan.labels) do
    local clash = overlaps(label.box, plan.zone)
    for _, b in ipairs(plan.boxes) do
      clash = clash or overlaps(label.box, b)
    end
    for _, other in ipairs(kept) do
      clash = clash or overlaps(label.box, other.box)
    end
    label.hidden = clash or nil
    if not clash then
      kept[#kept + 1] = label
    end
  end
end

local function fits(plan, safe)
  for _, b in ipairs(plan.boxes) do
    if not inside(b, safe) then
      return false
    end
  end
  for _, label in ipairs(plan.labels) do
    if not label.hidden and not inside(label.box, safe) then
      return false
    end
  end
  return true
end

-- The invariant, checked on the final plan: no two boxes overlap, none enters the zone. Returns failure lines.
function Groups.Check(plan)
  local all = {}
  for _, b in ipairs(plan.boxes) do
    all[#all + 1] = b
  end
  for _, label in ipairs(plan.labels) do
    if not label.hidden then
      all[#all + 1] = label.box
    end
  end
  local failures = {}
  for i = 1, #all do
    if overlaps(all[i], plan.zone) then
      failures[#failures + 1] = string.format(Text.LAYOUT_CHECK_FAILED, all[i].name, Text.ZONE_NAME)
    end
    for j = i + 1, #all do
      if overlaps(all[i], all[j]) then
        failures[#failures + 1] = string.format(Text.LAYOUT_CHECK_FAILED, all[i].name, all[j].name)
      end
    end
  end
  return failures
end

-- The fit stages, in the order they give way: each scanned down from the asked value to its floor in fixed steps,
-- everything placed again at each step (Fable R4 clear-zone review 3, NW2).
Groups.STAGES = {
  { key = "spread", floor = 1, step = 0.01, line = Text.FIT_SPREAD },
  { key = "gap", floor = 8, step = 4, line = Text.FIT_GAP },
  { key = "zoomScale", floor = 1, step = 0.01, line = Text.FIT_ZOOM_SCALE },
  { key = "scale", floor = 0.7, step = 0.01, line = Text.FIT_SCALE },
  { key = "zone", floor = 0.8, step = 0.01, line = Text.FIT_ZONE },
}

local function settle(members, sides, state, safe)
  local plan = Groups.Layout(members, sides, state)
  settleLabels(plan)
  return plan, fits(plan, safe)
end

-- The plan for the families to draw and the inputs: { spread, zoomScale, scale, gap, zone, place, offset, screen }.
function Groups.Plan(members, inputs)
  local sides, moves = Groups.Place(inputs.place, inputs.defaults or ns.Profile.PLACE)
  local safe = Groups.Safe(inputs.offset, inputs.screen)
  local state = { spread = inputs.spread, zoomScale = inputs.zoomScale, scale = inputs.scale, gap = inputs.gap, zone = inputs.zone }
  local gave = {}
  local plan, ok = settle(members, sides, state, safe)
  for _, stage in ipairs(Groups.STAGES) do
    if ok then
      break
    end
    -- The scan runs on the step's grid (2.11 asked tries 2.10, 2.09, ...), so the report names round values.
    local asked = state[stage.key]
    local grid = math.ceil(asked / stage.step - 1e-6) - 1
    local last = math.floor(stage.floor / stage.step + 0.5)
    for index = grid, last, -1 do
      state[stage.key] = math.max(stage.floor, math.floor(index * stage.step * 1e6 + 0.5) / 1e6)
      plan, ok = settle(members, sides, state, safe)
      if ok then
        break
      end
    end
    if asked > state[stage.key] then
      gave[#gave + 1] = string.format(stage.line, asked, state[stage.key])
    end
  end
  if not ok then
    gave[#gave + 1] = Text.FIT_NONE
  end
  plan.sides, plan.moves, plan.safe = sides, moves, safe
  plan.fit = { fits = ok, gave = gave, state = state }
  plan.check = Groups.Check(plan)
  return plan
end
