local _, ns = ...

-- Every string Lightwell shows.
local Text = {}
ns.Text = Text

-- "52m" from ten minutes up, "4:59" from a minute up, "12s" below, "?" when the time is unreadable.
-- A buff's countdown on its icon: 59, 1:30, 12m.
function Text.Clock(seconds)
  seconds = math.max(0, math.ceil(seconds))
  if seconds >= 600 then
    return string.format("%dm", math.floor(seconds / 60))
  end
  if seconds >= 60 then
    return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
  end
  return string.format("%d", math.ceil(seconds))
end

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

-- The first count characters of a name, cut on a UTF-8 character boundary.
function Text.Short(name, count)
  local chars = {}
  for char in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    if #chars == count then
      break
    end
    chars[#chars + 1] = char
  end
  return table.concat(chars)
end

Text.LOADED = "Lightwell ready: %d icons, %s spec. /lw for settings"
Text.HELP = "/lw | report | unlock | lock | spec auto|prot|holy | scale <0.7-1.4> | fade <0.3-1>|off | text on|off | tank [name|clear] | move [text] <x> <y> | "
  .. "set illum|sanctified|fight|oathwarn|warnshort|warnlong <n> | sound on|off | zoom on|off | click on|off | reset"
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
Text.MOVE_USAGE = "/lw move <x> <y> moves the icons, /lw move text <x> <y> the text panel: offsets from the screen centre"
Text.MOVED = "Moved to %d, %d"
Text.RESET = "Settings reset"
Text.TEXT_ON = "Text panel on"
Text.TEXT_OFF = "Text panel off"
Text.BUFFS = "Buff icons (seal, aura, Righteous Fury)"
Text.LAYOUT_NAMES = { prot = "Protection", holy = "Holy" }
Text.H_LAYOUT = "== Layout =="
Text.LAYOUT_LINE = "Spec: %s, by rule %d (%s)"
Text.LAYOUT_RULES = {
  "pinned with /lw spec",
  "talent points: Holy when it has more than Protection and Retribution together",
  "talent trees unreadable (%s): Holy when Holy Shock or Divine Favor is known and Holy Shield is not",
}
Text.LAYOUT_POINTS = "Talent points read: Holy %d, Protection %d, Retribution %d"
Text.LAYOUT_NO_POINTS = "Talent points: unreadable (%s)"
Text.ICON_SWEEP = " sweep %s"
Text.ICON_RANGE_STATE = " range %s"
Text.ICON_USABLE_STATE = " usable %s"
Text.TRACKER_IDLE = "nothing to track now"
Text.ICON_TRACKER = "%s: %s"
Text.TRACKER_NAMES = { mana = "Mana tracker", consumables = "Consumables tracker" }
Text.MANA_SHORT = "%d%%"
Text.SEAL_FEATURE = "Seal icon"
Text.SEAL_STATES = { on = "on", none = "none", unknown = "unknown (the client hid your buffs)" }
Text.SEAL_KEPT = ", kept through hidden reads"
Text.GROUP_SEAL = "Seal"
Text.GROUP_AURA = "Aura"
Text.GROUP_FURY = "Righteous Fury"
Text.GROUP_MIGHT = "Blessing of Might"
Text.GROUP_WISDOM = "Blessing of Wisdom"
Text.GROUP_KINGS = "Blessing of Kings"
Text.GROUP_LIGHT = "Blessing of Light"
Text.AURA_RANK = "%s rank %d"
Text.AURA_LINE = "Buff read %s: %s, spell %s (%s), via %s, found %s, duration %s, expires %s (%s left), filter %s, "
  .. "in combat %s, auras %s, last error %s"
Text.AURAS_HIDDEN = "hidden"
Text.AURAS_OPEN = "open"
Text.CAST_IDS = "Your casts this session: %d with a plain spell ID, %d secret. A seal or aura cast in a fight is seen only "
  .. "through a plain ID."

-- Round 4: groups filled from the spellbook.
Text.LABEL_AURAS = "AURAS"
Text.LABEL_BUFFS = "BUFFS"
Text.LABEL_HEALS = "HEALS"
Text.LABEL_UTILITIES = "UTILITIES"
Text.GROUP_AURAS = "Auras"
Text.GROUP_BUFFS = "Buffs"
Text.GROUP_HEALS = "Heals"
Text.GROUP_STRIKE = "Utilities strike"
Text.GROUP_GUARD = "Utilities guard"
Text.SIDE_NAMES = { left = "Left", right = "Right", under = "Under" }
Text.PLACEMENT_MOVED = "Placement: %s asked %s, %s holds %d groups, used %s"
Text.LAYOUT_CHECK_FAILED = "Layout check: failed %s over %s"
Text.ZONE_NAME = "the clear zone"
Text.FIT_SPREAD = "Fit: spread %.2f does not fit, used %.2f"
Text.FIT_GAP = "Fit: space between groups %d does not fit, used %d"
Text.FIT_ZOOM_SCALE = "Fit: zoom scale %.2f does not fit, used %.2f"
Text.FIT_SCALE = "Fit: /lw scale %.2f does not fit, used %.2f"
Text.FIT_ZONE = "Fit: clear zone size %.2f does not fit, used %.2f"
Text.FIT_NONE = "Fit: does not fit the screen, move the HUD with /lw move"
Text.FIT_OK = "Fit: everything fits as asked"
Text.WAITS_COLUMN = "%s column full"
Text.WAITS_LINE = "%s line full"
Text.WAITS_ONE = "%s (%s)"
Text.WAITS_LINE_REPORT = "Waits for end of combat: %s"
Text.SPEC_NAMES = { prot = "Protection", holy = "Holy" }
Text.H_GROUPS = "== Groups (spec %s, profile %s) =="
Text.GROUP_REPORT = "Group %s (%d of %d %s): %s"
Text.GROUP_ENTRY = "%s%s %s (%s)"
Text.GROUP_RANK = " r%d"
Text.KINDS = { columns = "columns", lines = "lines" }
Text.NO_GROUP_LINE = "No group: %s"
Text.NO_GROUP_ONE = "%s %s (%s)"
Text.UNSORTED_LINE = "Unsorted: %s"
Text.UNSORTED_ONE = "%s %d, shown in %s. Add it to Families.lua"
Text.OVERFLOW_LINE = "Overflow: %s needs more %s than its %d: not drawn %s"
Text.OVERFLOW_NONE = "Overflow: none"
Text.APPLIED_LINE = "Applied layout: at %s s (spread %.2f, zoom scale %.2f, scale %.2f, gap %d, zone %.2f, anchor %d,%d, "
  .. "screen %dx%d, spec %s, profile %s); in use as the freeze: %s"
Text.APPLIED_NONE = "Applied layout: none yet"
Text.FAMILY_HIDDEN = "%s: no icon, %s"
Text.WHY = {
  unlearned = "not learned",
  secret = "the client keeps whether it is learned secret",
  replaced = "replaced by a learned upgrade",
  hidden = "hidden on the Spells page",
  none = "no group",
  overflow = "its group is full",
  waits = "waits for the end of combat",
  mouse = "a frame took the mouse, so it stays hidden",
  broken = "a client call failed (see below)",
}
Text.SPEC_USAGE = "/lw spec auto, prot or holy"
Text.SPEC_SET = "Spec %s: using %s"
Text.SHOWN = "shown"
Text.MARKER = "+%d"
Text.HANDLE = "Drag to move · right-click: lock"
Text.UNLOCKED_NOTICE = "Unlocked: drag the handle, right-click it to lock"
Text.LOCKED_NOTICE = "Locked"
Text.SETTINGS_TITLE = "Lightwell"
Text.PAGE_NAMES = { spells = "Spells", display = "Display", layout = "Layout", profiles = "Profiles" }
Text.PROFILE_LABEL = "Profile: %s"
Text.SHARED = "shared"
Text.PENDING_LINE = "In combat: %d changes wait for the end of combat (%s)."
Text.PENDING_LINE_ONE = "In combat: %d change waits for the end of combat (%s)."
Text.APPLIES_AFTER = "Applies when combat ends"
Text.ALREADY_LOCKED = "Already locked"
Text.SETTINGS_BROKEN = "The settings window could not be built: %s"
Text.IN_COMBAT_NONE = "In combat: layout changes wait for the end of combat."
Text.PENDING_NAMES = { profile = "Profile switch", scale = "Icon size", gap = "Space between groups", zone = "Clear zone size",
  zoom = "Zoom follow", click = "Left-click casts", icons = "Position" }
Text.PENDING_HIDE = "hide %s"
Text.PENDING_SHOW = "show %s"
Text.PENDING_PLACE = "%s placement"
Text.CLOCK_MARK = "(after combat)"
Text.CONFIRM = "Click again within 3 s to confirm"
Text.STRIP_STRIKE = "Strike"
Text.STRIP_GUARD = "Guard"
Text.SPELL_RANK = "%s (rank %d)"
Text.SHOW_ALL = "Show all"
Text.SLIDER_FADE = "Out-of-combat opacity: %s"
Text.NO_FADE = "No fade"
Text.SLIDER_SCALE = "Icon size: %s"
Text.OPT_LABELS = "Show group labels"
Text.OPT_ZOOM = "Grow and spread with the camera zoom"
Text.OPT_CLICK = "Left-click on an icon casts"
Text.OPT_DIVIDER = "Features"
Text.LAYOUT_WHERE = "Where each group goes"
Text.SIDE_FULL = "%s holds %s groups"
Text.TWO = "two"
Text.THREE = "three"
Text.FIT_SIDE = "%s: %s"
Text.FIT_PART = "%s %d of %d"
Text.FIT_OVER = "%s %d of %d, %d spells not shown"
Text.THEN = ", then "
Text.SLIDER_GAP = "Space between groups: %d"
Text.SLIDER_ZONE = "Clear zone size: %s"
Text.POSITION = "Position: X %d, Y %d"
Text.UNLOCK_DRAG = "Unlock to drag"
Text.CENTER = "Center"
Text.RESET_LAYOUT = "Reset layout"
Text.LAYOUT_RESET_DONE = "Layout reset"
Text.LAYOUT_NOTE = "Layout changes apply out of combat. Made in a fight, they are saved and apply when it ends."
Text.PER_SPEC = "Use a separate profile for each spec"
Text.SPEC_HEADER = "Spec"
Text.PIN_NAMES = { auto = "Auto", prot = "Protection", holy = "Holy" }
Text.SPEC_AUTO = "Auto"
Text.SPEC_PINNED = "Pinned"
Text.SPEC_LINE = "%s: %s (talents %s)"
Text.UNREADABLE = "unreadable"
Text.COPY_SHARED = "Copy the shared profile into this spec"
Text.COPY_NEEDS_SPEC = "Turn on a separate profile for each spec first"
Text.COPIED = "Copied the shared profile"
Text.RESET_PROFILE = "Reset this profile"
Text.AUTO_NOTE = "While you level, a talent point can change the spec Auto picks, and with it the profile. "
  .. "Pick Protection or Holy to keep one."
Text.DUAL_MISSING = "Dual spec on this client: not found (GetActiveTalentGroup missing)"
Text.DUAL_FOUND = "Dual spec on this client: talent group %s"
Text.ADDONS_TEXT = "Lightwell keeps its settings in its own window."
Text.ADDONS_OPEN = "Open Lightwell settings"
Text.H_SETTINGS = "== Settings =="
Text.SETTINGS_API = "Settings API: Settings.RegisterCanvasLayoutCategory %s, Settings.RegisterAddOnCategory %s, "
  .. "Settings.OpenToCategory %s, InterfaceOptions_AddCategory %s, InterfaceOptionsFrame_OpenToCategory %s; AddOns entry: %s"
Text.TEMPLATES_NOT_BUILT = "Settings templates: not built yet"
Text.TEMPLATES_LINE = "Settings templates: ButtonFrameTemplate %s, PanelTopTabButtonTemplate %s, "
  .. "MinimalSliderWithSteppersTemplate %s, UICheckButtonTemplate %s, UIPanelScrollFrameTemplate %s"
Text.TALENT_GROUPS = "Talent groups: GetActiveTalentGroup %s, GetNumTalentGroups %s, ACTIVE_TALENT_GROUP_CHANGED %s; spec %s "
  .. "(talents %s); profile in use %s"
Text.SETTINGS_STATE = "Settings: %s, waiting for end of combat: %s"
Text.LOCKED = "locked"
Text.UNLOCKED = "unlocked"
Text.MISSING = "missing"
Text.REFUSED = "refused"
Text.OK = "ok"
Text.H_SPELLBOOK = "== Spellbook =="
Text.BOOK_API = "Spellbook API: GetNumSpellBookSkillLines %s, GetSpellBookSkillLineInfo %s, GetSpellBookItemInfo %s, "
  .. "IsSpellBookItemLowRank %s, FindSpellBookSlotForSpell %s, GetNumSpellTabs %s, GetSpellTabInfo %s, global GetSpellBookItemInfo %s"
Text.BOOK_LINE = "Spellbook: %d lines (%s), %d items read, %d low ranks skipped (%d low-rank errors), %d future skipped, "
  .. "%d flyout skipped, %d passive skipped, %d secret, via %s (%s)"
Text.BOOK_UNREADABLE = "Spellbook: unreadable (%s), used rank IDs; unsorted spells cannot be found on this path"
Text.FLYOUT_LINE = "Flyout \"%s\": %s (also in the book as plain spells: %s)"
Text.FLYOUT_ONE = "%s %d %s"
Text.KNOWN_WORD = "known"
Text.NOT_KNOWN_WORD = "not known"
Text.KNOWN_BY = "Known by: walk %d, per-family check only %d%s, walk only %d"
Text.UNLISTED_LINE = "Unlisted rank: %s"
Text.RANK_CHECK = "Rank check: %s in book %s \"%s\"; C_Spell.GetSpellInfo(\"%s\") %s; IsSpellKnown(635) %s"
Text.EXORCISM_SET = "Exorcism set: %s"
Text.EVENTS_LINE = "Events: %s; last walk at %s s on %s; walks in combat %s; last walk error %s"
Text.PROBE_FAILED = "Spellbook probe failed: %s"
Text.FADE_LINE = "Fade: %.2f idle, now %.2f (%s)"
Text.FADE_REASONS = { combat = "combat", target = "an attackable target", unlocked = "unlocked", hold = "held 3 s after a reason",
  idle = "out of combat" }
Text.IN_PROFILE = "%s (%s profile)"
Text.NOT_IN_COMBAT = "Not in combat"
Text.ICONS_MOUSE = "Mouse: %d HUD frames checked, %d take the mouse"
Text.ICONS_BROKEN = "Hidden for the session, its build failed: %s (%s)"
Text.ICONS_FAILED = "Last paint error, retried on every paint: %s (%s)"
Text.ICONS_MOUSE_HIDDEN = "Hidden because a frame took the mouse: %s"
Text.ICONS_GLOW = "Glow: %s"
Text.GLOW_STATES = {
  unused = "not needed yet",
  native = "the native spell alert",
  refused = "the template was refused, so no glow",
  mouse = "the template takes the mouse, so no glow",
}
Text.ICONS_RANGE = "Range reads for %s: plain %d, secret %d, none %d"
Text.OPT_TEXT = "Text panel (the v1 lines)"
Text.SET_USAGE = "/lw set illum|sanctified|fight|oathwarn|warnshort|warnlong <number>"
Text.SET_DONE = "%s = %s"
Text.SOUND_ON = "Oath sound on"
Text.SOUND_OFF = "Oath sound off"

Text.OPT_SOUND = "Sound when the tank has no Oath"
Text.OPT_OATH_WARN = "Oath expiry warning: %d min"
Text.OPT_FIGHT = "Long fight: %d min"
Text.OPT_WARN_SHORT = "Buff warning, buffs under 5 min: %d s"
Text.OPT_WARN_LONG = "Buff warning, buffs 5 min or longer: %d s"
Text.OPT_ILLUMINATION = "Illumination refund if unreadable: %d%%"
Text.OPT_SANCTIFIED = "Sanctified Judgement max if unreadable: %d%%"
Text.FADE_USAGE = "/lw fade <0.3-1> or off. Out-of-combat opacity is %.2f."
Text.FADE_SET = "Out-of-combat opacity %.2f"
Text.SCALE_USAGE = "/lw scale <0.7-1.4>. Icon size is %.2f."
Text.SCALE_SET = "Icon size %.2f"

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
Text.H_BUFF_READS = "== Your buffs, last read per icon (paste this after a fight) =="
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

-- Round 3: zoom, click-to-cast, the combat queue.
Text.ON = "on"
Text.OFF = "off"
Text.TARGET_UNIT = "target"
Text.H_SECURE = "== Zoom and click-to-cast =="
Text.ZOOM_LINE = "Zoom: %s, source %s, camera %s yd, used %s yd, spread %.2f, scale %.2f"
Text.ZOOM_PROBE = "Zoom probe %s: %s, type %s, sample %s"
Text.ZOOM_PRESENT = "present"
Text.ZOOM_ABSENT = "absent"
Text.ZOOM_USAGE = "/lw zoom on|off. Zoom is %s (source %s)."
Text.ZOOM_ON = "Zoom on: the HUD follows the camera."
Text.ZOOM_OFF = "Zoom off: the fixed layout."
Text.CLICK_LINE = "Click-to-cast: %s (left click casts, right button passes through to the camera)"
Text.SECURE_LINE = "Button %s: type %s, spell %s, unit %s, mouse %s%s, waits for end of combat %s"
Text.PASS_FAILED = " (right-button pass-through refused, so mouse off)"
Text.QUEUE_LINE = "Combat queue: %d pending (%s)"
Text.QUEUE_ERROR = "Combat queue job %s failed: %s"
Text.CLICK_USAGE = "/lw click on|off. Click-to-cast is %s."
Text.CLICK_ON = "Click-to-cast on: left-click an icon to cast it."
Text.CLICK_OFF = "Click-to-cast off: the icons are click-through."
Text.AFTER_COMBAT = "%s Applies when combat ends."
