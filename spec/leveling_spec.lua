local Harness = require("spec.harness").WithText()

local function activeKeys()
  local ns = Harness.ns
  local keys = {}
  for _, state in ipairs(ns.Features.Gate(ns.Core.Snapshot(), ns.Core.Profile())) do
    if state.active then
      keys[#keys + 1] = state.feature.key
    end
  end
  table.sort(keys)
  return keys
end

local function reasons()
  local ns = Harness.ns
  local out = {}
  for _, state in ipairs(ns.Features.Gate(ns.Core.Snapshot(), ns.Core.Profile())) do
    out[state.feature.key] = state.reason
  end
  return out
end

local function hudMentions(word)
  for _, line in ipairs(Harness.HudLines()) do
    if line:find(word, 1, true) then
      return true
    end
  end
  return false
end

describe("a level-13 Protection Paladin", function()
  before_each(function()
    Harness.Login()
  end)

  it("runs only the features his spells allow", function()
    assert.are.same({ "blessings", "buffs", "cleanse", "consumables", "cooldowns", "forbearance", "judgement", "mana", "seal" }, activeKeys())
    local why = reasons()
    assert.are.equal("needs Oath of Light (not learned)", why.oath)
    assert.are.equal("needs Light's Vigil (not learned)", why.vigil)
    assert.are.equal("needs Holy Shock (not learned)", why.shock)
    assert.are.equal("needs Infusion of Light (not learned)", why.infusion)
  end)

  it("shows no row for a spell he has not learned", function()
    for _, word in ipairs({ "Oath", "Vigil", "Holy Shock", "Infusion", "Divine Favor" }) do
      assert.is_false(hudMentions(word), word)
    end
    assert.is_true(hudMentions("Lay on Hands ready"))
    assert.is_true(hudMentions("Judgement ready"))
  end)

  it("brings a feature up when the spell is learned, without a reload", function()
    Harness.World().known[1311606] = true
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.is_true(hudMentions("Holy Shock ready"))
    Harness.World().known[20216] = true
    Harness.Fire("LEARNED_SPELL_IN_SKILL_LINE")
    Harness.Advance(0.3)
    assert.is_true(hudMentions("Divine Favor ready"))
  end)

  it("never reads his level", function()
    for _, file in ipairs({ "Core", "Spells", "Features", "Read" }) do
      local source = assert(io.open("Lightwell/" .. file .. ".lua")):read("*a")
      assert.is_nil(source:find("UnitLevel", 1, true), file)
    end
  end)

  it("keeps a known spell known when a later answer is secret", function()
    Harness.World().knownSecret = true
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.is_true(hudMentions("Lay on Hands"))
  end)

  it("lists the event the client lacks in the report and keeps going", function()
    Harness.Slash("/lw report")
    local text = LightwellReportWindow.edit:GetText()
    assert.truthy(text:find("Events this client does not have: LEARNED_SPELL_IN_TAB", 1, true))
  end)
end)
