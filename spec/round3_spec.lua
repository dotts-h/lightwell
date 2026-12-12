local Harness = require("spec.harness")
local Mouse = require("tools.mouse_lint")
local Api = require("tools.api_lint")

-- Round 3: the HUD follows the camera zoom, every icon casts on the player's own left click, buffs show their
-- time left, and nothing secure changes in combat.

local function ns()
  return Harness.ns
end

local function widget(key)
  return ns().Icons.Widget(key)
end

local function holderPoint(key)
  local holder = widget(key).holder
  return { holder.scale, holder.points[1][4], holder.points[1][5] }
end

local function enterCombat()
  Harness.World().combat = true
  Harness.Fire("PLAYER_REGEN_DISABLED")
  Harness.Flush()
end

local function leaveCombat()
  Harness.World().combat = false
  Harness.Fire("PLAYER_REGEN_ENABLED")
  Harness.Flush()
end

local function zoomTo(yards)
  Harness.World().zoom = yards
  Harness.Advance(0.11)
end

describe("zoom factors", function()
  it("are the NEAR values at NEAR and closer, exactly 1 from FAR out, linear between", function()
    Harness.Reset()
    local Zoom = Harness.Load().Zoom
    assert.are.same({ Zoom.SPREAD_NEAR, Zoom.SCALE_NEAR }, { Zoom.Factors(Zoom.NEAR) })
    assert.are.same({ 1, 1 }, { Zoom.Factors(Zoom.FAR) })
    assert.are.same({ 1, 1 }, { Zoom.Factors(39) }, "farther than FAR clamps to the fixed layout")
    assert.are.same({ Zoom.SPREAD_NEAR, Zoom.SCALE_NEAR }, { Zoom.Factors(0) }, "first person clamps to NEAR")
    assert.are.same({ Zoom.SPREAD_NEAR, Zoom.SCALE_NEAR }, { Zoom.Factors(-3) })
    local mid = (Zoom.NEAR + Zoom.FAR) / 2
    local spread, scale = Zoom.Factors(mid)
    assert.is_true(math.abs(spread - (Zoom.SPREAD_NEAR + 1) / 2) < 1e-9)
    assert.is_true(math.abs(scale - (Zoom.SCALE_NEAR + 1) / 2) < 1e-9)
  end)

  it("are 1 and 1 for no zoom, a non-number or NaN", function()
    Harness.Reset()
    local Zoom = Harness.Load().Zoom
    assert.are.same({ 1, 1 }, { Zoom.Factors(nil) })
    assert.are.same({ 1, 1 }, { Zoom.Factors("12") })
    assert.are.same({ 1, 1 }, { Zoom.Factors(0 / 0) })
  end)
end)

