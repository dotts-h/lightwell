# Lightwell in-game smoke checklist (ability HUD)

Run this on WoW Forever 1.60.1 with HealKit loaded. Each step lists what you should see. Mark a step **later** when it needs a spell you have not learned yet.

If a step fails, type `/lw report`, press **Copy**, press Ctrl+C, and paste the text with the step number.

## 1. Log in and see your abilities

1. Copy the `Lightwell` folder from the PR's CI artifact (or the repo) to `World of Warcraft\_forever_\Interface\AddOns\Lightwell`, so that `Lightwell.toc` sits directly in it. Log in on the level-13 Human Paladin.
   *Expected:* chat shows one Lightwell line, `Lightwell ready: 12 icons, prot layout. /lw report`. **Ability icons sit around your character**, in Blizzard's action-button frames:
   - **Under your feet, left to right:** the Seal icon (one icon that shows whichever seal is on you), Judgement, Holy Strike, Hammer of Justice.
   - **Left of your character:** Righteous Fury and Devotion Aura in one column, and Blessing of Might in a second column further out.
   - **Right of your character, top to bottom:** Divine Protection, Blessing of Protection, Lay on Hands, Holy Light, Purify.

   The Seal icon, Devotion Aura, Blessing of Might and Righteous Fury are grey and half see-through until you cast them. Devotion Aura and Blessing of Might have an orange border (no aura, no Blessing). If you see fewer than 12 icons, the load line's count and the report's Icons section say which are hidden and why.
2. Type `/reload`.
   *Expected:* the same single chat line and the same icons. No other Lightwell text in chat, then or later.

## 2. Mouse and camera (the most important part)

3. Out of combat, left-click and right-click the world, an NPC and the ground.
   *Expected:* targeting and interaction work exactly as without Lightwell.
4. (Changed in round 3.) Right-click **directly on the icons**: under your feet, on the left and on the right.
   *Expected:* the right click goes through to whatever is behind. No icon casts on a right click. Left-clicking an icon casts it; see step 37.
5. Hold the right mouse button and drag. Start the drag on open ground, then **on top of an icon**.
   *Expected:* the camera and your character turn from every start point. A left-drag that starts on an icon does not turn the camera, because the icon takes the left press, as an action button does. Start left-drags off the icons, or use `/lw click off`.
6. Repeat steps 4 and 5 in combat, with a training dummy or a mob.
   *Expected:* the same.
7. Click-heal with HealKit on its party frames: left, right and modifier clicks, in and out of combat. Include a frame under or next to an icon (move the icons with `/lw move 0 0` if needed, then `/lw move 0 -100` to put them back).
   *Expected:* every HealKit click lands its heal as before.
8. Open `/lw report` and `/lw options`, close them with Close or Escape, and repeat step 7.
   *Expected:* HealKit clicks still land. Only the two open windows ever took clicks.

## 3. Buff state on the icons

9. **Cast each seal you know, one after another** (at 13: Seal of Righteousness and Seal of the Crusader, plus Seal of Fury if your spellbook has it). Wait a few seconds between them.
   *Expected:* after each cast the Seal icon under your feet **changes to that seal's picture**, lights up, and a dark sweep with numbers **counts down from 30**. Casting the next seal swaps the picture and restarts the sweep at 30. It never shows "No seal" or goes grey while a seal is on you, in or out of combat. In `/lw report`, under **Your buffs, last read per icon**, the line `Buff read Seal: on, spell <ID> (<seal name> rank <n>), via …` names it. If it is wrong, copy the report and send it.
