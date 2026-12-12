// Lightwell round 4 mockup: a 1920x1080 game screen with the HUD placed by the planner rules in
// docs/DESIGN-R4.md ("Where each group sits" and "Out of the mouse's way"): the clear zone, flank groups
// packed outward from it, the Strike strip under it, trackers right of it, pitch = icon + 4 u, and the
// fit that scans the spread down until every slot is inside the safe box.

const U = 1.40625;
const CENTRE = { x: 960, y: 540 };
const FEET_OFFSET = -100;
const ZONE = { half: 224, top: 330, bottom: -60 };
const SAFE = { half: 683.3 - 200, top: 384 - 8, bottom: -384 + 100 };
const FLANK_TOP = 150;
const PER_COLUMN = 5;
const GROUP_GAP = 20;
const MARGIN = 8;

const FAMILIES = {
  devotion: { label: "Devotion<br>Aura", group: "auras", order: 10, motif: "aura", hue: 210 },
  retribution: { label: "Retri-<br>bution", group: "auras", order: 20, motif: "aura", hue: 30 },
  concentration: { label: "Concen-<br>tration", group: "auras", order: 30, motif: "aura", hue: 270 },
  shadowResistance: { label: "Shadow<br>Resist", group: "auras", order: 40, motif: "aura", hue: 285 },
  frostResistance: { label: "Frost<br>Resist", group: "auras", order: 50, motif: "aura", hue: 195 },
  fireResistance: { label: "Fire<br>Resist", group: "auras", order: 60, motif: "aura", hue: 12 },
  sealRighteousness: { label: "Seal of<br>Right.", group: "buffs", shelf: "seal", order: 10, motif: "seal", hue: 45 },
  sealCrusader: { label: "Seal of<br>Crusader", group: "buffs", shelf: "seal", order: 20, motif: "seal", hue: 0 },
  sealFury: { label: "Seal of<br>Fury", group: "buffs", shelf: "seal", order: 30, motif: "seal", hue: 20 },
  sealJustice: { label: "Seal of<br>Justice", group: "buffs", shelf: "seal", order: 40, motif: "seal", hue: 230 },
  sealLight: { label: "Seal of<br>Light", group: "buffs", shelf: "seal", order: 50, motif: "seal", hue: 55 },
  sealWisdom: { label: "Seal of<br>Wisdom", group: "buffs", shelf: "seal", order: 60, motif: "seal", hue: 200 },
  righteousFury: { label: "Right.<br>Fury", group: "buffs", shelf: "blessing", order: 80, motif: "flame", hue: 8 },
  might: { label: "Bless.<br>Might", group: "buffs", shelf: "blessing", order: 90, motif: "bless", hue: 0 },
  wisdom: { label: "Bless.<br>Wisdom", group: "buffs", shelf: "blessing", order: 100, motif: "bless", hue: 205 },
  kings: { label: "Bless.<br>Kings", group: "buffs", shelf: "blessing", order: 110, motif: "bless", hue: 280 },
  holyLight: { label: "Holy<br>Light", group: "heals", order: 10, motif: "sun", hue: 48 },
  flash: { label: "Flash of<br>Light", group: "heals", order: 20, motif: "sun", hue: 60 },
  holyShock: { label: "Holy<br>Shock", group: "heals", order: 30, motif: "sun", hue: 40 },
  divineFavor: { label: "Divine<br>Favor", group: "heals", order: 40, motif: "sun", hue: 52 },
  vigil: { label: "Light's<br>Vigil", group: "heals", order: 50, motif: "sun", hue: 35 },
  oath: { label: "Oath of<br>Light", group: "heals", order: 60, motif: "sun", hue: 28 },
  judgement: { label: "Judge-<br>ment", group: "strike", order: 10, motif: "hammer", hue: 40 },
  holyStrike: { label: "Holy<br>Strike", group: "strike", order: 20, motif: "sword", hue: 48 },
  consecration: { label: "Conse-<br>cration", group: "strike", order: 30, motif: "sun", hue: 25 },
  exorcism: { label: "Exor-<br>cism", group: "strike", order: 50, motif: "sword", hue: 15 },
  hammerOfWrath: { label: "Hammer<br>Wrath", group: "strike", order: 60, motif: "hammer", hue: 5 },
  holyWrath: { label: "Holy<br>Wrath", group: "strike", order: 70, motif: "sun", hue: 50 },
  hammer: { label: "Hammer<br>Justice", group: "strike", order: 80, motif: "hammer", hue: 215 },
  turnUndead: { label: "Turn<br>Undead", group: "strike", order: 90, motif: "skull", hue: 100 },
  divineProtection: { label: "Divine<br>Prot.", group: "guard", order: 110, motif: "shield", hue: 210 },
  divineShield: { label: "Divine<br>Shield", group: "guard", order: 120, motif: "shield", hue: 48 },
  bop: { label: "Bless.<br>Protect.", group: "guard", order: 130, motif: "bless", hue: 190 },
  layOnHands: { label: "Lay on<br>Hands", group: "guard", order: 140, motif: "hand", hue: 45 },
  purify: { label: "Purify", group: "guard", order: 150, motif: "drop", hue: 180 },
  cleanse: { label: "Cleanse", group: "guard", order: 150, motif: "drop", hue: 170, replaces: "purify" },
  freedom: { label: "Bless.<br>Freedom", group: "guard", order: 160, motif: "bless", hue: 160 },
  sacrifice: { label: "Bless.<br>Sacrif.", group: "guard", order: 170, motif: "bless", hue: 350 },
  divineIntervention: { label: "Divine<br>Interv.", group: "guard", order: 180, motif: "hand", hue: 55 },
  redemption: { label: "Redem-<br>ption", group: "guard", order: 190, motif: "hand", hue: 60 },
  mana: { label: "Mana<br>potion", group: "tracker", order: 1, motif: "drop", hue: 225 },
};

