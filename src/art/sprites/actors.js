import { gold, ink, light } from './pixels.js';

// Iron, worn leather, skin and cloth share the same light direction.
const common = {
  '#': ink, w: light, g: gold, s: '#995835', i: '#e5ece5', j: '#a3b2b1', z: '#5a6870', k: '#31363f',
  m: '#452d27', o: '#866046', f: '#e6b287', p: '#b57250', n: '#754236',
};
const warden = {
  ...common, a: '#b5cda4', b: '#628b70', c: '#365949', d: '#1f3430',
  R: '#928e86', H: '#2b2424', f: '#ce916a', p: '#935337', n: '#61352a',
};
const ember = {
  ...common, a: '#f08452', b: '#b4422f', c: '#812229', d: '#461a23',
  R: '#de7532', H: '#8f3824', e: '#ff5922',
};

const outfits = [
  { R: '#b06d43', H: '#562f23', b: '#cb9e65', c: '#866039', d: '#543624' },
  { f: '#d79168', p: '#a65b3e', n: '#4a2824', R: '#685445', H: '#261b18', b: '#90a6b0', c: '#526875', d: '#303947' },
  { f: '#dc9967', p: '#ab6749', n: '#703e31', R: '#d2c4a4', H: '#74695c', b: '#a5aa75', c: '#687044', d: '#3b452f' },
  { R: '#dbb274', H: '#845633', b: '#bc6d53', c: '#833935', d: '#4d2426' },
];

function boots(p, frame, hero) {
  const stride = [0, 0, 4, 0, -4, 0, 0, 4][frame] || (hero ? 3 : 2);
  const passing = frame === 3 || frame === 5;
  for (const side of [1, -1]) {
    const lifted = (frame === 3 && side < 0) || (frame === 5 && side > 0);
    const foot = passing ? (lifted ? -3 : 0) : side * stride;
    const y = lifted ? -6 : -4;
    const knee = side * (hero ? 2 : 1);
    for (let i = -2; i <= 1; i++) {
      p.line(knee + i, hero ? -10 : -7, foot + i, y + 1, [ink, common.z, common.k, ink][i + 2]);
    }
    const boot = side < 0 ? ['#om#', '#mm#', '#moo#', '#####'] : ['#mm#', '#km#', '#kmm#', '#####'];
    p.stamp(foot - 2, y, common, boot);
  }
}

function mantle(p, x, y, colors) {
  p.stamp(x - 13, y - 21, colors, [
    '..........####',
    '........##aabc#',
    '.......#abbcd#',
    '......#aacdcd#',
    '.....#acbccdd#',
    '.....#bcbbcd#',
    '....#bcbbcdd#',
    '....#ccbccdd#',
    '...#bcbccdd#',
    '..#acbccddd#',
    '..#ccbccdcd#',
    '.#bcbccdcd#',
    '#bcccdcddc#',
    '.#ccdcddcd#',
    '.#cdccdcdd#',
    '#ddccdcd#d#',
    '#sddcd#d.#',
    '..#sdd##',
    '...#s#',
    '....#',
  ]);
}

function blade(p, x, y, frame) {
  if (frame === 7) {
    p.stamp(x + 4, y - 15, warden, [
      '....#',
      '....g............##',
      '.###s##########ji#',
      '#zmswjiiiiiiiijz#',
      '.###gjzzzzzzzk##',
      '....s#########',
      '....g',
      '....#',
    ]);
  } else {
    p.stamp(x + 5, y - (frame === 6 ? 28 : 23), warden, [
      '........#',
      '.......#i#',
      '.......ij#',
      '......#iz#',
      '......ij#',
      '.....#iz#',
      '.....ij#',
      '....#iz#',
      '....ij#',
      '...#iz#',
      '.g.jz#',
      '.#gjz#',
      '..#wsgo',
      '..zm##g#',
      '.#m#',
      '.#g#',
      '..#',
    ]);
  }
}

