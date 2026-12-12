// Lightwell round 4 mockup renderer. It places icons with the planner rules from docs/DESIGN-R4.md
// (groups, shelves, order, columns of 5, outer groups after inner ones, Strike centred in lines of 8,
// overflow as +N). Spacing is stretched so each icon can carry its name; the in-game pitch is 36 u.

const FAMILIES = {
  devotion: { name: "Devotion Aura", abbr: "Dev", group: "auras", order: 10, motif: "aura", hue: 210 },
  retribution: { name: "Retribution Aura", abbr: "Ret", group: "auras", order: 20, motif: "aura", hue: 30 },
  concentration: { name: "Concentration Aura", abbr: "Con", group: "auras", order: 30, motif: "aura", hue: 270 },
  shadowResistance: { name: "Shadow Resistance Aura", abbr: "Shd", group: "auras", order: 40, motif: "aura", hue: 285 },
  frostResistance: { name: "Frost Resistance Aura", abbr: "Frs", group: "auras", order: 50, motif: "aura", hue: 195 },
  fireResistance: { name: "Fire Resistance Aura", abbr: "Fir", group: "auras", order: 60, motif: "aura", hue: 12 },
  sealRighteousness: { name: "Seal of Righteousness", abbr: "SoR", group: "buffs", shelf: "seal", order: 10, motif: "seal", hue: 45 },
  sealCrusader: { name: "Seal of the Crusader", abbr: "SotC", group: "buffs", shelf: "seal", order: 20, motif: "seal", hue: 0 },
  sealFury: { name: "Seal of Fury", abbr: "SoF", group: "buffs", shelf: "seal", order: 30, motif: "seal", hue: 20 },
  sealJustice: { name: "Seal of Justice", abbr: "SoJ", group: "buffs", shelf: "seal", order: 40, motif: "seal", hue: 230 },
  sealLight: { name: "Seal of Light", abbr: "SoL", group: "buffs", shelf: "seal", order: 50, motif: "seal", hue: 55 },
  sealWisdom: { name: "Seal of Wisdom", abbr: "SoW", group: "buffs", shelf: "seal", order: 60, motif: "seal", hue: 200 },
  righteousFury: { name: "Righteous Fury", abbr: "RF", group: "buffs", shelf: "blessing", order: 80, motif: "flame", hue: 8 },
  might: { name: "Blessing of Might", abbr: "BoM", group: "buffs", shelf: "blessing", order: 90, motif: "bless", hue: 0 },
  wisdom: { name: "Blessing of Wisdom", abbr: "BoW", group: "buffs", shelf: "blessing", order: 100, motif: "bless", hue: 205 },
  kings: { name: "Blessing of Kings", abbr: "BoK", group: "buffs", shelf: "blessing", order: 110, motif: "bless", hue: 280 },
  holyLight: { name: "Holy Light", abbr: "HL", group: "heals", order: 10, motif: "sun", hue: 48 },
  flash: { name: "Flash of Light", abbr: "FoL", group: "heals", order: 20, motif: "sun", hue: 60 },
  holyShock: { name: "Holy Shock", abbr: "HSh", group: "heals", order: 30, motif: "sun", hue: 40 },
  divineFavor: { name: "Divine Favor", abbr: "DF", group: "heals", order: 40, motif: "sun", hue: 52 },
  vigil: { name: "Light's Vigil", abbr: "LV", group: "heals", order: 50, motif: "sun", hue: 35 },
  oath: { name: "Oath of Light", abbr: "Oath", group: "heals", order: 60, motif: "sun", hue: 28 },
  judgement: { name: "Judgement", abbr: "Jud", group: "strike", order: 10, motif: "hammer", hue: 40 },
  holyStrike: { name: "Holy Strike", abbr: "HStr", group: "strike", order: 20, motif: "sword", hue: 48 },
  consecration: { name: "Consecration", abbr: "Cons", group: "strike", order: 30, motif: "sun", hue: 25 },
  holyShield: { name: "Holy Shield", abbr: "HShd", group: "strike", order: 40, motif: "shield", hue: 45 },
  exorcism: { name: "Exorcism", abbr: "Exo", group: "strike", order: 50, motif: "sword", hue: 15 },
  hammerOfWrath: { name: "Hammer of Wrath", abbr: "HoW", group: "strike", order: 60, motif: "hammer", hue: 5 },
  holyWrath: { name: "Holy Wrath", abbr: "HWr", group: "strike", order: 70, motif: "sun", hue: 50 },
  hammer: { name: "Hammer of Justice", abbr: "HoJ", group: "strike", order: 80, motif: "hammer", hue: 215 },
  turnUndead: { name: "Turn Undead", abbr: "TU", group: "strike", order: 90, motif: "skull", hue: 100 },
  divineProtection: { name: "Divine Protection", abbr: "DP", group: "guard", order: 110, motif: "shield", hue: 210 },
  divineShield: { name: "Divine Shield", abbr: "DS", group: "guard", order: 120, motif: "shield", hue: 48 },
  bop: { name: "Blessing of Protection", abbr: "BoP", group: "guard", order: 130, motif: "bless", hue: 190 },
  layOnHands: { name: "Lay on Hands", abbr: "LoH", group: "guard", order: 140, motif: "hand", hue: 45 },
  purify: { name: "Purify", abbr: "Pur", group: "guard", order: 150, motif: "drop", hue: 180 },
  cleanse: { name: "Cleanse", abbr: "Cle", group: "guard", order: 150, motif: "drop", hue: 170, replaces: "purify" },
  freedom: { name: "Blessing of Freedom", abbr: "Fre", group: "guard", order: 160, motif: "bless", hue: 160 },
  sacrifice: { name: "Blessing of Sacrifice", abbr: "Sac", group: "guard", order: 170, motif: "bless", hue: 350 },
  divineIntervention: { name: "Divine Intervention", abbr: "DI", group: "guard", order: 180, motif: "hand", hue: 55 },
  redemption: { name: "Redemption", abbr: "Red", group: "guard", order: 190, motif: "hand", hue: 60 },
};

