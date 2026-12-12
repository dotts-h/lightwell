local Harness = require("spec.harness")

-- Horia's level-13 fight on 12 Dec 2026: Righteous Fury, Devotion Aura and Blessing of Might up, then combat.
-- Forever hides the player's auras from addons in a fight (harness world.foreverCombat): the buff column must
-- stay lit with its timers, no icon may grow the orange border, and a seal swap must still show.

local RANK_2 = { 10290, 19834, 20287, 20162 }

local function widget(key)
  return Harness.ns.Icons.Widget(key)
end

local function login(setup)
  Harness.Login(function(world)
    world.foreverCombat = true
    for _, id in ipairs(RANK_2) do
      world.known[id] = true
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

local function enterCombat()
  Harness.World().combat = true
  Harness.Fire("PLAYER_REGEN_DISABLED")
  Harness.Flush()
end

local function cast(spellID)
  Harness.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-guid", spellID)
  Harness.Flush()
end

local function buffsUp()
  put({ name = "Righteous Fury", spellId = 25780, left = 1800 })
  put({ name = "Devotion Aura", spellId = 10290 })
  put({ name = "Blessing of Might", spellId = 19834, left = 300 })
  put({ name = "Seal of Righteousness", spellId = 20287, left = 30 })
  auraEvent()
end

local BUFF_KEYS = { "righteousFury", "devotion", "might", "sealRighteousness" }

local function assertLit(key)
  local icon = widget(key)
  assert.is_true(icon.frame.shown, key .. " shows")
  assert.is_true(icon.lit, key .. " is lit")
  assert.is_false(icon.icon.desaturated, key .. " is not grey")
  assert.are.equal(1, icon.stateAlpha, key .. " is not dimmed")
  if Harness.World().combat then
    Harness.Advance(0.2)
    assert.are.equal(1, icon.frame.alpha, key .. " at full opacity in a fight")
  end
  assert.is_false(icon.missing, key .. " has no warn border")
  for _, piece in ipairs(icon.edges) do
    assert.is_false(piece.shown, key .. " shows no orange edge")
  end
  assert.is_number(icon.icon.texture, key .. " has its spell art")
  assert.is_nil(icon.icon.color, key .. " never falls back to a colour texture")
end

describe("buff icons in a fight, while Forever hides your auras", function()
  for _, hiddenSaysSecret in ipairs({ false, true }) do
    local label = hiddenSaysSecret and " (C_Secrets says auras are secret)" or " (no C_Secrets answer)"

    it("keeps Righteous Fury, Devotion Aura, Blessing of Might and the seal lit" .. label, function()
      login()
      buffsUp()
      for _, key in ipairs(BUFF_KEYS) do
        assertLit(key)
      end
      if hiddenSaysSecret then
        Harness.World().aurasSecret = true
        _G.C_Secrets = { ShouldAurasBeSecret = function() return Harness.World().combat end }
      end
      enterCombat()
      auraEvent(Harness.Secret({}))
      auraEvent()
      Harness.Advance(5)
      for _, key in ipairs(BUFF_KEYS) do
        assertLit(key)
      end
    end)
  end

  it("keeps the timers running from the last plain read", function()
    login()
    buffsUp()
    enterCombat()
    auraEvent(Harness.Secret({}))
    local now = Harness.World().time
    for _, key in ipairs({ "righteousFury", "might", "sealRighteousness" }) do
      local sweep = widget(key).cooldown.duration
      assert.is_table(sweep, key .. " keeps its sweep")
      assert.is_true(sweep.start + sweep.length > now, key .. " sweep still running")
    end
  end)

  it("reads no aura by index while the client says they are secret, so it raises nothing", function()
    login()
    buffsUp()
    _G.C_Secrets = { ShouldAurasBeSecret = function() return Harness.World().combat end }
    enterCombat()
    local before = Harness.World().indexReads or 0
    auraEvent(Harness.Secret({}))
    Harness.Advance(3)
    assert.are.equal(before, Harness.World().indexReads or 0)
  end)
end)

describe("a seal swap in a fight", function()
  it("follows the cast: the new seal's own icon lights with a fresh timer, the old one dims", function()
    login()
    buffsUp()
    enterCombat()
    Harness.Advance(10)
    assertLit("sealRighteousness")
    local castAt = Harness.World().time
    cast(20162)
    assertLit("sealCrusader")
    assert.is_false(widget("sealRighteousness").lit, "Seal of Righteousness dims")
    assert.are.equal("Seal of the Crusader", widget("sealCrusader").holder:GetAttribute("spell1"), "its button casts that seal")
    local sweep = widget("sealCrusader").cooldown.duration
    assert.is_true(math.abs(castAt - sweep.start) < 1e-6, "the timer restarts at the cast")
    assert.are.equal(30, sweep.length, "with the length the last plain seal read gave")
    assert.are.equal("sealCrusader", Harness.ns.Auras.Group("seal").key)
  end)

  it("follows a cast of a rank only the name can place", function()
    login()
    buffsUp()
    enterCombat()
    Harness.World().known[20305] = true
    _G.C_Spell.GetSpellInfo = function(spell)
      if spell == 20305 then
        return { name = "Seal of the Crusader", spellID = 20305, iconID = 20305 }
      end
      return { name = Harness.CATALOG[spell], spellID = spell, iconID = spell }
    end
    Harness.ns.Spells.byID[20305] = nil
    cast(20305)
    assert.are.equal("sealCrusader", Harness.ns.Auras.Group("seal").key)
  end)

  it("ignores another player's cast and casts that are not buffs", function()
    login()
    buffsUp()
    enterCombat()
    Harness.Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-guid", 20162)
    cast(20271)
    Harness.Flush()
    assert.are.equal("sealRighteousness", Harness.ns.Auras.Group("seal").key)
  end)
end)

describe("an aura swap in a fight", function()
  it("lights the aura you cast and lets the old one go", function()
    login(function(world)
      world.known[7294] = true
    end)
    buffsUp()
    enterCombat()
    cast(7294)
    auraEvent(Harness.Secret({}))
    assertLit("retribution")
    assert.are_not.equal(true, widget("devotion").lit)
  end)
end)

describe("every rank of the buffs Lightwell tracks", function()
  local RANKS = {
    devotion = { 465, 10290, 643, 10291, 1032, 10292, 10293 },
    retribution = { 7294, 10298, 10299, 10300, 10301 },
    might = { 19740, 19834, 19835, 19836, 19837, 19838, 25291 },
    wisdom = { 19742, 19850, 19852, 19853, 19854, 25290 },
    righteousFury = { 407627, 25780 },
    greaterMight = { 25782, 25916 },
    greaterWisdom = { 25894, 25918 },
  }
  for key, ids in pairs(RANKS) do
    it("lists every Wowhead Forever rank of " .. key, function()
      Harness.Reset()
      local ns = Harness.Load()
      local listed = {}
      for _, id in ipairs(ns.Families.byId[key].ranks) do
        listed[id] = true
      end
      for _, id in ipairs(ids) do
        assert.is_true(listed[id] == true, key .. " rank " .. id)
      end
    end)
  end
end)

describe("an error in the buff update", function()
  it("keeps the last state and puts the error in the report", function()
    login()
    buffsUp()
    enterCombat()
    local Read = Harness.ns.Read
    Read.Auras = function()
      error("aura scan exploded")
    end
    Read.Usable = function()
      error("usable read exploded")
    end
    auraEvent(Harness.Secret({}))
    Harness.Advance(1)
    for _, key in ipairs(BUFF_KEYS) do
      assertLit(key)
    end
    local text = Harness.ns.Report.Text()
    assert.matches("aura scan exploded", text, 1, true)
    assert.matches("usable read exploded", text, 1, true)
  end)

  it("never blanks an icon's art when the client gives no texture", function()
    login()
    buffsUp()
    enterCombat()
    _G.C_Spell.GetSpellTexture = function()
      return nil
    end
    cast(20162)
    assert.are.equal(21082, widget("sealCrusader").icon.texture, "the last art stays when the new one cannot be read")
    assertLit("devotion")
  end)
end)

-- Resolves a region's rectangle inside a size x size parent from its anchors: { left, right, top, bottom }
-- in parent units (top 0, bottom -size), or nil and why when an edge is set twice or a size is undefined.
local X = { LEFT = 0, RIGHT = 1, CENTER = 0.5 }
local Y = { TOP = 0, BOTTOM = -1, CENTER = -0.5 }
local function rect(region, size)
  local edges = {}
  local function set(edge, value)
    if edges[edge] ~= nil and edges[edge] ~= value then
      return false
    end
    edges[edge] = value
    return true
  end
  for _, point in ipairs(region.points) do
    local mine, relative = point[1], point[3] or point[1]
    local rx = X[relative:match("LEFT") or relative:match("RIGHT") or "CENTER"] * size + (point[4] or 0)
    local ry = Y[relative:match("TOP") or relative:match("BOTTOM") or "CENTER"] * size + (point[5] or 0)
    local h, v = mine:match("LEFT") or mine:match("RIGHT"), mine:match("TOP") or mine:match("BOTTOM")
    if (h and not set(h:lower(), rx)) or (v and not set(v:lower(), ry)) then
      return nil, "edge set twice by " .. mine
    end
  end
  if edges.left and not edges.right and region.width > 0 then
    edges.right = edges.left + region.width
  elseif edges.right and not edges.left and region.width > 0 then
    edges.left = edges.right - region.width
  end
  if edges.top and not edges.bottom and region.height > 0 then
    edges.bottom = edges.top - region.height
  elseif edges.bottom and not edges.top and region.height > 0 then
    edges.top = edges.bottom + region.height
  end
  for _, edge in ipairs({ "left", "right", "top", "bottom" }) do
    if edges[edge] == nil then
      return nil, "no " .. edge .. " edge"
    end
  end
  return edges
end

describe("the warn border (the orange square)", function()
  it("draws four thin strips along the icon's edges, never a filled square", function()
    login()
    local icon = widget("devotion")
    local size = Harness.ns.Icons.KIT.size
    local area = 0
    for index, piece in ipairs(icon.edges) do
      local box, why = rect(piece, size)
      assert.is_table(box, "edge " .. index .. ": " .. tostring(why))
      local w, h = box.right - box.left, box.top - box.bottom
      assert.is_true(w > 0 and h > 0, "edge " .. index .. " has an area")
      assert.is_true(math.min(w, h) <= 3, "edge " .. index .. " is a thin strip")
      assert.are.equal(size, math.max(w, h), "edge " .. index .. " runs the icon's full side")
      area = area + w * h
    end
    assert.is_true(area < size * size / 2, "the border covers well under half the icon")
  end)
end)

describe("the report after a fight", function()
  it("lists each buff icon's last read: spell, rank, found, duration, expiry, source, filter, combat", function()
    login()
    buffsUp()
    enterCombat()
    auraEvent(Harness.Secret({}))
    cast(20162)
    local text = Harness.ns.Report.Text()
    assert.matches("Buff read Aura: on, spell 10290 (Devotion Aura rank 2), via scan, kept through hidden reads", text, 1, true)
    assert.matches("Buff read Seal: on, spell 20162 (Seal of the Crusader rank 2), via cast", text, 1, true)
    assert.matches("filter HELPFUL|PLAYER", text, 1, true)
    assert.matches("in combat yes", text, 1, true)
    assert.matches("auras hidden", text, 1, true)
  end)
end)

describe("other aura reads in a fight", function()
  it("shows the Oath on the tank as unknown, never missing, while auras are hidden", function()
    Harness.Holy(function(world)
      world.foreverCombat = true
    end)
    Harness.Party({ { "party1", "Tankard", { role = "TANK" } } })
    Harness.Aura("party1", { name = "Oath of Light", fromPlayer = true, left = 3000 })
    auraEvent()
    assert.is_true(widget("oath").lit)
    enterCombat()
    auraEvent(Harness.Secret({}))
    assert.are.equal("unknown", widget("oath").lit)
    assert.is_nil(widget("oath").glowing and true or nil, "no 'tank lacks the Oath' glow")
  end)
end)

describe("buff expiry redraws", function()
  it("schedules one redraw per buff expiry however often the buffs are read", function()
    login()
    buffsUp()
    for _ = 1, 20 do
      auraEvent()
    end
    local furyEnds = Harness.World().auras.player[1].expirationTime
    local due = 0
    for _, timer in ipairs(Harness.World().timers) do
      if timer.every == nil and math.abs(timer.at - furyEnds - 0.2) < 1e-6 then
        due = due + 1
      end
    end
    assert.are.equal(1, due)
  end)
end)
