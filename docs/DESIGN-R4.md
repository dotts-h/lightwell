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
- The groups sit in fixed places around your character. **Buffs** and **Auras** are on your left, **Heals** and the friendly **Utilities** are on your right, and the Utilities you aim at an enemy are under your feet.
- A spell with no group is listed in `/lw report`. Nothing is dropped without a line saying so.

## Mockups

Each PNG is rendered by headless Chrome from the HTML next to it. `docs/mockups/hud.js` places the icons with this document's rules: groups, shelves, `order`, columns of 5, outer groups after inner ones, Strike centred in lines of 8, and `+N` overflow. The spacing is stretched so each icon can carry its name. In game the pitch is 36 u and the names show in the tooltip. The dashed outlines are notes in the mockup only.

| State | Image |
|---|---|
| Level 13 Protection, now: 15 icons | ![Level 13 Protection](mockups/r4-level13-prot.png) |
| Level 30 Protection, growth: 28 icons | ![Level 30 Protection](mockups/r4-level30-growth.png) |
| Level 60 Holy: 39 icons | ![Level 60 Holy](mockups/r4-holy-60.png) |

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

`F` is the feet point, unchanged: `UIParent` CENTER plus the saved offset (`/lw move`, default 0, -100). Units are UI units at zoom factor 1, the same units as `Icons.GROUPS` today. Up is positive y.

