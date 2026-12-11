local _, ns = ...
local Spells = ns.Spells

-- What the HUD can draw and where. ICONS says how each icon behaves; LAYOUTS place the keys around the
-- character: the row under the feet, and the left and right flanks as families, each family starting its
-- own column so learning a spell never moves another family. Pure data and pure functions: the painter
-- (Icons.lua) and the report read them, the specs too.
local Layout = {}
ns.Layout = Layout

-- range: the unit the range tint reads against ("help" or "harm"); none means no range tint.
-- replaces: drawn instead of that key when both are known. forbearance: Forbearance blocks it.
-- onlyActive: shown only while lit. tracker: not a spell; shown only while a feature patches show = true.
-- item: a tracker's default art.
Layout.ICONS = {
  sealRighteousness = {},
  sealCrusader = {},
  sealLight = {},
  sealWisdom = {},
  judgement = { range = "harm" },
  swiftJudgement = { range = "harm" },
  holyStrike = { range = "harm" },
  consecration = {},
  holyShield = {},
  hammer = { range = "harm" },
  righteousFury = {},
  devotion = {},
  retribution = {},
  concentration = {},
  shadowResistance = { onlyActive = true },
  frostResistance = { onlyActive = true },
  fireResistance = { onlyActive = true },
  sanctity = { onlyActive = true },
  might = { range = "help" },
  wisdom = { range = "help" },
  kings = { range = "help" },
  sanctuary = { range = "help" },
  divineProtection = { forbearance = true },
  divineShield = { forbearance = true },
  bop = { range = "help", forbearance = true },
  layOnHands = { range = "help", forbearance = true },
  holyLight = { range = "help" },
  flash = { range = "help" },
  purify = { range = "help" },
  cleanse = { range = "help", replaces = "purify" },
  holyShock = { range = "help" },
  divineFavor = {},
  oath = { range = "help" },
  vigil = { range = "help" },
  mana = { tracker = true, item = 13444 },
  consumables = { tracker = true, item = 13511 },
}

local AURAS = { "devotion", "retribution", "concentration", "shadowResistance", "frostResistance", "fireResistance", "sanctity" }
local BLESSINGS = { "might", "wisdom", "kings", "sanctuary" }

