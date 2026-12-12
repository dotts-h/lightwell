# Lightwell design (v1)

Lightwell is a display-only Holy Paladin addon for WoW Forever 1.60.1 (Interface 16001). It shows what a Holy Paladin tracks by hand: Oath of Light on the tank, Light's Vigil, Holy Shock, Infusion of Light, the long cooldowns, Forbearance, mana over a long fight, Blessings, Cleanse targets, seal and Judgement, and raid consumables. It never casts, targets or moves. It never takes a mouse click away from HealKit, the world or the camera.

This document fixes the modules, the data shapes, the events and the detection rules before any code.

## Constraints that shape everything

Three facts about Forever drive the design. All three come from the Moonwell reference addon, which runs on the same client.

1. **Secret values.** Forever runs the Midnight-era API. `UnitPower`, `UnitHealth`, aura fields, cooldown tables and even `InCombatLockdown` can come back as secret values that Lua may not compare. Moonwell reports `UnitPower` as secret even solo out of combat. Every read must test `issecretvalue` first and treat a secret answer as "unknown", never as zero or missing.
2. **No combat log.** Forever refuses `COMBAT_LOG_EVENT_UNFILTERED` to addons. Moonwell's API lint bans the name outright and Lightwell keeps the ban. Infusion of Light is therefore detected only through its buff on the player. Crit events cannot be seen, and the report says so.
3. **Modern spell API.** `GetSpellInfo` and `UnitAura` are gone. Lightwell uses `C_Spell.GetSpellInfo`, `C_SpellBook.IsSpellKnown` (with `IsPlayerSpell` as fallback), `C_UnitAuras.GetAuraDataBySpellName`, `C_UnitAuras.GetAuraDataByIndex`, `C_Spell.GetSpellCooldown`, `C_Spell.GetSpellCooldownDuration`, `C_TooltipInfo` and `C_Traits` for talent ranks.

## Files

The addon folder is `Lightwell/`, loaded in this TOC order:

