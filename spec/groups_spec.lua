local Harness = require("spec.harness")

local ns
local Groups

local SCREEN_16_9 = { w = 1365, h = 768 }
local SCREEN_4_3 = { w = 1024, h = 768 }

local LEVEL_13 = {
  auras = { "devotion" },
  buffs = { "sealRighteousness", "sealCrusader", "sealFury", "righteousFury", "might" },
  heals = { "holyLight" },
  strike = { "judgement", "holyStrike", "hammer" },
  guard = { "divineProtection", "bop", "layOnHands", "purify", "redemption" },
}

local LEVEL_30 = {
  auras = { "devotion", "retribution", "concentration", "shadowResistance" },
  buffs = { "sealRighteousness", "sealCrusader", "sealFury", "sealJustice", "sealLight", "righteousFury", "might", "wisdom",
    "kings" },
  heals = { "holyLight", "flash" },
  strike = { "judgement", "holyStrike", "consecration", "exorcism", "hammer", "turnUndead" },
  guard = { "divineProtection", "bop", "layOnHands", "purify", "freedom", "divineIntervention", "redemption" },
}

local HOLY_60 = {
  auras = { "devotion", "retribution", "concentration", "shadowResistance", "frostResistance", "fireResistance" },
  buffs = { "sealRighteousness", "sealCrusader", "sealFury", "sealJustice", "sealLight", "sealWisdom", "righteousFury", "might",
    "wisdom", "kings" },
  heals = { "holyLight", "flash", "holyShock", "divineFavor", "vigil", "oath" },
  strike = { "judgement", "holyStrike", "consecration", "exorcism", "hammerOfWrath", "holyWrath", "hammer", "turnUndead" },
  guard = { "divineProtection", "divineShield", "bop", "layOnHands", "cleanse", "freedom", "sacrifice", "divineIntervention",
    "redemption" },
}

local EMPTY = { auras = {}, buffs = {}, heals = {}, strike = {}, guard = {} }

local function inputs(extra)
  local base = { spread = 1, zoomScale = 1, scale = 1, gap = 20, zone = 1, offset = { x = 0, y = -100 }, screen = SCREEN_16_9,
    place = { auras = "left", buffs = "left", heals = "right", strike = "under", guard = "right" } }
  for key, value in pairs(extra or {}) do
    base[key] = value
  end
  return base
end

local function at(plan, key)
  local slot = plan.slots[key]
  return { slot.x, slot.y }
end

local function near(a, b)
  return math.abs(a - b) < 1e-6
end

before_each(function()
  Harness.Reset()
  ns = Harness.Load()
  Groups = ns.Groups
end)

describe("the planner at level 13, Protection", function()
  it("places every group as the design's table says", function()
    local plan = Groups.Plan(LEVEL_13, inputs())
    assert.are.same({ -248, 150 }, at(plan, "sealRighteousness"))
    assert.are.same({ -248, 78 }, at(plan, "sealFury"))
    assert.are.same({ -284, 150 }, at(plan, "righteousFury"), "the Blessing shelf starts a column")
    assert.are.same({ -340, 150 }, at(plan, "devotion"))
    assert.are.same({ 248, 150 }, at(plan, "holyLight"))
    assert.are.same({ 304, 6 }, at(plan, "redemption"), "Redemption, fifth in Guard")
    assert.are.same({ -40, -86 }, at(plan, "judgement"))
    assert.are.same({ 40, -86 }, at(plan, "hammer"))
    assert.are.same({ 250, -86 }, { plan.trackers.mana.x, plan.trackers.mana.y })
    assert.are.same({ 290, -86 }, { plan.trackers.consumables.x, plan.trackers.consumables.y })
    assert.is_true(plan.fit.fits)
    assert.are.same({}, plan.fit.gave)
    assert.are.same({}, plan.check)
  end)

  it("moves Auras outward when Buffs gains a column, and nothing toward the body", function()
    local before = Groups.Plan(LEVEL_13, inputs())
    local grown = {}
    for group, list in pairs(LEVEL_13) do
      grown[group] = list
    end
    grown.buffs = { "sealRighteousness", "sealCrusader", "sealFury", "sealJustice", "sealLight", "sealWisdom", "righteousFury",
      "might" }
    local after = Groups.Plan(grown, inputs())
    assert.are.equal(-340, before.slots.devotion.x)
    assert.are.equal(-376, after.slots.devotion.x)
    assert.are.equal(before.slots.sealRighteousness.x, after.slots.sealRighteousness.x)
  end)

  it("keeps one column for an empty group, so an outer group never jumps toward the body", function()
    local list = { auras = { "devotion" }, buffs = {}, heals = {}, strike = {}, guard = { "bop" } }
    local plan = Groups.Plan(list, inputs())
    assert.are.equal(-304, plan.slots.devotion.x)
    assert.are.equal(304, plan.slots.bop.x)
  end)
end)

