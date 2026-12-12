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

-- Round 4: the settings window's parts (docs/DESIGN-R4.md, Settings panel). Every input-taking control the window
-- uses is made here, so Panel.lua takes no input of its own. Each native template is tried in pcall and kept only
-- when the parts the code uses are there (HealKit's test, Tabs.lua:10-11); else Lightwell's own control is used.
-- Window.templates records which, for the report.
Window.templates = {}

-- Calls an optional method in pcall, reading the method inside the pcall so a client without it raises nothing.
function Window.Try(frame, method, ...)
  local args = { ... }
  return pcall(function()
    return frame[method](frame, unpack(args))
  end)
end

-- Whether every named member of a frame is a function, without tripping a frame that raises on unknown keys.
local function has(frame, ...)
  for _, name in ipairs({ ... }) do
    local ok, value = pcall(function()
      return frame[name]
    end)
    if not ok or type(value) ~= "function" then
      return false
    end
  end
  return true
end

local function native(kind, parent, template, ...)
  local ok, frame = pcall(CreateFrame, kind, nil, parent, template)
  if ok and type(frame) == "table" and has(frame, ...) then
    Window.templates[template] = "yes"
    return frame
  end
  Window.templates[template] = Window.templates[template] or "fallback"
  return nil
end

-- A button's lit (picked) and dimmed (cannot act now, still enabled) looks.
function Window.Lit(button, on)
  button.lit = on == true
  local color = button.dim and GREY or (button.lit and WHITE or GOLD)
  button.label:SetTextColor(color[1], color[2], color[3])
end

function Window.Dim(button, on)
  button.dim = on == true
  Window.Lit(button, button.lit)
end

-- A tooltip on a control, shown only while tip() returns text.
function Window.Tip(control, tip)
  control:SetScript("OnEnter", function(self)
    local text = tip()
    if text ~= nil then
      pcall(GameTooltip.SetOwner, GameTooltip, self, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetText, GameTooltip, text)
      pcall(GameTooltip.Show, GameTooltip)
    end
  end)
  control:SetScript("OnLeave", function()
    pcall(GameTooltip.Hide, GameTooltip)
  end)
end

function Window.Check(parent, label, get, set)
  local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  Window.templates.UICheckButtonTemplate = "yes"
  box:SetSize(24, 24)
  box.label = Window.Label(box, label, "GameFontHighlight")
  box.label:SetPoint("LEFT", box, "RIGHT", 2, 0)
  box:SetScript("OnClick", function(self)
    set(self:GetChecked() == true, self)
  end)
  box.refresh = function()
    box:SetChecked(get() == true)
  end
  return box
end

-- A slider for number = { min, max, step, label }: MinimalSliderWithSteppersTemplate (HealKit BuffsTab.lua:663-677),
-- else a - and + stepper. format(value) gives the text; set(value) saves it.
function Window.Slider(parent, number, get, set, format)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(380, 24)
  holder.label = Window.Label(holder, "", "GameFontHighlight")
  local slider = native("Frame", holder, "MinimalSliderWithSteppersTemplate", "Init", "RegisterCallback", "SetValue")
  local steps = math.floor((number.max - number.min) / number.step + 0.5)
  if slider ~= nil and pcall(function()
    slider:SetWidth(200)
    slider:SetPoint("LEFT", holder, "LEFT", 170, 0)
    slider:Init(get(), number.min, number.max, steps, {})
    slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
      if not holder.syncing then
        set(value)
      end
    end, slider)
  end) then
    holder.label:SetPoint("LEFT", holder, "LEFT", 0, 0)
    holder.native = slider
    -- Setting the slider from the saved value must not write it back (Fable R4B M3 W2).
    holder.refresh = function()
      holder.label:SetText(format(get()))
      if math.abs((slider.shown_value or -1) - get()) > 1e-6 then
        holder.syncing = true
        pcall(slider.SetValue, slider, get())
        holder.syncing = nil
        slider.shown_value = get()
      end
    end
    return holder
  end
  if slider ~= nil then
    Window.Try(slider, "Hide")
  end
  Window.templates.MinimalSliderWithSteppersTemplate = "fallback"
  holder.label:SetPoint("LEFT", holder, "LEFT", 54, 0)
  holder.minus = Window.Button(holder, "-", function()
    set(get() - number.step)
  end)
  holder.minus:SetSize(22, 20)
  holder.minus:SetPoint("LEFT", holder, "LEFT", 0, 0)
  holder.plus = Window.Button(holder, "+", function()
    set(get() + number.step)
  end)
  holder.plus:SetSize(22, 20)
  holder.plus:SetPoint("LEFT", holder.minus, "RIGHT", 4, 0)
  holder.refresh = function()
    holder.label:SetText(format(get()))
  end
  return holder
