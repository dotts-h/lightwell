# Lightwell

Lightwell is a Paladin ability HUD for WoW Forever 1.60.1 (Interface 16001). Every Paladin spell in your spellbook gets an icon at your highest rank, in four groups around your character. Each icon shows its cooldown sweep and numbers, turns red out of range and blue without mana, and glows on a proc. Seals, auras, Blessings and Righteous Fury light up on their own icons while they are on you.

The icons come from your spellbook, not from a list in the addon. A spell you learn at the trainer appears at once, out of combat, without an addon update. A spell the addon does not know yet still gets an icon at the end of its group, and `/lw report` says so.

Lightwell never casts, targets or moves by itself. Your own **left click** on an icon casts that spell, as an action button would: self buffs (seals, auras, Righteous Fury, Blessings) on you, the rest on your target. The right button passes through, so a right-drag turns the camera even when it starts on an icon. Only the small icon buttons take the mouse, plus the settings and report windows while open, and the drag handle while the HUD is unlocked.

## The four groups

The groups sit around a clear zone: a rectangle around your character and the mob in front of it, which no Lightwell frame ever covers. Clicks and camera drags that start there always reach the game world.

| Group | Where (default) | Holds |
| --- | --- | --- |
| **Buffs** | left, next to the zone | the seals (one icon each), then Righteous Fury and the Blessings of Might, Wisdom and Kings |
| **Auras** | left, outside Buffs | Devotion, Retribution, Concentration and the resistance auras |
| **Heals** | right, next to the zone | Holy Light, Flash of Light, Holy Shock, Divine Favor, Light's Vigil, Oath of Light |
| **Utilities, Guard** | right, outside Heals | Divine Protection, Divine Shield, Blessing of Protection, Lay on Hands, Purify or Cleanse, Blessing of Freedom, Blessing of Sacrifice, Divine Intervention, Redemption |
| **Utilities, Strike** | under the zone | Judgement, Holy Strike, Consecration, Holy Shield, Exorcism, Hammer of Wrath, Holy Wrath, Hammer of Justice, Turn Undead |

The mana tracker (Holy, in combat) and the consumables tracker sit right of the Strike line. Out of combat the HUD fades to 40%. It comes back to full opacity in combat, with an attackable target, or for one icon on its proc, its buff warning or the mouse. The group labels show out of combat only.

The HUD follows the camera. Zoomed in or indoors, the zone and the groups spread out and the icons grow a little, but never past the chat, the quest tracker or the action bars. In combat nothing secure moves. A spell learned mid-fight appears at once, display-only, and gets its button when the fight ends.

## Settings

`/lw` opens the settings window. It opens on the left and remembers where you drag it. The game's Options > AddOns list has a short **Lightwell** entry with a button that opens it.

- **Spells:** a check box per spell you know. Clear one to hide that icon, for every rank. **Show all** brings them back.
- **Display:** out-of-combat opacity (30% to no fade), icon size (70% to 140%), group labels, camera zoom follow, left-click casts, and the per-feature switches, text panel, Oath sound and fallback numbers.
- **Layout:** each group on the **Left**, **Right** or **Under** your feet (a side holds three groups, under holds two), the space between groups, the clear zone size, the position (with **Unlock to drag**, **Center** and 10 u nudges) and **Reset layout**.
- **Profiles:** one shared profile, or a separate profile for each spec. The spec is Auto (from your talent points), Protection or Holy. **Copy the shared profile into this spec** and **Reset this profile**.

Every change is saved at once, per character. A change that moves icons, made in a fight, is listed in a red line at the top of the window and applies when the fight ends. Profile operations and unlocking are refused in combat.

## Commands

- `/lw` (or `/lw options`) opens the settings window. `/lw report` opens the self-check report. Press **Copy**, then Ctrl+C.
- `/lw unlock` shows a drag handle beside the clear zone. Drag it to move the HUD, right-click it or type `/lw lock` to lock.
- `/lw scale <0.7-1.4>` sizes the icons. `/lw fade <0.3-1>` or `/lw fade off` sets the out-of-combat opacity.
- `/lw spec auto|prot|holy` picks the spec (`/lw layout` still works).
- `/lw move <x> <y>` moves the HUD relative to the screen centre (default 0, -100). `/lw move text <x> <y>` moves the text panel.
- `/lw zoom on|off`, `/lw click on|off`, `/lw text on|off`, `/lw sound on|off`.
- `/lw tank <name>` (or target the tank and type `/lw tank`), `/lw tank clear`.
- `/lw set illum|sanctified|fight|oathwarn|warnshort|warnlong <n>` and `/lw reset` (the profile in use).

The only chat line is the one at login, for example `Lightwell ready: 15 icons, Protection spec. /lw for settings`. Command replies show near the HUD for a few seconds.

## Forever limits

Forever runs the modern client's secret values, hides your own auras from addons in combat, and gives addons no combat log. A read the client keeps secret never shows as "off": the icon stays lit, a buff keeps its last known state through the fight, and a seal or aura you cast in combat is followed through your cast. Crits cannot be seen, so Infusion of Light is read from its buff. Calls no reference addon uses on this client get a probe line in `/lw report` instead of being relied on.

## Install

Copy the `Lightwell` folder into `World of Warcraft\_forever_\Interface\AddOns\`. Each CI run also uploads the folder as an artifact. Round 4 adds files, so restart the game client after updating (a `/reload` does not load new files). See [docs/SMOKE-CHECKLIST.md](docs/SMOKE-CHECKLIST.md) for the in-game checks.

## Development

`tools/check.sh` runs what CI runs: luacheck, a Lua 5.1 parse, the mouse, API and kit lints, and the busted specs. Without busted it runs the specs with `tools/spec_runner.lua`. `tools/ranks.py` regenerates `tools/ranks.txt`, the rank lists `Lightwell/Families.lua` must match. The round 4 design is in [docs/DESIGN-R4.md](docs/DESIGN-R4.md), the HUD notes in [docs/hud-design.md](docs/hud-design.md), the v1 tracker design in [docs/design.md](docs/design.md). The icon kit, range tint, proc glow, tree reading, lints and spec harness pattern come from Moonwell, the Priest counterpart.
