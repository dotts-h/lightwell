local Harness = require("spec.harness").WithText()

local SHOCK = 1311606

local function party()
  Harness.Party({ { "party1", "Tankard", { role = "TANK" } }, { "party2", "Bob" } })
end

local function redraw()
  Harness.Fire("SPELL_UPDATE_COOLDOWN")
  Harness.Flush()
end

local function cast(target, spellID)
  Harness.Fire("UNIT_SPELLCAST_SENT", "player", target, "guid", spellID or SHOCK)
  Harness.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", spellID or SHOCK)
  Harness.Flush()
end

describe("Holy Shock", function()
  it("shows ready and the seconds left from the client's cooldown", function()
    Harness.Holy(party)
    assert.is_not_nil(Harness.HudRow("Holy Shock ready"))
    Harness.World().cooldowns[SHOCK] = { startTime = Harness.World().time, duration = 6, isOnGCD = false }
    redraw()
    assert.is_not_nil(Harness.HudRow("Holy Shock 6s"))
  end)

  it("reads the GCD as ready", function()
    Harness.Holy(party)
    Harness.World().cooldowns[SHOCK] = { startTime = Harness.World().time, duration = 1.5, isOnGCD = true }
    redraw()
    assert.is_not_nil(Harness.HudRow("Holy Shock ready"))
  end)

  it("names the Vigil holder its next Shock is free on", function()
    Harness.Holy(party)
    Harness.Aura("party1", { name = "Light's Vigil", fromPlayer = true, left = 20 })
    redraw()
    assert.is_not_nil(Harness.HudRow("Holy Shock ready · free on Tankard"))
  end)

  describe("when the client's cooldown is secret", function()
    local function secretShock(world)
      party()
      world.cooldowns[SHOCK] = "secret"
      world.baseCooldowns[SHOCK] = 10000
    end

    it("times a normal Shock from the base cooldown", function()
      Harness.Holy(secretShock)
      cast("Bob")
      assert.is_not_nil(Harness.HudRow("Holy Shock 10s"))
      Harness.Advance(11)
      assert.is_not_nil(Harness.HudRow("Holy Shock ready"))
    end)

    it("starts no cooldown for the Shock that consumes Light's Vigil", function()
      Harness.Holy(secretShock)
      Harness.Aura("party1", { name = "Light's Vigil", fromPlayer = true, left = 20 })
      cast("Tankard")
      Harness.ClearAuras("party1")
      Harness.Fire("UNIT_AURA", "party1")
      Harness.Flush()
      assert.is_nil(Harness.HudRow("Holy Shock 10s"))
      local row = Harness.HudRow("Holy Shock · Vigil Shock: no cooldown")
      assert.is_not_nil(row.sweep.duration, "the game's sweep, not a guessed timer")
    end)

    it("shows ? when the Vigil holder could not be read at send time", function()
      Harness.Holy(secretShock)
      Harness.World().auras.party1 = "secret"
      cast("Tankard")
      assert.is_not_nil(Harness.HudRow("Holy Shock ?"))
    end)

    it("ignores other spells", function()
      Harness.Holy(secretShock)
      cast("Bob", 19943)
      assert.is_nil(Harness.HudRow("Holy Shock 10s"))
    end)
  end)
end)

describe("Infusion of Light", function()
  it("shows the proc from its buff, with the time left", function()
    Harness.Holy()
    Harness.Aura("player", { name = "Infusion of Light", left = 12 })
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    assert.is_not_nil(Harness.HudRow("Infusion: next Holy Light is faster 12s"))
  end)

  it("shows nothing without the buff, and the report names the buff as the source", function()
    Harness.Holy()
    assert.is_nil(Harness.HudRow("Infusion"))
    Harness.Slash("/lw report")
    assert.truthy(LightwellReportWindow.edit:GetText():find("detected by its buff on you (Forever gives addons no combat log", 1, true))
  end)
end)