10. Let the seal run out (30 s) out of combat.
    *Expected:* the Seal icon goes grey (it keeps the last seal's picture) with no border. If it shows `?` instead, the client hid your buffs at that moment. That is the "unknown" state, never "missing".
11. Cast Devotion Aura.
    *Expected:* its icon lights up and its orange border goes away.
12. Cast Blessing of Might on yourself.
    *Expected:* its icon lights up and its orange border goes away.
13. Cast Righteous Fury.
    *Expected:* its icon lights up. Right-click the buff off: it goes grey again. Solo it never gets a border. In a group, Righteous Fury off gives it an orange border.
14. With Devotion Aura up, let your seal run out and pull a mob.
    *Expected:* in combat with no seal, the Seal icon gets an orange border. It clears when you cast a seal. If the client hides your buffs in combat, it shows `?` and no border instead. It should never border while a seal is on you.

### In combat (needs a target dummy or a mob)

14a. **Enter combat with Righteous Fury, Devotion Aura and Blessing of Might up: all icons stay coloured with timers, no orange square.**
    *Expected:* for the whole fight the left block stays in colour and fully opaque. Righteous Fury and Blessing of Might keep their countdown sweeps from before the pull. Devotion Aura has no timer (it never ends) and stays lit. No icon gets an orange border or turns into a solid orange square. The seal and Judgement keep updating as before.
14b. **Swap seals in combat: the seal icon changes and the timer restarts.** In the same fight cast Seal of the Crusader, then Seal of Righteousness.
    *Expected:* after each cast the Seal icon shows that seal's picture and its sweep restarts at the full length (30 s).
14c. Right after the fight, type `/lw report` and press **Copy**.
    *Expected:* the section **Your buffs, last read per icon** has one `Buff read …` line each for Seal, Aura, Righteous Fury and your Blessings. Each line names the spell and rank, `via` (scan, name, payload, cast), the duration, the expiry, the filter, `in combat yes/no`, `auras hidden/open` and `last error none`. The line `Your casts this session: N with a plain spell ID, M secret` should show M = 0. If 14a or 14b failed, paste this report with the step number. It shows exactly what the client gave in the fight.

## 4. Cooldowns, range and mana

15. Target a mob and cast Judgement.
    *Expected:* a dark clockwise sweep with countdown numbers runs over the Judgement icon until it is ready again. Other icons show no sweep from the global cooldown alone. While your Judgement is on the mob, its time left shows on the icon.
16. Cast Hammer of Justice, Divine Protection and Lay on Hands (on a later fight if you like).
    *Expected:* each gets its own sweep and numbers.
17. After Divine Protection (it puts Forbearance on you).
    *Expected:* Divine Protection, Blessing of Protection and Lay on Hands turn grey with the Forbearance time on them until it ends.
18. Target a hostile mob, then walk away from it.
    *Expected:* Judgement, Holy Strike and Hammer of Justice turn red when it is out of their range, and clear when you walk back. Target a friendly player far away: Holy Light, Blessing of Might, Blessing of Protection, Lay on Hands and Purify turn red. If an icon shows a soft red veil instead, the client gave a secret answer, and that is expected.
19. Spend your mana until you cannot afford Holy Light.
    *Expected:* Holy Light turns blue, and clears as mana comes back.

## 5. Report and commands

20. Type `/lw report`.
    *Expected:* a window with the sections Layout, Icons, Features, Spells and talents, HealKit, Runtime values and Reads. The Layout line says `Protection, by rule 2` (talent points) or `by rule 3` (talents unreadable), with the points read. The Icons section lists each icon as `shown, id <ID>` or `hidden, <why>`. The line `Mouse: N HUD frames checked, 0 take the mouse` must end in 0.
21. Press **Copy**, Ctrl+C, and paste into a text editor.
    *Expected:* the whole report pastes.
22. Type `/lw layout holy`, look, then `/lw layout auto`.
    *Expected:* the icons switch to the Holy layout (only the spells you know), then back to Protection. The reply shows near the HUD for a few seconds, not in chat.
23. Type `/lw text on`, look, then `/lw text off`.
    *Expected:* the v1 text lines appear in a small tooltip panel, and go away again.
24. Type `/lw move 0 -150`, then `/lw move 0 -100`.
    *Expected:* the whole HUD moves down, then back.

## 5b. Round 3: zoom, click-to-cast, timers

Steps marked **(combat)** need a training dummy or a mob.

37. **Click-to-cast, out of combat.** Left-click each icon once, waiting for each cast: Seal, Judgement (with a hostile target), Holy Strike, Hammer of Justice, Righteous Fury, Devotion Aura, Blessing of Might, Divine Protection, Blessing of Protection, Lay on Hands, Holy Light, Purify.
    *Expected:* each click casts that icon's spell once, at your highest rank. Seals, Devotion Aura, Righteous Fury and Blessing of Might always land on you. Holy Light, Purify, Blessing of Protection and Lay on Hands land on your friendly target, or on you with no friendly target if the game's auto self-cast is on. Judgement and Hammer of Justice need a hostile target. The Seal icon casts the seal it shows. Hovering an icon shows the spell's tooltip.
38. **(combat) Click-to-cast in combat.** Repeat step 37 on a dummy or a mob.
    *Expected:* the same. Afterwards, right-drag the camera, left-click a mob and the ground, and click-heal on HealKit's frames.
    *Expected:* all as before. Only a left click right on an icon casts.
39. **Cooldown sweep.** Cast Judgement, then Hammer of Justice.
    *Expected:* a dark sweep with the game's own countdown numbers runs on each until it is ready. The global cooldown alone shows nothing.
40. **Buff timers and the missing state.** Cast a seal, Righteous Fury and Blessing of Might. Have Devotion Aura up.
    *Expected:* the Seal shows its time left as `30`, `29`, … and turns red in its last 10 s. Blessing of Might shows `5:00` counting down (or `60m` on Forever's long Blessings) and turns red in its last 60 s. Righteous Fury shows its time. Devotion Aura is lit with no number. Right-click Blessing of Might off: its icon goes grey and dim. Let the seal run out: the Seal icon goes grey.
41. **Zoom, outdoors.** Outdoors, zoom fully out, then fully in with the mouse wheel.
    *Expected:* fully out, the HUD hugs your character as before. Zooming in, the icons spread out and grow, so they stay around your character and don't cover it. They never sit up by your name.
42. **Zoom, indoors.** Walk into a building or cave and zoom in and out.
    *Expected:* the icons spread out as in step 41, even where the walls push the camera in.
43. Type `/lw zoom off`, then `/lw zoom`, then `/lw zoom on`.
    *Expected:* off puts the icons back in the exact fixed layout at any zoom, and the reply says off. `/lw zoom` says the state and the source (`GetCameraZoom` or `indoors`). On brings the zoom back.
44. Type `/lw zoom off` and `/reload`.
    *Expected:* zoom is still off after the reload. Type `/lw zoom on` afterwards.
45. **(combat) Zoom and move in combat.** In a fight, zoom in and out, then type `/lw move 0 -150`.
    *Expected:* the icons hold still for the whole fight. The move reply ends with "Applies when combat ends." When the fight ends, the icons move once to the new zoom and spot. Type `/lw move 0 -100` to put them back.
46. **(combat) The seal swap.** Cast Seal of Righteousness, then Seal of the Crusader, first out of combat and then in a fight.
    *Expected:* the Seal icon follows each cast, with the new seal's picture and a fresh timer. (In a fight, clicking the Seal icon casts the seal it showed when the fight began; see 14b for swaps from your action bar.)
47. **Report.** Type `/lw report`, press **Copy**, Ctrl+C and paste.
    *Expected:* a section **Zoom and click-to-cast** with:
    - `Zoom: on, source GetCameraZoom, camera <n> yd, used <n> yd, spread <x>, scale <y>`;
    - four `Zoom probe …` lines (present or absent, type, sample);
    - `Click-to-cast: on`;
    - a `Button <icon>: type spell, spell <name>, unit player|target, mouse on, waits for end of combat no` line per icon;
    - `Combat queue: 0 pending (none)`.

    The whole report pastes.

## 6. Another class

25. Log in on any non-Paladin character with Lightwell enabled.
    *Expected:* no chat line, no icons, and `/lw` is an unknown command. Mouse and camera behave as with Lightwell disabled.

## Later (once learned)

26. **Later, level 14: Blessing of Wisdom.** *Expected:* a second icon in the Blessing column, lit while on you.
27. **Later, level 16: Retribution Aura.** *Expected:* an icon under Devotion Aura. Whichever aura is yours is lit, the other grey.
28. **Later, level 20: Consecration, Flash of Light, Blessing of Kings.** *Expected:* Consecration joins the row under your feet, between Holy Strike and Hammer of Justice. Flash of Light joins the right column after Holy Light. Kings joins the Blessings.
29. **Later, talents: Holy Shield and Swift Judgement.** *Expected:* each joins the row with its own cooldown sweep. Swift Judgement sits after Judgement, Holy Shield before Hammer of Justice.
30. **Later, Cleanse (42).** *Expected:* Cleanse replaces Purify in the same place. A debuff you can remove on a party member makes it glow with the count.
31. **Later, Holy talents (most points in Holy).** *Expected:* the load line says `holy layout`, and the report says rule 2. The row under your feet becomes Holy Shock, Holy Light, Flash of Light, Divine Favor, Lay on Hands, Cleanse, Judgement. Seals, auras and Blessings move to the left, and Oath, Vigil and your defensives to the right.
32. **Later, Infusion of Light.** After a Holy Shock or Flash of Light crit: *Expected:* Holy Light and Flash of Light glow, with the buff's time on Holy Light.
33. **Later, Light's Vigil.** Cast it on the tank. *Expected:* the Vigil icon lights with its time. Holy Shock glows with the tank's name on it while the free Shock is up. The Vigil icon glows in its last 8 s.
34. **Later, Oath of Light.** *Expected:* with it on nobody, the Oath icon is grey and glows (tank missing it). On the tank it lights with the time left, and gets an orange border under 5 minutes or when it sits on someone other than the tank.
35. **Later, in combat as Holy.** *Expected:* a mana icon (Major Mana Potion art) shows the time to empty, and glows if that comes before the fight length.
36. **Later, in a dungeon or raid with consumables in your bags, out of combat.** *Expected:* a consumables icon with an orange border and the number of unused flask, Mageblood or oil, showing the first one's art.
