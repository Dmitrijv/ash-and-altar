import { brush, surface } from './pixels.js';
import { randomStream } from './map.js';

const ink = '#192c37';
const pine = [ink, '#173b3f', '#1c5249', '#266d50', '#498f59', '#81ad59', '#c4d966'];
const spruce = [ink, '#183746', '#1c4d55', '#216365', '#37856f', '#59af7f', '#93d885'];
const oak = [ink, '#21453d', '#2d6443', '#437f43', '#68a344', '#96bb4c', '#c5d860'];
const maple = [ink, '#533d34', '#8f5132', '#b26b32', '#d08b33', '#edb745', '#ffdf6e'];

function trunk({ rect, shape }, int) {
  shape(ink, [[-4,-28], [4,-28], [4,-4], [9,1], [3,0], [1,3], [-3,1], [-9,2], [-4,-5]]);
  shape('#563937', [[-3,-25], [3,-25], [3,-4], [6,0], [1,-1], [0,2], [-2,-1], [-7,1], [-3,-5]]);
  shape('#855339', [[-3,-13], [0,-15], [0,-4], [-6,0], [-3,-6]]);
  rect('#c78948', -3, -9, 1, 4);
  rect('#ac6a36', -1, -6, 1, 5);
  rect('#2e2933', 1, -11, 1, 8);
  for (let i = 0; i < 9; i++) rect('#3f2a2e', int(6) - 3, int(12) - 14, 1, 2);
}

function fir(pen, int, palette, variety) {
  const { rect, shape } = pen;
  trunk(pen, int);
  const tiers = 4 + variety % 3;
  const width = variety % 6 < 3 ? 15 : 19;
  for (let n = 0; n < tiers; n++) {
    const r = 5 + Math.round((width - 5) * (1 - n / (tiers - 1)));
    const y = -10 - n * 8;
    const x = n === tiers - 1 ? 0 : int(3) - 1;
    function layer(color, dy, points) {
      shape(palette[color], points.map(([u, v]) => [x + Math.round(u * r), y + dy + v]));
    }
    // The branch tips turn upward. Next tier casts a cool shadow across this one.
    const bough = [[0,-14], [.45,-7], [.68,-6], [.63,-5], [1,-2], [.77,-1], [.83,2],
      [.56,1], [.48,4], [.2,2], [.02,5], [-.21,3], [-.42,4], [-.5,2], [-.76,3],
      [-.71,0], [-1,0], [-.69,-4], [-.72,-5], [-.46,-6]];
    layer(0, 0, bough);
    layer(1, -1, bough);
    layer(2, -3, bough);
    layer(3, -4, [[0,-11],[.44,-4],[.59,-4],[.47,-2],[.86,1],[.3,0],[.4,3],
      [.08,1],[-.12,4],[-.32,2],[-.54,3],[-.45,0],[-.89,2],[-.57,-3]]);
    layer(4, -4, [[0,-10],[-.06,-4],[.16,-1],[-.09,-2],[-.22,2],[-.34,0],
      [-.64,2],[-.45,-1],[-.95,1],[-.55,-4]]);
    for (let t = 0; t < r; t++) {
      const dx = int(2 * r) - r;
      const dy = -int(4) - 4 + Math.round(Math.abs(dx) * 3 / r);
      rect(palette[dx < 0 ? 4 + int(2) : 2 + int(2)], x + dx, y + dy, 2, 1 + int(2));
    }
    rect(palette[5], x - r + 2, y - 4, 3);
    rect(palette[6], x - r + 4, y - 5, 2);
    rect(palette[5], x - Math.round(r * 0.3), y - 4, 2, 3);
  }
  const top = -10 - 8 * (tiers - 1);
  pen.stamp(palette, -4, top - 19, [
    '....0....', '....0....', '...050...', '...052...',
    '..05420..', '..065420.', '.0544320.', '056443320',
    '..644332.', '..54332..', '.6544332.', '...4432..'
  ]);
}

// Scalloped, stepped foliage. Shade the underside towards the right.
function foliage({ rect, oval }, int, colors, x, y, radius, light) {
  const count = radius * 2;
  const edge = [];
  for (let i = 0; i < count; i++) {
    const angle = 2 * Math.PI * i / count;
    edge.push([Math.round(Math.cos(angle) * radius), Math.round(Math.sin(angle) * radius * 0.8), 1 + int(3)]);
  }
  for (const [dx, dy, r] of edge) oval(colors[0], x + dx, y + dy, r, r);
  oval(colors[1], x, y, radius, Math.round(radius * 0.8));
  for (const [dx, dy, r] of edge) {
    const shade = dx + dy < -2 ? light : dx + dy < 3 ? light - 1 : 1;
    oval(colors[shade], x + dx, y + dy, r - 1, r > 1 ? r - 1 : 1);
  }
  for (let i = 0; i < radius * 8; i++) {
    const dx = int(radius * 2) - radius;
    const dy = int(radius * 2) - radius;
    if (dx * dx + dy * dy * 1.4 > radius * radius) continue;
    const shade = light - Math.round((dx + dy) / radius) - int(2);
    rect(colors[Math.max(1, shade)], x + dx - 1, y + dy, 2 + int(3), 1 + int(3));
    rect(colors[Math.max(1, shade + 1)], x + dx - 1, y + dy - 1, 2);
  }
}