function firebrand(p, x, y, frame) {
  const tip = x + (frame === 7 ? 17 : 10);
  const top = y - (frame === 7 ? 13 : frame === 6 ? 23 : 20);
  for (let i = -1; i <= 1; i++) {
    p.line(x + 5 + i, y - 2, tip + i, top, i ? ink : ember.o);
  }
  p.stamp(tip - 4, top - 5, ember, [
    '.....e', '...ee', '.#.ege.#', '.s.egweo', '.#egwge#', '.#sgwes#', '..#sog#', '...#g#', '...#s#',
  ]);
}

function hero(p, kind, frame, y, step) {
  const knight = kind === 'warden';
  const colors = knight ? warden : ember;
  const x = frame === 7 ? 2 : frame === 6 ? -1 : 0;
  mantle(p, x - Math.abs(step), y, colors);
  boots(p, frame, true);
  p.stamp(x - 6, y - 20, colors, [
    '....######',
    '..#aabcddzj#',
    '.#acbcgwgszj#',
    '#aiijz#sgzkk#',
    '#jzzk#jjizmo#',
    '#kzkd#zjjz#k#',
    '.#k#mogzzz#o#',
    '.#oz#moogg#jz#',
    '.#zs#smmms#zk#',
    '.#kz#jjzkk###',
    '..#om#jzzzc#',
    '..#m#czkzkd#',
    '..##bcddcbd#',
    '..#cbcd#dcd#',
    '.#gscd#.#ds#',
    '..####...##',
  ]);
  if (knight) {
    p.stamp(x - 5, y - 27, colors, [
      '....#####',
      '..##abbcb##',
      '.#abccccag#',
      '.#bccdsgsgs#',
      '#abcd##R####',
      '#bcd#Hnp#f#',
      '#bc#RHnpnpf#',
      '#cds#HRHnn#',
      '#ddgs#HHRH#',
      '.#ccdg#HH#',
      '...#bs#R#',
    ]);
    blade(p, x, y, frame);
  } else {
    p.stamp(x - 6, y - 27, colors, [
      '.....####',
      '...##abcb##',
      '..#abcccabs#',
      '.#abccddsgag#',
      '.#bccdRHn#H#',
      '#bccdRRnp#f#',
      '#bccHRHpfnpf#',
      '#bcdRHHRnff#',
      '.#dHRHnH#p#',
      '..#RH#Rn#',
      '..#HRH',
      '.#RH##',
      '.#HR',
    ]);
    p.stamp(x - 4, y - 16, colors, [
      '...#bgocd#', '...#cbsd#', '...#dcb#', '...#dcb#', '...#goo#', '..#ssgm#',
      '..#bbcdd#', '.#cbcbcdd#', '.#bcbcddc#', '#bcdbcddc#', '#ccdbcd#cd#', '#cdcbcd#dc#',
      'd#dcbc#.#s#', '#dcbcd#..#', '##dsgs#', '.####',
    ]);
    firebrand(p, x, y, frame);
  }
  if (frame === 7) p.stamp(x + 5, y - 14, colors, ['####', 'zjzk', 'kzzk', '####']);
  const hand = frame === 7 ? 8 : frame === 6 ? 6 : 5;
  p.stamp(x + hand, y - (frame === 6 ? 17 : frame === 7 ? 13 : 11), colors,
    ['.###', '#zjj#', '#mzz#', '.#k#']);
}