const FLANKS = {
  buffs: { side: -1, columns: 3, label: "BUFFS" },
  heals: { side: 1, columns: 2, label: "HEALS" },
  auras: { side: -1, columns: 2, after: "buffs", label: "AURAS" },
  guard: { side: 1, columns: 3, after: "heals", label: "UTILITIES" },
};

const MOTIFS = {
  aura: '<circle cx="12" cy="12" r="3.2" fill="#fff6d0"/><circle cx="12" cy="12" r="7" fill="none" stroke="#fff6d0" stroke-width="1.6"/><circle cx="12" cy="12" r="10.5" fill="none" stroke="#fff6d0" stroke-width="1" opacity="0.6"/>',
  seal: '<circle cx="12" cy="12" r="9" fill="none" stroke="#fff3c4" stroke-width="2"/><path d="M12 5v14M5 12h14" stroke="#fff3c4" stroke-width="2.2"/>',
  flame: '<path d="M12 2c2 4 6 6 6 11a6 6 0 0 1-12 0c0-3 2-4 2-7 2 1 3 3 3 5 1-2 1-6 1-9z" fill="#ffe0a0"/>',
  bless: '<path d="M12 21c-5-3-8-6-8-10l8-6 8 6c0 4-3 7-8 10z" fill="none" stroke="#fff3c4" stroke-width="1.8"/><path d="M8 11l4-3 4 3" stroke="#fff3c4" stroke-width="1.6" fill="none"/>',
  sun: '<circle cx="12" cy="12" r="4.5" fill="#fff7d6"/><g stroke="#fff7d6" stroke-width="1.6"><path d="M12 1.5v4M12 18.5v4M1.5 12h4M18.5 12h4M4.5 4.5l2.8 2.8M16.7 16.7l2.8 2.8M4.5 19.5l2.8-2.8M16.7 7.3l2.8-2.8"/></g>',
  hammer: '<rect x="5" y="3" width="14" height="7" rx="1.5" fill="#f2e6c8"/><rect x="10.6" y="9" width="2.8" height="13" fill="#c9a26a"/>',
  sword: '<path d="M12 1l2.2 3v11h-4.4V4z" fill="#f2ecdc"/><rect x="6.5" y="15" width="11" height="2.2" fill="#d9b46a"/><rect x="11" y="17" width="2" height="5" fill="#b38b52"/>',
  shield: '<path d="M12 2l8 3v6c0 5-3.5 9-8 11-4.5-2-8-6-8-11V5z" fill="none" stroke="#fff3c4" stroke-width="2"/><path d="M12 6v12M7.5 10.5h9" stroke="#fff3c4" stroke-width="1.8"/>',
  hand: '<path d="M7 21v-8l-2-3 1.5-1 2.5 2.5V4.5a1.2 1.2 0 0 1 2.4 0V10V3a1.2 1.2 0 0 1 2.4 0v7V4a1.2 1.2 0 0 1 2.4 0v7V6.5a1.2 1.2 0 0 1 2.4 0V14c0 4-2 7-6 7z" fill="#fff0c8"/>',
  drop: '<path d="M12 2c3 5 6 8 6 12a6 6 0 0 1-12 0c0-4 3-7 6-12z" fill="#e8fbff"/>',
  skull: '<circle cx="12" cy="10" r="7" fill="#efe9d6"/><rect x="8.5" y="15" width="7" height="5" rx="1" fill="#efe9d6"/><circle cx="9.3" cy="10" r="1.8" fill="#222"/><circle cx="14.7" cy="10" r="1.8" fill="#222"/>',
};

