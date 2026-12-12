import { RESOURCES, TILE } from '../game/data.js';
import { capacity, heroData, idle } from '../game/state.js';
import { tabs } from './menus.js';
import { inventory } from './hud.js';
import { coral, cream, gold, ink, mint, muted, frame, text, hint, icon, keyName, rect, diamond, rule, paragraph, ribbon, preview } from './paint.js';

function modal(c, ui, t) {
  const s = ui.game;
  const panel = ui.panel;
  const titles = {
    settings: 'Settings', pause: 'Journey paused', replace: 'New journey', discard: 'Save failed',
    visitor: 'A traveler arrives', altar: 'The Old Altar', farm: 'Plantation built',
    lost: 'Ashes remain', won: 'A new dawn',
  };
  let body = '';
  let totals;
  let kind;
  if (panel === 'replace') body = 'Starting a new journey replaces your saved settlement.';
  if (panel === 'discard') body = 'Browser storage is unavailable. Leaving will lose your progress.';
  if (panel === 'farm') {
    kind = 'farm';
    body = 'A plantation needs one worker to grow food. You can change jobs in the council.';
  }
  if (panel === 'visitor') {
    kind = 'visitor';
    body = 'A stranger asks for a place by the fire. They will work for food.  ' + s.people.length + ' / ' + capacity(s) + ' beds used.';
  }
  if (panel === 'altar') {
    kind = 'altar';
    body = 'Sacrifice one idle settler forever to unlock the Night Spire, a tower that calls down lightning.';
  }
  if (panel === 'lost' || panel === 'won') {
    kind = panel === 'won' ? 'fire' : 'brute';
    const reason = !s.hero.hp ? 'Your hero fell.' : !s.people.length ? 'No settlers remain.' : 'The hearth went cold.';
    body = panel === 'won' ? 'You held the hearth for three nights.' : reason;
    totals = 'Day ' + s.day + '   /   ' + s.kills + ' foes defeated   /   ' + s.losses + ' settlers lost';
  }
  const h = 162 + ui.rows.length * 62 + (body ? 102 : 0) + (kind ? 76 : 0);
  const y = 350 - h / 2;
  frame(c, 342, y, 596, h, true);
  text(c, titles[panel], 640, y + 57, 35, cream, 'center', true);
  rule(c, 403, y + 98, 474);
  if (kind) preview(c, kind, 640, y + 155, t, s.hearth?.level);
  if (totals) {
    text(c, body, 640, y + 238, 29, cream, 'center');
    text(c, totals, 640, y + 271, 26, muted, 'center');
  } else if (body) paragraph(c, body, 640, y + (kind ? 232 : 145), 490, 28, cream, 'center');
  const top = y + h - ui.rows.length * 62 - 34;
  ui.rows.forEach((row, i) => ribbon(c, ui, row, i, 388, top + i * 62, 504, 54));
  const issue = ui.rows[ui.index]?.issue;
  if (issue) text(c, issue, 640, y + h + 30, 26, coral, 'center');
  if (panel === 'settings') {
    if (ui.rows[ui.index].name === 'Export journey') hint(c, ui, 'choose', 'Download JSON', 526, y + h + 45, true);
    else hint(c, ui, ui.pad ? 'move' : 'A/D', 'Adjust', 526, y + h + 45);
  }
  if (panel === 'pause') text(c, 'Valley  ' + s.seed + '    /    Day ' + s.day, 640, y + h + 40, 27, cream, 'center');
}

function tabRow(c, ui, labels) {
  const left = ui.pad ? keyName(ui, 'council') : 'A';
  const right = ui.pad ? keyName(ui, 'map') : 'D';
  for (const [i, key] of [left, right].entries()) {
    const x = i ? 1017 : 263;
    frame(c, x - 24, 132, 48, 36);
    text(c, key, x, 152, 24, cream, 'center');
    ui.targets.push({ x: x - 30, y: 120, w: 60, h: 60, action: i ? 'map' : 'council' });
  }
  labels.forEach((name, i) => {
    const x = 396 + i * 244;
    const active = ui.tab === i;
    text(c, name, x, 151, 28, active ? gold : muted, 'center', true);
    if (active) rule(c, x - 78, 182, 156);
    if (!active) ui.targets.push({ x: x - 105, y: 119, w: 210, h: 60, action: (ui.tab + 1) % 3 === i ? 'map' : 'council' });
  });
}