describe("the HUD and the camera zoom", function()
  it("spreads and grows the icons zoomed in, and is the exact fixed layout from 15 yd out", function()
    Harness.Login()
    local fixed = holderPoint("judgement")
    zoomTo(2)
    local near = holderPoint("judgement")
    assert.is_true(near[1] > fixed[1], "bigger")
    assert.is_true(math.abs(near[2] * near[1]) > math.abs(fixed[2] * fixed[1]), "further from the feet point")
    zoomTo(30)
    assert.are.same(fixed, holderPoint("judgement"))
  end)

  it("caps the zoom indoors, where walls push the camera in", function()
    Harness.Login()
    Harness.World().indoors = true
    zoomTo(20)
    local state = ns().Zoom.Current()
    assert.are.equal("indoors", state.source)
    assert.are.equal(ns().Zoom.INDOOR_ZOOM, state.zoom)
    assert.is_true(state.spread > 1)
  end)

  it("restores the exact fixed layout with /lw zoom off and brings the zoom back with /lw zoom on", function()
    Harness.Login()
    local fixed = holderPoint("devotion")
    zoomTo(3)
    assert.are_not.same(fixed, holderPoint("devotion"))
    Harness.Slash("/lw zoom off")
    Harness.Flush()
    assert.are.same(fixed, holderPoint("devotion"))
    assert.is_false(LightwellDB.shared.zoom)
    Harness.Slash("/lw zoom on")
    Harness.Flush()
    assert.are_not.same(fixed, holderPoint("devotion"))
  end)

  it("keeps /lw zoom off across a reload", function()
    Harness.Login()
    Harness.Slash("/lw zoom off")
    local saved = LightwellDB
    Harness.Reset(function(world)
      world.zoom = 3
    end)
    rawset(_G, "LightwellDB", saved)
    Harness.Load()
    Harness.Fire("PLAYER_LOGIN")
    Harness.Fire("PLAYER_ENTERING_WORLD", false, true)
    Harness.Flush()
    assert.is_false(LightwellDB.shared.zoom)
    assert.are.same({ 1, 1 }, { ns().Zoom.Current().spread, ns().Zoom.Current().scale })
  end)

  it("does no layout work while the zoom stays put", function()
    Harness.Login()
    zoomTo(5)
    local ran = ns().Lockdown.ran.layout or 0
    Harness.Advance(2)
    assert.are.equal(ran, ns().Lockdown.ran.layout or 0, "no relayout for an unchanged zoom")
    zoomTo(5.02)
    assert.are.equal(ran, ns().Lockdown.ran.layout or 0, "a move under STEP is ignored")
    zoomTo(8)
    assert.are.equal(ran + 1, ns().Lockdown.ran.layout)
  end)

  it("settles on exactly the fixed layout when the camera eases to rest just past FAR", function()
    Harness.Login()
    local fixed = holderPoint("judgement")
    zoomTo(14.96)
    zoomTo(15)
    assert.are.same({ 1, 1 }, { ns().Zoom.Current().spread, ns().Zoom.Current().scale })
    assert.are.same(fixed, holderPoint("judgement"))
  end)

  it("falls back to the fixed layout without errors when the client has no zoom", function()
    Harness.Login(function(world)
      world.zoom = "missing"
    end)
    Harness.Advance(1)
    local state = ns().Zoom.Current()
    assert.are.equal("missing", state.source)
    assert.are.same({ 1, 1 }, { state.spread, state.scale })
    local text = ns().Report.Text()
    assert.matches("Zoom: on, source missing", text, 1, true)
    assert.matches("Zoom probe GetCameraZoom(): absent, type nil", text, 1, true)
  end)

  it("lists the zoom probe and the zoom in the report", function()
    Harness.Login()
    zoomTo(7.5)
    local text = ns().Report.Text()
    assert.matches("Zoom: on, source GetCameraZoom, camera 7.50 yd, used 7.50 yd, spread ", text, 1, true)
    assert.matches("Zoom probe GetCameraZoom(): present, type number, sample 7.5", text, 1, true)
    assert.matches('Zoom probe GetCVar("cameraDistanceMaxZoomFactor"): present, type string, sample 1.9', text, 1, true)
    assert.matches("Zoom probe IsIndoors(): present, type boolean, sample false", text, 1, true)
    assert.matches('Zoom probe C_NamePlate.GetNamePlateForUnit("player"): absent', text, 1, true)
  end)
end)

