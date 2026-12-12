import { gold, ink, light } from './pixels.js';

const stone = {
  '#': ink, d: '#322639', s: '#4d4156', m: '#796779', h: '#ad9f98', a: '#e5c4a0',
  r: '#c42a46', p: '#fc6195', b: '#ac572d', g: gold, w: light, o: '#f48f32',
};

function flame(p, x, y, radius, height, frame) {
  const fire = ['#eb4022', '#ff7514', '#ffbd18', '#ffe249', '#fff8aa', '#ffffdc'];
  for (let i = 0; i < height; i++) {
    const t = i / height;
    const sway = Math.round(Math.sin(frame * Math.PI / 4 - t * 7) * (1 + t * 2));
    const width = Math.round((1 - t) * radius * (1 + 0.2 * Math.sin(i)));
    for (let j = -width; j <= width; j++) {
      const heat = 1 - t * 0.8 - Math.abs(j) / (radius + 1);
      p.dot(x + sway + j, y - i, fire[Math.max(0, Math.round(heat * 5))]);
    }
  }
}

function plinth(p, y, radius, trim) {
  for (const [offset, color] of [[4, ink], [3, stone.d], [2, stone.s], [1, trim], [0, ink], [-1, stone.m]]) {
    p.oval(0, y + offset, radius, 8, color);
  }
}

function hearth(p, frame, level) {
  const width = 8 + level * 2;
  const bed = 5 - level * 3;
  const trim = level === 3 ? gold : stone.h;
  if (level > 1) {
    plinth(p, 3, 19, trim);
    if (level === 3) plinth(p, -1, 16, stone.b);
    for (const side of [-1, 1]) {
      const x = side * 17;
      const top = level === 3 ? -31 : -18;
      p.box(x - 2, top, 5, 1 - top, ink);
      p.box(x - 1, top, 3, -top, stone.b);
      p.box(x - 1, top, 1, -top, gold);
      p.stamp(x - 3, top, stone, ['#######', '#ggggb#', '#bboob#', '.#bbb#', '..###']);
      if (level === 3) {
        p.stamp(x - 4, top + 8, stone, [
          '#########', '#agggggb#', '#brrrrrb#', '#rrogrrr#', '#rogwgrr#', '#rgwwwgr#',
          '#rogwgrr#', '#rrogrrr#', '#rrrorrb#', '#rrrbrrb#', '#rrb#brb#', '#rb#.#bb#', '#b#...#b#',
        ]);
      }
      flame(p, x, top - 1, 3, 6 + frame % 2, frame + side);
    }
  }
  p.oval(0, bed + 1, width + 5, 9, ink);
  p.oval(0, bed, width + 3, 8, stone.d);
  p.oval(0, bed, width, 6, '#a63b22');
  // Alternate near and far sides of the fire ring around the crossed logs.
  for (const side of [-1, 1]) {
    for (let i = 0; i < 8; i++) {
      const angle = Math.PI * (i + 0.5) / 8;
      const x = Math.round(Math.cos(angle) * (width + 2));
      const y = bed + Math.round(Math.sin(angle) * 8) * side;
      p.oval(x, y, 4, 3, ink);
      p.oval(x, y, 3, 2, stone.s);
      p.oval(x - 1, y - 1, 2, 1, level === 3 ? stone.b : stone.m);
      p.box(x - 2, y - 2, 4, 1, trim);
    }
    if (side === -1) {
      for (const direction of [-1, 1]) {
        for (let i = 0; i < 5; i++) {
          p.line(width * direction, bed + 2 + i, -width * direction, bed - 6 + i,
            [ink, stone.o, stone.b, '#6d3026', ink][i]);
        }
        p.oval(width * direction, bed + 4, 3, 2, ink);
        p.oval(width * direction - 1, bed + 4, 2, 1, stone.o);
        p.dot(width * direction - 1, bed + 4, stone.b);
      }
    }
  }
  if (level > 1) {
    p.stamp(-5, bed + 4, stone, [
      '#....#....#', '#g..#g#..g#', '#gg#gwg#gg#', '.#gggwggg#', '..#bgwgb#', '...#gog#', '....#g#', '.....#',
    ]);
  }
  const h = 11 + level * 5 + [1, 0, -1, 0, 1, 2, 1, 0][frame];
  for (const side of [-1, 1]) {
    flame(p, side * (width - 5), bed, 5, h - 6 + side * (frame % 3), frame + 2 * side);
  }
  flame(p, 0, bed + 1, width - 3, h, frame);
  flame(p, 0, bed + 2, width - 6, Math.floor(h * 0.6), frame + 4);
  for (let i = 0; i < 5; i++) {
    const age = (frame + i * 3) % 8;
    p.dot(i * 4 - 7 + Math.floor(age / 3), bed - h + 5 - age * 2, age < 4 ? light : stone.o);
  }
}

