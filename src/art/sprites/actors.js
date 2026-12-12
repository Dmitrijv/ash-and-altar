import { gold, ink, light } from './pixels.js';

const common = {
  '#': ink, w: light, g: gold, s: '#bd6b34', i: '#e8ffff', j: '#9abace', z: '#4d617c',
  m: '#713e31', o: '#c78546', f: '#ffcb8b', p: '#dc855d', n: '#8f4642',
};

const warden = {
  ...common, a: '#94ffe0', b: '#29c5ae', c: '#137b80', d: '#20435a',
  R: '#fff2c6', H: '#c6a37b', f: '#dd9059', p: '#b76444', n: '#72333b',
};
const ember = {
  ...common, a: '#ffab46', b: '#ed4f29', c: '#a72736', d: '#581f3c',
  R: '#ff792d', H: '#a33132',
};

// Skin, hair and tunic, from light to shade.
const outfits = [
  { f: '#ffd69e', p: '#ed9466', n: '#a7513e', R: '#dc7941', H: '#843637', b: '#ffc15e', c: '#b15b3c', d: '#6f3640' },
  { f: '#bc6e49', p: '#8d4737', n: '#632f37', R: '#70404a', H: '#352039', b: '#9ed3e0', c: '#4673a0', d: '#2a4268' },
  { f: '#e39a66', p: '#be644c', n: '#7d3942', R: '#fff0bd', H: '#bd9662', b: '#c2da6d', c: '#5e914a', d: '#38554a' },
  { f: '#ffc28d', p: '#dd7b60', n: '#8f4642', R: '#fcb943', H: '#b86126', b: '#ef8876', c: '#b04855', d: '#6c2c41' },
];

function boots(p, step, hero) {
  for (const side of [-1, 1]) {
    const x = side * (hero ? 3 : 2) + step * side - 2;
    const y = step * side < 0 ? -5 : -4;
    p.stamp(x, y, common, ['#mm#', '#om#', '#zmm#', '#####']);
  }
}

function hero(p, kind, frame, bob, step) {
  const isWarden = kind === 'warden';
  const colors = isWarden ? warden : ember;
  const windup = frame === 6;
  const strike = frame === 7;
  const x = strike ? 2 : windup ? -1 : 0;

  p.stamp(x - 11 - step, bob - 12, colors, [
    '........#######',
    '......##bbbcdd#',
    '.....#aabbccdd#',
    '....#aabbcccdd#',
    '...#aabbbccddd#',
    '.##bbbcbcccddd#',
    '#gcccdbcccddddd#',
    '.#ggddcccdddddg#',
    '..##ggdddddggg#',
    '....##ggggg###',
    '......#####',
  ]);
  boots(p, step, true);
  p.stamp(x - 6, bob - 12, colors, [
    '..#########',
    '.#ggbbbbbbg#',
    '#gabbcwgbcgg#',
    '#gbcddsgdccd#',
    '#cd#dcbbcc#p#',
    '.#p#msgsm##n#',
    '.###dbgcdd##',
    '...#bcgbcd#',
    '..#gsggssdg#',
    '..##########',
  ]);
  p.stamp(x - 7, bob - 21, colors, [
    '....########',
    '..##aaabbbcc##',
    '.#abbbaabbbcc#',
    '#abbccccbbbbb##',
    '#bbccssggggggg#',
    '#bccgRRHRRRHRH#',
    '#bcgsRHpppfppH#',
    '#ccs#Hpf#fff#H#',
    '#cds#Hff#ffp#H#',
    '.#ds#Rpfffpff#',
    '..#cgHnppppn#',
    '...##gs####g#',
    '.....##gggg#',
  ]);

  if (isWarden) {
    p.stamp(x - 6, bob - 24, colors, [
      '..#..........#',
      '#.w#........#g#',
      '#gg#.#...#.#gg#',
      '.#gwgg#.#gwgsg#',
      '..#wgs##gggs##',
      '...#gggwags#',
      '....#ssgags#',
      '......#sgs#',
    ]);
    if (strike) {
      p.stamp(x + 3, -9, colors, [
        '...#......####',
        '..#g######iii#',
        '##wgiiiiiiij#',
        '#pggjjjjjjz#',
        '##sg#######',
        '..#g#',
        '...#',
      ]);
    } else {
      p.stamp(x + 4, bob - (windup ? 21 : 16), colors, [
        '......##',
        '.....#ij#',
        '.....#ij#',
        '....#ij#',
        '....#ij#',
        '...#ij#',
        '.#.#ij#',
        '#g#ij#',
        '.#ggg##',
        '..#ggwg#',
        '.#p##s#',
        '.##',
      ]);
    }
  } else {
    p.stamp(x - 3, bob - 25, colors, [
      '.....#',
      '..#.#b#',
      '.#b#ba#',
      '.#abagb#',
      '.#bgggb#',
      '..#gwg#',
      '..#gwg#',
      '...#g#',
    ]);
    const tip = x + (strike ? 16 : 11);
    const top = bob - (strike ? 8 : windup ? 23 : 17);
    for (let i = -1; i <= 1; i++) p.line(x + 5 + i, bob - 2, tip + i, top, i ? ink : gold);
    p.stamp(tip - 3, top - 4, colors, [
      '...b',
      '..bab',
      '..gwg',
      '.agwga',
      '#sgwgs#',
      '.#ggg#',
      '..#g#',
    ]);
    p.stamp(x + 4, bob - 8, colors, ['.###', '#gpp#', '.#n#', '..#']);
  }
}

