local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells
local Features = ns.Features
local Layout = ns.Layout
local Icons = ns.Icons

-- The /lw report text: the self-check. What the client is, which spells and talents were detected and
-- how, which features run and why the others do not, what HealKit covers, how each kind of read
-- answered this session, and where each runtime value came from. Built fresh on every open.
local Report = {}
ns.Report = Report

local function spellLine(entry, spell)
  local state = spell.known == true and Text.KNOWN or spell.known == false and Text.UNKNOWN or Text.SECRET
  local rank = spell.rank and string.format(Text.RANK, spell.rank, spell.maxRank or "?") or ""
  return string.format(Text.SPELL_LINE, entry.name, state, tostring(spell.id), rank, entry.source)
end

local function pathLine(kind, counts)
  local parts = {}
  for status, count in pairs(counts) do
    parts[#parts + 1] = string.format("%s %d", status, count)
  end
  table.sort(parts)
  return string.format(Text.PATH_LINE, kind, table.concat(parts, ", "))
end

local function layoutLines(add, snapshot)
  local info = ns.Core.Layout()
  add(Text.H_LAYOUT)
  local rule = Text.LAYOUT_RULES[info.rule]
  if info.rule == 3 then
    rule = string.format(rule, tostring(info.why))
  end
  add(string.format(Text.LAYOUT_LINE, Text.LAYOUT_NAMES[info.name], info.rule, rule))
  if info.points ~= nil then
    add(string.format(Text.LAYOUT_POINTS, info.points[1], info.points[2], info.points[3]))
  else
    add(string.format(Text.LAYOUT_NO_POINTS, tostring(info.why)))
  end
  add(string.format(Text.H_ICONS, Text.LAYOUT_NAMES[info.name]))
  local inLayout = {}
  for _, key in ipairs(Layout.Keys(info.name)) do
    inLayout[key] = true
    local widget = Icons.Widget(key)
    local name = Layout.ICONS[key].tracker and Text.TRACKER_NAMES[key] or Spells.Name(key)
    if Icons.shown ~= nil and Icons.shown[key] then
      local spell = snapshot[key]
      local detail = ""
      if spell ~= nil then
        detail = (spell.rank and string.format(Text.RANK, spell.rank, spell.maxRank or "?") or "")
          .. string.format(Text.ICON_SWEEP, tostring(widget.sweep))
          .. string.format(Text.ICON_RANGE_STATE, tostring(widget.range or Text.NONE))
          .. string.format(Text.ICON_USABLE_STATE, tostring(widget.usable or "?"))
      end
      add(string.format(Text.ICON_SHOWN, name, spell and tostring(spell.id) or Text.NONE, detail))
    else
      local why = Icons.Broken(key) and "broken" or (widget ~= nil and widget.unsafe and "mouse")
        or Layout.Hidden(key, snapshot, Icons.Patch(key))
      add(string.format(Text.ICON_HIDDEN, name, Text.HIDDEN_WHY[why or "idle"]))
    end
  end
  local elsewhere = {}
  for _, entry in ipairs(Spells.LIST) do
    if not inLayout[entry.key] and Layout.ICONS[entry.key] ~= nil and Spells.Known(snapshot, entry.key) then
      elsewhere[#elsewhere + 1] = Spells.Name(entry.key)
    end
  end
  if #elsewhere > 0 then
    add(string.format(Text.ICONS_ELSEWHERE, table.concat(elsewhere, ", ")))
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
  for _, entry in ipairs(Spells.LIST) do
    add(spellLine(entry, ctx.snapshot[entry.key]))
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