function broadleaf(pen, int, palette) {
  const y = -20 - int(8);
  const crown = int(6) - 3;
  trunk(pen, int);
  pen.shape(ink, [[-13,y], [-1,-8], [11,y], [9,y-2], [0,-15], [-10,y-2]]);
  const groups = [
    [-10,0,8,2], [9,1,8,2], [0,4,8,2], [12+crown,-6,7,3],
    [-12-crown,-6,7,3], [5,-9,8,3], [-3+crown,-13-int(6),9,4]
  ];
  for (const [dx, dy, r, light] of groups) {
    foliage(pen, int, palette, dx + int(4) - 2, y + dy + int(3), r + int(2), light);
  }
}

function fallenLog({ stamp, rect }) {
  stamp([ink, '#432f30', '#6d4532', '#945737', '#be8141', '#e3b759', '#4b813e', '#95b948'], -13, -11, [
    '..............00..........',
    '.............0320.........',
    '....000000000230000000....',
    '..0045554455554555444400..',
    '.045433445433234333232220.',
    '0454554332233333222211220.',
    '0445445333434443344433320.',
    '0454244222332221122222210.',
    '0445444321112222122111110.',
    '.03444311111111111111110..',
    '..033200000000000000000...',
    '...000....................'
  ]);
  rect('#527f42', 1, -9, 8, 3);
  rect('#9caf43', 2, -10, 4, 2);
  rect('#99b84b', 8, -9, 2, 2);
}

function boulder({ shape, rect, stamp }, int) {
  const h = 12 + int(11);
  const x = int(9) - 4;
  shape(ink, [[-14,-1],[-12,-7],[x-7,-h+2],[x+1,-h],[x+8,-h+4],[12,-5],[13,1],[5,4],[-8,4]]);
  shape('#485168', [[-12,-1],[-10,-7],[x-6,-h+3],[x,-h+1],[x+7,-h+5],[11,-4],[11,1],[4,3],[-7,3]]);
  shape('#76818e', [[-10,-2],[-10,-9],[x,-h+1],[x+6,-h+5],[x+1,-5],[0,2],[-8,1]]);
  shape('#abb4b3', [[-12,-4],[-10,-8],[x-6,-h+3],[x,-h+1],[x+5,-h+5],[x-3,-7],[-8,-7]]);
  rect('#e1dfbe', x-6, -h+3, 5);
  rect('#cad2c3', x-6, -h+4, 6);
  rect('#939b9e', x-3, -h+4, 2, 3);
  rect('#343d4c', x+4, -6, 3, 2);
  rect('#91989c', x+3, -5, 2, 3);
  stamp([ink, '#47546a','#7f8e98','#b8c2bb','#e1dfbe'], x > 0 ? -13 : 4, -9, [
    '...00000..','..0444330.','.043331210','0322222110','0222222110',
    '0221211110','001111110.','..000000..'
  ]);
  for (let i = 0; i < 4; i++) {
    const x = int(22) - 14;
    const y = int(4);
    rect(ink, x, y, 5, 3);
    rect('#666f78', x, y - 1, 4, 3);
    rect('#abb4a9', x, y - 1, 3);
  }
}

function bramble(pen, int) {
  const leaves = [ink, '#214438', '#256346', '#428644', '#77a747', '#a8c94e', '#d3df71'];
  foliage(pen, int, leaves, 6, -4, 5, 3);
  foliage(pen, int, leaves, -6, -3, 5, 3);
  const top = -6 - int(6);
  foliage(pen, int, leaves, 0, top, 6, 4);
  for (const [x, y] of [[-8,-7],[-4,-3],[3,-5],[7,-9],[-2,top-3],[2,top-4]]) {
    pen.rect('#582437', x - 1, y, 4, 3);
    pen.rect('#d53747', x - 1, y - 1, 3, 3);
    pen.rect('#ff8861', x - 1, y - 1, 2);
    pen.rect('#ffe199', x, y - 1);
  }
}

function chest({ stamp }) {
  stamp([ink, '#512f35', '#7b3832', '#b05832', '#bb7c31', '#f7be43', '#fff5a2', '#70ffda'], -10, -15, [
    '....0000000000000....',
    '..00665555555555400..',
    '.0655554444444455540.',
    '065333511111115333540',
    '053222533333335222540',
    '054222433323234222440',
    '066555555555555555540',
    '041111115775111111140',
    '066555556776555555540',
    '054222545445445222540',
    '054333532111235333540',
    '054222522222225222540',
    '054111511111115111540',
    '056555555555555555540',
    '044444444444444444440',
    '.0000000000000000000.'
  ]);
}

// Inclusive first and last frame, ordered across rows. See docs/terrain.md.
export const frames = { wood: [0, 20], stone: [21, 25], berries: [26, 30], relic: [31, 31] };

export function terrainFrame(pen, frame) {
  const random = randomStream(frame * 751);
  const int = n => Math.floor(random() * n);
  if (frame < 12) fir(pen, int, frame < 6 ? pine : spruce, frame);
  else if (frame < 20) broadleaf(pen, int, frame < 18 ? oak : maple);
  else if (frame === 20) fallenLog(pen);
  else if (frame < 26) boulder(pen, int);
  else if (frame < 31) bramble(pen, int);
  else chest(pen);
}

export function createTerrainSheet() {
  const ctx = surface(64 * 8, 80 * 4);
  const pen = brush(ctx);
  for (let i = 0; i < 32; i++) {
    ctx.setTransform(1, 0, 0, 1, (i % 8) * 64 + 32, Math.floor(i / 8) * 80 + 70);
    terrainFrame(pen, i);
  }
  ctx.resetTransform();
  return ctx.canvas;
}
