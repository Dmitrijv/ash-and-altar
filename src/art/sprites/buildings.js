import { gold, ink, light } from './pixels.js';
import { ritualFrame } from './ritual.js';

const timber = {
  '#': ink, w: light, g: gold, d: '#472634', s: '#6f3930', m: '#a65b38', b: '#de9453', a: '#fcca78',
  k: '#313041', l: '#525468', n: '#8a8b97', h: '#c4c0af', r: '#c03830', t: '#831f37', o: '#cf7537',
};
const roofs = {
  house: ['#6c2d38', '#ab4535', '#ce5c37', '#eb7c3b', '#ffad56'],
  barracks: ['#542237', '#85243c', '#aa2a3a', '#d03e36', '#f96941'],
  tower: ['#242542', '#384366', '#436080', '#568796', '#93bebb'],
  forge: ['#2b1f38', '#533347', '#704052', '#a6544c', '#d38551'],
};

function post(p, x, y, height) {
  p.box(x, y, 5, height, ink);
  p.box(x + 1, y + 1, 3, height - 2, timber.s);
  p.box(x + 1, y + 1, 2, height - 3, timber.m);
  p.box(x + 1, y + 1, 1, height - 6, timber.b);
  p.box(x, y + height - 5, 5, 2, timber.k);
  p.box(x + 1, y + height - 5, 3, 1, timber.n);
}

function stonework(p, x, y, width, rows) {
  p.box(x, y, width, rows * 4 + 1, ink);
  for (let row = 0; row < rows; row++) {
    const top = y + row * 4 + 1;
    p.box(x + 1, top, width - 2, 3, timber.l);
    p.box(x + 1, top, width - 3, 2, timber.n);
    for (let i = row % 2 ? 3 : 6; i < width - 1; i += 7) {
      p.box(x + i, top, 1, 3, timber.k);
      p.box(x + i - 2, top, 2, 1, timber.h);
    }
  }
}

function pennant(p, x, y, frame) {
  const lift = [0, 0, 1, 1, 1, 0, -1, -1];
  p.box(x - 1, y - 2, 3, 17, ink);
  p.box(x, y - 1, 1, 16, timber.b);
  p.oval(x, y - 1, 2, 1, ink);
  p.dot(x, y - 1, gold);
  for (let i = 0; i < 13; i++) {
    const top = y + 1 + lift[(frame + 8 - Math.floor(i / 2)) % 8];
    const h = 8 - Math.floor(i / 2);
    p.box(x + i + 1, top, 1, h, timber.t);
    p.box(x + i + 1, top, 1, h - 2, i < 2 ? gold : '#eb452e');
    p.dot(x + i + 1, top, '#ff9261');
  }
}

function chimney(p, x, y, frame) {
  for (let i = 0; i < 3; i++) {
    const age = (frame + i * 3) % 8;
    p.oval(x + 4 + Math.floor(age / 2), y - 1 - age, 2 + i, 2, '#fff0cd40');
  }
  stonework(p, x, y, 8, 3);
  p.box(x - 1, y, 10, 4, ink);
  p.box(x, y + 1, 8, 2, timber.n);
  p.box(x, y + 1, 6, 1, timber.h);
}

function roof(p, x, y, radius, rows, kind) {
  const colors = roofs[kind];
  const taper = kind === 'tower' ? 3 : kind === 'barracks' ? 2 : 1;
  for (let row = 0; row < rows; row++) {
    const half = radius - (rows - 1 - row) * taper;
    const top = y + row * 4;
    p.box(x - half - 1, top, 2 * half + 3, 6, ink);
    p.box(x - half, top + 1, 2 * half + 1, 4, colors[0]);
    for (let i = 0; i < 2 * half; i++) {
      const tile = Math.floor((i + (row % 2) * 3) / 6);
      const offset = (i + (row % 2) * 3) % 6;
      if (offset === 5) continue;
      const base = (tile * 7 + row * 5) % 4 === 1 || i > half * 1.6 ? 1 : 2;
      p.box(x - half + i, top + 1, 1, 3, colors[base]);
      if (offset < 4) p.dot(x - half + i, top + 2, colors[base + 1]);
      if (offset < 2) p.dot(x - half + i, top + 3, colors[base + 2]);
    }
    p.box(x - half, top + 1, 2, 4, colors[4]);
  }
  const ridge = radius - (rows - 1) * taper;
  p.box(x - ridge - 2, y - 2, ridge * 2 + 5, 4, ink);
  p.box(x - ridge - 1, y - 1, ridge * 2 + 3, 2, colors[1]);
  p.box(x - ridge - 1, y - 1, ridge * 2 + 1, 1, colors[4]);
  p.box(x - radius - 1, y + rows * 4 + 2, radius * 2 + 3, 3, ink);
  p.box(x - radius, y + rows * 4 + 2, radius * 2 + 1, 1, timber.b);
  p.box(x - radius, y + rows * 4 + 3, radius * 2 + 1, 1, timber.s);
}

