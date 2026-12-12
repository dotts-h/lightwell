# Lightwell HUD design (unit 2)

Lightwell v1 drew one tooltip-style text box. In game at level 13 that read as "no addon": two lines, no icons. Unit 2 turns Lightwell into an ability HUD in the style of Moonwell v2 and Shapeledge. Ability icons sit around the character, with cooldown sweeps, proc glows, range and mana tints, and buff state on the icons. The text box stays only as an option, off by default (`/lw text on`).

Nothing changes in what Lightwell is allowed to do. It only displays. No icon takes a click, nothing casts or targets, and every HUD frame stays click-through.

## Round 4: groups filled from the spellbook (current)

Round 4 replaces the two hand-written layouts below with four groups that fill themselves from the spellbook. The full design, with its evidence and review history, is [DESIGN-R4.md](DESIGN-R4.md). This section says what the build added, module by module, and every place it departs from the design.

### Modules

| File | Job |
| --- | --- |
| `Families.lua` | One row per spell family: every rank ID (lowest first), the group (`auras`, `buffs`, `heals`, `utilities`, `none`), the Utilities strip, the slot `order`, the Buffs `shelf`, `self`, `aim`, `replaces`, `variantOf`, `forbearance`, `flag`. Load-time asserts check the rules; `spec/families_spec.lua` checks every rank list against `tools/ranks.txt`, which `tools/ranks.py` generates from the saved Wowhead Forever pages. |
| `Book.lua` | The spellbook walk over `C_SpellBook` skill lines: passives, future spells, flyouts and low ranks skipped, the highest rank kept per family, unlisted IDs matched by name, unsorted spells deduplicated by name. Every call in pcall; a missing or throwing call makes the walk "unreadable". |
| `Spells.lua` | Known = the walk OR the per-family check (name lookup, every rank ID, then `FindSpellBookSlotForSpell(id, false, false, false)`). The walk's ID wins; a 0-item or unreadable walk removes nothing earlier walks found. |
| `Profile.lua` | `LightwellDB` schema 3: a shared profile, optional per-spec profiles, migration from schema 2, every value clamped on load and on write. |
| `Groups.lua` | The planner: a pure function from the families to draw and the inputs (spread, zoom scale, icon size, gap, zone size, placement, offset, screen) to every slot, label, `+N` marker, tracker and the drag handle's box. Then the fit (spread, gap, zoom scale, icon size, zone size, each scanned down on its step grid) and the invariant check. |
| `Layout.lua` | The spec choice, the members of each group (hidden and replaced families left out, unsorted spells at the end of their strip), the cached live plan, and the applied record: the freeze every in-combat draw reads, with an overlay for spells that arrive mid-fight. |
| `Fade.lua` | `Fade.Target`, the one pure function for every faded alpha, and a plain OnUpdate driver that eases and stops when settled. |
| `Panel.lua`, `Unlock.lua` | The `/lw` settings window and the unlocked HUD's drag handle and outlines. Every control that takes the mouse is made in `Window.lua`. |

### What changed in the painter

