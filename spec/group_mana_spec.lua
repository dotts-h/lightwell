local Harness = require("spec.harness").WithText()

local function party()
  Harness.Party({ { "party1", "Tankard", { role = "TANK" } }, { "party2", "Bob" } })
end

local function redraw()
  Harness.Fire("UNIT_AURA", "player")
  Harness.Flush()
end

local function blessEveryone()
  for _, token in ipairs({ "player", "party1", "party2" }) do
    Harness.Aura(token, { name = "Blessing of Kings", left = 3000 })
  end
  Harness.Aura("player", { name = "Devotion Aura", fromPlayer = true })
end

describe("Cleanse helper", function()
  it("lists who carries a debuff you can dispel, with its type", function()
    Harness.Holy(party)
    Harness.Aura("party2", { name = "Frost Nova", harmful = true, dispellable = true, dispelName = "Magic", left = 8 })
    redraw()
    assert.is_not_nil(Harness.HudRow("Cleanse: Bob (Magic)"))
  end)

  it("says Purify before Cleanse is learned", function()
    Harness.Login(party)
    Harness.Aura("party1", { name = "Poison", harmful = true, dispellable = true, dispelName = "Poison", left = 8 })
    redraw()
    assert.is_not_nil(Harness.HudRow("Purify: Tankard (Poison)"))
  end)

  it("ignores debuffs you cannot dispel, the dead and the offline", function()
    Harness.Holy(function()
      Harness.Party({ { "party1", "Tankard", { dead = true } }, { "party2", "Bob", { connected = false } }, { "party3", "Cid" } })
    end)
    Harness.Aura("party1", { name = "Curse", harmful = true, dispellable = true, left = 8 })
    Harness.Aura("party2", { name = "Curse", harmful = true, dispellable = true, left = 8 })
    Harness.Aura("party3", { name = "Curse", harmful = true, dispellable = false, left = 8 })
    redraw()
    assert.is_nil(Harness.HudRow("Cleanse:"))
  end)

  it("skips a member whose debuffs are secret and counts it in the report", function()
    Harness.Holy(party)
    Harness.World().auras.party2 = "secret"
    redraw()
    assert.is_nil(Harness.HudRow("Cleanse:"))
    Harness.Slash("/lw report")
    assert.truthy(LightwellReportWindow.edit:GetText():find("debuffs were secret: 1", 1, true))
  end)
end)

