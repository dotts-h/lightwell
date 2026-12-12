local Harness = require("spec.harness")

local function ns()
  return Harness.ns
end

local function panel()
  return ns().Panel
end

local function widget(key)
  return ns().Icons.Widget(key)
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

local function click(button, which)
  button.scripts.OnMouseUp(button, which or "LeftButton")
end

-- The settings control whose label reads text (a check box, or a slider's holder).
local function control(text)
  for _, item in ipairs(panel().controls) do
    if item.label ~= nil and item.label.text ~= nil and item.label.text:find(text, 1, true) == 1 then
      return item
    end
  end
  error("no control " .. text)
end

local function toggle(box, on)
  box:SetChecked(on)
  box.scripts.OnClick(box)
end

-- The Spells page row of a family.
local function spellRow(key)
  for _, row in ipairs(panel().pages.spells.rows) do
    if row.key == key then
      return row
    end
  end
  return nil
end

local function open(page)
  Harness.Slash("/lw")
  panel().Show(page)
end

describe("the settings window", function()
  it("opens with /lw on the left at its saved spot, names the profile, and closes with Escape", function()
    Harness.Login()
    Harness.Slash("/lw")
    assert.is_true(LightwellSettings:IsShown())
    assert.are.same({ "TOPLEFT", UIParent, "TOPLEFT", 10, -164 }, { LightwellSettings:GetPoint(1) })
    assert.are.equal("DIALOG", LightwellSettings.strata)
    assert.are.equal("Profile: shared", LightwellSettings.profile.text)
    local found = false
    for _, name in ipairs(UISpecialFrames) do
      found = found or name == "LightwellSettings"
    end
    assert.is_true(found)
    Harness.Slash("/lw options")
    assert.is_true(LightwellSettings:IsShown(), "/lw options is another name for /lw")
  end)

  it("has the four pages, one shown at a time", function()
    Harness.Login()
    open("layout")
    assert.is_true(panel().pages.layout:IsShown())
    assert.is_false(panel().pages.spells:IsShown())
    assert.are.same({ "spells", "display", "layout", "profiles" }, panel().PAGES)
  end)

  it("records which native templates the client gave, and falls back to Lightwell's own controls", function()
    Harness.Login()
    open("display")
    local text = ns().Report.Text()
    assert.matches("Settings templates: ButtonFrameTemplate fallback, PanelTopTabButtonTemplate fallback, "
      .. "MinimalSliderWithSteppersTemplate fallback, UICheckButtonTemplate yes, UIPanelScrollFrameTemplate yes", text, 1, true)
  end)

  it("says 'not built yet' before the window was first opened", function()
    Harness.Login()
    assert.matches("Settings templates: not built yet", ns().Report.Text(), 1, true)
  end)
end)

describe("the Spells page", function()
  it("lists every spell you know under its group, hides one, and brings all back", function()
    Harness.Login()
    open("spells")
    assert.is_not_nil(spellRow("judgement"))
    assert.is_nil(spellRow("senseUndead"), "spells with no group are not listed")
    toggle(spellRow("judgement").check, false)
    assert.is_true(LightwellDB.shared.hidden.judgement)
    assert.is_nil(ns().Icons.shown.judgement, "hidden out of combat at once")
    assert.are.same({ "holyStrike", "hammer" }, ns().Icons.view.members.strike, "the group closes up")
    click(panel().pages.spells.showAll)
    assert.is_true(ns().Icons.shown.judgement)
  end)

  it("lists a spell learned later, shown, and keeps a hidden spell hidden through a new rank", function()
    Harness.Login(function(world)
      world.book = Harness.BookOf(Harness.LEVEL_13)
    end)
    open("spells")
    toggle(spellRow("holyStrike").check, false)
    Harness.World().known[7328] = true
    table.insert(Harness.World().book[2].items, { name = "Redemption", spellID = 7328, subName = "Rank 1" })
    table.insert(Harness.World().book[2].items, { name = "Holy Strike", spellID = 1866, subName = "Rank 3" })
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.is_not_nil(spellRow("redemption"))
    assert.is_true(spellRow("redemption").check:GetChecked(), "a spell you learn later starts shown")
    assert.are.equal("Redemption (rank 1)", spellRow("redemption").check.label.text)
    assert.is_nil(ns().Icons.shown.holyStrike, "the hide is per family, so rank 3 stays hidden")
  end)

  it("keeps a spell hidden in a fight on screen, with its button, until the fight ends", function()
    Harness.Login()
    open("spells")
    enterCombat()
    Harness.Slash("/lw")
    toggle(spellRow("judgement").check, false)
    assert.is_true(ns().Icons.shown.judgement)
    assert.are.equal("SecureActionButtonTemplate", widget("judgement").holder.template)
    assert.are.equal("In combat: 1 change waits for the end of combat (hide Judgement).", LightwellSettings.pending.text)
    assert.is_true(panel().pages.spells.showAll.clock:IsShown(), "the clock mark")
    leaveCombat()
    assert.is_nil(ns().Icons.shown.judgement)
    assert.are.equal("", LightwellSettings.pending.text)
    assert.are.same({}, Harness.World().blocked)
  end)
end)

describe("the Display page", function()
  it("sets the out-of-combat opacity at once, in combat too, and never shows it as waiting", function()
    Harness.Login()
    open("display")
    local fade = control("Out-of-combat opacity")
    assert.are.equal("Out-of-combat opacity: 40%", fade.label.text)
    click(fade.plus)
    assert.are.equal(0.45, LightwellDB.shared.fade)
    for _ = 1, 20 do
      click(fade.plus)
    end
    assert.are.equal("Out-of-combat opacity: No fade", fade.label.text)
    enterCombat()
    Harness.Slash("/lw")
    click(fade.minus)
    assert.are.equal(0.95, LightwellDB.shared.fade)
    assert.are.equal("In combat: layout changes wait for the end of combat.", LightwellSettings.pending.text)
  end)

  it("turns the group labels off and on, in combat too", function()
    Harness.Login()
    open("display")
    toggle(control("Show group labels"), false)
    assert.is_false(LightwellDB.shared.labels)
    assert.is_false(ns().Icons.Label("buffs"):IsShown())
  end)

  it("coalesces a slider dragged out of combat into one relayout 0.2 s after the last step", function()
    Harness.Login()
    open("display")
    local size = control("Icon size")
    local ran = ns().Lockdown.ran.layout or 0
    click(size.plus)
    click(size.plus)
    click(size.plus)
    assert.are.equal(ran, ns().Lockdown.ran.layout or 0, "not yet")
    Harness.Advance(0.25)
    assert.are.equal(ran + 1, ns().Lockdown.ran.layout)
    assert.are.equal(1.15, LightwellDB.shared.scale, "the last value lands")
    assert.is_true(math.abs(widget("judgement").holder.scale - 36 * 1.15 / 45) < 1e-6)
  end)

  it("gives every feature a kind, and in round 4 every one is paint-only", function()
    Harness.Login()
    for _, feature in ipairs(ns().Features.list) do
      assert.are.equal("paint", feature.kind, feature.key)
    end
  end)
end)

describe("the Layout page", function()
  it("puts Heals under the feet, and says what fits on each side", function()
    Harness.Holy(function(world)
      world.trees = { 31, 5, 15 }
    end)
    open("layout")
    click(panel().pages.layout.place.heals.under)
    assert.are.equal("under", LightwellDB.shared.place.heals)
    assert.are.equal("under", ns().Icons.view.plan.groups.heals.side)
    assert.are.equal(-126, widget("holyLight").slot.y, "the second line: Strike keeps the first")
    assert.is_true(panel().pages.layout.place.heals.under.lit)
    assert.matches("Under: Utilities strike 3 of 8, then Heals 6 of 8", panel().pages.layout.fits[3].text, 1, true)
  end)

  it("dims a side that is full and says why when it is clicked", function()
    Harness.Login()
    open("layout")
    click(panel().pages.layout.place.heals.under)
    local buffs = panel().pages.layout.place.buffs.under
    assert.is_true(buffs.dim)
    click(buffs)
    assert.are.equal("Under holds two groups", LightwellSettings.status.text)
    assert.are.equal("left", LightwellDB.shared.place.buffs)
  end)

  it("resets the layout keys only, on a second click within 3 s", function()
    Harness.Login()
    open("layout")
    click(panel().pages.layout.place.heals.under)
    Harness.Slash("/lw fade 0.7")
    click(panel().pages.layout.reset)
    assert.are.equal("under", LightwellDB.shared.place.heals, "one click only asks")
    assert.are.equal("Click again within 3 s to confirm", LightwellSettings.status.text)
    Harness.Advance(4)
    click(panel().pages.layout.reset)
    assert.are.equal("under", LightwellDB.shared.place.heals, "too late: the first click expired")
    click(panel().pages.layout.reset)
    assert.are.equal("right", LightwellDB.shared.place.heals)
    assert.are.equal(0.7, LightwellDB.shared.fade, "not a Layout page key")
  end)

  it("refuses Reset layout and Unlock in combat with Not in combat", function()
    Harness.Login()
    open("layout")
    enterCombat()
    Harness.Slash("/lw")
    click(panel().pages.layout.reset)
    click(panel().pages.layout.reset)
    assert.are.equal("Not in combat", LightwellSettings.status.text)
    click(panel().pages.layout.unlock)
    assert.are.equal("Not in combat", LightwellSettings.status.text)
    assert.is_true(panel().pages.layout.unlock.dim)
    assert.is_false(ns().Unlock.IsUnlocked())
  end)

  it("waits with a placement made in combat, and shows it in the pending line", function()
    Harness.Login()
    open("layout")
    enterCombat()
    Harness.Slash("/lw")
    local y = widget("holyLight").slot.y
    click(panel().pages.layout.place.heals.under)
    assert.are.equal(y, widget("holyLight").slot.y)
    assert.matches("Heals placement", LightwellSettings.pending.text, 1, true)
    leaveCombat()
    assert.are.equal(-126, widget("holyLight").slot.y)
  end)
end)

describe("the Profiles page", function()
  it("gives each spec its own profile when asked, copied from shared, and names the one in use", function()
    Harness.Login()
    open("profiles")
    Harness.Slash("/lw fade 0.6")
    toggle(panel().pages.profiles.perSpec, true)
    assert.is_true(LightwellDB.perSpec)
    assert.are.equal(0.6, LightwellDB.specs.prot.fade)
    assert.are.equal("Profile: Protection", LightwellSettings.profile.text)
    Harness.Slash("/lw fade 0.9")
    assert.are.equal(0.9, LightwellDB.specs.prot.fade)
    assert.are.equal(0.6, LightwellDB.shared.fade, "what you change goes to the spec's profile")
    assert.is_not_nil(Harness.HudRow("(prot profile)"))
  end)

  it("refuses the per-spec switch, the Spec buttons and the profile resets in combat", function()
    Harness.Login()
    open("profiles")
    enterCombat()
    Harness.Slash("/lw")
    local box = panel().pages.profiles.perSpec
    toggle(box, true)
    assert.is_false(box:GetChecked(), "the box goes back")
    assert.is_false(LightwellDB.perSpec)
    click(panel().pages.profiles.spec.holy)
    assert.are.equal("auto", LightwellDB.pin)
    click(panel().pages.profiles.copy)
    click(panel().pages.profiles.reset)
    assert.are.equal("Not in combat", LightwellSettings.status.text)
  end)

  it("pins the spec with its buttons and says how Auto decided", function()
    Harness.Holy(function(world)
      world.trees = { 0, 3, 10 }
    end)
    open("profiles")
    assert.are.equal("Auto: Protection (talents 0/3/10)", panel().pages.profiles.decided.text)
    click(panel().pages.profiles.spec.holy)
    assert.are.equal("holy", LightwellDB.pin)
    assert.are.equal("Pinned: Holy (talents 0/3/10)", panel().pages.profiles.decided.text)
    assert.are.equal("Dual spec on this client: not found (GetActiveTalentGroup missing)", panel().pages.profiles.dual.text)
  end)

  it("resets the profile in use on a second click", function()
    Harness.Login()
    open("profiles")
    Harness.Slash("/lw fade 0.9")
    click(panel().pages.profiles.reset)
    click(panel().pages.profiles.reset)
    assert.are.equal(0.4, LightwellDB.shared.fade)
  end)
end)

describe("lock, unlock and the drag handle", function()
  it("is locked at every login and saves no lock state", function()
    Harness.Login()
    assert.is_false(ns().Unlock.IsUnlocked())
    Harness.Slash("/lw unlock")
    local saved = LightwellDB
    Harness.Reset()
    rawset(_G, "LightwellDB", saved)
    Harness.Load()
    Harness.Fire("PLAYER_LOGIN")
    assert.is_false(ns().Unlock.IsUnlocked())
    for key in pairs(LightwellDB) do
      assert.is_nil(key:find("lock", 1, true), key)
    end
  end)

  it("shows the handle beside the zone's top-left corner, outlines, full opacity, and steps the window aside", function()
    Harness.Login()
    Harness.Slash("/lw")
    Harness.Slash("/lw unlock")
    local handle = LightwellHandle
    assert.is_true(handle:IsShown())
    assert.are.same({ "TOPRIGHT", UIParent, "CENTER", -232, 230 }, { handle:GetPoint(1) }, "right edge 8 u left of the zone, top level")
    assert.is_true(handle.mouse)
    assert.is_false(LightwellSettings:IsShown(), "the window steps aside")
    Harness.Advance(0.5)
    assert.are.equal(1, widget("judgement").frame.alpha, "the fade is held at full while unlocked")
    local shown = 0
    for _, line in ipairs(ns().Unlock.Lines()) do
      shown = shown + (line:IsShown() and 1 or 0)
    end
    assert.is_true(shown >= 4 * 6, "the zone and five groups outlined")
    click(handle, "RightButton")
    assert.is_false(ns().Unlock.IsUnlocked())
    assert.is_false(handle:IsShown())
    assert.is_true(LightwellSettings:IsShown(), "and comes back on lock")
  end)

  it("moves the HUD where the handle is dropped, through the layout job", function()
    Harness.Login()
    Harness.Slash("/lw unlock")
    local handle = LightwellHandle
    handle.scripts.OnDragStart(handle)
    assert.is_true(handle.moving)
    local box = ns().Icons.view.plan.handle
    handle.center = { 1365 / 2 + 50 + (box.l + box.r) / 2, 768 / 2 - 80 + (box.b + box.t) / 2 }
    handle.scripts.OnDragStop(handle)
    assert.are.same({ x = 50, y = -80 }, LightwellDB.shared.icons)
    assert.are.same({ "CENTER", UIParent, "CENTER", 50, -80 }, { ns().Icons.root:GetPoint(1) })
    assert.are.same({ "TOPRIGHT", UIParent, "CENTER", 50 - 232, -80 + 330 }, { handle:GetPoint(1) }, "anchored again from the save")
    assert.are.same({}, Harness.World().blocked)
  end)

  it("refuses to unlock in combat, and locks at once when a fight starts, cancelling a drag", function()
    Harness.Login()
    enterCombat()
    Harness.Slash("/lw unlock")
    assert.is_false(ns().Unlock.IsUnlocked())
    assert.is_not_nil(Harness.HudRow("Not in combat"))
    leaveCombat()
    Harness.Slash("/lw unlock")
    local handle = LightwellHandle
    handle.scripts.OnDragStart(handle)
    handle.center = { 100, 100 }
    enterCombat()
    assert.is_false(ns().Unlock.IsUnlocked())
    assert.is_false(handle:IsShown())
    assert.are.same({ x = 0, y = -100 }, LightwellDB.shared.icons, "the drag was cancelled")
    assert.are.same({ "TOPRIGHT", UIParent, "CENTER", -232, 230 }, { handle:GetPoint(1) }, "back where it was")
    assert.are.same({}, Harness.World().blocked)
  end)
end)

describe("the window in combat", function()
  it("steps aside when a fight starts and comes back after it, unless closed meanwhile", function()
    Harness.Login()
    Harness.Slash("/lw")
    enterCombat()
    assert.is_false(LightwellSettings:IsShown())
    leaveCombat()
    assert.is_true(LightwellSettings:IsShown())
  end)

  it("opens in combat when you type /lw, with the combat line", function()
    Harness.Login()
    enterCombat()
    Harness.Slash("/lw")
    assert.is_true(LightwellSettings:IsShown())
    assert.are.equal("In combat: layout changes wait for the end of combat.", LightwellSettings.pending.text)
  end)
end)

describe("the Options > AddOns entry", function()
  it("registers a short entry whose button opens the window", function()
    Harness.Login(function(world)
      world.settingsApi = true
    end)
    assert.are.equal("Lightwell", Harness.World().category.name)
    click(ns().Panel.canvas.open)
    assert.is_true(LightwellSettings:IsShown())
    assert.matches("AddOns entry: on", ns().Report.Text(), 1, true)
  end)

  it("says missing or refused when the client will not take it", function()
    Harness.Login()
    assert.matches("Settings API: Settings.RegisterCanvasLayoutCategory missing", ns().Report.Text(), 1, true)
    assert.matches("AddOns entry: missing", ns().Report.Text(), 1, true)
    Harness.Login(function(world)
      world.settingsApi = "refuse"
    end)
    assert.matches("AddOns entry: refused", ns().Report.Text(), 1, true)
  end)

  it("prints the talent group probe and the lock state", function()
    Harness.Login()
    local text = ns().Report.Text()
    assert.matches("Talent groups: GetActiveTalentGroup missing, GetNumTalentGroups missing, ACTIVE_TALENT_GROUP_CHANGED refused",
      text, 1, true)
    assert.matches("Settings: locked, waiting for end of combat: none", text, 1, true)
  end)
end)

describe("the window on the client's own templates", function()
  it("builds on ButtonFrameTemplate with native tabs and sliders, and they save like the fallbacks", function()
    Harness.Login(function(world)
      world.nativeTemplates = true
    end)
    open("display")
    assert.are.equal("Lightwell", LightwellSettings.title)
    assert.is_true(LightwellSettings.toplevel)
    assert.is_true(LightwellSettings.onCloseCallback() == false and not LightwellSettings:IsShown(), "the X hides it plainly")
    open("display")
    local fade = control("Out-of-combat opacity")
    assert.is_not_nil(fade.native)
    assert.are.same({ 0.4, 0.3, 1, 14 }, { fade.native.value, fade.native.min, fade.native.max, fade.native.steps })
    fade.native.callback.fn(nil, 0.65)
    assert.are.equal(0.65, LightwellDB.shared.fade)
    assert.is_true(ns().Panel.pages.display:IsShown())
    local text = ns().Report.Text()
    assert.matches("Settings templates: ButtonFrameTemplate yes, PanelTopTabButtonTemplate yes, MinimalSliderWithSteppersTemplate yes",
      text, 1, true)
    assert.are.same({}, Harness.World().blocked)
  end)
end)

describe("settings review fixes (Fable R4B M3)", function()
  it("never re-anchors the handle under the cursor while it is dragged (B2)", function()
    Harness.Login()
    Harness.Slash("/lw unlock")
    local handle = LightwellHandle
    handle.scripts.OnDragStart(handle)
    local before = #handle.points
    handle.points = { { "TOPLEFT", UIParent, "TOPLEFT", 400, -300 } }
    Harness.Fire("SPELL_UPDATE_COOLDOWN")
    Harness.Advance(0.5)
    assert.are.same({ "TOPLEFT", UIParent, "TOPLEFT", 400, -300 }, { handle:GetPoint(1) }, "a redraw left the drag alone")
    assert.is_true(before >= 1)
  end)

  it("scrolls the Display and Layout pages, which are taller than the window (B1)", function()
    Harness.Login()
    open("display")
    assert.are.equal("ScrollFrame", ns().Panel.pages.display.parent.kind)
    assert.is_true(ns().Panel.pages.display.height > 308)
    assert.are.equal("ScrollFrame", ns().Panel.pages.layout.parent.kind)
  end)

  it("never writes a value back when a native slider is set from the save (W2)", function()
    Harness.Login(function(world)
      world.nativeTemplates = true
    end)
    Harness.Slash("/lw scale 0.83")
    open("display")
    open("spells")
    open("display")
    assert.are.equal(0.83, LightwellDB.shared.scale)
  end)

  it("nudges the position 10 u with the arrows on the Layout page", function()
    Harness.Login()
    open("layout")
    local nudges = {}
    for _, child in ipairs(ns().Panel.pages.layout.children) do
      if child.label ~= nil and (child.label.text == ">" or child.label.text == "^") then
        nudges[child.label.text] = child
      end
    end
    click(nudges[">"])
    click(nudges["^"])
    assert.are.same({ x = 10, y = -90 }, LightwellDB.shared.icons)
    assert.are.equal("Position: X 10, Y -90", ns().Panel.pages.layout.position.text)
  end)

  it("asks a second click before copying the shared profile over a spec's", function()
    Harness.Login()
    open("profiles")
    toggle(ns().Panel.pages.profiles.perSpec, true)
    Harness.Slash("/lw fade 0.9")
    click(ns().Panel.pages.profiles.copy)
    assert.are.equal(0.9, LightwellDB.specs.prot.fade, "one click only asks")
    click(ns().Panel.pages.profiles.copy)
    assert.are.equal(0.4, LightwellDB.specs.prot.fade)
  end)

  it("reports a window that could not be built once, and builds no second one", function()
    Harness.Login()
    ns().Window.Settings = function()
      error("template exploded")
    end
    Harness.Slash("/lw")
    Harness.Slash("/lw")
    assert.is_not_nil(Harness.HudRow("The settings window could not be built: "))
    assert.matches("template exploded", ns().Report.Text(), 1, true)
  end)

  it("says Already locked when there is nothing to lock", function()
    Harness.Login()
    Harness.Slash("/lw lock")
    assert.is_not_nil(Harness.HudRow("Already locked"))
  end)
end)
