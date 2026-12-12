// Lightwell round 4 settings mockups. Loads after hud.js. It replaces hud.js's `place` with the settings
// planner from docs/DESIGN-R4.md ("How the groups are placed when you move them"): each group on the left,
// the right or under, inner to outer by one priority, at most three groups a side and two under, the
// space between groups and the clear zone size as settings. It also draws the settings window.

const SET = {
  gap: 20,
  zone: 1,
  place: { auras: "left", buffs: "left", heals: "right", strike: "under", guard: "right" },
};
const PRIORITY = ["strike", "heals", "buffs", "guard", "auras"];
const CAP = { auras: 2, buffs: 3, heals: 2, guard: 3, strike: 3 };
const GROUP_LABEL = { auras: "AURAS", buffs: "BUFFS", heals: "HEALS", strike: "UTILITIES", guard: "UTILITIES" };

function place(groups, spread, iconScale) {
  const a = 32 * iconScale;
  const b = 36 * iconScale;
  const flankPitch = a + 4;
  const stripPitch = b + 4;
  const zone = { half: ZONE.half * SET.zone * spread, top: ZONE.top * SET.zone * spread, bottom: ZONE.bottom * SET.zone * spread };
  const slots = [];
  const notes = [];
  const top = FLANK_TOP * spread;
  for (const side of [-1, 1]) {
    let start = zone.half + MARGIN + a / 2;
    for (const key of PRIORITY.filter((k) => SET.place[k] === (side < 0 ? "left" : "right"))) {
      const columns = columnsOf(groups[key] || [], CAP[key]);
      columns.forEach((column, c) => {
        const x = side * (start + c * flankPitch);
        column.forEach((item, r) => slots.push({ item, x, y: top - r * flankPitch, size: a }));
      });
      const outer = start + (columns.length - 1) * flankPitch;
      const rows = Math.max(1, ...columns.map((column) => column.length));
      notes.push({ key, label: GROUP_LABEL[key], x1: Math.min(side * start, side * outer) - a / 2, x2: Math.max(side * start, side * outer) + a / 2, y1: top + a / 2, y2: top - (rows - 1) * flankPitch - a / 2 });
      start = outer + flankPitch + SET.gap;
    }
  }
  const lowestFlank = top - (PER_COLUMN - 1) * flankPitch - a / 2;
  const stripTop = Math.min(zone.bottom - MARGIN, lowestFlank - 4);
  const under = PRIORITY.filter((k) => SET.place[k] === "under");
  const linesEach = under.length > 1 ? 1 : 2;
  let line = 0;
  let edge = 0;
  for (const key of under) {
    let items = groups[key] || [];
    if (items.length > linesEach * 8) items = items.slice(0, linesEach * 8 - 1).concat([{ more: items.length - (linesEach * 8 - 1) }]);
    const lines = [];
    items.forEach((item, i) => (lines[Math.floor(i / 8)] = lines[Math.floor(i / 8)] || []).push(item));
    const first = line;
    for (const row of lines) {
      const y = stripTop - b / 2 - line * stripPitch;
      const x0 = -((row.length - 1) * stripPitch) / 2;
      edge = Math.max(edge, -x0 + b / 2);
      row.forEach((item, i) => slots.push({ item, x: x0 + i * stripPitch, y, size: b }));
      line += 1;
    }
    if (lines.length > 0) {
      const half = ((lines[0].length - 1) * stripPitch) / 2 + b / 2;
      const y1 = stripTop - first * stripPitch;
      notes.push({ key, label: GROUP_LABEL[key], strip: true, x1: -half, x2: half, y1, y2: y1 - b - (lines.length - 1) * stripPitch });
    }
  }
  const trackerStart = Math.max(zone.half, edge) + MARGIN + b / 2;
  (groups.tracker || []).forEach((item, i) => slots.push({ item, x: trackerStart + i * stripPitch, y: stripTop - b / 2, size: b }));
  return { slots, notes, spread, iconScale, zone };
}

// ---- the window ----

const TABS = ["Spells", "Display", "Layout", "Profiles"];
const px = (v) => v + "px";
const h = (x, y, text, cls = "") => `<div class="h ${cls}" style="left:${px(x)};top:${px(y)}">${text}</div>`;
const t = (x, y, text, cls = "", extra = "") => `<div class="t ${cls}" style="left:${px(x)};top:${px(y)};${extra}">${text}</div>`;
const tr = (y, text, cls = "") => `<div class="t ${cls}" style="right:14px;top:${px(y)}">${text}</div>`;
const rule = (x, y, w) => `<div class="rule" style="left:${px(x)};top:${px(y)};width:${px(w)}"></div>`;
const btn = (x, y, text, cls = "", w) => `<div class="btn ${cls}" style="left:${px(x)};top:${px(y)};${w ? "width:" + px(w) + ";padding-left:0;padding-right:0" : ""}">${text}</div>`;
const clock = (x, y) => `<div class="clock" style="left:${px(x)};top:${px(y)}"></div>`;