// UI units relative to the feet point F (up is +y) to screen pixels.
function toPx(x, y) {
  return { x: CENTRE.x + x * U, y: CENTRE.y - (FEET_OFFSET + y) * U };
}

function columnsOf(items, cap) {
  const columns = [];
  let shelf;
  for (const item of items) {
    const current = columns[columns.length - 1];
    if (!current || current.length === PER_COLUMN || item.family.shelf !== shelf) columns.push([item]);
    else current.push(item);
    shelf = item.family.shelf;
  }
  if (columns.length === 0) columns.push([]);
  let hidden = 0;
  while (columns.length > cap) hidden += columns.pop().length;
  if (hidden > 0) {
    const last = columns[columns.length - 1];
    if (last.length === PER_COLUMN) hidden += 1, last.pop();
    last.push({ more: hidden });
  }
  return columns;
}

// The planner at one spread and icon scale: flanks first, then the strip, then the trackers.
function place(groups, spread, iconScale) {
  const a = 32 * iconScale;
  const b = 36 * iconScale;
  const flankPitch = a + 4;
  const stripPitch = b + 4;
  const slots = [];
  const notes = [];
  const outermost = {};
  const top = FLANK_TOP * spread;
  for (const key of ["buffs", "heals", "auras", "guard"]) {
    const spec = FLANKS[key];
    const columns = columnsOf(groups[key] || [], spec.columns);
    const start = spec.after ? outermost[spec.after] + flankPitch + GROUP_GAP : ZONE.half * spread + MARGIN + a / 2;
    columns.forEach((column, c) => {
      const x = spec.side * (start + c * flankPitch);
      column.forEach((item, r) => slots.push({ item, x, y: top - r * flankPitch, size: a }));
    });
    outermost[key] = start + (columns.length - 1) * flankPitch;
    const inner = spec.side * start;
    const outer = spec.side * outermost[key];
    const rows = Math.max(1, ...columns.map((column) => column.length));
    notes.push({ label: spec.label, x1: Math.min(inner, outer) - a / 2, x2: Math.max(inner, outer) + a / 2, y1: top + a / 2, y2: top - (rows - 1) * flankPitch - a / 2 });
  }
  const lowestFlank = top - (PER_COLUMN - 1) * flankPitch - a / 2;
  const stripTop = Math.min(ZONE.bottom * spread - MARGIN, lowestFlank - 4);
  const strike = groups.strike || [];
  const lines = [];
  strike.forEach((item, index) => (lines[Math.floor(index / 8)] = lines[Math.floor(index / 8)] || []).push(item));
  let firstLineEdge = 0;
  lines.slice(0, 2).forEach((line, l) => {
    const y = stripTop - b / 2 - l * stripPitch;
    const first = -((line.length - 1) * stripPitch) / 2;
    if (l === 0) firstLineEdge = -first + b / 2;
    line.forEach((item, i) => slots.push({ item, x: first + i * stripPitch, y, size: b }));
  });
  if (lines.length > 0) {
    const half = ((Math.min(lines[0].length, 8) - 1) * stripPitch) / 2 + b / 2;
    notes.push({ label: "UTILITIES", strip: true, x1: -half, x2: half, y1: stripTop, y2: stripTop - b - (Math.min(lines.length, 2) - 1) * stripPitch });
  }
  const trackerStart = Math.max(ZONE.half * spread, firstLineEdge) + MARGIN + b / 2;
  (groups.tracker || []).forEach((item, i) => slots.push({ item, x: trackerStart + i * stripPitch, y: stripTop - b / 2, size: b }));
  return { slots, notes, spread, iconScale, zone: { half: ZONE.half * spread, top: ZONE.top * spread, bottom: ZONE.bottom * spread } };
}

