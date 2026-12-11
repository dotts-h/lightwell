local _, ns = ...
local Read = ns.Read
local Spells = ns.Spells

-- The optional text panel (/lw text on; off by default), and the line that shows a slash command's reply.
-- Blizzard's tooltip nine-slice, a row per line with the spell's icon, the game's
-- own cooldown sweep for timers Lua may not read, and the text in Blizzard's small font. Every piece is
-- a plain Frame, Cooldown, texture or font string, and nothing here enables the mouse, so clicks and
-- camera drags pass straight through to HealKit and the world.
local Hud = {}
ns.Hud = Hud

local ROW = 16
local ICON = 14
local PAD = 9
local MIN_WIDTH = 140
local TONES = {
  ok = { 1, 1, 1 },
  info = { 0.75, 0.75, 0.75 },
  cue = { 1, 0.82, 0 },
  warn = { 1, 0.3, 0.2 },
}

local panel
local rows = {}

-- The native template: a bare Cooldown draws no sweep on this client (Moonwell's v2b R9 lesson).
local function newCooldown(parent)
  return CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")
end

function Hud.Place(spot)
  panel:ClearAllPoints()
  panel:SetPoint("CENTER", UIParent, "CENTER", spot.x, spot.y)
end

function Hud.Build(settings)
  panel = CreateFrame("Frame", "LightwellHud", UIParent)
  pcall(NineSliceUtil.ApplyLayoutByName, panel, "TooltipDefaultLayout")
  panel:SetFrameStrata("MEDIUM")
  panel:SetClampedToScreen(true)
  panel:SetSize(MIN_WIDTH, ROW + 2 * PAD)
  Hud.Place(settings.hud)
  panel:Hide()
  Hud.panel = panel
end

local function row(index)
  if rows[index] ~= nil then
    return rows[index]
  end
  local line = CreateFrame("Frame", nil, panel)
  line:SetSize(MIN_WIDTH, ROW)
  line:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD - (index - 1) * ROW)
  line.icon = line:CreateTexture(nil, "ARTWORK")
  line.icon:SetSize(ICON, ICON)
  line.icon:SetPoint("LEFT", line, "LEFT", 0, 0)
  line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  line.sweep = newCooldown(line)
  line.sweep:SetAllPoints(line.icon)
  line.sweep:SetDrawEdge(false)
  line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  line.text:SetPoint("LEFT", line.icon, "RIGHT", 5, 0)
  line.text:SetJustifyH("LEFT")
  rows[index] = line
  return line
end

local function spellID(key, snapshot)
  local spell = snapshot[key]
  return spell and spell.id or Spells.byKey[key].ids[1]
end

-- Draws the rows; hides the panel when there are none.
function Hud.Render(list, snapshot)
  local width = MIN_WIDTH
  for index, data in ipairs(list) do
    local line = row(index)
    local texture = data.spell and Read.SpellTexture(spellID(data.spell, snapshot))
    if texture then
      line.icon:SetTexture(texture)
      line.icon:Show()
    else
      line.icon:Hide()
    end
    if data.duration == nil or not pcall(line.sweep.SetCooldownFromDurationObject, line.sweep, data.duration, true) then
      line.sweep:Clear()
    end
    local tone = TONES[data.tone] or TONES.ok
    line.text:SetText(data.text)
    line.text:SetTextColor(tone[1], tone[2], tone[3])
    local textWidth = Read.Plain(line.text:GetStringWidth(), "number") or 200
    width = math.max(width, ICON + 5 + textWidth)
    line:Show()
  end
  for index = #list + 1, #rows do
    rows[index]:Hide()
    rows[index].sweep:Clear()
  end
  for index = 1, #list do
    rows[index]:SetWidth(width)
  end
  panel:SetSize(width + 2 * PAD, #list * ROW + 2 * PAD)
  if #list > 0 then
    panel:Show()
  else
    panel:Hide()
  end
end