function villager(p, kind, frame, bob, step, variant) {
  const colors = { ...common, ...outfits[variant] };
  const x = frame === 7 ? 1 : 0;
  const guard = kind === 'guard';
  const archer = kind === 'archer';
  if (guard) Object.assign(colors, { b: colors.j, c: colors.z, d: '#35384e' });
  if (archer) Object.assign(colors, { b: '#9bb74b', c: '#537745', d: '#254441' });

  if (kind === 'visitor') {
    p.stamp(-8, bob - 12, colors, [
      '.#####', '#wgggo#', '#ossss#', '.####m#', '#omoo#', '#oomm#', '#gomm#', '#mmmm#', '.####',
    ]);
    p.box(6, bob - 14, 2, 14, ink);
    p.box(6, bob - 13, 1, 12, colors.o);
  }

  boots(p, step, false);
  p.stamp(x - 5, bob - 9, colors, [
    '.########',
    '#wbcbbbcb#',
    '#bbcbbccdp#',
    '#ccdcgmm#n#',
    '#fp#mdgd##',
    '.###bccd#',
    '...#####',
  ]);
  p.stamp(x - 5, bob - 16, colors, [
    '...#######',
    '..#RRRRRRH#',
    '.#RRRHHHRR#',
    '.#HRHfppHH#',
    '.#HHff#ff#',
    '.#Hpff#ff##',
    '..#Hpfpfpp#',
    '...#npppp#',
    '....#####',
  ]);
  if (guard) {
    p.stamp(x - 6, bob - 20, { ...colors, r: '#ef5533', t: '#942742' }, [
      '.#####',
      '#rrrtr##',
      '#t###trt#',
      '#...##gg##',
      '...#iijjjz#',
      '..#ijjjjjzz#',
      '.#ijzjjjjgzz#',
      '.#jzzjiiiijj#',
      '.#zzjz#######',
      '..#zz#...#j#',
      '..#z#....#z#',
      '...#......#',
    ]);
    p.stamp(x - 8, bob - 10, { ...colors, r: '#b43639' }, [
      '.######', '#iggggg#', '#grrwrg#', '#grwwrg#', '#grgwrg#', '.#grrg#', '..#gg#', '...##',
    ]);
    if (frame === 7) {
      p.stamp(x + 3, -8, colors, ['..#..#####', '.#g##iiij#', '#mgiijjz#', '.#g#####', '..#']);
    } else {
      p.stamp(x + 4, bob - (frame === 6 ? 16 : 13), colors, [
        '....#', '...#i#', '...#i#', '..#j#', '..#j#', '.#ggg#', '.#m#', '.##',
      ]);
    }
  } else if (archer) {
    p.stamp(x - 7, bob - 17, colors, [
      '....#######', '..##bbbbbcc#', '.#bbccbbbbb##', '#bbcccsogggg#',
      '#bcccs######', '.#ccd#', '.#cdd#', '..#dg#', '...#sg##', '....##gg###',
    ]);
    const hand = x + (frame === 6 ? 1 : 5);
    p.line(x + 5, bob - 13, hand, bob - 7, light);
    p.line(x + 5, bob - 1, hand, bob - 7, light);
    p.stamp(x + 5, bob - 13, colors, [
      '#', 'og#', '.#g#', '..#o#', '...#o#', '...#o#', '...#m#', '...#o#', '...#o#', '..#o#', '.#g#', 'og#', '#',
    ]);
    if (frame === 6) p.line(hand, -7, x + 12, -7, light);
  } else if (kind === 'visitor') {
    p.stamp(x - 7, bob - 19, colors, [
      '.....######', '....#wggggo#', '...#gggggoo#', '..#ooooommmm#', '.#ggggggooogg##', '#oooooommmm##', '.########',
    ]);
  } else if (variant === 2) {
    p.stamp(x - 6, bob - 17, colors, ['.###..###', '#RRR##RRH#', '#RHH#RRRR#', '.##H#']);
  } else if (variant === 3) {
    p.stamp(x - 6, bob - 13, colors, ['.##', '#RH#', '.#H#', '#RH#', '.#H#', '.#g#', '.#H#']);
  }
}

