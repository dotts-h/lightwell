local Harness = require("spec.harness")

local SEALS = {
  { key = "sealRighteousness", name = "Seal of Righteousness", id = 20154 },
  { key = "sealCrusader", name = "Seal of the Crusader", id = 21082 },
  { key = "sealFury", name = "Seal of Fury", id = 1311649 },
  { key = "sealJustice", name = "Seal of Justice", id = 20164 },
  { key = "sealWisdom", name = "Seal of Wisdom", id = 20166 },
  { key = "sealLight", name = "Seal of Light", id = 20165 },
  { key = "sealCommand", name = "Seal of Command", id = 20375 },
}

local function current()
  return Harness.ns.Auras.Group("seal")
end

-- Each seal has its own icon (round 4): the icon of the seal that is up, else the first seal drawn.
local function seal()
  local key = current().key
  if current().state == "none" or key == nil then
    key = "sealRighteousness"
  end
  return Harness.ns.Icons.Widget(key)
end

local function widget(key)
  return Harness.ns.Icons.Widget(key)
end

-- Only the seal that is up is lit; every other seal icon is dimmed.
local function onlyLit(key)
  for _, entry in ipairs(SEALS) do
    if entry.key == key then
      assert.is_true(widget(entry.key).lit, entry.name .. " lit")
    else
      assert.is_false(widget(entry.key).lit, entry.name .. " dimmed")
    end
  end
end

-- Logs in knowing every seal's listed rank, so each one has a known spell behind it.
local function login(setup)
  Harness.Login(function(world)
    for _, entry in ipairs(SEALS) do
      world.known[entry.id] = true
    end
    if setup ~= nil then
      setup(world)
    end
  end)
end

local function put(fields)
  fields.fromPlayer = true
  return Harness.Aura("player", fields)
end

local function auraEvent(info)
  Harness.Fire("UNIT_AURA", "player", info)
  Harness.Flush()
end

local function combat()
  Harness.World().combat = true
  Harness.Fire("PLAYER_REGEN_DISABLED")
  Harness.Flush()
end

describe("the seal icon", function()
  for _, entry in ipairs(SEALS) do
    it("shows " .. entry.name .. " read by name", function()
      login()
      put({ name = entry.name, left = 30 })
      auraEvent()
      assert.are.equal("on", current().state)
      assert.are.equal(entry.key, current().key)
      assert.is_true(seal().lit)
      assert.is_false(seal().missing)
      assert.is_false(seal().icon.desaturated)
    end)
  end

  for _, entry in ipairs(SEALS) do
    it("shows " .. entry.name .. " by every rank's spell ID, with no readable name", function()
      login()
      for _, id in ipairs(Harness.ns.Families.byId[entry.key].ranks) do
        Harness.ClearAuras("player")
        put({ spellId = id, left = 30 })
        auraEvent()
        assert.are.equal(entry.key, current().key, entry.name .. " rank " .. id)
        onlyLit(entry.key)
      end
    end)
  end

  it("finds the seal when the client's lookup by name answers nil (the v1 bug)", function()
    login(function(world)
      world.byNameBlind = true
    end)
    put({ name = "Seal of Righteousness", spellId = 20287, left = 30 })
    auraEvent()
    assert.are.equal("on", current().state)
    assert.are.equal("scan", current().via)
    assert.is_true(seal().lit)
  end)

  it("lights the new seal's own icon when another seal replaces the first", function()
    login()
    local first = put({ name = "Seal of Righteousness", spellId = 20154, left = 30 })
    auraEvent()
    onlyLit("sealRighteousness")
    for index, aura in ipairs(Harness.World().auras.player) do
      if aura == first then
        table.remove(Harness.World().auras.player, index)
      end
    end
    put({ name = "Seal of the Crusader", spellId = 21082, left = 30 })
    auraEvent()
    onlyLit("sealCrusader")
    assert.are.equal("sealCrusader", current().key)
  end)

  it("sweeps the time left out of 30 seconds", function()
    login()
    local aura = put({ name = "Seal of Righteousness", spellId = 20154, left = 30, duration = 30 })
    auraEvent()
    assert.are.same({ start = aura.expirationTime - 30, length = 30 }, seal().cooldown.duration)
    local before = Harness.ns.Auras.Left("seal", Harness.World().time)
    Harness.Advance(10)
    assert.are.same({ start = aura.expirationTime - 30, length = 30 }, seal().cooldown.duration)
    assert.is_true(math.abs(before - 10 - Harness.ns.Auras.Left("seal", Harness.World().time)) < 1e-6, "counts down")
  end)

  it("shows a seal that never ends without a sweep, still lit", function()
    login()
    put({ name = "Seal of Justice", spellId = 20164 })
    auraEvent()
    assert.is_true(seal().lit)
  end)
end)

