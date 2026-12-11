local _, ns = ...

-- Every string Lightwell shows.
local Text = {}
ns.Text = Text

-- "52m" from ten minutes up, "4:59" from a minute up, "12s" below, "?" when the time is unreadable.
function Text.Time(seconds)
  if seconds == nil then
    return "?"
  end
  if seconds == math.huge then
    return ""
  end
  if seconds >= 600 then
    return string.format("%dm", math.floor(seconds / 60))
  end
  if seconds >= 60 then
    return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
  end
  return string.format("%ds", math.ceil(seconds))
end

Text.LOADED = "Lightwell ready: /lw"
Text.HELP = "/lw report | options | tank [name|clear] | move <x> <y> | set illum|sanctified|fight|oathwarn <n> | sound on|off | reset"
Text.SEP = " · "
Text.OR = " or "
Text.YES = "yes"
Text.NO = "no"
Text.NONE = "none"
Text.YOU = "you"
Text.READY = "ready"
Text.UNKNOWN_NAME = "?"

Text.OATH = "Oath of Light"
Text.OATH_ON = "Oath: %s %s"
Text.OATH_MISSING = "Oath missing on %s"
Text.OATH_NONE = "Oath: on nobody"
Text.OATH_NOT_TANK = "Oath is not on the tank (%s)"
Text.OATH_UNKNOWN = "Oath: ?"
Text.OATH_TANK_LINE = "Oath tank: %s (from: %s; order: /lw tank, focus, raid main tank, Tank role, last Oath holder)"

Text.VIGIL = "Light's Vigil"
Text.VIGIL_ON = "Vigil: %s %s"
Text.VIGIL_CUE = "Holy Shock %s: party heal, no cooldown"
Text.VIGIL_UNKNOWN = "Vigil: ?"

Text.SHOCK = "Holy Shock"
Text.SHOCK_READY = "Holy Shock ready"
Text.SHOCK_WAIT = "Holy Shock %s"
Text.SHOCK_UNKNOWN = "Holy Shock ?"
Text.SHOCK_FREE = " · free on %s"
Text.SHOCK_FREE_USED = " · Vigil Shock: no cooldown"

Text.INFUSION = "Infusion of Light"
Text.INFUSION_UP = "Infusion: next Holy Light is faster %s"
Text.INFUSION_SOURCE = "Infusion of Light: detected by its buff on you (Forever gives addons no combat log, so crits are not read)."

Text.COOLDOWNS = "Divine Favor and Lay on Hands"
Text.COOLDOWN_READY = "%s ready"
Text.COOLDOWN_WAIT = "%s %s"
Text.LOH_BLOCKED = "%s: Forbearance %s"

Text.FORBEARANCE = "Forbearance warning"
Text.FORBEARANCE_ON = "Forbearance on %s %s: no %s"

Text.JUDGEMENT = "Seal and Judgement"
Text.SEAL_ON = "%s %s"
Text.SEAL_NONE = "No seal"
Text.SEAL_UNKNOWN = "Seal ?"
Text.JUDGED = "%s %s"
Text.SANCTIFIED_SHORT = "SJ %.0f%%"
Text.SANCTIFIED_LINE = "Sanctified Judgement: returns %.0f%% of the seal's cost (%s)."
Text.SANCTIFIED_LINE_OFF = "Sanctified Judgement: %s."

Text.CLEANSE = "Cleanse helper"
Text.CLEANSE_LIST = "%s: %s"
Text.CLEANSE_TYPED = "%s (%s)"
Text.CLEANSE_SKIPPED = "Cleanse: members skipped last check because their debuffs were secret: %d."

Text.MANA = "Mana forecast"
Text.MANA_LINE = "Mana %s %+.0f/s%s (%s)"
Text.MANA_PERCENT = "%.0f%%"
Text.MANA_SECRET = "?"
Text.MANA_OOM = " OOM %s"
Text.MANA_GAINING = " not burning"
Text.MANA_SAMPLING = "Mana %.0f%% (measuring)"
Text.MANA_UNKNOWN = "Mana ? (measuring)"
Text.MEASURED = "measured"
Text.MODELLED = "modelled"
Text.POTION = "Potion %s"
Text.RUNE = "Rune %s"
Text.MANA_PATH_LINE = "Mana forecast path this fight: %s (power = UnitPower, percent = UnitPowerPercent, model = your casts)."
Text.ILLUMINATION_LINE = "Illumination %s/%s: refunds %.0f%% of a heal's base cost on a crit (%s). The measured burn already counts refunds."
Text.ILLUMINATION_REFUND = "  %s: about %.0f mana back per refunding crit."
Text.ILLUMINATION_OFF = "Illumination: not learned (refund %.0f%%, %s)."

