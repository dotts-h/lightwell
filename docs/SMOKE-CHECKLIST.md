# Lightwell in-game smoke checklist

Run this on WoW Forever 1.60.1 with HealKit loaded. Each step lists the expected result. Mark a step **later** when it needs a spell you have not learned yet. At level 13 Protection, those are Oath of Light, Light's Vigil, Holy Shock, Infusion of Light, Divine Favor, Cleanse and the Greater Blessings.

If a step fails, open `/lw report`, press **Copy**, press Ctrl+C, and paste the text with the step number.

## Install and load

1. Close WoW. Download the `Lightwell-<sha>` artifact from the PR's CI run, or copy the repo's `Lightwell` folder. Put it at `World of Warcraft\_forever_\Interface\AddOns\Lightwell`, so that `Lightwell.toc` sits directly inside `AddOns\Lightwell`.
   *Expected:* the folder holds `Lightwell.toc` and 23 `.lua` files.
2. Start WoW. At character select, open AddOns and confirm **Lightwell** is listed and enabled. Do not tick "Load out of date AddOns".
   *Expected:* Lightwell is listed with no "out of date" mark (Interface 16001).
3. Log in as Wystan.
   *Expected:* chat shows exactly one Lightwell line, `Lightwell ready: /lw`. No other Lightwell text appears in chat, then or later.
4. Type `/reload`.
   *Expected:* the same single line again and nothing else.

## Report window

5. Type `/lw report`. Also try `/lw` and `/lightwell`.
   *Expected:* a dark window titled "Lightwell report" opens, with Copy, Refresh and Close. It has sections Features, Spells and talents, HealKit, Runtime values and Reads this session.
6. Press **Copy**, then Ctrl+C, and paste into a text editor.
   *Expected:* the whole report text pastes. Typing in the box does not change it.
7. In the report, check the Features section.
   *Expected (level 13 Prot):* `Seal and Judgement`, `Divine Favor and Lay on Hands`, `Forbearance warning`, `Cleanse helper`, `Mana forecast`, `Blessings and aura` and `Consumable reminders` show `active`. `Oath of Light`, `Light's Vigil`, `Holy Shock` and `Infusion of Light` show `off: needs … (not learned)`.
8. Check the Spells and talents section.
   *Expected:* Holy Light, Seal of Righteousness, Judgement, Devotion Aura, Blessing of Might, Purify, Lay on Hands and Divine Protection read `known`. A `secret` on any line is worth reporting.
9. Check the line `Events this client does not have:`.
   *Expected:* it lists at most `LEARNED_SPELL_IN_TAB`. Report any other name.
10. Press Escape.
    *Expected:* the report closes.

## Mouse and camera (the most important part)

