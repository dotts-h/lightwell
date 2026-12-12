local Harness = require("spec.harness")

local function ns()
  return Harness.ns
end

local function snapshot()
  return ns().Core.Snapshot()
end

local function walk()
  return ns().Book.Read(ns().Spells.byName)
end

-- Logs in with a book of these IDs; the per-family check sees only world.known (the level-13 kit by default).
local function login(ids, setup, extra)
  Harness.Login(function(world)
    world.book = Harness.BookOf(ids, extra)
    if setup ~= nil then
      setup(world)
    end
  end)
end

describe("the spellbook walk", function()
  it("reads a book with every rank shown, skipping the lower ranks, and keeps the rank and its text", function()
    local items = {
      { name = "Holy Light", spellID = 635, subName = "Rank 1", lowRank = true },
      { name = "Holy Light", spellID = 639, subName = "Rank 2" },
      { name = "Redemption", spellID = 7328, subName = "Rank 1" },
    }
    Harness.Login(function(world)
      world.book = { { name = "General", items = {} }, { name = "Holy", items = items } }
    end)
    local book = walk()
    assert.are.equal("plain", book.status)
    assert.are.equal(1, book.probe.lowSkipped)
    assert.are.equal(639, book.found.holyLight.spellID)
    assert.are.equal(2, book.found.holyLight.rank)
    assert.are.equal("Rank 2", book.found.holyLight.rankText)
    assert.are.equal(639, snapshot().holyLight.id, "the walk's ID wins")
    assert.are.equal("both", snapshot().holyLight.via)
    assert.are.equal("book", snapshot().redemption.via, "only the walk found Redemption")
    assert.is_true(snapshot().redemption.known)
  end)

  it("keeps the highest rank by its place in the list when the client cannot say which ranks are low", function()
    Harness.Login(function(world)
      world.book = Harness.BookOf({ 639, 635, 647 })
      world.book.noLowRank = true
    end)
    assert.are.equal(647, walk().found.holyLight.spellID)
    assert.are.equal(3, walk().found.holyLight.rank)
  end)

  it("skips future spells, flyouts and passives, and counts each", function()
    login({ 635 }, nil, {
      { name = "Flash of Light", spellID = 19750, itemType = 2 },
      { name = "Blessings", actionID = 12, itemType = 4 },
      { name = "Illumination", spellID = 20210, isPassive = true },
    })
    local book = walk()
    assert.is_nil(book.found.flash)
    assert.are.same({ 1, 1, 1 }, { book.probe.futureSkipped, book.probe.flyoutSkipped, book.probe.passiveSkipped })
    assert.are.equal("Blessings", book.probe.flyouts[1].name)
  end)

  it("counts a secret item and reads the rest", function()
    login({ 635 }, nil, { Harness.Secret({}) })
    local book = walk()
    assert.are.equal("plain", book.status)
    assert.are.equal(1, book.probe.secretItems)
    assert.is_not_nil(book.found.holyLight)
  end)

  it("falls back to the rank IDs when the skill-line calls are missing or throw", function()
    for _, fail in ipairs({ "missing", "error" }) do
      Harness.Login(function(world)
        world.book = Harness.BookOf({ 7328 })
        world.book.fail = fail
      end)
      local book = walk()
      assert.are.equal("unreadable", book.status, fail)
      assert.are.equal("rank IDs", book.probe.via)
      assert.is_true(snapshot().holyLight.known, "the per-family check still runs")
      assert.is_false(snapshot().redemption.known, "only the walk could have seen it")
    end
  end)

  it("makes one icon for an unsorted spell with three ranks, at the end of Guard, and none for a mount", function()
    login({ 635 }, function(world)
      world.helpful = { [900003] = true }
    end, {
      { name = "Lay on Paws", spellID = 900001, subName = "Rank 1" },
      { name = "Lay on Paws", spellID = 900002, subName = "Rank 2" },
      { name = "Lay on Paws", spellID = 900003, subName = "Rank 3" },
      { name = "Summon Warhorse", spellID = 13819 },
    })
    local book = walk()
    assert.are.equal(1, #book.unsorted)
    assert.are.same({ "u900003", "guard", "help" }, { book.unsorted[1].key, book.unsorted[1].strip, book.unsorted[1].aim })
    assert.is_true(ns().Icons.shown.u900003)
    local guard = ns().Icons.view.members.guard
    assert.are.equal("u900003", guard[#guard], "after every listed Guard family")
    assert.is_nil(ns().Icons.shown.warhorse)
    assert.is_true(snapshot().warhorse.known)
  end)

  it("puts an unsorted spell that only harms at the end of Strike", function()
    login({ 635 }, function(world)
      world.harmful = { [900010] = true }
    end, { { name = "Smite Evil", spellID = 900010 } })
    local strike = ns().Icons.view.members.strike
    assert.are.equal("u900010", strike[#strike])
  end)

  it("matches an unlisted Holy Light ID by name for casts, and never lets it replace a listed rank", function()
    login({ 639 }, nil, { { name = "Holy Light", spellID = 1313348 } })
    local book = walk()
    assert.are.same({ id = "holyLight", spellID = 1313348 }, book.unlisted[1])
    assert.are.equal(639, book.found.holyLight.spellID)
    assert.are.equal("holyLight", ns().Spells.byID[1313348].key, "it joins the cast-match set")
  end)

  it("uses an unlisted ID for the icon only when no listed rank is in the book", function()
    login({}, function(world)
      world.known[635] = nil
    end, { { name = "Holy Light", spellID = 1313348 } })
    assert.are.equal(1313348, snapshot().holyLight.id)
    assert.is_true(snapshot().holyLight.known)
  end)

  it("tells which Exorcism set the book holds", function()
    login({ 879, 5614 })
    assert.are.equal("879-10314", walk().probe.exorcismSet)
    assert.are.equal(5614, snapshot().exorcism.id)
    login({ 415068 })
    assert.are.equal("415068-415073", walk().probe.exorcismSet)
    assert.are.equal(415068, snapshot().exorcism.id)
    login({ 635 })
    assert.are.equal("none", walk().probe.exorcismSet)
  end)

  it("takes the book's rank 2 when the name lookup still answers rank 1 just after login", function()
    login({ 639 }, function(world)
      world.known[639] = true
    end)
    _G.C_Spell.GetSpellInfo = function(spell)
      if spell == "Holy Light" then
        return { name = "Holy Light", spellID = 635, iconID = 635 }
      end
      local name = Harness.CATALOG[spell]
      return name and { name = name, spellID = spell, iconID = spell } or nil
    end
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.are.equal(639, snapshot().holyLight.id)
  end)

  it("keeps Blessing of Might known when it sits only inside the Blessings flyout", function()
    login({ 635 }, nil, { { name = "Blessings", actionID = 12, itemType = 4 } })
    assert.is_nil(walk().found.might)
    assert.is_true(snapshot().might.known, "the per-family check finds it")
    assert.is_true(ns().Icons.shown.might)
  end)

  it("finds a granted spell that reads not known through its spellbook slot, flyouts left out", function()
    Harness.Login(function(world)
      world.known[20217] = nil
      world.bookSlots = { [20217] = 41 }
    end)
    _G.C_Spell.GetSpellInfo = function(spell)
      if spell == "Blessing of Kings" then
        return { name = spell, spellID = 20217, iconID = 20217 }
      end
      local name = Harness.CATALOG[spell]
      return name and { name = name, spellID = spell, iconID = spell } or nil
    end
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.is_true(snapshot().kings.known)
  end)

  it("removes nothing on a walk of 0 items, and removes a family only when walk and check both say no", function()
    login({ 7328 })
    assert.is_true(snapshot().redemption.known)
    Harness.World().book[2].items = {}
    Harness.World().book[1].items = {}
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.are.equal("empty", walk().status)
    assert.is_true(snapshot().redemption.known, "a 0-item walk (spell data not loaded) removes nothing")
    Harness.World().book[2].items = { { name = "Holy Light", spellID = 635 } }
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.is_false(snapshot().redemption.known, "a plain walk and a plain check both say no")
  end)

  it("still reads the passive talents the features need", function()
    Harness.Holy(function(world)
      world.book = Harness.BookOf({ 10329 }, { { name = "Illumination", spellID = 20210, isPassive = true } })
    end)
    assert.is_true(snapshot().illumination.known)
    assert.is_true(snapshot().infusion.known)
  end)

  it("keeps every item when the low-rank call throws, and counts the errors (Fable R4B M1 W3)", function()
    login({ 635, 639 })
    _G.C_SpellBook.IsSpellBookItemLowRank = function()
      error("wrong signature")
    end
    local book = walk()
    assert.are.equal(639, book.found.holyLight.spellID)
    assert.are.equal(3, book.probe.lowErrors, "General's Attack and the two Holy Light ranks")
  end)

  it("keeps a book-only family through an unreadable walk, and a General-only book counts as not read (W2)", function()
    login({ 7328 })
    Harness.World().book.fail = "error"
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.is_true(snapshot().redemption.known, "one erroring item never drops Redemption")
    Harness.World().book.fail = nil
    Harness.World().book[2].items = {}
    assert.are.equal("empty", walk().status)
  end)

  it("keeps the HUD and the per-family check when the walk itself raises (W1)", function()
    login({ 635 })
    Harness.ns.Book.Read = function()
      error("secret field compared")
    end
    Harness.World().known[26573] = true
    Harness.Fire("SPELLS_CHANGED")
    Harness.Advance(0.3)
    assert.is_true(Harness.ns.Icons.shown.holyLight)
    assert.is_true(Harness.ns.Icons.shown.consecration, "the per-family check still ran")
    assert.matches("secret field compared", Harness.ns.Core.walks.error, 1, true)
  end)

  it("never replaces a talent's rank with its book position (W4)", function()
    Harness.Holy(function(world)
      world.talents = { { spellID = 20210, rank = 3, max = 5 } }
      world.book = Harness.BookOf({ 10329 }, { { name = "Illumination", spellID = 20210, subName = "Rank 1" } })
    end)
    assert.are.equal(3, snapshot().illumination.rank)
  end)
end)