function cb(x, y, on, label, cls = "") {
  return `<div class="cb ${on ? "on" : ""}" style="left:${px(x)};top:${px(y)}"></div>` + t(x + 25, y + 1, label, cls);
}

function slider(x, y, w, frac, value) {
  const inner = w - 44;
  return `<div class="slider" style="left:${px(x)};top:${px(y)};width:${px(w)}">` +
    `<div class="step" style="left:0">&#9664;</div><div class="track"></div>` +
    `<div class="fill" style="width:${px(inner * frac)}"></div><div class="thumb" style="left:${px(22 + inner * frac)}"></div>` +
    `<div class="step" style="right:0">&#9654;</div><div class="value" style="left:${px(w + 8)}">${value}</div></div>`;
}

function mini(x, y, id) {
  const f = FAMILIES[id];
  return `<div class="mini" style="left:${px(x)};top:${px(y)}"><div class="art" style="background:radial-gradient(circle at 40% 35%, hsl(${f.hue} 70% 60%) 0%, hsl(${f.hue} 60% 32%) 55%, hsl(${f.hue} 55% 13%) 100%)"></div>` +
    `<svg viewBox="0 0 24 24">${MOTIFS[f.motif]}</svg></div>`;
}

function windowHTML(tab, body, title = "Lightwell") {
  const tabs = TABS.map((name) => `<div class="tab ${name === tab ? "sel" : "off"}" style="position:relative;top:auto">${name}</div>`).join("");
  return `<div class="frame"></div><div class="titlebar"></div><div class="title">${title}</div><div class="portrait"></div><div class="close">&#10005;</div>` +
    `<div style="position:absolute;left:66px;top:34px;height:28px;display:flex;gap:3px;align-items:flex-end">${tabs}</div>` +
    `<div class="inset"></div><div class="pg">${body}</div>`;
}

function drawWindow(root, left, top, scale, tab, body) {
  const win = el("div", "win wow", { left: px(left), top: px(top), transform: `scale(${scale})` });
  win.innerHTML = windowHTML(tab, body);
  root.appendChild(win);
}

// ---- pages ----

function spellRow(x, y, id, name, rank, on) {
  return `<div class="cb ${on ? "on" : ""}" style="left:${px(x)};top:${px(y)}"></div>` + mini(x + 25, y, id) +
    t(x + 50, y + 1, name + (rank ? ` <span style="color:#a8a8a8">(rank ${rank})</span>` : "") + (on ? "" : ` <span style="color:#ff9a2a">hidden</span>`), on ? "" : "grey");
}

function pageSpells() {
  const left = [
    ["AURAS", [["devotion", "Devotion Aura", 4], ["retribution", "Retribution Aura", 2], ["concentration", "Concentration Aura"], ["shadowResistance", "Shadow Resistance Aura", 1]]],
    ["BUFFS", [["sealRighteousness", "Seal of Righteousness", 4], ["sealCrusader", "Seal of the Crusader", 3], ["sealFury", "Seal of Fury", 3], ["sealJustice", "Seal of Justice", 0, false], ["sealLight", "Seal of Light", 1],
      ["righteousFury", "Righteous Fury"], ["might", "Blessing of Might", 3], ["wisdom", "Blessing of Wisdom", 2], ["kings", "Blessing of Kings"]]],
    ["HEALS", [["holyLight", "Holy Light", 5], ["flash", "Flash of Light", 2]]],
  ];
  const right = [
    ["UTILITIES &middot; STRIKE", [["judgement", "Judgement"], ["holyStrike", "Holy Strike", 4], ["consecration", "Consecration", 2], ["exorcism", "Exorcism", 2], ["hammer", "Hammer of Justice", 2], ["turnUndead", "Turn Undead", 1, false]]],
    ["UTILITIES &middot; GUARD", [["divineProtection", "Divine Protection", 2], ["bop", "Blessing of Protection", 2], ["layOnHands", "Lay on Hands", 2], ["purify", "Purify"], ["freedom", "Blessing of Freedom"], ["divineIntervention", "Divine Intervention"], ["redemption", "Redemption", 2]]],
  ];
  let html = t(16, 10, "Tick the spells you want on the HUD. Untick one to hide its icon.", "grey small") + tr(10, "Profile: shared", "gold small");
  for (const [x, column] of [[14, left], [306, right]]) {
    let y = 40;
    for (const [title, rows] of column) {
      html += h(x, y, title);
      y += 26;
      for (const [id, name, rank, on] of rows) {
        html += spellRow(x, y, id, name, rank, on !== false);
        y += 21;
      }
      y += 8;
    }
  }
  html += rule(16, 474, 570) + btn(16, 488, "Show all") +
    t(112, 484, "Spells you learn later start shown.<br>Hiding a spell applies out of combat.", "grey small") +
    t(16, 530, "2 hidden: Seal of Justice, Turn Undead.", "small");
  return html;
}