describe("click-to-cast icons", function()
  local function attributes(key)
    return widget(key).holder.attributes
  end

  it("casts each icon's spell by its rank-free name, self buffs on you, the rest on your target", function()
    Harness.Login()
    for key, name in pairs({ devotion = "Devotion Aura", righteousFury = "Righteous Fury", might = "Blessing of Might" }) do
      assert.are.same({ useOnKeyDown = false, type1 = "spell", spell1 = name, unit1 = "player" }, attributes(key), key)
    end
    for key, name in pairs({ judgement = "Judgement", holyLight = "Holy Light", hammer = "Hammer of Justice" }) do
      assert.are.same({ useOnKeyDown = false, type1 = "spell", spell1 = name }, attributes(key), key)
    end
    assert.are.same({ "AnyUp", "AnyDown" }, widget("judgement").holder.clicks)
    assert.are.same({ "RightButton", "MiddleButton", "Button4", "Button5" }, widget("judgement").holder.passThrough,
      "right-drag turns the camera, and side buttons reach their bindings")
    assert.is_true(widget("judgement").holder.mouse)
    assert.is_false(widget("judgement").frame.mouse, "the drawing never takes the mouse")
  end)

  it("gives every seal its own button that casts that seal on you, whichever seal is up", function()
    Harness.Login()
    Harness.Aura("player", { name = "Seal of the Crusader", spellId = 21082, left = 30, fromPlayer = true })
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    assert.are.same({ useOnKeyDown = false, type1 = "spell", spell1 = "Seal of the Crusader", unit1 = "player" },
      attributes("sealCrusader"))
    assert.are.same({ useOnKeyDown = false, type1 = "spell", spell1 = "Seal of Righteousness", unit1 = "player" },
      attributes("sealRighteousness"))
  end)

  it("builds a button for a spell learned out of combat, and waits for the end of combat when learned in one", function()
    Harness.Login()
    Harness.World().known[26573] = true
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.are.equal("Consecration", attributes("consecration").spell1)
    Harness.World().known[20925] = true
    enterCombat()
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.are_not.equal("SecureActionButtonTemplate", widget("holyShield").holder.template,
      "no secure button is made in combat: the icon shows, display only")
    assert.is_true(widget("holyShield").holder.shown)
    assert.are.same({}, Harness.World().blocked)
    leaveCombat()
    assert.are.equal("SecureActionButtonTemplate", widget("holyShield").holder.template)
    assert.are.equal("Holy Shield", attributes("holyShield").spell1)
    assert.are.equal(widget("holyShield").holder, widget("holyShield").frame.parent, "the drawing moved onto the button")
  end)

  it("re-resolves the spell on SPELLS_CHANGED: a new rank still casts by the name", function()
    Harness.Login()
    Harness.World().known[10290] = true
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.are.equal("Devotion Aura", attributes("devotion").spell1)
    assert.are.equal(10290, ns().Core.Snapshot().devotion.id, "the highest known rank")
  end)

  it("shows the spell's tooltip on hover", function()
    Harness.Login()
    local holder = widget("judgement").holder
    holder.scripts.OnEnter(holder)
    assert.are.equal(20271, GameTooltip.spell)
    assert.is_true(GameTooltip.shown)
    holder.scripts.OnLeave(holder)
    assert.is_false(GameTooltip.shown)
  end)

  it("turns the mouse off on every button with /lw click off", function()
    Harness.Login()
    Harness.Slash("/lw click off")
    Harness.Flush()
    assert.is_false(widget("judgement").holder.mouse)
    Harness.Slash("/lw click on")
    Harness.Flush()
    assert.is_true(widget("judgement").holder.mouse)
  end)

  it("keeps a button's mouse off when the client refuses the right-button pass-through", function()
    Harness.Login(function(world)
      world.noPassThrough = true
    end)
    assert.is_false(widget("judgement").holder.mouse, "a right-drag is never eaten")
    assert.matches("right-button pass-through refused, so mouse off", ns().Report.Text(), 1, true)
  end)

  it("lists each button's attributes and the combat queue in the report", function()
    Harness.Login()
    local text = ns().Report.Text()
    assert.matches("Button devotion: type spell, spell Devotion Aura, unit player, mouse on, waits for end of combat no", text, 1, true)
    assert.matches("Button judgement: type spell, spell Judgement, unit target, mouse on", text, 1, true)
    assert.matches("Combat queue: 0 pending (none)", text, 1, true)
  end)
end)

