local Harness = require("spec.harness").WithText()
local Mouse = require("tools.mouse_lint")
local Api = require("tools.api_lint")
local Kit = require("tools.kit_lint")

local WINDOWS = { LightwellReportWindow = true, LightwellSettings = true }

-- The window a frame sits in, or nil for a display frame.
local function windowOf(frame)
  local node = frame
  while node ~= nil do
    if node.name ~= nil and WINDOWS[node.name] then
      return node
    end
    node = node.parent
  end
  return nil
end

-- A busy session: a full kit, a party, every feature drawing, both windows opened.
local function busySession()
  Harness.Holy(function(world)
    Harness.Party({ { "party1", "Tankard", { role = "TANK" } }, { "party2", "Bob" } })
    world.units.target = Harness.Unit("Bob")
    world.instance = "raid"
    world.items[13444] = { count = 2 }
    world.items[13511] = { count = 1, spell = "Distilled Wisdom" }
  end)
  Harness.Aura("party1", { name = "Oath of Light", fromPlayer = true, left = 3000 })
  Harness.Aura("party1", { name = "Light's Vigil", fromPlayer = true, left = 20 })
  Harness.Aura("player", { name = "Infusion of Light", left = 10 })
  Harness.Aura("target", { name = "Forbearance", harmful = true, left = 30 })
  Harness.Aura("party2", { name = "Poison", harmful = true, dispellable = true, dispelName = "Poison", left = 9 })
  Harness.Fire("UNIT_AURA", "player")
  Harness.Flush()
  Harness.Fire("PLAYER_REGEN_DISABLED")
  Harness.Advance(15)
  Harness.Fire("PLAYER_REGEN_ENABLED")
  Harness.Flush()
  Harness.Slash("/lw report")
  Harness.Slash("/lw options")
end