function pageDisplay() {
  const features = ["Buff timers (seal, aura, Fury)", "Oath of Light", "Light's Vigil", "Holy Shock", "Infusion of Light", "Divine Favor and Lay on Hands",
    "Forbearance warning", "Seal and Judgement", "Cleanse helper", "Mana forecast", "Blessings and aura", "Consumable reminders"];
  let html = t(16, 10, "How the HUD looks, and the alerts it shows.", "grey small") + tr(10, "Profile: shared", "gold small") +
    h(16, 38, "OPACITY AND SIZE") +
    t(16, 66, "Out of combat") + slider(150, 63, 330, 0.1 / 0.7, "40%") +
    t(172, 89, "30% &nbsp;&#8230;&nbsp; No fade (100%). In combat: always 100%.", "grey small") +
    t(16, 118, "Icon size") + slider(150, 115, 330, 0.3 / 0.7, "100%") +
    cb(16, 150, true, "Show group labels (only ever out of combat)") +
    cb(16, 174, true, "Grow and spread with the camera zoom") +
    cb(16, 198, true, "Left-click on an icon casts it") +
    h(16, 236, "ALERTS AND TEXT");
  features.forEach((label, i) => (html += cb(i < 6 ? 16 : 300, 262 + (i % 6) * 22, true, label)));
  html += cb(16, 400, false, "Text panel (the v1 lines)") + cb(300, 400, false, "Sound: the tank has no Oath") + h(16, 436, "NUMBERS");
  [["Oath expiry warning", 0.14, "5 min"], ["Long fight", 0.24, "8 min"], ["Warning, buffs under 5 min", 0.17, "10 s"], ["Warning, buffs of 5 min or more", 0.1, "60 s"]]
    .forEach(([label, frac, value], i) => (html += t(16, 464 + i * 28, label) + slider(262, 461 + i * 28, 240, frac, value)));
  html += `<div class="fadebottom" style="top:540px"></div>` +
    `<div class="scrollbar" style="right:4px;top:34px;height:534px"><div class="knob" style="top:2px;height:400px"></div></div>`;
  return html;
}

function placementDiagram(x, y) {
  const box = (bx, by, w, hh, text, gold) => `<div style="position:absolute;left:${px(x + bx)};top:${px(y + by)};width:${px(w)};height:${px(hh)};border:1px solid ${gold ? "rgba(255,209,0,0.8)" : "rgba(200,200,200,0.5)"};border-radius:3px;font:12px Arial;color:${gold ? "#ffd100" : "#ccc"};text-align:center;line-height:${px(hh - 2)}">${text}</div>`;
  return `<div style="position:absolute;left:${px(x + 70)};top:${px(y)};width:110px;height:92px;border:1.5px dashed rgba(170,230,255,0.7);border-radius:6px"></div>` +
    `<div style="position:absolute;left:${px(x + 70)};top:${px(y + 36)};width:110px;text-align:center;font:12px Arial;color:rgba(190,235,255,0.9)">clear zone</div>` +
    box(36, 6, 30, 60, "Buffs") + box(2, 6, 30, 60, "Auras") + box(184, 6, 30, 60, "Guard") +
    box(85, 98, 80, 18, "Strike") + box(85, 120, 80, 18, "Heals", true);
}