describe("the planner at level 30 and level 60", function()
  it("fills level 30 Protection", function()
    local plan = Groups.Plan(LEVEL_30, inputs())
    assert.are.equal(-248, plan.slots.sealLight.x)
    assert.are.equal(-284, plan.slots.kings.x)
    assert.are.equal(-340, plan.slots.shadowResistance.x)
    assert.are.equal(304, plan.slots.purify.x)
    assert.are.equal(304, plan.slots.freedom.x)
    assert.are.equal(340, plan.slots.divineIntervention.x, "Guard's sixth spell opens its second column")
    assert.are.equal(-100, plan.slots.judgement.x, "six Strike icons centred")
    assert.is_true(plan.fit.fits)
  end)

  it("fills level 60 Holy as the design's sketch", function()
    local plan = Groups.Plan(HOLY_60, inputs())
    assert.are.equal(-284, plan.slots.sealWisdom.x, "Seal of Wisdom alone in the second column")
    assert.are.equal(-320, plan.slots.righteousFury.x)
    assert.are.equal(-376, plan.slots.devotion.x)
    assert.are.equal(-412, plan.slots.fireResistance.x)
    assert.are.equal(284, plan.slots.oath.x, "Heals' sixth spell opens its second column")
    assert.are.equal(340, plan.slots.divineProtection.x)
    assert.are.equal(376, plan.slots.sacrifice.x)
    assert.are.same({ -140, -86 }, at(plan, "judgement"))
    assert.are.same({ 140, -86 }, at(plan, "turnUndead"))
    assert.are.same({ 250, -86 }, { plan.trackers.mana.x, plan.trackers.mana.y })
    assert.are.same({}, plan.groups.buffs.overflow, "no group overflows with the Forever spells known today")
    assert.is_true(plan.fit.fits)
    assert.are.same({}, plan.check)
  end)
end)