function guide(c, ui) {
  const key = name => keyName(ui, name);
  const sections = [
    [
      ['Found a settlement', 'Move with ' + key('move') + '. Press ' + key('accept') + ' on open grass to light the hearth and start the clock. Survive three nights.'],
      ['Feed the camp', 'Open Build with ' + key('build') + '. Place a plantation, then appoint a farmer. Each settler eats one food every 24 seconds. Another missed meal is fatal.'],
      ['Assign work', 'Use ' + key('council') + ' for the council. Assign idle hands to timber, stone, berries or relics. Recall workers under People. Cargo must reach home first.'],
      ['Welcome travelers', 'Invite or turn away newcomers. Cottages add three beds. Find waiting visitors under Work or speak to them by the fire.'],
    ],
    [
      ['Stand your ground', 'Heroes attack automatically. Close in on ranged spirits. Dodge with ' + key('dodge') + ' and cast your power with ' + key('power') + '. Rest near the hearth between raids.'],
      ['Prepare for night', 'Build towers. Train guards or archers at the barracks. Press ' + key('rally') + ' to rally troops or send them home. Red arrows point to raiders, even by day.'],
      ['Protect the fire', 'If the fire goes out, your hero falls or everyone dies, the journey ends. Mend the hearth under Work. It grows stronger at dawn.'],
      ['Explore the valley', 'Check the map with ' + key('map') + '. Recover a relic to finish Research. The Old Altar offers a powerful tower in exchange for a life.'],
    ],
    [
      ['Move and interact', key('move') + ' moves your hero and building site. ' + key('accept') + ' confirms or interacts. ' + key('back') + ' closes menus. Use left and right to change tabs.'],
      ['Settlement', key('build') + ' opens Build. ' + key('council') + ' opens Work, People and Research. ' + key('map') + ' shows the valley. Time stops in menus.'],
      ['Combat', key('power') + ' casts a hero power. ' + key('dodge') + ' dodges. The Warden restores health and boosts crops. The Ember burns foes and speeds attacks.'],
      ['Time and sound', key('speed') + ' switches between normal and double speed. ' + key('pause') + ' pauses. The game saves locally. A click or key may be needed for sound.'],
    ],
  ];
  frame(c, 136, 92, 1008, 552, true);
  tabRow(c, ui, ['Settling', 'Survival', 'Controls']);
  sections[ui.tab].forEach(([name, description], i) => {
    const y = 236 + i * 100;
    diamond(c, 192, y, 6, gold);
    text(c, name, 214, y, 32, gold);
    paragraph(c, description, 214, y + 35, 864, 27, cream);
  });
  hint(c, ui, 'back', 'Back', 573, 677, true);
}

