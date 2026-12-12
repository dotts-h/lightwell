local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Features = ns.Features
local Layout = ns.Layout
local Icons = ns.Icons
local Families = ns.Families
local Groups = ns.Groups

-- The /lw report text: the self-check. What the client is, which spells and talents were detected and
-- how, which features run and why the others do not, what HealKit covers, how each kind of read
-- answered this session, and where each runtime value came from. Built fresh on every open.
local Report = {}
ns.Report = Report

local function spellLine(row, spell)
  local state = spell.known == true and Text.KNOWN or spell.known == false and Text.UNKNOWN or Text.SECRET
  local rank = spell.rank and string.format(Text.RANK, spell.rank, spell.maxRank or "?") or ""
  local source = (spell.via or Text.NONE) .. (row.flag and ("; " .. row.flag) or "")
  return string.format(Text.SPELL_LINE, row.name, state, tostring(spell.id), rank, source)
end

local function pathLine(kind, counts)
  local parts = {}
  for status, count in pairs(counts) do
    parts[#parts + 1] = string.format("%s %d", status, count)
  end
  table.sort(parts)
  return string.format(Text.PATH_LINE, kind, table.concat(parts, ", "))
end

local function iconDetail(key, snapshot)
  local widget = Icons.Widget(key)
  local spell = snapshot[key]
  if widget == nil or spell == nil then
    return ""
  end
  return string.format(Text.ICON_SWEEP, tostring(widget.sweep))
    .. string.format(Text.ICON_RANGE_STATE, tostring(widget.range or Text.NONE))
    .. string.format(Text.ICON_USABLE_STATE, tostring(widget.usable or "?"))
end

-- "Group Buffs (2 of 3 columns): Seal of Righteousness r2 20287 (book), ..."
local function groupLines(add, view, snapshot)
  local plan = view.plan
  local overflow = {}
  for _, group in ipairs(Groups.PRIORITY) do
    local entry = plan.groups[group]
    local parts = {}
    for _, key in ipairs(view.members[group]) do
      if Icons.shown ~= nil and Icons.shown[key] then
        local spell = snapshot[key]
        parts[#parts + 1] = string.format(Text.GROUP_ENTRY, Spells.Name(key), spell.rank and string.format(Text.GROUP_RANK, spell.rank) or "",
          tostring(spell.id), tostring(spell.via or "?")) .. iconDetail(key, snapshot)
      end
    end
    local used = 0
    for _, cell in ipairs(entry.cells) do
      used = used + (cell.used > 0 and 1 or 0)
    end
    add(string.format(Text.GROUP_REPORT, Groups.LABEL_NAMES[group], math.max(used, 1), entry.capacity, Text.KINDS[entry.kind],
      #parts > 0 and table.concat(parts, ", ") or Text.NONE))
    if #entry.overflow > 0 then
      local names = {}
      for _, key in ipairs(entry.overflow) do
        names[#names + 1] = Spells.Name(key)
      end
      overflow[#overflow + 1] = string.format(Text.OVERFLOW_LINE, Groups.LABEL_NAMES[group], Text.KINDS[entry.kind], entry.capacity,
        table.concat(names, ", "))
    end
  end
  for _, line in ipairs(#overflow > 0 and overflow or { Text.OVERFLOW_NONE }) do
    add(line)
  end
end

local function layoutLines(add, snapshot)
  local info = ns.Core.Spec()
  add(Text.H_LAYOUT)
  local rule = Text.LAYOUT_RULES[info.rule]
  if info.rule == 3 then
    rule = string.format(rule, tostring(info.why))
  end
  add(string.format(Text.LAYOUT_LINE, Text.SPEC_NAMES[info.name], info.rule, rule))
  if info.points ~= nil then
    add(string.format(Text.LAYOUT_POINTS, info.points[1], info.points[2], info.points[3]))
  else
    add(string.format(Text.LAYOUT_NO_POINTS, tostring(info.why)))
  end
  local view = Icons.view
  if view == nil then
    return
  end
  add(string.format(Text.H_GROUPS, Text.SPEC_NAMES[view.spec] or tostring(view.spec), tostring(view.profileName)))
  groupLines(add, view, snapshot)
  local plan = view.plan
  local none, hidden = {}, {}
  for _, row in ipairs(Families.LIST) do
    local why = Layout.Why(row.id, snapshot, view.settings.hidden)
    if why == "none" and Spells.Known(snapshot, row.id) and row.variantOf == nil then
      none[#none + 1] = string.format(Text.NO_GROUP_ONE, Spells.Name(row.id), tostring(snapshot[row.id].id), row.why or Text.NONE)
    elseif why == nil and not (Icons.shown and Icons.shown[row.id]) then
      local widget = Icons.Widget(row.id)
      why = Icons.Broken(row.id) and "broken" or (widget ~= nil and widget.unsafe and "mouse")
        or (plan.leftOut[row.id] and "overflow") or "waits"
      hidden[#hidden + 1] = string.format(Text.FAMILY_HIDDEN, Spells.Name(row.id), Text.WHY[why])
    elseif why == "hidden" or why == "replaced" then
      hidden[#hidden + 1] = string.format(Text.FAMILY_HIDDEN, Spells.Name(row.id), Text.WHY[why])
    end
  end
  add(string.format(Text.NO_GROUP_LINE, #none > 0 and table.concat(none, ", ") or Text.NONE))
  local unsorted = {}
  for _, entry in ipairs(snapshot.unsorted or {}) do
    unsorted[#unsorted + 1] = string.format(Text.UNSORTED_ONE, entry.name, entry.spellID, Groups.LABEL_NAMES[entry.strip])
  end
  add(string.format(Text.UNSORTED_LINE, #unsorted > 0 and table.concat(unsorted, "; ") or Text.NONE))
  for _, line in ipairs(hidden) do
    add(line)
  end
  for _, key in ipairs(Groups.TRACKERS) do
    local shown = Icons.shown ~= nil and Icons.shown[key]
    add(string.format(Text.ICON_TRACKER, Text.TRACKER_NAMES[key], shown and Text.SHOWN or Text.TRACKER_IDLE))
  end
  local waits = Layout.Waits()
  add(string.format(Text.WAITS_LINE_REPORT, #waits > 0 and table.concat(waits, ", ") or Text.NONE))
  for _, line in ipairs(#plan.fit.gave > 0 and plan.fit.gave or { Text.FIT_OK }) do
    add(line)
  end
  for _, line in ipairs(plan.moves) do
    add(line)
  end
  for _, line in ipairs(plan.check) do
    add(line)
  end
  local record = Layout.Record()
  if record == nil then
    add(Text.APPLIED_NONE)
  else
    local state = record.plan.fit.state
    add(string.format(Text.APPLIED_LINE, string.format("%.1f", record.at or 0), state.spread, state.zoomScale, state.scale, state.gap, state.zone,
      record.inputs.offset.x, record.inputs.offset.y, record.inputs.screen.w, record.inputs.screen.h, tostring(record.spec),
      tostring(record.profileName), view.frozen and Text.YES or Text.NO))
  end
  for _, line in ipairs(Icons.Lines()) do
    add(line)
  end
end

function Report.Lines()
  local Core = ns.Core
  local ctx = Core.Context()
  local lines = {}
  local function add(line)
    lines[#lines + 1] = line
  end
  local build = GetBuildInfo and { pcall(GetBuildInfo) } or {}
  add(string.format(Text.REPORT_HEAD, Core.name, tostring(Read.Plain(build[2], "string") or "?"),
    tostring(Read.Plain(build[5], "number") or "?"), tostring(Read.Class() or "?")))
  add(string.format(Text.COMBAT_LINE, ctx.combat == true and Text.YES or ctx.combat == false and Text.NO or Text.SECRET))
  layoutLines(add, ctx.snapshot)

  add(Text.H_FEATURES)
  for _, state in ipairs(Features.Gate(ctx.snapshot, ctx.settings)) do
    add(string.format(Text.FEATURE_LINE, state.feature.label, state.active and Text.ACTIVE or Text.OFF .. ": " .. state.reason))
  end

  add(Text.H_SPELLS)
  add(string.format(Text.TALENT_PATH, ctx.snapshot.talentPath or "?"))
  for _, row in ipairs(Families.LIST) do
    if not row.unsorted then
      add(spellLine(row, ctx.snapshot[row.id]))
    end
  end

  add(Text.H_HEALKIT)
  local healKit = ctx.healKit
  if not healKit.loaded then
    add(Text.HEALKIT_ABSENT)
  else
    add(string.format(Text.HEALKIT_LINE, healKit.blessings and Text.YES or Text.NO, healKit.oath and Text.YES or Text.NO))
    if not healKit.recognised then
      add(Text.HEALKIT_UNRECOGNISED)
    end
  end

  add(Text.H_VALUES)
  for _, feature in ipairs(Features.list) do
    if feature.lines ~= nil then
      local ok, extra = pcall(feature.lines, ctx, feature.state)
      for _, line in ipairs(ok and extra or { string.format(Text.LINES_FAILED, feature.label, tostring(extra)) }) do
        add(line)
      end
    end
  end

  add(Text.H_SECURE)
  for _, line in ipairs(ns.Zoom.Lines()) do
    add(line)
  end
  for _, line in ipairs(Icons.SecureLines()) do
    add(line)
  end

  add(Text.H_BUFF_READS)
  for _, line in ipairs(ns.Auras.Lines(ctx.now)) do
    add(line)
  end

  add(Text.H_READS)
  local kinds = {}
  for kind in pairs(Read.paths) do
    kinds[#kinds + 1] = kind
  end
  table.sort(kinds)
  for _, kind in ipairs(kinds) do
    add(pathLine(kind, Read.paths[kind]))
  end
  if #kinds == 0 then
    add(Text.NO_READS)
  end
  if #Core.failedEvents > 0 then
    add(string.format(Text.FAILED_EVENTS, table.concat(Core.failedEvents, ", ")))
  end
  for key, err in pairs(Core.notes) do
    add(string.format(Text.VIEW_FAILED, key, err))
  end
  return lines
end

function Report.Text()
  return table.concat(Report.Lines(), "\n")
end
