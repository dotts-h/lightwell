local Harness = require("spec.harness")

local function icons()
  return Harness.ns.Icons
end

-- The keys on screen, sorted, or only those in one group ("row", "left", "right").
local function shown(group)
  local keys = {}
  for key in pairs(icons().shown or {}) do
    local slot = icons().Widget(key).slot
    local where = slot.size == 36 and "row" or (slot.x < 0 and "left" or "right")
    if group == nil or group == where then
      keys[#keys + 1] = key
    end
  end
  table.sort(keys)
  return keys
end

-- The keys of one group in screen order: left to right on a line, top to bottom in a column.
local function ordered(group)
  local keys = shown(group)
  table.sort(keys, function(a, b)
    local sa, sb = icons().Widget(a).slot, icons().Widget(b).slot
    if sa.x ~= sb.x then
      return (group == "left") ~= (sa.x < sb.x)
    end
    return sa.y > sb.y
  end)
  return keys
end

local function widget(key)
  return icons().Widget(key)
end

local function aura(name, extra)
  local fields = { name = name, fromPlayer = true }
  for key, value in pairs(extra or {}) do
    fields[key] = value
  end
  return Harness.Aura("player", fields)
end

local function refresh()
  Harness.Fire("UNIT_AURA", "player")
  Harness.Flush()
end

local function reportText()
  return Harness.ns.Report.Text()
end

local LEVEL_13 = {
  "bop", "devotion", "divineProtection", "hammer", "holyLight", "holyStrike", "judgement", "layOnHands", "might",
  "purify", "righteousFury", "sealCrusader", "sealRighteousness",
}

describe("the icon HUD at level 13, Protection", function()
  before_each(function()
    Harness.Login()
  end)

  it("shows exactly the 13 icons a level-13 Paladin has learned", function()
    assert.are.same(LEVEL_13, shown())
  end)

  it("puts the rotation under the feet, buffs on the left and defence on the right", function()
    assert.are.same({ "sealRighteousness", "sealCrusader", "judgement", "holyStrike", "hammer" }, ordered("row"))
    assert.are.same({ "righteousFury", "devotion", "might" }, ordered("left"))
    assert.are.same({ "divineProtection", "bop", "layOnHands", "holyLight", "purify" }, ordered("right"))
  end)

  it("centres the row on the feet point and gives each left family its own column", function()
    local first, last = widget("sealRighteousness").slot, widget("hammer").slot
    assert.are.equal(0, first.x + last.x, "the row is centred")
    assert.is_true(widget("devotion").slot.x == widget("righteousFury").slot.x)
    assert.is_true(widget("might").slot.x < widget("devotion").slot.x, "Blessings start the next column outward")
  end)

  it("draws native action-button icons with the spell's own art and a template cooldown", function()
    local judgement = widget("judgement")
    assert.are.equal(20271, judgement.icon.texture)
    assert.are.equal("CooldownFrameTemplate", judgement.cooldown.template)
    assert.are.equal(36 / 45, judgement.frame.scale)
  end)

  it("says how many icons show in its one load line", function()
    assert.are.same({ "Lightwell ready: 13 icons, prot layout. /lw report" }, Harness.Printed())
  end)

  it("adds Consecration when it is learned, without a reload", function()
    Harness.World().known[26573] = true
    Harness.Fire("SPELLS_CHANGED")
    Harness.Flush()
    assert.are.same({ "sealRighteousness", "sealCrusader", "judgement", "holyStrike", "consecration", "hammer" }, ordered("row"))
  end)

  it("adds Retribution Aura, Holy Shield and Swift Judgement as they are learned", function()
    for _, id in ipairs({ 7294, 20925, 1310994 }) do
      Harness.World().known[id] = true
    end
    Harness.Fire("SPELLS_CHANGED")
    Harness.Flush()
    assert.are.same({ "sealRighteousness", "sealCrusader", "judgement", "swiftJudgement", "holyStrike", "holyShield", "hammer" },
      ordered("row"))
    assert.are.same({ "righteousFury", "devotion", "retribution", "might" }, ordered("left"))
  end)

  it("draws Cleanse in Purify's place once learned", function()
    Harness.World().known[4987] = true
    Harness.Fire("SPELLS_CHANGED")
    Harness.Flush()
    assert.is_true(icons().shown.cleanse)
    assert.is_nil(icons().shown.purify)
    assert.matches("Purify: hidden, replaced by a learned upgrade", reportText(), 1, true)
  end)

  it("sweeps a spell on cooldown and leaves the global cooldown alone", function()
    Harness.World().cooldowns[20271] = { startTime = 995, duration = 10, isOnGCD = false }
    Harness.World().cooldowns[853] = { startTime = 999, duration = 1.5, isOnGCD = true }
    Harness.Fire("SPELL_UPDATE_COOLDOWN")
    Harness.Flush()
    assert.are.same({ start = 995, length = 10 }, widget("judgement").cooldown.duration)
    assert.is_nil(widget("hammer").cooldown.duration)
  end)

  it("uses the client's duration object when the cooldown is secret", function()
    Harness.World().cooldowns[20271] = "secret"
    Harness.Fire("SPELL_UPDATE_COOLDOWN")
    Harness.Flush()
    assert.are.same({ spell = 20271 }, widget("judgement").cooldown.duration)
  end)
end)

describe("buff state on the icons", function()
  before_each(function()
    Harness.Login()
  end)

  it("dims the seals, the aura, the Blessing and Righteous Fury while none is up", function()
    for _, key in ipairs({ "sealRighteousness", "sealCrusader", "devotion", "might", "righteousFury" }) do
      assert.is_true(widget(key).icon.desaturated, key)
      assert.are.equal(0.5, widget(key).frame.alpha, key)
    end
  end)

  it("lights the Seal, Aura, Blessing and Righteous Fury that are on you", function()
    aura("Seal of Righteousness", { left = 25 })
    aura("Devotion Aura")
    aura("Blessing of Might", { left = 3000 })
    aura("Righteous Fury", { left = 1700 })
    refresh()
    for _, key in ipairs({ "sealRighteousness", "devotion", "might", "righteousFury" }) do
      assert.is_false(widget(key).icon.desaturated, key)
      assert.are.equal(1, widget(key).frame.alpha, key)
    end
    assert.is_true(widget("sealCrusader").icon.desaturated, "the other seal stays dim")
    assert.are.equal("25s", widget("sealRighteousness").text.text, "a seal's last minute shows")
  end)

  it("counts a Greater Blessing as the Blessing being up", function()
    aura("Greater Blessing of Might", { left = 3000, fromPlayer = false })
    refresh()
    assert.is_false(widget("might").icon.desaturated)
    assert.is_false(widget("might").missing)
  end)

  it("borders the first seal when no seal is up in combat, and only then", function()
    assert.is_false(widget("sealRighteousness").missing, "out of combat no border")
    Harness.World().combat = true
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Flush()
    assert.is_true(widget("sealRighteousness").missing)
    assert.is_false(widget("sealCrusader").missing, "one icon per family")
    aura("Seal of the Crusader", { left = 30 })
    refresh()
    assert.is_false(widget("sealRighteousness").missing)
  end)

  it("borders the aura when you run none, and the Blessing out of combat when you have none", function()
    assert.is_true(widget("devotion").missing)
    assert.is_true(widget("might").missing)
    aura("Devotion Aura")
    aura("Blessing of Might", { left = 3000 })
    refresh()
    assert.is_false(widget("devotion").missing)
    assert.is_false(widget("might").missing)
  end)

  it("borders Righteous Fury only in a group", function()
    assert.is_false(widget("righteousFury").missing, "solo levelling never nags")
    Harness.Party({ { "party1", "Tank" } })
    Harness.Fire("GROUP_ROSTER_UPDATE")
    Harness.Flush()
    assert.is_true(widget("righteousFury").missing)
  end)

  it("never draws a secret read as down", function()
    Harness.World().auras.player = "secret"
    Harness.World().combat = true
    Harness.Fire("PLAYER_REGEN_DISABLED")
    refresh()
    for _, key in ipairs({ "sealRighteousness", "devotion", "righteousFury" }) do
      assert.are.equal("unknown", widget(key).lit, key)
      assert.is_false(widget(key).icon.desaturated, key)
      assert.is_false(widget(key).missing, key)
    end
  end)
end)

describe("range and mana tints", function()
  before_each(function()
    Harness.Login(function(world)
      world.units.target = Harness.Unit("Kobold", { friendly = false })
    end)
  end)

  it("tints an out-of-range spell red and leaves one in range clear", function()
    Harness.World().range[20271] = false
    Harness.World().range[853] = true
    Harness.Fire("PLAYER_TARGET_CHANGED")
    Harness.Flush()
    assert.are.same({ 0.8, 0.1, 0.1 }, widget("judgement").icon.vertex)
    assert.are.same({ 1, 1, 1 }, widget("hammer").icon.vertex)
    assert.are.equal("out", widget("judgement").range)
  end)

  it("lets the engine read a secret range answer through the wash", function()
    Harness.World().range[20271] = "secret"
    Harness.Fire("PLAYER_TARGET_CHANGED")
    Harness.Flush()
    assert.is_true(widget("judgement").wash:IsShown())
    assert.is_true(Harness.IsSecret(widget("judgement").wash.alphaFromBoolean))
  end)

  it("tints a spell blue when there is not enough mana, and follows mana between events", function()
    Harness.World().usable[635] = "noMana"
    Harness.Advance(0.25)
    assert.are.same({ 122 / 255, 180 / 255, 1 }, widget("holyLight").icon.vertex)
    Harness.World().usable[635] = nil
    Harness.Advance(0.25)
    assert.are.same({ 1, 1, 1 }, widget("holyLight").icon.vertex)
  end)

  it("shows nothing when the usable answer is secret", function()
    Harness.World().usable[635] = "secret"
    Harness.Advance(0.25)
    assert.is_nil(widget("holyLight").usable)
    assert.are.same({ 1, 1, 1 }, widget("holyLight").icon.vertex)
  end)
end)

describe("the layout choice", function()
  it("switches to Holy when Holy has more points than the other trees together", function()
    Harness.Holy(function(world)
      world.trees = { 31, 5, 15 }
    end)
    assert.are.equal("holy", Harness.ns.Core.Layout().name)
    assert.are.same({ "holyShock", "holyLight", "flash", "divineFavor", "layOnHands", "cleanse", "judgement" }, ordered("row"))
    assert.matches("Layout: Holy, by rule 2", reportText(), 1, true)
    assert.matches("Talent points read: Holy 31, Protection 5, Retribution 15", reportText(), 1, true)
  end)

  it("stays Protection when Holy has no majority, and with no points spent", function()
    Harness.Holy(function(world)
      world.trees = { 20, 21, 0 }
    end)
    assert.are.equal("prot", Harness.ns.Core.Layout().name)
    Harness.Login(function(world)
      world.trees = { 0, 0, 0 }
    end)
    assert.are.equal("prot", Harness.ns.Core.Layout().name)
    assert.are.equal(2, Harness.ns.Core.Layout().rule)
  end)

  it("falls back to the spells when the trees are unreadable", function()
    Harness.Holy(function(world)
      world.trees = "secret"
    end)
    assert.are.equal("holy", Harness.ns.Core.Layout().name)
    assert.are.equal(3, Harness.ns.Core.Layout().rule)
    assert.matches("talent trees unreadable (secret)", reportText(), 1, true)
  end)

  it("re-reads the trees when talents change", function()
    Harness.Holy(function(world)
      world.trees = { 0, 5, 0 }
    end)
    assert.are.equal("prot", Harness.ns.Core.Layout().name)
    Harness.World().trees = { 11, 0, 0 }
    Harness.Fire("PLAYER_TALENT_UPDATE")
    Harness.Flush()
    assert.are.equal("holy", Harness.ns.Core.Layout().name)
    assert.is_true(icons().shown.holyShock)
  end)

  it("obeys /lw layout until /lw layout auto", function()
    Harness.Holy(function(world)
      world.trees = { 31, 5, 15 }
    end)
    Harness.Slash("/lw layout prot")
    Harness.Flush()
    assert.are.equal("prot", Harness.ns.Core.Layout().name)
    assert.is_nil(icons().shown.holyShock)
    assert.matches("by rule 1", reportText(), 1, true)
    Harness.Slash("/lw layout auto")
    Harness.Flush()
    assert.are.equal("holy", Harness.ns.Core.Layout().name)
    assert.are.equal(1, #Harness.Printed(), "the commands answer on screen, not in chat")
  end)
end)

describe("the Holy layout", function()
  before_each(function()
    Harness.Holy(function(world)
      world.trees = { 31, 5, 15 }
      world.units.party1 = Harness.Unit("Tank", { role = "TANK" })
      world.group = true
    end)
  end)

  it("places the healer's kit", function()
    assert.are.same({ "sealWisdom", "sealLight", "sealRighteousness", "sealCrusader", "devotion", "concentration", "might",
      "wisdom", "kings" }, ordered("left"))
    assert.are.same({ "bop", "divineProtection", "divineShield", "hammer", "oath", "vigil" }, shown("right"))
  end)

  it("puts Oath of Light on its icon: lit with time left, a glow when the tank lacks it", function()
    assert.is_true(widget("oath").glowing, "the tank has no Oath")
    assert.is_true(widget("oath").icon.desaturated)
    Harness.Aura("party1", { name = "Oath of Light", fromPlayer = true, left = 3030 })
    Harness.Fire("UNIT_AURA", "party1")
    Harness.Flush()
    assert.is_false(widget("oath").glowing)
    assert.is_false(widget("oath").icon.desaturated)
    assert.are.equal("50m", widget("oath").text.text)
  end)

  it("glows Holy Shock while your Light's Vigil holder can take a free Shock", function()
    Harness.Aura("party1", { name = "Light's Vigil", fromPlayer = true, left = 20 })
    Harness.Fire("UNIT_AURA", "party1")
    Harness.Flush()
    assert.is_true(widget("holyShock").glowing)
    assert.are.equal("Tank", widget("holyShock").text.text)
    assert.are.equal("20s", widget("vigil").text.text)
    assert.is_true(widget("holyShock").alert.ProcLoop.IsPlaying(), "the native proc loop plays")
  end)

  it("glows Holy Light while Infusion of Light is up", function()
    aura("Infusion of Light", { left = 12 })
    refresh()
    assert.is_true(widget("holyLight").glowing)
    assert.are.equal("12s", widget("holyLight").text.text)
  end)

  it("greys the spells Forbearance blocks and shows its time", function()
    aura("Forbearance", { harmful = true, fromPlayer = false, left = 40 })
    refresh()
    for _, key in ipairs({ "divineShield", "divineProtection", "bop", "layOnHands" }) do
      assert.is_true(widget(key).icon.desaturated, key)
      assert.are.equal("40s", widget(key).text.text, key)
    end
    assert.is_false(widget("holyLight").icon.desaturated)
  end)

  it("glows Cleanse with the count of debuffs you can remove", function()
    Harness.Aura("party1", { name = "Poison", harmful = true, dispellable = true, left = 10 })
    Harness.Fire("UNIT_AURA", "party1")
    Harness.Flush()
    assert.is_true(widget("cleanse").glowing)
    assert.are.equal("1", widget("cleanse").text.text)
  end)

  it("shows the mana tracker in combat", function()
    assert.is_nil(icons().shown.mana)
    Harness.World().combat = true
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Advance(1.1)
    assert.is_true(icons().shown.mana)
    assert.are.equal(900000 + 13444, widget("mana").icon.texture)
  end)
end)

describe("click-through", function()
  local function assertNoMouse()
    for _, frame in ipairs(Harness.Frames()) do
      if frame.name ~= "LightwellReportWindow" and frame.name ~= "LightwellOptions" then
        local node, inWindow = frame, false
        while node ~= nil do
          inWindow = inWindow or node.name == "LightwellReportWindow" or node.name == "LightwellOptions"
          node = node.parent
        end
        if not inWindow then
          assert.is_false(frame.mouse, "a HUD frame takes the mouse: " .. tostring(frame.kind))
          assert.is_falsy(frame.wheel)
        end
      end
    end
  end

  it("no HUD frame takes the mouse, in either layout, with every glow and the text panel on", function()
    Harness.Holy(function(world)
      world.trees = { 31, 5, 15 }
      world.units.party1 = Harness.Unit("Tank")
      world.group = true
    end)
    Harness.Slash("/lw text on")
    Harness.Aura("party1", { name = "Light's Vigil", fromPlayer = true, left = 20 })
    aura("Infusion of Light", { left = 12 })
    refresh()
    Harness.Slash("/lw layout prot")
    Harness.Flush()
    assertNoMouse()
    assert.matches("Mouse: %d+ HUD frames checked, 0 take the mouse", reportText())
  end)

  it("hides an icon whose frame reads back as taking the mouse", function()
    Harness.Login()
    local judgement = widget("judgement")
    judgement.unsafe = true
    Harness.Fire("SPELL_UPDATE_COOLDOWN")
    Harness.Flush()
    assert.is_false(judgement.frame:IsShown())
    assert.matches("Judgement: hidden, a frame took the mouse", reportText(), 1, true)
  end)

  it("lives without a glow when the client refuses the spell-alert template", function()
    Harness.Holy(function(world)
      world.trees = { 31, 5, 15 }
      world.alertTemplate = false
    end)
    aura("Infusion of Light", { left = 12 })
    refresh()
    assert.is_nil(widget("holyLight").alert)
    assert.matches("Glow: the template was refused, so no glow", reportText(), 1, true)
  end)
end)

describe("review fixes (unit 2)", function()
  it("records no error for a feature that only draws icons", function()
    Harness.Login()
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    assert.is_nil(Harness.ns.Core.notes.buffs)
    assert.is_nil(reportText():find("attempt to call", 1, true))
  end)

  it("draws the 13 icons at the new default point for a v1 saved table", function()
    Harness.Reset()
    rawset(_G, "LightwellDB", { schema = 1, sound = false, hud = { x = 0, y = -160 }, features = { mana = false } })
    Harness.Load()
    Harness.Fire("PLAYER_LOGIN")
    Harness.Fire("PLAYER_ENTERING_WORLD", true, false)
    Harness.Flush()
    assert.are.same(LEVEL_13, shown())
    assert.are.same({ "CENTER", UIParent, "CENTER", 0, -100 }, { icons().root:GetPoint(1) })
    assert.are.same({ x = 0, y = -160 }, LightwellDB.hud, "the text panel keeps its v1 point")
    assert.is_false(LightwellDB.text)
  end)

  it("hides only the icon whose client call fails, and says why", function()
    Harness.Login()
    widget("judgement").icon.SetDesaturated = function()
      error("no such method")
    end
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    assert.is_nil(icons().shown.judgement)
    assert.is_true(icons().shown.hammer, "the other icons still draw")
    assert.matches("Judgement: hidden, a client call failed", reportText(), 1, true)
    assert.matches("Last paint error, retried on every paint: judgement", reportText(), 1, true)
    widget("judgement").icon.SetDesaturated = nil
    Harness.Advance(0.25)
    assert.is_true(icons().shown.judgement, "a paint error is retried and recovers")
  end)

  it("survives a client that refuses to build icons: no error escapes, the load line says 0", function()
    Harness.Login(function(world)
      world.failMask = true
    end)
    assert.are.same({ "Lightwell ready: 0 icons, prot layout. /lw report" }, Harness.Printed())
    assert.matches("Hidden for the session, its build failed: judgement", reportText(), 1, true)
    Harness.Advance(1)
    assert.are.same({}, shown())
  end)

  it("glows Oath of Light when it sits on someone other than the tank", function()
    Harness.Holy(function(world)
      world.trees = { 31, 5, 15 }
      world.units.party1 = Harness.Unit("Tank", { role = "TANK" })
      world.units.party2 = Harness.Unit("Rogue")
      world.group = true
    end)
    Harness.Aura("party2", { name = "Oath of Light", fromPlayer = true, left = 3030 })
    Harness.Fire("UNIT_AURA", "party2")
    Harness.Flush()
    assert.is_true(widget("oath").glowing)
    assert.is_false(widget("oath").missing, "plenty of time left")
  end)

  it("does not glow Oath of Light with no tank to put it on", function()
    Harness.Holy(function(world)
      world.trees = { 31, 5, 15 }
    end)
    assert.is_falsy(widget("oath").glowing)
  end)
end)

describe("the report's icon list", function()
  it("lists the layout, each shown icon with its spell ID, and why each other is hidden", function()
    Harness.Login()
    local text = reportText()
    assert.matches("Layout: Protection, by rule 3", text, 1, true)
    assert.matches("Judgement: shown, id 20271", text, 1, true)
    assert.matches("Holy Strike: shown, id 678", text, 1, true)
    assert.matches("Consecration: hidden, not learned", text, 1, true)
    assert.matches("Concentration Aura: hidden, not learned", text, 1, true)
    assert.matches("Fire Resistance Aura: hidden, not learned", text, 1, true)
  end)

  it("keeps the text panel off by default and brings it back with /lw text on", function()
    Harness.Login()
    assert.is_false(rawget(_G, "LightwellHud"):IsShown())
    Harness.Slash("/lw text on")
    Harness.Flush()
    assert.is_true(#Harness.HudLines() > 1)
    Harness.Slash("/lw text off")
    Harness.Advance(5)
    assert.are.same({}, Harness.HudLines())
  end)
end)
