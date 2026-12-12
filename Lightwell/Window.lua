local _, ns = ...
local Text = ns.Text
local Read = ns.Read

-- The report window and the shell the options window shares, ported from Moonwell: a dark panel with a
-- title bar to drag it, a selectable read-only text box, Copy, Refresh and Close. These two windows are
-- the only Lightwell frames that take the mouse, and only while shown; Escape closes them.
local Window = {}
ns.Window = Window

local WHEEL_STEP = 40
local BACK = { 0.06, 0.06, 0.06, 0.97 }
local EDGE = { 0.55, 0.57, 0.6, 1 }
local BAR = { 0.09, 0.09, 0.09, 1 }
local WELL = { 0.03, 0.03, 0.03, 1 }
local WELL_EDGE = { 0.3, 0.31, 0.33, 1 }
local BUTTON = { 20 / 255, 16 / 255, 10 / 255, 1 }
local BRONZE = { 191 / 255, 153 / 255, 64 / 255, 0.6 }
local GOLD = { 1, 210 / 255, 60 / 255 }
local CLOSE = { 0.55, 0.04, 0.04, 1 }
local CLOSE_EDGE = { 0.8, 0.15, 0.15, 1 }
local WHITE = { 1, 1, 1 }
local SILVER = { 0.9, 0.9, 0.9 }
local GREY = { 0.7, 0.7, 0.7 }

local function edges(region, back, edge)
  region.back = region:CreateTexture(nil, "BACKGROUND")
  region.back:SetAllPoints(region)
  region.back:SetColorTexture(back[1], back[2], back[3], back[4])
  for _, side in ipairs({
    { "TOPLEFT", "TOPRIGHT", "SetHeight" },
    { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight" },
    { "TOPLEFT", "BOTTOMLEFT", "SetWidth" },
    { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth" },
  }) do
    local line = region:CreateTexture(nil, "BORDER")
    line:SetColorTexture(edge[1], edge[2], edge[3], edge[4])
    line:SetPoint(side[1], region, side[1], 0, 0)
    line:SetPoint(side[2], region, side[2], 0, 0)
    line[side[3]](line, 1)
  end
  return region
end

function Window.Label(parent, text, font, color)
  local region = parent:CreateFontString(nil, "OVERLAY", font)
  color = color or SILVER
  region:SetTextColor(color[1], color[2], color[3])
  region:SetText(text)
  return region
end

-- A plain frame that answers a left click; the windows need no secure button.
function Window.Button(parent, text, onClick, red)
  local look = red and { back = CLOSE, edge = CLOSE_EDGE, text = WHITE } or { back = BUTTON, edge = BRONZE, text = GOLD }
  local region = edges(CreateFrame("Frame", nil, parent), look.back, look.edge)
  region:SetSize(96, 22)
  region:EnableMouse(true)
  region.label = Window.Label(region, text, "GameFontNormal", look.text)
  region.label:SetPoint("CENTER", region, "CENTER", 0, 0)
  region:SetScript("OnMouseUp", function(_, mouse)
    if mouse == nil or mouse == "LeftButton" then
      onClick()
    end
  end)
  return region
end

-- A movable window shell: name, size, title. Hidden until shown; Escape closes it.
function Window.Shell(name, width, height, title, spotKey, settings)
  local frame = edges(CreateFrame("Frame", name, UIParent), BACK, EDGE)
  frame:Hide()
  frame:SetSize(width, height)
  local spot = settings[spotKey]
  frame:SetPoint(spot.point or "CENTER", UIParent, spot.relative or "CENTER", spot.x, spot.y)
  frame:SetFrameStrata("DIALOG")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame.bar = edges(CreateFrame("Frame", nil, frame), BAR, EDGE)
  frame.bar:SetSize(width, 30)
  frame.bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  frame.bar:EnableMouse(true)
  frame.bar:RegisterForDrag("LeftButton")
  frame.bar:SetScript("OnDragStart", function()
    frame:StartMoving()
  end)
  frame.bar:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    local point, _, relative, x, y = frame:GetPoint(1)
    point, relative = Read.Plain(point, "string"), Read.Plain(relative, "string")
    x, y = Read.Plain(x, "number"), Read.Plain(y, "number")
    if point and relative and x and y then
      settings[spotKey] = { point = point, relative = relative, x = x, y = y }
    end
  end)
  frame.title = Window.Label(frame.bar, title, "GameFontNormal", SILVER)
  frame.title:SetPoint("LEFT", frame.bar, "LEFT", 14, 0)
  frame.close = Window.Button(frame, Text.WINDOW_CLOSE, function()
    frame:Hide()
  end, true)
  frame.close:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
  if type(UISpecialFrames) == "table" then
    table.insert(UISpecialFrames, name)
  end
  return frame
end

local report

local function fill(source)
  report.text = source()
  report.edit:SetText(report.text)
end

local function buildReport(settings, source)
  report = Window.Shell("LightwellReportWindow", 640, 440, Text.REPORT_TITLE, "reportWindow", settings)
  local well = edges(CreateFrame("Frame", nil, report), WELL, WELL_EDGE)
  well:SetPoint("TOPLEFT", report, "TOPLEFT", 12, -42)
  well:SetPoint("BOTTOMRIGHT", report, "BOTTOMRIGHT", -12, 44)
  report.scroll = CreateFrame("ScrollFrame", nil, well)
  report.scroll:SetPoint("TOPLEFT", well, "TOPLEFT", 6, -6)
  report.scroll:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", -6, 6)
  report.scroll:EnableMouseWheel(true)
  report.scroll:SetScript("OnMouseWheel", function(scroll, delta)
    local range = scroll:GetVerticalScrollRange()
    scroll:SetVerticalScroll(math.max(0, math.min(range, scroll:GetVerticalScroll() - delta * WHEEL_STEP)))
  end)
  report.edit = CreateFrame("EditBox", nil, report.scroll)
  report.edit:SetMultiLine(true)
  report.edit:SetAutoFocus(false)
  report.edit:SetMaxLetters(0)
  report.edit:SetFontObject(ChatFontNormal)
  report.edit:SetWidth(600)
  report.edit:SetScript("OnEscapePressed", function()
    report.edit:ClearFocus()
    report:Hide()
  end)
  -- Read-only: a keystroke puts the report back, still selected for Ctrl+C.
  report.edit:SetScript("OnTextChanged", function(self, typed)
    if typed then
      self:SetText(report.text)
      self:HighlightText()
    end
  end)
  report.scroll:SetScrollChild(report.edit)
  report.copy = Window.Button(report, Text.WINDOW_COPY, function()
    report.edit:SetFocus()
    report.edit:HighlightText()
  end)
  report.copy:SetPoint("BOTTOMLEFT", report, "BOTTOMLEFT", 12, 12)
  report.hint = Window.Label(report, Text.WINDOW_HINT, "GameFontHighlightSmall", GREY)
  report.hint:SetPoint("LEFT", report.copy, "RIGHT", 10, 0)
  report.refresh = Window.Button(report, Text.WINDOW_REFRESH, function()
    fill(source)
  end)
  report.refresh:SetPoint("RIGHT", report.close, "LEFT", -8, 0)
end

-- source returns the full report text; it is read again on every open and Refresh.
function Window.OpenReport(settings, source)
  if report == nil then
    buildReport(settings, source)
  end
  fill(source)
  report:Show()
end
