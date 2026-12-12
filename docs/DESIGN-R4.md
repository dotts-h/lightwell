# Lightwell round 4 design: auras, buffs, heals and utilities, filled from your spellbook

Status: design only. No addon code changes in this round. Branch `design/r4`, cut from `feat/v1` at `f8655d6`.

## Why this round exists

Horia tested Lightwell 2.1.0 at level 13 (Human Paladin, Protection, leveling) on 12 Dec 2026. He wrote "this did not update with my new spells these are hardcoded there", about the right-hand column of five icons. Then he asked for the HUD to split "auras vs buffs vs heals vs utilities better".

This document does two things.

1. It names the code that keeps the column fixed.
2. It replaces the two hand-written layouts with four groups that fill themselves from the spellbook, at the highest rank you know, as you level.

Mockups are in `docs/mockups/`. The HTML next to each PNG runs the planner rules from this document, so the pictures follow the rules rather than a hand placement.

## Diagnosis: the column is a fixed list of keys

The right column cannot change because it is a fixed list of keys. Detection works. The layout never asks about any spell outside that list.

**The list.** `Lightwell/Layout.lua:64-75` defines `Layout.LAYOUTS`. The Protection right flank is `Lightwell/Layout.lua:68`.

```lua
right = { { "divineProtection", "divineShield", "bop", "layOnHands", "holyLight", "flash", "purify", "cleanse" } },
```

`Layout.Visible` (`Layout.lua:163-178`) keeps the keys of that list that `Layout.Hidden` (`Layout.lua:120-139`) calls known, and nothing else. At level 13 the five known keys are Divine Protection, Blessing of Protection, Lay on Hands, Holy Light and Purify. Those are the five icons in his screenshot. A spell reaches the screen only if it has a key in `Spells.LIST` (`Lightwell/Spells.lua:12-63`) and that key is written into a layout list. The asserts at `Layout.lua:89-103` enforce exactly that.

