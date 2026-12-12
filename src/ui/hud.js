import { BUILDINGS, CYCLE, DUSK, MEAL } from '../game/data.js';
import { siteError } from '../game/colony.js';
import { center } from '../game/movement.js';
import { capacity, heroData, idle, night } from '../game/state.js';
import { coral, cream, gold, mint, muted, frame, text, hint, icon, rect, diamond, keyWidth } from './paint.js';
import { objective } from './menus.js';
import { portrait } from './title.js';

export function inventory(c, s, y = 28) {
  frame(c, 360, y, 560, 60);
  const resources = ['wood', 'stone', 'food', 'relic', 'people'];
  resources.forEach((kind, i) => {
    const people = kind === 'people';
    const value = people ? s.people.length + '/' + capacity(s) : Math.floor(s.stock[kind]);
    const empty = kind === 'food' && s.stock.food < s.people.length;
    const x = 393 + i * 106;
    icon(c, kind, x, y + 30);
    text(c, value, x + 24, y + 32, 33, empty ? coral : cream);
    if (i !== 0) rect(c, x - 33, y + 15, 1, 30, '#685746');
  });
}

function gauge(c, a, x, y, color) {
  rect(c, x, y, 156, 12, '#090606');
  rect(c, x + 2, y + 2, 152 * a.hp / a.maxHp, 8, color);
  rect(c, x + 2, y + 2, 152 * a.hp / a.maxHp, 2, '#fff3dd7a');
}

function vitals(c, s, heroes) {
  const h = s.hero;
  const hero = heroData(s);
  frame(c, 38, 28, 284, 92);
  rect(c, 47, 37, 74, 74, '#917654');
  portrait(c, heroes, h.kind, 49, 39, 70);
  text(c, hero.name, 135, 53, 21, cream, 'left', true);
  gauge(c, h, 137, 71, '#bd3f32');
  if (s.hearth) {
    icon(c, 'fire', 143, 99, 2);
    rect(c, 161, 95, 132, 9, '#0a0808');
    rect(c, 163, 97, 128 * s.hearth.hp / s.hearth.maxHp, 5, '#e49742');
  } else text(c, 'Unsettled', 137, 101, 22, muted);
}

function clock(c, ui, s) {
  const dark = night(s);
  const time = Math.ceil((dark ? CYCLE : DUSK) - s.clock);
  const to = dark ? 'Dawn' : 'Dusk';
  const weather = s.weather.charAt(0).toUpperCase() + s.weather.slice(1);
  frame(c, 958, 28, 284, 92);
  icon(c, dark ? 'moon' : 'sun', 1002, 66, 5);
  text(c, (dark ? 'Night ' : 'Day ') + s.day + '   /   ' + weather, 1045, 58, 28);
  text(c, s.hearth ? to + ' in ' + time + 's' : 'Morning', 1045, 87, 24, time <= 10 ? coral : muted);
  const progress = dark ? (s.clock - DUSK) / (CYCLE - DUSK) : s.clock / DUSK;
  rect(c, 976, 105, 248, 4, '#514c44');
  rect(c, 976, 105, progress * 248, 4, dark ? '#9ab9ce' : gold);
  diamond(c, 976 + progress * 248, 107, 5, dark ? '#bde0ff' : gold);
  if (ui.speed === 2) {
    frame(c, 1167, 129, 75, 38);
    text(c, '2x', 1205, 150, 26, gold, 'center');
  }
  ui.targets.push({ x: 958, y: 28, w: 284, h: 92, action: 'speed' });
}

function tip(c, ui, name, label, y, color = cream) {
  c.font = '26px Jersey';
  const w = Math.ceil(c.measureText(label).width + keyWidth(c, ui, name) + 52);
  frame(c, 640 - w / 2, y - 25, w, 51, color === gold);
  hint(c, ui, name, label, 660 - w / 2, y, true);
}

