local _, ns = ...
local Read = ns.Read

-- The group as unit tokens, and who the main tank is.
local Group = {}
ns.Group = Group

-- The unit tokens of the group, the player included: raid1..N in a raid, else player and party1..4.
function Group.Units()
  local units = {}
  if Read.InRaid() then
    for index = 1, math.min(Read.GroupSize(), 40) do
      units[#units + 1] = "raid" .. index
    end
    return units
  end
  units[1] = "player"
  if Read.InGroup() then
    for index = 1, 4 do
      if Read.UnitExists("party" .. index) then
        units[#units + 1] = "party" .. index
      end
    end
  end
  return units
end

-- A set of the group's unit tokens, for filtering UNIT_AURA.
function Group.Set()
  local set = {}
  for _, unit in ipairs(Group.Units()) do
    set[unit] = true
  end
  set.player, set.target, set.focus, set.mouseover = true, true, true, true
  return set
end

-- The group unit whose name is name, ignoring case, and its name as the client spells it; or nil.
function Group.Find(name)
  if name == nil then
    return nil
  end
  local wanted = name:lower()
  for _, unit in ipairs(Group.Units()) do
    local found = Read.UnitName(unit)
    if found ~= nil and found:lower() == wanted then
      return unit, found
    end
  end
  return nil
end

-- Who in the group wears the aura: "plain", unit, aura for the first member found; else "secret" when
-- any member's read was secret, else "none". An out-of-sight member reads as "none": callers that warn
-- check the one unit they warn about with Read.Visible.
function Group.FindAura(name, filter)
  local sawSecret = false
  for _, unit in ipairs(Group.Units()) do
    local status, aura = Read.Aura(unit, name, filter)
    if status == "plain" then
      return "plain", unit, aura
    end
    sawSecret = sawSecret or status == "secret"
  end
  return sawSecret and "secret" or "none"
end

-- "Name, Name, +2": at most limit names.
function Group.List(names, limit)
  local shown = {}
  for index = 1, math.min(#names, limit) do
    shown[index] = names[index]
  end
  local text = table.concat(shown, ", ")
  if #names > limit then
    text = text .. string.format(", +%d", #names - limit)
  end
  return text
end

local function memberMatching(test)
  for _, unit in ipairs(Group.Units()) do
    if test(unit) then
      return unit
    end
  end
  return nil
end

-- The main tank: unit, name and the source that chose it, or nil. Order: the /lw tank name, focus when
-- it is in the group, the raid MAINTANK assignment, the TANK role, then whoever last wore your Oath.
function Group.Tank(settings, lastOath)
  local unit = Group.Find(settings.tankName)
  if unit ~= nil then
    return unit, settings.tankName, "set"
  end
  local focusName = Read.UnitExists("focus") and Read.UnitName("focus") or nil
  unit = Group.Find(focusName)
  if unit ~= nil then
    return unit, focusName, "focus"
  end
  unit = memberMatching(Read.MainTank)
  if unit ~= nil then
    return unit, Read.UnitName(unit), "maintank"
  end
  unit = memberMatching(function(candidate)
    return Read.Role(candidate) == "TANK"
  end)
  if unit ~= nil then
    return unit, Read.UnitName(unit), "role"
  end
  unit = Group.Find(lastOath)
  if unit ~= nil then
    return unit, lastOath, "last"
  end
  return nil
end