**What he learned that has no slot.** From the Wowhead Forever trainer data (table in [Spell families](#spell-families-the-data-that-replaces-the-layouts)):

| Level | Learned | Why the HUD shows nothing new |
|---|---|---|
| 10 | Seal of Fury rank 1 (1311649, a Forever seal) | Every seal folds into the one `seal` tracker icon (`Layout.lua:16`, `:66`). The icon shows only the seal that is up, and its click casts only that seal (`Icons.lua:142-151`). |
| 12 | Redemption rank 1 (7328) | There is no `redemption` key in `Spells.LIST`. No table names it, so no layout can draw it. |
| 12 | Holy Strike rank 2 (678), Seal of the Crusader rank 2 (20162), Blessing of Might rank 2 (19834) | A rank never changes an icon. The icon is per spell name, the art is the same for every rank, and the click casts the rank-free name (`Icons.lua:153-164`). The rank shows only in the report. |

**What is not the cause.**

- *Missing events.* `Core.DETECT_EVENTS` (`Core.lua:38-45`) re-runs `Spells.Detect` on `SPELLS_CHANGED`, `LEARNED_SPELL_IN_SKILL_LINE`, `PLAYER_LEVEL_UP` and the talent events (`Core.lua:232-233`), and `redrawSoon` follows. `LEARNED_SPELL_IN_TAB` is registered through `pcall` (`Core.lua:262-272`), and round 3 found the client refuses it. `SPELLS_CHANGED` covers that loss.
- *A level gate.* No code reads the player's level.
- *Name detection missing ranks.* `detectOne` (`Spells.lua:136-174`) asks `C_Spell.GetSpellInfo(name)` first, and that call answers with the highest known rank. The rank-ID lists are incomplete, though. Holy Light lists 10329 and 635 but not 639, 647, 1026, 1042, 3472, 10328 or 25292. Lay on Hands lacks 2800. Flash of Light lacks 19939 to 19942. The three resistance auras list only their top rank. The name lookup hides those gaps out of combat. In combat the cast's spell ID is the only signal (round 3), so an unlisted rank is not matched there. HealKit also warns that "right after login the game can answer a spell's name with its Rank 1 for a moment" (`_ref/addons/HealKit/Bindings.lua:731-733`).

**Root cause, in one sentence.** The set of icons is written by hand in two places (`Spells.LIST` and `Layout.LAYOUTS`), so any spell the author did not list is dropped without a trace, and the hand-written seal tracker hides seals by design.

## What changes for Horia

- Every castable Paladin spell in your spellbook gets an icon in one of four groups, at your highest rank. A new spell from the trainer appears at once, out of combat, without an addon update.
- Each seal and each aura is its own icon. You click the seal or aura you want, and the one that is up is lit with its timer.
- The groups sit in fixed places around a clear zone around your character, which no Lightwell frame ever covers. **Buffs** and **Auras** are on your left, **Heals** and the friendly **Utilities** are on your right, and the Utilities you aim at an enemy are in a strip under the zone.
- Out of combat the HUD fades to 40%. In combat, with an attackable target, or when an icon needs you, it is at full opacity. `/lw fade` and `/lw scale` tune it.
- A spell with no group is listed in `/lw report`. Nothing is dropped without a line saying so.

## Mockups

Each PNG is a full 1920x1080 frame of a typical Forever screen: unit frames top left, minimap and quest tracker top right, chat bottom left, two action bars at the bottom, the character at the default zoom, and a mob with its nameplate in front. The dashed blue outline is the clear zone. Headless Chrome renders each PNG from the HTML next to it. `docs/mockups/hud.js` places the icons with this document's rules, at true size (1 u = 1.406 px): the zone, groups packed outward from it, pitch = icon + 4 u, the Strike strip under the zone, the trackers right of it, and the fit that scans the spread down until everything is inside the safe box. The icon names are drawn on the icons for the mockup. In game they show in the tooltip. The dashed gold outlines are mockup notes. In game only the group labels show, and only out of combat.

| State | Image |
|---|---|
| Level 13 Protection, out of combat: faded to 40%, one icon at full opacity because its buff is about to run out | ![Level 13 Protection, out of combat](mockups/r4-level13-prot.png) |
| Level 13 Protection, in combat: full opacity, labels hidden | ![Level 13 Protection, in combat](mockups/r4-level13-prot-combat.png) |
| Level 13 Protection, zoomed in to 3 yd, in combat: the fit stops at spread 1.44 | ![Level 13 Protection, zoomed in](mockups/r4-level13-prot-zoomed-in.png) |
| Level 30 Protection, out of combat with an attackable target: full opacity | ![Level 30 Protection](mockups/r4-level30-growth.png) |
| Level 60 Holy, in combat, with the mana tracker | ![Level 60 Holy](mockups/r4-holy-60.png) |

## The four groups

### Group membership rules

| Group | Holds | Rule |
|---|---|---|
| **Auras** | Devotion, Retribution, Concentration, Shadow Resistance, Frost Resistance, Fire Resistance Aura (Sanctity Aura flagged) | Party auras, one active at a time. All known auras are shown, so a click switches aura. |
| **Buffs** | The seals, Righteous Fury, Blessing of Might, Wisdom and Kings (Blessing of Light flagged) | Buffs you keep on yourself. The Greater Blessings have no icon of their own. They light their base Blessing's icon, as `Auras.Covers` does today. |
| **Heals** | Holy Light, Flash of Light, Holy Shock, Divine Favor, Light's Vigil, Oath of Light | Spells you cast again and again on a friend. |
| **Utilities** | Two strips, split by who you aim at. **Strike** (enemy): Judgement, Swift Judgement, Holy Strike, Consecration, Holy Shield, Exorcism, Hammer of Wrath, Holy Wrath, Repentance, Hammer of Justice, Turn Undead. **Guard** (friend or self): Divine Protection, Divine Shield, Blessing of Protection, Lay on Hands, Purify or Cleanse, Blessing of Freedom, Blessing of Sacrifice, Divine Intervention, Redemption. | Cooldowns and situational spells. |

**Lay on Hands goes in Utilities (Guard), not Heals.** It is an emergency button with a cooldown of about an hour, it drains all your mana, and it shares Forbearance with Divine Protection, Divine Shield and Blessing of Protection. In the Guard strip the four Forbearance spells sit together, so one grey Forbearance state reads across one strip. The Heals group stays the set of spells you weave every fight.

**Why the brief's Utilities group has two strips.** The brief lists Judgement and Hammer of Justice next to Divine Protection and Blessing of Protection. Those are two jobs. One is hitting the mob in front of you, and the other is saving someone. The attack spells (Holy Strike, Consecration, Exorcism and the rest) were not in the brief's list, and they belong with Judgement. The strip is data. Each Utilities family carries `strip = "strike"` or `strip = "guard"`. It is a field of its own, apart from `aim`, because Consecration, Holy Shield and Holy Wrath belong in Strike but have no target to tint range against (Fable R4 W3). Both strips carry the label **Utilities** in the HUD.

**Holy Shock heals and harms.** It goes in Heals because the Holy player takes it for healing. A Protection player never has it.

**Blessing of Protection, Freedom and Sacrifice** are Blessings by name, but you cast them on someone else for a few seconds. They go in Guard, not Buffs. Only the long Blessings you keep up go in Buffs.

### Expected contents

These come from the family table below and the trainer levels on Wowhead Forever. The HUD never reads a level. The tables only show what the spellbook will hold.

**Level 13 Protection (now).** 15 icons. Today he has 12.

| Group | Icons, in slot order (rank) |
|---|---|
| Auras | Devotion Aura (2) |
| Buffs | Seal of Righteousness (2), Seal of the Crusader (2), Seal of Fury (1) │ Righteous Fury, Blessing of Might (2) |
| Heals | Holy Light (2) |
| Utilities, Strike | Judgement, Holy Strike (2), Hammer of Justice (1). Swift Judgement too, if he took that talent. |
| Utilities, Guard | Divine Protection (1), Blessing of Protection (1), Lay on Hands (1), Purify, Redemption (1) |

`│` marks a shelf break, explained in [Growth](#growth-slot-order-direction-empty-slots-and-overflow).

**Level 30 Protection (growth).** 28 icons, up to 30 with the Holy Shield and Swift Judgement talents.

| Group | Icons |
|---|---|
| Auras | Devotion Aura (4), Retribution Aura (2), Concentration Aura, Shadow Resistance Aura (1) |
| Buffs | Seal of Righteousness (4), Seal of the Crusader (3), Seal of Fury (3), Seal of Justice, Seal of Light (1) │ Righteous Fury, Blessing of Might (3), Blessing of Wisdom (2), Blessing of Kings |
| Heals | Holy Light (5), Flash of Light (2) |
| Utilities, Strike | Judgement, Holy Strike (4), Consecration (2), Exorcism (2), Hammer of Justice (2), Turn Undead (1). Holy Shield and Swift Judgement if talented. |
| Utilities, Guard | Divine Protection (2), Blessing of Protection (2), Lay on Hands (2), Purify, Blessing of Freedom, Divine Intervention, Redemption (2) |

**Level 60 Holy.** 39 icons.

| Group | Icons |
|---|---|
| Auras | Devotion Aura (7), Retribution Aura (5), Concentration Aura, Shadow Resistance Aura (3), Frost Resistance Aura (3), Fire Resistance Aura (3) |
| Buffs | Seal of Righteousness (8), Seal of the Crusader (6), Seal of Fury (7), Seal of Justice, Seal of Light (4) │ Seal of Wisdom (3) │ Righteous Fury, Blessing of Might (7), Blessing of Wisdom (6), Blessing of Kings. The Greater Blessings light these three. |
| Heals | Holy Light (9), Flash of Light (6), Holy Shock (4), Divine Favor, Light's Vigil (3), Oath of Light |
| Utilities, Strike | Judgement, Holy Strike (8), Consecration (5), Exorcism (6), Hammer of Wrath (3), Holy Wrath (2), Hammer of Justice (4), Turn Undead (3) |
| Utilities, Guard | Divine Protection (2), Divine Shield (2), Blessing of Protection (3), Lay on Hands (3), Cleanse (replaces Purify), Blessing of Freedom, Blessing of Sacrifice (2), Divine Intervention, Redemption (5) |

Sense Undead is in the book at every level and in no group (see [Spells with no group](#spells-with-no-group-are-traced)).

## Where each group sits

`F` is the feet point, unchanged: `UIParent` CENTER plus the saved offset (`/lw move`, default 0, -100). Units are UI units at zoom factor 1, the same units as `Icons.GROUPS` today. Up is positive y. At 1920x1080 with the default UI scale, `UIParent` is 1365 x 768 u, so 1 u is 1.406 px, and `F` sits at pixel (960, 681), counted from the top left.

The groups sit around a **clear zone**, described in [Out of the mouse's way](#out-of-the-mouses-way). No icon, label or marker is ever placed inside it.

| Group | Anchor | Icon | Pitch | Fills | Capacity |
|---|---|---|---|---|---|
| Buffs | left flank, first column centre x = -248, top slot centre y = +150 | 32 | 36 | down a column of 5, then the next column outward (left); each shelf starts a column | 3 columns |
| Auras | left, outward of Buffs: first column x = (Buffs' outermost used column) - 36 - 20 | 32 | 36 | down 5, then outward | 2 columns |
| Heals | right flank, first column x = +248, top y = +150 | 32 | 36 | down 5, then outward (right) | 2 columns |
| Utilities, Guard | right, outward of Heals: x = (Heals' outermost used column) + 36 + 20 | 32 | 36 | down 5, then outward | 3 columns |
| Utilities, Strike | under the clear zone, centred on x = 0, first line centre y = -86 | 36 | 40 | left to right, 8 per line, the next line below (y = -126) | 2 lines of 8 |
| Trackers (mana, consumables) | fixed slots right of the zone, below it: x = +250 (mana) and +290 (consumables), y = -86 | 36 | 40 | each shown only while a feature shows it | 2 |
| Group labels | flank groups: centred over the group, 12 u above its top slot. Strike: left of its first icon, on the first line's centre | text | | | |

The 24 u between an inner and an outer group's icon edges holds nothing. It is what separates the groups to the eye, together with the label. No frame or backdrop is drawn.

```
            AURAS         BUFFS            . . . . . clear zone . . . . .        HEALS       UTILITIES
           [Fire][Dev ]  [RF  ][SoW ][SoR ] .                             .  [HL  ][LoV ]  [DP  ][Fre ]
                 [Ret ]  [BoM ]      [SotC] .       (nameplate)           .  [FoL ][Oath]  [DS  ][Sac ]
                 [Con ]  [BoW ]      [SoF ] .         (mob)               .  [HSh ]        [BoP ][DI  ]
                 [Shd ]  [BoK ]      [SoJ ] .       (character)           .  [DF  ]        [LoH ][Red ]
                 [Frst]              [SoL ] .                             .                [Cle ]
x:         -412  -376    -320  -284  -248   -224         F(0,0)         +224  +248  +284   +340  +376
                                            . . . . . . . . . . . . . . . .
                        UTILITIES  [Jud ][HStr][Cons][Exo ][HoW ][HWr ][HoJ ][TU  ]  [mana][cons]
```

The sketch is the level 60 Holy state. Columns fill from the zone outward. Inside a column, slots fill from the top down. The Strike strip is centred under the zone.

**Footprint at 1920x1080, default zoom.** These are pixel positions from the top left, computed from the table above.

| Item | Pixels | Share |
|---|---|---|
| Clear zone | x 645 to 1275, y 217 to 765: 630 x 548 px | 51% of the screen height, 33% of its width |
| Flank columns | top slot centre y 470, fifth slot centre y 673, lowest icon edge y 695 | |
| Inner columns (Buffs, Heals) | centres x 611 and 1309; their inner edges sit 8 u (11 px) outside the zone | |
| Level 13: outermost icons | Auras edge x 460, Guard edge x 1410 | the HUD spans 50% of the width |
| Level 60 Holy: outermost icons | Auras edge x 358, Guard edge x 1511 | 60% of the width |
| Strike strip | line 1 centre y 802, line 2 centre y 858, lowest edge y 883 | |
| Default action bars (two rows) | top edge about y 955 | the Strike strip stays 70 px above them |

Today's ring, for comparison, puts the inner columns 146 px from the character's centre line and the flank tops 239 px above the feet. That is right where you click your target and start a camera drag.

**Sizes, zoom and the safe box.** The table above is the default state: spread 1, zoom scale 1 and `/lw scale` 1. Three numbers drive every other state, and each does one job (Fable R4 clear-zone review, B1).

- **The spread sizes the zone only.** The zone's edges and the flank top (+150) are multiplied by the zoom spread (1 to 2.2), because a closer camera makes the character bigger.
- **The icon size is** 32 u (flank) or 36 u (Strike) times the zoom scale (1 to 1.3) times `/lw scale`.
- **Every pitch follows the icon size,** never the spread: pitch = icon + 4 u. Between two groups the column centres are one pitch plus 20 u apart, so the icon edges are 24 u apart. The margin from the zone is 8 u.
- **Placement is built so that nothing can overlap,** whatever the three numbers are (Fable R4 clear-zone review, B1 and NB1). The planner places, in this order:
  1. the flank groups, packed outward from the scaled zone's side edges, from the flank top down;
  2. the Strike strip, whose top edge is the lower of two lines: 8 u below the zone's bottom edge, and 4 u below the lowest flank slot. "Slot" means every slot of an open column, filled or not, so a spell that fills a fifth slot later cannot land on the strip (Fable R4 clear-zone review 3, NW1 and NW3);
  3. the trackers, on the first Strike line's y, starting 8 u outside whichever is further right: the zone's right edge or the end of the strip's first line. The strip is always below every flank slot, so the trackers are too.

  Each step reads only the slots placed before it. A step never moves an earlier slot. No icon, label or marker enters the zone. The planner also checks the invariant itself after placing ("no two slots overlap, no slot in the zone") and prints `Layout check: failed <a> over <b>` in the report if it ever breaks. Unit 3 runs that check over every scale.

The planner then fits everything inside a **safe box**. The safe box is `UIParent` minus 200 u on each side (chat on the left, the quest tracker and minimap on the right), 8 u at the top and 100 u at the bottom (the action bars). At 1920x1080 that is pixels x 281 to 1639 and y 11 to 939. Overlap is ruled out by construction, so fitting deals only with the box. A lower spread raises nothing and can push the strip down, so the fit is not monotonic. It therefore scans downward in steps of 0.01 and places everything again at each step, then tests the whole placement against the box. It never solves for one edge (Fable R4 clear-zone review 3, NW2). It works in three stages, and stops at the first value that fits:

1. It lowers the spread, down to 1.
2. It lowers the zoom scale, down to 1.
3. It lowers `/lw scale`, down to 0.7.

The report names what gave way: `Fit: spread 1.44 of 2.11 asked`, or `Fit: /lw scale 1.40 does not fit, used 1.34`. If even 0.7 at spread 1 does not fit (a large `/lw move` offset), the HUD is drawn at that smallest state anyway. It still has no overlap and nothing in the zone, but the screen edge may cut it. The report then says `Fit: does not fit the screen, move the HUD with /lw move` (Fable R4 clear-zone review, NW3). "Everything" means every slot that can fill without a new layout: both tracker slots always, and every slot of each open column and line, filled or not. So a tracker or a spell that appears later never lands outside the box, and a tracker appearing out of combat never changes the fit (Fable R4 NW1). The spread, the zoom scale and `/lw scale` as fitted are all part of the applied record. So a `/lw scale` typed in combat changes nothing on screen until the fight ends (Fable R4 clear-zone review, W1). Unit 3 has specs for the fit and for "no two slots overlap, no slot in the zone" at every scale. The indoor cap (`INDOOR_ZOOM` 6 yd) and `/lw zoom on|off` are unchanged.

Worked example, level 13 at a 3 yd zoom. The zoom asks for spread 2.11 and scale 1.28. Flank icons are then 41 u on a 45 u pitch. The Auras column reaches the safe box's left edge at spread 1.44 (the fit's 0.01 steps), so the zone opens by 44% and the icons grow by 28%. The zoomed-in mockup shows that state.

**Why these places.** The groups pressed most in a fight sit next to the zone: the seals (Buffs) on the left and Heals on the right. The Strike strip is under the zone, close to where the eye follows the target. The rarely pressed groups (Auras, Guard) sit on the outside. All flank icons sit between y 448 and 695 px, level with the character's body. The space above the head, where the target and its nameplate show, stays empty.

**One geometry for both specs.** The Protection and Holy layouts go away. The Holy player gets the same places and different contents, because the spellbook differs. The spec choice (`Layout.Choose`, talents first) stays, but it only feeds the features that already read it: the Righteous Fury warn border in a group, and the mana tracker. Subtracting the second layout removes `Layout.LAYOUTS`, `Layout.Family` and `Layout.First`, and nothing has to keep two lists in step any more.

## Out of the mouse's way

Horia, about the HUD as it is: "I am liking it give or take / I feel it may be too in the way of my mouse." The ring hugs the character, so a click on the mob in front, a click on the ground or a camera drag often starts on an icon. In round 3 a left press on an icon casts and does not orbit the camera.

### The clear zone

The clear zone is a rectangle around the character and the space in front of it. No Lightwell frame of any kind is placed inside it, so every click and drag that starts there reaches the game world.

- **Size in UI units:** x from -224 to +224, y from -60 to +330, relative to `F`. That is 448 x 390 u.
- **At 1920x1080:** 630 x 548 px, from x 645 to 1275 and y 217 to 765. That is **51% of the screen height** and 33% of its width.
- **What it covers at the default zoom:** the character from the feet up, about 300 px of space above its head, and the mob you are fighting with its nameplate.
- **Where the groups sit:** the four flank groups sit left and right of it, from 8 u outside its side edges outward. The Strike strip sits under it, from 8 u below its bottom edge. The trackers sit right of the Strike strip, also below it.
- **With zoom:** the zone grows with the spread, because the character grows on screen. The safe box stops it, and the groups, before they reach the chat, the quest tracker or the action bars.

### The options, weighed

| Option | Verdict | Why | Combat lockdown |
|---|---|---|---|
| **Lower and wider:** groups out on the sides and under the zone, not a tight ring | **Adopted.** This is the main fix. | It removes the cause. Clicks and drags that start near the character no longer land on an icon. The cost is a longer eye movement to Auras and Guard, which are the least pressed groups, so they go outermost. | Positions are secure work: `SetPoint` and `SetScale` on the buttons. They change only in the `layout` job, out of combat. In combat the applied record holds them still, as in [Combat lockdown](#combat-lockdown). Nothing new. |
| **Click-through except the icons he clicks,** with `/lw click off` for all icons | **Kept as it is.** | Round 3 already does this. Only the icon buttons take the mouse, only the left button casts, and the right, middle and side buttons pass through, so a right-drag camera turn works even over an icon. Labels, `+N` markers and trackers never take the mouse. With the clear zone, that leaves one case: a left press on an icon at the edge. `/lw click off` covers anyone who never clicks icons. | `EnableMouse` on a button is blocked in combat. `/lw click` already saves at once and applies when combat ends. **Rejected:** turning the mouse off while the HUD is faded out of combat. A pull can start combat before Lightwell sees `PLAYER_REGEN_DISABLED`, and then the buttons would stay mouse-off for the whole fight. |
| **Scale and opacity settings** | **Adopted:** `/lw scale <0.7-1.4>` (default 1) and `/lw fade <0.3-1>` (default 0.4, `/lw fade off` means 1). Both are also in the options window. | Two settings cover both complaints, size and visual weight. Scale changes the icon size, and every pitch follows the icon size, so the groups pack outward and a bigger icon never enters the zone or overlaps a neighbour. If the scaled HUD does not fit the safe box, the fit lowers the scale and the report says so. | Scale is secure work (`SetScale`, `SetPoint`), so it goes through the `layout` job and, in combat, replies "applies when combat ends". Opacity changes plain frames only, so it applies at once, in or out of combat. |
| **Fade out of combat,** full opacity in combat or on a proc or warning | **Adopted,** with the rules below. | Out of combat the HUD is reference, not a control panel. At 40% it stays readable and stops pulling the eye. In a fight everything is at full opacity, and the out-of-combat exceptions bring back what needs attention. | The fade sets the alpha of plain frames only: each icon's drawing frame (the child of its button), the labels, the `+N` markers and the trackers. It never touches the buttons or the root frame. So it never needs lockdown, and it runs the same in and out of combat. |

**The choice.** Move the groups out of a tight ring into a lower, wider layout around a fixed clear zone. Fade the HUD to 40% out of combat and bring it to full opacity in combat and on warnings. Keep the round 3 click rules, and add `/lw scale` and `/lw fade`. The layout fixes "in the way of my mouse" directly. The fade fixes the visual weight without hiding anything he needs. Neither adds a secure call in combat.

### Fade rules

One pure function, `targetAlpha(widget, now)`, decides the alpha of every faded thing on every draw: each icon's drawing frame, the trackers, the `+N` markers and the labels. Nothing else writes those alphas. While any alpha differs from its target, an `OnUpdate` script on a plain, mouse-off driver frame eases it there (`OnUpdate` on a plain frame is not protected), and the script stops once every alpha has arrived (Fable R4 clear-zone review, NW2). Hover only sets a flag, and the hold after a change is a timestamp checked inside the function, not a timer (Fable R4 clear-zone review, W2).

- **One formula:** alpha = min(state alpha, factor). The state alpha is 1 for a normal icon and 0.5 for a dimmed one (known, not up, or a button waiting to leave the layout in combat). The factor is 1 when the HUD or the icon is "full", and the `fade` value otherwise. So a dimmed icon stays dimmed in combat, and a dead button never looks live (Fable R4 clear-zone review, NW1).
- **Full (1.0) for the whole HUD:**
  - in combat, meaning `Lockdown.InCombat()` is true at the draw (this covers a pull that starts before `PLAYER_REGEN_DISABLED`, and a `/reload` in combat);
  - while you have a living attackable target.
- **Full for one icon, out of combat:**
  - its proc glow is on;
  - its buff timer is in its warn window;
  - the mouse is over it (the `OnEnter` flag; with `/lw click off` the buttons take no mouse, so there is no hover brighten).

  A warn border alone does not lift the fade out of combat. Otherwise "no aura" in town would keep the HUD at full opacity all the time. The border still shows at the idle alpha.
- **Idle:** the factor is `fade`, 0.4 by default, settable from 0.3 to 1. A dimmed "known, not up" icon is min(0.5, 0.4) = 0.4, not the product 0.2. Nothing that casts is ever under 0.3, so no clickable icon is near-invisible (Fable R4 clear-zone review, W3).
- **Timing:** up to full in 0.15 s. Back down only after 3 s with no reason for full, over 0.6 s. The hold applies to every full-to-idle change except hover, so tab-targeting out of combat does not make the HUD pulse, and cooldowns that finish right after a fight stay readable. Hover skips the 3 s hold and ramps down over 0.15 s, so sweeping the mouse across the HUD leaves no trail of bright icons.
- **After a `/reload` out of combat,** the first draw computes the target alpha like any other. Nothing waits for an event.
- **Labels:** hidden in combat. Out of combat they are at a flat 0.5, whatever the fade, because out of combat is when they teach the layout. They never take the mouse.
- `/lw report` gains one line: `Fade: 0.40 idle, now 1.00 (combat)`.

## Growth: slot order, direction, empty slots and overflow

Slot order inside a group is the family's `order` value. Order never depends on level, rank or what was learned first.

1. **Order.** Known families are sorted by `order`. A newly learned spell takes its place in that order. Families after it in the same group move one slot. That happens only when the spellbook changes, which is out of combat at a trainer or on a level-up.
2. **Shelves.** A family may carry a `shelf`. Each new shelf in a group starts a new column, so the seals stay in their own column(s) and Righteous Fury and the Blessings in theirs. Shelves exist only in Buffs today (`seal`, `blessing`).
3. **Direction.** Flank groups fill down a column, then outward, away from the body. The Strike strip fills left to right, centred, then the next line below.
4. **No empty slots inside a group.** An unknown family leaves no gap. Each group takes at least one column even when empty, so an outer group never jumps toward the body.
5. **Outer groups follow inner groups.** Auras start one gap outward of the Buffs' outermost used column, and Guard does the same for Heals. A new column in Buffs moves Auras outward by one column. Nothing ever moves toward the body.
6. **Replacement.** A family with `replaces` takes the other family's slot when both are known. Cleanse takes Purify's slot.
7. **Variants.** A family with `variantOf` has no icon. Its aura state lights the base family's icon. The Greater Blessings use this.
8. **Overflow.** Capacity is counted in columns for a flank group and in lines for Strike, because shelves leave some columns part-empty (Fable R4 N2). Buffs at level 60 Holy already uses all 3 of its columns: 5 seals, then Seal of Wisdom alone, then Righteous Fury and the three Blessings. When the families need more columns or lines than the group has, the group fills every slot it has except the last one. The last slot shows a plain `+N` marker (not a button), where N is the number not drawn. The families with the highest `order` are the ones left out. Each one gets a report line: `Overflow: Buffs needs 4 columns, has 3: not drawn Blessing of Kings, Blessing of Light`. With the Forever spells known today, no group overflows. The closest is Buffs for a Retribution Paladin with Seal of Command. The seven seals take two columns, and Righteous Fury with four Blessings (Blessing of Light included, if it ever becomes trainable) takes the third. An eighth seal still fits in the second column. A sixth family on the Blessing shelf would overflow, and the specs cover that case.

### Spells with no group are traced

The planner reads every spell in the book, not only the ones in the family table. A spell the table does not cover still gets a line in the report.

| Book item | What the HUD does | Report line |
|---|---|---|
| In the family table with `group = "none"` (Sense Undead, the passive talents) | no icon | `No group: Sense Undead 5502 (tracking toggle)` |
| Not in the table, a castable spell on a class line (not General) | one icon per name, at the end of Strike when `C_Spell.IsSpellHarmful` says yes and `IsSpellHelpful` says no, else at the end of Guard | `Unsorted: <name> <spellID>, shown in Guard. Add it to Families.lua` |
| Passive, a future spell, a flyout, or a lower rank | skipped | counted in the `Spellbook:` probe line |

So a spell Forever adds in a patch appears on the HUD without a code change. The report then says it needs a proper group.

## Spell families: the data that replaces the layouts

One table, `Families.lua`, replaces the icon part of `Spells.LIST` and all of `Layout.LAYOUTS`. A row is one spell family. It is all the ranks of one spell, and the HUD draws at most one icon for it.

```lua
-- One row per spell family. No level appears anywhere.
{
  id = "holyLight",            -- stable key, used by features, saved settings and the report
  name = "Holy Light",         -- English name; the client's name comes from C_Spell.GetSpellName(ranks[1])
  ranks = { 635, 639, 647, 1026, 1042, 3472, 10328, 10329, 25292 },  -- lowest first, Wowhead Forever
  group = "heals",             -- "auras" | "buffs" | "heals" | "utilities" | "none"
  aim = "help",                -- "help" | "harm" | nil: the unit the range tint reads; nil = no tint
  strip = nil,                 -- utilities only: "strike" (under the feet) | "guard" (right, outer)
  order = 10,                  -- slot order inside the group (or strip); unique except for replaces rows
  shelf = nil,                 -- buffs only: "seal" | "blessing"
  self = nil,                  -- true: the click casts on you (unit1 = "player")
  replaces = nil,              -- a family id whose slot this one takes when both are known
  variantOf = nil,             -- a family id whose icon this one lights; no icon of its own
  forbearance = nil,           -- true: Forbearance blocks it
  flag = nil,                  -- why the row is doubtful on Forever, printed in the report
}
```

`Icons.Attributes` keeps using the rank-free localized name, so a click always casts the highest rank. `Icons.lua` reads the art, the cooldown and the range from the highest known rank's spell ID. The `ranks` list is for two jobs only. It matches a cast's spell ID in combat, and it is the fallback when the spellbook walk is not available.

The IDs and ranks below come from the Wowhead Forever search pages, saved in `_research/s_*.html` (round 2) and `_research/r4/s_*.html` (this round). `_report/r4/ranks.py` reads them. Its output is in `_report/r4/ranks-r4.txt` (gitignored). The level column is for this document only.

### Auras (`group = "auras"`, `self = true`)

| order | id | name | ranks, lowest first (trainer level) | flag |
|---|---|---|---|---|
| 10 | devotion | Devotion Aura | 465 (1), 10290 (10), 643 (20), 10291 (30), 1032 (40), 10292 (50), 10293 (60) | |
| 20 | retribution | Retribution Aura | 7294 (16), 10298 (26), 10299 (36), 10300 (46), 10301 (56) | |
| 30 | concentration | Concentration Aura | 19746 (22) | |
| 40 | shadowResistance | Shadow Resistance Aura | 19876 (28), 19895 (40), 19896 (52) | |
| 50 | frostResistance | Frost Resistance Aura | 19888 (32), 19897 (44), 19898 (56) | |
| 60 | fireResistance | Fire Resistance Aura | 19891 (36), 19899 (48), 19900 (60) | |
| 70 | sanctity | Sanctity Aura | 20218 | Listed only under "Uncategorized Spells" on Forever, with no trainer. It shows only if the book has it. |

### Buffs (`group = "buffs"`, `self = true`)

No Buffs family has an `aim`. Today Blessing of Might, Wisdom and Kings carry `range = "help"`, which tints them by the distance to a friendly target. Their click casts on you (`unit1 = "player"`), so that tint described a cast that never happens. It is dropped on purpose.

| order | id | name | shelf | ranks (level) | flag |
|---|---|---|---|---|---|
| 10 | sealRighteousness | Seal of Righteousness | seal | 20154 (1), 20287 (10), 20288 (18), 20289 (26), 20290 (34), 20291 (42), 20292 (50), 20293 (58); also 21084 (rank 1) | |
| 20 | sealCrusader | Seal of the Crusader | seal | 21082 (6), 20162 (12), 20305 (22), 20306 (32), 20307 (42), 20308 (52) | |
| 30 | sealFury | Seal of Fury | seal | 1311649 (10), 1311656 (18), 20163 (26), 20419 (34), 20421 (42), 20422 (50), 20423 (58) | Forever's tank seal |
| 40 | sealJustice | Seal of Justice | seal | 20164 (22) | |
| 50 | sealLight | Seal of Light | seal | 20165 (30), 20347 (40), 20348 (50), 20349 (60) | |
| 60 | sealWisdom | Seal of Wisdom | seal | 20166 (38), 20356 (48), 20357 (58) | |
| 70 | sealCommand | Seal of Command | seal | 20375 (talent), 20915 (30), 20918 (40), 20919 (50), 20920 (60) | Retribution talent |
| 80 | righteousFury | Righteous Fury | blessing | 407627 (1), 25780 (10) | Two Forever IDs, not ranks |
| 90 | might | Blessing of Might | blessing | 19740 (4), 19834 (12), 19835 (22), 19836 (32), 19837 (42), 19838 (52), 25291 (60) | |
| 100 | wisdom | Blessing of Wisdom | blessing | 19742 (14), 19850 (24), 19852 (34), 19853 (44), 19854 (54), 25290 (60) | |
| 110 | kings | Blessing of Kings | blessing | 20217 (20) | |
| 120 | light | Blessing of Light | blessing | 26650 | Only "Uncategorized", level 60, no trainer source. It shows only if the book has it. |
| | greaterMight | Greater Blessing of Might | | 25782 (52), 25916 (60) | `variantOf = "might"` |
| | greaterWisdom | Greater Blessing of Wisdom | | 25894 (54), 25918 (60) | `variantOf = "wisdom"` |
| | greaterKings | Greater Blessing of Kings | | 25898 (60) | `variantOf = "kings"` |

### Heals (`group = "heals"`, `aim = "help"`)

| order | id | name | ranks (level) | flag |
|---|---|---|---|---|
| 10 | holyLight | Holy Light | 635 (1), 639 (6), 647 (14), 1026 (22), 1042 (30), 3472 (38), 10328 (46), 10329 (54), 25292 (60) | Forever also lists 1313348 to 1313352 with no rank and no source. They are not matched. |
| 20 | flash | Flash of Light | 19750 (20), 19939 (26), 19940 (34), 19941 (42), 19942 (50), 19943 (58) | Forever lists 412020 at level 1 and 1313342 to 1313346 with no source. They are not matched. |
| 30 | holyShock | Holy Shock | 1311606 (talent, 30), 20473 (40), 20929 (48), 20930 (56) | Holy talent |
| 40 | divineFavor | Divine Favor | 20216 (talent) | `aim = nil`, cast on yourself |
| 50 | vigil | Light's Vigil | 1310911 (talent, 40), 1311590 (50), 1311595 (60) | Forever Holy talent |
| 60 | oath | Oath of Light | 1328548 (talent) | Forever Holy talent |

### Utilities (`group = "utilities"`)

| order | id | name | strip | aim | ranks (level) | flag |
|---|---|---|---|---|---|---|
| 10 | judgement | Judgement | strike | harm | 20271 (4) | |
| 15 | swiftJudgement | Swift Judgement | strike | harm | 1310994 (talent) | Forever talent |
| 20 | holyStrike | Holy Strike | strike | harm | 679 (6), 678 (12), 1866 (20), 680 (28), 2495 (36), 5569 (44), 10332 (52), 10333 (60) | |
| 30 | consecration | Consecration | strike | none | 26573 (20), 20116 (30), 20922 (40), 20923 (50), 20924 (60) | |
| 40 | holyShield | Holy Shield | strike | none | 20925 (talent), 20927 (40), 20928 (50), 1239570 (60) | 20925 is the Classic rank 1. It is not on the Forever search page. |
| 50 | exorcism | Exorcism | strike | harm | set A: 879 (20), 5614 (28), 5615 (36), 10312 (44), 10313 (52), 10314 (60). Set B: 415068 to 415073, same levels. | Forever lists both sets. They are two separate `ranks` lists, never interleaved. The report probe shows which set the book holds. |
| 60 | hammerOfWrath | Hammer of Wrath | strike | harm | 24275 (44), 24274 (52), 24239 (60) | The IDs run backwards on Forever. Rank 1 is 24275. |
| 70 | holyWrath | Holy Wrath | strike | none | 2812 (50), 10318 (60) | |
| 75 | repentance | Repentance | strike | harm | 20066 (talent) | Retribution talent |
| 80 | hammer | Hammer of Justice | strike | harm | 853 (8), 5588 (24), 5589 (40), 10308 (54) | |
| 90 | turnUndead | Turn Undead | strike | harm | 2878 (24), 5627 (38), 10326 (52) | |
| 110 | divineProtection | Divine Protection | guard | self | 498 (6), 5573 (18) | `forbearance` |
| 120 | divineShield | Divine Shield | guard | self | 642 (34), 1020 (50) | `forbearance` |
| 130 | bop | Blessing of Protection | guard | help | 1022 (10), 5599 (24), 10278 (38) | `forbearance` |
| 140 | layOnHands | Lay on Hands | guard | help | 633 (10), 2800 (30), 10310 (50) | `forbearance` |
| 150 | purify | Purify | guard | help | 1152 (8) | |
| 150 | cleanse | Cleanse | guard | help | 4987 (42) | `replaces = "purify"`, so it shares the order |
| 160 | freedom | Blessing of Freedom | guard | help | 1044 (18) | |
| 170 | sacrifice | Blessing of Sacrifice | guard | help | 6940 (46), 20729 (54) | |
| 180 | divineIntervention | Divine Intervention | guard | help | 19752 (30) | |
| 190 | redemption | Redemption | guard | help | 7328 (12), 10322 (24), 10324 (36), 20772 (48), 20773 (60) | out of combat only |

In the aim column, `self` means `aim = nil` and `self = true`, and `none` means `aim = nil`.

### No group (`group = "none"`)

| id | name | ranks | why |
|---|---|---|---|
| senseUndead | Sense Undead | 5502 | A minimap tracking toggle, not a spell you press in a fight. It is listed in the report. |
| warhorse | Summon Warhorse | 13819, 1279399 (40) | A mount. Forever lists it under mounts, with a second ID. Kept off the HUD so it never lands in Guard as an unsorted spell (Fable R4 W7). |
| charger | Summon Charger | 23214 (60) | A mount, as above. |
| infusion, illumination, sanctified, reverence | the passive talents features read | as in `Spells.LIST` today | Passive, read by features only. The walk skips passives, so these keep today's `Read.TalentRanks` and per-family check (Fable R4 W5). |

The rows with `replaces` or `variantOf`, and the `none` rows, are exempt from the unique-order rule (Fable R4 N1).

### Dropped: not on Forever

The Wowhead Forever search finds no Paladin spell with these names (`_research/r4/s_*.html`). Each has a row today, or is a Classic spell a reader would expect.

| Name | Today | Action |
|---|---|---|
| Blessing of Sanctuary (20911) | `Spells.LIST` key `sanctuary`, source "classic" | drop |
| Greater Blessing of Sanctuary (25899) | `Spells.LIST` key `greaterSanctuary`, source "classic" | drop |
| Blessing of Salvation | not in Lightwell | not added |
| Greater Blessing of Light, Greater Blessing of Salvation | not in Lightwell | not added |

## How the groups are filled

### The spellbook walk

`Book.Read()` returns a list of known families and a probe record. It is a pure read, and it runs on the events in [Refresh events](#refresh-events), never per frame. It walks the book the way HealKit's cooldown catalogue and Huntledge's `scanBook` do on this client.

1. For each skill line from `C_SpellBook.GetNumSpellBookSkillLines()`, read `C_SpellBook.GetSpellBookSkillLineInfo(line)`. Skip a line with `shouldHide`.
2. For each slot from `itemIndexOffset + 1` to `itemIndexOffset + numSpellBookItems`, read `C_SpellBook.GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Player)`.
3. Skip the item when it is passive (`isPassive`), when its `itemType` is not `Enum.SpellBookItemType.Spell` (a future spell or a flyout), or when `C_SpellBook.IsSpellBookItemLowRank(slot, bank)` answers true or a secret. Skipping flyouts matters on Forever. HealKit notes "the paladin's Blessings flyout lists every blessing, learned or not" (`BuffHelper.lua:237`).
4. Map the item to a family by its `spellID` (every rank ID of every family), else by its name (the client's name for the family). Keep the highest rank per family, by its position in `ranks`.
5. Read the rank number from `item.subName` ("Rank 3"), as HealKit's `ranksOf` does.
6. An item that maps to no family and is not on the first line becomes an unsorted entry. Unsorted entries are deduplicated by name, keeping the last slot, so every rank of an unlisted spell makes one icon at most (Fable R4 W7). The first line is taken to be General by position only. The probe prints every line's name, so a different order shows at once (Fable R4 N4).
7. An item matched by name whose ID is in no `ranks` list (Forever's unranked Holy Light IDs 1313348 and up, for example) joins the cast-match set for this session, and the report prints `Unlisted rank: Holy Light 1313348`. It becomes the icon's ID only under the rule in "Which ID an icon uses" below. Each Exorcism set is its own list, so "highest by position" is always defined inside one list (Fable R4 W4).

The walk works the same whether the game's "show all spell ranks" option is on or off. With the option on, the low ranks are skipped by step 3. With it off, the book lists only the highest rank.

**What decides "known".** A family is known when the walk finds it **or** today's per-family check finds it (Fable R4 B1). The per-family check is `detectOne` (`Spells.lua:136-174`). It tries the name lookup, then every rank ID highest first through `C_SpellBook.IsSpellKnown`. For a granted spell that reads not known, it then calls `C_SpellBook.FindSpellBookSlotForSpell(id, false, false, false)` in `pcall`, exactly as HealKit `BuffHelper.lua:238-240` does. The last three arguments keep flyouts out of that search, because the Blessings flyout lists every Blessing, learned or not (Fable R4 NW3).

**Which ID an icon uses** (Fable R4 NW4):

- When the walk found the family, the walk's ID wins. Just after login, the name lookup can answer Rank 1 while the book already holds rank 2.
- An ID in no `ranks` list wins only when no listed rank of the family is in the book. Otherwise it only joins the cast-match set. So Flash of Light 412020 never replaces a real rank 6.
- A match-only `extra` ID (Seal of Righteousness 21084, as in `Spells.LIST` today) is never "highest by position". It only matches casts. The walk adds what the check cannot see: unsorted spells, the exact rank, and the rank text. The walk alone never removes a family. A family leaves only when the walk was plain and non-empty and the per-family check also says no. This matters on Forever because the Blessings may sit only in a flyout, which the walk skips. Nothing shows that they also exist as plain spell items, and the per-family check finds them either way. The probe line lists the flyout's spells so the first report settles it.

**Fallback.** When any of the three skill-line calls is missing or throws, only the per-family check runs. The report says `Spellbook: unreadable, used rank IDs`. Unsorted spells cannot be found on that path, and the report says so too.

**Sticky known.** A family seen as known stays known until a plain read says it is not, as `detectOne` does today (`Spells.lua:166-169`). A secret or failed read never removes an icon. A walk that reads 0 items (spell data not loaded yet at `PLAYER_LOGIN`) counts as not plain, so it removes nothing.

**Unsorted icons.** An unsorted spell gets a family record made at run time: key `"u" .. spellID`, the group and strip from the helpful and harmful test, order 1000 plus its book slot, and `aim` from the same test. The painter and the report treat it like any other family (Fable R4 N3).

### Refresh events

| Event | Use | Evidence on this client |
|---|---|---|
| `PLAYER_LOGIN` | first walk | Lightwell `Core.lua:466` |
| `PLAYER_ENTERING_WORLD` | walk again (the spell data may have been half loaded at login) | Lightwell `Core.lua:239-243` |
| `SPELLS_CHANGED` | the main signal: a spell learned, a rank trained, a talent changed | Moonwell `Buffs.lua:805`, `Cast.lua:700`; HealKit `Bindings.lua:272`, `BuffHelper.lua:1904`; Shapeledge `Shell.lua:763` |
| `LEARNED_SPELL_IN_SKILL_LINE` | the same, earlier | Shapeledge `Shell.lua:763`, `:829` |
| `PLAYER_LEVEL_UP` | the same | Moonwell `Cast.lua:700`; Shapeledge `Shell.lua:763` |
| `PLAYER_TALENT_UPDATE`, `TRAIT_CONFIG_UPDATED` | a talent spell learned or unlearned | Lightwell `Core.lua:42-43`; Shapeledge `Shell.lua:764` |
| `LEARNED_SPELL_IN_TAB` | **not used** | No reference addon registers it. Round 3 found the client refuses it. Lightwell drops it from the list and keeps the probe line. |

The events are coalesced. A burst of events within 0.2 s (one trainer visit fires several) makes one walk. HealKit waits 0.2 s after `SPELLS_CHANGED` for the same reason (`Bindings.lua:304`).

## What each icon keeps from round 3

Nothing in the painter's per-icon behaviour changes. Only where the icon sits and which icons exist change.

| Behaviour | How it stays |
|---|---|
| **Click-to-cast** | Each family icon is one `SecureActionButtonTemplate` button from the same `newButton` factory. `type1 = "spell"`, `spell1` is the rank-free localized name, `unit1 = "player"` for `self` families, `useOnKeyDown = false`. Only the left button casts. Right, middle and side buttons pass through. `/lw click off` turns every button's mouse off. |
| **Seals** | Each seal is its own button that casts that seal. The old Seal tracker and its `castKey` special case go away. A seal swap in combat now works by click, because each button already holds its own seal. |
| **Cooldown sweep and numbers** | The client's cooldown for the highest rank's spell ID, with the client's countdown numbers. The GCD alone shows nothing. |
| **Buff timers** | Seals, auras, Righteous Fury and the long Blessings take their sweep and their text (`59`, `1:30`, `12m`) from the `Auras.lua` record. The text turns warn-red in the last 10 s, or the last 60 s for a buff of 5 minutes or more. |
| **Lit and missing** | The active seal or aura is lit and the others in its set are dimmed (desaturated, alpha 0.5). The warn border goes on the first icon of a set that needs a buff: no seal in combat, no aura, no long Blessing, or no Righteous Fury in a group with the Protection spec. |
| **Last-known aura state in combat** | Forever hides player auras from addons in combat. `Auras.lua` keeps one record per set (seal, aura, Righteous Fury, each Blessing with its Greater), fed by a plain read while open, the `UNIT_AURA` payload, your own `UNIT_SPELLCAST_SUCCEEDED` spell ID, and finally the last known state. A hidden read never turns a buff off. The cast match uses each family's full `ranks` list, which this design completes. |
| **Range and mana tints** | `aim` gives the range unit, as `range` does today. |
| **Forbearance** | `forbearance` families grey out with the Forbearance time. All four sit in Guard. |
| **Zoom** | `GetCameraZoom` polled every 0.1 s, the indoor cap, `/lw zoom on|off`. Spread and scale apply to every offset from `F` (icons, `+N` markers, labels). |
| **Click-through** | Only the icon buttons take the mouse, and only the left button. Labels and `+N` markers are plain `FontString`s on the mouse-off root, read back by the existing `mouseOff` walk. |

### Group labels

Each group has a small label: **AURAS**, **BUFFS**, **HEALS** and **UTILITIES** (on both strips). It uses `GameFontNormalSmall` at alpha 0.5. Labels show out of combat and hide in combat. In a fight they are noise, and outside one they teach the layout. Hiding a `FontString` is allowed in combat, so this needs no lockdown work.

## Combat lockdown

The rules from round 3 stay. In combat the client blocks Show, Hide, SetPoint, SetScale, SetAttribute and the mouse calls on a protected frame and its parents. All secure work goes through `Lockdown.Run(name, fn)`. One job per name, the last write wins, and the jobs run once on `PLAYER_REGEN_ENABLED`.

What this design adds:

1. **A learn event in combat** (a talent spell, a granted spell) walks the book at once, because the walk only reads. The plan and the buttons are not rebuilt. The `layout` job is queued and runs once after the fight.
2. **The applied record is the freeze.** Every layout that actually applies its secure state out of combat ends by saving the inputs it used:
   - the zoom spread and scale (`Zoom.Current()`);
   - the anchor point `F` (the saved offset) and the screen size;
   - the spec choice and the click setting;
   - the slot plan, meaning every shown family and its slot, and the open columns and lines of each group.

   While `Lockdown.InCombat()` is true, every placement reads this record, never the live inputs. Zoom polling still runs, and its changes still go to the queued `layout` job. The record is not captured on `PLAYER_REGEN_DISABLED`, because inputs pending in the 0.2 s coalesce window at that moment were never applied, and a `/reload` in combat never fires that event (Fable R4 B2). If no record exists (a load in combat, a `layout` job that raised, or combat starting again before the next draw), the first in-combat draw's inputs become the record. This closes the open Fable round 3 finding, where an icon that first appeared in a fight used the new zoom next to buttons frozen at the old one.
3. **An icon that first appears in combat** (a tracker, or a family the walk just found) is drawn display-only, on a plain holder, in the next free slot of its own shelf's column, or of a line its group already had open in the record. The slots handed out in combat are kept in an overlay on top of the record, so two arrivals in the same group take two different slots (Fable R4 NW2). The overlay is dropped with the record in `Flush`. An arrival never takes another icon's slot, never moves one and is never re-centred. If that next slot would open a new column or line, the icon is not drawn until the fight ends, and the report says `Waits for end of combat: Blessing of Kings (Buffs column full)` (Fable R4 W2). After the fight it gets its button, as round 3's `upgrade` does.
4. **Trackers have fixed slots.** Mana is always the first tracker slot and consumables the second, at fixed x offsets under the Strike strip. A tracker that appears never moves the other one (Fable R4 W1).
5. **After combat** the freeze is dropped inside `Lockdown.Flush`, just before the queued jobs run. It is not dropped on the `PLAYER_REGEN_ENABLED` event itself, because `Flush` can still find lockdown on and retry 0.5 s later (`Lockdown.lua:49-58`), and in that window a draw would read live inputs beside frozen buttons. The `layout` job then runs once with the live inputs and the new book. It recomputes every slot, makes the new buttons, rewrites the attributes and saves a new applied record.
6. A family that leaves the book in combat (a talent reset) keeps its button, dimmed and grey, until the fight ends. No hidden button can cast.

## Spellbook APIs on Forever 1.60.1

"Reference use" means a reference addon in `_ref/` calls it on this client. **UNVERIFIED-IN-CLIENT** means no reference calls it, so the design does not depend on it and `/lw report` prints a probe line.

| API | Use in this design | Evidence | Status |
|---|---|---|---|
| `C_SpellBook.GetNumSpellBookSkillLines()` | count the book's lines | HealKit `Cooldowns.lua:205`, `Config.lua:427`, `Bindings.lua:683`; Shapeledge `Read.lua:397`; Huntledge `Read.lua:497` | reference use |
| `C_SpellBook.GetSpellBookSkillLineInfo(i)` with `itemIndexOffset`, `numSpellBookItems`, `shouldHide` | one line's slots | HealKit `Cooldowns.lua:206-208`, `Bindings.lua:684-686`; Shapeledge `Read.lua:403-405` | reference use |
| `C_SpellBook.GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Player)` with `name`, `spellID`, `subName`, `itemType`, `isPassive` | one book item | HealKit `Cooldowns.lua:209-211`, `Bindings.lua:687-690` (`subName` gives "Rank n"), `Config.lua:55`; Shapeledge `Read.lua:408`; Huntledge `Read.lua:510` | reference use |
| `Enum.SpellBookItemType.Spell`, `.FutureSpell` | skip future spells and flyouts | HealKit `Cooldowns.lua:204`; Huntledge `Read.lua:502` | reference use |
| `C_SpellBook.IsSpellBookItemLowRank(slot, bank)` | skip lower ranks when all ranks are shown | Shapeledge `Read.lua:411-413` and Huntledge `Read.lua:487-490`, both behind an existence check | reference code, presence **UNVERIFIED-IN-CLIENT**. Without it, the walk keeps the highest rank by `ranks` position. |
| Rank handling | one item per rank with the game's "show all spell ranks" option, else one item at the highest rank | HealKit `Config.lua:419-420` and `Bindings.lua:674-675` say so | reference comment; the probe shows the count |
| `C_Spell.GetSpellInfo(name)` | the highest rank's ID by name (fallback) | Lightwell `Spells.lua:5-6` and `:138`; HealKit `Bindings.lua:728`. Caveat: can answer Rank 1 just after login, HealKit `Bindings.lua:731-733` | reference use |
| `C_Spell.GetSpellSubtext(id)` | the rank text when the item lacks `subName` | HealKit `Bindings.lua:215`, `BuffHelper.lua:487` | reference use |
| `C_Spell.GetSpellName(id)` | the client's family name | Huntledge `Read.lua:534` | reference use |
| `C_SpellBook.IsSpellKnown(id)` | the fallback path | Moonwell `Core.lua:61-66`; HealKit `BuffHelper.lua:231`, `Bindings.lua:702`; Lightwell `Read.lua:110-117` | reference use |
| `IsPlayerSpell(id)` | not used | Moonwell `Core.lua:61` calls it a "deprecation fallback (forever-lint FL002)". HealKit `BuffHelper.lua:235-236` says it "is only a wrapper of IsSpellKnown on this client". | reference use, not needed |
| `IsSpellKnown(id)` (global) | not used | HealKit `BuffHelper.lua:232` and Shapeledge `Read.lua:170` use it as a fallback | reference use, not needed |
| `C_SpellBook.FindSpellBookSlotForSpell(id, ...)` | a granted spell that reads not known | HealKit `BuffHelper.lua:238-240`, in `pcall` | reference use |
| `C_Spell.IsSpellHelpful(id)`, `C_Spell.IsSpellHarmful(id)` | the strip for an unsorted spell | HealKit `Config.lua:436-443` | reference use |
| `GetSpellBookItemInfo` (global), `GetSpellInfo` (global) | not used | Moonwell's API lint bans the global `GetSpellInfo` as a "Classic call Forever replaced" (`_ref/forever-priest-hud/tools/api_lint.lua:13-14`). No reference calls the global `GetSpellBookItemInfo`. | not used; probe only |
| `GetFlyoutInfo(id)`, `GetFlyoutSlotInfo(id, i)` | the `Flyout "Blessings":` probe line only | No reference calls them on this client. The names are the retail flyout calls and are not confirmed here. | **UNVERIFIED-IN-CLIENT**, probe only, in `pcall`. The line prints `missing` when they are absent. |
| `GetNumSpellTabs()`, `GetSpellTabInfo(i)` | not used | No reference calls them. The skill-line calls above replace them. | **UNVERIFIED-IN-CLIENT**, probe only |
| `LEARNED_SPELL_IN_TAB` | not used | Refused on this client in round 3 (`_report/FINAL-REPORT-R3.md`, Click-to-cast design, "refused on this client"). No reference registers it. | refused |
| `LEARNED_SPELL_IN_SKILL_LINE`, `SPELLS_CHANGED`, `PLAYER_LEVEL_UP` | refresh | see [Refresh events](#refresh-events) | reference use |

No saved warcraft.wiki.gg page covers the `C_SpellBook` calls. The evidence above is the reference addons only.

### Probe lines in `/lw report`

These lines go in a new **Spellbook** section of the report window. Its Copy button copies them like every other line.

```
Spellbook API: GetNumSpellBookSkillLines yes, GetSpellBookSkillLineInfo yes, GetSpellBookItemInfo yes, IsSpellBookItemLowRank yes|missing, FindSpellBookSlotForSpell yes|missing, GetNumSpellTabs yes|missing, GetSpellTabInfo yes|missing, global GetSpellBookItemInfo yes|missing
Spellbook: 4 lines (1 General 9, 2 Holy 4, 3 Protection 7, 4 Retribution 3), 23 items read, 0 low ranks skipped, 11 future skipped, 1 flyout skipped, 2 passive skipped, via skill lines|rank IDs
Flyout "Blessings": Blessing of Might 19834 known, Blessing of Wisdom 19742 not known, ... (also in the book as plain spells: yes|no)
Known by: walk 14, per-family check only 1 (Blessing of Might), walk only 0
Unlisted rank: none
Rank check: Holy Light in book 639 "Rank 2"; C_Spell.GetSpellInfo("Holy Light") 639; IsSpellKnown(635) true|false
Exorcism set: 879-10314|415068-415073|none
Events: SPELLS_CHANGED ok, LEARNED_SPELL_IN_SKILL_LINE ok, PLAYER_LEVEL_UP ok, LEARNED_SPELL_IN_TAB refused; last walk 14:02:11 on SPELLS_CHANGED; queued in combat 0
Group Auras (1 of 2 columns): Devotion Aura r2 10290 (book)
Group Buffs (2 of 3 columns): Seal of Righteousness r2 20287 (book), Seal of the Crusader r2 20162 (book), Seal of Fury r1 1311649 (book) | Righteous Fury 25780 (book), Blessing of Might r2 19834 (book)
Group Heals (1 of 2 columns): Holy Light r2 639 (book)
Group Utilities strike (1 of 2 lines): Judgement 20271, Holy Strike r2 678, Hammer of Justice r1 853
Group Utilities guard (1 of 3 columns): Divine Protection r1 498, Blessing of Protection r1 1022, Lay on Hands r1 633, Purify 1152, Redemption r1 7328
No group: Sense Undead 5502 (tracking toggle)
Unsorted: none
Overflow: none
Applied layout: 14:05:40 (spread 1.42 of zoom 1.42, scale 1.12, anchor 0,-100, screen 1365x768, spec prot); in use as the freeze: yes|no
Waits for end of combat: none
```

## Build plan

Each unit ends in a check that runs before the next unit starts. The specs run in the existing harness (`tools/check.sh`), and CI runs them under busted.

| # | Unit | Check |
|---|---|---|
| 1 | **Families table.** Add `Families.lua` with every row above. Delete `sanctuary` and `greaterSanctuary`. Generate the rank lists with `_report/r4/ranks.py` and commit the generator under `tools/`. | A spec checks that every family has a group in the allowed set, that `order` is unique inside a group or strip except for the `replaces`, `variantOf` and `none` rows, that no rank ID appears twice, and that every `replaces` and `variantOf` names a real family. A second spec compares the rank lists with the generator's output. |
| 2 | **Book walk and known.** Add `Book.Read()` with the probe record, and make "known" the walk OR the per-family check. Port Moonwell's `Harness.SetSpellBook` (`_ref/forever-priest-hud/spec/harness.lua:2728-2775`) and add flyouts to it. | Specs for a level-13 book with all ranks shown and with only the top ranks shown, future spells, a passive, a low rank, a secret item, a missing API, an unsorted spell with three ranks (one icon), a mount (no icon), an unlisted Holy Light ID, each Exorcism set, and the Rank-1-at-login case. A spec with the Blessings only inside a flyout keeps Blessing of Might known. A walk of 0 items removes nothing. The passive talents still read known. |
| 3 | **Planner.** Add `Groups.Plan(known, inputs)`, a pure function from known families and the layout inputs to slots. | Specs give the level 13, 30 and 60 books and assert the exact group contents and positions in this document. An Auras column moves outward when Buffs gains a column. Overflow is counted in columns per shelf and gives `+N` and a report line. The spread is clamped on both axes for a 16:9 and a 4:3 screen with the default offset. |
| 4 | **Subtract.** Remove `Layout.LAYOUTS`, `Layout.Family`, `Layout.First` and the Seal tracker. Point `Icons.lua` at the plan. Each seal and aura family gets its own button. | Every round 3 spec still passes, rewritten to the new keys where it named a layout. The combat-aura spec passes with one icon per seal. The seal-swap spec now checks that the new seal's icon lights. The mouse and API lints pass with no new allow-list line. |
| 5 | **Freeze.** Save the applied record at the end of every applied layout. Read it while in combat. Drop it inside `Lockdown.Flush`, just before the jobs run. | A spec enters combat, changes the zoom, shows the consumables tracker after the mana tracker, and learns a talent spell. The new icons sit at the frozen spread, in already-open columns, and the mana tracker does not move. A spell whose slot would open a new column waits and gets a report line. A flush that finds lockdown still on and retries keeps the freeze for the retry window. A `/reload` in combat takes its first draw as the record. Nothing raises `ADDON_ACTION_BLOCKED`. One `layout` job runs after the fight, with the live zoom. |
| 6 | **Events.** Drop `LEARNED_SPELL_IN_TAB`, coalesce the refresh events into one walk. | A spec fires `SPELLS_CHANGED` with Redemption added: it appears in Guard after one walk. The same spec in combat: Redemption appears display-only, and gets its button after the fight. |
| 7 | **Labels and report.** Add the labels and the Spellbook section. | A spec reads the report text for each probe line. A spec checks that labels hide in combat and that the mouse walk still finds no frame that takes the mouse. |
| 7b | **Clear zone, fade and scale.** Add the zone and the safe box to the planner inputs, `/lw fade` and `/lw scale` with their options entries, and the fade rules on plain frames. | A spec checks that no slot, label or marker of any level 13, 30 or 60 book overlaps the zone, at spreads 1 and clamped. A spec walks a fight: the alpha goes to 1 on a draw in lockdown, back to the fade value 3 s after, with no call on a button or the root (the harness raises on any). Specs for `targetAlpha`: the hold on tab-targeting, the 0.3 floor, a dimmed leaving button staying grey in combat, full on glow, warn window and mouse-over, not on a warn border alone. A spec checks that no two slots overlap and no slot enters the zone at scales 0.7 to 1.4 and zoom 2 to 15 yd. `/lw scale 1.4` in combat changes nothing until the fight ends, then one `layout` job runs. |
| 8 | **Docs and in-game test.** Update `docs/hud-design.md` and `docs/SMOKE-CHECKLIST.md`. | Horia at level 13. He sees 15 icons in the four groups. He trains a rank, the rank shows in `/lw report` and the icon stays. He learns Retribution Aura at 16, and it appears under Auras without an update. |

## Fable review of this design

Fable (`claude -p --model claude-fable-5-2 --tools ""`) reviewed the first draft and answered NO-GO with two blockers. Both are design fixes, and both are applied above. The full verdict is in `_report/FABLE-R4-DESIGN-VERDICTS.md` (not committed).

- **B1.** The walk was the only authority for "known" and skips flyouts, so a Blessing that sits only in the Blessings flyout would vanish. Fixed: known is the walk OR the per-family check, and the walk alone never removes a family.
- **B2.** The freeze was captured on `PLAYER_REGEN_DISABLED` and released on `PLAYER_REGEN_ENABLED`. Fixed: the last applied layout is the freeze, and it is dropped inside `Lockdown.Flush`.
- **Warnings W1 to W7 and nits N1 to N6** are applied: fixed tracker slots, no new column in combat, the `strip` field, unlisted ranks and the two Exorcism sets, the passive talents, the vertical clamp, unsorted deduplication and mounts, the order rule, overflow by columns, the synthesized unsorted key, the General line note, the Strike label and the zoom figure.

A second Fable run on the revised draft answered **GO**, with no new blocker. Its five new warnings are applied too: the clamp covers every slot that can fill (NW1), an in-combat slot overlay (NW2), the exact `FindSpellBookSlotForSpell` arguments (NW3), which ID an icon uses (NW4), and the flyout probe calls marked UNVERIFIED-IN-CLIENT (NW5). So are its nits on the record drop, the clamp floor, the order exemption, capacity in columns, the overflow example and the Blessing range tint.

A third set of runs reviewed the clear-zone, fade and scale sections added after Horia's "too in the way of my mouse". The first answered NO-GO: icons could outgrow their pitch and overlap, the user scale was not frozen, several writers set the same alpha, and a 0.2-alpha button stayed clickable. The second answered NO-GO on a related overlap between groups (flank columns growing into the Strike strip). I closed that whole class by construction: pitch = icon + 4 u, the strip below every flank slot, and the trackers outside both. The third answered **GO**, and its remaining warnings are applied (slots not icons, the downward fit scan, one rule for the strip's top).

Two more runs reviewed the [Settings panel](#settings-panel) before its mockups were drawn. The first answered NO-GO with four blockers: a spec override of `false` lost by the read, no legal place for the drag handle, an applied record that missed the new layout settings, and placements the fit could not solve. All four are fixed above. The second answered **GO**. Its warnings led to the biggest change: sparse per-spec overrides were replaced by full profiles, which removed a hidden edit scope, forked tables and an unclear reset. The full verdicts are in `_report/FABLE-R4-SETTINGS-VERDICTS.md` (not committed).

## Settings panel

Horia saw the round 4 mockups and asked for "a menu settings for this". The panel turns the open questions of this design into settings. You can hide spells you never press, choose the fade, size and spread the HUD, put each group left, right or under your feet, size the clear zone, and drag the HUD. Settings are saved per character, with an optional profile per spec.

### Where it lives

`/lw` opens **Lightwell's own window**. The game's Options > AddOns list gets a short **Lightwell** entry with an **Open Lightwell settings** button, the way Shapeledge does it (`_ref/forever-druid-hud/Shapeledge/Window.lua:980-994`).

The whole panel does not go inside the game's Settings window, for two reasons.

- The Settings window covers the middle of the screen, so you could not watch the HUD change while you drag a slider. Lightwell's window can be dragged aside, and the HUD under it is the live preview.
- Huntledge found that "the game blocks its options panel for an addon in combat" and refuses to open it there (`_ref/forever-hunter-hud/Huntledge/Panel.lua:357-360`). Lightwell's own window is a plain frame, so it opens in combat too and shows what waits.

The AddOns entry's button shows Lightwell's window at the `DIALOG` strata with `SetToplevel(true)` and `Raise()`, as HealKit's window does (`Config.lua:785-790`), and leaves the game's Settings window open. Whether that puts it in front of the game's Settings window on Forever is **UNVERIFIED-IN-CLIENT**. The smoke checklist gets the line "Options > AddOns > Lightwell > Open: the Lightwell window shows in front". If it opens behind, you close the game's Settings window yourself. Lightwell does not close it by code: no reference calls `HideUIPanel(SettingsPanel)`, and `pcall` would hide an error but not taint (Fable R4 settings 2, W9). In combat the game's Settings window cannot show an addon page anyway.

The window is 440 x 460 u (619 x 647 px at 1920x1080). It first opens on the left, top left corner at (14, 230) px. There it covers the chat and the left groups, and its right edge stays 12 px left of the clear zone at the default spread (Fable R4 settings 2, W2). With the zoom spread the zone grows and can reach under the window. It remembers where you drag it (`settingsWindow` spot).

The window copies HealKit's, because HealKit is the published Forever addon that shows what the client's templates look like.

| Part | Template or call | Evidence on this client | Fallback |
|---|---|---|---|
| Window | `CreateFrame("Frame", "LightwellSettings", UIParent, "ButtonFrameTemplate")`, `SetTitle`, `SetPortraitToAsset`, the `Inset` stretched down over the empty button strip | HealKit `Config.lua:781-813` ("on Forever it comes with the copper frame art, title bar, close button and the round portrait"), `Welcome.lua:65-81`, `Debug.lua:1127` | Lightwell's own `Window.Shell` (`Lightwell/Window.lua:71`) |
| Close | the template's X, with `onCloseCallback` doing a plain `Hide()` | HealKit `Config.lua:782-784`: Blizzard's `HideUIPanel` path "an addon window may not drive in combat" | |
| Escape closes | `tinsert(UISpecialFrames, "LightwellSettings")` | HealKit `Config.lua:793`; Moonwell `Window.lua:166-167` | |
| Drag the window | `RegisterForDrag("LeftButton")`, `StartMoving`, `StopMovingOrSizing`, `SetClampedToScreen(true)`, `SetToplevel(true)` | HealKit `Config.lua:787-817` | |
| Page tabs | `PanelTopTabButtonTemplate` with `PanelTemplates_SelectTab`, `PanelTemplates_DeselectTab`, `PanelTemplates_TabResize`, all in `pcall` | HealKit `Config.lua:909-924`, `LayoutTab.lua:893-904`, `AboutTab.lua:1479-1495` | a `UIPanelButtonTemplate` button per page, lit with `LockHighlight` (HealKit `Config.lua:926-928`, `:911`) |
| Check boxes | `UICheckButtonTemplate` | HealKit `BuffsTab.lua:9`, `CooldownsTab.lua:179`; Moonwell `Settings.lua:386`; Lightwell `Options.lua:34` | |
| Buttons | `UIPanelButtonTemplate` | Moonwell `Settings.lua:390`; HealKit `Config.lua:926` | |
| Sliders | `MinimalSliderWithSteppersTemplate`, `slider:Init(value, min, max, steps, { [MinimalSliderWithSteppersMixin.Label.Right] = formatter })`, `RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, ...)`, in `pcall` | HealKit `BuffsTab.lua:663-677`, `IconsTab.lua:315-326`, `LayoutTab.lua:560-576` | today's `-` and `+` stepper (`Lightwell/Options.lua:46-70`) |
| Long list | `UIPanelScrollFrameTemplate` | Huntledge `Panel.lua:310`, `Window.lua:232` | |
| Fonts | `GameFontNormal` (gold headers), `GameFontHighlight` (white rows), `GameFontNormalSmall`, `GameFontHighlightSmall`, `GameFontDisable` (dimmed) | HealKit `BuffsTab.lua:660`, `EditMode.lua:112`; Lightwell `Options.lua:36` | |
| Choices | **No drop-down.** Each choice of 2 or 3 is a row of `UIPanelButtonTemplate` buttons, the picked one lit (`LockHighlight`) | HealKit wrote its own drop-down from plain frames "so opening, picking and closing run none of the game's shared menu code: it works the same in a fight" (`HealKit/Dropdown.lua:1-3`). No reference uses `UIDropDownMenu` on this client. | |
| HUD drag handle | a plain frame with the tooltip backdrop, `EnableMouse(true)`, `RegisterForDrag("LeftButton")`, `StartMoving` on drag start, save on drag stop | Moonwell `Movers.lua:137-149` (`Kit.Panel(UIParent, "TooltipDefaultLayout", ...)`); HealKit `EditMode.lua:100-125` (a selection box that says `HUD_EDIT_MODE_INSTRUCTIONS_CLICK_TO_EDIT`) | |

### Settings API evidence

"Reference use" means a reference addon in `_ref/` calls it on Forever 1.60.1 (`## Interface: 16001`, as in `HealKit.toc:1` and `Lightwell.toc:1`). **UNVERIFIED-IN-CLIENT** means no reference calls it. The design never depends on an unverified call. Each one gets a probe in `/lw report`.

| API | Use | Evidence | Status |
|---|---|---|---|
| `Settings.RegisterCanvasLayoutCategory(frame, name)` | the Options > AddOns entry | Moonwell `Settings.lua:465-475`; Huntledge `Panel.lua:347-353`; Shapeledge `Window.lua:980-994`. All three check that it exists first. | reference use |
| `Settings.RegisterAddOnCategory(category)` | the same | the same lines | reference use |
| `Settings.OpenToCategory(id)` | not used. The AddOns entry is a button that opens Lightwell's window. | Huntledge `Panel.lua:361-370`, in `pcall`, refused in combat | reference use, not needed |
| `InterfaceOptions_AddCategory(panel)` | not used | No reference calls it. Every reference uses the `Settings` calls above. | **UNVERIFIED-IN-CLIENT**, probe only |
| `InterfaceOptionsFrame_OpenToCategory` | not used | No reference calls it. | **UNVERIFIED-IN-CLIENT**, probe only |
| `GetActiveTalentGroup()`, `GetNumTalentGroups()` | probe only: does Forever have dual spec | No reference calls them. Moonwell only lists `ACTIVE_TALENT_GROUP_CHANGED` as a candidate event to watch (`Moonwell/Text.lua:1181`), and its specs cover the client refusing it (`spec/mode_spec.lua:257-260`). | **UNVERIFIED-IN-CLIENT**, probe only |
| `C_ClassTalents.GetActiveConfigID()`, `C_Traits.GetConfigInfo`, `GetGroupDisplayInfoByTreeID`, `GetGroupCurrencyInfo` | the spec choice that picks the profile | Lightwell `Read.lua:311-345` today; Moonwell `docs/macros.md:27-32` | reference use |
| `PLAYER_TALENT_UPDATE`, `TRAIT_CONFIG_UPDATED` | re-pick the spec, then the profile | Lightwell `Core.lua:42-43`; Shapeledge `Shell.lua:764` | reference use |
| `InCombatLockdown()`, `PLAYER_REGEN_DISABLED`, `PLAYER_REGEN_ENABLED` | the combat note, the pending line, applying after combat | HealKit `Config.lua:1400-1417`; Lightwell `Core.lua:234-238` | reference use |

**Probe lines in `/lw report`**, in a new **Settings** section:

```
Settings API: Settings.RegisterCanvasLayoutCategory yes|missing, Settings.RegisterAddOnCategory yes|missing, Settings.OpenToCategory yes|missing, InterfaceOptions_AddCategory yes|missing, InterfaceOptionsFrame_OpenToCategory yes|missing; AddOns entry: on|missing|refused
Settings templates: ButtonFrameTemplate yes|fallback, PanelTopTabButtonTemplate yes|fallback, MinimalSliderWithSteppersTemplate yes|fallback, UICheckButtonTemplate yes|fallback, UIPanelScrollFrameTemplate yes|fallback
Talent groups: GetActiveTalentGroup missing|1, GetNumTalentGroups missing|2, ACTIVE_TALENT_GROUP_CHANGED ok|refused; spec prot (talents 0/3/10); profile in use shared|prot|holy
Settings: locked|unlocked, waiting for end of combat: none|Icon scale, Heals placement, hide Seal of Justice
```

The `ACTIVE_TALENT_GROUP_CHANGED` answer comes from one `pcall(frame.RegisterEvent, ...)` at load, on Lightwell's event frame, like every other event (`Core.lua:262-272`) (Fable R4 settings 2, N6). A template is `yes` when its `pcall(CreateFrame, ...)` returned a frame with the parts the code uses (HealKit's test, `Tabs.lua:10-11`), else `fallback`. The answer is kept from the window's own build. `/lw report` creates no frame to find it out (Fable R4 settings N2). Before the window was first opened, the line says `not built yet`.

### Pages

The window has four tabs: **Spells**, **Display**, **Layout** and **Profiles**. The top right of every page names the profile you are changing: `Profile: shared` or `Profile: Holy`. It is always the profile in use, so every control shows the value the HUD uses, and every change shows on the HUD (Fable R4 settings 2, W5). While a change waits for the end of combat a red line sits under the tabs: `In combat: 2 changes wait for the end of combat (Icon size, Heals placement).`

A button that cannot act right now (a full side, **Unlock** in combat) stays enabled but dimmed. A click on it does nothing except write the reason in the status line at the bottom of the page: `Left holds three groups`. A greyed button would get no tooltip, because a disabled button gets no `OnEnter` unless `SetMotionScriptsWhileDisabled` is called, and no reference calls it (Fable R4 settings 2, W8).

The window and its pages use no protected template, so the first build can happen in combat (Fable R4 settings 2, N4).

**Spells.** One check box per spell family you know, under the four group headers. Utilities shows its two strips, **Strike** and **Guard**, as sub-headers. Each row has the icon, the name and the rank (`Holy Light (rank 2)`). A box you clear hides that family's icon. The key is the family id, so the choice holds for every rank, and a new rank of a hidden spell stays hidden. A spell you learn later starts shown. A **Show all** button clears every hide. The list scrolls at level 60. Spells with no group (Sense Undead) are not listed. Hiding takes the slot away and the group closes up, so it is a layout change.

**Display.**

- *Out-of-combat opacity*: a slider from 30% to 100% in 5% steps, default 40%. The 100% end reads **No fade**.
- *Icon size*: 70% to 140% in 5% steps, default 100%. It is `/lw scale`.
- *Show group labels*: on by default. Labels only ever show out of combat.
- *Grow and spread with the camera zoom*: on by default. It is `/lw zoom`.
- *Left-click on an icon casts*: on by default. It is `/lw click`.
- Below a divider, the round 3 options move here unchanged: a check box per feature (`Lightwell/Features.lua`), the text panel, the Oath sound, and the number steppers (`Options.NUMBERS`), now sliders.

Out of combat, a slider being dragged relayouts at most every 0.2 s, the same coalesce as the spellbook walk (Fable R4 settings N3). The coalesce is trailing, so the last value always lands (Fable R4 settings 2, N2).

**Layout.**

- *Where each group goes*: one row per group (Auras, Buffs, Heals, Utilities Strike, Utilities Guard), each with three buttons **Left**, **Right**, **Under**. Defaults: Auras left, Buffs left, Heals right, Strike under, Guard right. Holy players can put Heals under the feet and Strike on the right. Under the rows, one line per side says what fits: `Under: Strike 8 of 8, then Heals 6 of 8`. When a group has more icons than room, the line says so in orange: `Under: Buffs 12 of 8, 4 spells not shown` (Fable R4 settings N4).
- *Space between groups*: 8 to 48 u in steps of 4, default 20 (the `GROUP_GAP`).
- *Clear zone size*: 80% to 130% in 5% steps, default 100%. It scales the 448 x 390 u zone around the feet point before the zoom spread multiplies it.
- *Position*: the X and Y of the feet point, with **Unlock to drag** and **Center** buttons. It is `/lw move`.
- **Reset layout** puts every setting on this page back to its default. A second click within 3 s confirms, so no `StaticPopup` is needed.
- The note at the bottom: *Layout changes apply out of combat. Made in a fight, they are saved and apply when it ends.*

**Profiles.**

- *Use a separate profile for each spec*: off by default. Off, every spec uses the **shared** profile. Turning it on gives each spec its own full profile, a copy of the shared one made the first time. From then on, what you change is saved in the profile of the spec you are in. Turning it off goes back to the shared profile and keeps the spec profiles for later.
- *Spec*: three buttons **Auto**, **Protection**, **Holy**, plus how it was decided: `Auto: Protection (talents 0/3/10)`. It is `/lw layout`, renamed `/lw spec`.
- **Copy the shared profile into this spec**: start this spec over from the shared settings.
- **Reset this profile**, with the same two-click confirm: every setting of the profile in use goes back to its default.
- The probe answer, in plain words: `Dual spec on this client: not found (GetActiveTalentGroup missing)`.
- A note when **Auto** is picked and profiles are on: `While you level, a talent point can change the spec Auto picks, and with it the profile. Pick Protection or Holy to keep one.` (Fable R4 settings N6).

### How the groups are placed when you move them

The planner in [Where each group sits](#where-each-group-sits) keeps its rules. Placement only changes which groups sit on each side and in which order.

1. **Inner to outer** on each side follows one fixed priority: Strike, Heals, Buffs, Guard, Auras. The defaults come out as today: Buffs inside Auras on the left, Heals inside Guard on the right.
2. **A flank group** fills columns of 5, outward, as today. Its column capacity is Auras 2, Buffs 3, Heals 2, Guard 3 and Strike 3.
3. **Each side holds at most three groups** (Fable R4 settings B4). The **Left** or **Right** button of a fourth group is dimmed, and a click on it writes `Left holds three groups` in the status line. Three groups on a side are at most 9 columns (Buffs, Guard and Strike), which fits the safe box at the smallest fit state: 9 x 26.4 u + 2 x 8 u = 254 u, inside the 296 u between the 80% zone's edge and the safe box.
4. **Under** holds at most two groups and two lines of 8. One group under takes both lines. Two groups under take one line each, the higher priority on top. The **Under** button of a third group is dimmed, and a click on it writes `Under holds two groups`. A group with more icons than its lines shows the `+N` marker, as in [Growth](#growth-slot-order-direction-empty-slots-and-overflow).
5. **The trackers** sit on the Under strip's first line. They start 8 u right of whichever is furthest right: the zone's right edge, or the end of either Under line (Fable R4 settings 2, W10). With nothing under, the strip still has its nominal top edge (the lower of 8 u below the zone and 4 u below the lowest flank slot), and the trackers start 8 u right of the zone (Fable R4 settings W3). A planner spec covers one group under, two groups under with lines of different lengths, and none.
6. **The fit** gives way in this order, each scanned down in steps and placed again at each step: the zoom spread down to 1, the space between groups down to 8 u, the zoom scale down to 1, the icon size down to 0.7, and last the clear zone size down to 80%. The zone goes last because it is what keeps your clicks free. The report names each one that gave way: `Fit: space between groups 48 does not fit, used 28`. If nothing fits (a large position offset), the existing last resort holds. The HUD is drawn at the smallest state, and the report says `move the HUD`.
7. **A hand-edited `place` table** is checked key by key. An unknown value takes that group's default. When more groups ask for a side than it holds, the lowest-priority ones go back to their default side, and if that side is full too, to the first side with room in the order Right, Left, Under (Fable R4 settings W6). Each move gets a report line, `Placement: Heals asked Under, Under holds two groups, used Right`. It is not printed in chat, per the hard rules (Fable R4 settings 2, N5).

### Combat rules

The panel itself is plain frames: check boxes, sliders, buttons and font strings, with no secure template. Showing and hiding it, and clicking in it, is allowed in combat.

**Which wins, stepping aside or opening in combat** (Fable R4 settings W10). Both, for different cases. A window that is open when a fight starts steps aside, as HealKit's does (`HealKit/Config.lua:1402-1414`), and comes back when the fight ends unless you closed it or opened it again meanwhile. Typing `/lw` during a fight is your own choice, so the window opens there, at its saved spot, with the red combat line. It takes the mouse wherever it sits, and that is the one exception to "no Lightwell frame in the clear zone". It holds only while you choose to have the window open. The stepped-aside window comes back after `Lockdown.Flush` has run, so its pending line is already clear (Fable R4 settings 2, N3).

**The applied record grows** (Fable R4 settings B3). The freeze in [Combat lockdown](#combat-lockdown) now also saves the layout settings it used: `hidden`, `place`, `gap`, `zone`, `scale`, `zoom`, `click`, `icons` (the position), and which profile was in use with `perSpec`, `pin` and the spec. In combat the planner, the painter, the labels, the `+N` markers and the trackers read these only from the record, never from `LightwellDB`. The fade and the features read the profile named in the record too, so a profile change made in combat touches nothing until the fight ends. So a spell you hide in a fight keeps its icon, its art and its button until the fight ends. Its art never vanishes from a button that still casts. The pending line is the difference between the saved settings and the record. A change you undo in the fight leaves the line by itself.

Every change is saved at once. What decides when you see it is the kind of frame it touches.

| Change | In combat | Why |
|---|---|---|
| Out-of-combat opacity | applies at once | It only feeds `targetAlpha`, which sets the alpha of plain child frames (each icon's drawing frame, labels, markers, trackers), never a button or the root. See [Fade rules](#fade-rules). In combat the HUD is at full opacity anyway. |
| Group labels | applies at once | They are `FontString`s on the mouse-off root. Hiding one is allowed in combat. |
| Feature check boxes, text panel, sound, numbers | applies at once, for paint-only features | Each feature row gets `kind = "paint"` or `kind = "layout"` (Fable R4 settings W7). A paint feature changes borders, timers, text rows or a tracker. Trackers have fixed slots that the fit always reserves and are plain frames, so they may show in combat (rule 4 of [Combat lockdown](#combat-lockdown)). No feature adds or removes a button in round 4. One that ever does is `layout` and waits. A spec asserts the kind of every feature. |
| Show or hide a spell | **after combat** | Hiding takes the slot away and repacks the group, which is `SetPoint` on secure buttons. Hiding only the art would leave an invisible button that still casts on a click, which the design forbids. A hidden button cannot be hidden in combat either. |
| Icon size, space between groups, clear zone size, group placement, position | **after combat** | `SetScale` and `SetPoint` on the buttons and their parent. They go into the `layout` job (`Lockdown.Run`), as `/lw scale` does. |
| Camera zoom follow, left-click casts | **after combat** | A relayout, and `EnableMouse` on the buttons, as `/lw zoom` and `/lw click` do today (`Core.lua:355-374`). |
| Spec profile switch | **after combat, whole** | The whole switch waits for `PLAYER_REGEN_ENABLED`, fade and features included, so two profiles are never mixed in one fight (Fable R4 settings W4). The design does not assume a spec cannot change in combat. A talent event in combat waits the same way. |
| Profile operations: the per-spec check box, the Spec buttons, **Copy the shared profile into this spec**, **Reset this profile**, **Reset layout**, `/lw reset`, `/lw spec` | **refused** | Each one changes many keys at once, the fade and the layout together. Doing half now and half later would mix two profiles in one fight (Fable R4 settings 2, W4). The click writes `Not in combat` in the status line, and the slash command replies the same. |
| Unlock | **refused** | It is dimmed in combat, and a click writes `Not in combat`, as Huntledge's lock row says (`Huntledge/Panel.lua:291-298`). |

**The pending line.** A change that has to wait is listed in the red line at the top of the panel, and the control gets a small clock mark with the tooltip `Applies when combat ends`. On `PLAYER_REGEN_ENABLED` the queued `layout` job runs once (`Lockdown.Flush`, last write wins), and the line and the marks clear. A control dragged several times in combat queues one job, not several.

### Lock, unlock and the mouse

The HUD is **locked** at every login. The lock state is not saved, as Moonwell drops its old `locked` field (`Moonwell/Settings.lua:504`).

- **Locked.** Only the icon buttons take the mouse, and only the left button casts (round 3). Labels, markers, trackers and the root stay click-through, and the clear zone holds no frame.
- **Unlock and lock touch no secure frame** (Fable R4 settings W1). The buttons keep their mouse and still cast while unlocked. So locking needs no `EnableMouse` call, and it can happen in combat.
- **Unlocked** (out of combat only, from the panel or `/lw unlock`). Each group gets a thin gold outline, and the clear zone gets a dashed blue one. They are edge textures, four thin lines per box, on a mouse-off overlay frame. No frame spans the zone (Fable R4 settings W11). The HUD's fade factor is held at 1 while unlocked, so the outlines and icons are easy to read (Fable R4 settings N5).
- **The handle** is the one new frame that takes the mouse. It is a 150 x 22 u bar that reads `Drag to move · right-click: lock`. It is placed from the zone alone, never from the groups (Fable R4 settings B2, and settings 2 W1). Its top edge is level with the zone's top edge, and its right edge is 8 u left of the zone's left edge. Every flank slot is lower than that: the flank top is 150 u times the spread, and the zone top is 330 u times the spread, so the handle's 22 u always clear the top slot and its label by more than 100 u. It sits the same way when every flank group is empty or hidden. A planner spec asserts, at every scale, spread, zone size and placement, and with all flank groups empty, that the handle's box overlaps no slot, no label and not the zone.
- **Dragging** uses `StartMoving` on the handle. The outlines are anchored to the handle, so they follow it (Fable R4 settings 2, W3). On drag stop the new feet offset is saved from the handle's position, the handle is anchored again from the saved offset (`ClearAllPoints`, then `SetPoint`, and `SetUserPlaced(false)` when the call exists), and the `layout` job places the HUD there at once. The handle is clamped to the screen. Neither the handle nor the outlines is a parent of a button, so a drag never moves a secure frame by hand. There is no keyboard nudge: a keyboard-enabled frame swallows movement keys (Fable R4 settings W8). For a fine move, use the X and Y on the Layout page or `/lw move`.
- **The window steps aside while unlocked** (Fable R4 settings 2, W2). **Unlock to drag** hides the settings window, so it never covers the handle or the HUD you are moving. Locking, from a right-click on the handle, `/lw lock` or combat, shows it again at its spot.
- **Combat starts while unlocked.** The HUD locks at once. The handle and outlines are plain frames, so hiding them is allowed in combat. A drag in progress is cancelled, and the handle goes back to the position from before that drag (Fable R4 settings W2).
- **The window** is the only other Lightwell frame that takes the mouse, and only while it is shown. The mouse lint gets the same allow-list entries Moonwell has for its settings panel (`_ref/forever-priest-hud/tools/mouse_lint.lua:93-96`), and one entry for the handle. It also checks that no mouse-enabled frame, except the window, overlaps the zone.

### Data: what is saved, defaults and ranges

`LightwellDB` stays per character (`## SavedVariablesPerCharacter: LightwellDB`, `Lightwell.toc`). The schema goes from 2 to 3.

```lua
LightwellDB = {
  schema = 3,
  shared = {                    -- the profile every spec uses while perSpec is off
    hidden = { },               -- family id -> true; absent means shown
    fade = 0.4, scale = 1, labels = true, zoom = true, click = true,
    gap = 20, zone = 1,
    place = { auras = "left", buffs = "left", heals = "right", strike = "under", guard = "right" },
    icons = { x = 0, y = -100 },
    features = { }, text = false, sound = false,
    oathWarnMinutes = 5, fightMinutes = 8, illuminationRefundPct = 50, sanctifiedMaxPct = 60,
    warnShort = 10, warnLong = 60,
  },
  perSpec = false,              -- "Use a separate profile for each spec"
  specs = { prot = nil, holy = nil },  -- full profiles, each copied from shared when first needed
  pin = "auto",                 -- "auto" | "prot" | "holy" (was `layout`)
  tankName = nil,
  textPanel = { x = 0, y = -160 },     -- the v1 text panel's spot (was `hud`)
  reportWindow = { x = 0, y = 40 },    -- the report window's spot (was `report`)
  settingsWindow = { point = "TOPLEFT", relative = "TOPLEFT", x = 10, y = -164 },  -- new
}
```

The feet offset `icons` is a profile key, so a spec can have its own position. The window spots stay outside the profiles. The round 3 `options` spot is dropped with its window (Fable R4 settings W12).

**One profile in use, never a mix.** The first draft layered sparse spec overrides on a base. Fable's two reviews found four problems in that model: a `false` override lost by an `and`/`or` read, a hidden "which layer am I editing" state, tables forked by a first write, and two reset buttons that did the same thing (Fable R4 settings B1, W5, W6, and settings 2 W5 to W7). Full profiles remove all four.

- **The profile in use** is `specs[spec]` while `perSpec` is on, else `shared`. `spec` is Lightwell's spec choice (below).
- **Reading a value** reads the profile in use only. A key that is missing, of the wrong type or out of range gives its default, clamped as `Options.NUMBERS` does today. So a hand-edited value cannot break the planner, and a key added in a later version reads its default. A `false` is a value like any other.
- **Writing a value** writes the profile in use. The panel, `/lw scale`, `/lw fade`, `/lw move`, `/lw zoom`, `/lw click` and `/lw set` all write there. Each slash reply names it: `Icon size 1.20 (Holy profile)`.
- **Turning `perSpec` on** copies `shared` into each spec that has no profile yet, as a deep copy. Turning it off leaves `specs` alone.
- **At load**, `shared` and `specs` are rebuilt as tables when a hand edit broke them, and a spec entry that is not a table becomes `nil` (Fable R4 settings 2, N1).

**Migration** (Fable R4 settings W12). It runs at load when `shared` is missing, so it runs once and running it again changes nothing. A missing `schema`, 1 or 2 all take the same path:

1. Every round 3 profile key found at the top level (`fade`, `scale`, `zoom`, `click`, `icons`, `features`, `text`, `sound` and the six numbers) moves into `shared`, and is removed from the top level.
2. `layout` becomes `pin`. Any value other than `prot` or `holy` becomes `auto`.
3. `hud` becomes `textPanel`, `report` becomes `reportWindow`, and `options` is removed.
4. `schema = 3`.

So Horia's level 13 settings survive the update.

| Key | Default | Range or values | Control |
|---|---|---|---|
| `hidden[id]` | absent (shown) | `true` or absent | Spells page check box |
| `fade` | 0.40 | 0.30 to 1.00, step 0.05; 1.00 = no fade | Display slider, `/lw fade` |
| `scale` | 1.00 | 0.70 to 1.40, step 0.05 | Display slider, `/lw scale` |
| `labels` | on | on, off | Display check box |
| `zoom` | on | on, off | Display check box, `/lw zoom` |
| `click` | on | on, off | Display check box, `/lw click` |
| `gap` | 20 u | 8 to 48 u, step 4 | Layout slider |
| `zone` | 1.00 | 0.80 to 1.30, step 0.05 | Layout slider |
| `place.<group>` | as above | `left`, `right`, `under`; at most three groups on a side and two under | Layout buttons |
| `icons.x`, `icons.y` | 0, -100 | -600 to 600, -380 to 380 | Layout drag and X/Y, `/lw move` |
| `perSpec` | off | on, off | Profiles check box |
| `pin` | `auto` | `auto`, `prot`, `holy` | Profiles buttons, `/lw spec` |
| features, text, sound and the six numbers | as today (`Core.DEFAULTS`) | as today (`Options.NUMBERS`) | Display, `/lw set`, `/lw text`, `/lw sound` |

**Spec profiles and dual spec.** The profile follows Lightwell's spec choice (`Layout.Choose`: the pin, then the talent points, then the spells), not a talent group. If Forever has dual spec, swapping specs changes the talent points, `PLAYER_TALENT_UPDATE` or `TRAIT_CONFIG_UPDATED` fires, the spec is chosen again and the profile follows. If it has no dual spec, a respec at the trainer does the same. Either way nothing depends on `GetActiveTalentGroup`, which no reference calls. The probe line says whether it exists.

### The slash commands

| Command | Now | Why |
|---|---|---|
| `/lw` | opens the settings window | Horia asked for a menu. Today it opens the report. |
| `/lw report` | kept: the report window | Its Copy button is how problems come back. |
| `/lw options` | kept as another name for `/lw` | The round 3 options window is gone; its contents are on the Display page. |
| `/lw unlock`, `/lw lock` | new | Drag mode, out of combat only. |
| `/lw move <x> <y>`, `/lw move text <x> <y>` | kept | Exact numbers, and the text panel has no handle. |
| `/lw scale <0.7-1.4>`, `/lw fade <0.3-1>\|off` | kept (round 4) | Same keys as the sliders. |
| `/lw zoom on\|off`, `/lw click on\|off` | kept | Same keys as the check boxes. |
| `/lw spec auto\|prot\|holy` | renamed from `/lw layout`, which stays as another name | The two hand-made layouts are gone in round 4, so the word now names the spec pin. |
| `/lw set <name> <n>`, `/lw text on\|off`, `/lw sound on\|off`, `/lw tank [name\|clear]` | kept | Unchanged. |
| `/lw reset` | kept: resets the profile in use, like **Reset this profile**, with no confirm; refused in combat | Typed on purpose. |
| `/lw hide <spell>`, `/lw show <spell>` | **not added** | The Spells page replaces them. They were only an open question. |

### Mockups

| Image | What it shows |
|---|---|
| ![The settings panel over the game](mockups/06-settings-panel-over-game.png) | The window on the Layout page, over the level 60 Holy HUD with Heals under the feet |
| ![Spells page](mockups/06-settings-page-spells.png) | Spells: level 30 Protection, Seal of Justice and Turn Undead hidden |
| ![Display page](mockups/06-settings-page-display.png) | Display: opacity at 40%, the round 3 options below |
| ![Layout page](mockups/06-settings-page-layout.png) | Layout, in combat: the red pending line and the clock marks |
| ![Profiles page](mockups/06-settings-page-profiles.png) | Profiles: separate per spec on, the Holy profile in use |
| ![Unlocked HUD](mockups/06-settings-unlocked-drag.png) | Unlocked, level 30 Protection: the group outlines, the zone outline and the drag handle beside the zone's top left corner |

### Open questions for Horia

1. **Where the window opens.** It first opens on the left, over the chat and your Auras, and remembers where you drag it. Would you rather it opened on the right, over Heals and Guard?
2. **Spec profiles.** They are off by default, so Protection and Holy share one set of settings. Would you rather they start separate, so moving Heals under your feet as Holy never moves anything as Protection?
3. **The fade slider.** It stops at 30%, so nothing you can click is ever fainter than that. Do you want it to go lower?

## Hard rules kept

- Blizzard-allowed APIs only. Everything in the API table is a read. The only protected calls are the round 3 secure-button attributes.
- No automation. A spell is cast only by the player's own left click on its icon.
- Click-through everywhere outside the icons. Labels and `+N` markers never take the mouse. No Lightwell frame sits in the clear zone.
- Diagnostics only in the report window, with its Copy button. No chat output beyond the one login line.
- No hardcoded level gates. No level appears in `Families.lua`. The levels in this document are for reading only.

## Open questions for Horia

1. **Hiding spells you never press.** At 60 the HUD has 39 icons. Should `/lw hide <spell>` and `/lw show <spell>` exist, saved per character? The default in this design is to show everything you know.
2. **Fade.** Out of combat the HUD fades to 40%, and the group labels show only then. Is 40% right, or would you rather have it fainter out of combat or never faded (`/lw fade off`)? The lowest setting is `/lw fade 0.3`.
3. **Holy at 60.** This design gives both specs one geometry, with the attack spells under your feet. As a Holy healer, would you rather have Heals under your feet and the Strike strip on the right?

Each default above is what this document specifies. A one-word answer to any of them changes only data in `Families.lua` or one setting.

The [Settings panel](#settings-panel) now turns all three into settings: the Spells page hides spells, the Display page sets the fade, and the Layout page puts Heals under your feet. Its own open questions are at the end of that section.
