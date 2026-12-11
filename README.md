# Lightwell

Lightwell is a Holy Paladin helper for WoW Forever 1.60.1 (Interface 16001). One small panel in Blizzard's tooltip style shows what a Holy Paladin otherwise tracks by hand. Each line appears only once you have learned its spell, so a level-13 Protection Paladin sees a few lines and a level-60 Holy Paladin sees them all.

Lightwell is display only. It never casts, targets or moves, and the panel never takes a click: clicks and camera drags pass through it to HealKit and the world. Only the report and options windows take the mouse, and only while open.

## What it shows

| Line | Shows when you know | What it says |
| --- | --- | --- |
| Oath of Light | Oath of Light | Who wears your Oath and the time left. Red when the tank has none or under 5 minutes. Optional sound (`/lw sound on`). |
| Light's Vigil | Light's Vigil | Who holds your Vigil, the time left, and a gold `Holy Shock <name>` cue, red in the last 8 s. |
| Holy Shock | Holy Shock | Ready or seconds left. Names the Vigil holder its next Shock is free on. A Vigil Shock starts no cooldown. |
| Infusion of Light | Infusion of Light | The proc while its buff is on you. |
| Divine Favor, Lay on Hands | either | Ready, time left, or blocked by Forbearance. |
| Forbearance | Blessing of Protection, Divine Shield, Divine Protection or Lay on Hands | A warning when your friendly target, your mouseover or you carry Forbearance. |
| Seal and Judgement | Judgement or any seal | Your seal, Judgement's cooldown, your Judgement on the target, and Sanctified Judgement's return. |
| Cleanse | Purify or Cleanse | Who carries a debuff you can dispel, and its type. |
| Mana | Holy Light, in combat | Mana, burn per second, time to OOM against an 8-minute fight, potion and rune timers. |
| Blessings and aura | any Blessing | Out of combat: who has no Blessing, who has under 5 minutes, and whether you run an aura. |
| Consumables | Holy Light, in a party or raid instance, out of combat | A flask, Mageblood or mana oil you carry but have not used, plus potion and rune timers. |

When HealKit's Quick Buff already watches party Blessings, Lightwell checks only you. When HealKit watches Oath of Light, Lightwell keeps the tank warning but plays no sound.

## Commands

- `/lw` or `/lw report` opens the report: the self-check, which spells were detected, which lines run and why the others do not, and where each runtime value came from. Press **Copy**, then Ctrl+C.
- `/lw options` opens a toggle per line, the Oath sound, the fallback numbers and HUD nudges.
- `/lw tank <name>` sets the tank (or target the tank and type `/lw tank`). `/lw tank clear` clears it. Without it, the tank is your focus, then the raid main tank, then the Tank role, then whoever last wore your Oath.
- `/lw move <x> <y>` places the panel relative to the screen centre.
- `/lw set illum|sanctified|fight|oathwarn <n>` sets a fallback number.
- `/lw sound on|off` and `/lw reset`.

The only chat line is `Lightwell ready: /lw` at login. Command replies show on the panel for a few seconds.

## Forever limits

Forever runs the modern client's secret values and gives addons no combat log. Lightwell cannot see crits, so Infusion of Light is read from its buff. A read the client keeps secret shows `?` and never raises a "missing" warning. A cooldown or aura timer Lua may not read is drawn by the game's own sweep on the icon. Talent tooltips can show 0 % placeholders, so the Illumination refund and Sanctified Judgement return are read from the tooltip only when it holds a real number. Otherwise they are settings with labelled defaults: 50 % (Thrall's notes) and 60 % at max rank.

## Install

Copy the `Lightwell` folder into `World of Warcraft\_forever_\Interface\AddOns\`. Each CI run also uploads the folder as an artifact. See [docs/SMOKE-CHECKLIST.md](docs/SMOKE-CHECKLIST.md) for the in-game checks.

## Development

`tools/check.sh` runs what CI runs: luacheck, a Lua 5.1 parse, the mouse, API and kit lints, and the busted specs. Without busted it runs the specs with `tools/spec_runner.lua`. The design is in [docs/design.md](docs/design.md). The lints and the spec harness pattern come from Moonwell, the Priest counterpart.
