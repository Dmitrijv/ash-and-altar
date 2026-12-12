import { HEROES } from '../game/data.js';
import { heroKeys } from './menus.js';
import { cream, gold, ink, muted, text, frame, rect, diamond, hint, paragraph, rule } from './paint.js';

function flare(c, x, y, radius, color) {
  const gradient = c.createRadialGradient(x, y, 0, x, y, radius);
  gradient.addColorStop(0, color);
  gradient.addColorStop(1, 'transparent');
  rect(c, x - radius, y - radius, radius * 2, radius * 2, gradient);
}

export function landscape(c, img, t) {
  c.drawImage(img, 0, 0, 1280, 720);
  c.save();
  c.globalCompositeOperation = 'lighter';
  flare(c, 829, 548, 119 + Math.sin(t * 9) * 7, '#ec62182f');
  for (let i = 0; i < 38; i++) {
    const f = (i / 38 + t * (0.25 + i % 4 * 0.06)) % 1;
    const x = 829 + Math.sin(i * 19 + t * 3) * (22 + 15 * f);
    const y = 566 - f * (92 + i % 9 * 10);
    c.globalAlpha = 1 - f;
    rect(c, x, y, 2 + i % 2, 3 + i % 4, '#ff9623');
  }
  for (let i = 0; i < 42; i++) {
    const x = (i * 591 % 1280) + 10 * Math.sin(i + t * 0.35);
    const y = 335 + (i * 217 % 398) + 5 * Math.sin(i + t * 1.4);
    c.globalAlpha = 0.45 + 0.4 * Math.cos(i * 6 + t * 1.6);
    flare(c, x, y, 9 + i % 9, '#ffa73066');
    rect(c, x, y, 3, 3, '#ffe482');
  }
  c.restore();
  const shade = c.createLinearGradient(0, 0, 520, 0);
  shade.addColorStop(0, '#00111747');
  shade.addColorStop(0.7, '#0413214d');
  shade.addColorStop(1, 'transparent');
  rect(c, 0, 0, 520, 720, shade);
  const base = c.createLinearGradient(0, 610, 0, 720);
  base.addColorStop(0, 'transparent');
  base.addColorStop(1, '#040d18cc');
  rect(c, 0, 610, 1280, 110, base);
}

function word(c, label, x, baseline, size) {
  c.font = '800 ' + size + 'px Cinzel';
  c.textAlign = 'center';
  c.textBaseline = 'alphabetic';
  c.lineJoin = 'round';
  c.lineWidth = 6;
  c.strokeStyle = '#261815';
  c.strokeText(label, x, baseline + 3);
  c.fillStyle = '#793c23';
  c.fillText(label, x, baseline + 5);
  c.fillStyle = '#bd7137';
  c.fillText(label, x, baseline + 2.5);
  const gradient = c.createLinearGradient(0, baseline - size * 0.68, 0, baseline + 3);
  gradient.addColorStop(0, '#fffde4');
  gradient.addColorStop(0.48, '#ffe7ae');
  gradient.addColorStop(0.49, '#ffd58e');
  gradient.addColorStop(1, '#eda95c');
  c.fillStyle = gradient;
  c.fillText(label, x, baseline);
}

function logo(c, x) {
  c.save();
  c.shadowColor = '#030c14';
  c.shadowBlur = 12;
  word(c, 'ASH', x, 154, 120);
  word(c, 'ALTAR', x, 285, 103);
  c.shadowBlur = 0;
  word(c, '&', x, 204, 48);
  for (const dir of [-1, 1]) {
    const y = 188;
    const start = x + dir * 36;
    rect(c, start, y, dir * 111, 2, '#c58643');
    rect(c, start + dir * 10, y - 4, dir * 62, 1, '#fcdc9b');
    diamond(c, start, y + 1, 5, gold);
    diamond(c, x + dir * 138, y + 1, 7, gold);
    diamond(c, x + dir * 138, y + 1, 4, '#8e4924');
    diamond(c, x + dir * 161, y + 1, 3, gold);
  }
  c.restore();
}

