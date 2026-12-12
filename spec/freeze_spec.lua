local Harness = require("spec.harness")

-- Round 4: the applied record is the freeze, and a learn event walks the book at once (docs/DESIGN-R4.md, Combat
-- lockdown and Refresh events).

local function ns()
  return Harness.ns
end

local function widget(key)
  return ns().Icons.Widget(key)
end

-- Where a holder sits, in UI units from the feet point.
local function placed(key)
  local holder = widget(key).holder
  return { holder.points[1][4] * holder.scale, holder.points[1][5] * holder.scale }
end

local function near(a, b)
  return math.abs(a[1] - b[1]) < 1e-6 and math.abs(a[2] - b[2]) < 1e-6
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

-- Teaches spells as a trainer visit does: in the book and known, then the learn event and its walk.
local function learn(...)
  for _, id in ipairs({ ... }) do
    Harness.World().known[id] = true
    local book = Harness.World().book
    if book ~= nil then
      table.insert(book[2].items, { name = Harness.CATALOG[id], spellID = id, subName = "Rank " .. (Harness.RANK[id] or 1) })
    end
  end
  Harness.Fire("SPELLS_CHANGED")
  Harness.Advance(0.3)
end

local function level13()
  Harness.Login(function(world)
    world.book = Harness.BookOf(Harness.LEVEL_13)
  end)
end