const shadow = {
  '#': '#170f26', a: '#c288c4', b: '#6c4a86', c: '#392c55', d: '#21182e',
  r: '#ff3756', p: '#ba2047', g: '#ffb34b', w: light, t: '#edc699', n: '#966867',
};

function wolf(p, frame, bob, step) {
  const x = frame === 7 ? 3 : 0;
  p.stamp(-14, bob - 10 + step, shadow, [
    '###', '#ra##', '.#bba##', '..#cbca#', '...#dcb#', '....#dd#',
  ]);
  for (const side of [-1, 1]) {
    p.stamp(side * 5 + step * side - 2, -6, shadow, ['#ccc#', '#dd#', '.#d#', '.#d#', '.#dd#', '.####']);
  }
  p.stamp(-9, bob - 13, shadow, [
    '..........##..#',
    '.....##..#rg##b#',
    '...##ar##rrbbaa#',
    '..#aabprapcbcbc#',
    '.#bccccpcbccdcc#',
    '#bccdcccccdddddd#',
    '#cdcdccccddddddd#',
    '#dddcdddddddddd#',
    '.#dd########dd#',
    '..##........##',
  ]);
  p.stamp(x + 1, bob - 15, shadow, [
    '#.......#',
    '#a#...##a#',
    '#cb###aab#',
    '.#caabbcp#',
    '.#bbccccd#',
    '#bcd##cd##',
    '#cdcrwrcg#',
    '.#ddrpcrp##',
    '..#dcdccb###',
    '..#ddddd###',
    '...#d#wtp#',
    '....##dd#',
  ]);
}

function wraith(p, frame, bob, step) {
  const colors = { ...shadow, w: '#f3fff6', l: '#a9fff5', a: '#62e3ee', b: '#508ec7', c: '#444d89' };
  const x = frame === 7 ? 3 : 0;
  p.stamp(-10 - step, bob - 12, colors, [
    '......#babaaabb#',
    '.....#babcccccbb#',
    '...##abcbccccccb#',
    '..#labdcbdcdccca#',
    '##labddcbdcbdcca#',
    'laabddcbdccbdba#',
    '..labdcabdbcb#al',
    '.#aabbdccbca#..a',
    'al..#bcccba#',
    '.....babla#',
    '....alb.a',
    '...l...a',
  ]);
  p.stamp(x - 6, bob - 23, colors, [
    '.......####',
    '.....##lwla#',
    '...##lllaaba#',
    '..#aabaaccbb#',
    '.#aabbc####cb#',
    '#abbcc######b#',
    '#bcbbc#######b#',
    '#bccc##lw##lw#',
    '#bcdc###a###a#',
    '.#cdc########',
    '.#bcdba####b#',
    '..#aabbbabbb#',
    '...##bbblb#',
    '.....##lw#',
  ]);
}

