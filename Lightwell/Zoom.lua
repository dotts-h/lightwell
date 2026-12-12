local _, ns = ...
local Text = ns.Text
local Read = ns.Read

-- The HUD follows the camera distance. Zoomed in, the character fills the screen, so the icons spread out from
-- the feet point and grow a little; from FAR out they sit exactly where the fixed layout puts them. The zoom is
-- polled read-only (GetCameraZoom, HealKit Showcase.lua:588 calls it on this client): no camera function is
-- hooked or called. Indoors, walls push the camera in without changing that value, so IsIndoors caps it.
local Zoom = {}
ns.Zoom = Zoom

-- The one read of the camera Lightwell makes; the mouse lint allows exactly this line (Lint.ZOOM_SITE).
local readZoom = GetCameraZoom

Zoom.NEAR = 2
Zoom.FAR = 15
Zoom.SPREAD_NEAR = 2.2
Zoom.SCALE_NEAR = 1.3
Zoom.STEP = 0.05
Zoom.INDOOR_ZOOM = 6
Zoom.POLL = 0.1

-- spread and scale for a zoom in yards: exactly 1 and 1 from FAR out or with no zoom, the NEAR values at NEAR
-- and closer, linear between.
function Zoom.Factors(zoom)
  if type(zoom) ~= "number" or zoom ~= zoom then
    return 1, 1
  end
  local t = (zoom - Zoom.NEAR) / (Zoom.FAR - Zoom.NEAR)
  if t >= 1 then
    return 1, 1
  end
  if t <= 0 then
    return Zoom.SPREAD_NEAR, Zoom.SCALE_NEAR
  end
  return Zoom.SPREAD_NEAR * (1 - t) + t, Zoom.SCALE_NEAR * (1 - t) + t
end

-- The zoom to lay out by and where it came from, or nil and why not.
function Zoom.Read()
  if type(readZoom) ~= "function" then
    return nil, "missing"
  end
  local ok, zoom = pcall(readZoom)
  if not ok or Read.Plain(zoom, "number") == nil then
    return nil, "unreadable"
  end
  local indoors = type(IsIndoors) == "function" and Read.Plain(select(2, pcall(IsIndoors)), "boolean") == true
  if indoors and zoom > Zoom.INDOOR_ZOOM then
    return Zoom.INDOOR_ZOOM, "indoors", zoom
  end
  return zoom, "GetCameraZoom", zoom
end

local function sample(fn, ...)
  if type(fn) ~= "function" then
    return Text.ZOOM_ABSENT, "nil", "-"
  end
  local ok, value = pcall(fn, ...)
  if not ok then
    return Text.ZOOM_PRESENT, "error", tostring(value)
  end
  if Read.IsSecret(value) then
    return Text.ZOOM_PRESENT, "secret", "-"
  end
  return Text.ZOOM_PRESENT, type(value), tostring(value)
end

-- One row per candidate source: name, present or absent, the value's type, a sample.
function Zoom.Probe()
  local rows = {}
  local function add(name, present, kind, value)
    rows[#rows + 1] = { name = name, present = present, kind = kind, value = value }
  end
  add("GetCameraZoom()", sample(readZoom))
  add('GetCVar("cameraDistanceMaxZoomFactor")', sample(GetCVar, "cameraDistanceMaxZoomFactor"))
  add("IsIndoors()", sample(IsIndoors))
  local plates = type(C_NamePlate) == "table" and C_NamePlate.GetNamePlateForUnit or nil
  add('C_NamePlate.GetNamePlateForUnit("player")', sample(plates, "player"))
  return rows
end

local state = { spread = 1, scale = 1 }
local profile
local ticker

function Zoom.Current()
  return state
end

-- Re-reads the zoom; true when the factors changed. Off, or with no readable zoom, the factors are 1.
function Zoom.Update()
  local zoom, source, raw = nil, "off", nil
  if profile ~= nil and profile().zoom then
    zoom, source, raw = Zoom.Read()
  end
  state.source, state.raw = source, raw
  local spread, scale = Zoom.Factors(zoom)
  local clamped = (spread == 1 and scale == 1) or (spread == Zoom.SPREAD_NEAR and scale == Zoom.SCALE_NEAR)
  if zoom ~= nil and state.zoom ~= nil and math.abs(zoom - state.zoom) < Zoom.STEP and not clamped then
    return false
  end
  state.zoom = zoom
  if spread == state.spread and scale == state.scale then
    return false
  end
  state.spread, state.scale = spread, scale
  return true
end

local function poll()
  if Zoom.Update() then
    ns.Icons.Relayout()
  end
end

-- getProfile: the profile in use (it can change with the spec).
function Zoom.Start(getProfile)
  profile = getProfile
  Zoom.Update()
  if ticker == nil then
    ticker = C_Timer.NewTicker(Zoom.POLL, poll)
  end
end

function Zoom.Lines()
  local lines = {
    string.format(Text.ZOOM_LINE, profile and profile().zoom and Text.ON or Text.OFF, tostring(state.source),
      state.raw and string.format("%.2f", state.raw) or "?", state.zoom and string.format("%.2f", state.zoom) or "?",
      state.spread, state.scale),
  }
  for _, row in ipairs(Zoom.Probe()) do
    lines[#lines + 1] = string.format(Text.ZOOM_PROBE, row.name, row.present, row.kind, row.value)
  end
  return lines
end