function controls(c, ui, s) {
  const gradient = c.createLinearGradient(0, 599, 0, 720);
  gradient.addColorStop(0, 'transparent');
  gradient.addColorStop(0.42, '#0d0b0bc5');
  gradient.addColorStop(1, '#090808fa');
  rect(c, 0, 599, 1280, 121, gradient);
  if (ui.panel === 'place') {
    const issue = siteError(s, ui.cursor);
    notice(c, issue || BUILDINGS[ui.cursor.kind].name, 590, issue ? coral : cream);
    hint(c, ui, 'move', 'Move site', 317, 667);
    hint(c, ui, 'accept', 'Place', 573, 667, true);
    hint(c, ui, 'back', 'Cancel', 806, 667, true);
    return;
  }
  const h = s.hero;
  const powers = h.power ? Math.ceil(h.power) + 's' : heroData(s).power;
  const shortcuts = s.hearth
    ? [['build', 'Build'], ['council', 'Council'], ['map', 'Map'], ['power', powers], ['dodge', h.dodge > 0 ? Math.ceil(h.dodge) + 's' : 'Dodge'], ['pause', 'Pause']]
    : [['move', 'Move'], ['map', 'Map'], ['dodge', 'Dodge'], ['pause', 'Pause']];
  const soldiers = s.people.some(p => p.kind !== 'settler');
  if (soldiers) shortcuts.splice(5, 0, ['rally', s.rally ? 'Send home' : 'Rally']);
  const positions = soldiers ? [48, 196, 373, 504, 699, 869, 1074] : [66, 242, 451, 625, 858, 1059];
  shortcuts.forEach(([key, label], i) => {
    const x = s.hearth ? positions[i] : [169, 460, 704, 952][i];
    hint(c, ui, key, label, x, 667, key !== 'move');
  });
}

export function notice(c, str, y, color) {
  c.font = '27px Jersey';
  const w = Math.ceil(c.measureText(str).width + 56);
  frame(c, 640 - w / 2, y - 21, w, 44);
  text(c, str, 640, y + 3, 27, color, 'center');
}

function indicator(c, ui, target, color, label) {
  const x = (target.x - ui.camera.x) * 2;
  const y = (target.y - ui.camera.y) * 2;
  if (x > 40 && x < 1240 && y > 115 && y < 632) return;
  const dx = x - 640;
  const dy = y - 360;
  const scale = Math.min(570 / Math.abs(dx), 202 / Math.abs(dy));
  const cx = 640 + dx * scale;
  const cy = 360 + dy * scale;
  c.save();
  c.translate(cx, cy);
  c.rotate(Math.atan2(dy, dx));
  c.fillStyle = color;
  c.strokeStyle = '#081621';
  c.lineWidth = 3;
  c.beginPath();
  c.moveTo(15, 0);
  c.lineTo(-9, 11);
  c.lineTo(-5, 0);
  c.lineTo(-9, -11);
  c.closePath();
  c.stroke();
  c.fill();
  c.restore();
  if (label) {
    rect(c, cx - 37, cy + 14, 74, 25, '#141415df');
    text(c, label, cx, cy + 29, 21, cream, 'center');
  }
}

export function hud(c, ui, context, heroes) {
  const s = ui.game;
  inventory(c, s);
  vitals(c, s, heroes);
  clock(c, ui, s);
  controls(c, ui, s);
  if (ui.panel === 'place') return;
  if (s.hearth) {
    indicator(c, ui, s.hearth, gold, 'Hearth');
    for (const e of s.enemies) indicator(c, ui, e, coral);
  }
  const hungry = s.people.some(p => p.hunger >= MEAL);
  if (s.messageTime && !ui.errorTime) notice(c, s.message, 129, gold);
  else if (ui.options.hints || hungry || s.enemies.length) {
    notice(c, objective(s), 129, hungry || s.enemies.length ? coral : cream);
  }
  if (ui.errorTime) return;
  if (!s.hearth) {
    const pos = { x: center(s.hero.x), y: center(s.hero.y) };
    const issue = siteError(s, pos);
    if (issue) notice(c, issue, 570, coral);
    else tip(c, ui, 'accept', context.label, 570, gold);
  } else if (context) {
    tip(c, ui, 'accept', context.label, 570, gold);
  } else if (ui.options.hints && !s.enemies.length) {
    const count = idle(s).length;
    if (count) notice(c, count + ' idle  ·  Assign work in Council', 570, mint);
  }
}