| File | Owns |
| --- | --- |
| `Text.lua` | Every user-facing string. |
| `Read.lua` | The API boundary. Each read returns a plain value or `nil` (secret, missing API or error) and tags how it got the answer. Nothing else calls a WoW query API directly. |
| `Spells.lua` | The spell and talent table, the item table, and `Detect()`, which builds the known-spell snapshot. |
| `Core.lua` | Namespace, class gate, saved settings, the single event frame, the redraw scheduler, slash commands, the one load line. |
| `Group.lua` | Group roster as unit tokens, the main tank resolver. |
| `Features.lua` | The feature registry and the gate that decides which features are active and why the others are off. |
| `Oath.lua`, `Vigil.lua`, `Shock.lua`, `Infusion.lua`, `Cooldowns.lua`, `Mana.lua`, `Blessings.lua`, `Cleanse.lua`, `Judgement.lua`, `Forbearance.lua`, `Consumables.lua` | One feature each. Each registers a feature record. Its `view` is a pure function of the read context. |
| `Hud.lua` | The one display panel. Click-through. |
| `Window.lua` | The report window with a selectable text box and Copy (Moonwell's pattern). Takes the mouse only while open. |
| `Options.lua` | The options window. Takes the mouse only while open. |
| `Report.lua` | Builds the report text: self-check, detection, gate reasons, read paths. |

Spec harness and lints live outside the addon folder (`spec/`, `tools/`), so they never ship.

## Data shapes

### Spell entry (`Spells.SPELLS`)

```lua
{ key = "holyShock", name = "Holy Shock", ids = { 20473, 20930, 1311606 }, kind = "spell" | "talent" }
```

Detection by name first: `C_Spell.GetSpellInfo(name)` gives the highest known rank's ID, so a rank the table does not list still matches. The `ids` list is the fallback when name lookup fails (a localized client or a secret answer). A talent entry also gets its rank from `C_Traits` (below).

### Detection snapshot

```lua
snapshot = {
  holyShock = { known = true | false | nil, id = 1311606, rank = nil, maxRank = nil },
  illumination = { known = true, id = 20210, rank = 3, maxRank = 5 },
  ...
}
```

`known = nil` means the client answered with a secret. The gate treats `nil` as "not known yet" and the report prints `secret`. The snapshot is rebuilt on `PLAYER_LOGIN`, `SPELLS_CHANGED`, `LEARNED_SPELL_IN_TAB`, `PLAYER_TALENT_UPDATE`, `TRAIT_CONFIG_UPDATED` and `PLAYER_LEVEL_UP`. No feature ever reads the player's level.

### Talent ranks

`Read.TalentRanks()` walks `C_ClassTalents.GetActiveConfigID()` → `C_Traits.GetConfigInfo(config).treeIDs` → `C_Traits.GetTreeNodes(tree)` → `C_Traits.GetNodeInfo(config, node)` (`currentRank`, `maxRanks`, `activeEntry`) → `C_Traits.GetEntryInfo(config, entry).definitionID` → `C_Traits.GetDefinitionInfo(def).spellID` → the spell's name. The result is a map from spell name to `{ rank, maxRank }`. When any step is missing or secret, a learned talent still counts as known through `IsSpellKnown` and its rank is `nil` ("rank unreadable" in the report).

### Feature record (`Features.Register`)

```lua
{
  key = "oath",                       -- saved toggle key
  label = "Oath of Light",
  needs = { "oath" },                 -- spell keys; any one known is enough (anyOf) unless needsAll
  events = { "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_FOCUS_CHANGED" },
  view = function(ctx) return rows end,
}
```

`ctx` carries `now`, `combat`, `snapshot`, `settings`, the `Read` module and feature-local state. A row is:

```lua
{ text = "Oath: Tankard 52m", tone = "ok" | "warn" | "cue" | "info", spell = "oath" (icon), cooldown = durationObject? }
```

The gate is a pure function: `Features.Gate(snapshot, settings, context) -> active list, off map { key = reason }`. Reasons are text the report prints: `needs Holy Shock (not learned)`, `off in options`, `HealKit Quick Buff covers party blessings`, `out of an instance`.

### Saved settings (`LightwellDB`, per character)

```lua
{
  schema = 1,
  features = { oath = true, vigil = true, ... },  -- every feature on by default
  sound = false,               -- Oath missing sound (optional, off by default)
  oathWarnMinutes = 5,
  tankName = nil,              -- /lw tank
  illuminationRefundPct = 50,  -- default from Thrall's notes; the tooltip is read first
  sanctifiedMaxPct = 60,       -- default from the brief; the tooltip is read first
  fightMinutes = 8,            -- the "long fight" the mana forecast checks against
  hud = { x = 0, y = -160 },
}
```

Only plain numbers, booleans and strings are written. Nothing read from a secret-capable API is saved (the API lint checks this).

## Features

All features are Paladin-only. On another class the addon registers no event besides `PLAYER_LOGIN`, creates no frame, registers no slash command and prints nothing.

| # | Feature | Shows when | Reads | Rows |
| --- | --- | --- | --- | --- |
| 1 | Oath of Light | Oath known | Group auras by name `Oath of Light` with `HELPFUL\|PLAYER`. Tank from `Group.Tank()`. | `Oath: <name> 52m` (ok). `Oath missing on <tank>` (warn, optional one-shot sound on the change to missing). `Oath <name> 3:59` (warn) under `oathWarnMinutes`. |
| 2 | Light's Vigil | Light's Vigil known | Group auras `Light's Vigil` with `HELPFUL\|PLAYER`. | `Vigil: <name> 22s` and, with Holy Shock known, the cue `Holy Shock <name>: party heal, no cooldown`. Under 8 s the cue is a warn. |
| 3 | Holy Shock | Holy Shock known | `C_Spell.GetSpellCooldown` (plain), else the duration object into a Cooldown sweep, else own-cast timer. | `Holy Shock ready` or `Holy Shock 4s`. With a Vigil up: `next Shock on <name> is free`. |
| 4 | Infusion of Light | Infusion of Light known | Player aura `Infusion of Light`. | `Infusion: Holy Light -1s (12s)` while the buff is up. |
| 5 | Divine Favor, Lay on Hands | each when known | Cooldowns; Forbearance on player. | `Divine Favor ready / 1:12`. `Lay on Hands ready / 41m / Forbearance 0:42`. |
| 6 | Mana forecast | Holy Light known, in combat | Mana via `UnitPower` → `UnitPowerPercent`×max. `GetManaRegen`. Item cooldowns. | `Mana 62% -18/s OOM 3:20` (warn under `fightMinutes`), `Pot 1:12 Rune ready`. |
| 7 | Blessings and aura | any Blessing known | Group auras by Blessing and Greater Blessing names, player aura names. | Out of combat only: `Blessing missing: A, B`, `Blessing low: A 4m`, `No aura`. |
| 8 | Cleanse | Purify or Cleanse known | Group harmful auras by index, `dispelName`. | `Cleanse: Tankard (Magic), Bob (Poison)`. Magic only with Cleanse. |
| 9 | Seal and Judgement | Judgement or any seal known | Player seal aura, Judgement cooldown, target harmful auras `Judgement of *` from player, Sanctified Judgement rank. | `Seal of Wisdom · Judgement 4s · JoW 12s`. |
| 10 | Forbearance | Blessing of Protection, Divine Shield, Divine Protection or Lay on Hands known | `Forbearance` on target, mouseover and player. | `Forbearance on <name>: no BoP / LoH` (warn). |
| 11 | Consumables | in a party or raid instance, out of combat | Player auras, weapon enchant, item counts and cooldowns. | `Missing: Flask, Mageblood, Mana Oil`, `Mana Potion 1:12`. |

### Notes on individual features

- **Main tank** (`Group.Tank()`): the `/lw tank` name when that player is in the group, else the raid member with the `MAINTANK` assignment, else `focus` when it is a friendly group member, else the first member with the `TANK` role. With none, the Oath line shows only who has the Oath.
- **Vigil and Holy Shock.** The client's cooldown is the truth when it is plain. The own-cast fallback starts a 10 s timer on `UNIT_SPELLCAST_SUCCEEDED` for Holy Shock unless `UNIT_SPELLCAST_SENT` named the player who held Light's Vigil at that moment. That is the "Vigil-consuming Holy Shock starts no cooldown" rule. The 10 s is the documented base cooldown and is used only in the fallback.
- **Infusion of Light.** Buff only. The report states: `Infusion of Light: detected by buff (combat log not available to addons on Forever)`.
- **Illumination.** The measured net burn rate already includes every refund that happened. On top of it the report shows the modelled refund per crit: refund % × the current mana cost of Holy Light and Flash of Light. The refund % is read from the Illumination tooltip (`C_TooltipInfo.GetSpellByID`) when it holds a non-zero percent after the word "refund" or "returns". Otherwise it is the `illuminationRefundPct` setting, default 50, labelled in the report as `default (setting)`. A 0 % in the tooltip is treated as a placeholder and ignored.
- **Sanctified Judgement.** The same rule. The tooltip is read for a non-zero percent. Otherwise the setting (default 60 % at max rank) is scaled by rank / maxRank. The report names the source.
- **HealKit.** When HealKit is loaded, its Quick Buff watches party Blessings unless every Blessing slot in `HealKitCharDB.blessings` is `none`. In that case Lightwell checks only the player's own Blessing and aura. HealKit also watches Oath of Light unless `HealKitCharDB.buffsOff["Oath of Light"]` is true. Then Lightwell keeps the Oath time and tank warning (HealKit does not know the tank) but plays no sound. This mirrors Moonwell's `healKitCovers`.
- **Consumables.** Buff names are matched from a list. `Distilled Wisdom` for the flask. `Mana Regeneration` (Mageblood Potion) or any aura with `Mageblood` in its name. Weapon oil is any main-hand temporary enchant from `GetWeaponEnchantInfo`. Potion and rune cooldowns come from `C_Container.GetItemCooldown`. Only in a party or raid instance (`IsInInstance`), only out of combat.

## Unknown reads and the HealKit truth table

Changes from the plan review (Fable, GO WITH CHANGES):

- **Reads have three outcomes.** `Read.Aura` returns `"plain", aura`, `"none"` or `"secret"`. Cooldown, power and item reads return a value or `nil` plus a path tag (`plain`, `secret`, `missing`). A warning (Oath missing, Blessing missing, no aura) fires only on `"none"`. A secret read shows `?` and never warns.
- **What each row shows when its read is secret.**

| Feature | Secret read | Row |
| --- | --- | --- |
| Oath, Vigil, Infusion | aura | `Oath: ?` or the holder's name with the game's sweep from the aura's duration object |
| Holy Shock, Divine Favor, Lay on Hands, Judgement | cooldown | the icon with the game's sweep from `GetSpellCooldownDuration`, no seconds text |
| Mana | power | the cast model (`modelled`) or no row |
| Blessings, Cleanse, Forbearance, Consumables | aura | the member is skipped, and the report counts the skips |

- **Detection is sticky.** A spell seen as known stays known until a plain `false`.
- **Events are registered through pcall.** An event the client lacks (`LEARNED_SPELL_IN_TAB` on a modern build) is listed in the report and changes nothing else.
- **The tank resolver** is `/lw tank`, then focus, then `MAINTANK`, then the `TANK` role, then the last member Oath was on this session.
- **Consumables** remind only for an item you have at least one of in your bags.

HealKit truth table (read at gate time, fields type-checked):

| HealKit | Its data | Blessings (feature 7) | Oath (feature 1) |
| --- | --- | --- | --- |
| not loaded | any | Lightwell checks the group | Lightwell warns, with the optional sound |
| loaded | `HealKitCharDB.blessings` has a slot that is not `"none"`, or no table | HealKit covers the group. Lightwell checks only you. | |
| loaded | every Blessing slot is `"none"` | Lightwell checks the group | |
| loaded | `buffsOff["Oath of Light"] ~= true` | | HealKit watches Oath. Lightwell shows the time and the tank warning, with no sound. |
| loaded | `buffsOff["Oath of Light"] == true` | | Lightwell warns, with the optional sound |
| loaded | `HealKitCharDB` not a table, or a field of the wrong type | treated as "covers", and the report says `HealKit data not recognised` | treated as "watches" |

## Spell and item table

IDs come from the Wowhead Forever links in the saved guides (`wowhead.com/forever/spell=…`). Names are the primary key. IDs are fallbacks.

| Key | Name | IDs |
| --- | --- | --- |
| holyLight | Holy Light | 635, 10329 |
| flash | Flash of Light | 19750, 19943 |
| holyShock | Holy Shock | 20473, 20930, 1311606 (the last two are on Wowhead Forever) |
| vigil | Light's Vigil | 1310911, 1311595 |
| oath | Oath of Light | 1328548 |
| divineFavor | Divine Favor | 20216 |
| layOnHands | Lay on Hands | 633, 10310 |
| divineShield | Divine Shield | 642, 1020 |
| divineProtection | Divine Protection | 498, 5573 |
| bop | Blessing of Protection | 1022, 5599, 10278 |
| purify | Purify | 1152 |
| cleanse | Cleanse | 4987 |
| judgement | Judgement | 20271 |
| seals | Seal of Righteousness 20293, Seal of the Crusader 20308, Seal of Light 20349, Seal of Wisdom 20357, Seal of Fury 20423, Seal of Justice 20164 | |
| blessings | Blessing of Might 19740/25291, Wisdom 19742/25290, Kings 20217, Sanctuary 20911 | |
| greater | Greater Blessing of Might 25916, Wisdom 25918, Kings 25898, Sanctuary 25899 | |
| auras | Devotion 465/10293, Retribution 7294/10301, Concentration 19746, Shadow Resistance 19896, Frost Resistance 19898, Fire Resistance 19900, Sanctity 20218 | |
| talents | Infusion of Light 426065/437063, Illumination 20210, Sanctified Judgement 1311074, Reverence 1310899 | |
| debuff | Forbearance | 25771 |
| items | Major Mana Potion 13444, Demonic Rune 12662, Dark Rune 20520, Flask of Distilled Wisdom 13511, Mageblood Potion 20007, Greater Mageblood Elixir 250341, Brilliant Mana Oil 20748, Lesser Mana Oil 20747 | |

Levels are not used anywhere. Holy Shock (around 30) and Light's Vigil (around 40) appear when the talent is learned.

## Events and redraws

One hidden event frame in `Core.lua`. Each event marks the features that listed it dirty. A redraw runs once on the next `C_Timer.After(0)`. A 1 s `C_Timer.NewTicker` runs only while the HUD shows a time-based row, for countdowns and mana sampling. No `OnUpdate` script.

Events: `PLAYER_LOGIN`, `PLAYER_ENTERING_WORLD`, `SPELLS_CHANGED`, `LEARNED_SPELL_IN_TAB`, `PLAYER_TALENT_UPDATE`, `TRAIT_CONFIG_UPDATED`, `PLAYER_LEVEL_UP`, `UNIT_AURA`, `GROUP_ROSTER_UPDATE`, `PLAYER_FOCUS_CHANGED`, `PLAYER_TARGET_CHANGED`, `UPDATE_MOUSEOVER_UNIT`, `SPELL_UPDATE_COOLDOWN`, `UNIT_SPELLCAST_SENT`, `UNIT_SPELLCAST_SUCCEEDED`, `UNIT_POWER_UPDATE`, `PLAYER_REGEN_DISABLED`, `PLAYER_REGEN_ENABLED`, `ZONE_CHANGED_NEW_AREA`, `UNIT_INVENTORY_CHANGED`, `BAG_UPDATE_COOLDOWN`.

## Frames and input

- `Hud.lua`: one plain `Frame` on `UIParent` with the `TooltipDefaultLayout` nine-slice (Blizzard's tooltip look), font strings in `GameFontNormalSmall` and `GameFontHighlightSmall`, spell icons from `C_Spell.GetSpellTexture`, and plain `Cooldown` frames for sweeps. It never calls `EnableMouse`, so it never takes input. Position comes from the `hud` setting, moved with `/lw move <x> <y>` or the options nudge buttons. There is no drag handle.
- `Window.lua`: Moonwell's report window. A selectable multi-line `EditBox`, Copy, Refresh, Close. It takes the mouse while shown and is listed in `UISpecialFrames` so Escape closes it.
- `Options.lua`: a window with Blizzard `UICheckButtonTemplate` toggles, one per feature, plus the sound toggle and the numeric settings. Shown only by `/lw options`. Closed with Escape or Close.
- CI enforces this with Moonwell's three lints, ported. `tools/mouse_lint.lua` allows input calls only in `Window.lua` and `Options.lua` and bans camera, mouselook, cursor, binding and hook calls everywhere. `tools/api_lint.lua` bans protected actions (`CastSpellByName`, `TargetUnit` and the rest), the combat log, the removed Classic globals, and secret sources written into `LightwellDB`. `tools/kit_lint.lua` bans font file paths, flat colour textures and texture file paths outside the report and options windows.

## Chat and report

- One line at login on a Paladin: `Lightwell ready: /lw`. Nothing else ever prints to chat. Slash command replies go to the report window.
- `/lw` or `/lw report` opens the report. `/lw options` opens options. `/lw tank [name|clear]` sets the tank. `/lw move <x> <y>` moves the HUD. `/lw reset` restores defaults.
- The report holds: the client build, class, the detection snapshot (each spell: known, unknown or secret, with the ID), talent ranks and their source, each feature as `active` or `off: <reason>`, the HealKit coverage, the read paths in use (mana, cooldowns, auras), the runtime-read values against their defaults, and the session notes.

## Tests

busted specs against WoW API stubs (`spec/harness.lua`), loading the real TOC:

- A non-Paladin login creates no frame, no slash command, prints nothing and leaves `LightwellDB` untouched.
- A level-13 Protection Paladin (Holy Light, Seal of Righteousness, Seal of the Crusader, Judgement, Devotion Aura, Blessing of Might, Purify, Lay on Hands, Divine Protection) gets exactly the features those spells allow: seal and Judgement, Lay on Hands status, Blessings, Cleanse (Purify: Poison and Disease only), Forbearance, the mana forecast in combat, consumables in an instance. Oath, Vigil, Holy Shock, Infusion and Divine Favor are off with `not learned` reasons.
- Learning a spell (firing `SPELLS_CHANGED`) brings its feature up without a reload.
- No frame other than the report and options windows has the mouse enabled, after a full session of events.
- One spec per feature for its rows, including the secret-value paths.
- The lints themselves have specs, as in Moonwell.

## Out of scope for v1

- Clicking anything on the HUD. Healing stays on HealKit.
- Reading crits (no combat log).
- Any health-based logic (health is secret on Forever).
