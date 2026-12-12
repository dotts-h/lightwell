# Lightwell in-game smoke checklist (ability HUD)

Run this on WoW Forever 1.60.1 with HealKit loaded. Each step lists what you should see. Mark a step **later** when it needs a spell you have not learned yet.

If a step fails, type `/lw report`, press **Copy**, press Ctrl+C, and paste the text with the step number.

## 1. Log in and see your abilities

1. Copy the `Lightwell` folder from the PR's CI artifact (or the repo) to `World of Warcraft\_forever_\Interface\AddOns\Lightwell`, so that `Lightwell.toc` sits directly in it. **Round 4 adds files: quit and restart the game, a `/reload` is not enough.** Log in on the level-13 Human Paladin.
   *Expected:* chat shows one Lightwell line, `Lightwell ready: 15 icons, Protection spec. /lw for settings` (the number is however many spells your book holds). **Icons sit in four groups around a clear space** in which your character and the mob in front of it stand:
   - **Left, next to your character (BUFFS):** one icon per seal, Seal of Righteousness, Seal of the Crusader and Seal of Fury, in one column; Righteous Fury and Blessing of Might in the next column out.
   - **Left, outermost (AURAS):** Devotion Aura.
   - **Right, next to your character (HEALS):** Holy Light.
   - **Right, outermost (UTILITIES):** Divine Protection, Blessing of Protection, Lay on Hands, Purify, **Redemption**.
   - **Under the clear space (UTILITIES):** Judgement, Holy Strike, Hammer of Justice.

   Out of combat the whole HUD is faded (about 40%) and each group has a small label above it. The seals, Devotion Aura, Blessing of Might and Righteous Fury are grey until you cast them. Devotion Aura and Blessing of Might have an orange border (no aura, no Blessing). If a spell you know has no icon, `/lw report` says why in its Spellbook section.
2. Type `/reload`.
   *Expected:* the same single chat line and the same icons. No other Lightwell text in chat, then or later.

## 2. Mouse and camera (the most important part)

3. Out of combat, left-click and right-click the world, an NPC, the ground, and the mob right in front of you.
   *Expected:* targeting and interaction work exactly as without Lightwell. Nothing of Lightwell sits between your character and the mob.
4. Right-click **directly on the icons** in every group.
   *Expected:* the right click goes through to whatever is behind. No icon casts on a right click. Left-clicking an icon casts it; see step 37.
5. Hold the right mouse button and drag. Start the drag on open ground, then **on top of an icon**.
   *Expected:* the camera and your character turn from every start point. A left-drag that starts on an icon does not turn the camera, because the icon takes the left press. Start left-drags in the clear space, or use `/lw click off`.
6. Repeat steps 4 and 5 in combat, with a training dummy or a mob.
   *Expected:* the same.
7. Click-heal with HealKit on its party frames: left, right and modifier clicks, in and out of combat.
   *Expected:* every HealKit click lands its heal as before.
8. Open `/lw` and `/lw report`, close them with the X, Close or Escape, and repeat step 7.
   *Expected:* HealKit clicks still land. Only the open windows ever took clicks.

## 3. Buff state on the icons

9. **Cast each seal you know, one after another.** Wait a few seconds between them.
   *Expected:* after each cast **that seal's own icon** lights up with a sweep counting down from 30, and the other seal icons go grey. Casting the next seal lights its icon and greys the first. In `/lw report`, under **Your buffs, last read per icon**, the line `Buff read Seal: on, spell <ID> (<seal name> rank <n>), via …` names it.
10. Let the seal run out (30 s) out of combat.
    *Expected:* every seal icon is grey, with no border.
11. Cast Devotion Aura.
    *Expected:* its icon lights up and its orange border goes away.
12. Cast Blessing of Might on yourself.
    *Expected:* its icon lights up and its orange border goes away.
13. Cast Righteous Fury.
    *Expected:* its icon lights up. Right-click the buff off: it goes grey again. Solo it never gets a border. In a group, Righteous Fury off gives it an orange border.
14. With Devotion Aura up, let your seal run out and pull a mob.
    *Expected:* in combat with no seal, the first seal icon gets an orange border. It clears when you cast a seal. It never borders while a seal is on you.

### In combat (needs a target dummy or a mob)