describe("the seal icon when the client hides auras", function()
  it("never says missing on a secret read, and keeps the seal it knew while its time runs", function()
    login()
    put({ name = "Seal of Righteousness", spellId = 20154, left = 30 })
    auraEvent()
    combat()
    Harness.World().auras.player = "secret"
    auraEvent()
    assert.are.equal("on", current().state)
    assert.is_true(current().kept)
    assert.is_true(seal().lit)
    assert.is_false(seal().missing)
  end)

  it("shows unknown, not missing, once the kept seal's time is over and reads stay secret", function()
    login()
    put({ name = "Seal of Righteousness", spellId = 20154, left = 30 })
    auraEvent()
    combat()
    Harness.World().auras.player = "secret"
    Harness.Advance(31)
    auraEvent()
    assert.are.equal("unknown", current().state)
    assert.is_false(seal().missing)
    for _, entry in ipairs(SEALS) do
      assert.are.equal("unknown", widget(entry.key).lit, entry.name .. " drawn lit, never dimmed on a hidden read")
    end
  end)

  it("treats a nil read while the client says auras are secret as unknown", function()
    login(function(world)
      world.aurasSecret = true
      world.byNameBlind = true
    end)
    combat()
    auraEvent()
    assert.are.equal("unknown", current().state)
    assert.is_false(seal().missing)
    assert.is_false(seal().icon.desaturated)
  end)

  it("treats an empty list in combat as unknown when the client does not say auras are open", function()
    login()
    combat()
    auraEvent()
    assert.are.equal("unknown", current().state)
    assert.is_false(seal().missing)
  end)

  it("takes a seal from UNIT_AURA's payload when the scan is secret", function()
    login(function(world)
      world.auras.player = "secret"
    end)
    combat()
    auraEvent({ addedAuras = { { name = "Seal of the Crusader", spellId = 21082, auraInstanceID = 77, expirationTime = 1030,
      duration = 30 } } })
    assert.are.equal("on", current().state)
    assert.are.equal("payload", current().via)
    assert.are.equal("sealCrusader", current().key)
    assert.is_true(seal().lit)
  end)

  it("takes the seal's removal from the payload as a real no-seal", function()
    login(function(world)
      world.auras.player = "secret"
    end)
    combat()
    auraEvent({ addedAuras = { { name = "Seal of the Crusader", spellId = 21082, auraInstanceID = 77, expirationTime = 1030,
      duration = 30 } } })
    auraEvent({ removedAuraInstanceIDs = { 77 } })
    assert.are.equal("none", current().state)
    Harness.Advance(0.5)
    assert.are.equal("none", current().state, "a later secret read does not undo a plain removal")
    assert.is_true(seal().missing)
  end)
end)

describe("a real no-seal", function()
  it("dims the seal icon out of combat, without the border", function()
    login()
    auraEvent()
    assert.are.equal("none", current().state)
    assert.is_false(seal().lit)
    assert.is_true(seal().icon.desaturated)
    assert.is_false(seal().missing)
  end)

  it("borders it in combat when the buff list reads plainly", function()
    login(function(world)
      world.aurasSecret = false
    end)
    put({ name = "Devotion Aura", spellId = 465 })
    combat()
    auraEvent()
    assert.are.equal("none", current().state)
    assert.is_true(seal().missing)
  end)

  it("does not believe a plain list without a seal in combat when the client says nothing (Fable R3)", function()
    login()
    put({ name = "Devotion Aura", spellId = 465 })
    combat()
    auraEvent()
    assert.are.equal("unknown", current().state)
    assert.is_false(seal().missing)
  end)
end)