function selected(c, x, y, w, t) {
  const glow = c.createLinearGradient(x - w / 2, 0, x + w / 2, 0);
  glow.addColorStop(0, 'transparent');
  glow.addColorStop(0.5, '#b26b2382');
  glow.addColorStop(1, 'transparent');
  rect(c, x - w / 2, y - 29, w, 57, glow);
  for (const dir of [-1, 1]) {
    const tip = x + dir * (w / 2 - 20 + 3 * Math.cos(t * 3));
    rect(c, x - 115, y + dir * 28, 230, 1, '#f5bc67bd');
    diamond(c, x + dir * 115, y - 28, 3, gold);
    diamond(c, x + dir * 115, y + 28, 3, gold);
    diamond(c, tip, y, 9, gold);
    diamond(c, tip, y, 5, '#914a21');
    diamond(c, tip + dir * 18, y, 3, gold);
  }
}

export function title(c, ui, t) {
  const x = 248;
  logo(c, x);
  const top = ui.save ? 361 : 387;
  ui.rows.forEach((row, i) => {
    const y = top + i * 66;
    const active = ui.index === i;
    if (active) selected(c, x, y, 326, t);
    c.save();
    c.shadowColor = '#060b15';
    c.shadowOffsetY = 3;
    c.shadowBlur = 4;
    text(c, row.name, x, y + 2, 44, active ? gold : cream, 'center');
    c.restore();
    ui.targets.push({ index: i, x: x - 154, y: y - 30, w: 308, h: 60 });
  });
  const edge = hint(c, ui, ui.pad ? 'move' : 'W/S', 'Navigate', 43, 670);
  hint(c, ui, 'choose', 'Select', edge + 30, 670, true);
  if (!ui.pad) hint(c, ui, 'full', document.fullscreenElement ? 'Windowed' : 'Full screen', 1085, 670, true);
}

export function portrait(c, heroes, kind, x, y, size) {
  const w = heroes.naturalWidth / 2;
  c.drawImage(heroes, kind === 'warden' ? 0 : w, 0, w, heroes.naturalHeight, x, y, size, size);
}

export function select(c, ui, heroes) {
  rect(c, 0, 0, 1280, 720, '#05111cba');
  text(c, 'Choose your hero', 640, 61, 43, cream, 'center', true);
  rule(c, 459, 103, 362);
  heroKeys.forEach((kind, i) => {
    const chosen = i === ui.index;
    const h = HEROES[kind];
    const x = i === 0 ? 392 : 888;
    const y = chosen ? 138 : 148;
    frame(c, x - 226, y, 452, 454, chosen, chosen ? '#192b32' : ink);
    const edge = chosen ? gold : '#826748';
    rect(c, x - 103, y + 23, 206, 206, edge);
    portrait(c, heroes, kind, x - 100, y + 26, 200);
    if (chosen) {
      diamond(c, x, y, 12, gold);
      diamond(c, x, y, 7, ink);
      diamond(c, x, y, 4, gold);
    }
    text(c, h.name, x, y + 266, 33, chosen ? gold : cream, 'center', true);
    text(c, h.power, x, y + 311, 34, h.color, 'center');
    paragraph(c, h.description, x, y + 351, 372, 29, cream, 'center');
    if (!chosen) rect(c, x - 222, y + 5, 444, 444, '#0a152336');
    ui.targets.push({ index: i, x: x - 226, y, w: 452, h: 454 });
  });
  text(c, 'Valley  ' + ui.seed, 640, 627, 25, muted, 'center');
  const end = hint(c, ui, 'back', 'Back', 315, 671, true);
  hint(c, ui, 'build', 'Reroll valley', end + 74, 671, true);
  hint(c, ui, 'choose', 'Begin journey', 758, 671, true);
}