describe("combat lockdown", function()
  it("never touches a secure button or its parent in combat, and applies everything once combat ends", function()
    Harness.Login()
    enterCombat()
    zoomTo(3)
    zoomTo(4)
    zoomTo(2.5)
    Harness.Slash("/lw move 0 -150")
    Harness.Slash("/lw layout holy")
    Harness.Slash("/lw zoom off")
    Harness.Slash("/lw zoom on")
    Harness.Slash("/lw click off")
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(1)
    assert.are.same({}, Harness.World().blocked, "nothing reached a protected frame")
    assert.are.same({ "place", "layout" }, ns().Lockdown.Pending())
    assert.matches("Applies when combat ends.", table.concat(Harness.HudLines(), "\n"), 1, true)
    local ran = ns().Lockdown.ran.layout or 0
    leaveCombat()
    assert.are.same({}, ns().Lockdown.Pending())
    assert.are.equal(ran + 1, ns().Lockdown.ran.layout, "every queued layout ran once")
    assert.are.same({ "CENTER", UIParent, "CENTER", 0, -150 }, { ns().Icons.root:GetPoint(1) })
    assert.is_false(widget("judgement").holder.mouse)
  end)

  it("coalesces zoom changes in combat into one layout when combat ends", function()
    Harness.Login()
    enterCombat()
    local before = holderPoint("judgement")
    for _, yards in ipairs({ 3, 4, 5, 6, 2 }) do
      zoomTo(yards)
    end
    assert.are.same(before, holderPoint("judgement"), "the HUD holds still in a fight")
    local ran = ns().Lockdown.ran.layout or 0
    leaveCombat()
    assert.are.equal(ran + 1, ns().Lockdown.ran.layout)
    assert.are_not.same(before, holderPoint("judgement"))
  end)

  it("dims an icon that leaves the book in combat instead of hiding its button, then hides it after", function()
    Harness.Login(function(world)
      world.known[19896] = true
      world.foreverCombat = true
    end)
    local holder = widget("shadowResistance").holder
    assert.is_true(holder.shown)
    enterCombat()
    Harness.World().known[19896] = false
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.is_true(holder.shown, "a button cannot hide in combat")
    assert.are.equal(ns().Icons.DIM_ALPHA, widget("shadowResistance").stateAlpha, "dimmed, never invisible")
    Harness.Advance(0.4)
    assert.are.equal(ns().Icons.DIM_ALPHA, widget("shadowResistance").frame.alpha, "dimmed even at full opacity in combat")
    assert.is_true(widget("shadowResistance").icon.desaturated)
    assert.are.same({}, Harness.World().blocked)
    leaveCombat()
    assert.is_false(holder.shown)
  end)

  it("draws display-only icons when the addon loads in combat, and makes their buttons when combat ends", function()
    Harness.Login(function(world)
      world.combat = true
    end)
    assert.are_not.equal("SecureActionButtonTemplate", widget("judgement").holder.template)
    assert.is_true(widget("judgement").holder.shown, "the HUD shows for the whole fight")
    assert.is_false(widget("judgement").holder.mouse)
    assert.are.same({}, Harness.World().blocked)
    leaveCombat()
    assert.are.equal("SecureActionButtonTemplate", widget("judgement").holder.template)
    assert.is_true(widget("judgement").holder.shown)
    assert.are.equal("Judgement", widget("judgement").holder.attributes.spell1)
  end)

  it("keeps the plain trackers still in combat too, so none drifts over a frozen button", function()
    Harness.Holy(function(world)
      world.trees = { 31, 5, 15 }
    end)
    enterCombat()
    Harness.Advance(1.1)
    assert.is_true(ns().Icons.shown.mana)
    local mana = { widget("mana").holder.scale, widget("mana").holder.points[1][4], widget("mana").holder.points[1][5] }
    zoomTo(2)
    Harness.Advance(0.5)
    assert.are.same(mana, { widget("mana").holder.scale, widget("mana").holder.points[1][4], widget("mana").holder.points[1][5] })
    leaveCombat()
  end)

  it("keeps painting cooldowns, buff timers and states in combat", function()
    Harness.Login()
    enterCombat()
    Harness.World().cooldowns[20271] = { startTime = Harness.World().time, duration = 10, isOnGCD = false }
    Harness.Fire("SPELL_UPDATE_COOLDOWN")
    Harness.Flush()
    assert.are.same({ start = Harness.World().time - 0.11, length = 10 }, widget("judgement").cooldown.duration)
    assert.are.same({}, Harness.World().blocked)
  end)
end)

describe("buff timers", function()
  it("formats the time left as 59, 1:30 and 12m", function()
    Harness.Reset()
    local Text = Harness.Load().Text
    assert.are.equal("59", Text.Clock(59))
    assert.are.equal("1", Text.Clock(0.2))
    assert.are.equal("1:30", Text.Clock(90))
    assert.are.equal("9:59", Text.Clock(599))
    assert.are.equal("12m", Text.Clock(725))
    assert.are.equal("0", Text.Clock(-4))
  end)

  it("shows a buff's own time left from the aura, with no countdown numbers from the client", function()
    Harness.Login()
    Harness.Aura("player", { name = "Blessing of Might", spellId = 19740, left = 300, fromPlayer = true })
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    local might = widget("might")
    assert.are.equal("5:00", might.text.text)
    assert.is_true(might.cooldown.hideNumbers)
    assert.are.equal(300, might.cooldown.duration.length)
    assert.are.same(ns().Icons.TONES.ok, might.text.color)
  end)

  it("turns a long buff's text warn-red in its last 60 s and a short one's in its last 10 s", function()
    Harness.Login()
    Harness.Aura("player", { name = "Blessing of Might", spellId = 19740, left = 300, fromPlayer = true })
    Harness.Aura("player", { name = "Seal of Righteousness", spellId = 20154, left = 30, fromPlayer = true })
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    Harness.Advance(19)
    assert.are.same(ns().Icons.TONES.ok, widget("sealRighteousness").text.color, "11 s left on a 30 s seal")
    Harness.Advance(2)
    assert.are.same(ns().Icons.TONES.warn, widget("sealRighteousness").text.color, "9 s left")
    assert.are.same(ns().Icons.TONES.ok, widget("might").text.color, "4:39 left on a 5 min Blessing")
    Harness.Advance(220)
    assert.are.same(ns().Icons.TONES.warn, widget("might").text.color, "59 s left")
  end)

  it("takes the warning thresholds from /lw set warnshort and warnlong", function()
    Harness.Login()
    Harness.Slash("/lw set warnshort 20")
    Harness.Aura("player", { name = "Seal of Righteousness", spellId = 20154, left = 30, fromPlayer = true })
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    Harness.Advance(11)
    assert.are.same(ns().Icons.TONES.warn, widget("sealRighteousness").text.color)
  end)

  it("shows a missing buff grey and dimmed, and a never-ending one lit with no text", function()
    Harness.Login()
    Harness.Aura("player", { name = "Devotion Aura", spellId = 465, fromPlayer = true })
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    assert.is_true(widget("devotion").lit)
    assert.are.equal("", widget("devotion").text.text)
    assert.is_true(widget("might").icon.desaturated)
    assert.are.equal(ns().Icons.DIM_ALPHA, widget("might").stateAlpha)
  end)
end)