describe("Divine Favor and Lay on Hands", function()
  it("shows the time left on a cooldown", function()
    Harness.Holy()
    Harness.World().cooldowns[20216] = { startTime = Harness.World().time, duration = 72, isOnGCD = false }
    redraw()
    assert.is_not_nil(Harness.HudRow("Divine Favor 1:11"))
  end)

  it("marks Lay on Hands blocked while you carry Forbearance", function()
    Harness.Holy()
    Harness.Aura("player", { name = "Forbearance", harmful = true, left = 43 })
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    assert.is_not_nil(Harness.HudRow("Lay on Hands: Forbearance 43s"))
  end)

  it("draws the game's sweep when the cooldown is secret", function()
    Harness.Holy(function(world)
      world.cooldowns[20216] = "secret"
    end)
    local row = Harness.HudRow("Divine Favor")
    assert.are.equal("Divine Favor", row.text.text)
    assert.is_not_nil(row.sweep.duration)
  end)
end)

describe("Forbearance warning", function()
  it("warns on a friendly target with Forbearance, naming only spells that can go on others", function()
    Harness.Holy(function(world)
      world.units.target = Harness.Unit("Bob")
    end)
    Harness.Aura("target", { name = "Forbearance", harmful = true, left = 40 })
    Harness.Fire("PLAYER_TARGET_CHANGED")
    Harness.Flush()
    assert.is_not_nil(Harness.HudRow("Forbearance on Bob 40s: no Blessing of Protection, Lay on Hands"))
  end)

  it("includes your own shields when it is on you", function()
    Harness.Holy()
    Harness.Aura("player", { name = "Forbearance", harmful = true, left = 30 })
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    assert.is_not_nil(Harness.HudRow("Forbearance on you 30s: no Blessing of Protection, Divine Shield, Divine Protection, Lay on Hands"))
  end)

  it("ignores a hostile target", function()
    Harness.Holy(function(world)
      world.units.target = Harness.Unit("Defias", { friendly = false })
    end)
    Harness.Aura("target", { name = "Forbearance", harmful = true, left = 40 })
    Harness.Fire("PLAYER_TARGET_CHANGED")
    Harness.Flush()
    assert.is_nil(Harness.HudRow("Forbearance on"))
  end)
end)

describe("seal and Judgement", function()
  it("shows the seal, Judgement's cooldown and your Judgement on a hostile target", function()
    Harness.Holy(function(world)
      world.units.target = Harness.Unit("Defias", { friendly = false })
      world.cooldowns[20271] = { startTime = world.time, duration = 8, isOnGCD = false }
    end)
    Harness.Aura("player", { name = "Seal of Wisdom", left = 25 })
    Harness.Aura("target", { name = "Judgement of Wisdom", harmful = true, fromPlayer = true, left = 12 })
    Harness.Fire("UNIT_AURA", "player")
    Harness.Flush()
    assert.is_not_nil(Harness.HudRow("Seal of Wisdom 25s · Judgement 8s · JoW 12s"))
  end)

  it("reads Sanctified Judgement's rank and scales the labelled default", function()
    Harness.Holy(function(world)
      world.talents = { { spellID = 1311074, rank = 2, max = 3 } }
    end)
    assert.is_not_nil(Harness.HudRow("SJ 40%"))
    Harness.Slash("/lw report")
    local expected = "returns 40% of the seal's cost (setting 60% at max rank, /lw set sanctified (default 60% at max rank from the brief), scaled by rank 2/3)"
    assert.truthy(LightwellReportWindow.edit:GetText():find(expected, 1, true))
  end)

  it("prefers a readable tooltip and ignores a 0 % placeholder", function()
    Harness.Holy(function(world)
      world.tooltips[1311074] = { "Your Judgements return 0% of the seal's mana cost." }
    end)
    assert.is_not_nil(Harness.HudRow("SJ 60%"))
    Harness.World().tooltips[1311074] = { "Your Judgements return 30% of the seal's mana cost." }
    Harness.Fire("SPELL_UPDATE_COOLDOWN")
    Harness.Flush()
    assert.is_not_nil(Harness.HudRow("SJ 30%"))
  end)

  it("warns about no seal only in combat", function()
    Harness.Holy()
    assert.are.same({ 0.75, 0.75, 0.75 }, Harness.HudRow("No seal").text.color)
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Flush()
    assert.are.same({ 1, 0.3, 0.2 }, Harness.HudRow("No seal").text.color)
  end)
end)