const FLANKS = {
  buffs: { side: -1, columns: 3, label: "BUFFS" },
  auras: { side: -1, columns: 2, after: "buffs", label: "AURAS" },
  heals: { side: 1, columns: 2, label: "HEALS" },
  guard: { side: 1, columns: 3, after: "heals", label: "UTILITIES" },
};
const PER_COLUMN = 5;
const STRIKE = { lines: 2, perLine: 8, label: "UTILITIES" };
const FEET = { x: 800, y: 600 };
const INNER = 150;
const PITCH_X = 104;
const PITCH_Y = 92;
const GROUP_GAP = 34;
const FLANK_TOP = 200;
const STRIKE_TOP = 708;
const ICON = 52;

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
  drop: '<path d="M12 2c3 5 6 8 6 12a6 6 0 0 1-12 0c0-4 3-7 6-12z" fill="#e8fbff"/><path d="M9 14a3 3 0 0 0 3 3" stroke="#6aa" stroke-width="1.4" fill="none"/>',
  skull: '<circle cx="12" cy="10" r="7" fill="#efe9d6"/><rect x="8.5" y="15" width="7" height="5" rx="1" fill="#efe9d6"/><circle cx="9.3" cy="10" r="1.8" fill="#222"/><circle cx="14.7" cy="10" r="1.8" fill="#222"/>',
};

