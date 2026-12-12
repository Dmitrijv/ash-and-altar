import { gold, ink, light } from './pixels.js';
import { ritualFrame } from './ritual.js';

const timber = {
  '#': ink, w: light, g: gold, d: '#2c1e1a', s: '#4d3023', m: '#774e33', b: '#a67850', a: '#c39a69',
  k: '#292828', l: '#434346', n: '#75716a', h: '#aba494', r: '#932c23', t: '#59191c', o: '#d46b2d',
};
const roofs = {
  house: ['#332822', '#584135', '#795544', '#9c6e4c', '#bd9668'],
  barracks: ['#281a1e', '#482122', '#6a3028', '#8d4330', '#b66943'],
  tower: ['#1b2024', '#2a3238', '#3b494f', '#55656b', '#869190'],
  forge: ['#271f1e', '#3a302e', '#4b403c', '#715548', '#987361'],
};

function post(p, x, y, height) {
  p.box(x, y, 5, height, ink);
  p.box(x + 1, y + 1, 3, height - 2, timber.s);
  p.box(x + 1, y + 1, 2, height - 3, timber.m);
  p.box(x + 1, y + 1, 1, height - 6, timber.b);
  for (let i = 3; i < height - 5; i += 7) {
    p.box(x + 1, y + i, 1, 2, timber.m);
    p.box(x + 2, y + i + 2, 1, 3, timber.d);
  }
  p.box(x, y + height - 5, 5, 2, timber.k);
  p.box(x + 1, y + height - 5, 2, 1, timber.n);
  p.dot(x + 1, y + height - 4, timber.h);
}

function stonework(p, x, y, width, rows) {
  p.box(x, y, width, rows * 4 + 1, ink);
  for (let row = 0; row < rows; row++) {
    const top = y + row * 4 + 1;
    p.box(x + 1, top, width - 2, 3, timber.k);
    for (let i = 1; i < width - 1;) {
      const length = Math.min(width - i - 1, (i + row * 3) % 5 + 4);
      if (length > 1) {
        p.box(x + i, top, length - 1, 3, timber.l);
        p.box(x + i, top, length - 1, 1, timber.n);
        p.box(x + i, top, Math.floor(length / 2), 2, i < width / 2 ? timber.n : timber.l);
        if (i < width / 2) p.dot(x + i + 1, top, timber.h);
      }
      i += length;
    }
  }
}

function pennant(p, x, y, frame) {
  const lift = [0, 0, 1, 1, 1, 0, -1, -1];
  p.box(x - 1, y - 2, 3, 17, ink);
  p.box(x, y - 1, 1, 16, timber.b);
  p.box(x - 1, y - 2, 3, 3, ink);
  p.dot(x, y - 1, gold);
  for (let i = 0; i < 13; i++) {
    const top = y + 1 + lift[(frame + 8 - Math.floor(i / 2)) % 8];
    const h = [8, 8, 8, 8, 8, 7, 8, 7, 7, 5, 3, 4, 2][i];
    p.box(x + i + 1, top, 1, h, timber.t);
    p.box(x + i + 1, top, 1, h - 1, i < 1 ? timber.b : timber.r);
    p.dot(x + i + 1, top, '#c15336');
    if (i > 1 && i < 6) p.dot(x + i + 1, top + 3, gold);
    if (i === 4) p.box(x + 5, top + 1, 1, 5, timber.a);
    if (i > 8 && i < 12) p.dot(x + i + 1, top + 6, timber.t);
  }
}

function chimney(p, x, y, frame) {
  for (let i = 0; i < 3; i++) {
    const age = (frame + i * 3) % 8;
    p.oval(x + 4 + Math.floor(age / 2), y - 1 - age, 2 + i, 2, '#43362960');
  }
  stonework(p, x, y, 8, 3);
  p.box(x - 1, y, 10, 4, ink);
  p.box(x, y + 1, 8, 2, timber.n);
  p.box(x, y + 1, 6, 1, timber.h);
}

