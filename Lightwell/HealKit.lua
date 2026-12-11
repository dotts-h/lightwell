local _, ns = ...
local Read = ns.Read

-- What HealKit already watches, so Lightwell does not nag twice. HealKit's Quick Buff watches party
-- Blessings unless every Blessing slot in HealKitCharDB.blessings is "none", and Oath of Light unless
-- HealKitCharDB.buffsOff["Oath of Light"] is true. Its saved data is private to HealKit: when it is not
-- the shape we expect, Lightwell assumes HealKit covers both and the report says so.
local HealKit = {}
ns.HealKit = HealKit

local OATH = "Oath of Light"
-- HealKit 1.23.1 BuffHelper.lua HK.BLESSING_SLOTS: an unset slot uses HealKit's default Blessing.
HealKit.SLOTS = { "PLAYER", "TANK", "HEALER", "WARRIOR", "ROGUE", "HUNTER", "PRIEST", "MAGE", "WARLOCK", "DRUID",
  "SHAMAN", "PALADIN" }

function HealKit.Read()
  if not Read.AddOnLoaded("HealKit") then
    return { loaded = false, blessings = false, oath = false, recognised = true }
  end
  local char = Read.GlobalTable("HealKitCharDB")
  local off = char and char.buffsOff
  local slots = char and char.blessings
  if char == nil or (off ~= nil and type(off) ~= "table") or (slots ~= nil and type(slots) ~= "table") then
    return { loaded = true, blessings = true, oath = true, recognised = false }
  end
  local blessings = false
  for _, slot in ipairs(HealKit.SLOTS) do
    blessings = blessings or slots == nil or slots[slot] ~= "none"
  end
  return { loaded = true, blessings = blessings, oath = not (off ~= nil and off[OATH] == true), recognised = true }
end