// The planner: known entries in, one slot per drawn icon out, plus the group boxes for labels.
function plan(known) {
  const ids = new Set(known.map((entry) => entry.id));
  const visible = known.filter((entry) => {
    const replacer = Object.entries(FAMILIES).find(([, f]) => f.replaces === entry.id);
    return !(replacer && ids.has(replacer[0]));
  });
  const groups = {};
  for (const entry of visible) {
    const family = FAMILIES[entry.id];
    const key = family.group;
    (groups[key] = groups[key] || []).push({ ...entry, family });
  }
  for (const key in groups) groups[key].sort((a, b) => a.family.order - b.family.order);

  const slots = [];
  const boxes = [];
  const used = {};
  for (const key of ["buffs", "heals", "auras", "guard"]) {
    const spec = FLANKS[key];
    const items = groups[key] || [];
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
    while (columns.length > spec.columns) hidden += columns.pop().length;
    if (hidden > 0) {
      const last = columns[columns.length - 1];
      const cut = last.length === PER_COLUMN ? last.pop() : null;
      if (cut) hidden += 1;
      last.push({ more: hidden });
    }
    used[key] = columns.length;
    const start = spec.after ? INNER + (used[spec.after] - 1) * PITCH_X + PITCH_X + GROUP_GAP : INNER;
    columns.forEach((column, c) => {
      const x = FEET.x + spec.side * (start + c * PITCH_X);
      column.forEach((item, r) => slots.push({ item, x, y: FLANK_TOP + r * PITCH_Y }));
    });
    const xs = columns.map((_, c) => FEET.x + spec.side * (start + c * PITCH_X));
    const rows = Math.max(1, ...columns.map((column) => column.length));
    boxes.push({ label: spec.label, left: Math.min(...xs) - 52, right: Math.max(...xs) + 52, top: FLANK_TOP - 62, bottom: FLANK_TOP + (rows - 1) * PITCH_Y + 62 });
  }
  const strike = groups.strike || [];
  const lines = [];
  strike.forEach((item, index) => {
    const line = Math.floor(index / STRIKE.perLine);
    (lines[line] = lines[line] || []).push(item);
  });
  lines.slice(0, STRIKE.lines).forEach((line, l) => {
    const first = FEET.x - ((line.length - 1) * PITCH_X) / 2;
    line.forEach((item, i) => slots.push({ item, x: first + i * PITCH_X, y: STRIKE_TOP + l * PITCH_Y }));
  });
  if (lines.length > 0) {
    const widest = Math.max(...lines.map((line) => line.length));
    const half = ((widest - 1) * PITCH_X) / 2;
    boxes.push({ label: STRIKE.label, left: FEET.x - half - 52, right: FEET.x + half + 52, top: STRIKE_TOP - 38, bottom: STRIKE_TOP + (Math.min(lines.length, STRIKE.lines) - 1) * PITCH_Y + 58, strike: true });
  }
  return { slots, boxes, groups };
}

function el(tag, cls, style, html) {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (style) Object.assign(node.style, style);
  if (html !== undefined) node.innerHTML = html;
  return node;
}

function drawIcon(root, slot) {
  const item = slot.item;
  const left = slot.x - ICON / 2;
  const top = slot.y - ICON / 2;
  if (item.more) {
    root.appendChild(el("div", "more", { left: left + "px", top: top + "px" }, "+" + item.more));
    return;
  }
  const family = item.family;
  const hue = family.hue;
  const icon = el("div", "icon", { left: left + "px", top: top + "px" });
  const art = el("div", "art" + (item.dim || item.blocked ? " dim" : ""), {
    background: `radial-gradient(circle at 40% 35%, hsl(${hue} 70% 62%) 0%, hsl(${hue} 60% 34%) 55%, hsl(${hue} 55% 14%) 100%)`,
  });
  art.innerHTML = `<svg viewBox="0 0 24 24">${MOTIFS[family.motif]}</svg>${item.timer || item.blocked || item.cd ? "" : `<div class="abbr">${family.abbr}</div>`}<div class="gloss"></div>`;
  icon.appendChild(art);
  if (item.out) icon.appendChild(el("div", "out"));
  if (item.cd) {
    const deg = Math.round(item.cd.left * 360);
    icon.appendChild(el("div", "sweep", { background: `conic-gradient(rgba(0,0,0,0.72) 0deg ${deg}deg, rgba(0,0,0,0) ${deg}deg 360deg)` }));
    icon.appendChild(el("div", "cd", null, item.cd.text));
  }
  if (item.timer) icon.appendChild(el("div", "timer" + (item.warn ? " warn" : ""), null, item.timer));
  if (item.blocked) icon.appendChild(el("div", "timer warn", null, item.blocked));
  if (item.missing) icon.appendChild(el("div", "missing"));
  root.appendChild(icon);
  if (item.isNew) root.appendChild(el("div", "badge", { left: left + ICON - 22 + "px", top: top + 2 + "px" }, "new"));
  const rank = item.rank ? ` <span class="rank">r${item.rank}</span>` : "";
  root.appendChild(el("div", "name", { left: slot.x - 50 + "px", top: top + ICON + 2 + "px" }, family.name + rank));
}