describe("mouse and input", function()
  -- Round 3: the registered secure icon buttons take the mouse too; nothing else outside the windows.
  local function iconButton(frame)
    local icon = frame.key ~= nil and Harness.ns.Icons.Widget(frame.key)
    return icon and icon.holder == frame and frame.template == "SecureActionButtonTemplate"
  end

  it("enables the mouse only on the secure icon buttons and the open windows", function()
    busySession()
    assert.is_true(#Harness.HudLines() >= 8, "the HUD is busy")
    local buttons = 0
    for _, frame in ipairs(Harness.Frames()) do
      if frame.mouse or frame.wheel or frame.drag ~= nil then
        if iconButton(frame) then
          buttons = buttons + 1
          assert.is_falsy(frame.wheel)
          assert.is_nil(frame.drag)
        else
          assert.is_not_nil(windowOf(frame), "only the icon buttons and the windows take input: " .. tostring(frame.kind))
        end
      end
    end
    assert.is_true(buttons > 0)
    assert.is_false(LightwellHud.mouse)
  end)

  it("takes no input once the windows close", function()
    busySession()
    LightwellReportWindow.close.scripts.OnMouseUp(LightwellReportWindow.close, "LeftButton")
    LightwellSettings.close.scripts.OnMouseUp(LightwellSettings.close, "LeftButton")
    for _, frame in ipairs(Harness.Frames()) do
      if (frame.mouse or frame.wheel) and not iconButton(frame) then
        assert.is_false(frame:IsVisible(), "a closed window's controls are hidden")
      end
    end
  end)

  it("closes both windows with Escape", function()
    busySession()
    assert.is_true(UISpecialFrames[1] == "LightwellReportWindow" or UISpecialFrames[2] == "LightwellReportWindow")
    assert.is_true(UISpecialFrames[1] == "LightwellSettings" or UISpecialFrames[2] == "LightwellSettings")
  end)

  it("opens a window only for /lw, /lw options and /lw report", function()
    Harness.Holy()
    for _, line in ipairs({ "/lw tank Bob", "/lw move 10 20", "/lw set fight 9", "/lw sound on", "/lw reset", "/lw what" }) do
      Harness.Slash(line)
    end
    assert.is_nil(rawget(_G, "LightwellReportWindow"))
    assert.is_nil(rawget(_G, "LightwellSettings"))
    assert.is_not_nil(Harness.HudRow("/lw | report"), "an unknown command answers on the HUD")
  end)
end)

describe("report window", function()
  it("holds the self-check, selectable and copyable", function()
    Harness.Login()
    Harness.Slash("/lw report")
    local text = LightwellReportWindow.edit:GetText()
    for _, heading in ipairs({ "== Features ==", "== Spells and talents ==", "== HealKit ==", "== Runtime values ==",
      "== Reads this session ==" }) do
      assert.truthy(text:find(heading, 1, true), heading)
    end
    assert.truthy(text:find("Holy Shock: not learned (id 20930) [none; Holy talent]", 1, true))
    assert.truthy(text:find("Lay on Hands: known (id 633)", 1, true))
    assert.truthy(text:find("Oath of Light: off: needs Oath of Light (not learned)", 1, true))
    LightwellReportWindow.copy.scripts.OnMouseUp(LightwellReportWindow.copy, "LeftButton")
    assert.is_true(LightwellReportWindow.edit.highlighted)
    assert.is_true(LightwellReportWindow.edit.focus)
    assert.is_false(LightwellReportWindow.edit.autoFocus)
  end)

  it("puts a typed key back so the text stays the report", function()
    Harness.Login()
    Harness.Slash("/lw report")
    local edit = LightwellReportWindow.edit
    local before = edit:GetText()
    edit:SetText("typed")
    edit.scripts.OnTextChanged(edit, true)
    assert.are.equal(before, edit:GetText())
  end)
end)

describe("saved variables", function()
  it("hold only plain values after a busy session", function()
    busySession()
    Harness.World().auras.party1 = "secret"
    Harness.Fire("UNIT_AURA", "party1")
    Harness.Flush()
    local function walk(value, path)
      assert.is_false(Harness.IsSecret(value), path)
      local kind = type(value)
      assert.truthy(kind == "table" or kind == "string" or kind == "number" or kind == "boolean", path)
      if kind == "table" then
        for key, inner in pairs(value) do
          walk(inner, path .. "." .. tostring(key))
        end
      end
    end
    walk(LightwellDB, "LightwellDB")
  end)
end)

describe("lints", function()
  it("the mouse lint flags input on a display file and allows it in the windows", function()
    assert.are.equal(1, #Mouse.Scan("Hud.lua", "frame:EnableMouse(true)"))
    assert.are.equal(1, #Mouse.Scan("Hud.lua", 'CreateFrame("Button", nil, UIParent)'))
    assert.are.equal(1, #Mouse.Scan("Hud.lua", 'CreateFrame("Frame", nil, UIParent, "BackdropTemplate")'))
    assert.are.equal(0, #Mouse.Scan("Hud.lua", 'CreateFrame("Cooldown", nil, line)'))
    assert.are.equal(0, #Mouse.Scan("Window.lua", "frame:EnableMouse(true)"))
    assert.are.equal(1, #Mouse.Scan("Window.lua", "SetCVar('autoInteract', 1)"), "camera and CVars are banned everywhere")
    assert.are.equal(1, #Mouse.Scan("Panel.lua", "hooksecurefunc('CameraOrSelectOrMoveStart', f)"))
  end)

  it("allows the drag handle's exact lines in Unlock.lua only, and nothing else there", function()
    assert.are.equal(0, #Mouse.Scan("Unlock.lua", "handle:EnableMouse(true)"))
    assert.are.equal(0, #Mouse.Scan("Unlock.lua", 'handle:RegisterForDrag("LeftButton")'))
    assert.are.equal(1, #Mouse.Scan("Panel.lua", "handle:EnableMouse(true)"), "the same line in another file")
    assert.are.equal(1, #Mouse.Scan("Icons.lua", 'handle:RegisterForDrag("LeftButton")'))
    assert.are.equal(1, #Mouse.Scan("Unlock.lua", "overlay:EnableMouse(true)"), "another frame in Unlock.lua")
    assert.are.equal(1, #Mouse.Scan("Unlock.lua", 'CreateFrame("Button", nil, UIParent)'))
    assert.are.equal(1, #Mouse.Scan("Panel.lua", 'CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")'),
      "the settings pages take no input of their own: Window.lua makes every control")
    assert.are.equal(1, #Mouse.Scan("Icons.lua", "local b = ns.Window.Button(root, 'x', f)"), "a HUD file may not call a control")
    assert.are.equal(0, #Mouse.Scan("Panel.lua", "local b = Window.Button(page, 'x', f)"))
  end)

  it("the API lint flags automation, the combat log, chat and secrets into saved variables", function()
    assert.are.equal(1, #Api.Scan("Core.lua", 'CastSpellByName("Holy Light")'))
    assert.are.equal(1, #Api.Scan("Core.lua", 'TargetUnit("party1")'))
    assert.are.equal(1, #Api.Scan("Core.lua", 'frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")'))
    assert.are.equal(1, #Api.Scan("Core.lua", "local name = GetSpellInfo(id)"))
    assert.are.equal(0, #Api.Scan("Core.lua", "local info = C_Spell.GetSpellInfo(id)"))
    local load = "print(string.format(Text.LOADED, shown, Text.SPEC_NAMES[spec.name]))"
    assert.are.equal(0, #Api.Scan("Core.lua", load))
    assert.are.equal(1, #Api.Scan("Core.lua", load .. "\n" .. load), "one load line only")
    assert.are.equal(1, #Api.Scan("Oath.lua", "print('debug')"))
    assert.are.equal(1, #Api.Scan("Mana.lua", "settings.lastMana = UnitPower('player')"))
    assert.are.equal(1, #Api.Scan("Mana.lua", "return ok and false or nil"))
  end)

  it("the kit lint flags font files, flat art and texture paths outside the report window", function()
    assert.are.equal(1, #Kit.Scan("Hud.lua", 'text:SetFont("Fonts\\\\FRIZQT__.TTF", 12)'))
    assert.are.equal(1, #Kit.Scan("Hud.lua", "texture:SetColorTexture(0, 0, 0, 1)"))
    assert.are.equal(1, #Kit.Scan("Hud.lua", 'texture:SetTexture("Interface\\\\Buttons\\\\WHITE8X8")'))
    assert.are.equal(0, #Kit.Scan("Window.lua", "texture:SetColorTexture(0, 0, 0, 1)"))
  end)

  it("pass on the shipped addon", function()
    assert.are.same({}, Mouse.Dir("Lightwell"))
    assert.are.same({}, Api.Dir("Lightwell"))
    assert.are.same({}, Kit.Dir("Lightwell"))
  end)
end)