local function join(...)
  local list = {}
  for _, part in ipairs({ ... }) do
    for _, key in ipairs(part) do
      list[#list + 1] = key
    end
  end
  return list
end

Layout.LAYOUTS = {
  prot = {
    row = { "sealRighteousness", "sealCrusader", "judgement", "swiftJudgement", "holyStrike", "consecration", "holyShield", "hammer" },
    left = { join({ "righteousFury" }, AURAS), BLESSINGS },
    right = { { "divineProtection", "divineShield", "bop", "layOnHands", "holyLight", "flash", "purify", "cleanse" } },
  },
  holy = {
    row = { "holyShock", "holyLight", "flash", "divineFavor", "layOnHands", "purify", "cleanse", "judgement" },
    left = { { "sealWisdom", "sealLight", "sealRighteousness", "sealCrusader" }, AURAS, BLESSINGS },
    right = { { "oath", "vigil" }, { "divineShield", "divineProtection", "bop", "hammer", "mana", "consumables" } },
  },
}
Layout.NAMES = { "prot", "holy" }

-- Icons per line under the feet, and per column on a flank.
Layout.ROW_WRAP = 8
Layout.FLANK_WRAP = 5

local replacedBy = {}
for key, icon in pairs(Layout.ICONS) do
  if icon.replaces ~= nil then
    replacedBy[icon.replaces] = key
  end
end

for _, name in ipairs(Layout.NAMES) do
  local layout = Layout.LAYOUTS[name]
  local lists = { layout.row }
  for _, side in ipairs({ "left", "right" }) do
    for _, family in ipairs(layout[side]) do
      lists[#lists + 1] = family
    end
  end
  for _, list in ipairs(lists) do
    for _, key in ipairs(list) do
      assert(Layout.ICONS[key] ~= nil, "Lightwell layout " .. name .. " names " .. key .. ", which ICONS lacks")
      assert(Layout.ICONS[key].tracker or Spells.byKey[key] ~= nil, "Lightwell icon " .. key .. " is not a spell key")
    end
  end
end

-- The layout to draw, and the rule that chose it: 1 pinned with /lw layout, 2 talent points (Holy when it has
-- more points than the other two trees together), 3 spells when the trees are unreadable.
function Layout.Choose(snapshot, pinned, points)
  if pinned == "holy" or pinned == "prot" then
    return pinned, 1
  end
  if points ~= nil then
    return points[1] > points[2] + points[3] and "holy" or "prot", 2
  end
  local holy = (Spells.Known(snapshot, "holyShock") or Spells.Known(snapshot, "divineFavor"))
    and not Spells.Known(snapshot, "holyShield")
  return holy and "holy" or "prot", 3
end

-- nil when the icon shows, else why not: "unlearned", "secret", "replaced", "inactive" or "idle".
function Layout.Hidden(key, snapshot, patch)
  local icon = Layout.ICONS[key]
  if icon.tracker then
    if patch ~= nil and patch.show == true then
      return nil
    end
    return "idle"
  end
  local spell = snapshot[key]
  if spell == nil or spell.known ~= true then
    return (spell ~= nil and spell.known == nil) and "secret" or "unlearned"
  end
  if replacedBy[key] ~= nil and Spells.Known(snapshot, replacedBy[key]) then
    return "replaced"
  end
  if icon.onlyActive and (patch == nil or patch.lit ~= true) then
    return "inactive"
  end
  return nil
end

local function shown(list, snapshot, patches)
  local keys = {}
  for _, key in ipairs(list) do
    if Layout.Hidden(key, snapshot, patches[key]) == nil then
      keys[#keys + 1] = key
    end
  end
  return keys
end

local function chunks(keys, size)
  local lines = {}
  for index, key in ipairs(keys) do
    local line = math.floor((index - 1) / size) + 1
    lines[line] = lines[line] or {}
    table.insert(lines[line], key)
  end
  return lines
end

-- What to draw: { row = { line of keys, ... }, left = { column of keys, ... }, right = { ... } }. Each family
-- takes at least one column, empty or not, so the families after it keep their place.
function Layout.Visible(name, snapshot, patches)
  local layout = Layout.LAYOUTS[name]
  local result = { row = chunks(shown(layout.row, snapshot, patches), Layout.ROW_WRAP), left = {}, right = {} }
  for _, side in ipairs({ "left", "right" }) do
    for _, family in ipairs(layout[side]) do
      local columns = chunks(shown(family, snapshot, patches), Layout.FLANK_WRAP)
      if #columns == 0 then
        columns = { {} }
      end
      for _, column in ipairs(columns) do
        table.insert(result[side], column)
      end
    end
  end
  return result
end

-- Every key a layout can draw, in placement order.
function Layout.Keys(name)
  local layout = Layout.LAYOUTS[name]
  local keys = {}
  for _, key in ipairs(layout.row) do
    keys[#keys + 1] = key
  end
  for _, side in ipairs({ "left", "right" }) do
    for _, family in ipairs(layout[side]) do
      for _, key in ipairs(family) do
        keys[#keys + 1] = key
      end
    end
  end
  return keys
end

-- The family a key belongs to in a layout (the row counts as one family), or nil.
function Layout.Family(name, key)
  local layout = Layout.LAYOUTS[name]
  for _, candidate in ipairs(layout.row) do
    if candidate == key then
      return layout.row
    end
  end
  for _, side in ipairs({ "left", "right" }) do
    for _, family in ipairs(layout[side]) do
      for _, candidate in ipairs(family) do
        if candidate == key then
          return family
        end
      end
    end
  end
  return nil
end

-- The first key of set, in the layout's placement order, that the layout would draw; nil when none.
function Layout.First(name, set, snapshot, patches)
  for _, key in ipairs(Layout.Keys(name)) do
    if set[key] and Layout.Hidden(key, snapshot, patches[key]) == nil then
      return key
    end
  end
  return nil
end