function brute(p, frame, bob, step) {
  for (const side of [-1, 1]) {
    p.stamp(side * 8 + step * side * 2 - 5, -12, shadow, [
      '.#cbbccc#', '#cccccdd#', '#cccdcdd#', '#cccddd#', '.#ccddd#', '.#dcddd#',
      '..#cddd#', '..#ccdd#', '.#bccddd#', '.#ccbbbbc#', '.#dtntntn#', '..#######',
    ]);
  }
  p.stamp(-15, bob - 30, shadow, [
    '.............#......##',
    '.......#.....#r#...#gr#....#',
    '.......#r#..#grr#.#grr#..#rp#',
    '..#....#rr##grpr##grpp###rpp#',
    '..#r#..#grppprrpppppbbabbbba#',
    '..#rr##prpbbbbbbbaaabccbbcccb#',
    '..#prpppbbababbbabccbcccbbccb#',
    '...#ppbabbcccbbcbbcddddccbcdc#',
    '...#bbbbcccccccbbcdddcccdccdd#',
    '.##acbcccbcccccccdcdddcdddddd#',
    '#babbccdddcccccddddccddddddd#',
    '#bbcbbccdddcccccccdddddddddd#',
    '#cbccccccddddcdcccddddddddd#',
    '#cccccdddccddcdccddddddddddd#',
    '.#ccccdddccddddddddddddddddd#',
    '.#ccdddddccdddddddddddddddd#',
    '.#ccd#dddccdddcdddddddddddd#',
    '.#dd##dddcddddcddddddddddddd#',
    '..##.#dddddddcddddddddddddd#',
    '.....##ddddd##ddddddd#ddd##',
    '.......#####..#######.###',
  ]);
  p.stamp(frame === 7 ? 1 : -2, bob - 27, shadow, [
    '#...................#',
    '#w#................#t#',
    '#wt#..............#wt#',
    '.#wt#.###########.#tt#',
    '.#wtn#bbabbbabbbb#ttn#',
    '..#ttncbbcccbcbcbttn#',
    '...##ncccbccbcccdn##',
    '..#bccppcccdcddppdcc#',
    '.#cccc##ppcddpp###cc#',
    '.#ccd#rrgr####rgr#cd#',
    '.#ccdd###dcccd###dd#',
    '.#cdddcccbabbbccddd#',
    '..#d#tdcddd#dddc#t#',
    '..#d#wtdd##d##d#wt#',
    '...##wtnddddddnttn#',
    '....##tntptptpttn#',
    '......#nppprprpn#',
    '.......##dddd##',
    '.........####',
  ]);
}

const cargo = {
  wood: ['..######', '.#ooooom#', '#gowmmmom#', '#osgommm#', '.#sommm#', '######om#', '#gooooms#', '#sogmms#', '.######'],
  stone: ['...####', '..#iiij#', '.#ijjjzz#', '#ijjzzjz#', '#jzjjzzz#', '#zzzzzzz#', '.#######'],
  food: ['....#b#', '..###a###', '.#rprgrr#', '#orgrprrg#', '#wgggggoo#', '.#omomom#', '.#mommom#', '..######'],
  relic: ['...##', '..#gw#', '.#gwlg#', '#gllabg#', '#galbbg#', '.#gbbg#', '..#gg#', '...##'],
};

export function actorFrame(p, kind, frame, variant = 0) {
  const bob = [0, 1, -1, 0, -1, 0, -1, 1][frame];
  const step = [0, 0, 1, 0, -1, 0, 0, 1][frame];
  if (kind in cargo) {
    const colors = { ...common, b: '#7745bb', a: '#cf6dff', l: '#f8c5ff', r: '#d34a35' };
    p.stamp(2, bob - 13, colors, cargo[kind]);
  } else if (kind === 'warden' || kind === 'ember') hero(p, kind, frame, bob, step);
  else if (kind === 'wolf') wolf(p, frame, bob, step);
  else if (kind === 'brute') brute(p, frame, bob, step);
  else if (kind === 'wraith') wraith(p, frame, bob, step);
  else villager(p, kind, frame, bob, step, variant);
}
