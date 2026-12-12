import { brush, surface } from './pixels.js';
import { randomStream } from './map.js';

const ink = '#121719';
const bark = [ink, '#302722', '#4b392f', '#71513a', '#9d7953'];
const pine = [ink, '#192627', '#243932', '#364c3c', '#556943', '#7d854d', '#a7a15f'];
const spruce = [ink, '#152326', '#253737', '#314c47', '#4b6a5a', '#728876', '#9ca387'];
const oak = [ink, '#242923', '#343724', '#48492b', '#666334', '#877939', '#b69b50'];
const maple = [ink, '#302020', '#492827', '#673627', '#914b2c', '#af6934', '#d99949'];

function roots({ stamp }) {
  stamp(bark, -10, -11, [
    '......03221110........',
    '......03212110........',
    '......02312110........',
    '......03212110........',
    '.....032231110........',
    '.....0422312100.......',
    '....032123112110......',
    '...032213211121100....',
    '...04213221101211100..',
    '..0321321100011001100.',
    '.0210321100..0110..000',
    '00..02110.....0100....',
    '...00100........00....',
    '....00................'
  ]);
}

// Uneven descending sprays with exposed wood between the lower boughs.
function fir(pen, int, colors, variety) {
  const { rect, line } = pen;
  const height = 50 + variety % 3 * 7 + int(5);
  const spread = 12 + int(8);
  const lean = int(11) - 5;
  for (let h = 8; h <= height; h++) {
    const x = Math.round(lean * h / height);
    const r = Math.round(3 * (1 - h / height));
    rect(ink, x - r - 1, -h, r * 2 + 2);
    if (r) rect(bark[2], x - r, -h, r);
    if (r && int(4)) rect(bark[3], x - r, -h, 1, 2);
  }
  roots(pen);

  for (let h = 18; h < height; h += 4 + int(4)) {
    const x = Math.round(lean * h / height);
    const width = Math.round((height - h) / (height - 18) * spread);
    for (const dir of [-1, 1]) {
      const length = Math.max(1, width + int(4));
      const drop = Math.floor(length / 3) + int(4);
      line(x, -h, x + length * dir, -h + drop + 2, ink);
      if (h < 28 && !int(5)) continue;
      for (let i = length; i >= 0; i--) {
        const u = x + i * dir;
        const v = -h + Math.round(drop * i / length);
        const size = 2 + Math.round((1 - i / length) * 5) + int(3);
        const shade = dir < 0 ? 3 + int(2) : 2 + int(2);
        line(u, v - 1, u + 2 * dir, v + size, colors[1]);
        line(u, v - 2, u + 2 * dir, v + size - 2, colors[shade - 1]);
        rect(colors[shade], u, v - 2, 1, Math.ceil(size / 2));
        if (!int(3)) rect(colors[shade + 1], u, v - 3, 3);
      }
    }
    const length = 2 + int(6);
    line(x - 1, -h - 3, x + 1, -h + length, colors[3]);
    line(x - 2, -h - 3, x - 1, -h + length - 2, colors[4]);
  }
  pen.stamp(colors, lean - 4, -height, [
    '....0....', '....5....', '...040...', '...0430..',
    '..053120.', '.0543220.', '...543...', '..65432..',
    '.5434302.', '.5.34.20.', '...34....', '...3.....'
  ]);
}

// Leaves collect on one side of the crown, exposing crooked branch tips.
function foliage({ rect, oval }, int, colors, x, y, radius, light) {
  oval(colors[0], x, y, radius, Math.round(radius * 0.6));
  for (let i = 0; i < radius * 9; i++) {
    const dx = int(radius * 2) - radius;
    const dy = int(radius * 2) - radius;
    if (dx * dx + dy * dy * 2 > radius * radius) continue;
    const shade = Math.max(1, light - Math.round((dx + dy) / radius) - int(2));
    const w = 2 + int(3);
    const h = 1 + int(3);
    rect(colors[1], x + dx - 1, y + dy + 1, w, h + int(3));
    rect(colors[shade], x + dx - 1, y + dy, w, h);
    rect(colors[shade + 1], x + dx - 1, y + dy - 1, 1 + int(2));
  }
}