function roof(p, x, y, radius, rows, kind) {
  const colors = roofs[kind];
  const taper = kind === 'tower' ? 3 : 2;
  for (let row = 0; row < rows; row++) {
    const half = radius - (rows - 1 - row) * taper;
    const top = y + row * 4;
    for (let j = 0; j < 4; j++) {
      const r = half - Math.floor((3 - j) * taper / 4);
      p.box(x - r - 1, top + j, 2 * r + 3, 2, ink);
      p.box(x - r, top + j + 1, 2 * r + 1, 1, colors[0]);
      p.dot(x - r, top + j + 1, colors[4]);
    }
    // Break up courses of split shingles with chipped edges and patches of moss.
    for (let i = 2; i < 2 * half - 1; i += 4) {
      const left = x - half + i;
      const wear = (i * 3 + row * 5 + i * row) % 7;
      const base = wear < 2 || i > half * 1.5 ? 1 : 2;
      p.box(left, top + 1, 3, 3, colors[base]);
      p.box(left, top + 2, 4, 1, colors[base]);
      p.box(left + 1, top + 3, 2, 1, wear === 1 ? '#64603d' : colors[base + 1]);
      if (wear === 4) p.dot(left, top + 3, colors[0]);
      if (wear > 4) p.dot(left, top + 2, colors[base + 2]);
    }
  }
  const ridge = radius - (rows - 1) * taper;
  p.box(x - ridge - 2, y - 2, ridge * 2 + 5, 4, ink);
  p.box(x - ridge - 1, y - 1, ridge * 2 + 3, 2, colors[1]);
  p.box(x - ridge - 1, y - 1, ridge * 2 + 1, 1, colors[4]);
  p.box(x - radius - 1, y + rows * 4 + 2, radius * 2 + 3, 3, ink);
  p.box(x - radius, y + rows * 4 + 2, radius * 2 + 1, 1, timber.m);
  p.box(x - radius, y + rows * 4 + 3, radius * 2 + 1, 1, timber.s);
  for (let i = -radius + 1; i < radius; i += 5) {
    p.box(x + i, y + rows * 4 + 3, 3, 4, ink);
    p.box(x + i, y + rows * 4 + 3, 2, 2, timber.m);
    p.dot(x + i, y + rows * 4 + 3, timber.b);
  }
}

function windowPane(p, x, y) {
  p.stamp(x, y, timber, [
    '..#####', '.#ogdgo#', '.#wgdgg#', '.#sssss#', '.#ggdgo#', '.#godoo#', '#########', '#abmmsss#', '.#######',
  ]);
}

function lodge(p, kind, frame) {
  const hall = kind === 'barracks';
  const half = hall ? 19 : 17;
  p.box(-half, -15, half * 2 + 1, 25, ink);
  stonework(p, -half, -10, half * 2 + 1, 5);
  p.box(1 - half, -10, half * 2 - 1, 6, '#160e0f9f');
  for (const side of [-1, 1]) {
    p.line(half * side, 4, side * 6, -8, timber.d);
    p.line(half * side, 3, side * 6, -9, timber.m);
  }
  for (const x of [-half, -7, 3, half - 4]) post(p, x, -10, 21);
  for (const x of [-half + 4, half - 13]) windowPane(p, x, -3);
  p.stamp(-5, -4, timber, [
    '..#######', '.#abbmmsd#', '#ab#####ms#', '#m#mbsms#s#', '#m#bmsms#s#',
    '#m#bmsms#s#', '#m#sssss#s#', '#m#mbsms#s#', '#m#bmsmg#s#', '#m#bmsms#s#',
    '#m#mbsms#s#', '#m#sssss#s#', '#m#mbsms#s#', '###########',
  ]);
  for (let i = 0; i < 2; i++) stonework(p, -6 - i, 8 + 3 * i, 13 + 2 * i, 1);
  if (hall) {
    for (const x of [-10, 9]) pennant(p, x, -50, frame + (x < 0 ? 2 : 0));
  } else chimney(p, 7, -42, frame);
  roof(p, 0, hall ? -40 : -36, half + 3, hall ? 7 : 6, kind);
}

function gable(p, hall) {
  for (let row = 0; row < 22; row++) {
    const r = Math.floor(row / 2);
    const y = row - 28;
    p.box(-r, y, 2 * r + 1, 1, timber.d);
    if (r > 1 && row % 3) p.box(1 - r, y, 2 * r - 1, 1, timber.s);
    for (const side of [-1, 1]) {
      p.box(r * side - 2, y, 5, 1, ink);
      p.box(r * side - 1, y, 3, 1, timber.m);
      p.dot(r * side - 1, y, side === -1 ? timber.a : timber.b);
    }
  }
  p.stamp(-3, -33, timber, ['...a', '...m', '.#.b.#', '.mbabm', '..mbm', '.#sms#', '.msssm', 'mbm#msm']);
  p.box(-1, -23, 3, 16, timber.m);
  p.box(-1, -23, 1, 16, timber.b);
  p.box(-10, -6, 21, 2, ink);
  p.box(-9, -6, 19, 1, timber.b);
  if (hall) {
    p.stamp(-6, -19, timber, [
      '.###########', '#hhnnnnnnnnl#', '#nrrrtgtrrrl#', '#nrrrgwgrrtl#', '#nrrttgtrrtl#',
      '#nrrgwwwwgtl#', '.#nrttgtrtl#', '.#nrtwgttrl#', '..#nrtgtrl#', '...#ntgtl#', '....#ngl#', '.....###',
    ]);
    for (const x of [-22, 14]) {
      p.stamp(x, -8, timber, [
        '#########', '#abmbmms#', '#trrtrtt#', '#trrtrtt#', '#trrgtrt#', '#rrgwgrt#',
        '#trrgtrt#', '#trrgtrt#', '#trrgtrt#', '#trrttrt#', '#trrttrt#', '#ttstrtt#',
        '#trt#rtt#', '#tr#.#tt#', '#t#..#tt#', '.#....#t', '......#',
      ]);
    }
  } else {
    windowPane(p, -4, -16);
    p.stamp(-19, 3, timber, [
      '..#.#', '.#b#b#', '#mgagm#', '#ssmms#', '#hnhhh#', '#mmoms#', '#mnnhs#', '.#sss#', '..###',
    ]);
    p.stamp(10, -9, { ...timber, l: '#7c7549', v: '#4d5331', c: '#282e22' }, [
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
      const color = [ink, timber.b, timber.m, timber.s, timber.d, ink][i];
      p.line(-10 * side, i - 11, 10 * side, i + 3, color);
    }
  }
  p.stamp(-3, -6, timber, ['.#####', '#nhnnl#', '#nlkll#', '#nknkl#', '.#lkl#', '..###']);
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
    p.box(-16, y + 1, 30, 1, timber.b);
  }
  for (const x of [-16, -10, 8, 14]) {
    p.stamp(x, -24, timber, ['.#', '#b#', '#bm#', '#bs#', '#ms#', '#ms#', '#md#', '#sd#', '#ms#', '#sd#', '#ms#', '#nd#']);
  }
  pennant(p, 9, -51, frame);
  roof(p, 0, -48, 16, 4, 'tower');
  p.stamp(-4, -21, timber, [
    '#########', '#bmnmmns#', '#trrgrtt#', '#trgwgrt#', '#trrgrtt#', '#trrgrtt#',
    '#trrgrtt#', '#trrrttt#', '#trrttt#', '#strrtt#', '#trtrt#', '#tr#tt#', '.#..#t#', '.....#',
  ]);
}