describe("the mouse lint allow-list", function()
  local FACTORY = table.concat({
    "local function newButton(parent, key)",
    '  local button = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")',
    '  button:RegisterForClicks("AnyUp", "AnyDown")',
    '  button:SetScript("OnEnter", showTip)',
    "  return button",
    "end",
    "local function buttonMouse(button, on)",
    "  button:EnableMouse(on)",
    "end",
  }, "\n")

  it("passes the secure factory functions in Icons.lua", function()
    assert.are.same({}, Mouse.Scan("Icons.lua", FACTORY))
    assert.are.same({}, Api.Scan("Icons.lua", FACTORY))
  end)

  it("still fails EnableMouse(true) on any other frame, in Icons.lua or elsewhere", function()
    assert.are.equal(1, #Mouse.Scan("Icons.lua", "local function paint(key)\n  frame:EnableMouse(true)\nend"))
    assert.are.equal(1, #Mouse.Scan("Icons.lua", FACTORY .. "\nlocal function draw()\n  holder:EnableMouse(true)\nend"))
    assert.are.equal(1, #Mouse.Scan("Hud.lua", "frame:EnableMouse(true)"))
    assert.are.equal(1, #Mouse.Scan("Icons.lua", "frame:SetPropagateKeyboardInput(true)"))
  end)

  it("fails the factory's own lines outside the factory or in another file", function()
    assert.is_true(#Mouse.Scan("Hud.lua", FACTORY) > 0)
    assert.is_true(#Api.Scan("Hud.lua", FACTORY) > 0)
    local twice = FACTORY .. '\nlocal function newButton(parent, key)\n  local button = CreateFrame("Button", nil, parent, '
      .. '"SecureActionButtonTemplate")\nend'
    assert.are.equal(1, #Api.Scan("Icons.lua", twice), "one secure button site only")
  end)

  it("allows only the factory's exact lines, in its first definition", function()
    local function lines(list)
      return table.concat(list, "\n")
    end
    local wheel = lines({ "local function newButton(parent, key)", "  button:EnableMouseWheel(true)", "end" })
    assert.are.equal(1, #Mouse.Scan("Icons.lua", wheel), "a wheel inside the factory is still a finding")
    local again = lines({ FACTORY, "local function buttonMouse(button, on)", "  button:EnableMouse(true)", "end" })
    assert.are.equal(1, #Mouse.Scan("Icons.lua", again), "a second definition is not exempt")
    local leak = lines({ "local function newButton(parent, key)", "  return button", "end -- done",
      "  f:EnableMouse(true)" })
    assert.are.equal(1, #Mouse.Scan("Icons.lua", leak), "an end with a comment still closes the factory")
  end)

  it("allows SetAttribute only on the one apply line and bans macro attributes", function()
    local apply = table.concat({ "local function apply(widget, want)", "  holder:SetAttribute(pair[1], pair[2])", "end" }, "\n")
    assert.are.same({}, Api.Scan("Icons.lua", apply))
    assert.are.equal(1, #Api.Scan("Icons.lua",
      table.concat({ "local function draw()", '  holder:SetAttribute("type1", "spell")', "end" }, "\n")))
    assert.are.equal(1, #Api.Scan("Core.lua", apply))
    assert.are.equal(1, #Api.Scan("Icons.lua", 'local t = { "type1", "macro" }'))
    assert.are.equal(1, #Api.Scan("Icons.lua", 'local t = { "macrotext1", "/cast X" }'))
  end)

  it("allows the zoom poll's read lines and still bans camera calls and hooks", function()
    assert.are.same({}, Mouse.Scan("Zoom.lua", "local readZoom = GetCameraZoom"))
    assert.are.equal(1, #Mouse.Scan("Zoom.lua", "CameraZoomIn(1)"))
    assert.are.equal(1, #Mouse.Scan("Zoom.lua", 'hooksecurefunc("CameraZoomOut", f)'))
    assert.are.equal(1, #Mouse.Scan("Icons.lua", "local readZoom = GetCameraZoom"))
    assert.are.equal(1, #Mouse.Scan("Zoom.lua", "MouselookStart()"))
  end)
end)
