local Harness = require("spec.harness")

local OTHERS = { "WARRIOR", "PRIEST", "HUNTER", "ROGUE", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local function assertInert()
  assert.are.same({}, Harness.Printed(), "nothing printed")
  assert.is_nil(rawget(_G, "LightwellHud"), "no HUD")
  assert.is_nil(rawget(_G, "LightwellIcons"), "no icons")
  assert.is_nil(rawget(_G, "LightwellReportWindow"), "no report window")
  assert.is_nil(rawget(_G, "LightwellDB"), "no saved table")
  assert.is_nil(rawget(_G, "SLASH_LIGHTWELL1"), "no slash command")
  assert.is_nil(SlashCmdList.LIGHTWELL, "no slash handler")
  for _, frame in ipairs(Harness.Frames()) do
    assert.are.same({}, frame.events, "no event left registered")
    assert.is_false(frame.mouse, "no frame takes the mouse")
  end
  assert.are.equal(0, #Harness.World().timers, "no timer running")
end

describe("class gate", function()
  for _, class in ipairs(OTHERS) do
    it("builds nothing and prints nothing on a " .. class, function()
      Harness.Login(function(world)
        world.class = class
      end)
      assertInert()
      Harness.Fire("SPELLS_CHANGED")
      Harness.Fire("PLAYER_REGEN_DISABLED")
      Harness.Advance(5)
      assertInert()
    end)
  end

  it("builds nothing when the class is secret at login", function()
    Harness.Login(function(world)
      world.class = Harness.Secret("PALADIN")
    end)
    assertInert()
  end)

  it("waits for PLAYER_LOGIN with only that event registered", function()
    Harness.Reset()
    Harness.Load()
    local registered = {}
    for _, frame in ipairs(Harness.Frames()) do
      for event in pairs(frame.events) do
        registered[#registered + 1] = event
      end
    end
    assert.are.same({ "PLAYER_LOGIN" }, registered)
  end)

  it("prints exactly one line on a Paladin", function()
    Harness.Login()
    assert.are.same({ "Lightwell ready: 13 icons, Protection spec. /lw for settings" }, Harness.Printed())
    Harness.Slash("/lw tank Bob")
    Harness.Slash("/lw nonsense")
    Harness.Slash("/lw report")
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Advance(30)
    assert.are.equal(1, #Harness.Printed(), "slash replies and combat print nothing to chat")
  end)
end)