describe("Blessings and aura", function()
  it("lists group members with no long Blessing, out of combat", function()
    Harness.Holy(party)
    Harness.Aura("player", { name = "Blessing of Wisdom", left = 3000 })
    Harness.Aura("party1", { name = "Greater Blessing of Kings", left = 3000 })
    Harness.Aura("player", { name = "Devotion Aura", fromPlayer = true })
    redraw()
    assert.is_not_nil(Harness.HudRow("Blessing missing: Bob"))
    assert.is_nil(Harness.HudRow("No aura"))
  end)

  it("lists Blessings under five minutes as low", function()
    Harness.Holy(party)
    blessEveryone()
    Harness.Aura("party2", { name = "Blessing of Might", left = 200 })
    Harness.ClearAuras("party2")
    Harness.Aura("party2", { name = "Blessing of Might", left = 200 })
    redraw()
    assert.is_not_nil(Harness.HudRow("Blessing low: Bob 3:19"))
  end)

  it("hides in combat", function()
    Harness.Holy(party)
    redraw()
    assert.is_not_nil(Harness.HudRow("Blessing missing"))
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Flush()
    assert.is_nil(Harness.HudRow("Blessing missing"))
  end)

  it("checks only you when HealKit's Quick Buff covers the group", function()
    Harness.Holy(function(world)
      party()
      world.addons.HealKit = true
      world.healKitDB = { buffsOff = {}, blessings = { WARRIOR = "none" } }
    end)
    redraw()
    assert.are.equal("Blessing missing: you", Harness.HudRow("Blessing missing").text.text)
  end)

  it("checks the group when every HealKit Blessing slot is none", function()
    local slots = {}
    for _, slot in ipairs({ "PLAYER", "TANK", "HEALER", "WARRIOR", "ROGUE", "HUNTER", "PRIEST", "MAGE", "WARLOCK",
      "DRUID", "SHAMAN", "PALADIN" }) do
      slots[slot] = "none"
    end
    Harness.Holy(function(world)
      party()
      world.addons.HealKit = true
      world.healKitDB = { buffsOff = {}, blessings = slots }
    end)
    redraw()
    assert.is_not_nil(Harness.HudRow("Blessing missing: you, Tankard, Bob"))
  end)

  it("treats unrecognised HealKit data as covering, and says so in the report", function()
    Harness.Holy(function(world)
      party()
      world.addons.HealKit = true
      world.healKitDB = { buffsOff = "corrupt" }
    end)
    redraw()
    assert.is_not_nil(Harness.HudRow("Blessing missing: you"))
    Harness.Slash("/lw report")
    assert.truthy(LightwellReportWindow.edit:GetText():find("HealKit data not recognised", 1, true))
  end)

  it("warns when you run no aura", function()
    Harness.Holy(party)
    redraw()
    assert.is_not_nil(Harness.HudRow("No aura"))
  end)

  it("never calls a secret read missing", function()
    Harness.Holy(party)
    Harness.World().auras.party1 = "secret"
    Harness.World().auras.party2 = "secret"
    Harness.Aura("player", { name = "Blessing of Kings", left = 3000 })
    redraw()
    assert.is_nil(Harness.HudRow("Blessing missing"))
  end)
end)

describe("mana forecast", function()
  local function fight(world)
    world.power, world.maxPower = 4000, 4000
  end

  it("measures the burn and the time to OOM in combat", function()
    Harness.Holy(fight)
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Flush()
    for _ = 1, 20 do
      Harness.World().power = Harness.World().power - 20
      Harness.Advance(1)
    end
    local row = Harness.HudRow("Mana ")
    assert.truthy(row.text.text:match("^Mana 90%% %-20/s OOM 3:0%d %(measured%)$"), row.text.text)
    assert.are.same({ 1, 0.3, 0.2 }, row.text.color, "will not last 8 minutes")
  end)

  it("leaves potion and rune jumps out of the burn", function()
    Harness.Holy(function(world)
      world.power, world.maxPower = 2000, 4000
    end)
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Flush()
    for second = 1, 20 do
      local world = Harness.World()
      world.power = world.power - 10 + (second == 10 and 1500 or 0)
      Harness.Advance(1)
    end
    local rate = tonumber(Harness.HudRow("Mana ").text.text:match("%-(%d+)/s"))
    assert.is_true(rate >= 9 and rate <= 10, "the 1500 potion is not read as negative burn: " .. tostring(rate))
  end)

  it("models the burn from your casts when mana is secret", function()
    Harness.Holy(function(world)
      world.power = Harness.Secret(0)
      world.costs[10329] = 600
      world.regen = { 2, 1 }
      world.crit = 0
    end)
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Flush()
    for _ = 1, 3 do
      Harness.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 10329)
      Harness.Advance(2)
    end
    local text = Harness.HudRow("Mana ").text.text
    assert.are.equal("Mana ? -179/s (modelled)", text, "1800 mana over the 10 s floor, less 1/s regen")
  end)

  it("shows potion and rune timers for what you carry", function()
    Harness.Holy(function(world)
      fight(world)
      world.items[13444] = { count = 3, cooldown = { world.time - 48, 120 } }
      world.items[12662] = { count = 1 }
    end)
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Flush()
    assert.is_not_nil(Harness.HudRow("Potion 1:11 · Rune ready"))
  end)

  it("is gone out of combat", function()
    Harness.Holy(fight)
    assert.is_nil(Harness.HudRow("Mana "))
  end)

  it("reports the Illumination refund and where its % came from", function()
    Harness.Holy(function(world)
      world.talents = { { spellID = 20210, rank = 5, max = 5 } }
      world.costs[10329] = 600
      world.tooltips[20210] = { "After getting a critical effect from your heals, you have a 100% chance to refund 0% of the spell's base cost." }
    end)
    Harness.Slash("/lw report")
    local text = LightwellReportWindow.edit:GetText()
    assert.truthy(text:find("Illumination 5/5: refunds 50% of a heal's base cost on a crit (setting, /lw set illum; default 50% from Thrall's notes)", 1, true))
    assert.truthy(text:find("Holy Light: about 300 mana back per refunding crit.", 1, true))
  end)
