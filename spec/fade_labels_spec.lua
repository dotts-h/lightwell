local Harness = require("spec.harness")

local function ns()
  return Harness.ns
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

local function target(input)
  local base = { combat = false, target = false, fade = 0.4, state = 1, now = 100 }
  for key, value in pairs(input) do
    base[key] = value
  end
  return ns().Fade.Target(base)
end

describe("targetAlpha", function()
  before_each(function()
    Harness.Reset()
    Harness.Load()
  end)

  it("is the fade value idle, and full in combat or with an attackable target", function()
    assert.are.same({ 0.4, "idle" }, { target({}) })
    assert.are.same({ 1, "combat" }, { target({ combat = true }) })
    assert.are.same({ 1, "target" }, { target({ target = true }) })
  end)

  it("is min(state, factor): a dimmed icon stays dimmed in combat and is 0.4 idle, never 0.2", function()
    assert.are.same({ 0.5, "combat" }, { target({ combat = true, state = 0.5 }) })
    assert.are.same({ 0.4, "idle" }, { target({ state = 0.5 }) })
  end)

  it("brings one icon to full on its glow, its warn window or the mouse, but not on a warn border alone", function()
    assert.are.equal(1, (target({ glow = true })))
    assert.are.equal(1, (target({ warn = true })))
    assert.are.equal(1, (target({ hover = true })))
    assert.are.equal(0.4, (target({ missing = true })), "a warn border alone stays at the idle alpha")
  end)

  it("holds full for 3 s after the last reason, so tab-targeting does not make the HUD pulse", function()
    assert.are.same({ 1, "hold" }, { target({ lastFull = 98 }) })
    assert.are.same({ 0.4, "idle" }, { target({ lastFull = 96.9 }) })
  end)

  it("never goes under the 0.3 floor for anything that casts", function()
    ns().Profile.Load()
    assert.are.equal(0.3, ns().Profile.Set("shared", "fade", 0.1))
  end)
end)

describe("the fade on the HUD", function()
  it("is at the fade value out of combat, full on a draw in lockdown, and back 3 s after the fight, touching no button", function()
    Harness.Login()
    Harness.Advance(2)
    assert.are.equal(0.4, widget("judgement").frame.alpha)
    enterCombat()
    Harness.Advance(0.2)
    assert.are.equal(1, widget("judgement").frame.alpha, "full on the first draw in lockdown")
    leaveCombat()
    Harness.Advance(1)
    assert.are.equal(1, widget("judgement").frame.alpha, "held after the fight")
    Harness.Advance(3)
    assert.are.equal(0.4, widget("judgement").frame.alpha, "eased back down")
    assert.is_nil(widget("judgement").holder.alpha, "the fade never sets a button's alpha")
    assert.is_nil(ns().Icons.root.alpha, "or the root's")
    assert.are.same({}, Harness.World().blocked)
  end)

  it("stops its OnUpdate once every alpha has arrived", function()
    Harness.Login()
    Harness.Advance(2)
    assert.is_nil(next(Harness.World().updaters), "no OnUpdate runs while nothing moves")
  end)

  it("lifts the HUD for a living attackable target, and not for a dead one", function()
    Harness.Login(function(world)
      world.units.target = Harness.Unit("Kobold", { friendly = false })
    end)
    Harness.Advance(1)
    assert.are.equal(1, widget("judgement").frame.alpha)
    Harness.World().units.target.dead = true
    Harness.Fire("PLAYER_TARGET_CHANGED")
    Harness.Advance(4)
    assert.are.equal(0.4, widget("judgement").frame.alpha)
  end)

  it("brightens a hovered icon at once and lets it go quickly, with no hold", function()
    Harness.Login()
    Harness.Advance(2)
    local holder = widget("judgement").holder
    holder.scripts.OnEnter(holder)
    Harness.Advance(0.2)
    assert.are.equal(1, widget("judgement").frame.alpha)
    assert.are.equal(0.4, widget("hammer").frame.alpha, "only the icon under the mouse")
    holder.scripts.OnLeave(holder)
    Harness.Advance(0.2)
    assert.are.equal(0.4, widget("judgement").frame.alpha)
  end)

  it("applies /lw fade at once, in combat too, and /lw fade off means no fade", function()
    Harness.Login()
    Harness.Slash("/lw fade 0.6")
    Harness.Advance(2)
    assert.are.equal(0.6, widget("judgement").frame.alpha)
    Harness.Slash("/lw fade off")
    Harness.Advance(1)
    assert.are.equal(1, widget("judgement").frame.alpha)
    enterCombat()
    Harness.Slash("/lw fade 0.5")
    assert.are.equal(0.5, LightwellDB.shared.fade, "saved at once")
    assert.is_nil(Harness.HudRow("Applies when combat ends"), "never waits")
    assert.matches("Fade: 0.50 idle, now 1.00 (combat)", ns().Report.Text(), 1, true)
  end)

  it("waits with /lw scale 1.4 in combat, then runs one layout job when the fight ends", function()
    Harness.Login()
    enterCombat()
    local scale = widget("judgement").holder.scale
    Harness.Slash("/lw scale 1.4")
    Harness.Advance(1)
    assert.are.equal(scale, widget("judgement").holder.scale, "nothing moves in combat")
    assert.is_not_nil(Harness.HudRow("Applies when combat ends"))
    local ran = ns().Lockdown.ran.layout or 0
    leaveCombat()
    assert.are.equal(ran + 1, ns().Lockdown.ran.layout)
    assert.is_true(widget("judgement").holder.scale > scale)
    assert.are.same({}, Harness.World().blocked)
  end)
end)