14a. **Enter combat with Righteous Fury, Devotion Aura and Blessing of Might up: all icons stay coloured with timers, no orange square.**
    *Expected:* for the whole fight the HUD is at full opacity, the group labels are gone, and the Buffs and Auras icons stay in colour. Righteous Fury and Blessing of Might keep their countdown sweeps from before the pull. Devotion Aura stays lit with no timer. No icon gets an orange border or turns into a solid orange square.
14b. **Swap seals in combat: the new seal's icon lights and its timer starts.** In the same fight, left-click the Seal of the Crusader icon, then the Seal of Righteousness icon.
    *Expected:* each click casts that seal, its icon lights with a fresh 30 s sweep, and the other seal goes grey.
14c. Right after the fight, type `/lw report` and press **Copy**.
    *Expected:* the section **Your buffs, last read per icon** has one `Buff read …` line each for Seal, Aura, Righteous Fury and your Blessings. The line `Your casts this session: N with a plain spell ID, M secret` should show M = 0. If 14a or 14b failed, paste this report with the step number.

## 4. Cooldowns, range and mana

15. Target a mob and cast Judgement.
    *Expected:* a dark clockwise sweep with countdown numbers runs over the Judgement icon until it is ready again. Other icons show no sweep from the global cooldown alone. While your Judgement is on the mob, its time left shows on the icon.
16. Cast Hammer of Justice, Divine Protection and Lay on Hands (on a later fight if you like).
    *Expected:* each gets its own sweep and numbers.
17. After Divine Protection (it puts Forbearance on you).
    *Expected:* Divine Protection, Blessing of Protection and Lay on Hands turn grey with the Forbearance time on them until it ends.
18. Target a hostile mob, then walk away from it.
    *Expected:* Judgement, Holy Strike and Hammer of Justice turn red when it is out of their range, and clear when you walk back. Target a friendly player far away: Holy Light, Blessing of Protection, Lay on Hands, Purify and Redemption turn red. Blessing of Might no longer tints: its click always casts on you.
19. Spend your mana until you cannot afford Holy Light.
    *Expected:* Holy Light turns blue, and clears as mana comes back.

## 5. Report and commands

20. Type `/lw report`.
    *Expected:* a window with the sections Layout, Spellbook, Features, Spells and talents, HealKit, Runtime values, Settings, Zoom and click-to-cast, your buffs, and Reads. The Layout line says `Spec: Protection, by rule 2` (talent points) or `by rule 3`. The Spellbook section has the lines `Spellbook API: …`, `Spellbook: <n> lines (…), … via skill lines`, `Known by: …`, `Rank check: …`, `Events: …`, one `Group …` line per group, `No group: Sense Undead …`, `Unsorted: none`, `Overflow: none`, `Fit: …`, `Applied layout: …` and `Fade: 0.40 idle, now …`. The line `Mouse: N HUD frames checked, 0 take the mouse` must end in 0.
21. Press **Copy**, Ctrl+C, and paste into a text editor.
    *Expected:* the whole report pastes. **Send this first report back:** its probe lines settle the calls no reference addon uses on this client.
22. Type `/lw spec holy`, look, then `/lw spec auto`.
    *Expected:* the report's Spec line follows. The icons stay where they are (both specs use one geometry). The reply shows near the HUD for a few seconds, not in chat.
23. Type `/lw text on`, look, then `/lw text off`.
    *Expected:* the v1 text lines appear in a small tooltip panel, and go away again.
24. Type `/lw move 0 -150`, then `/lw move 0 -100`.
    *Expected:* the whole HUD moves down, then back.

## 5b. Round 3: zoom, click-to-cast, timers

Steps marked **(combat)** need a training dummy or a mob.

37. **Click-to-cast, out of combat.** Left-click each icon once, waiting for each cast: each seal, Judgement (with a hostile target), Holy Strike, Hammer of Justice, Righteous Fury, Devotion Aura, Blessing of Might, Divine Protection, Blessing of Protection, Lay on Hands, Holy Light, Purify.
    *Expected:* each click casts that icon's spell once, at your highest rank. Seals, Devotion Aura, Righteous Fury and Blessing of Might always land on you. Holy Light, Purify, Blessing of Protection and Lay on Hands land on your friendly target, or on you with no friendly target if the game's auto self-cast is on. Hovering an icon shows the spell's tooltip and brings that icon to full opacity.