end)

describe("consumable reminders", function()
  local function raid(world)
    world.instance = "raid"
    world.items[13511] = { count = 2, spell = "Distilled Wisdom" }
    world.items[20748] = { count = 1 }
    world.items[13444] = { count = 5 }
  end

  it("names what you carry but have not used, in an instance and out of combat", function()
    Harness.Holy(raid)
    assert.is_not_nil(Harness.HudRow("Missing: Flask, Mana Oil"))
    assert.is_not_nil(Harness.HudRow("Potion ready"))
  end)

  it("drops a reminder once its buff or oil is on", function()
    Harness.Holy(function(world)
      raid(world)
      world.mainHandEnchant = true
    end)
    Harness.Aura("player", { name = "Distilled Wisdom", left = 7000 })
    redraw()
    assert.is_nil(Harness.HudRow("Missing:"))
  end)

  it("never nags for an item you do not carry", function()
    Harness.Holy(function(world)
      world.instance = "party"
    end)
    assert.is_nil(Harness.HudRow("Missing:"))
  end)

  it("stays quiet outside instances and in combat", function()
    Harness.Holy(function(world)
      raid(world)
      world.instance = nil
    end)
    assert.is_nil(Harness.HudRow("Missing:"))
    Harness.World().instance = "raid"
    Harness.Fire("PLAYER_REGEN_DISABLED")
    Harness.Flush()
    assert.is_nil(Harness.HudRow("Missing:"))
  end)
end)

describe("options", function()
  it("turns a feature off and the report says why", function()
    Harness.Holy(party)
    redraw()
    assert.is_not_nil(Harness.HudRow("Oath missing"))
    Harness.Slash("/lw options")
    for _, control in ipairs(Harness.ns.Panel.controls) do
      if control.label ~= nil and control.label.text == "Oath of Light" then
        control:SetChecked(false)
        control.scripts.OnClick(control)
      end
    end
    assert.is_nil(Harness.HudRow("Oath missing"))
    assert.is_false(LightwellDB.shared.features.oath)
    Harness.Slash("/lw report")
    assert.truthy(LightwellReportWindow.edit:GetText():find("Oath of Light: off: off in options", 1, true))
  end)

  it("steps a number setting within its range", function()
    Harness.Holy()
    Harness.Slash("/lw options")
    Harness.ns.Panel.Show("display")
    local stepper
    for _, control in ipairs(Harness.ns.Panel.controls) do
      if control.label ~= nil and control.label.text == "Illumination refund if unreadable: 50%" then
        stepper = control
      end
    end
    for _ = 1, 15 do
      stepper.plus.scripts.OnMouseUp(stepper.plus, "LeftButton")
    end
    assert.are.equal(100, LightwellDB.shared.illuminationRefundPct)
  end)

  it("keeps settings per character across a reload", function()
    Harness.Holy()
    Harness.Slash("/lw tank Tankard")
    Harness.Slash("/lw set fight 10")
    local saved = LightwellDB
    Harness.Reset()
    rawset(_G, "LightwellDB", saved)
    Harness.Load()
    Harness.Fire("PLAYER_LOGIN")
    assert.are.equal("Tankard", Harness.ns.Core.Db().tankName)
    assert.are.equal(10, Harness.ns.Core.Profile().fightMinutes)
  end)
end)