describe("overflow", function()
  it("counts columns per shelf: a sixth Blessing-shelf family overflows with a +N marker and a report line", function()
    ns.Families.byId.fakeBlessing = { id = "fakeBlessing", name = "Blessing of Tests", group = "buffs", shelf = "blessing", order = 130 }
    local list = { auras = {}, heals = {}, strike = {}, guard = {},
      buffs = { "sealRighteousness", "sealCrusader", "sealFury", "sealJustice", "sealLight", "sealWisdom", "sealCommand",
        "righteousFury", "might", "wisdom", "kings", "light", "fakeBlessing" } }
    local plan = Groups.Plan(list, inputs())
    local buffs = plan.groups.buffs
    assert.are.equal(3, #buffs.cells)
    assert.are.same({ "light", "fakeBlessing" }, buffs.overflow)
    assert.are.equal(2, buffs.marker.n)
    assert.are.same({ -320, 6 }, { buffs.marker.x, buffs.marker.y }, "the marker takes the last slot")
    assert.is_nil(plan.slots.light)
    assert.are.equal("buffs", plan.leftOut.fakeBlessing)
  end)

  it("fits an eighth seal in the second column without overflow", function()
    local list = { auras = {}, heals = {}, strike = {}, guard = {},
      buffs = { "sealRighteousness", "sealCrusader", "sealFury", "sealJustice", "sealLight", "sealWisdom", "sealCommand",
        "righteousFury", "might", "wisdom", "kings", "light" } }
    assert.are.same({}, Groups.Plan(list, inputs()).groups.buffs.overflow)
  end)
end)

describe("the fit", function()
  it("stops the spread at 1.44 for level 13 at a 3 yd zoom, the design's worked example", function()
    local spread, scale = ns.Zoom.Factors(3)
    local plan = Groups.Plan(LEVEL_13, inputs({ spread = spread, zoomScale = scale }))
    assert.is_true(near(plan.fit.state.spread, 1.44), tostring(plan.fit.state.spread))
    assert.matches("Fit: spread 2.11 does not fit, used 1.44", plan.fit.gave[1], 1, true)
    assert.is_true(plan.fit.fits)
  end)

  it("clamps the zoomed-in spread on a 16:9 and a 4:3 screen and keeps everything inside the safe box", function()
    for _, screen in ipairs({ SCREEN_16_9, SCREEN_4_3 }) do
      local plan = Groups.Plan(LEVEL_30, inputs({ spread = 2.2, zoomScale = 1.3, screen = screen }))
      assert.is_true(plan.fit.state.spread < 2.2, screen.w .. " lowers the spread")
      if plan.fit.fits then
        for _, b in ipairs(plan.boxes) do
          assert.is_true(b.l >= plan.safe.l - 1e-6 and b.r <= plan.safe.r + 1e-6 and b.b >= plan.safe.b - 1e-6, b.name)
        end
      end
      assert.are.same({}, plan.check)
    end
  end)

  it("names what gave way on 4:3 at level 13, and says when even the smallest state does not fit", function()
    local plan = Groups.Plan(LEVEL_13, inputs({ screen = SCREEN_4_3 }))
    assert.is_true(plan.fit.fits)
    assert.matches("Fit: space between groups 20 does not fit, used 8", table.concat(plan.fit.gave, "\n"), 1, true)
    assert.are.same({}, plan.check)
    local tight = Groups.Plan(HOLY_60, inputs({ screen = SCREEN_4_3 }))
    assert.is_false(tight.fit.fits)
    assert.are.equal(ns.Text.FIT_NONE, tight.fit.gave[#tight.fit.gave])
    assert.are.same({ 1, 8, 1, 0.7, 0.8 }, { tight.fit.state.spread, tight.fit.state.gap, tight.fit.state.zoomScale,
      tight.fit.state.scale, tight.fit.state.zone }, "drawn at the smallest state")
    assert.are.same({}, tight.check, "still no overlap and nothing in the zone")
  end)

  it("lowers /lw scale only when the asked size does not fit, and says so", function()
    local plan = Groups.Plan(HOLY_60, inputs({ scale = 1.4 }))
    assert.is_true(plan.fit.fits)
    assert.is_true(plan.fit.state.scale <= 1.4)
    if plan.fit.state.scale < 1.4 then
      assert.matches("Fit: /lw scale 1.40 does not fit", table.concat(plan.fit.gave, "\n"), 1, true)
    end
  end)
end)

describe("the invariant", function()
  it("never overlaps two slots and never enters the zone, at every scale 0.7 to 1.4 and zoom 2 to 15 yd", function()
    for _, list in ipairs({ LEVEL_13, LEVEL_30, HOLY_60, EMPTY }) do
      for scale = 0.7, 1.4001, 0.1 do
        for yards = 2, 15, 1 do
          local spread, zoomScale = ns.Zoom.Factors(yards)
          local plan = Groups.Plan(list, inputs({ scale = scale, spread = spread, zoomScale = zoomScale }))
          assert.are.same({}, plan.check, string.format("scale %.1f, %d yd", scale, yards))
          for _, b in ipairs(plan.boxes) do
            assert.is_false(Groups.Overlaps(b, plan.zone), b.name)
          end
        end
      end
    end
  end)

  it("keeps the drag handle clear of every slot, label and the zone, at every size and placement, groups empty or full", function()
    local placements = {
      { auras = "left", buffs = "left", heals = "right", strike = "under", guard = "right" },
      { auras = "left", buffs = "left", heals = "under", strike = "right", guard = "right" },
      { auras = "right", buffs = "left", heals = "left", strike = "under", guard = "under" },
    }
    for _, list in ipairs({ HOLY_60, EMPTY }) do
      for _, place in ipairs(placements) do
        for _, scale in ipairs({ 0.7, 1, 1.4 }) do
          for _, spread in ipairs({ 1, 1.6, 2.2 }) do
            for _, zone in ipairs({ 0.8, 1, 1.3 }) do
              local plan = Groups.Layout(list, Groups.Place(place, ns.Profile.PLACE),
                { spread = spread, zoomScale = 1, scale = scale, gap = 20, zone = zone })
              assert.is_false(Groups.Overlaps(plan.handle, plan.zone))
              for _, b in ipairs(plan.boxes) do
                assert.is_false(Groups.Overlaps(plan.handle, b), b.name)
              end
              for _, label in ipairs(plan.labels) do
                assert.is_false(Groups.Overlaps(plan.handle, label.box), label.text)
              end
            end
          end
        end
      end
    end
  end)
end)

describe("placement", function()
  it("puts Heals under the feet as the only group there: both lines, trackers right of them", function()
    local place = { auras = "left", buffs = "left", heals = "under", strike = "right", guard = "right" }
    local plan = Groups.Plan(HOLY_60, inputs({ place = place }))
    assert.are.equal("under", plan.groups.heals.side)
    assert.are.equal(2, plan.groups.heals.capacity)
    assert.are.equal(-86, plan.slots.holyLight.y)
    assert.are.equal(248, plan.slots.judgement.x, "Strike is the innermost group on the right")
    assert.are.same({}, plan.check)
  end)

  it("gives two groups under one line each, the higher priority on top", function()
    local place = { auras = "left", buffs = "left", heals = "under", strike = "under", guard = "right" }
    local plan = Groups.Plan(HOLY_60, inputs({ place = place }))
    assert.are.equal(-86, plan.slots.judgement.y, "Strike first")
    assert.are.equal(-126, plan.slots.holyLight.y)
    assert.are.equal(1, plan.groups.heals.capacity)
    assert.is_true(plan.trackers.mana.x > 224, "trackers right of the zone and the lines")
    assert.are.same({}, plan.check)
  end)

  it("keeps the strip's nominal place with nothing under, and starts the trackers 8 u right of the zone", function()
    local place = { auras = "left", buffs = "left", heals = "right", strike = "right", guard = "right" }
    local plan = Groups.Plan(LEVEL_13, inputs({ place = place }))
    assert.are.same({ 250, -86 }, { plan.trackers.mana.x, plan.trackers.mana.y })
  end)

  it("sends a fourth group asking for a side back to a side with room, and says so", function()
    local sides, moves = Groups.Place({ auras = "left", buffs = "left", heals = "left", strike = "left", guard = "left" },
      ns.Profile.PLACE)
    local left = 0
    for _, side in pairs(sides) do
      left = left + (side == "left" and 1 or 0)
    end
    assert.are.equal(3, left)
    assert.are.equal(2, #moves)
    assert.matches("Placement: Auras asked Left, Left holds 3 groups, used", moves[1], 1, true)
  end)

  it("takes the default for an unknown side", function()
    local sides = Groups.Place({ heals = "sideways" }, ns.Profile.PLACE)
    assert.are.equal("right", sides.heals)
  end)
end)