`Icons.lua` keeps its round 3 per-icon behaviour: the secure button factory, the attributes (now from the family's `self` field, so each seal casts itself), cooldown sweeps, buff timers, range and mana tints, the proc glow and the display-only path. Two things changed. Positions come from the plan as final offsets from F, so the painter no longer reads the zoom itself. And the painter only sets each icon's state alpha; the fade owns the drawn alpha.

### Decisions taken during the build

- **Labels** are centred over their group and then clamped so their inner edge never passes the group's inner icon edge. A label that would still cross the zone, a slot or another label is not drawn, and the report says so. The Strike label sits left of the whole reserved line.
- **Under groups ignore shelves.** Shelves only break flank columns.
- **The mana tracker** shows for the Holy spec only, as it did in the Holy layout. The consumables tracker is not spec-gated.
- **The fit also tests labels and markers** against the safe box, not only slots. Every fit stage scans on its step grid (0.01, or 4 u for the gap), so the report names round values (`Fit: spread 2.11 does not fit, used 1.44`).
- **Out-of-range numbers are clamped** (as the round 3 steppers did); a missing value or a wrong type takes the default.
- **Every flush ends with one layout job**, so a fight that starts right after another always has a fresh record.
- **A new icon, or one whose state changes, snaps to its alpha**; only the HUD factor eases. So a button leaving the layout in combat never looks live.

### Departures from the design

- **Buttons in the settings window** are Lightwell's own (`Window.Button`), lit by text colour, not `UIPanelButtonTemplate` with `LockHighlight`. The tabs, sliders, check boxes, scroll lists and the window itself use the native templates the design names when the client has them, with the fallbacks it names otherwise.
- **The window has no portrait art.** The kit lint bans texture paths, and no Blizzard file ID was verified.
- **The zone outline is solid**, not dashed.
- **X and Y on the Layout page** are shown as text with 10 u nudges. Exact numbers go through `/lw move`. An edit box would take the keyboard.
- **The clock mark** is the text `(after combat)` with the tooltip `Applies when combat ends`.

## Data shape (round 2, superseded by round 4)

Two tables and one record decide everything. They live in `Layout.lua` and are pure data plus pure functions, so the specs read them directly.

```lua
-- One icon the HUD can draw. key is a Spells.LIST key, or a tracker key ("mana", "consumables").
ICONS[key] = {
  tracker = true | nil,            -- not a spell: shown only while a feature patches show = true
  range = "help" | "harm" | nil,   -- which unit its range tint reads against; nil = no range tint
  replaces = key | nil,            -- shown instead of that key when both are known (Cleanse over Purify)
  forbearance = true | nil,        -- Forbearance blocks it (Divine Shield, Divine Protection, BoP, Lay on Hands)
  onlyActive = true | nil,         -- shown only while lit (resistance auras, Sanctity Aura)
  item = id | nil,                 -- trackers: the item whose art is the default texture
}

-- One layout: the row under the feet, and the left and right flanks. A flank is a list of
-- families; each family owns a fixed column, so learning a spell never moves another family.
-- A key that is not known leaves no gap inside its family.
LAYOUTS.prot = { row = {...}, left = { {...}, {...} }, right = { {...} } }
LAYOUTS.holy = { row = {...}, left = { {...}, {...}, {...} }, right = { {...} } }

-- What a feature tells one icon. The painter merges every feature's patch for a key.
Patch = {
  lit = true | false | "unknown" | nil,  -- buff-state icons: true = active, false = inactive (desaturated,
                                         -- 0.5 alpha), "unknown" = the read was secret (full colour, no glow)
  glow = true | nil,          -- the native proc alert loop: procs and urgent calls only
  missing = true | nil,       -- a static warn border: this family needs a buff (one icon per family)
  blocked = text | nil,       -- desaturated plus this text (Forbearance time)
  text = string | nil,        -- small timer or count text on the icon
  tone = "ok" | "info" | "cue" | "warn" | nil,
  cooldownAt = { start, length } | nil,  -- a plain own-cast cooldown, used only when the client's is unreadable
  show = true | nil,          -- trackers: show this tracker now
  texture = fileID | nil,     -- trackers: the art to draw (the first missing consumable)
}
```

Merge rule, in feature registry order: `glow` and `missing` are OR'd. The other fields take the last non-nil value. `Features.Patches` drops any field that is a secret value, so the painter only ever compares plain values.

The painter adds its own base state per spell icon, read every paint, always for the highest known rank's spell ID: the cooldown (the client's duration object, GCD skipped), the range answer and the usable answer. The client cooldown owns the sweep. A feature's `cooldownAt` is used only when the client gives no readable cooldown. Aura time goes to text, never to the sweep.

## Layouts (round 2, superseded by round 4)

`F` is the feet point: `UIParent` CENTER plus the saved offset (default 0, -100), the anchor method Moonwell's `Feet.lua` uses. The character stands at screen centre, so every group hangs off `F`.

| Group | Where | Icon | Pitch | Wrap |
| --- | --- | --- | --- | --- |
| row | under the feet, centred, top 24 u below F | 36 u | 40 u | 8 per line, next line below |
| left | left of the body, column top 170 u above F, first column centre x -120 | 32 u | 36 u | each family owns one column, outward; a family longer than 5 wraps into the next |
| right | mirror of left, centre x +120 | 32 u | 36 u | as left |

The saved offset moves F (`/lw move <x> <y>`, default 0, -100). The v1 text panel keeps its own point (`/lw move text <x> <y>`).

### Protection (the default, and what he levels with)