function monolith(p, side, top, color) {
  const x = side * 15;
  p.box(x - 4, top, 9, 3 - top, ink);
  p.box(x - 3, top, 7, 2 - top, stone.s);
  p.box(x - 3, top, 5, -top, stone.m);
  p.box(x - 3, top, 1, -top, stone.h);
  p.stamp(x - 4, top - 2, { ...stone, r: color }, [
    '...#####', '..#ahhhs#', '.#hhhms#', '#hhmmms#', '#hmmmss#', '#mmddds#', '#hmdrds#',
    '#mdrrrds#', '#mdrdrds#', '#mdrrrds#', '#hmdrds#', '#hmdrds#', '#hmddds#', '#mhmmds#',
  ]);
  p.stamp(x - 6, -2, stone, ['.###########', '#hhhhhmmmmss#', '#mmsmmsssssd#', '#sssssdddddd#', '.###########']);
}

function altar(p, frame) {
  plinth(p, 2, 21, stone.h);
  for (const side of [-1, 1]) monolith(p, side, -24, stone.p);
  p.stamp(-14, -12, stone, [
    '..#########################',
    '.#aaaaahhhhhhhhhhhhhhhhmmms#',
    '#ahhhhmmmmmmmmmmmmmmmmmmssss#',
    '#hhmsssssssssssssssssssssddd#',
    '.#msmmmmdmmmdmmmdmmmmdmmsdd#',
    '..#sssssdsssdddddssssdssd#',
    '...#####################',
    '....#ahhmdsssrssssdmmss#',
    '....#hmmmdssrrrsssdmmsd#',
    '....#hmsmdsrrprrssdmssd#',
    '....#hmsmdsrppprssdmssd#',
    '....#hmmmdssrprsssdmmsd#',
    '....#hmsmdsssrssssdmmss#',
    '...#hhmmmddddddddddmmsds#',
    '..#ahhhhmmmmmmmmmmmmssssd#',
    '..#mmmmmsssssssssssssdddd#',
    '...######################',
  ]);
  p.oval(0, -11, 9, 2, '#4b1631');
  p.oval(0, -11, 7, 1, stone.r);
  p.box(-5, -12, 4, 1, stone.p);
  for (const side of [-1, 1]) {
    for (let i = 0; i < 3; i++) {
      const x = (11 + i * 3) * side;
      const y = (i % 2 ? 3 : 6);
      p.box(x - 1, y - 1, 4, 6, ink);
      p.box(x, y, 2, 4, stone.a);
      p.box(x, y - 2, 1, 2, gold);
      p.dot(x + frame % 2, y - 3, light);
    }
  }
  const bob = [0, 1, 2, 1, 0, -1, -2, -1][frame];
  p.stamp(-4, -26 + bob, stone, [
    '....r', '...rrr', '...rpr', '..rpwpr', '..rpwpr', '.rpwwwpr', '.rpwwwpr', '.rrpprrr', '..rrrrr', '...rrr',
  ]);
}

function shrine(p, frame) {
  const crystal = { ...stone, v: '#7731c7', u: '#b455ff', l: '#e898ff', f: '#fff2ff' };
  plinth(p, 3, 20, crystal.v);
  plinth(p, -2, 13, crystal.u);
  for (const side of [-1, 1]) monolith(p, side, -15, crystal.u);
  p.oval(0, -4, 11, 5, crystal.v);
  p.oval(0, -5, 8, 3, crystal.u);
  p.oval(0, -5, 5, 1, crystal.l);
  const y = -40 + [0, 1, 2, 1, 0, -1, -2, -1][frame];
  for (let i = 0; i < 32; i++) {
    const half = Math.min(7, Math.floor(i * 0.8), Math.floor((31 - i) * 0.7));
    p.box(-half - 1, y + i, 2 * half + 3, 2, ink);
    p.box(-half, y + i, 2 * half + 1, 1, crystal.v);
    p.box(-half, y + i, half, 1, crystal.u);
    p.dot(-half, y + i, crystal.l);
    p.dot(-1, y + i, crystal.f);
  }
  p.stamp(-6, y + 9, crystal, [
    '.....#g#', '....#glg#', '...#glflg#', '..#glffflg#', '.#glfflfflg#',
    '#glfflulfflg#', '.#glfflfflg#', '..#glffflg#', '...#glflg#', '....#glg#', '.....#g#',
  ]);
  for (const side of [-1, 1]) {
    const height = -18 - ((frame + 2 * side + 8) % 8);
    p.line(side * 14, -14, side * 11, height, crystal.u);
    p.line(side * 11, height, side * 7, height - 1, crystal.l);
  }
}