Text.BLESSINGS = "Blessings and aura"
Text.BLESSING_MISSING = "Blessing missing: %s"
Text.BLESSING_LOW = "Blessing low: %s"
Text.BLESSING_LOW_ONE = "%s %s"
Text.NO_AURA = "No aura"
Text.BLESSING_SKIPPED = "Blessings: members skipped last check because their buffs were secret: %d."
Text.BLESSING_HEALKIT = "Blessings: HealKit's Quick Buff covers the group, so Lightwell checks only you."

Text.CONSUMABLES = "Consumable reminders"
Text.CONSUMABLES_MISSING = "Missing: %s"
Text.FLASK = "Flask"
Text.MAGEBLOOD = "Mageblood"
Text.MANA_OIL = "Mana Oil"

Text.OFF_OPTIONS = "off in options"
Text.OFF_UNLEARNED = "needs %s (not learned)"
Text.OFF_SECRET = "needs %s (the client kept the answer secret)"

Text.SOURCE_TOOLTIP = "read from the talent tooltip"
Text.SOURCE_SETTING = "setting, /lw set %s; default %s"
Text.SOURCE_SCALED = "setting %s%% at max rank, /lw set sanctified (default %s), scaled by rank %d/%d"
Text.SOURCE_UNLEARNED = "not learned"
Text.DEFAULT_ILLUMINATION = "50% from Thrall's notes"
Text.DEFAULT_SANCTIFIED = "60% at max rank from the brief"

Text.TANK_SET = "Tank: %s"
Text.TANK_ABSENT = "Tank: %s (not in your group now)"
Text.TANK_CLEARED = "Tank cleared"
Text.TANK_USAGE = "/lw tank <name>, or target the tank and type /lw tank"
Text.MOVE_USAGE = "/lw move <x> <y>, offsets from the screen centre"
Text.MOVED = "HUD at %d, %d"
Text.RESET = "Settings reset"
Text.SET_USAGE = "/lw set illum|sanctified|fight|oathwarn <number>"
Text.SET_DONE = "%s = %s"
Text.SOUND_ON = "Oath sound on"
Text.SOUND_OFF = "Oath sound off"

Text.OPTIONS_TITLE = "Lightwell options"
Text.OPT_SOUND = "Sound when the tank has no Oath"
Text.OPT_OATH_WARN = "Oath expiry warning: %d min"
Text.OPT_FIGHT = "Long fight: %d min"
Text.OPT_ILLUMINATION = "Illumination refund if unreadable: %d%%"
Text.OPT_SANCTIFIED = "Sanctified Judgement max if unreadable: %d%%"
Text.OPT_NUDGE = "Move HUD"

Text.REPORT_TITLE = "Lightwell report"
Text.WINDOW_COPY = "Copy"
Text.WINDOW_REFRESH = "Refresh"
Text.WINDOW_CLOSE = "Close"
Text.WINDOW_HINT = "Copy, then Ctrl+C"

Text.REPORT_HEAD = "%s report. Client %s (interface %s). Class %s."
Text.COMBAT_LINE = "In combat: %s"
Text.H_FEATURES = "== Features =="
Text.H_SPELLS = "== Spells and talents =="
Text.H_HEALKIT = "== HealKit =="
Text.H_VALUES = "== Runtime values =="
Text.H_READS = "== Reads this session =="
Text.FEATURE_LINE = "%s: %s"
Text.ACTIVE = "active"
Text.OFF = "off"
Text.KNOWN = "known"
Text.UNKNOWN = "not learned"
Text.SECRET = "secret"
Text.RANK = " rank %s/%s"
Text.SPELL_LINE = "%s: %s (id %s)%s [%s]"
Text.TALENT_PATH = "Talent ranks: %s (traits = C_Traits; missing, unreadable or error = ranks unknown, learned talents still count)"
Text.HEALKIT_ABSENT = "HealKit: not loaded. Lightwell checks the whole group."
Text.HEALKIT_LINE = "HealKit: loaded. Covers party Blessings: %s. Watches Oath of Light: %s."
Text.HEALKIT_UNRECOGNISED = "HealKit data not recognised: Lightwell assumes HealKit covers Blessings and Oath."
Text.PATH_LINE = "%s reads: %s"
Text.NO_READS = "No reads yet."
Text.FAILED_EVENTS = "Events this client does not have: %s"
Text.VIEW_FAILED = "Feature %s failed to draw: %s"
Text.LINES_FAILED = "%s: report lines failed: %s"
