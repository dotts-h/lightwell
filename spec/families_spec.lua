local Harness = require("spec.harness")

local function families()
  Harness.Reset()
  return Harness.Load().Families
end

-- tools/ranks.txt: name (with #2 for a second set) -> list of IDs.
local function generated()
  local lists = {}
  for line in io.lines("tools/ranks.txt") do
    local label, ids = line:gsub("\r$", ""):match("^([^|]+)|(.*)$")
    local list = {}
    for id in ids:gmatch("%d+") do
      list[#list + 1] = tonumber(id)
    end
    lists[label] = list
  end
  return lists
end

describe("the family table", function()
  it("gives every family an allowed group, and every utility a strip", function()
    local allowed = { auras = true, buffs = true, heals = true, utilities = true, none = true }
    for _, row in ipairs(families().LIST) do
      assert.is_true(allowed[row.group], row.id)
      if row.group == "utilities" then
        assert.is_true(row.strip == "strike" or row.strip == "guard", row.id)
      end
    end
  end)

  it("keeps order unique inside a group or strip, except replaces, variant and none rows", function()
    local seen = {}
    for _, row in ipairs(families().LIST) do
      if row.group ~= "none" and row.replaces == nil and row.variantOf == nil then
        local bucket = row.group .. "/" .. tostring(row.strip)
        seen[bucket] = seen[bucket] or {}
        assert.is_nil(seen[bucket][row.order], row.id .. " shares order " .. tostring(row.order))
        seen[bucket][row.order] = row.id
      end
    end
  end)

  it("lists no rank ID twice and names a real family in every replaces and variantOf", function()
    local F = families()
    local ids = {}
    for _, row in ipairs(F.LIST) do
      for _, list in pairs(F.Sets(row)) do
        for _, id in ipairs(list) do
          assert.is_nil(ids[id], "rank ID " .. id .. " twice")
          ids[id] = true
        end
      end
      assert.is_true(row.replaces == nil or F.byId[row.replaces] ~= nil, row.id)
      assert.is_true(row.variantOf == nil or F.byId[row.variantOf] ~= nil, row.id)
    end
  end)

  it("matches every rank list with the generator's output (tools/ranks.py)", function()
    local lists = generated()
    for _, row in ipairs(families().LIST) do
      if not row.passive then
        assert.are.same(lists[row.name], row.ranks, row.name)
        if row.sets ~= nil then
          assert.are.same(lists[row.name .. "#2"], row.sets[2], row.name .. " set 2")
        end
        if row.extra ~= nil then
          assert.are.same(lists[row.name .. "#2"], row.extra, row.name .. " extra")
        end
      end
    end
  end)

  it("names no level anywhere and drops the spells Forever does not have", function()
    local F = families()
    for _, row in ipairs(F.LIST) do
      assert.is_nil(row.level, row.id)
    end
    assert.is_nil(F.byId.sanctuary)
    assert.is_nil(F.byId.greaterSanctuary)
    assert.are.equal("guard", F.byId.redemption.strip, "Redemption has a slot: Utilities, Guard")
  end)
end)
