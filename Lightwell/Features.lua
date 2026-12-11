local _, ns = ...
local Text = ns.Text
local Spells = ns.Spells

-- The feature registry. A feature is data: the spells it needs (any one known is enough), the events
-- it listens to, optional event handlers that update its own state, and a pure view that turns the
-- read context into HUD rows. The gate decides which features run and says why the rest do not.
local Features = { list = {}, byKey = {} }
ns.Features = Features

-- feature = { key, label, needs = { spell keys }, events = { names }, on = { EVENT = fn(state, ctx, ...) },
--             tick = fn(state, ctx), view = fn(ctx, state) -> rows, lines = fn(ctx, state) -> report lines }
function Features.Register(feature)
  assert(type(feature.key) == "string" and Features.byKey[feature.key] == nil, "feature key")
  assert(type(feature.view) == "function", "feature view")
  feature.needs = feature.needs or {}
  feature.events = feature.events or {}
  feature.on = feature.on or {}
  feature.state = feature.state or {}
  Features.list[#Features.list + 1] = feature
  Features.byKey[feature.key] = feature
end

local function needsText(feature, snapshot)
  local names, secret = {}, false
  for _, key in ipairs(feature.needs) do
    names[#names + 1] = Spells.byKey[key].name
    local spell = snapshot[key]
    secret = secret or (spell ~= nil and spell.known == nil)
  end
  return string.format(secret and Text.OFF_SECRET or Text.OFF_UNLEARNED, table.concat(names, Text.OR))
end

-- Each feature's gate state, in registry order: { feature, active = true } or { feature, reason = text }.
function Features.Gate(snapshot, settings)
  local states = {}
  for _, feature in ipairs(Features.list) do
    local state = { feature = feature }
    if settings.features[feature.key] == false then
      state.reason = Text.OFF_OPTIONS
    else
      local known = #feature.needs == 0
      for _, key in ipairs(feature.needs) do
        known = known or Spells.Known(snapshot, key)
      end
      if known then
        state.active = true
      else
        state.reason = needsText(feature, snapshot)
      end
    end
    states[#states + 1] = state
  end
  return states
end

-- Every event any feature listens to, sorted, without duplicates.
function Features.Events()
  local seen, events = {}, {}
  for _, feature in ipairs(Features.list) do
    for _, event in ipairs(feature.events) do
      if not seen[event] then
        seen[event] = true
        events[#events + 1] = event
      end
    end
  end
  table.sort(events)
  return events
end
