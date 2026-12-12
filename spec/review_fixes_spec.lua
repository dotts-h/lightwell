local Harness = require("spec.harness").WithText()

local function party(extra)
  Harness.Party({ { "party1", "Tankard", extra or { role = "TANK" } }, { "party2", "Bob" } })
end

local function redraw()
  Harness.Fire("UNIT_AURA", "player")
  Harness.Flush()
end

describe("review fixes", function()
  it("shows ? instead of a missing Oath when the tank is out of sight", function()
    Harness.Holy(function()
      party({ role = "TANK", visible = false })
    end)
    redraw()
    assert.is_not_nil(Harness.HudRow("Oath: ?"))
    assert.is_nil(Harness.HudRow("Oath missing"))
  end)

  it("still warns about the tank when someone else is out of sight", function()
    Harness.Holy(function()
      Harness.Party({ { "party1", "Tankard", { role = "TANK" } }, { "party2", "Bob", { visible = false } } })
    end)
    redraw()
    assert.is_not_nil(Harness.HudRow("Oath missing on Tankard"))
  end)

  it("leaves out-of-sight members off the Blessing list", function()
    Harness.Holy(function()
      party({ visible = false })
    end)
    Harness.Aura("player", { name = "Blessing of Kings", left = 3000 })
    redraw()
    assert.are.equal("Blessing missing: Bob", Harness.HudRow("Blessing missing").text.text)
  end)

  it("signs the mana rate when regen beats spending", function()
    Harness.Holy(function(world)
      world.power, world.maxPower = 2000, 4000
    end)
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Flush()
    for _ = 1, 15 do
      Harness.World().power = Harness.World().power + 12
      Harness.Advance(1)
    end
    local text = Harness.HudRow("Mana ").text.text
    assert.truthy(text:find("+12/s not burning", 1, true), text)
  end)

  it("matches /lw tank case-insensitively and keeps the real name", function()
    Harness.Holy(function()
      party({})
    end)
    Harness.Slash("/lw tank tankard")
    assert.are.equal("Tankard", LightwellDB.tankName)
    redraw()
    assert.is_not_nil(Harness.HudRow("Oath missing on Tankard"))
  end)

  it("says when the named tank is not in the group", function()
    Harness.Holy()
    Harness.Slash("/lw tank Nobody")
    assert.is_not_nil(Harness.HudRow("Tank: Nobody (not in your group now)"))
  end)

  it("clamps /lw set to the options range", function()
    Harness.Holy()
    Harness.Slash("/lw set illum 500")
    Harness.Slash("/lw set fight 0")
    assert.are.equal(100, LightwellDB.shared.illuminationRefundPct)
    assert.are.equal(1, LightwellDB.shared.fightMinutes)
  end)

  it("does not count another Paladin's aura as yours", function()
    Harness.Holy()
    Harness.Aura("player", { name = "Devotion Aura", fromPlayer = false })
    redraw()
    assert.is_not_nil(Harness.HudRow("No aura"))
    Harness.ClearAuras("player")
    Harness.Aura("player", { name = "Devotion Aura", fromPlayer = true })
    redraw()
    assert.is_nil(Harness.HudRow("No aura"))
  end)
end)