function grove(p, frame) {
  const bark = { ...stone, m: '#975b3a', s: '#713f37', h: '#d69458', d: '#492739' };
  p.oval(0, 4, 19, 9, '#1c423e');
  p.oval(0, 1, 18, 8, '#307865');
  for (const side of [-1, 1]) {
    for (let i = 0; i < 7; i++) {
      const color = [ink, bark.h, bark.m, bark.m, bark.s, bark.d, ink][i];
      p.line(side * 2, i - 16, side * 13, i - 21, color);
      p.line(side * 2, i - 3, side * 16, i + 2, color);
    }
    p.oval(side * 15, 6, 3, 2, ink);
    p.oval(side * 15, 5, 2, 1, stone.m);
    p.dot(side * 15, 5, gold);
  }
  p.stamp(-9, -23, bark, [
    '...#hmss#..#hmsd#', '...#hmss#.#hmmsd#', '...#hhms##hmmsd#', '...#hmmshhmmsd#', '....#hmhhmmsd#',
    '....#mhahmsd#', '....#hahamms#', '...#hhammmsd#', '...#hhammsd#', '....#hhamms#',
    '....#hhamms#', '....#hhmmsd#', '....#hmmsdd#', '....#hmmssd#', '....#ammmsdd#',
    '....#hmhmmssd#', '....#hmmhmmsd#', '....#mmhmmssd#', '....#hmmsmmsd#', '...#hamshmmsdd#',
    '...#hmmshhmmsd#', '..#hmmmsmhmmssd#', '.#hmmmsmhhmmmsd#', '#hhmmmsmhmmmsmsdd#', '#mmsssmhhmmsssmsd#',
    '.#sssmhmmmsssssdd#', '...##hmhmsddd##', '....#hmmsdd#', '...#hmmsdd#', '..#hmmsd#', '..######',
  ]);
  const leaves = ['#153c48', '#145558', '#15816b', '#28a876', '#6ee394', '#d2fb94'];
  for (const [x, y, radius] of [
    [-13, -20, 9], [14, -22, 9], [2, -27, 11], [10, -33, 8], [-11, -30, 8],
    [6, -25, 8], [-4, -37, 10], [-7, -27, 8], [2, -33, 9],
  ]) {
    for (let i = 0; i < 5; i++) {
      p.oval(x - Math.floor(i / 2), y - i, radius - i, radius - 3 - Math.floor(i / 2), leaves[i]);
    }
    for (let i = 0; i < radius; i++) {
      const dx = (i * 13) % (2 * radius - 4) + 1 - radius;
      const dy = (i * 7) % (radius - 2) - radius + 1;
      p.box(x + dx, y + dy, 3, 2, i % 2 ? leaves[3] : leaves[5]);
      p.dot(x + dx + 2, y + dy + 2, leaves[4]);
    }
  }
  for (const [x, y] of [[-16, -16], [15, -19], [6, -26], [-6, -29], [1, -40]]) {
    const glow = (frame + x + 16) % 8 < 4;
    p.oval(x, y, 2, 2, '#7b582c');
    p.oval(x, y, 1, 1, glow ? light : gold);
    p.dot(x, y - 2, '#fffdd6');
  }
  p.stamp(-4, -13, { ...bark, t: '#30ffac' }, [
    '...#g#', '..#gtg#', '.#gtwtg#', '#gtwwwtg#', '.#gtwtg#', '..#gtg#', '...#g#',
  ]);
}

export function ritualFrame(p, kind, frame, level) {
  if (kind === 'fire') hearth(p, frame, level);
  if (kind === 'altar') altar(p, frame);
  if (kind === 'shrine') shrine(p, frame);
  if (kind === 'grove') grove(p, frame);
}