function villager(p, kind, frame, y, variant) {
  const colors = { ...common, ...outfits[variant] };
  const x = frame === 7 ? 1 : 0;
  const guard = kind === 'guard';
  const archer = kind === 'archer';
  if (guard) Object.assign(colors, { b: colors.j, c: colors.z, d: colors.k, r: '#8b332c', t: '#4e2424' });
  if (archer) Object.assign(colors, { b: '#9e995d', c: '#5d6139', d: '#323c2c' });

  if (kind === 'visitor') {
    p.stamp(-9, y - 16, colors, [
      '.######', '#wgsooo#', '#ossmmm#', '.####m#', '#obmmms#', '#ommoom#',
      '#gssmms#', '#momssm#', '#ommsmm#', '#mmmmm#', '.#####',
    ]);
    p.box(6, y - 18, 3, 18, ink);
    p.box(7, y - 17, 1, 16, colors.o);
    p.dot(7, y - 17, gold);
    p.stamp(4, y - 12, colors, ['.###', 'mfpp#', '#nnp#', '.###']);
  }
  boots(p, frame, false);
  p.stamp(x - 5, y - 15, colors, [
    '...#####',
    '..#wbbcdo#',
    '.#bbcdbos#',
    '#bccdcccd#',
    '#ccd#bcd#p#',
    '.#dm#mosg#',
    '.#co#ogsm#',
    '.#fp#bcbcd#',
    '..##bccdcd#',
    '..#cbdcdd#',
    '..#dd#dd#',
    '...##.##',
  ]);
  p.stamp(x - 3, y - 20, colors, [
    '..#####', '.#RRRHH#', '#RRHHHRH#', '#RHnppp#', '#HHpn#p#', '.#Hnpppf#', '.#mnnpn#', '...#nn#',
  ]);
  if (guard) {
    p.stamp(x - 4, y - 22, colors, [
      '....###', '..##ijz#', '.#ijjjzz#', '.#jzzjzz#', '#jjjiijjj#', '#zzzksk###',
      '.#zk#k#z#', '.#z#jzkz#', '.#k#zkzk#', '..#zkzk#', '....###',
    ]);
    p.stamp(x - 8, y - 14, colors, [
      '..######', '.#ijjjzj#', '#jgrrgrt#', '#zrtrgtz#', '#jrgrggz#', '#zrtgtrz#', '#zrrgtz#',
      '.#zrgtz#', '.#zrgt#', '..#ztz#', '...#z#', '....#',
    ]);
    if (frame === 7) {
      p.stamp(x + 3, y - 11, colors, ['..#..#######', '.#g##iiiiij#', '#mgiijjzz##', '.#g######', '..#']);
    } else {
      p.stamp(x + 4, y - (frame === 6 ? 21 : 18), colors, [
        '.....#', '....#i#', '....ij#', '...#jz#', '...ij#', '..#jz#', '..ij#', '.#jz#', 'ogjs#', '.#msgo', '.#z#', '.##',
      ]);
    }
  } else if (archer) {
    p.stamp(x - 5, y - 21, colors, [
      '....#####', '..##bbcbb#', '.#gbcccccb#', '.#bcdcddss#',
      '#bcdd###', '#ccd#', '#cdd#', '#cd#', '#dbbcd##', '.#ccdbbg#', '..#dddd#',
    ]);
    const hand = x + (frame === 6 ? 1 : 5);
    p.line(x + 5, y - 18, hand, y - 10, colors.j);
    p.line(x + 5, y - 2, hand, y - 10, colors.j);
    p.stamp(x + 5, y - 18, colors, [
      'o#', '.g#', '..o#', '..#g#', '...o#', '...#g#', '....o#', '....s#', '...#m#',
      '....s#', '....o#', '...#g#', '...o#', '..#g#', '..o#', '.g#', 'o#',
    ]);
    p.line(x + 3, y - 10, x + 8, y - 10, colors.p);
    if (frame === 6) p.line(hand, y - 10, x + 12, y - 10, light);
  } else if (kind === 'visitor') {
    p.stamp(x - 5, y - 22, colors, [
      '...####', '..#bboo#', '.#booms#', '.#osmmm#', '#boosgoso#', '#oooommmmo##',
      '#mm##', '#om#', '.#o#R', '..#o#RHHH#', '...##RRH#', '.....#RH#', '......##',
    ]);
  } else if (variant === 2) {
    p.stamp(x - 4, y - 20, colors, ['...#RRRH#', '..#RwwRR#', '.#RHH###', '.#RH#', '#RH#', '#H#', '#H']);
  } else if (variant === 3) {
    p.stamp(x - 4, y - 18, colors, ['.##', '#RH#', '.#H#', '#RH#', '.#H#', '.#g#', '.#H#']);
  } else if (variant === 0) {
    p.stamp(x, y - 15, colors, ['..#.', '#RHHH#', '.#RH#', '..#H#', '...#']);
  }
}

const shadow = {
  '#': '#0d0e13', a: '#b8af98', b: '#817572', c: '#52494b', d: '#312932', e: '#1b181f',
  r: '#ff482e', p: '#9c2325', g: '#ffb34b', w: light, t: '#dcc498', n: '#875042',
};