end

-- A page tab: PanelTopTabButtonTemplate with PanelTemplates_* (HealKit Config.lua:909-924), else a button lit
-- with its own look.
function Window.Tab(parent, text, onClick)
  local tab = native("Button", parent, "PanelTopTabButtonTemplate", "SetText", "SetScript")
  if tab ~= nil and type(rawget(_G, "PanelTemplates_SelectTab")) == "function" and pcall(function()
    tab:SetText(text)
    PanelTemplates_TabResize(tab, 0)
    tab:SetScript("OnClick", onClick)
  end) then
    tab.native = true
    tab.select = function(on)
      pcall(on and PanelTemplates_SelectTab or PanelTemplates_DeselectTab, tab)
    end
    return tab
  end
  if tab ~= nil then
    Window.Try(tab, "Hide")
  end
  Window.templates.PanelTopTabButtonTemplate = "fallback"
  local button = Window.Button(parent, text, onClick)
  button.select = function(on)
    Window.Lit(button, on)
  end
  return button
end

-- A scrolling list: UIPanelScrollFrameTemplate (Huntledge Panel.lua:310), else a plain scroll frame on the wheel.
function Window.Scroll(parent)
  local scroll = native("ScrollFrame", parent, "UIPanelScrollFrameTemplate", "SetScrollChild")
  if scroll == nil then
    scroll = CreateFrame("ScrollFrame", nil, parent)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
      local range = Read.Plain(self:GetVerticalScrollRange(), "number") or 0
      local now = Read.Plain(self:GetVerticalScroll(), "number") or 0
      self:SetVerticalScroll(math.max(0, math.min(range, now - delta * WHEEL_STEP)))
    end)
  end
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(380, 1)
  scroll:SetScrollChild(child)
  scroll.child = child
  return scroll
end

-- The settings window: ButtonFrameTemplate (HealKit Config.lua:781-813), else Lightwell's own shell. Draggable,
-- clamped, a top-level DIALOG window that remembers where it was dragged; Escape and the X close it with a plain
-- Hide, never HideUIPanel (HealKit Config.lua:782-784).
function Window.Settings(name, width, height, title, spotKey, settings)
  local frame
  local ok, made = pcall(CreateFrame, "Frame", name, UIParent, "ButtonFrameTemplate")
  if ok and type(made) == "table" and has(made, "SetTitle") and pcall(made.SetTitle, made, title) then
    Window.templates.ButtonFrameTemplate = "yes"
    frame = made
    frame.onCloseCallback = function()
      frame:Hide()
      return false
    end
    frame:Hide()
    frame:SetSize(width, height)
    local spot = settings[spotKey]
    frame:SetPoint(spot.point or "CENTER", UIParent, spot.relative or "CENTER", spot.x, spot.y)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function()
      frame:StartMoving()
    end)
    frame:SetScript("OnDragStop", function()
      frame:StopMovingOrSizing()
      local point, _, relative, x, y = frame:GetPoint(1)
      point, relative = Read.Plain(point, "string"), Read.Plain(relative, "string")
      x, y = Read.Plain(x, "number"), Read.Plain(y, "number")
      if point and relative and x and y then
        settings[spotKey] = { point = point, relative = relative, x = x, y = y }
      end
    end)
    if type(UISpecialFrames) == "table" then
      table.insert(UISpecialFrames, name)
    end
    -- No buttons along the bottom: the dark inner panel stretches over the template's button strip (HealKit
    -- Config.lua:805-810).
    pcall(function()
      frame.Inset:ClearAllPoints()
      frame.Inset:SetPoint("TOPLEFT", 4, -60)
      frame.Inset:SetPoint("BOTTOMRIGHT", -6, 4)
    end)
  else
    if ok and type(made) == "table" then
      Window.Try(made, "Hide")
    end
    Window.templates.ButtonFrameTemplate = "fallback"
    frame = Window.Shell(name, width, height, title, spotKey, settings)
  end
  Window.Try(frame, "SetToplevel", true)
  frame:SetScript("OnShow", function(self)
    Window.Try(self, "Raise")
  end)
  return frame
end