- **row (rotation):** Seal (one icon for the active seal), Judgement, Swift Judgement, Holy Strike, Consecration, Holy Shield, Hammer of Justice.
- **left, column 1 (fury and auras):** Righteous Fury, Devotion Aura, Retribution Aura, Concentration Aura, and the three resistance auras and Sanctity Aura only while active.
- **left, column 2 (Blessings):** Blessing of Might, Blessing of Wisdom, Blessing of Kings, Blessing of Sanctuary.
- **right (defence and heals):** Divine Protection, Divine Shield, Blessing of Protection, Lay on Hands, Holy Light, Flash of Light, Purify (replaced by Cleanse).

### Holy

- **row (healing):** Holy Shock, Holy Light, Flash of Light, Divine Favor, Lay on Hands, Purify (replaced by Cleanse), Judgement.
- **left, column 1:** Seal (the active seal).
- **left, column 2 (auras):** the auras as in Protection.
- **left, column 3 (Blessings):** the four Blessings.
- **right, column 1 (who):** Oath of Light, Light's Vigil.
- **right, column 2 (defence and resources):** Divine Shield, Divine Protection, Blessing of Protection, Hammer of Justice, mana tracker, consumables tracker.

### Which layout (now the spec choice: `/lw spec`)

`Layout.Choose(snapshot, settings, trees)` returns the layout, the rule number and the reason, and the report prints all three with the raw points.

1. `/lw layout holy` or `/lw layout prot` pins it. `/lw layout auto` (the default) clears the pin.
2. Otherwise, when the talent trees read plainly, they decide. Points spent per tree are read the way Moonwell's `Mode.lua` reads them: `C_Traits.GetGroupDisplayInfoByTreeID` and `GetGroupCurrencyInfo`, tab order Holy, Protection, Retribution. **Holy when Holy has more points than Protection and Retribution together.** Otherwise Protection, including when no points are spent.
3. Only when the trees are unreadable (missing API, secret, error) do the spells decide. Holy when Holy Shock or Divine Favor is known and Holy Shield is not. Otherwise Protection.

The choice re-runs on PLAYER_ENTERING_WORLD, SPELLS_CHANGED, PLAYER_TALENT_UPDATE and TRAIT_CONFIG_UPDATED. At level 13 with points in Protection, or with no points, the result is Protection.

## Level bands (Wowhead Forever, verified Dec 2026)

The levels come from `wowhead.com/forever/search` (saved as `_research/s_*.html`). The HUD never reads a level. An icon shows when the spell is known, detected again on `SPELLS_CHANGED`, `LEARNED_SPELL_IN_SKILL_LINE`, `PLAYER_LEVEL_UP` and the talent events.

| Level | Spells (rank-1 ID) |
| --- | --- |
| 1 | Seal of Righteousness 20154, Devotion Aura 465, Holy Light 635 |
| 4 | Judgement 20271, Blessing of Might 19740 |
| 6 | Seal of the Crusader 21082, Divine Protection 498, Holy Strike 679 |
| 8 | Purify 1152, Hammer of Justice 853 |
| 10 | Lay on Hands 633, Blessing of Protection 1022, Righteous Fury 25780 |
| **13** | **all of the above: 12 icons (one Seal icon for both seals)** |
| 14 | Blessing of Wisdom 19742 |
| 16 | Retribution Aura 7294 |
| 20 | Consecration 26573, Flash of Light 19750, Blessing of Kings 20217 |
| 22 | Concentration Aura 19746 |
| talent | Holy Shield 20925, Swift Judgement 1310994, Holy Shock 1311606, Divine Favor 20216 |
| 30+ | Seal of Light 20165, Divine Shield 642, Seal of Wisdom 20166, Cleanse 4987 (42) |

Holy Strike is real on Forever (ranks 679 to 10333; Forever moved rank 1 to level 6). Nothing from the brief's list is dropped. Blessing of Wisdom is not trained until 14, so it is not among the level-13 icons.

At 13 the Protection layout shows:

- **row:** Seal (Seal of Righteousness or Seal of the Crusader, whichever is on), Judgement, Holy Strike, Hammer of Justice.
- **left, column 1:** Righteous Fury, Devotion Aura. **Column 2:** Blessing of Might.
- **right:** Divine Protection, Blessing of Protection, Lay on Hands, Holy Light, Purify.