38. **(combat) Click-to-cast in combat.** Repeat step 37 on a dummy or a mob, then right-drag the camera, left-click a mob and the ground, and click-heal on HealKit's frames.
    *Expected:* all as before. Only a left click right on an icon casts.
39. **Cooldown sweep.** Cast Judgement, then Hammer of Justice.
    *Expected:* a dark sweep with the game's own countdown numbers runs on each until it is ready. The global cooldown alone shows nothing.
40. **Buff timers and the missing state.** Cast a seal, Righteous Fury and Blessing of Might. Have Devotion Aura up.
    *Expected:* the seal shows its time left as `30`, `29`, … and turns red in its last 10 s. Blessing of Might shows its time and turns red in its last 60 s. Out of combat, an icon whose buff is in its last seconds comes to full opacity. Right-click Blessing of Might off: its icon goes grey and dim.
41. **Zoom, outdoors.** Outdoors, zoom fully out, then fully in with the mouse wheel.
    *Expected:* zooming in, the clear space and the groups spread out and the icons grow a little, but no group reaches the chat, the quest tracker or the action bars.
42. **Zoom, indoors.** Walk into a building or cave and zoom in and out.
    *Expected:* the icons spread out as in step 41, even where the walls push the camera in.
43. Type `/lw zoom off`, then `/lw zoom`, then `/lw zoom on`.
    *Expected:* off puts the icons back at their unzoomed places at any zoom. `/lw zoom` says the state and the source. On brings the zoom back.
44. Type `/lw zoom off` and `/reload`.
    *Expected:* zoom is still off after the reload. Type `/lw zoom on` afterwards.
45. **(combat) Zoom and move in combat.** In a fight, zoom in and out, then type `/lw move 0 -150`.
    *Expected:* the icons hold still for the whole fight. The move reply ends with "Applies when combat ends." When the fight ends, the icons move once to the new zoom and spot. Type `/lw move 0 -100` to put them back.
46. **(combat) The seal swap from your action bar.** Cast Seal of Righteousness, then Seal of the Crusader from your own bars, first out of combat and then in a fight.
    *Expected:* each seal's own icon lights with a fresh timer as you cast it, and the other one goes grey.
47. **Report.** Type `/lw report`, press **Copy**, Ctrl+C and paste.
    *Expected:* the **Zoom and click-to-cast** section has the zoom line, the four zoom probe lines, `Click-to-cast: on`, a `Button <icon>: …` line per icon (each seal its own) and `Combat queue: 0 pending (none)`.

## 5c. Round 4: groups, settings, fade

48. **New spells appear, Redemption included.** Visit the trainer and learn any spell or rank (at 14: Blessing of Wisdom; at 16: Retribution Aura).
    *Expected:* the new spell's icon appears in its group within a moment, with no reload. A new rank keeps the same icon (the report's Group line shows the new rank). Redemption sits in the outer right group (Utilities) at every level from 12. If something you learned has no icon, the report's `Unsorted:` or `No group:` line names it.
49. **The grouping.** Look at the labels out of combat.
    *Expected:* BUFFS and AURAS on the left, HEALS and UTILITIES on the right, UTILITIES again left of the line under the clear space. No label, icon or marker is inside the clear space.
50. **The settings window.** Type `/lw`.
    *Expected:* the Lightwell window opens on the left, over the chat, with four tabs: Spells, Display, Layout, Profiles. The top right says `Profile: shared`. Drag it by its title bar, close it, type `/lw` again: it opens where you left it. Then open the game's Options > AddOns > Lightwell and click **Open Lightwell settings**: the Lightwell window shows in front. (If it opens behind the game's window, close the game's window yourself and say so.)
51. **Hide a spell.** On the Spells page, clear Turn Undead (or any spell you never press).
    *Expected:* its icon goes away at once and its group closes up. Learn a new rank of it later: it stays hidden. **Show all** brings every icon back.
52. **Heals under the feet.** On the Layout page, click **Under** on the Heals row.
    *Expected:* Holy Light (and the other heals) move under the clear space, on the line below the Strike line. The line under the buttons says `Under: Utilities strike 3 of 8, then Heals 1 of 8`. Click **Under** on Buffs: the button is dimmed and the bottom line says `Under holds two groups`. Click **Right** on Heals to put it back.