function fits(layout) {
  return layout.slots.every((slot) => {
    const h = slot.size / 2;
    const y = FEET_OFFSET + slot.y;
    return Math.abs(slot.x) + h <= SAFE.half && y + h <= SAFE.top && y - h >= SAFE.bottom;
  });
}

// The fit: scan the spread down in 0.01 steps, placing everything again at each step.
function fit(groups, spreadAsked, zoomScale, userScale) {
  for (let s = Math.round(spreadAsked * 100); s >= 100; s -= 1) {
    const layout = place(groups, s / 100, zoomScale * userScale);
    if (fits(layout)) return layout;
  }
  return place(groups, 1, zoomScale * userScale);
}

function grouped(known) {
  const ids = new Set(known.map((entry) => entry.id));
  const groups = {};
  for (const entry of known) {
    const family = FAMILIES[entry.id];
    if (Object.entries(FAMILIES).some(([id, f]) => f.replaces === entry.id && ids.has(id))) continue;
    (groups[family.group] = groups[family.group] || []).push({ ...entry, family });
  }
  for (const key in groups) groups[key].sort((p, q) => p.family.order - q.family.order);
  return groups;
}

function el(tag, cls, style, html) {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (style) Object.assign(node.style, style);
  if (html !== undefined) node.innerHTML = html;
  return node;
}

function box(x1, y1, x2, y2) {
  const p = toPx(x1, y1);
  const q = toPx(x2, y2);
  return { left: Math.min(p.x, q.x), top: Math.min(p.y, q.y), width: Math.abs(q.x - p.x), height: Math.abs(q.y - p.y) };
}

// The design's alpha: min(state, factor), factor 1 when full, else the fade; clickable icons never under 0.3.
function alphaOf(item, factor) {
  const state = item.dim ? 0.5 : 1;
  return Math.max(0.3, Math.min(state, item.full ? 1 : factor));
}

function drawIcon(root, slot, factor) {
  const item = slot.item;
  const size = slot.size * U;
  const c = toPx(slot.x, slot.y);
  const pos = { left: c.x - size / 2 + "px", top: c.y - size / 2 + "px", width: size + "px", height: size + "px" };
  if (item.more) {
    root.appendChild(el("div", "more", pos, "+" + item.more));
    return;
  }
  const family = item.family;
  const icon = el("div", "icon", { ...pos, opacity: alphaOf(item, factor) });
  const art = el("div", "art" + (item.dim || item.blocked ? " dim" : ""), {
    background: `radial-gradient(circle at 40% 35%, hsl(${family.hue} 70% 60%) 0%, hsl(${family.hue} 60% 32%) 55%, hsl(${family.hue} 55% 13%) 100%)`,
  });
  art.innerHTML = `<svg viewBox="0 0 24 24">${MOTIFS[family.motif]}</svg><div class="gloss"></div>`;
  icon.appendChild(art);
  if (item.cd) {
    const deg = Math.round(item.cd.left * 360);
    icon.appendChild(el("div", "sweep", { background: `conic-gradient(rgba(0,0,0,0.72) 0deg ${deg}deg, rgba(0,0,0,0) ${deg}deg 360deg)` }));
  }
  icon.appendChild(el("div", "label", { fontSize: 10 * (slot.size / 32) + "px", lineHeight: 10.5 * (slot.size / 32) + "px" }, family.label));
  if (item.cd) icon.appendChild(el("div", "cd", { fontSize: 16 * (slot.size / 32) + "px" }, item.cd.text));
  if (item.timer) icon.appendChild(el("div", "timer" + (item.warn ? " warn" : ""), { fontSize: 12 * (slot.size / 32) + "px" }, item.timer));
  if (item.blocked) icon.appendChild(el("div", "timer warn", null, item.blocked));
  if (item.missing) icon.appendChild(el("div", "missing"));
  root.appendChild(icon);
}

