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

ns.Features.Register({
  key = "consumables",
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
    for _, reminder in ipairs(REMINDERS) do
      if carried(reminder.items) and buffed(reminder) == false then
        missing[#missing + 1] = reminder.label
      end
    end
    if carried(OILS) and Read.MainHandEnchant() == false then
      missing[#missing + 1] = Text.MANA_OIL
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