function windowPane(p, x, y) {
  p.stamp(x, y, timber, [
    '.#######', '.#wwdgw#', '.#wgdgg#', '.#ddddd#', '.#ggdgb#', '.#gbdbb#', '#########', '#abbbmms#', '.#######',
  ]);
}

function lodge(p, kind, frame) {
  const hall = kind === 'barracks';
  const half = hall ? 19 : 17;
  p.box(-half, -15, half * 2 + 1, 25, ink);
  p.box(1 - half, -11, half * 2 - 1, 19, '#df995d');
  p.box(1 - half, -8, half * 2 - 1, 5, timber.m);
  stonework(p, -half, 6, half * 2 + 1, 1);
  for (const x of [-half, -7, 3, half - 4]) post(p, x, -10, 21);
  for (const x of [-half + 4, half - 13]) windowPane(p, x, -3);
  p.stamp(-5, -4, timber, [
    '..#######', '.#abbmmsd#', '#ab#####ms#', '#m#mbsms#s#', '#m#bmsms#s#',
    '#m#bmsms#s#', '#m#sssss#s#', '#m#mbsms#s#', '#m#bmsmg#s#', '#m#bmsms#s#',
    '#m#mbsms#s#', '#m#sssss#s#', '#m#mbsms#s#', '###########',
  ]);
  for (let i = 0; i < 2; i++) stonework(p, -6 - i, 8 + 3 * i, 13 + 2 * i, 1);
  if (hall) pennant(p, 0, -42, frame);
  else chimney(p, 7, -35, frame);
  roof(p, 0, hall ? -32 : -28, half + 3, hall ? 5 : 4, kind);
}

function gable(p, hall) {
  for (let row = 0; row < 11; row++) {
    p.box(-row, -16 + row, 2 * row + 1, 1, timber.d);
    if (row > 2) p.box(2 - row, -16 + row, 2 * row - 3, 1, timber.m);
    for (const side of [-1, 1]) {
      p.box(row * side - 1, -19 + row, 3, 5, ink);
      p.box(row * side - 1, -18 + row, 3, 3, timber.b);
      p.dot(row * side, -18 + row, timber.a);
    }
  }
  if (hall) {
    p.stamp(-6, -16, timber, [
      '.###########', '#agggggggggg#', '#grrrrwrrrrg#', '#grrrwwwrrrg#', '#grrwwwwwrrg#',
      '#grtrrwrtrrg#', '.#grtrwrtrg#', '..#grtwtgg#', '...#gtrtg#', '....#ggg#', '.....###',
    ]);
    for (const x of [-22, 14]) {
      p.stamp(x, -8, { ...timber, r: '#dc3330' }, [
        '#########', '#agggggs#', '#trrrrtt#', '#trgrrtt#', '#trwgrtt#', '#rgwggrt#',
        '#trwgrtt#', '#trgrrtt#', '#trrrrtt#', '#trrrrtt#', '#tggggtt#', '#ttrrrtt#',
        '#trr#rtt#', '#tr#.#tt#', '###...###',
      ]);
    }
  } else {
    windowPane(p, -4, -13);
    p.stamp(-19, 3, timber, [
      '..#.#', '.#b#b#', '#mgagm#', '#ssmms#', '#hnhhh#', '#mmoms#', '#mnnhs#', '.#sss#', '..###',
    ]);
    p.stamp(10, -9, { ...timber, l: '#b5cf62', v: '#658f45', c: '#304d3b' }, [
      '.llcc..l', 'vvlvvcllc', '.ccvvcvvcc', '...clccvc', '....c.lvcc', '......ccclc', '.......clv', '.......cv', '........c',
    ]);
  }
}

function tower(p, frame) {
  for (const x of [-13, 9]) {
    post(p, x, -19, 29);
    stonework(p, x - 1, 6, 7, 1);
  }
  for (const side of [-1, 1]) {
    for (let i = 0; i < 6; i++) {
      const color = [ink, timber.b, timber.m, timber.s, timber.s, ink][i];
      p.line(-10 * side, i - 11, 10 * side, i + 3, color);
    }
  }
  p.box(-12, -32, 25, 16, ink);
  for (const x of [-12, 8]) post(p, x, -30, 12);
  for (const x of [-6, 1]) windowPane(p, x - 1, -28);
  p.box(-16, -21, 33, 11, ink);
  for (let x = -15; x < 15; x += 5) {
    p.box(x, -20, 4, 9, timber.s);
    p.box(x, -19, 3, 7, timber.m);
    p.box(x, -19, 1, 4, timber.b);
  }
  for (const y of [-22, -13]) {
    p.box(-17, y, 35, 4, ink);
    p.box(-16, y + 1, 33, 2, timber.s);
    p.box(-16, y + 1, 30, 1, timber.a);
  }
  pennant(p, -2, -51, frame);
  roof(p, 0, -43, 16, 3, 'tower');
  p.stamp(-4, -21, timber, [
    '#########', '#agggggs#', '#rnwgntr#', '#rwwwgtr#', '#rrwwttr#', '#rrwrttr#',
    '#rrgrttr#', '#rrtrttr#', '#rrtrtt#', '.#rttt#', '..#gt#', '...##',
  ]);
}