function broadleaf(pen, int, colors, variety) {
  const { line } = pen;
  const dir = variety % 2 ? 1 : -1;
  const bend = int(5);
  const top = -43 - int(9);
  const bare = variety === 12 || variety === 15;
  function branch(width, points) {
    for (let i = 1; i < points.length; i++) {
      const [x0, y0] = points[i - 1];
      const [x1, y1] = points[i];
      const r = Math.max(0, width - i + 1);
      for (let offset = -r; offset <= r; offset++) {
        const shade = Math.abs(offset) === r ? 0 : offset < 0 ? 3 : int(2) + 1;
        line(x0 * dir + offset, y0, x1 * dir + offset, y1, bark[shade]);
      }
    }
  }

  branch(4, [[0,-8],[3+bend,-19],[-2,-27],[-3,top+9],[4,top+2],[3,top-5],[-1,top-9]]);
  branch(3, [[1,-24],[-11,-26],[-17,-36],[-16,-42],[-21,-46]]);
  branch(1, [[-14,-31],[-21,-32],[-25,-38],[-24,-41]]);
  branch(1, [[-17,-36],[-12,-41],[-13,-46]]);
  branch(3, [[-1,-29],[9,-32],[14,-41],[12,-49],[16,-53]]);
  branch(1, [[10,-33],[19,-34],[24,-41],[28,-42]]);
  branch(1, [[19,-34],[19,-39],[18,-42]]);
  branch(2, [[2+bend,-16],[11,-21],[16,-20],[21,-27],[26,-30]]);
  branch(1, [[11,-21],[13,-27],[16,-30]]);
  branch(1, [[-3,top+9],[-8,top+4],[-6,top-3],[-10,top-5]]);
  branch(1, [[4,top+2],[8,top-4],[10,top-9]]);
  roots(pen);
  if (bare) return;

  for (const [x, y, light] of [[-16,-38,3],[16,-37,2],[8,-46,3],[-4,top,4],[-7,-31,2],[10,-26,2]]) {
    if (light < 4 && !int(4)) continue;
    foliage(pen, int, colors, x * dir, y + int(5) - 2, 6 + int(6), light);
  }
}

function fallenLog({ stamp, rect }) {
  stamp([ink, '#30231f', '#4b3929', '#664c35', '#967047', '#c69965'], -15, -15, [
    '......................0......',
    '.....................030.....',
    '........0...........0320.....',
    '.......020......00003100.....',
    '......002200000033442210000..',
    '....004422144343332111121110.',
    '..00455544555322111223332210.',
    '.0454334454332343332322221110',
    '04545543322333332222112211110',
    '04454453334344433444333221110',
    '04542442223322211222222111110',
    '0445444321112222122111111110.',
    '.03444311111111111111110000..',
    '..033200000000000000000......',
    '...000.......................'
  ]);
  rect('#526033', -4, -10, 7, 3);
  rect('#83803f', -3, -11, 4, 2);
  rect('#60663b', 6, -10, 3, 2);
}