function wolf(p, frame, y, step) {
  const x = frame === 7 ? 3 : frame === 6 ? -1 : 0;
  p.stamp(-17, y - 11 + step, shadow, [
    '.........###', '.......##bc#', '.....##abcc#', '....#bccdd#', '...#bcddd#', '..#cdded#',
    '.#ceee##', '#ee###', '#e#', '#',
  ]);
  for (const side of [-1, 1]) {
    const foot = side * (6 + step * 2);
    p.stamp(foot - 3, -8, shadow, [
      '.#ccc##', '#ccdd#', '#cde#', '#de#', '.#de#', '..#e#', '..#dbn#', '..#####',
    ]);
    p.stamp(foot - 6, -6, shadow, ['.#d#', '#de#', '#e#', '#e#', '#ed#', '.###']);
  }
  p.stamp(-11, y - 15, shadow, [
    '..............#',
    '..........##.#n##',
    '.......##.#a#nbbc##',
    '.....##nb#nbncccbcb#',
    '...##bcbbcccccbccdc#',
    '..#bcccccddbbccdcdde#',
    '.#bcddbdcdcccdcdcde#',
    '.#ccddcddcddcdddee#',
    '#cddeddddddeedeee##',
    '#deee#eeeee##eeed#',
    '#de##.#####..#ee#',
    '.##..........#e#',
  ]);
  p.stamp(x, y - 16, shadow, [
    '....#.....#',
    '....#b#..#c#',
    '...##cc##c#',
    '..#abdbbbbb#',
    '.#cbcedcabcc#',
    '..#cbdedc###b##',
    '.#bcdde##rgrcccc#',
    '#ccdddebccddccde#',
    '.#cddddebbaat###',
    '#ddee#ee#t#p#t',
    '.#e#..#eepnn#',
    '..#....#eded#',
    '........###',
  ]);
}

function wraith(p, frame, bob, step) {
  const colors = { ...shadow, l: '#b5f4dd', a: '#75b8b2', b: '#477076', c: '#34404f' };
  const x = frame === 7 ? 3 : 0;
  p.stamp(-12 - step, bob - 14, colors, [
    '........#albbecbed#',
    '.......#abbbcdddcdc#',
    '......#aaacbdclbddc#',
    '....#bacbcddebbedd#',
    '...ab#bcacddedbeec#',
    '..a..#abccddebeeec#',
    '.....abcbcdedcecdc#',
    '...abb#bcdedcee#eb#',
    '..a..abddedcecb#.c#',
    '....abc#.dcecb#...a',
    '..lab#..b#dcba#',
    '.a...b...cbla',
    '....a...ab#',
    '......la',
  ]);
  p.stamp(x - 4, bob - 20, colors, [
    '....####',
    '..##laba#',
    '.#abbcbbb#',
    '#abcdd##ba#',
    '#abdeblab#',
    '#bcde#l#l#',
    '#cdde#lcab#',
    '#dded#cba#',
    '#cdeea#l#',
    '.#dddel#',
  ]);
  if (frame === 7) p.stamp(3, bob - 10, colors, ['....ab', '.aabba', 'abbbc#', 'ccc##']);
  p.stamp(x + (frame === 7 ? 5 : 3), bob - 14, colors, [
    '........a', '......al', '....aba.la', '...bcabl', '..bbdl..a', 'babc#', '#bc#', '.##',
  ]);
}