function forge(p, frame) {
  p.box(-19, -15, 29, 24, ink);
  for (const x of [-18, -2]) post(p, x, -14, 24);
  for (let y = -8; y < 5; y += 4) p.box(-13, y, 13, 3, timber.s);
  windowPane(p, -12, -6);
  roof(p, -7, -33, 14, 5, 'forge');
  chimney(p, 8, -42, frame);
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
    p.box(7 + i, 3 - h, 1, h, '#eb541b');
    p.box(7 + i, 5 - h, 1, h - 2, '#ffb536');
    p.dot(7 + i, 2, light);
  }
  p.stamp(-14, 1, timber, [
    '.#################', '#hhhhhhhhhhhhhnnn#', '.#nnnnnlllllllk##', '..##nnllllllkk#',
    '....##nllllk##', '......#nlllk#', '.....#nnlllk#', '....#hnnnlllk#', '....##########',
    '....#bmmsmmd#', '....#mmssssd#', '....#ssssssd#', '.....#######',
  ]);
}

function farm(p, frame) {
  const field = { ...timber, c: '#414126', e: '#858044', y: '#8e5425', g: '#d3a355', w: '#e8c278' };
  for (let row = 0; row < 4; row++) {
    const y = row * 7 - 9;
    p.oval(0, y + 1, 22, 4, '#2b211c');
    p.oval(-1, y, 21, 3, '#533929');
    p.box(-18, y - 2, 35, 1, '#69492d');
    for (let i = 0; i < 9; i++) {
      const x = i * 4 - 16 + (row % 2);
      const height = 5 + (i * 3 + row * 2) % 6;
      const sway = ((frame + i + row) % 8 < 4) ? 1 : 0;
      p.stamp(x - 2, y - 4, field, ['c..ee', 'ec.ec', '.cec.', '.cec.', '..c..']);
      p.line(x, y - 1, x + sway, y - height, field.a);
      p.stamp(x - 1 + sway, y - height, field, ['.w', 'wg', '.gy', 'gy', '.y']);
    }
  }
  for (const x of [-22, 18]) {
    for (const y of [-12, -2, 9]) post(p, x, y, 9);
    p.box(x + 1, -11, 3, 22, timber.d);
    p.box(x + 1, -11, 2, 22, timber.m);
  }
  for (const x of [-20, 7]) {
    p.box(x, 11, 13, 5, ink);
    p.box(x, 12, 13, 3, timber.m);
    p.box(x, 12, 13, 1, timber.a);
    post(p, x + 3, 8, 9);
  }
  p.stamp(-20, -32, field, [
    '......##', '.....#bb##', '....#bbms#', '....#bmdms#', '...#mmmss#',
    '....#sgs#', '...##rrtt#', '..##rrttrms#####', '#abmmmmsmmmmsmsm#',
    '#smrtttttrtrt#', '..#ttrttrrt#t#', '..#t#rrrtt#.t', '..#.#tttrt#.#',
    '....#rtrtr#', '....#st#rr#', '....#d#mm#t', '.....#.#s#', '.......#m#',
    '.......#s#', '.......#m#', '.......#d#', '.......###',
  ]);
}

export function buildingFrame(p, kind, frame, level) {
  p.oval(4, 5, 21, 11, '#110f1166');
  if (kind === 'tower') tower(p, frame);
  else if (kind === 'farm') farm(p, frame);
  else if (kind === 'forge') forge(p, frame);
  else if (kind === 'house' || kind === 'barracks') {
    lodge(p, kind, frame);
    gable(p, kind === 'barracks');
  } else ritualFrame(p, kind, frame, level);
}