describe("the seal in the text panel and the report", function()
  it("names the seal in the v1 line even when the lookup by name answers nil", function()
    Harness.WithText().Login(function(world)
      world.byNameBlind = true
    end)
    put({ name = "Seal of Righteousness", spellId = 20154, left = 30 })
    auraEvent()
    local found = false
    for _, line in ipairs(Harness.HudLines()) do
      found = found or line:find("Seal of Righteousness", 1, true) ~= nil
      assert.is_nil(line:find("No seal", 1, true), line)
    end
    assert.is_true(found)
  end)

  it("reports the seal state and how it was read", function()
    login()
    put({ name = "Seal of Righteousness", spellId = 20154, left = 30 })
    auraEvent()
    local text = Harness.ns.Report.Text()
    assert.matches("Buff read Seal: on, spell 20154 (Seal of Righteousness rank 1), via scan, found yes", text, 1, true)
  end)
end)

describe("seal review fixes (Fable)", function()
  local ADDED = { addedAuras = { { name = "Seal of the Crusader", spellId = 21082, auraInstanceID = 77, expirationTime = 1030,
    duration = 30 } } }

  it("drops a payload 'none' to unknown when a later payload hides an add", function()
    login(function(world)
      world.auras.player = "secret"
    end)
    combat()
    auraEvent(ADDED)
    auraEvent({ removedAuraInstanceIDs = { 77 } })
    assert.are.equal("none", current().state)
    auraEvent({ addedAuras = { Harness.Secret({}) } })
    assert.are.equal("unknown", current().state)
    assert.is_false(seal().missing)
  end)

  it("does not believe a list without a seal while the client says auras are secret", function()
    login(function(world)
      world.aurasSecret = true
    end)
    put({ name = "Devotion Aura", spellId = 465 })
    combat()
    auraEvent()
    assert.are.equal("unknown", current().state)
    assert.is_false(seal().missing)
  end)

  it("gives a payload seal with a secret expiry a fresh 30 s that survives the next redraw", function()
    login(function(world)
      world.auras.player = "secret"
    end)
    combat()
    auraEvent({ addedAuras = { { name = "Seal of Righteousness", spellId = 20154, auraInstanceID = 78,
      expirationTime = Harness.Secret(0) } } })
    Harness.Advance(1)
    assert.are.equal("on", current().state)
    assert.is_true(seal().lit)
    assert.are.equal(30, seal().cooldown.duration.length)
  end)

  it("lets a kept seal go when its own timer ends, without another aura event", function()
    login()
    put({ name = "Seal of Righteousness", spellId = 20154, left = 30 })
    auraEvent()
    combat()
    Harness.World().auras.player = "secret"
    auraEvent()
    assert.is_true(current().kept)
    Harness.Advance(31)
    assert.are.equal("unknown", current().state)
    assert.is_false(seal().missing)
  end)

  it("keeps the seal a lookup by name found even when its fields are secret", function()
    login()
    put({ name = "Seal of Righteousness", spellId = 20154, left = 30, secretFields = true })
    auraEvent()
    assert.are.equal("on", current().state)
    assert.are.equal("name", current().via)
    assert.are.equal("sealRighteousness", current().key)
  end)

  it("restarts the 30 s when the held seal is re-cast (an update, not an add)", function()
    login(function(world)
      world.auras.player = "secret"
    end)
    combat()
    auraEvent(ADDED)
    Harness.Advance(20)
    auraEvent({ updatedAuraInstanceIDs = { 77 } })
    assert.are.equal("on", current().state)
    assert.is_true(math.abs(Harness.ns.Auras.Left("seal", Harness.World().time) - 30) < 0.2)
  end)
end)