describe("fade review fixes (Fable R4B M2)", function()
  it("draws the first frame after a load at its target, with no flash at full (B2)", function()
    Harness.Login()
    assert.are.equal(0.4, widget("judgement").frame.alpha)
  end)

  it("snaps a button that goes dim in combat, so it never looks live (B2)", function()
    Harness.Login(function(world)
      world.known[19896] = true
    end)
    enterCombat()
    Harness.Advance(0.3)
    Harness.World().known[19896] = false
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.25)
    assert.are.equal(0.5, widget("shadowResistance").frame.alpha, "no ease from 1 for a leaving button")
  end)

  it("keeps /lw report alive when a probe field is broken (B3)", function()
    Harness.Login(function(world)
      world.book = Harness.BookOf({ 635 })
    end)
    local book = ns().Core.Snapshot().book
    book.probe.lines = { { name = nil, count = nil } }
    book.unlisted = { { id = "nope", spellID = nil } }
    ns().Core.walks.last = nil
    local text = ns().Report.Text()
    assert.matches("Spellbook: 1 lines (1 nil 0)", text, 1, true)
    assert.matches("Fade:", text, 1, true)
  end)

  it("clears a hover when /lw click off takes the mouse away (W2)", function()
    Harness.Login()
    local holder = widget("judgement").holder
    holder.scripts.OnEnter(holder)
    Harness.Slash("/lw click off")
    Harness.Advance(0.5)
    assert.is_nil(holder.hover)
    assert.are.equal(0.4, widget("judgement").frame.alpha)
  end)

  it("wakes itself when the hold ends, with no event and no redraw (B1)", function()
    Harness.Login()
    enterCombat()
    leaveCombat()
    Harness.Advance(0.2)
    for _, timer in ipairs(Harness.World().timers) do
      timer.cancelled = true
    end
    Harness.Advance(3.7)
    assert.are.equal(0.4, widget("judgement").frame.alpha)
    assert.is_nil(next(Harness.World().updaters), "and stops once there")
  end)

  it("says the HUD is held after a fight in the report (W3)", function()
    Harness.Login()
    enterCombat()
    leaveCombat()
    Harness.Advance(1)
    assert.matches("now 1.00 (held 3 s after a reason)", ns().Report.Text(), 1, true)
  end)
end)