function forge(p, frame) {
  p.box(-19, -15, 29, 24, ink);
  for (const x of [-18, -2]) post(p, x, -14, 24);
  for (let y = -8; y < 5; y += 4) p.box(-13, y, 13, 3, timber.s);
  windowPane(p, -12, -6);
  roof(p, -7, -25, 14, 3, 'forge');
  chimney(p, 8, -39, frame);
  stonework(p, 6, -31, 12, 4);
  stonework(p, 4, -21, 16, 3);
  stonework(p, 1, -14, 21, 6);
  p.stamp(4, -9, timber, [
    '...#########', '..#hhhnnnnnl#', '.#hn#######nl#', '.#n##rrrrr##l#', '#hn#rrrttrr#nl#',
    '#n##rttttrr##l#', '#n#rrrrrrrrr#l#', '#l#rrrrrrrrr#l#', '#l#rrrrrrrrr#l#', '#l#rrrrrrrrr#l#',
    '#l#rrrrrrrrr#l#', '#l#rrrrrrrrr#l#', '###############', '#nnnnnnnnnnnll#', '###############',
  ]);
  for (let i = 0; i < 9; i++) {
    const h = [2, 5, 3, 6, 4, 5, 7, 4][(frame + i * 3) % 8];
    p.box(7 + i, 3 - h, 1, h, '#ff7921');
    p.box(7 + i, 5 - h, 1, h - 2, gold);
    p.dot(7 + i, 2, light);
  }
  p.stamp(-14, 1, timber, [
    '.#################', '#hhhhhhhhhhhhhnnn#', '.#nnnnnlllllllk##', '..##nnllllllkk#',
    '....##nllllk##', '......#nlllk#', '.....#nnlllk#', '....#hnnnlllk#', '....##########',
    '....#bmmsmmd#', '....#mmssssd#', '....#ssssssd#', '.....#######',
  ]);
}

function farm(p, frame) {
  const field = { ...timber, c: '#436033', e: '#a8bb48', y: '#e5912a', u: '#583329' };
  for (let row = 0; row < 4; row++) {
    const y = row * 7 - 9;
    p.oval(0, y + 1, 22, 4, '#633731');
    p.oval(-1, y, 21, 3, '#a35b36');
    p.box(-18, y - 2, 35, 1, '#c67c45');
    for (let i = 0; i < 9; i++) {
      const x = i * 4 - 16 + (row % 2);
      const height = 6 + (i * 3 + row * 2) % 4;
      const sway = ((frame + i + row) % 8 < 4) ? 1 : 0;
      p.stamp(x - 2, y - 4, field, ['c..ee', 'ec.ec', '.cec.', '.cec.', '..c..']);
      p.line(x, y - 1, x + sway, y - height, field.a);
      p.stamp(x - 1 + sway, y - height, field, ['.w.', 'ygg', '.gy', '.y.']);
    }
  }
  for (const x of [-22, 18]) {
    for (const y of [-12, -2, 9]) post(p, x, y, 9);
    p.box(x + 1, -11, 3, 22, timber.d);
    p.box(x + 1, -11, 2, 22, timber.b);
  }
  for (const x of [-20, 7]) {
    p.box(x, 11, 13, 5, ink);
    p.box(x, 12, 13, 3, timber.m);
    p.box(x, 12, 13, 1, timber.a);
    post(p, x + 3, 8, 9);
  }
  p.stamp(-19, -26, field, [
    '.....#####', '....#wgggo#', '....#rrrtt#', '..##awggggo##', '..###########', '....#g#g#g#',
    '....#ggggg#', '.....#ooo#', '.#####rrr####', '#amrrrtrtrrrm#', '.###rrrttr###', '....#rrtt#',
    '....#rttt#', '....##mm##', '.....#sm#', '.....#sm#', '.....#sm#', '.....####',
  ]);
}

export function buildingFrame(p, kind, frame, level) {
  p.oval(4, 5, 21, 11, '#1726384d');
  if (kind === 'tower') tower(p, frame);
  else if (kind === 'farm') farm(p, frame);
  else if (kind === 'forge') forge(p, frame);
  else if (kind === 'house' || kind === 'barracks') {
    lodge(p, kind, frame);
    gable(p, kind === 'barracks');
  } else ritualFrame(p, kind, frame, level);
}
