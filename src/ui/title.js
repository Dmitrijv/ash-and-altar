import { HEROES } from '../game/data.js';
import { heroKeys } from './menus.js';
import { cream, gold, ink, muted, text, frame, rect, diamond, hint, paragraph, patina, rule } from './paint.js';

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
  flare(c, 841, 560, 130 + Math.sin(t * 9) * 7, '#ec531524');
  for (let i = 0; i < 48; i++) {
    const f = (i / 48 + t * (0.25 + i % 4 * 0.06)) % 1;
    const x = 841 + Math.sin(i * 19 + t * 3) * (24 + 14 * f) + 115 * f * f;
    const y = 579 - f * (85 + i % 9 * 12);
    c.globalAlpha = (1 - f) * 0.85;
    rect(c, x, y, 1 + i % 2, 2 + i % 3, '#ff6a1a');
  }
  for (let i = 0; i < 72; i++) {
    const x = (i * 591 + t * (12 + i % 17)) % 1280;
    const y = (i * 217 + t * 11) % 720 + 5 * Math.sin(i + t);
    c.globalAlpha = 0.26 + 0.23 * Math.cos(i + t * 1.6);
    rect(c, x, y, 2, 1 + i % 2, '#c6bdb0');
  }
  c.restore();
  const shade = c.createLinearGradient(0, 0, 520, 0);
  shade.addColorStop(0, '#08070847');
  shade.addColorStop(0.7, '#0f0b0a4d');
  shade.addColorStop(1, 'transparent');
  rect(c, 0, 0, 520, 720, shade);
  const base = c.createLinearGradient(0, 610, 0, 720);
  base.addColorStop(0, 'transparent');
  base.addColorStop(1, '#090709da');
  rect(c, 0, 610, 1280, 110, base);
}

function word(c, label, x, baseline, size) {
  c.font = '800 ' + size + 'px Cinzel';
  c.textAlign = 'center';
  c.textBaseline = 'alphabetic';
  c.lineJoin = 'round';
  c.lineWidth = 4;
  c.strokeStyle = '#130a08';
  c.strokeText(label, x, baseline + 3);
  c.fillStyle = '#713721';
  c.fillText(label, x, baseline + 3);
  c.fillStyle = '#f5e3bf';
  c.fillText(label, x, baseline - 1);
  const gradient = c.createLinearGradient(0, baseline - size * 0.68, 0, baseline + 3);
  gradient.addColorStop(0, '#b8a78c');
  gradient.addColorStop(0.36, '#f2e7d4');
  gradient.addColorStop(0.68, '#cebca2');
  gradient.addColorStop(1, '#966546');
  c.fillStyle = gradient;
  c.fillText(label, x, baseline);
  c.save();
  c.shadowBlur = 0;
  c.globalAlpha = 0.46;
  c.fillStyle = patina(c);
  c.fillText(label, x, baseline);
  c.restore();
}

function logo(c, x) {
  c.save();
  c.shadowColor = '#000000';
  c.shadowBlur = 12;
  word(c, 'ASH', x, 154, 120);
  word(c, 'ALTAR', x, 285, 103);
  c.shadowBlur = 0;
  word(c, '&', x, 204, 48);
  for (const dir of [-1, 1]) {
    const y = 188;
    const start = x + dir * 36;
    rect(c, start, y, dir * 111, 1, '#b17a43');
    rect(c, start + dir * 10, y - 4, dir * 62, 1, '#805132');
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
  glow.addColorStop(0.5, '#932e19a8');
  glow.addColorStop(1, 'transparent');
  rect(c, x - w / 2, y - 29, w, 57, glow);
  for (const dir of [-1, 1]) {
    const tip = x + dir * (w / 2 - 20 + 3 * Math.cos(t * 3));
    rect(c, x - 128, y + dir * 28, 256, 1, '#c7935bbd');
    diamond(c, x + dir * 128, y - 28, 3, gold);
    diamond(c, x + dir * 128, y + 28, 3, gold);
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
    if (active) selected(c, x, y, 348, t);
    c.save();
    c.shadowColor = '#050303';
    c.shadowOffsetY = 3;
    c.shadowBlur = 4;
    text(c, row.name, x, y + 1, 31, active ? gold : cream, 'center', true);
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
  rect(c, 0, 0, 1280, 720, '#090707af');
  text(c, 'Choose your hero', 640, 61, 43, cream, 'center', true);
  rule(c, 459, 103, 362);
  heroKeys.forEach((kind, i) => {
    const chosen = i === ui.index;
    const h = HEROES[kind];
    const x = i === 0 ? 392 : 888;
    const y = chosen ? 138 : 148;
    frame(c, x - 226, y, 452, 454, chosen, chosen ? '#28221e' : ink);
    const w = heroes.naturalWidth / 2;
    c.drawImage(heroes, i * w, w * 0.1, w, w * 0.57, x - 216, y + 10, 432, 246);
    const shade = c.createLinearGradient(0, y + 156, 0, y + 257);
    shade.addColorStop(0, 'transparent');
    shade.addColorStop(1, '#0d0b0a');
    rect(c, x - 216, y + 156, 432, 101, shade);
    rect(c, x - 216, y + 257, 432, 1, chosen ? '#b88450' : '#604935');
    if (chosen) {
      diamond(c, x, y, 12, gold);
      diamond(c, x, y, 7, ink);
      diamond(c, x, y, 4, gold);
    }
    text(c, h.name, x, y + 226, 35, chosen ? gold : cream, 'center', true);
    text(c, h.power, x, y + 295, 26, h.color, 'center', true);
    paragraph(c, h.description, x, y + 341, 385, 29, cream, 'center');
    if (!chosen) rect(c, x - 222, y + 5, 444, 444, '#08070746');
    ui.targets.push({ index: i, x: x - 226, y, w: 452, h: 454 });
  });
  text(c, 'Valley  ' + ui.seed, 640, 627, 25, muted, 'center');
  const end = hint(c, ui, 'back', 'Back', 315, 671, true);
  hint(c, ui, 'build', 'Reroll valley', end + 74, 671, true);
  hint(c, ui, 'choose', 'Begin journey', 758, 671, true);
}
