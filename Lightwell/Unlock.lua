local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Lockdown = ns.Lockdown

-- Lock and unlock (docs/DESIGN-R4.md, Lock, unlock and the mouse). Locked at every login, never saved. Unlocked
-- (out of combat only), each group gets a thin gold outline and the clear zone a blue one, edge textures on a
-- mouse-off overlay, and a handle beside the zone's top-left corner takes the mouse: drag it to move the HUD,
-- right-click it to lock. The handle is placed from the zone alone and is a parent of no button, so a drag never
-- moves a secure frame by hand; on drag stop the feet offset is saved and the layout job places the HUD.
local Unlock = {}
ns.Unlock = Unlock

Unlock.GOLD = { 1, 0.82, 0, 0.8 }
Unlock.BLUE = { 0.3, 0.6, 1, 0.8 }
Unlock.EDGE = 1

local handle
local overlay
local lines = {}
local unlocked = false
local dragging

function Unlock.IsUnlocked()
  return unlocked
end

local function line(index)
  if lines[index] == nil then
    local texture = overlay:CreateTexture(nil, "OVERLAY")
    pcall(texture.SetAtlas, texture, ns.Icons.KIT.flat)
    lines[index] = texture
  end
  return lines[index]
end

-- Four thin lines around a box given in F's units; the overlay's origin is F.
local function outline(index, box, color)
  local sides = {
    { box.l, box.t - Unlock.EDGE, box.r - box.l, Unlock.EDGE },
    { box.l, box.b, box.r - box.l, Unlock.EDGE },
    { box.l, box.b, Unlock.EDGE, box.t - box.b },
    { box.r - Unlock.EDGE, box.b, Unlock.EDGE, box.t - box.b },
  }
  for side, rect in ipairs(sides) do
    local texture = line(index + side)
    texture:SetVertexColor(color[1], color[2], color[3])
    texture:SetAlpha(color[4])
    texture:ClearAllPoints()
    texture:SetPoint("BOTTOMLEFT", overlay, "CENTER", rect[1], rect[2])
    texture:SetSize(rect[3], rect[4])
    texture:Show()
  end
  return index + 4
end

local function groupBox(entry)
  local half = entry.size / 2
  local box
  for _, cell in ipairs(entry.cells) do
    for _, slot in ipairs(cell.slots) do
      local x = slot.x
      box = box or { l = x - half, r = x + half, b = slot.y - half, t = slot.y + half }
      box.l, box.r = math.min(box.l, x - half), math.max(box.r, x + half)
      box.b, box.t = math.min(box.b, slot.y - half), math.max(box.t, slot.y + half)
    end
  end
  return box
end

-- Anchors the handle from the saved offset and the live plan, and redraws the outlines.
local function place()
  local view = ns.Icons.view
  if handle == nil or view == nil then
    return
  end
  local plan = view.plan
  local offset = ns.Core.Profile().icons
  -- Never re-anchored under the cursor mid-drag (Fable R4B M3 B2); the outlines follow the handle anyway.
  if not dragging then
    handle:ClearAllPoints()
    handle:SetPoint("TOPRIGHT", UIParent, "CENTER", offset.x + plan.handle.r, offset.y + plan.handle.t)
    ns.Window.Try(handle, "SetUserPlaced", false)
  end
  overlay:ClearAllPoints()
  overlay:SetPoint("CENTER", handle, "TOPRIGHT", -plan.handle.r, -plan.handle.t)
  local index = outline(0, plan.zone, Unlock.BLUE)
  for _, entry in pairs(plan.groups) do
    local box = groupBox(entry)
    if box ~= nil then
      index = outline(index, box, Unlock.GOLD)
    end
  end
  for extra = index + 1, #lines do
    lines[extra]:Hide()
  end
end

-- The new feet offset from where the handle was dropped: its centre minus its offset from F, from the screen centre.
local function dropped()
  local view = ns.Icons.view
  local ok, cx, cy = ns.Window.Try(handle, "GetCenter")
  cx, cy = ok and Read.Plain(cx, "number") or nil, ok and Read.Plain(cy, "number") or nil
  local okW, w = pcall(UIParent.GetWidth, UIParent)
  local okH, h = pcall(UIParent.GetHeight, UIParent)
  w, h = okW and Read.Plain(w, "number") or nil, okH and Read.Plain(h, "number") or nil
  if cx == nil or cy == nil or w == nil or h == nil or view == nil then
    return nil
  end
  local box = view.plan.handle
  return { x = math.floor(cx - w / 2 - (box.l + box.r) / 2 + 0.5), y = math.floor(cy - h / 2 - (box.b + box.t) / 2 + 0.5) }
end

local function startDrag()
  dragging = true
  handle:StartMoving()
end

local function stopDrag()
  if not dragging then
    return
  end
  dragging = nil
  handle:StopMovingOrSizing()
  local spot = dropped()
  if spot ~= nil then
    local kept = ns.Core.SetValue("icons", spot, true)
    ns.Icons.Place(kept)
  end
  place()
end

local function build()
  handle = CreateFrame("Frame", "LightwellHandle", UIParent)
  pcall(function()
    NineSliceUtil.ApplyLayoutByName(handle, "TooltipDefaultLayout")
  end)
  handle:SetSize(ns.Groups.HANDLE.width, ns.Groups.HANDLE.height)
  handle:SetFrameStrata("HIGH")
  handle:SetClampedToScreen(true)
  handle:SetMovable(true)
  handle.text = handle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  handle.text:SetPoint("CENTER", handle, "CENTER", 0, 0)
  handle.text:SetText(Text.HANDLE)
  handle:EnableMouse(true)
  handle:RegisterForDrag("LeftButton")
  handle:SetScript("OnDragStart", startDrag)
  handle:SetScript("OnDragStop", stopDrag)
  handle:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then
      Unlock.Lock()
    end
  end)
  overlay = CreateFrame("Frame", nil, handle)
  overlay:SetSize(1, 1)
  handle:Hide()
end

-- Unlock, out of combat only. Returns false and the reason when refused.
function Unlock.Unlock()
  if Lockdown.InCombat() then
    return false, Text.NOT_IN_COMBAT
  end
  if handle == nil then
    build()
  end
  unlocked = true
  ns.Fade.unlocked = true
  place()
  handle:Show()
  ns.Panel.StepAside("unlock")
  ns.Core.Redraw()
  return true
end

-- Lock: allowed any time, it touches no secure frame. A drag in progress is cancelled and the handle goes back to
-- the saved spot.
function Unlock.Lock()
  if not unlocked then
    return false
  end
  unlocked = false
  ns.Fade.unlocked = nil
  if dragging then
    dragging = nil
    ns.Window.Try(handle, "StopMovingOrSizing")
  end
  place()
  handle:Hide()
  ns.Panel.ComeBack("unlock")
  ns.Core.Redraw()
  return true
end

-- Redraws the handle and outlines after a layout, while unlocked.
function Unlock.Refresh()
  if unlocked then
    place()
  end
end

function Unlock.Handle()
  return handle
end

function Unlock.Lines()
  return lines
end