function boulder({ shape, rect, stamp, line }, int) {
  const h = 12 + int(11);
  const x = int(8) - 4;
  const ridge = int(5) - 2;
  shape(ink, [[-13,1],[-12,-8],[x-6,-h],[x+5,-h+ridge],[12,-h+6],[14,1],[9,4],[-6,4]]);
  shape('#33383d', [[-12,1],[-11,-8],[x-6,-h+1],[x+5,-h+ridge+1],[11,-h+6],[13,1],[8,3],[-5,3]]);
  shape('#545c5f', [[-11,0],[-10,-8],[x-5,-h+2],[x+4,-h+ridge+2],[10,-h+6],[8,-6],[2,-1],[-4,2]]);
  shape('#777e7a', [[-11,-2],[-10,-8],[x-5,-h+2],[x+4,-h+ridge+2],[x+1,-7],[-4,0]]);
  shape('#a6a69a', [[-11,-7],[x-6,-h+1],[x+4,-h+ridge+1],[x+1,-h+5],[-5,-8]]);
  line(x - 5, -h + 1, x + 3, -h + ridge + 1, '#d9cdb0');
  line(x + 2, -h + 1, x - 2, -h + 5, '#464a4d');
  line(x - 2, -h + 5, x - 1, -6, '#313336');
  line(x - 1, -h + 5, x + 3, -h + 5, '#565952');
  line(x + 2, -h + 6, x - 1, -3, '#939a91');
  line(x + 5, -h + ridge + 3, 4, -5, '#6d7575');
  line(4, -5, 6, -1, '#25292b');
  line(4, -5, 9, -7, '#3c4143');
  for (let i = 0; i < 10; i++) {
    rect(int(2) ? '#828679' : '#54574f', int(11) - 7, -1 - int(8), 1 + int(3));
  }
  stamp([ink, '#3c4143','#646862','#8e948a','#cac8af'], x > -1 ? -15 : 4, -8, [
    '....000000.', '...0443320.', '..043321210','.0322221210',
    '.0222222110','03222112110','02222111110','0111111110.',
    '000000000..'
  ]);
  for (let i = 0; i < 7; i++) {
    const x = int(25) - 14;
    const y = int(5);
    const w = 2 + int(4);
    rect(ink, x, y, w + 1, 2);
    rect('#57594a', x, y - 1, w, 2);
    rect(int(2) ? '#8a884c' : '#a9a58f', x, y - 1, w - 1);
  }
}

function bramble(pen, int) {
  const leaves = [ink, '#1c2822', '#2c3b28', '#42502c', '#576439', '#83813d', '#a8a458'];
  const top = -6 - int(5);
  for (const dir of [-1, 1]) {
    const y = -9 - int(4);
    pen.line(0, 0, dir * 12, y, '#251e1a');
    pen.line(dir * 9, y + 3, dir * 8, y - 4, '#36261e');
    pen.line(dir * 9, y + 3, dir * 14, y + 1, '#3c271c');
    foliage(pen, int, leaves, 6 * dir, -3, 6, 3);
  }
  foliage(pen, int, leaves, 0, top, 7, 4);
  for (const [x, y] of [[-8,-7],[-4,-3],[3,-5],[7,-9],[-2,top-3],[3,top-1]]) {
    pen.rect('#370f18', x - 1, y - 1, 4, 4);
    pen.rect('#9f1f29', x - 1, y - 1, 3, 3);
    pen.rect('#de3f36', x - 1, y - 1, 2, 2);
    pen.rect('#ffaf76', x - 1, y - 1);
    pen.rect('#bf372a', x + 2, y + 2);
  }
}

function chest({ stamp }) {
  stamp([ink, '#361f1d', '#613924', '#895531', '#9d6d35', '#e3b764', '#ffec9b', '#464649', '#93948c'], -11, -16, [
    '....00000000000000.....',
    '..0085833333333385800..',
    '.085548444443333845580.',
    '08588182233322228188580',
    '05717171111111117171750',
    '08157173332222227175180',
    '05544444455555444444550',
    '07117111545554511171170',
    '05655555556765555555450',
    '07447444457075444474470',
    '08117111145754111171180',
    '07337333221412233373370',
    '07217222222122222271270',
    '08117111111111111171180',
    '05447444444444444474450',
    '07777777777777777777770',
    '.000000000000000000000.'
  ]);
}

// Inclusive first and last frame, ordered across rows. See docs/terrain.md.
export const frames = { wood: [0, 20], stone: [21, 25], berries: [26, 30], relic: [31, 31] };

export function terrainFrame(pen, frame) {
  const random = randomStream(frame * 751);
  const int = n => Math.floor(random() * n);
  if (frame < 12) fir(pen, int, frame < 6 ? pine : spruce, frame);
  else if (frame < 20) broadleaf(pen, int, frame < 18 ? oak : maple, frame);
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