describe("Redemption, the spell that had no slot", function()
  it("appears in Guard one walk after SPELLS_CHANGED, with its own button", function()
    level13()
    assert.is_nil(ns().Icons.shown.redemption)
    local walks = ns().Core.walks.count
    learn(7328)
    assert.is_true(ns().Icons.shown.redemption)
    local guard = ns().Icons.view.members.guard
    assert.are.equal("redemption", guard[#guard], "last in Guard by its order")
    assert.are.same({ 304, 6 }, placed("redemption"), "the fifth Guard slot")
    assert.are.equal("SecureActionButtonTemplate", widget("redemption").holder.template)
    assert.are.same({ useOnKeyDown = false, type1 = "spell", spell1 = "Redemption" }, widget("redemption").holder.attributes)
    assert.are.equal(walks + 1, ns().Core.walks.count)
  end)

  it("appears display-only when learned in combat, and gets its button after the fight", function()
    level13()
    enterCombat()
    learn(7328)
    assert.is_true(ns().Icons.shown.redemption, "it shows at once")
    assert.are_not.equal("SecureActionButtonTemplate", widget("redemption").holder.template, "no secure button in combat")
    assert.are.same({ 304, 6 }, placed("redemption"), "in the open Guard column, from the record")
    assert.are.same({}, Harness.World().blocked)
    leaveCombat()
    assert.are.equal("SecureActionButtonTemplate", widget("redemption").holder.template)
    assert.are.equal("Redemption", widget("redemption").holder.attributes.spell1)
    assert.are.equal(widget("redemption").holder, widget("redemption").frame.parent, "the drawing moved onto the button")
  end)
end)

describe("refresh events", function()
  it("makes one walk for a burst of learn events, 0.2 s after the last", function()
    level13()
    local walks = ns().Core.walks.count
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.1)
    Harness.Fire("LEARNED_SPELL_IN_SKILL_LINE")
    Harness.Advance(0.1)
    Harness.Fire("PLAYER_LEVEL_UP")
    Harness.Advance(0.15)
    assert.are.equal(walks, ns().Core.walks.count, "still waiting for the burst to end")
    Harness.Advance(0.1)
    assert.are.equal(walks + 1, ns().Core.walks.count)
    assert.are.equal("PLAYER_LEVEL_UP", ns().Core.walks.last.event)
  end)

  it("walks within 1 s even when the events never stop", function()
    level13()
    local walks = ns().Core.walks.count
    for _ = 1, 12 do
      Harness.Fire("SPELLS_CHANGED")
      Harness.Advance(0.1)
    end
    assert.is_true(ns().Core.walks.count > walks)
  end)

  it("registers no LEARNED_SPELL_IN_TAB and still reports that the client refuses it", function()
    level13()
    assert.is_nil(ns().Core.DETECT_EVENTS.LEARNED_SPELL_IN_TAB)
    assert.matches("LEARNED_SPELL_IN_TAB", table.concat(ns().Core.failedEvents, ","), 1, true)
  end)
end)

describe("the freeze", function()
  it("keeps every icon at the applied spread in combat, and puts new spells in open slots of the record", function()
    Harness.Holy(function(world)
      world.trees = { 31, 5, 15 }
    end)
    enterCombat()
    Harness.Advance(1.1)
    assert.is_true(ns().Icons.shown.mana)
    local mana = placed("mana")
    local judgement = placed("judgement")
    zoomTo(2)
    Harness.Advance(0.5)
    assert.is_true(near(judgement, placed("judgement")), "buttons stay put")
    assert.is_true(near(mana, placed("mana")), "the mana tracker does not move")
    learn(26573, 1044)
    assert.is_true(ns().Icons.shown.consecration)
    assert.are.same({ 80, -86 }, placed("consecration"), "next free slot of the open Strike line, at the frozen spread")
    assert.is_nil(ns().Icons.shown.freedom, "Guard's open column is full")
    local text = ns().Report.Text()
    assert.matches("Waits for end of combat: Blessing of Freedom (Utilities guard column full)", text, 1, true)
    assert.matches("in use as the freeze: yes", text, 1, true)
    assert.are.same({}, Harness.World().blocked)
    local ran = ns().Lockdown.ran.layout or 0
    leaveCombat()
    assert.are.equal(ran + 1, ns().Lockdown.ran.layout, "one layout job after the fight")
    assert.is_true(ns().Icons.shown.freedom)
    assert.is_false(near(judgement, placed("judgement")), "the live zoom applies after the fight")
    assert.are.equal("SecureActionButtonTemplate", widget("consecration").holder.template)
  end)

  it("hands two arrivals in one group two different slots", function()
    level13()
    enterCombat()
    learn(26573, 1310994)
    assert.is_false(near(placed("consecration"), placed("swiftJudgement")))
    assert.are.same({}, Harness.World().blocked)
  end)

  it("keeps the freeze while a Flush still finds lockdown and retries", function()
    level13()
    enterCombat()
    zoomTo(2)
    local judgement = placed("judgement")
    Harness.Fire("PLAYER_REGEN_ENABLED")
    Harness.Advance(0.3)
    assert.is_not_nil(ns().Layout.Record())
    assert.is_true(ns().Icons.view.frozen, "draws in the retry window read the record")
    assert.is_true(near(judgement, placed("judgement")))
    Harness.World().combat = false
    Harness.Advance(0.5)
    assert.is_false(ns().Icons.view.frozen or false)
    assert.is_false(near(judgement, placed("judgement")), "the flush ran the layout job with the live zoom")
    assert.are.same({}, Harness.World().blocked)
  end)

  it("takes the first draw as the record after a /reload in combat", function()
    Harness.Login(function(world)
      world.combat = true
    end)
    local record = ns().Layout.Record()
    assert.is_not_nil(record)
    assert.is_true(record.fromCombat)
    local judgement = placed("judgement")
    zoomTo(2)
    Harness.Advance(0.5)
    assert.is_true(near(judgement, placed("judgement")))
    assert.are.same({}, Harness.World().blocked)
  end)

  it("reads the record's settings in combat: a /lw scale or a hidden spell waits, the fade does not", function()
    level13()
    enterCombat()
    local judgement = placed("judgement")
    ns().Core.Profile().hidden.judgement = true
    ns().Core.SetValue("scale", 1.4, true)
    Harness.Advance(0.5)
    assert.is_true(ns().Icons.shown.judgement, "a spell hidden in a fight keeps its icon and button")
    assert.is_true(near(judgement, placed("judgement")))
    leaveCombat()
    assert.is_nil(ns().Icons.shown.judgement)
    assert.is_true(widget("hammer").holder.scale > 36 / 45, "the new size applies after the fight")
  end)

  it("ends every flush with a fresh record, even with no job queued (Fable R4B M1 W5)", function()
    level13()
    enterCombat()
    leaveCombat()
    assert.is_not_nil(ns().Layout.Record(), "a combat that starts right after still has a record")
    assert.is_nil(ns().Layout.Record().fromCombat)
  end)

  it("puts a seal learned in combat into an empty placeholder column (N1)", function()
    Harness.Login(function(world)
      for _, id in ipairs({ 20154, 21082, 19740, 25780 }) do
        world.known[id] = nil
      end
    end)
    enterCombat()
    learn(20154)
    assert.is_true(ns().Icons.shown.sealRighteousness)
    assert.are.same({ -248, 150 }, placed("sealRighteousness"))
  end)
end)