function detailPanel(c, ui, t) {
  const s = ui.game;
  const selected = ui.rows[ui.index];
  const council = ui.panel === 'council';
  inventory(c, s, 25);
  frame(c, 147, 106, 986, 516, true);
  if (council) tabRow(c, ui, tabs);
  else {
    text(c, ui.panel === 'build' ? 'Construction' : 'Train troops', 640, 154, 36, gold, 'center', true);
    rule(c, 259, 185, 762);
  }
  const first = Math.max(0, ui.index - 6);
  const step = ui.rows.length > 6 ? 54 : 62;
  ui.rows.slice(first, first + 7).forEach((row, j) => ribbon(c, ui, row, first + j, 187, 211 + j * step, 417, step - 6, 30));
  if (ui.rows.length > 7) {
    rect(c, 614, 211, 4, 372, '#504641');
    rect(c, 614, 211 + 342 * ui.index / (ui.rows.length - 1), 4, 30, gold);
  }
  rect(c, 638, 216, 2, 353, '#554a3a');
  text(c, idle(s).length + ' idle   /   ' + s.people.length + ' settlers', 865, 226, 27, muted, 'center');
  if (selected.tech !== undefined) {
    const nodes = [[865, 262], [821, 302], [909, 302], [865, 342]];
    c.beginPath();
    for (const [x, y] of [nodes[0], nodes[1], nodes[3], nodes[2], nodes[0]]) c.lineTo(x, y);
    c.strokeStyle = '#95744e';
    c.lineWidth = 3;
    c.stroke();
    nodes.forEach(([x, y], i) => {
      diamond(c, x, y, 14, s.tech.includes(i) ? mint : ui.index === i ? gold : '#826748');
      diamond(c, x, y, 9, ink);
      if (s.tech.includes(i) || ui.index === i) diamond(c, x, y, 6, heroData(s).color);
    });
  } else preview(c, selected.kind, 865, 304, t, s.hearth?.level);
  text(c, selected.name, 865, 383, 35, gold, 'center');
  paragraph(c, selected.detail, 865, 424, 388, 27, cream, 'center');
  if (selected.cost) {
    const entries = Object.entries(selected.cost);
    entries.forEach(([kind, n], i) => {
      const x = 797 + (i - (entries.length - 1) / 2) * 157;
      icon(c, kind, x, 519);
      text(c, n + ' ' + RESOURCES[kind].name, x + 23, 521, 26, s.stock[kind] >= n ? mint : coral);
    });
  }
  const issue = selected.issue;
  if (issue) text(c, issue, 865, 570, 26, issue === 'Learned' ? mint : coral, 'center');
  hint(c, ui, 'back', 'Back', 437, 668, true);
  hint(c, ui, 'choose', ui.panel === 'build' ? 'Choose site' : 'Select', 684, 668, true);
}

function mapPanel(c, ui) {
  const s = ui.game;
  const { map } = s;
  frame(c, 131, 57, 1018, 583, true);
  const x = 178;
  const y = 107;
  const k = 8;
  const scale = k / TILE;
  rect(c, x - 3, y - 3, 646, 486, '#a58051');
  rect(c, x, y, 640, 480, '#716b54');
  map.tiles.forEach((tile, i) => {
    if (tile === 'water') rect(c, x + (i % map.cols) * k, y + Math.floor(i / map.cols) * k, k, k, '#2b414a');
  });
  const point = (p, r, color) => diamond(c, x + p.x * scale, y + p.y * scale, r, color);
  for (const node of map.nodes) {
    if (!node.amount) continue;
    const colors = { wood: '#272e24', berries: '#ed8f7a', stone: '#ced3ce', relic: gold };
    point(node, node.kind === 'relic' ? 8 : 4, colors[node.kind]);
  }
  for (const b of s.buildings) point(b, 5, '#d08b52');
  if (s.hearth) point(s.hearth, 11, '#ff943e');
  point(s.altar, 10, '#dd98ff');
  for (const e of s.enemies) point(e, 7, '#ec3239');
  point(s.hero, 9, ink);
  point(s.hero, 6, cream);
  text(c, 'The Valley', 977, 143, 30, gold, 'center', true);
  text(c, 'Seed   ' + s.seed, 977, 185, 26, muted, 'center');
  rule(c, 874, 217, 208);
  const labels = [['Hero', cream], ['Hearth', '#ff943e'], ['Old Altar', '#dd98ff'], ['Relic', gold], ['Stone', '#ced3ce'], ['Berries', '#ed8f7a'], ['Raiders', '#ec3239']];
  labels.forEach(([name, color], i) => {
    diamond(c, 901, 259 + i * 47, 8, color);
    text(c, name, 930, 261 + i * 47, 29);
  });
  hint(c, ui, 'back', 'Close map', 550, 675, true);
}

export function panels(c, ui, t) {
  rect(c, 0, 0, 1280, 720, '#090707ae');
  if (['build', 'train', 'council'].includes(ui.panel)) return detailPanel(c, ui, t);
  if (ui.panel === 'guide') return guide(c, ui);
  if (ui.panel === 'map') return mapPanel(c, ui);
  modal(c, ui, t);
}