## State on the icons

Glow is the native proc loop and means "act now": procs and urgent calls only. The warn border (`missing`) is static and sits on one icon per family, the family's first known icon.

| Icon | Lit | Desaturated | Glow | Warn border | Text |
| --- | --- | --- | --- | --- | --- |
| any spell on cooldown | | | | | the client's own countdown numbers on the sweep (GCD skipped) |
| Divine Shield, Divine Protection, BoP, Lay on Hands | | Forbearance on the unit it would be cast on | | | Forbearance time |
| Seal (one icon, the active seal's art) | a seal is on you; the sweep runs its 30 s | no seal on you (keeps the last seal's art) | | no seal on you, in combat | `?` while unknown: the client hid your buffs |
| Judgement | | | | | your Judgement on the hostile target: time left |
| Aura | that aura is yours and up | known, not up | | none of your auras is up | |
| Blessing | that Blessing (or its Greater) is on you | known, not on you | | out of combat, no long Blessing on you | out of combat, the count of group members missing one |
| Righteous Fury | up | not up | | Protection layout, in a group, not up | |
| Holy Shock | | | your Light's Vigil holder exists (a free Shock) | | the holder's name, short; `?` while the own-cast timer is unreadable |
| Holy Light, Flash of Light | | | Infusion of Light is up | | Infusion time left on Holy Light |
| Oath of Light | on someone | on nobody | on nobody while a tank is known, or on someone other than the tank | under the warning time | time left |
| Light's Vigil | on someone | on nobody | under 8 s left | | time left |
| Purify / Cleanse | | | someone in your group carries a debuff you can remove | | how many |
| mana tracker (Major Mana Potion art) | shown in combat | | the forecast runs out before the fight ends | | the forecast, or the mana % |
| consumables tracker (first missing item's art) | shown in an instance, out of combat, with something missing | | | always while shown | how many are missing |

A secret read never draws "inactive". Each buff icon whose read was secret is `lit = "unknown"`: full colour, no border, no glow.

Tints, as Moonwell's `Range.lua` and `Spells.lua` paint them:

- **Out of range:** red vertex tint `(0.8, 0.1, 0.1)` on a plain `false`. A secret answer shows Moonwell's red wash at 0.5 alpha with `SetAlphaFromBoolean(answer, 0, 1)`, so only the engine reads it.
- **Not enough mana:** blue vertex tint `(122, 180, 255)/255` when `C_Spell.IsSpellUsable` plainly says no mana and range is not red.
- **Range unit:** `help` reads the friendly target, else the friendly mouseover, else none. `harm` reads an attackable, living target. `nil` means no range tint.

## What is reused from where

| Pattern | Source | In Lightwell |
| --- | --- | --- |
| The action-button icon: slot art, icon, mask, border atlas | Moonwell `Kit.lua` `Kit.ICONS.spell` | `Icons.lua` builds every icon from the same atlases |
| `CooldownFrameTemplate`, never a bare Cooldown | Moonwell `Cast.lua` (v2b R9 lesson) | every icon's sweep; v1's bare Cooldown is gone |
| Duration-object sweep, GCD skipped, own-cast fallback | Moonwell `Spells.lua` `swipe` | the painter's cooldown step |
| Countdown digits in the HUD number font | Moonwell `Stack.FitCountdown` | the painter, `NumberFontNormalSmall` |
| Range read (C_Spell first, the global 1/0 form second), red tint, secret wash | Moonwell `Range.lua` `Read`, `Overlay`, `Paint` | `Icons.lua` range step |
| No-mana tint from `C_Spell.IsSpellUsable` | Moonwell `Spells.lua` `readUsable` | `Icons.lua` usable step |
| Proc glow from `ActionButtonSpellAlertTemplate` and its `ProcLoop` | Moonwell `Execute.lua` `glow` | `Icons.lua` glow, built only on first use |
| Points per tree from C_Traits groups | Moonwell `Mode.lua` `treePoints` | `Read.TreePoints` |
| Feet-point anchoring | Moonwell `Feet.lua` | the HUD root frame at F |
| Per-line mouse-lint allowlist for native templates | Moonwell `tools/mouse_lint.lua` | Lightwell's mouse lint gains the same table form |
| Report and Copy window | Lightwell v1 (already ported from Moonwell) | unchanged, plus a layout section and an icon section |

## Modules

- `Spells.lua`. New keys with every Wowhead Forever rank ID: Holy Strike, Hammer of Justice, Righteous Fury, Consecration, Holy Shield, Swift Judgement. Seal of Righteousness and Seal of the Crusader gain their rank-1 IDs (20154, 21082).
- `Read.lua`. `Read.TreePoints`, `Read.InRange`, `Read.Usable`.
- `Layout.lua` (new). `ICONS`, `LAYOUTS`, `Layout.Choose`, `Layout.Visible(layout, snapshot, patches)`. Pure.
- `Icons.lua` (new). Builds the root frame at F and one icon widget per key on first need. Paints each visible icon from base reads plus the merged patch, then places each group. Owns the 0.2 s range, usable and mana repaint ticker while any icon shows. A client call that throws while painting one icon hides that icon for the session and the report names the key and error, so one missing API never blanks the HUD.
- `Features.lua`. A feature may add `icons(ctx, state) -> { [key] = Patch }`. `Features.Patches(ctx, snapshot, settings)` merges every active feature's patches.
- New feature files: `Seals.lua` (seal lit state) and `Fury.lua` (Righteous Fury). The existing feature files each gain an `icons` function next to `view`.
- `Hud.lua` keeps the v1 text panel, now built and drawn only while `settings.text` is on.
- `Core.lua`. Redraw paints icons always and the text panel only when on. New commands `/lw layout holy|prot|auto` and `/lw text on|off`. The schema goes to 2, which moves the saved point to the new default.
- `Report.lua` gains "Layout: prot (talents: Holy 0, Protection 5, Retribution 0)" and one line per icon in either layout: shown with spell ID and rank, or hidden and why (not learned, replaced by, not in this layout, nothing to track).

## Click-through

Every HUD frame is a plain `Frame` or a `Cooldown` from `CooldownFrameTemplate`. The glow is a `Frame` from `ActionButtonSpellAlertTemplate`. Each gets `EnableMouse(false)` through `pcall` after it is built. The mouse lint allows exactly those template lines and that line in `Icons.lua`, as Moonwell's lint does, and still flags any other template, any `EnableMouse(true)`, any mouse script and any camera or cursor call.

After building each icon (and its glow), Lightwell walks the icon's frame tree with `GetChildren` and reads `IsMouseEnabled`. That covers the children the real templates make, which the stubs cannot. A frame that reads true, or cannot be read, hides that icon for the session. The report prints "mouse: N frames checked, M take the mouse". A spec walks every frame built for both layouts and asserts that none takes the mouse.

## Specs

- A level-13 Protection Paladin shows exactly the 12 icons listed above, in their groups, and no others.
- Learning Consecration (fire `SPELLS_CHANGED`) adds its icon to the row.
- More Holy points than the other two trees switches to the Holy layout. `/lw layout prot` pins it back. `/lw layout auto` releases it.
- Buff icons light from aura data: a Seal, an Aura, a Blessing and Righteous Fury on you light their icons. Removing them desaturates them. No seal in combat makes the seal icons glow.
- Range false tints red, a secret range shows the wash, and no mana tints blue.
- No frame takes the mouse, in either layout, with the text panel on.
- A non-Paladin builds no frame.
- The v1 specs that read text rows now turn the text panel on first.

## Risks

1. **The proc alert template's look on Forever.** Moonwell builds it inside a clip window, never full size on an icon. If the template is missing, Lightwell falls back to no glow, and the report says "glow: template refused".
2. **Range events.** Moonwell also listens to `SPELL_RANGE_CHECK_UPDATE` for spells that answer nil to a direct read. Lightwell reads directly on target and mouseover changes and every 0.2 s. A spell that never answers a direct read shows no tint. The report counts plain, secret and none range answers per icon, so such a spell is visible there.
3. **Tree order.** Points are read by tab order (Holy, Protection, Retribution), as Moonwell relies on for the Priest. The report prints the raw points, so a different order on the Paladin shows at once.
4. **Repaint cost.** About 25 icons repaint every 0.2 s while shown, each with up to four API reads. That is the same order as Moonwell's 0.1 s strip of 7, and unmeasured here.

## The seal read (fix after Horia's 11 Dec test)

v1 and the first HUD read each seal by name with `GetAuraDataBySpellName` and took a `nil` as "no seal". On Forever that lookup answers `nil` while the client hides auras (Huntledge's `Read.aurasOpen` notes the same), so Horia saw "No seal" with a seal up. `Seal.lua` now:

1. scans the player's buffs with `GetAuraDataByIndex` and matches each by spell ID (every Wowhead Forever rank of all seven seals) or by name, and takes any other buff named "Seal of ..." too;
2. falls back to the lookup by name, then to UNIT_AURA's payload (an added seal, or the plain removal of the seal it holds), as Huntledge does;
3. says "none" only when the list was readable: `C_Secrets.ShouldAurasBeSecret` plainly false, or out of combat, or other buffs read plainly;
4. otherwise keeps the last seal while its own timer runs, then shows "unknown" (`?`, full colour, no border).

One Seal icon replaces the per-seal icons. It shows the active seal's art and a sweep from the aura's own expiry and duration (30 s), or the aura's duration object when its times are secret. The report prints the state, the read path and the buffs seen.

## Your buffs in a fight (fix after Horia's 12 Dec test)

**Symptom.** At level 13, in combat, the left block (Righteous Fury, Devotion Aura, Blessing of Might) went grey and half see-through. Devotion Aura's slot showed a solid orange square, and a seal swap did not change the Seal icon. The seal timer and the Judgement cooldown kept running.

**Root cause.** `Read.Aura` (Read.lua, 06754ec lines 120-130) turned a `nil` from `C_UnitAuras.GetAuraDataBySpellName` into "none". On Forever, in a fight, that lookup answers `nil` for a buff that is up, and indexed or instance reads raise ("Auras cannot be accessed when secret while tainted"). The evidence is AKForeverCombatTimers `Buffs.lua:3-7`, as cited in Huntledge `docs/design/h2s-style.md:149`, Huntledge `Read.lua:796-797, 818-820, 902-905, 1085-1087`, and HealKit `HoTs.lua:1-7` ("Forever hides buffs from addons in combat"). The 06754ec build had no secure frames, so no taint or blocked action was involved. Two code paths then failed together:

- `Buffs.lua` and `Blessings.lua` painted every buff "down": desaturated at 0.5 alpha, the grey block. `Buffs.lua` then flagged the aura family missing, which put the warn border on its first icon, Devotion Aura.
- That border's four strips each pinned the same edge twice and left the other edge undefined. The client drew them as a solid orange square.
- `Seal.lua` saw a raised scan, a nil by name and a hidden payload, so it kept the old seal while its timer ran. A swap was invisible, and the kept timer still counted down.

**Fix.**

- `Read.AurasOpen()` answers open or hidden, and who said so: the client (`C_Secrets.ShouldAurasBeSecret`) or the combat flag. `Read.Aura` calls a `nil` "none" only while auras are open. While the client plainly says auras are hidden, no indexed read runs, Cleanse's dispel scan included.
- `Auras.lua` keeps one record per group: seal, aura, Righteous Fury, and each Blessing with its Greater Blessing. The same state model the seal used since 06754ec now serves every group. A record is fed, in order, by:
  1. a plain scan or a plain lookup by name while auras are open;
  2. UNIT_AURA's payload;
  3. your own `UNIT_SPELLCAST_SUCCEEDED` with a plain spell ID (seal, aura and Righteous Fury only, since a Blessing may land on someone else);
  4. the last known state.

  A hidden read never turns a buff off. Timers use the length the last plain read gave. Seals fall back to 30 s.
- Spell IDs cover every Wowhead Forever rank of the seals, auras, Blessings and Righteous Fury (`Spells.ranks`). An ID the table lacks still matches by the client's name for it.
- Each group refreshes inside its own `pcall`, and an error keeps the last record. A paint that fails keeps the icon as last drawn. An unreadable texture never blanks the art, and a tracker never falls back to its item art once it has drawn. The report's **Your buffs, last read per icon** section shows each group's last read and error.

**Proof.** `spec/combat_auras_spec.lua` runs with the harness's `foreverCombat` world: a nil by name and a raise on indexed reads, in combat, with `InCombatLockdown()` true. It failed on 06754ec with the exact screenshot states and passes now.

**Not verified in the client.** Whether `UNIT_SPELLCAST_SUCCEEDED`'s spell ID is plain in a fight. HealKit's `HoTs.lua` relies on it, and the report line `Your casts this session: N plain, M secret` will show it.

## Round 3: zoom, click-to-cast and timers

Horia asked for two things on 12 Dec 2026. The HUD should hug the character when zoomed in or indoors, and the icons should be clickable with cooldowns shown, "especially the buffs". This reverses the earlier rule that icons are click-through. Only the icon buttons take the mouse, and the player's own click is the only thing that casts.

### API evidence

| API | Use | Evidence | Status |
|---|---|---|---|
| `GetCameraZoom()` | the zoom source | HealKit `Showcase.lua:588` calls it on this client. warcraft.wiki.gg API_GetCameraZoom (saved in `_research/r3`) says it returns the set zoom and ignores collisions | in-client reference use; the value range is probe-only |
| `GetCVar("cameraDistanceMaxZoomFactor")` | probe only (the max zoom) | wiki; not called by any reference | UNVERIFIED-IN-CLIENT, probe |
| `C_NamePlate.GetNamePlateForUnit("player")` | probe only (a personal nameplate to follow) | classic_era `NamePlateDocumentation.lua` lists it; Classic has no personal nameplate by default | UNVERIFIED-IN-CLIENT, probe |
| `IsIndoors()` | the indoor cap: walls push the camera in, and `GetCameraZoom` does not see that | wiki; Classic-era API, no reference calls it | UNVERIFIED-IN-CLIENT, probe |
| `CVAR_UPDATE` | not used; zoom is polled | HealKit `Config.lua:2249` registers it | not needed |
| `SecureActionButtonTemplate`, `type`/`spell`/`unit` attributes | the click-to-cast icon | Moonwell `Buffs.lua:493-506` and HealKit `BuffHelper.lua:1650-1652` on this client; classic_era `SecureTemplates.lua:387-395` (`spell` by name means `CastSpellByName`, the highest rank) | in-client reference use |
| `RegisterForClicks("AnyUp", "AnyDown")` and `useOnKeyDown = false` | one cast per click, on mouse up | Moonwell `Buffs.lua:506`; HealKit `Config.lua:1054`; `SecureTemplates.lua:790-808` (a mouse press never uses key-down) | in-client reference use |
| `SetPassThroughButtons("RightButton")` | right-drag still turns the camera when it starts on an icon | HealKit `Bindings.lua:190-191` (out of combat, in `pcall`) | in-client reference use |
| `GameTooltip:SetSpellByID` | hover tooltip | HealKit `FrameAuras.lua:131`, `Config.lua:569` | in-client reference use |
| `CooldownFrameTemplate` countdown numbers | spell cooldown numbers | Horia's 12 Dec screenshot shows the client's own numbers on Seal (13) and Judgement (9) | seen in client |
| `InCombatLockdown()` | the lockdown gate | wiki API_InCombatLockdown (saved): Show, Hide, attributes and anchors are blocked on protected frames, their parents and the frames they are anchored to | docs, matching Moonwell `Frames.lua:61-120` |

### Zoom

`Zoom.lua` probes each candidate at login and in the report. For each it records whether it exists, the value's type and a sample. The source is `GetCameraZoom` when it answers a plain number. Without one the HUD keeps the fixed layout and the report says so.

A 0.1 s ticker reads the zoom. It does nothing when the value moved less than 0.05 yd. Otherwise:

- t = clamp((zoom - NEAR) / (FAR - NEAR), 0, 1)
- spread = lerp(SPREAD_NEAR, 1, t)
- scale = lerp(SCALE_NEAR, 1, t)

| Constant | Value | Why |
|---|---|---|
| `NEAR` | 2 yd | about the closest third-person zoom |
| `FAR` | 15 yd | Horia's "outside looks ok": from here out, the exact fixed layout |
| `SPREAD_NEAR` | 2.2 | the icon offsets from the feet point are multiplied by this, so the ring opens around a model that fills the screen |
| `SCALE_NEAR` | 1.3 | the icons grow a little with the model |
| `STEP` | 0.05 yd | smaller moves are ignored |
| `INDOOR_ZOOM` | 6 yd | indoors the zoom used is at most this. The camera is usually pushed in there (a heuristic, Fable R3 B1) |

At zoom 15 or more, both factors are exactly 1, so the layout is byte-for-byte the fixed one. `/lw zoom off` uses factors of 1 too. `/lw move` still moves the feet point, and the spread applies around it. No camera function is hooked or called. Reading `GetCameraZoom` is the only contact.

### Secure icons

Each spell icon is one `SecureActionButtonTemplate` button from the single factory `Icons.NewButton`. It is a child of the plain, mouse-off root, at the icon's size. It sets these attributes:

- `type1 = "spell"`, with `spell1` the rank-free spell name, which casts the highest known rank;
- `useOnKeyDown = false`;
- `unit1 = "player"` for seals, auras, Righteous Fury and Blessings;
- no unit for the rest, so they act on the target like an action button, and a helpful spell with no friendly target follows the client's own auto self-cast.

The left button casts. The right button passes through to the world. `/lw click off` turns the mouse off on every button, which gives back the fully click-through HUD (Fable R3 B2). If `SetPassThroughButtons` fails, that button's mouse is turned off, so a right-drag is never eaten. The report says which buttons it affected. The visual icon (textures, sweep, text, border, glow) is a plain child frame of the button with the mouse off. The Seal icon casts the seal it shows (the last one tracked out of combat). Mana and consumables cast nothing.

### Combat lockdown

- In combat the client blocks these on a protected frame, its parents and any frame it is anchored to: Show, Hide, SetPoint, ClearAllPoints, SetAllPoints, SetScale, SetSize, SetWidth, SetHeight, SetParent, SetAttribute, EnableMouse, RegisterForClicks, SetPassThroughButtons, SetFrameStrata and SetFrameLevel. A `pcall` does not help, because the client still raises `ADDON_ACTION_BLOCKED`. Sources: wiki API_InCombatLockdown and Secure_Execution_and_Tainting (saved in `_research/r3`), Moonwell `Frames.lua:61-120`, HealKit `Bindings.lua:190`.
- A button is created, shown, hidden, moved, scaled or given attributes only out of combat, and the gate is `InCombatLockdown()` at call time. In combat that work goes to `Lockdown.Run(name, fn)`: one job per name, the last write wins, and the jobs run in order on `PLAYER_REGEN_ENABLED`. The jobs are `place` (the feet point) and `layout` (every button's attributes, point, scale, show and mouse). A flush that still finds lockdown retries 6 times, 0.5 s apart.
- An icon first needed in combat (a load or `/reload` mid-fight, or a spell learned mid-fight) is drawn on a plain, display-only holder, because no secure button may be made in combat. After combat its drawing moves onto a new button (Fable R3 M2 W1).
- Plain trackers (mana, consumables) also hold their point and scale in combat once shown, so none drifts over a frozen button (Fable R3 M2 B1).
- The right, middle and side mouse buttons pass through the icon buttons. Only the left button casts.
- The root is a parent of protected frames, so it is never moved, shown or hidden in combat either. `/lw move`, `/lw layout`, `/lw zoom` and the options nudges save the setting at once. They queue the layout and say "after combat" in one short HUD line.
- In combat the visual frames change freely: texture, desaturation, colour, alpha, cooldown and text. An icon that would hide is dimmed until combat ends, never alpha 0, so no invisible button can cast. An icon that newly appears in combat waits for the end of combat.
- Zoom changes in combat coalesce into one `layout` job. Known limit: the HUD does not follow the zoom during a fight (the brief's rule). It moves once when the fight ends.
- The Seal button casts the seal shown when combat started. A swap from the action bar mid-fight changes the icon's art but not its click until the fight ends.
- There are no hooks, no Blizzard globals written and no secure snippets.

### Timers and states

- **Spell cooldowns.** The client's sweep with its own numbers. The GCD alone shows nothing, as before.
- **Buff icons** (seal, aura, Righteous Fury, Blessings). The sweep comes from the aura's expiry and length in `Auras.lua`, never a hardcoded duration. The client's numbers are hidden, and the icon's own text shows `59`, `1:30` or `12m`. The text turns warn-red in the last 10 s for a buff under 5 minutes long, and in the last 60 s for a longer one (`/lw set warnshort` and `/lw set warnlong`). A missing buff is grey with the orange warn border (the same border as before, now drawn as thin strips). A buff that can't be read is unknown, drawn lit with `?`.