function drawChrome(root, config) {
  const world = document.getElementById("world");
  for (const [x, h] of [[120, 1], [230, 1.3], [380, 0.9], [560, 1.2], [700, 0.8], [1250, 1.1], [1400, 0.9], [1560, 1.3], [1700, 1], [1830, 1.2]]) {
    world.appendChild(el("div", "tree", { left: x + "px", top: 384 - 120 * h + "px", borderBottomWidth: 120 * h + "px" }));
  }
  world.appendChild(el("div", "path"));
  const unit = (left, name, level, hp, mp, hostile) => {
    const u = el("div", "unit", { left: left + "px", top: "14px" });
    u.innerHTML = `<div class="portrait"></div><div class="uname" style="color:${hostile ? "#ff4a3a" : "#ffd200"}">${name}</div><div class="ulevel">${level}</div>` +
      `<div class="bar hp" style="width:${168 * hp}px"><span>${Math.round(hp * 100)}%</span></div>` + (mp == null ? "" : `<div class="bar mp" style="width:${168 * mp}px"><span>${Math.round(mp * 100)}%</span></div>`);
    root.appendChild(u);
  };
  unit(14, "Paladin", config.level, config.hp, config.mp, false);
  if (config.target) unit(290, "Bandit Thug", config.level + 1, config.target, null, true);
  root.appendChild(el("div", "zone", null, "Westbrook Fields"));
  root.appendChild(el("div", "minimap"));
  [["#c9a84a", "28m"], ["#3a8ad0", "3m"], ["#c03a20", "19m"]].forEach(([color, text], i) => {
    root.appendChild(el("div", "pbuff", { left: 1600 + i * 36 + "px", background: color }, `<b>${text}</b>`));
  });
  root.appendChild(el("div", "quest", null, "Quests<i>Bandits of the Fields: 4/8</i><i>A Letter for the Smith</i><i>Lost Supplies: 1/3</i>"));
  root.appendChild(el("div", "panel chat", null,
    '<div class="tab" style="left:0">General</div><div class="tab" style="left:76px">Combat Log</div>' +
    '<span style="color:#ffff9f">[1. General] Toren: anyone for the mill?</span><br><span style="color:#ffd200">Quest progress: Bandits of the Fields 4/8</span><br>' +
    '<span style="color:#9f9fff">You gain 120 experience.</span><br><span style="color:#ff7fff">Mira whispers: thanks for the buff!</span><br>' +
    '<span style="color:#ccc">You receive loot: Linen Cloth.</span><br><span style="color:#ffff9f">[1. General] Odo: LFG mines</span>'));
  root.appendChild(el("div", "barart"));
  for (let row = 0; row < 2; row += 1) {
    for (let i = 0; i < 12; i += 1) {
      const hue = (i * 37 + row * 90) % 360;
      root.appendChild(el("div", "abtn", { left: 414 + i * 46 + "px", top: (row ? 960 : 1004) + "px", background: `radial-gradient(circle at 40% 35%, hsl(${hue} 45% 45%), hsl(${hue} 40% 15%))` }, `<b>${row ? "" : "1234567890-="[i]}</b>`));
    }
  }
  for (let i = 0; i < 12; i += 1) {
    const hue = (i * 53) % 360;
    root.appendChild(el("div", "abtn", { left: 976 + i * 46 + "px", top: "960px", background: `radial-gradient(circle at 40% 35%, hsl(${hue} 45% 45%), hsl(${hue} 40% 15%))` }));
  }
  for (let i = 0; i < 8; i += 1) root.appendChild(el("div", "micro", { left: 976 + i * 30 + "px" }));
  for (let i = 0; i < 5; i += 1) root.appendChild(el("div", "bag", { left: 1300 + i * 44 + "px" }));
  root.appendChild(el("div", "xp"));
}

