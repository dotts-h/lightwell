# Lightwell

Lightwell is a Paladin ability HUD for WoW Forever 1.60.1 (Interface 16001). Your abilities sit as icons around your character: the rotation under your feet, your buffs on the left, defence and heals on the right. Each icon shows its cooldown sweep and numbers, turns red out of range and blue without mana, and glows on a proc. Seals, auras, Blessings and Righteous Fury light up on their icons while they are on you.

An icon appears once you have learned its spell. A level-13 Protection Paladin sees 12 icons, and Consecration, Retribution Aura, Holy Shield and Swift Judgement join as they are learned. With most talent points in Holy, Lightwell switches to the Holy layout, where Oath of Light, Light's Vigil, Holy Shock, Infusion of Light, Forbearance, Cleanse, the mana forecast and consumables all live on icons.

Lightwell is display only. It never casts, targets or moves, and no icon takes a click: clicks and camera drags pass through to HealKit and the world. Only the report and options windows take the mouse, and only while open.

## Layouts

| Group | Protection | Holy |
| --- | --- | --- |
| Under the feet | Seal (your active seal), Judgement, Swift Judgement, Holy Strike, Consecration, Holy Shield, Hammer of Justice | Holy Shock, Holy Light, Flash of Light, Divine Favor, Lay on Hands, Purify or Cleanse, Judgement |
| Left | Righteous Fury and your auras; then your Blessings | Seal; auras; Blessings |
| Right | Divine Protection, Divine Shield, Blessing of Protection, Lay on Hands, Holy Light, Flash of Light, Purify or Cleanse | Oath of Light, Light's Vigil; Divine Shield, Divine Protection, Blessing of Protection, Hammer of Justice, mana, consumables |

Holy shows when Holy has more talent points than Protection and Retribution together. `/lw layout holy` or `/lw layout prot` pins a layout, and `/lw layout auto` goes back to the talent rule. The report says which rule decided.

## What the icons say

- **The Seal icon** shows whichever seal is on you, with its 30-second sweep. It is grey when you have no seal, and shows `?` when the client hides your buffs (unknown, never "missing").
- **Dimmed** (grey, half see-through): the Aura, Blessing or Righteous Fury is not on you. Lit means it is.
- **Orange border:** a family needs attention. No seal in combat, no aura, no Blessing on you out of combat, Righteous Fury off in a group, your Oath running low or off the tank, or a consumable left unused in an instance.
- **Glow** (the game's own proc animation): act now. Infusion of Light on Holy Light and Flash of Light, a free Holy Shock on your Light's Vigil holder (their name is on the icon), a debuff you can Cleanse (with the count), Oath of Light missing on the tank, Light's Vigil under 8 s, mana running out before the fight ends.
- **Grey with a time:** Forbearance blocks Divine Shield, Divine Protection, Blessing of Protection or Lay on Hands.
- **Red:** out of range of your target (or friendly target and mouseover, for helpful spells). **Blue:** not enough mana.
- **Text on an icon:** a seal's last minute, your Judgement's time on the target, the Oath and Vigil time, how many group members lack a Blessing.

When HealKit's Quick Buff already watches party Blessings, Lightwell checks only you. When HealKit watches Oath of Light, Lightwell keeps the tank warning but plays no sound.

## Commands

- `/lw` or `/lw report` opens the report: the layout and why, every icon with its spell ID or why it is hidden, the click-through check, and how each read answered. Press **Copy**, then Ctrl+C.
- `/lw layout holy|prot|auto` picks the layout.
- `/lw text on|off` shows the v1 text lines too (off by default).
- `/lw move <x> <y>` moves the icons relative to the screen centre (default 0, -100). `/lw move text <x> <y>` moves the text panel.
- `/lw options` opens a toggle per feature, the text panel, the Oath sound, the fallback numbers and icon nudges.
- `/lw tank <name>` sets the tank (or target the tank and type `/lw tank`). `/lw tank clear` clears it.
- `/lw set illum|sanctified|fight|oathwarn <n>`, `/lw sound on|off` and `/lw reset`.

The only chat line is the one at login, for example `Lightwell ready: 12 icons, prot layout. /lw report`. Command replies show near the HUD for a few seconds.

## Forever limits

Forever runs the modern client's secret values and gives addons no combat log. A read the client keeps secret never shows as "off": the icon stays lit, and the range answer goes to the game's own red wash, which only the engine can read. Crits cannot be seen, so Infusion of Light is read from its buff. Talent tooltips can show 0 % placeholders, so the Illumination refund and Sanctified Judgement return are read from the tooltip only when it holds a real number, and otherwise use labelled defaults.

## Install

Copy the `Lightwell` folder into `World of Warcraft\_forever_\Interface\AddOns\`. Each CI run also uploads the folder as an artifact. See [docs/SMOKE-CHECKLIST.md](docs/SMOKE-CHECKLIST.md) for the in-game checks.

## Development

`tools/check.sh` runs what CI runs: luacheck, a Lua 5.1 parse, the mouse, API and kit lints, and the busted specs. Without busted it runs the specs with `tools/spec_runner.lua`. The HUD design is in [docs/hud-design.md](docs/hud-design.md), the v1 tracker design in [docs/design.md](docs/design.md). The icon kit, range tint, proc glow, tree reading, lints and spec harness pattern come from Moonwell, the Priest counterpart.