describe("group labels", function()
  it("show out of combat at 0.5 over each group, hide in combat, and come back after", function()
    Harness.Login()
    local label = ns().Icons.Label("buffs")
    assert.is_true(label:IsShown())
    assert.are.equal("BUFFS", label.text)
    assert.are.equal(0.5, label.alpha)
    assert.are.equal("UTILITIES", ns().Icons.Label("strike").text)
    enterCombat()
    assert.is_false(label:IsShown())
    leaveCombat()
    assert.is_true(label:IsShown())
  end)

  it("hide with the labels setting off, even out of combat", function()
    Harness.Login()
    ns().Core.SetValue("labels", false)
    assert.is_false(ns().Icons.Label("buffs"):IsShown())
  end)

  it("take no mouse, and no frame but the icon buttons does", function()
    Harness.Login()
    for _, frame in ipairs(Harness.Frames()) do
      if frame.template ~= "SecureActionButtonTemplate" then
        assert.is_false(frame.mouse, tostring(frame.kind))
      end
    end
    assert.matches("Mouse: %d+ HUD frames checked, 0 take the mouse", ns().Report.Text())
  end)

  it("shows a +N marker, not a button, when a group overflows", function()
    Harness.Login(function(world)
      for _, id in ipairs({ 20154, 21082, 1311649, 20164, 20165, 20166, 20375, 25780, 19740, 19742, 20217, 26650 }) do
        world.known[id] = true
      end
    end)
    ns().Families.byId.fakeBlessing = { id = "fakeBlessing", name = "Blessing of Tests", group = "buffs", shelf = "blessing",
      order = 130, ranks = { 26650 } }
    local members = ns().Layout.Members
    ns().Layout.Members = function(...)
      local list = members(...)
      table.insert(list.buffs, "fakeBlessing")
      return list
    end
    Harness.Advance(0.3)
    local marker = ns().Icons.Marker("buffs")
    assert.is_not_nil(marker)
    assert.are.equal("+2", marker.text)
    assert.are.equal("FontString", marker.kind)
    assert.matches("Overflow: Buffs needs more columns than its 3: not drawn Blessing of Light, Blessing of Tests",
      ns().Report.Text(), 1, true)
  end)
end)

describe("the Spellbook section of the report", function()
  it("prints every probe line", function()
    Harness.Login(function(world)
      world.book = Harness.BookOf(Harness.LEVEL_13, { { name = "Blessings", actionID = 12, itemType = 4 } })
    end)
    local text = ns().Report.Text()
    for _, line in ipairs({
      "== Spellbook ==",
      "Spellbook API: GetNumSpellBookSkillLines yes, GetSpellBookSkillLineInfo yes, GetSpellBookItemInfo yes, "
        .. "IsSpellBookItemLowRank yes, FindSpellBookSlotForSpell yes, GetNumSpellTabs missing",
      "Spellbook: 2 lines (1 General 1, 2 Holy 14)",
      'Flyout "Blessings": missing (also in the book as plain spells: missing)',
      "Known by: walk 13, per-family check only",
      "Unlisted rank: none",
      'Rank check: Holy Light in book 635 "Rank 1"; C_Spell.GetSpellInfo("Holy Light") 635; IsSpellKnown(635) true',
      "Exorcism set: none",
      "Events: SPELLS_CHANGED ok, LEARNED_SPELL_IN_SKILL_LINE ok, PLAYER_LEVEL_UP ok, LEARNED_SPELL_IN_TAB refused",
      "Group Utilities guard (1 of 3 columns): Divine Protection",
      "No group: none",
      "Unsorted: none",
      "Overflow: none",
      "Applied layout: at",
      "Waits for end of combat: none",
      "Fade: 0.40 idle",
    }) do
      assert.matches(line, text, 1, true)
    end
  end)

  it("says when the walk was unreadable and the rank IDs decided", function()
    Harness.Login()
    assert.matches("Spellbook: unreadable (missing), used rank IDs", ns().Report.Text(), 1, true)
  end)
end)