function drawHero(root) {
  const svg = `
  <svg width="1600" height="1000" viewBox="0 0 1600 1000" xmlns="http://www.w3.org/2000/svg">
    <defs>
      <linearGradient id="armor" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="#2b2f2a"/><stop offset="1" stop-color="#0c0e0b"/>
      </linearGradient>
      <filter id="rim"><feDropShadow dx="0" dy="0" stdDeviation="3" flood-color="#f3d58a" flood-opacity="0.35"/></filter>
    </defs>
    <ellipse cx="800" cy="602" rx="96" ry="16" fill="#000" opacity="0.55"/>
    <g filter="url(#rim)" fill="url(#armor)" stroke="rgba(243,213,138,0.35)" stroke-width="1.5">
      <path d="M800 262c-17 0-29 13-29 30v14c0 6 4 12 9 14h40c5-2 9-8 9-14v-14c0-17-12-30-29-30z"/>
      <path d="M786 296h28" stroke="rgba(255,220,150,0.6)" stroke-width="3"/>
      <path d="M748 336c6-12 22-16 52-16s46 4 52 16l8 16-10 6-6 74c-2 10-8 16-14 18l-30 4-30-4c-6-2-12-8-14-18l-6-74-10-6z"/>
      <ellipse cx="745" cy="342" rx="24" ry="16"/>
      <ellipse cx="855" cy="342" rx="24" ry="16"/>
      <path d="M770 450h60l8 46-10 104h-20l-8-92-8 92h-20l-10-104z"/>
      <path d="M842 352l22 6 10 74-6 30-14-2 2-30-12-50z"/>
      <path d="M864 456l10-6 34-80 12 6-34 82z" fill="#3a3324"/>
      <rect x="896" y="352" width="34" height="22" rx="3" transform="rotate(24 913 363)" fill="#4a4535"/>
      <path d="M708 360c0-6 4-10 10-10h40c6 0 10 4 10 10v54c0 26-18 44-30 50-12-6-30-24-30-50z" fill="#232a35"/>
    </g>
    <path d="M738 372v70M716 400h44" stroke="rgba(243,213,138,0.55)" stroke-width="4"/>
  </svg>`;
  root.insertAdjacentHTML("beforeend", svg);
}

function render(config) {
  const root = document.getElementById("hero");
  drawHero(root);
  document.getElementById("title").textContent = config.title;
  document.getElementById("subtitle").textContent = config.subtitle;
  const result = plan(config.known);
  for (const box of result.boxes) {
    root.appendChild(el("div", "frame", { left: box.left + "px", top: box.top + "px", width: box.right - box.left + "px", height: box.bottom - box.top + "px" }));
    if (box.strike) {
      root.appendChild(el("div", "glabel", { left: box.left - 120 + "px", top: STRIKE_TOP - 9 + "px", width: "108px", textAlign: "right" }, box.label));
    } else {
      const style = { top: box.top + 6 + "px", left: box.left + "px", width: box.right - box.left + "px", textAlign: "center" };
      root.appendChild(el("div", "glabel", style, box.label));
    }
  }
  for (const slot of result.slots) drawIcon(root, slot);
  const names = { auras: "Auras", buffs: "Buffs", heals: "Heals", strike: "Utilities, strike", guard: "Utilities, guard" };
  const lines = Object.keys(names).map((key) => `${names[key]} <b>${(result.groups[key] || []).length}</b>`);
  const total = Object.values(result.groups).reduce((sum, list) => sum + list.length, 0);
  document.getElementById("counts").innerHTML = lines.join("<br>") + `<br>Icons <b>${total}</b>`;
  document.getElementById("legend").innerHTML = config.legend;
}

const LEGEND = [
  '<span><span class="chip" style="background:#7a6a3a"></span><b>Lit</b> buff or aura that is up, with its own timer</span>',
  '<span><span class="chip" style="background:#555;opacity:.5"></span><b>Dimmed</b> known, not up</span>',
  '<span><span class="chip" style="background:conic-gradient(#000 0 60%,#7a6a3a 60%)"></span><b>Sweep</b> on cooldown, client numbers</span>',
  '<span><span class="chip" style="box-shadow:inset 0 0 0 3px #ff7a1a;background:#333"></span><b>Orange edge</b> the set needs a buff</span>',
  '<span><b>Labels</b> shown out of combat only. <b>Dashed outlines</b> are mockup notes, not drawn in game</span>',
  '<span><b>Spacing</b> stretched here to fit names. In game the pitch is 36 u (docs/DESIGN-R4.md)</span>',
].join("");