11. Out of combat, with the HUD showing (step 7's features draw rows), left-click and right-click the open world, an NPC and the ground.
    *Expected:* targeting and interaction work exactly as without Lightwell.
12. Left-click and right-click directly **on the Lightwell HUD panel**.
    *Expected:* the click goes through the panel to whatever is behind it. The panel never highlights, drags or eats the click.
13. Hold the left mouse button and drag on the world, then the right mouse button. Start each drag **on top of the HUD panel** too.
    *Expected:* the camera turns, and with the right button your character turns, from every start point.
14. Repeat steps 12 and 13 in combat, with a training dummy or a mob.
    *Expected:* the same.
15. Click-heal with HealKit on its party frames: left, right and modifier clicks, in and out of combat. Include a frame sitting under or next to the Lightwell panel (move the HUD with `/lw move 0 0` if needed).
    *Expected:* every HealKit click lands its heal as before.
16. Open `/lw report` and `/lw options`, then close them with Close or Escape. Repeat step 15.
    *Expected:* HealKit clicks still land. Only the two open windows ever took clicks.

## On the Paladin at level 13

17. Look at the HUD with no target, solo.
    *Expected:* rows such as `No seal · Judgement ready`, `Lay on Hands ready`, and out of combat `Blessing missing: you` and `No aura` (until you cast them). No Oath, Vigil, Holy Shock, Infusion or Divine Favor row.
18. Cast Seal of Righteousness, then Devotion Aura, then Blessing of Might on yourself.
    *Expected:* the seal row shows `Seal of Righteousness <time>`. The Blessing and aura rows disappear.
19. Target a mob and cast Judgement.
    *Expected:* the row shows `Judgement <seconds>` counting down, then `Judgement ready`.
20. Pull a mob and fight it for about 20 s.
    *Expected:* a `Mana …% -N/s … (measured)` row appears in combat and disappears after. If it says `(modelled)` or `?`, your mana reads are secret. Note it from the report's Reads section.
21. Cast Divine Protection (it applies Forbearance).
    *Expected:* `Forbearance on you <time>: no Blessing of Protection, Divine Shield, Divine Protection, Lay on Hands`, and the Lay on Hands row reads `Lay on Hands: Forbearance <time>`.
22. In a group, put a Poison or Disease on a party member (a mob that applies one).
    *Expected:* `Purify: <name> (Poison)`. Clicking still goes through HealKit.
23. Enter a dungeon with a Major Mana Potion in your bags, out of combat.
    *Expected:* `Potion ready`. Carrying nothing else shows no `Missing:` row.
24. Type `/lw tank <name>`, `/lw move 0 -200`, `/lw set fight 10`, and `/lw nonsense`.
    *Expected:* each answers with a short row on the HUD for a few seconds. Nothing appears in chat and no window opens.
25. Type `/lw options`. Untick `Seal and Judgement`, then tick it again. Use the arrows to nudge the HUD.
    *Expected:* the row disappears and returns, and the HUD moves 10 px per click. After `/reload` the choices are kept.

## On another class

26. Log in on any non-Paladin character with Lightwell enabled.
    *Expected:* no chat line at all, no HUD, and `/lw` is an unknown command. Mouse and camera behave as with Lightwell disabled.

## Later (once learned)

27. **Later, Divine Favor (Holy talent).** *Expected:* `Divine Favor ready`, or its cooldown time.
28. **Later, Cleanse.** *Expected:* the helper switches to `Cleanse:` and also lists Magic.
29. **Later, Holy Shock (about level 30).** *Expected:* `Holy Shock ready`, or the seconds left after a cast.
30. **Later, Infusion of Light.** After a Holy Shock or Flash of Light crit: *Expected:* `Infusion: next Holy Light is faster <time>` while the buff lasts. The report says it is read from the buff.
31. **Later, Illumination.** *Expected:* the report's Runtime values show `Illumination r/5: refunds N% …` with its source: the tooltip if it holds a real number, else the setting (default 50 %).
32. **Later, Light's Vigil (about level 40).** Cast it on the tank. *Expected:* `Vigil: <tank> 30s` counting down and the gold cue `Holy Shock <tank>: party heal, no cooldown`, red in the last 8 s. The Holy Shock row reads `… · free on <tank>`. After the Shock on the tank, Holy Shock shows no new cooldown.
33. **Later, Oath of Light.** Cast it on the tank (`/lw tank <name>`, focus, or the Tank role). *Expected:* `Oath: <tank> 60m` counting down, red under 5 minutes. With it on nobody: `Oath missing on <tank>`. `/lw sound on` plays the raid warning once when it goes missing, unless HealKit already watches Oath.
34. **Later, Sanctified Judgement.** *Expected:* the seal row ends with `SJ N%`. The report says whether N came from the tooltip or from the setting scaled by rank.
35. **Later, Greater Blessings.** *Expected:* a Greater Blessing counts as a Blessing in the missing list.
36. **Later, in a raid with consumables.** With a Flask of Distilled Wisdom, a Mageblood item, mana oil, potions and runes in your bags, out of combat in the raid: *Expected:* `Missing: Flask, Mageblood, Mana Oil` for those not active, and `Potion …` and `Rune …` timers. In combat the mana row carries the same timers.
