import { gold, ink, light } from './pixels.js';

const stone = {
  '#': ink, d: '#211d21', s: '#3e3939', m: '#625c56', h: '#928975', a: '#c1ab84',
  r: '#8a171a', p: '#f45538', b: '#7b4126', g: gold, w: light, o: '#d76629',
};

function flame(p, x, y, radius, height, frame) {
  const fire = ['#bd3015', '#ee5515', '#ff931b', '#ffd156', '#ffed90', '#fff9d1'];
  for (let i = 0; i < height; i++) {
    const t = i / height;
    const sway = Math.round(Math.sin(frame * Math.PI / 4 - t * 7) * (1 + t * 2) + t * t * 3);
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
  for (let x = -radius + 2; x < radius; x += 5) {
    const edge = y + Math.round(8 * Math.sqrt(1 - (x / radius) ** 2));
    p.line(x, edge + 1, x + Math.sign(x), edge + 3, stone.d);
    p.dot(x + 1, edge + 1, stone.h);
  }
}

function hearth(p, frame, level) {
  const width = 8 + level * 2;
  const bed = 5 - level * 3;
  const trim = level === 3 ? stone.b : stone.h;
  if (level > 1) {
    plinth(p, 3, 19, trim);
    if (level === 3) plinth(p, -1, 16, stone.b);
    for (const side of [-1, 1]) {
      const x = side * 17;
      const top = level === 3 ? -31 : -18;
      p.box(x - 2, top, 5, 1 - top, ink);
      p.box(x - 1, top, 3, -top, stone.b);
      p.box(x - 1, top, 1, -top, stone.h);
      p.stamp(x - 4, top - 4, stone, [
        '#...#...#', '#m..h..m#', '#hmmmmmms', '#dssmssd#', '.#bbobb#', '.#dmsdd#', '..#hms#', '...#s#',
      ]);
      if (level === 3) {
        p.stamp(x - 4, top + 8, stone, [
          '#########', '#ahmmhms#', '#brrdrdb#', '#rrrgrrr#', '#rragarr#', '#rrgwgr#',
          '#rragarr#', '#rrrgrrr#', '#rrrgrrb#', '#rrrdrdb#', '#rrd#drd#', '#rd#.#rd#', '#d#...#d#', '......#d',
        ]);
      }
      flame(p, x, top - 3, 3, 7 + frame % 2, frame + side);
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
      p.stamp(x - 4, y - 3, stone, [
        '..#####', '.#hmmmms#', '#hmmsmms#', '#mssmssd#', '.#ssdsdd#', '.#sdddd#', '..#####',
      ]);
      p.box(x - 2, y - 2, 2 + i % 3, 1, side > 0 ? stone.o : trim);
      p.dot(x - 1, y - 1, i % 2 ? stone.a : stone.h);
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
      '.#########', '#hsssgsssm#', '#smdgogdms#', '.#sgowogs#', '.#sdgogdm#', '..#mdgdm#', '...#sms#', '....###',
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
  p.stamp(x - 4, top - 7, { ...stone, r: color }, [
    '....#', '...#a#', '...#h#', '..#hm#', '..#hms#', '.#hmmms#', '.#hmsss#', '#mhsssms#',
    '#hmdddms#', '#mdrrrds#', '#mdrdrds#', '#mdrrrds#', '#hmdrdds#', '#hmdrdsd#', '#hmdddss#', '#mhmmdss#',
  ]);
  for (let i = 9; i < -top; i += 6) {
    p.line(x - 3, top + i, x, top + i + 2, stone.s);
    p.line(x, top + i + 2, x - 1, top + i + 3, stone.d);
    p.dot(x + 2, top + i + 3, stone.m);
  }
  p.stamp(x - 6, -2, stone, ['.###########', '#hhhhhmmmmss#', '#mmsmmsssssd#', '#sssssdddddd#', '.###########']);
}

function altar(p, frame) {
  plinth(p, 2, 21, stone.h);
  for (const side of [-1, 1]) {
    monolith(p, side, -27, stone.p);
    for (let i = 0; i < 13; i++) {
      const drop = Math.round(7 * Math.sin(i * Math.PI / 24));
      p.box((11 - i) * side, -24 + drop, 1, 2, ink);
      if (i % 2 === 0) p.dot((11 - i) * side, -24 + drop, stone.h);
    }
  }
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
  p.oval(0, -11, 9, 2, '#470c11');
  p.oval(0, -11, 7, 1, stone.r);
  p.box(-5, -12, 4, 1, stone.p);
  p.box(6, -11, 2, 6, stone.r);
  p.box(7, -7, 1, 4, '#470c11');
  p.stamp(-5, -5, stone, [
    '..#######', '.#ahhhhmm#', '#hhahhmmms#', '#haahhmmss#', '#m###h###m#',
    '.#rprmrpr#', '.#h#hdm#m#', '..#hm#mm#', '..#msmsm#', '...#####',
  ]);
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
  p.stamp(-4, -29 + bob, stone, [
    '....p', '....p', '..r.pr', '...rpr', '..rpwpr.r', '..rpwprr', '.rpwwwpr', 'rrpwprpr', '.rrpprrr', '..rrrrr', '...rrr',
  ]);
}

function shrine(p, frame) {
  const crystal = { ...stone, v: '#261b35', u: '#50345c', l: '#ba7be0', f: '#f4d0ff' };
  plinth(p, 3, 20, crystal.v);
  plinth(p, -2, 13, crystal.u);
  for (const side of [-1, 1]) monolith(p, side, -15, crystal.l);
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
    p.dot(-1, y + i, i % 5 === 0 ? crystal.f : crystal.l);
    if (half >= 4 && i % 4 === 1) p.line(-half + 1, y + i, -3, y + i + 1, stone.d);
  }
  p.stamp(-6, y + 9, crystal, [
    '.....#l#', '....#lll#', '...#llull#', '..#luufuvl#', '.#luvlfvuvl#',
    '#lfuulfllufl#', '.#luvlfuuvl#', '..#luufuvl#', '...#llull#', '....#lll#', '.....#l#',
  ]);
  for (const side of [-1, 1]) {
    const height = -18 - ((frame + 2 * side + 8) % 8);
    p.line(side * 14, -14, side * 11, height, crystal.u);
    p.line(side * 11, height, side * 7, height - 1, crystal.l);
  }
}

function grove(p, frame) {
  const bark = { ...stone, m: '#624534', s: '#412d25', h: '#966e4e', d: '#271d1d' };
  p.oval(0, 4, 19, 9, '#142526');
  p.oval(0, 1, 18, 8, '#2b4642');
  p.box(-8, 7, 12, 1, '#568167');
  p.box(2, 8, 8, 1, '#4b6c57');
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
  const leaves = ['#162628', '#1d3b35', '#385443', '#4b7452', '#699764', '#96b77b'];
  for (const [x, y, bend, reach, width] of [
    [-17, -37, -13, -19, 9], [18, -35, 12, -19, 7], [9, -40, 4, -28, 9],
    [-6, -46, -8, -30, 11], [-23, -27, -13, -22, 6], [15, -28, 12, -21, 8],
  ]) {
    for (let i = -2; i <= 2; i++) {
      const shade = [ink, bark.h, bark.m, bark.s, ink][i + 2];
      p.line(0, -19 + i, bend, reach + i, shade);
      p.line(bend + i, reach, x + Math.sign(i), y, shade);
    }
    // Drooping willow sprays leave the twisting limbs and lanterns visible.
    for (let j = -width; j <= width; j++) {
      const tuft = Math.abs(x + Math.floor(j / 3) * 7) % 5;
      const top = y + Math.floor(j * j / (2 * width)) - tuft;
      const length = 5 + Math.abs(j * j + x * 7 + 3 * j) % 9;
      const shade = j < 1 ? 3 : 2;
      p.box(x + j, top, 1, length, leaves[0]);
      p.box(x + j, top - 1, 1, length - 2, leaves[1 + tuft % 2]);
      p.box(x + j, top - 2, 1, 2 + length % 4, leaves[shade]);
      p.box(x + j, top - 3, 2, 1, leaves[shade + length % 3]);
      if (j % 2) p.dot(x + j + 1, top + length - 4, leaves[shade]);
    }
  }
  for (const [x, y] of [[-15, -10], [12, -13], [1, -29], [-10, -24]]) {
    const glow = (frame + x + 16) % 8 < 4;
    p.box(x, y - 10, 1, 8, ink);
    p.stamp(x - 2, y - 3, { ...bark, t: glow ? light : gold }, [
      '..#', '.#h#', '#gog#', '#gtg#', '#otg#', '.#b#', '..#',
    ]);
  }
  p.stamp(-4, -13, { ...bark, t: '#92deb3' }, [
    '.t..t..t', '..t.t.t', '...twt', '....t', '..t.t.t', '...ttt', '....t', '....t',
  ]);
}

export function ritualFrame(p, kind, frame, level) {
  if (kind === 'fire') hearth(p, frame, level);
  if (kind === 'altar') altar(p, frame);
  if (kind === 'shrine') shrine(p, frame);
  if (kind === 'grove') grove(p, frame);
}