function brute(p, frame, bob, step) {
  for (const side of [-1, 1]) {
    p.stamp(side * (6 + step * 2) - 5, -12, shadow, [
      '.#cbbccc#', '#bcddcc#', '#cdcdd##', '#ddcde#', '.#acd#', '.#bec#', '.#cdd#',
      '#bade#', '#ccbde#', '#cdecde#', '.#dbatn#', '.########',
    ]);
  }
  p.stamp(-15, bob - 31, shadow, [
    '.........#',
    '.........#n#.##..#',
    '......#..#bn#bn##b#',
    '.....#n##bcnbncnbnc##',
    '.....#tbbbccbcbbcccca#',
    '...##abbcbcccccbcccccc##',
    '..#bacbccddcdddcdcdcddcd#',
    '..#bcccdceecddddcedecdedd#',
    '.#cccddeeeeceddeecedeeede#',
    '..#cdde#eeedeee##eeedeee#',
    '.#ccde#ecdeedeebb#eeede##',
    '.#cde#cbcccee#bcca#cde#d#',
    '#ced#caabcc#abcbdc#cde#e#',
    '#dd#bbccccbeccdcd#dede#d#',
    '#de#cbbddce#ddede#cedd#c#',
    '#de#cddeddde#dee#eeed#db#',
    '.#e#dddepdde#ee#dded#c#d#',
    '..#ddedeppeede#ppde#cd#e#',
    '.#e#ecedeppeecpdeedee#e#',
    '.#.#dedeepdedededcdee#d#',
    '...#e#ddededeecdeedee##',
    '....##ede##eeede#eed#',
    '......##e#..##e#.#e#',
    '........#.....#...#',
  ]);
  const x = frame === 7 ? 2 : frame === 6 ? -3 : 0;
  p.stamp(x - 5, bob - 32, shadow, [
    '....#................#',
    '#..#a#..............#a#',
    '#t##a#...........#..#b#',
    '.#tab##.#........#t#bc#',
    '..#bn#.#t#.......#bnb#',
    '...#tab#b#.......#abn#',
    '....#tnbb##..####cbc#',
    '.....#tncc#bbbcacbc#',
    '......#bc#bbttaabbc#',
    '.....#cde#atabattbb#',
    '....#dce#bbbatabtbb#',
    '...#cdee#b###bata##b#',
    '....#de#bn#rg#tt#r#c#',
    '...#dec#b######a##eb#',
    '..#deeecb#cb#ata#b#b#',
    '...#deec#b#b#btbb###',
    '....#ee##.#b#b##cb#',
    '....#e#...#a#ab#bb#',
    '.....#.....#btata#',
    '...........#nbnbn#',
    '............#####',
  ]);
  p.stamp(x - 14, bob - (frame === 6 ? 24 : 20), shadow, [
    '...#######', '..#abbaac##', '.#bbccdccba#', '#cccccdedcb#', '#cddbcccddc#',
    '#ddcbcceedd#', '.#cbeeeecb#', '.#dbnnnacc#', '.#bcdeeec#', '.#bcdeeee#',
    '..#ceeeed#', '..#bnnaab#', '..#cbdbcc#', '...#deeec#', '...#decde#',
    '...#dcbcb#', '....#ctbn#', '....#bn#t#', '.....#..#',
  ]);
}

const cargo = {
  wood: ['..######', '.#oooosm#', '#gowmmmom#', '#osgommm#', '.#sommm#', '######om#', '#gooooms#', '#sogmms#', '.######'],
  stone: ['...####', '..#iiij#', '.#ijjjzz#', '#ijjzzjz#', '#jzjjzzz#', '#zzzzzzz#', '.#######'],
  food: ['....#b#', '..###a###', '.#rprgrr#', '#orgrprrg#', '#wgggggoo#', '.#omomom#', '.#mommom#', '..######'],
  relic: ['...##', '..#gw#', '.#gwlg#', '#gllabg#', '#galbbg#', '.#gbbg#', '..#gg#', '...##'],
};

export function actorFrame(p, kind, frame, variant = 0) {
  const bob = [0, 1, -1, 0, -1, 0, -1, 1][frame];
  const step = [0, 0, 1, 0, -1, 0, 0, 1][frame];
  if (kind in cargo) {
    const colors = { ...common, b: '#613e7d', a: '#a77bc9', l: '#e5c4ff', r: '#a7382d' };
    p.stamp(2, bob - 13, colors, cargo[kind]);
  } else if (kind === 'warden' || kind === 'ember') hero(p, kind, frame, bob, step);
  else if (kind === 'wolf') wolf(p, frame, bob, step);
  else if (kind === 'brute') brute(p, frame, bob, step);
  else if (kind === 'wraith') wraith(p, frame, bob, step);
  else villager(p, kind, frame, bob, variant);
}
