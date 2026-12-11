local _, ns = ...
local Text = ns.Text
local Read = ns.Read
local Spells = ns.Spells

-- Feature 11: raid consumables, in a party or raid instance and out of combat only. A reminder shows
-- only for an item you carry, so nothing nags before you own any. The buff is the item's own use spell
-- (C_Item.GetItemSpell), else the name in Spells.AURAS.
local REMINDERS = {
  { label = Text.FLASK, items = { "flask" }, auras = { "flask" } },
  { label = Text.MAGEBLOOD, items = { "magebloodPotion", "magebloodElixir" }, auras = { "magebloodPotion" } },
}
local OILS = { "brilliantOil", "lesserOil" }

local function carried(keys)
  for _, key in ipairs(keys) do
    if Read.ItemCount(Spells.ITEMS[key].id) > 0 then
      return true
    end
  end
  return false
end

-- true when any of the reminder's buffs is on you, false when none is, nil when a read was secret.
local function buffed(reminder)
  local names = {}
  for _, key in ipairs(reminder.items) do
    names[#names + 1] = Read.ItemSpell(Spells.ITEMS[key].id)
  end
  for _, key in ipairs(reminder.auras) do
    names[#names + 1] = Spells.Name(key)
  end
  local sawSecret = false
  for _, name in ipairs(names) do
    local status = Read.Aura("player", name, "HELPFUL")
    if status == "plain" then
      return true
    end
    sawSecret = sawSecret or status == "secret"
  end
  if sawSecret then
    return nil
  end
  return false
end

-- What you carry but have not used, in an instance out of combat: { label, item key } each.
local function missingItems()
  local missing = {}
  for _, reminder in ipairs(REMINDERS) do
    if carried(reminder.items) and buffed(reminder) == false then
      missing[#missing + 1] = { label = reminder.label, items = reminder.items }
    end
  end
  if carried(OILS) and Read.MainHandEnchant() == false then
    missing[#missing + 1] = { label = Text.MANA_OIL, items = OILS }
  end
  return missing
end

local function inInstance(ctx)
  local instance = Read.Instance()
  return ctx.combat == false and (instance == "party" or instance == "raid")
end

-- The consumables tracker: shown with the first missing item's art, its count and the warn border.
local function icons(ctx)
  if not inInstance(ctx) then
    return {}
  end
  local missing = missingItems()
  if #missing == 0 then
    return {}
  end
  local art
  for _, key in ipairs(missing[1].items) do
    if Read.ItemCount(Spells.ITEMS[key].id) > 0 then
      art = Read.ItemIcon(Spells.ITEMS[key].id)
      break
    end
  end
  return { consumables = { show = true, missing = true, texture = art, text = tostring(#missing), tone = "warn" } }
end

ns.Features.Register({
  key = "consumables",
  icons = icons,
  label = Text.CONSUMABLES,
  needs = { "holyLight" },
  events = { "UNIT_AURA", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD",
    "UNIT_INVENTORY_CHANGED", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN" },
  view = function(ctx)
    local instance = Read.Instance()
    if ctx.combat ~= false or (instance ~= "party" and instance ~= "raid") then
      return {}
    end
    local missing = {}
    for _, item in ipairs(missingItems()) do
      missing[#missing + 1] = item.label
    end
    local rows = {}
    if #missing > 0 then
      rows[1] = { text = string.format(Text.CONSUMABLES_MISSING, table.concat(missing, ", ")), tone = "warn" }
    end
    local timers = ns.Mana.Timers(ctx.now)
    if timers ~= nil then
      rows[#rows + 1] = { text = timers, tone = "info", timed = true }
    end
    return rows
  end,
})
