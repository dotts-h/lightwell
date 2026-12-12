local _, ns = ...
local Text = ns.Text

-- /lw options: a toggle per feature, the Oath sound, the numbers Lightwell cannot read for certain, and
-- HUD nudges. Built from data the first time it opens; takes the mouse only while shown.
local Options = {}
ns.Options = Options

Options.NUMBERS = {}
for _, number in ipairs(ns.Profile.NUMBERS) do
  if number.label ~= nil then
    Options.NUMBERS[#Options.NUMBERS + 1] = number
  end
end
local SPOT = { options = { x = 300, y = 40 } }

Options.NUDGES = {
  { label = "<", x = -10, y = 0 },
  { label = ">", x = 10, y = 0 },
  { label = "^", x = 0, y = 10 },
  { label = "v", x = 0, y = -10 },
}

local frame
local settings

local function changed()
  ns.Core.Redraw()
  Options.Refresh()
end

local function check(parent, label, get, set)
  local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  box:SetSize(24, 24)
  box.label = ns.Window.Label(box, label, "GameFontHighlight")
  box.label:SetPoint("LEFT", box, "RIGHT", 2, 0)
  box:SetScript("OnClick", function(self)
    set(self:GetChecked() == true)
    changed()
  end)
  box.get = get
  return box
end

local function stepper(parent, number)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(320, 24)
  holder.label = ns.Window.Label(holder, "", "GameFontHighlight")
  holder.label:SetPoint("LEFT", holder, "LEFT", 54, 0)
  local function step(sign)
    ns.Core.SetValue(number.key, settings[number.key] + sign * number.step, number.layout)
    changed()
  end
  holder.minus = ns.Window.Button(holder, "-", function()
    step(-1)
  end)
  holder.minus:SetSize(22, 20)
  holder.minus:SetPoint("LEFT", holder, "LEFT", 0, 0)
  holder.plus = ns.Window.Button(holder, "+", function()
    step(1)
  end)
  holder.plus:SetSize(22, 20)
  holder.plus:SetPoint("LEFT", holder.minus, "RIGHT", 4, 0)
  holder.refresh = function()
    holder.label:SetText(string.format(number.label, settings[number.key]))
  end
  return holder
end

local function build()
  frame = ns.Window.Shell("LightwellOptions", 380, 570, Text.OPTIONS_TITLE, "options", SPOT)
  frame.controls = {}
  local y = -42
  local function place(control, height)
    control:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, y)
    y = y - height
    frame.controls[#frame.controls + 1] = control
  end
  for _, feature in ipairs(ns.Features.list) do
    place(check(frame, feature.label, function()
      return settings.features[feature.key] ~= false
    end, function(on)
      settings.features[feature.key] = on
    end), 24)
  end
  place(check(frame, Text.OPT_TEXT, function()
    return settings.text == true
  end, function(on)
    settings.text = on
  end), 24)
  place(check(frame, Text.OPT_SOUND, function()
    return settings.sound == true
  end, function(on)
    settings.sound = on
  end), 30)
  for _, number in ipairs(Options.NUMBERS) do
    place(stepper(frame, number), 26)
  end
  local nudge = ns.Window.Label(frame, Text.OPT_NUDGE, "GameFontHighlight")
  nudge:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, y - 4)
  local previous
  for _, step in ipairs(Options.NUDGES) do
    local button = ns.Window.Button(frame, step.label, function()
      local kept = ns.Core.SetValue("icons", { x = settings.icons.x + step.x, y = settings.icons.y + step.y }, true)
      if not ns.Icons.Place(kept) then
        ns.Core.Notice(string.format(Text.AFTER_COMBAT, Text.OPT_NUDGE .. "."))
      end
    end)
    button:SetSize(26, 20)
    if previous == nil then
      button:SetPoint("LEFT", nudge, "RIGHT", 10, 0)
    else
      button:SetPoint("LEFT", previous, "RIGHT", 4, 0)
    end
    previous = button
  end
end

function Options.Refresh()
  if frame == nil then
    return
  end
  for _, control in ipairs(frame.controls) do
    if control.get ~= nil then
      control:SetChecked(control.get())
    else
      control.refresh()
    end
  end
end

function Options.Open(saved)
  settings = saved
  if frame == nil then
    build()
  end
  Options.Refresh()
  frame:Show()
end