53. **Fade and no fade.** On the Display page, drag **Out-of-combat opacity** to the right end.
    *Expected:* it reads **No fade** and the HUD is at full opacity out of combat. Drag it back to 40%: about 3 seconds after you stop, the HUD eases down. Target a hostile mob: the HUD comes to full. Clear the target: about 3 s later it fades again.
54. **Unlock, drag, reset.** On the Layout page, click **Unlock to drag** (or type `/lw unlock`).
    *Expected:* the settings window steps aside. Each group gets a thin gold outline, the clear space a blue one, and a small bar reading `Drag to move · right-click: lock` sits beside the clear space's top-left corner. Drag the bar: the outlines follow it, and when you let go the HUD moves there. Right-click the bar: the outlines and bar go away and the window comes back. On the Layout page click **Reset layout** twice: the HUD goes back to its default place.
55. **(combat) Changes made in a fight apply after it.** In a fight, type `/lw`, then on the Display page move **Icon size** up, and on the Spells page clear Hammer of Justice.
    *Expected:* nothing moves and Hammer of Justice keeps its icon and still casts. A red line under the tabs says `In combat: 2 changes wait for the end of combat (hide Hammer of Justice, Icon size).`, and the size slider shows `(after combat)`. Click **Unlock to drag**: the bottom line says `Not in combat`. When the fight ends the icons grow once, Hammer of Justice goes, and the red line clears. Put both back afterwards.
56. **(combat) The window in a fight.** Open `/lw`, then pull a mob.
    *Expected:* the window steps aside when the fight starts and comes back when it ends.
57. **(combat) Regression of round 3.** In one fight: buffs stay lit with timers (14a), a seal swap by click lights the new seal (14b), and a left click on Judgement casts it (38).
    *Expected:* all three as before.

## 6. Another class

25. Log in on any non-Paladin character with Lightwell enabled.
    *Expected:* no chat line, no icons, and `/lw` is an unknown command. Mouse and camera behave as with Lightwell disabled.

## Later (once learned)

26. **Later, level 14: Blessing of Wisdom.** *Expected:* a new icon in the Blessing column of BUFFS, lit while on you.
27. **Later, level 16: Retribution Aura.** *Expected:* an icon under Devotion Aura in AURAS. Whichever aura is yours is lit, the other grey.
28. **Later, level 20: Consecration, Exorcism, Flash of Light, Blessing of Kings.** *Expected:* Consecration and Exorcism join the line under the clear space, Flash of Light joins HEALS after Holy Light, Kings joins the Blessings.
29. **Later, talents: Holy Shield and Swift Judgement.** *Expected:* each joins the Strike line with its own cooldown sweep. Swift Judgement sits after Judgement, Holy Shield after Consecration.
30. **Later, Cleanse (42).** *Expected:* Cleanse replaces Purify in the same place. A debuff you can remove on a party member makes it glow with the count.
31. **Later, Holy talents (most points in Holy).** *Expected:* the load line says `Holy spec`, and the report says rule 2. The icons keep the same four groups; the Holy spells fill HEALS.
32. **Later, Infusion of Light.** After a Holy Shock or Flash of Light crit: *Expected:* Holy Light and Flash of Light glow, with the buff's time on Holy Light.
33. **Later, Light's Vigil.** Cast it on the tank. *Expected:* the Vigil icon lights with its time. Holy Shock glows with the tank's name on it while the free Shock is up. The Vigil icon glows in its last 8 s.
34. **Later, Oath of Light.** *Expected:* with it on nobody, the Oath icon is grey and glows (tank missing it). On the tank it lights with the time left, and gets an orange border under 5 minutes or when it sits on someone other than the tank.
35. **Later, in combat as Holy.** *Expected:* a mana icon (Major Mana Potion art) right of the Strike line shows the time to empty, and glows if that comes before the fight length.
36. **Later, in a dungeon or raid with consumables in your bags, out of combat.** *Expected:* a consumables icon right of the Strike line, with an orange border and the number of unused flask, Mageblood or oil, showing the first one's art.
58. **Later, separate spec profiles.** On the Profiles page, tick **Use a separate profile for each spec**. *Expected:* the top right says `Profile: Protection`. Change the opacity, type `/lw spec holy`: the opacity goes back to the shared value, and the top right says `Profile: Holy`. `/lw spec auto` returns.