function drawActors(root, config) {
  const f = toPx(0, 0);
  const k = config.heroScale || 0.72;
  const mob = config.mob || { x: 1070, y: 470, scale: 0.42 };
  root.insertAdjacentHTML("beforeend", `
  <svg class="layer" width="1920" height="1080" viewBox="0 0 1920 1080">
    <defs><linearGradient id="armor" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2f342d"/><stop offset="1" stop-color="#0c0e0b"/></linearGradient>
    <filter id="rim"><feDropShadow dx="0" dy="0" stdDeviation="3" flood-color="#f3d58a" flood-opacity="0.35"/></filter></defs>
    <g transform="translate(${mob.x} ${mob.y}) scale(${mob.scale}) translate(-800 -600)">
      <ellipse cx="800" cy="602" rx="80" ry="14" fill="#000" opacity="0.5"/>
      <g fill="#3a2418" stroke="rgba(255,120,90,0.35)" stroke-width="2">
        <circle cx="800" cy="300" r="34"/><path d="M752 340h96l10 120-14 10-8 130h-26l-10-110-10 110h-26l-8-130-14-10z"/>
        <path d="M848 350l60 70-12 10-56-60z"/><path d="M900 410l40-60 8 6-40 62z" fill="#8a8a8a"/>
      </g>
    </g>
    <g transform="translate(${f.x} ${f.y}) scale(${k}) translate(-800 -600)">
      <ellipse cx="800" cy="602" rx="96" ry="16" fill="#000" opacity="0.55"/>
      <g filter="url(#rim)" fill="url(#armor)" stroke="rgba(243,213,138,0.4)" stroke-width="1.5">
        <path d="M800 262c-17 0-29 13-29 30v14c0 6 4 12 9 14h40c5-2 9-8 9-14v-14c0-17-12-30-29-30z"/>
        <path d="M748 336c6-12 22-16 52-16s46 4 52 16l8 16-10 6-6 74c-2 10-8 16-14 18l-30 4-30-4c-6-2-12-8-14-18l-6-74-10-6z"/>
        <ellipse cx="745" cy="342" rx="24" ry="16"/><ellipse cx="855" cy="342" rx="24" ry="16"/>
        <path d="M770 450h60l8 46-10 104h-20l-8-92-8 92h-20l-10-104z"/>
        <path d="M842 352l22 6 10 74-6 30-14-2 2-30-12-50z"/>
        <path d="M864 456l10-6 34-80 12 6-34 82z" fill="#3a3324"/>
        <rect x="896" y="352" width="34" height="22" rx="3" transform="rotate(24 913 363)" fill="#4a4535"/>
        <path d="M708 360c0-6 4-10 10-10h40c6 0 10 4 10 10v54c0 26-18 44-30 50-12-6-30-24-30-50z" fill="#232a35"/>
      </g>
      <path d="M738 372v70M716 400h44" stroke="rgba(243,213,138,0.6)" stroke-width="4"/>
    </g>
  </svg>`);
  const plate = el("div", "nameplate", { left: mob.x - 65 + "px", top: mob.y - 330 * mob.scale - 40 + "px" }, `Bandit Thug<div class="np" style="background:linear-gradient(90deg,#e03020 0 ${config.mobHp || 100}%,#3a0a04 ${config.mobHp || 100}%)"></div>`);
  root.appendChild(plate);
}

function render(config) {
  const root = document.getElementById("hud");
  drawChrome(root, config);
  drawActors(root, config);
  const groups = grouped(config.known);
  const layout = fit(groups, config.spread || 1, config.zoomScale || 1, config.userScale || 1);
  const z = box(-layout.zone.half, layout.zone.top, layout.zone.half, layout.zone.bottom);
  root.appendChild(el("div", "zonebox", { left: z.left + "px", top: Math.max(z.top, 2) + "px", width: z.width + "px", height: z.height - Math.max(0, 2 - z.top) + "px" }));
  const share = Math.round((z.height / 1080) * 100);
  root.appendChild(el("div", "zonetag", { left: z.left + 10 + "px", top: z.top + z.height - 24 + "px" },
    `clear zone ${Math.round(z.width)} x ${Math.round(z.height)} px (${share}% of the screen height): no Lightwell frame here`));
  const factor = config.combat || config.target ? 1 : config.fade;
  for (const note of layout.notes) {
    const b = box(note.x1, note.y1, note.x2, note.y2);
    root.appendChild(el("div", "note", { left: b.left - 6 + "px", top: b.top - 6 + "px", width: b.width + 12 + "px", height: b.height + 12 + "px" }));
    if (config.combat) continue;
    if (note.strip) root.appendChild(el("div", "glabel", { left: b.left - 128 + "px", top: b.top + 14 * layout.iconScale + "px", width: "112px", textAlign: "right", opacity: 0.5 }, note.label));
    else root.appendChild(el("div", "glabel", { left: b.left + "px", top: b.top - 24 + "px", width: b.width + "px", opacity: 0.5 }, note.label));
  }
  for (const slot of layout.slots) drawIcon(root, slot, factor);
  document.getElementById("caption").innerHTML = `<h1>${config.title}</h1><p>${config.lines.join("<br>")}</p>` +
    `<p style="color:#a99f84">Fit: spread ${layout.spread.toFixed(2)}${config.spread > 1 ? " of " + config.spread.toFixed(2) + " asked" : ""}, icon scale ${layout.iconScale.toFixed(2)}. ` +
    "Dashed gold outlines are mockup notes; in game the group labels show out of combat only.</p>";
}