function pageLayout(combat) {
  const b = combat ? 32 : 6;
  const diagram = `<div style="position:absolute;left:0;top:0;transform:scale(0.84);transform-origin:0 0">${placementDiagram(0, 0)}</div>`;
  let html = combat ? `<div class="pending" style="top:0">In combat: 2 changes wait for the end of combat (Icon size, Heals placement).</div>` : "";
  html += tr(b + 4, "Profile: Holy", "gold small") + h(16, b + 10, "WHERE EACH GROUP GOES");
  const rows = [["Auras", "left"], ["Buffs", "left"], ["Heals", "under"], ["Utilities &middot; Strike", "under"], ["Utilities &middot; Guard", "right"]];
  rows.forEach(([name, where], i) => {
    const y = b + 38 + i * 30;
    html += t(16, y + 3, name);
    ["left", "right", "under"].forEach((w, j) => (html += btn(150 + j * 70, y, w[0].toUpperCase() + w.slice(1), w === where ? "lit" : "", 64)));
    if (combat && name === "Heals") html += clock(364, y + 4);
  });
  html += t(16, b + 194, "Left: Buffs, Auras &nbsp;&middot;&nbsp; Right: Utilities Guard", "grey small") +
    t(16, b + 212, "Under: Utilities Strike 8 of 8, then Heals 6 of 8", "grey small") +
    `<div style="position:absolute;left:392px;top:${px(b + 40)}">${diagram}</div>` +
    h(16, b + 244, "SPACING") +
    t(16, b + 272, "Space between groups") + slider(190, b + 269, 280, 12 / 40, "20 u") +
    t(16, b + 302, "Clear zone size") + slider(190, b + 299, 280, 0.2 / 0.5, "100%") +
    h(16, b + 338, "POSITION") +
    t(16, b + 367, "X &nbsp;0 &nbsp;&nbsp; Y &nbsp;-100") +
    btn(150, b + 364, "Unlock to drag", combat ? "dim" : "", 140) + btn(300, b + 364, "Center", "", 80) +
    btn(16, b + 404, "Reset layout", "", 130) + t(160, b + 407, "A second click within 3 s confirms.", "grey small") +
    rule(16, 500, 570) +
    t(16, 510, "Layout changes apply out of combat.<br>Made in a fight, they are saved and apply when it ends.", "small wrap", "line-height:17px");
  if (combat) html += t(16, 550, "Unlock to drag: not in combat.", "red small");
  return html;
}

function pageProfiles() {
  return tr(10, "Profile: Holy", "gold small") +
    h(16, 14, "SPEC PROFILES") +
    cb(16, 42, true, "Use a separate profile for each spec") +
    t(41, 66, "Each spec gets its own full profile, copied from the shared one the first<br>time. What you change is saved in the profile of the spec you are in.", "grey small wrap", "width:550px;line-height:17px") +
    h(16, 116, "SPEC") +
    btn(16, 142, "Auto", "lit", 70) + btn(92, 142, "Protection", "", 100) + btn(198, 142, "Holy", "", 70) +
    t(290, 145, "Auto: Holy (talents 31/5/0)") +
    t(16, 174, "While you level, a talent point can change the spec Auto picks, and with it<br>the profile. Pick Protection or Holy to keep one.", "orange small wrap", "width:570px;line-height:17px") +
    h(16, 222, "PROFILES") +
    t(16, 248, "Shared") + t(170, 248, "used while separate profiles are off", "grey small", "top:250px") +
    t(16, 270, "Protection") + t(170, 272, "copied from Shared on 12 Dec", "grey small") +
    t(16, 292, "Holy", "gold") + t(170, 294, "in use", "gold small") +
    btn(16, 326, "Copy the shared profile into this spec", "", 290) +
    btn(16, 358, "Reset this profile", "", 290) + t(318, 361, "A second click within 3 s confirms.", "grey small") +
    h(16, 404, "THIS CLIENT") +
    t(16, 430, "Dual spec on this client: not found (GetActiveTalentGroup missing).", "small") +
    t(16, 450, "Options &gt; AddOns &gt; Lightwell has a button that opens this window.", "grey small") +
    t(16, 470, "/lw report lists every settings probe in its Settings section.", "grey small") +
    rule(16, 500, 570) +
    t(16, 510, "Profile changes are refused in combat.<br>They change the fade and the layout together.", "small wrap", "line-height:17px");
}

const PAGES = { Spells: pageSpells, Display: pageDisplay, Layout: () => pageLayout(false), Profiles: pageProfiles };

// A close-up: the game screen dimmed, the window at 1.5x on the left, notes on the right.
function closeUp(tab, body, notesHTML) {
  render({ title: "", level: 30, hp: 1, mp: 0.9, fade: 0.4, known: [], lines: [] });
  document.getElementById("caption").style.display = "none";
  const root = document.getElementById("hud");
  root.querySelectorAll(".glabel, .note, .zonebox, .zonetag").forEach((n) => n.remove());
  root.appendChild(el("div", "dimmer"));
  drawWindow(root, 46, 52, 1.5, tab, body);
  root.appendChild(el("div", "notes", null, notesHTML));
}