| Group | Anchor | Icon | Pitch | Fills | Capacity |
|---|---|---|---|---|---|
| Buffs | left flank, first column centre x = -120, top slot centre y = 154 | 32 | 36 | down a column of 5, then the next column outward (left); each shelf starts a column | 3 columns |
| Auras | left, outward of Buffs: first column x = (Buffs' outermost used column) - 36 - 20 | 32 | 36 | down 5, then outward | 2 columns |
| Heals | right flank, first column x = +120, top y = 154 | 32 | 36 | down 5, then outward (right) | 2 columns |
| Utilities, Guard | right, outward of Heals: x = (Heals' outermost used column) + 36 + 20 | 32 | 36 | down 5, then outward | 3 columns |
| Utilities, Strike | under the feet, centred on x = 0, first line centre y = -42 | 36 | 40 | left to right, 8 per line, the next line below | 2 lines of 8 |
| Trackers (mana, consumables) | under the last Strike line, at fixed x = -20 (mana) and +20 (consumables) | 36 | 40 | fixed slots, each shown only while a feature shows it | 2 |
| Group labels | flank groups: 12 u above the group's first column, aligned on it. Strike: left of its first icon, on the first line's centre | text | | | |

The 20 u gap between an inner and an outer group holds nothing. It is what separates the groups to the eye, together with the label. No frame or backdrop is drawn, so the HUD stays as light as today.

```
     AURAS          BUFFS                               HEALS          UTILITIES
    [Fire][Dev ]   [RF  ][SoW ][SoR ]       (head)     [HL  ][LoV ]   [DP  ][Fre ]
          [Ret ]   [BoM ]      [SotC]                  [FoL ][Oath]   [DS  ][Sac ]
          [Con ]   [BoW ]      [SoF ]       (body)     [HSh ]         [BoP ][DI  ]
          [Shd ]   [BoK ]      [SoJ ]                  [DF  ]         [LoH ][Red ]
          [Frst]               [SoL ]                                 [Cle ]
x:  -284  -248     -192  -156  -120        F(0,0)      120   156      212   248
                       UTILITIES (strike, centred under the feet)
          [Jud ][HStr][Cons][Exo ][HoW ][HWra][HoJ ][TU  ]
```

The sketch is the level 60 Holy state. Columns fill from the body outward. Inside a column, slots fill from the top down. The Strike strip is centred.

**Zoom.** Every offset from `F`, label offsets included, is multiplied by the zoom spread (1 to 2.2), and every icon is scaled by the zoom scale (1 to 1.3). That is what `Icons.wanted` does today (`Icons.lua:497-509`). The widest state, the Holy 60 left side, reaches 284 × 2.2 + 16 × 1.3 ≈ 646 u from `F` when fully zoomed in. That fits the 683 u half-width of a 16:9 screen with little room left, and a 4:3 screen (512 u) does not fit it. The vertical bound is tighter (Fable R4 W6). A level 60 Protection Paladin has two Strike lines, and the trackers sit at y = -122, which is -268 from `F` at spread 2.2. With the default offset of -100, that is -368 from the screen centre, over the action bars and near the 384 u half-height. So the planner clamps the spread on both axes. It takes the screen size and the `/lw move` offset as inputs, and it picks the largest spread at or under the zoom's value that keeps every slot's edge 8 u inside the screen. "Every slot" means every slot that can fill without a new layout: both tracker slots always, and every slot of each open column and line, filled or not. So a tracker or a spell that appears later never lands off-screen, and a tracker appearing out of combat never changes the clamp (Fable R4 NW1). The spread never goes under 1. If spread 1 still does not fit (a large `/lw move` offset), the HUD uses 1 and the report says `Clamp: does not fit at spread 1, move the HUD with /lw move`. The clamped spread is part of the applied record, and unit 3 has a spec for both bounds. The indoor cap (`INDOOR_ZOOM` 6 yd) and `/lw zoom on|off` are unchanged.

**Why these places.** The two inner columns at x = ±120 are where the flanks are today, so the body stays clear. The groups pressed most in a fight are next to the body. Those are the seals (Buffs) on the left and Heals on the right. The Strike strip is under the feet, where the Protection row is today. The rarely pressed groups (Auras, Guard) are on the outside.

**One geometry for both specs.** The Protection and Holy layouts go away. The Holy player gets the same places and different contents, because the spellbook differs. The spec choice (`Layout.Choose`, talents first) stays, but it only feeds the features that already read it: the Righteous Fury warn border in a group, and the mana tracker. Subtracting the second layout removes `Layout.LAYOUTS`, `Layout.Family` and `Layout.First`, and nothing has to keep two lists in step any more.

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

Each group has a small label: **AURAS**, **BUFFS**, **HEALS** and **UTILITIES** (on both strips). It uses `GameFontNormalSmall` at alpha 0.6. Labels show out of combat and hide in combat. In a fight they are noise, and outside one they teach the layout. Hiding a `FontString` is allowed in combat, so this needs no lockdown work.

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
| 8 | **Docs and in-game test.** Update `docs/hud-design.md` and `docs/SMOKE-CHECKLIST.md`. | Horia at level 13. He sees 15 icons in the four groups. He trains a rank, the rank shows in `/lw report` and the icon stays. He learns Retribution Aura at 16, and it appears under Auras without an update. |

## Fable review of this design

Fable (`claude -p --model claude-fable-5-2 --tools ""`) reviewed the first draft and answered NO-GO with two blockers. Both are design fixes, and both are applied above. The full verdict is in `_report/FABLE-R4-DESIGN-VERDICTS.md` (not committed).

- **B1.** The walk was the only authority for "known" and skips flyouts, so a Blessing that sits only in the Blessings flyout would vanish. Fixed: known is the walk OR the per-family check, and the walk alone never removes a family.
- **B2.** The freeze was captured on `PLAYER_REGEN_DISABLED` and released on `PLAYER_REGEN_ENABLED`. Fixed: the last applied layout is the freeze, and it is dropped inside `Lockdown.Flush`.
- **Warnings W1 to W7 and nits N1 to N6** are applied: fixed tracker slots, no new column in combat, the `strip` field, unlisted ranks and the two Exorcism sets, the passive talents, the vertical clamp, unsorted deduplication and mounts, the order rule, overflow by columns, the synthesized unsorted key, the General line note, the Strike label and the zoom figure.

A second Fable run on the revised draft answered **GO**, with no new blocker. Its five new warnings are applied too: the clamp covers every slot that can fill (NW1), an in-combat slot overlay (NW2), the exact `FindSpellBookSlotForSpell` arguments (NW3), which ID an icon uses (NW4), and the flyout probe calls marked UNVERIFIED-IN-CLIENT (NW5). So are its nits on the record drop, the clamp floor, the order exemption, capacity in columns, the overflow example and the Blessing range tint.

## Hard rules kept

- Blizzard-allowed APIs only. Everything in the API table is a read. The only protected calls are the round 3 secure-button attributes.
- No automation. A spell is cast only by the player's own left click on its icon.
- Click-through everywhere outside the icons. Labels and `+N` markers never take the mouse.
- Diagnostics only in the report window, with its Copy button. No chat output beyond the one login line.
- No hardcoded level gates. No level appears in `Families.lua`. The levels in this document are for reading only.

## Open questions for Horia

1. **Hiding spells you never press.** At 60 the HUD has 39 icons. Should `/lw hide <spell>` and `/lw show <spell>` exist, saved per character? The default in this design is to show everything you know.
2. **Labels.** This design shows the group labels out of combat only. Do you want them always, out of combat only, or never?
3. **Holy at 60.** This design gives both specs one geometry, with the attack spells under your feet. As a Holy healer, would you rather have Heals under your feet and the Strike strip on the right?

Each default above is what this document specifies. A one-word answer to any of them changes only data in `Families.lua` or one setting.
